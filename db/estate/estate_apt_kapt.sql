-- ============================================================================
-- estate.apt_kapt — 공동주택 단지 기본 정보(K-apt, 공동주택관리정보시스템)
--
-- 왜 필요한가
--   실거래 API 에는 **세대수 · 동수 · 주차 대수 · 난방 방식 · 시공사**가 없다. 그래서 단지 상세에
--   "몇 세대짜리 단지인지" 를 보여 줄 수 없었고, 비슷한 단지 찾기도 세대수 대신 단지 영역 넓이로
--   규모를 어림했다. 국토교통부가 K-apt 자료를 두 API 로 연다.
--     - 공동주택 단지 목록제공 서비스(포털 15057332) AptListService4 — 단지코드(kaptCode) · 이름 · 법정동코드
--     - 공동주택 기본 정보제공 서비스(포털 15058453) AptBasisInfoServiceV6 — 기본 정보 · 상세 정보
--   좌표는 주지 않는다. 실거래 단지(apt_seq)와는 **법정동코드 + 지번 → 도로명 → 이름** 순서로 맞춰 붙인다
--   (수집기 sj-lab-scheduler 의 KaptMatcher).
--
-- 실행
--   **에이전트가 실행하지 않는다.** DB 권한이 있는 담당자가 psql 로 실행한다.
--   대상 DB: sjlab (개발 · 운영 같은 인스턴스). estate_apt_complex.sql 과 같은 계정으로 실행할 것
--   (수집 배치가 같은 계정으로 쓴다).
--
-- 실행 전에는?
--   단지 상세의 "단지 정보" 칸만 숨는다. 나머지 화면은 그대로 동작한다.
--
-- 채우는 순서 (수집기 sj-lab-scheduler, 2026-12-28)
--   1) 이 스크립트로 표를 만든다
--   2) 공공데이터포털에서 위의 두 서비스에 **활용신청**(키마다 따로) — 안 하면 403 으로 0건
--   3) GET /scheduler/estate/kapt/list            단지 목록(전국, 1만 9천여 곳)
--   4) GET /scheduler/estate/kapt/basis?limit=500  기본 정보(여러 번 — 하루 한도)
--   5) GET /scheduler/estate/kapt/detail?limit=500 상세 정보(주차 · 승강기 · CCTV)
--   6) GET /scheduler/estate/kapt/match            실거래 단지(apt_seq)와 맞추기
--   진행 확인: GET /scheduler/estate/kapt/stats
--
-- 2026-12-28 작성.
-- ============================================================================

CREATE SCHEMA IF NOT EXISTS estate;

CREATE TABLE IF NOT EXISTS estate.apt_kapt (
    -- K-apt 단지코드(예: A10027875). 단지 목록에서 받는다.
    kapt_code           varchar(20)   PRIMARY KEY,
    kapt_name           varchar(150),

    -- ── 주소 ────────────────────────────────────────────────────────────────
    bjd_code            varchar(10),         -- 법정동코드 10자리 = sgg_cd(5) + umd_cd(5)
    sgg_cd              varchar(5),
    umd_cd              varchar(5),
    as_sido             varchar(40),         -- 목록이 주는 주소 조각(시도 · 시군구 · 읍면동 · 리)
    as_sgg              varchar(40),
    as_umd              varchar(40),
    as_ri               varchar(40),
    kapt_addr           varchar(300),        -- 법정동 주소(지번 포함). 맞추기에 쓴다
    doro_juso           varchar(300),        -- 도로명 주소
    jibun_san           boolean,             -- kapt_addr 에서 뽑은 지번(산 여부 · 본번 · 부번)
    jibun_bonbun        integer,
    jibun_bubun         integer,
    road_nm             varchar(80),         -- doro_juso 에서 뽑은 도로명 · 건물번호
    road_bonbun         integer,
    road_bubun          integer,

    -- ── 기본 정보(getAphusBassInfoV6) ────────────────────────────────────────
    households          integer,             -- 세대수
    dong_cnt            integer,             -- 동수
    ho_cnt              integer,             -- 호수
    top_floor           integer,             -- 최고층
    base_floor          integer,             -- 지하층수
    use_date            varchar(8),          -- 사용승인일(YYYYMMDD)
    sale_type           varchar(40),         -- 분양형태(분양 · 임대 · 혼합)
    heat_type           varchar(40),         -- 난방방식(개별 · 지역 · 중앙)
    hall_type           varchar(40),         -- 복도유형(계단식 · 복도식 · 혼합식)
    mgr_type            varchar(40),         -- 관리방식(위탁 · 자치)
    apt_type            varchar(40),         -- 단지분류(아파트 · 주상복합 …)
    builder             varchar(150),        -- 시공사
    developer           varchar(150),        -- 시행사
    tot_area            numeric(14, 2),      -- 건축물대장상 연면적(㎡)
    mgmt_area           numeric(14, 2),      -- 관리비부과면적(㎡)
    priv_area           numeric(14, 2),      -- 단지 전용면적합(㎡)
    hh_60               integer,             -- 전용 60㎡ 이하 세대
    hh_85               integer,             -- 60 ~ 85㎡
    hh_135              integer,             -- 85 ~ 135㎡
    hh_136              integer,             -- 135㎡ 초과

    -- ── 상세 정보(getAphusDtlInfoV6) ─────────────────────────────────────────
    parking_ground      integer,             -- 주차대수(지상)
    parking_under       integer,             -- 주차대수(지하)
    elevator_cnt        integer,             -- 승강기대수
    cctv_cnt            integer,             -- CCTV대수
    ev_charger_ground   integer,             -- 전기차 충전시설(지상)
    ev_charger_under    integer,             -- 전기차 충전시설(지하)
    structure           varchar(60),         -- 건물구조
    subway_line         varchar(100),        -- 지하철 호선
    subway_station      varchar(100),        -- 지하철역명
    subway_walk         varchar(40),         -- 지하철역 거리(원천 글 그대로, 예: 5~10분이내)
    bus_walk            varchar(40),         -- 버스정류장 거리
    welfare_facility    varchar(500),        -- 부대 · 복리시설(원천 글 그대로)
    convenient_facility varchar(500),        -- 편의시설
    education_facility  varchar(500),        -- 교육시설

    -- 응답 한 건을 통째로 담는다 — 항목이 늘어도 다시 받지 않고 칸을 늘릴 수 있다(학교 · 공원과 같다)
    raw_basis           jsonb,
    raw_detail          jsonb,

    -- ── 수집 상태 ───────────────────────────────────────────────────────────
    -- PENDING 아직 / OK 받음 / EMPTY 원천이 빈 응답 / FAILED 오류(다음 번에 다시)
    basis_status        varchar(10)   NOT NULL DEFAULT 'PENDING',
    basis_at            timestamp,
    detail_status       varchar(10)   NOT NULL DEFAULT 'PENDING',
    detail_at           timestamp,
    fetch_tried         integer       NOT NULL DEFAULT 0,
    fetch_error         varchar(200),        -- 마지막 실패 사유(종류만. 키 · 주소를 남기지 말 것)

    -- ── 실거래 단지와 맞추기 ────────────────────────────────────────────────
    apt_seq             varchar(20),         -- estate.apt_complex.apt_seq (못 맞추면 null)
    match_method        varchar(12),         -- JIBUN / JIBUN_NAME / ROAD / NAME / NONE
    match_at            timestamp,

    listed_at           timestamp,           -- 마지막으로 목록에서 본 때(목록에서 사라진 단지 가리기)
    reg_date            timestamp     NOT NULL DEFAULT now(),
    update_at           timestamp     NOT NULL DEFAULT now(),

    CONSTRAINT ck_apt_kapt_basis  CHECK (basis_status  IN ('PENDING', 'OK', 'EMPTY', 'FAILED')),
    CONSTRAINT ck_apt_kapt_detail CHECK (detail_status IN ('PENDING', 'OK', 'EMPTY', 'FAILED')),
    CONSTRAINT ck_apt_kapt_match  CHECK (match_method IS NULL
        OR match_method IN ('JIBUN', 'JIBUN_NAME', 'ROAD', 'NAME', 'NONE'))
);

-- 단지 상세가 apt_seq 로 찾는다. 한 실거래 단지에 K-apt 단지가 둘 이상 붙을 수 있어 유니크가 아니다
CREATE INDEX IF NOT EXISTS ix_apt_kapt_apt_seq ON estate.apt_kapt (apt_seq) WHERE apt_seq IS NOT NULL;
-- 맞추기가 시군구 단위로 돈다
CREATE INDEX IF NOT EXISTS ix_apt_kapt_sgg ON estate.apt_kapt (sgg_cd);
-- 수집 배치가 "아직 안 받은 것" 만 집는다
CREATE INDEX IF NOT EXISTS ix_apt_kapt_basis ON estate.apt_kapt (basis_status, kapt_code);
CREATE INDEX IF NOT EXISTS ix_apt_kapt_detail ON estate.apt_kapt (detail_status, kapt_code);

COMMENT ON TABLE  estate.apt_kapt IS '공동주택 단지 기본 정보(K-apt). 세대수 · 동수 · 주차 · 난방 · 시공사. apt_seq 로 실거래 단지에 붙는다';
COMMENT ON COLUMN estate.apt_kapt.kapt_code    IS 'K-apt 단지코드(국토교통부 공동주택 단지 목록제공 서비스)';
COMMENT ON COLUMN estate.apt_kapt.bjd_code     IS '법정동코드 10자리. 앞 5자리가 시군구, 뒤 5자리가 읍면동(실거래의 umd_cd)';
COMMENT ON COLUMN estate.apt_kapt.households   IS '세대수(kaptdaCnt)';
COMMENT ON COLUMN estate.apt_kapt.apt_seq      IS '맞춘 실거래 단지 키. 못 맞추면 null';
COMMENT ON COLUMN estate.apt_kapt.match_method IS 'JIBUN 지번 하나로 / JIBUN_NAME 지번이 같은 단지가 여럿이라 이름으로 / ROAD 도로명 / NAME 같은 동 안 이름 / NONE 못 맞춤';
COMMENT ON COLUMN estate.apt_kapt.fetch_error  IS '마지막 실패 사유(짧게). **키 · 요청 주소를 남기지 말 것**';

-- ----------------------------------------------------------------------------
-- 권한 — 조회 서비스(sj-lab-estate · sj-lab-admin · fast-api-ai)가 읽고, 수집 배치(scheduler)가 쓴다.
--   조회 계정은 openapi_svc 를 공유한다(estate_apt_complex.sql 과 같다).
-- ----------------------------------------------------------------------------
GRANT SELECT ON estate.apt_kapt TO openapi_svc;

-- 적재 계정(scheduler)이 전용 계정으로 분리돼 있다면:
-- GRANT SELECT, INSERT, UPDATE ON estate.apt_kapt TO estate_svc;

-- ----------------------------------------------------------------------------
-- 확인
-- ----------------------------------------------------------------------------
-- SELECT basis_status, detail_status, count(*) FROM estate.apt_kapt GROUP BY 1, 2;
-- SELECT match_method, count(*) FROM estate.apt_kapt GROUP BY 1 ORDER BY 2 DESC;
-- SELECT kapt_name, households, dong_cnt, parking_ground + parking_under AS parking, heat_type, builder
--   FROM estate.apt_kapt WHERE apt_seq = '11680-218';

-- ----------------------------------------------------------------------------
-- 되돌리기
-- ----------------------------------------------------------------------------
-- DROP TABLE IF EXISTS estate.apt_kapt;
