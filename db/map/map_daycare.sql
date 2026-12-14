-- ============================================================================
-- map.daycare — 전국 어린이집 위치
--
--   대상 DB : sjlab  (개발 = 운영 같은 인스턴스)
--   실행    : DB 담당자. 에이전트는 실행하지 않는다.
--   채우는 곳 : sj-lab-scheduler  GET /scheduler/apis/daycare/list  (cron: 매일 03:10)
--   읽는 곳  : sj-lab-estate  /estate/{propertyType}/map/facilities?kinds=daycare
--                             /estate/{propertyType}/complexes/{aptSeq}/nearby
--   상태    : 미실행 (2026-12-10 작성)
--
-- ── 왜 필요한가 ────────────────────────────────────────────────────────────
-- 학교(`map.school`)는 넣었는데 **초등학교 들어가기 전 아이**를 키우는 집에는 이쪽이 먼저다.
-- 집을 고르는 1순위 조건인데 지도에 하나도 없었다.
--
-- 원천: 공공데이터포털 **전국어린이집표준데이터**(한국사회보장정보원, 15013108).
--   위도·경도(WGS84)가 함께 오므로 지오코딩이 필요 없다 — 학교·공원과 같다.
--   **정원과 현원이 함께 온다** — 이 자료의 값어치는 "가까운 곳이 있는가" 보다
--   **"자리가 있는가"** 에 있다(대기가 긴 동네는 아이 키우는 집이 집을 못 고른다).
--
-- ── 설계에서 조심한 것 ─────────────────────────────────────────────────────
-- * **`daycare_id` 는 이름 + 좌표**다(`행복어린이집@37.5012,127.0396`).
--   원천이 **고유번호를 주지 않는다.** 공원에서 배운 대로 좌표를 **소수 넷째 자리(약 11m)**
--   로 반올림해 붙인다. 공원과 **반대로 이름을 넣는다** — 공원은 관리번호가 있어 이름을 빼는
--   쪽이 맞았지만, 여기는 번호가 없어 이름을 빼면 열쇠가 좌표뿐이 된다(한 건물에 두 곳이
--   있으면 한쪽이 사라진다). 대신 이름이 고쳐 적히면 새 행이 생기므로 오래 갱신되지 않은
--   행은 `collected_on` 으로 가려낸다(아래 4번 확인 쿼리).
-- * **폐지·휴지도 표에 남겨 두고 조회에서 거른다**(`oper_status`). 지우면 원천이 다시
--   '정상' 으로 바꿀 때 되살릴 길이 없다 — 학교의 폐교와 같은 규칙이다.
-- * **`raw` 를 함께 저장한다.** 표준데이터는 항목이 조용히 늘거나 이름이 바뀐다.
-- * **좌표는 3857 로 바꿔 담는다**(주변시설 조회가 화면 영역 사각형으로 추린다).
-- * **항목의 영문 이름을 포털이 공개하지 않는다**(2026-12-10 확인 — 한글 이름만 적혀 있다).
--   그래서 수집기가 후보 이름을 여러 개 늘어놓고 먼저 맞는 것을 쓰며, 한 건도 못 읽으면
--   **실제 항목 이름을 로그에 ERROR 로 찍는다.** 적재가 0건으로 조용히 끝나지 않게 한 장치다.
--
-- ── 실행하지 않으면 ────────────────────────────────────────────────────────
-- **오류가 아니라 그 레이어만 안 켜진다.** 부동산 서비스가 표 권한을 확인해서 없으면
-- 주변시설 목록에서 '어린이집' 을 빼고 답하고, 화면도 그 단추를 그리지 않는다.
-- 수집기는 표가 없으면 적재 단계에서 실패하므로 **이 스크립트를 먼저 실행**할 것.
-- ============================================================================

-- ----------------------------------------------------------------------------
-- 1) 표
-- ----------------------------------------------------------------------------
CREATE TABLE IF NOT EXISTS map.daycare (
    daycare_id       varchar(200) PRIMARY KEY,              -- 이름@위도,경도 (원천에 고유번호가 없다)
    daycare_nm       varchar(200) NOT NULL,                 -- 어린이집명
    daycare_se       varchar(60),                           -- 유형구분 (국공립/민간/가정/직장/사회복지법인…)
    oper_status      varchar(40),                           -- 운영현황 (정상/휴지/폐지) — 조회에서 거른다
    rdnmadr          varchar(300),                          -- 주소
    zip_code         varchar(20),                           -- 우편번호
    phone_number     varchar(60),                           -- 전화번호
    homepage_url     varchar(300),                          -- 홈페이지 주소
    capacity_cnt     integer,                               -- 정원수
    current_cnt      integer,                               -- 현원수
    room_cnt         integer,                               -- 보육실수
    playgrnd_cnt     integer,                               -- 놀이터수
    cctv_cnt         integer,                               -- CCTV 설치수
    teacher_cnt      integer,                               -- 보육교직원수
    bus_yn           varchar(10),                           -- 통학차량 운영여부
    athrz_date       date,                                  -- 인가일자
    lat              double precision,                      -- 위도 (WGS84, 원천 값 그대로)
    lon              double precision,                      -- 경도 (WGS84, 원천 값 그대로)
    geom             geometry(Point, 3857),                 -- 지도 조회용 좌표 (3857)
    raw              jsonb,                                 -- 원천 응답 한 건 통째로
    reference_date   date,                                  -- 데이터 기준일자
    collected_on     date         DEFAULT CURRENT_DATE,     -- 우리가 받은 날
    created_at       timestamp    DEFAULT CURRENT_TIMESTAMP,
    updated_at       timestamp    DEFAULT CURRENT_TIMESTAMP
);

COMMENT ON TABLE  map.daycare                 IS '전국 어린이집 위치(공공데이터포털 전국어린이집표준데이터)';
COMMENT ON COLUMN map.daycare.daycare_id      IS '이름@위도,경도(소수 4자리). 원천이 고유번호를 주지 않아 이름과 좌표로 만든다';
COMMENT ON COLUMN map.daycare.oper_status     IS '운영현황 — 폐지·휴지는 표에 남겨 두고 조회에서 거른다';
COMMENT ON COLUMN map.daycare.capacity_cnt    IS '정원수 — 현원과 함께 "자리가 있는 동네인가" 를 보여 준다';
COMMENT ON COLUMN map.daycare.geom            IS '3857 좌표. 주변시설 조회가 화면 영역 사각형으로 추린다';
COMMENT ON COLUMN map.daycare.raw             IS '원천 응답 한 건. 항목이 늘면 다시 받지 않고 칸을 늘릴 수 있다';

-- ----------------------------------------------------------------------------
-- 2) 인덱스
-- ----------------------------------------------------------------------------
-- 화면 영역으로 추리는 조회가 쓴다(학교·공원과 같다)
CREATE INDEX IF NOT EXISTS ix_daycare_geom ON map.daycare USING gist (geom);
CREATE INDEX IF NOT EXISTS ix_daycare_se   ON map.daycare (daycare_se);

-- ----------------------------------------------------------------------------
-- 3) 권한 — 부동산 서비스는 읽기만
-- ----------------------------------------------------------------------------
GRANT SELECT ON map.daycare TO openapi_svc;

-- ----------------------------------------------------------------------------
-- 4) 확인
-- ----------------------------------------------------------------------------
--   SELECT count(*) AS 전체, count(geom) AS 좌표있음,
--          count(*) FILTER (WHERE oper_status = '정상') AS 운영중
--     FROM map.daycare;
--
--   SELECT daycare_se, count(*) FROM map.daycare GROUP BY 1 ORDER BY 2 DESC;
--
--   -- 자리가 남은 곳(정원 - 현원) 상위 — 자료가 제대로 들어왔는지 함께 본다
--   SELECT daycare_nm, capacity_cnt, current_cnt, capacity_cnt - current_cnt AS 여유
--     FROM map.daycare WHERE capacity_cnt IS NOT NULL AND current_cnt IS NOT NULL
--    ORDER BY 4 DESC LIMIT 10;
--
--   -- 이름이 고쳐 적히거나 좌표가 11m 넘게 옮겨지면 옛 행이 남는다
--   SELECT count(*) FROM map.daycare WHERE collected_on < CURRENT_DATE - 30;

-- ----------------------------------------------------------------------------
-- 5) 되돌리기
-- ----------------------------------------------------------------------------
--   REVOKE SELECT ON map.daycare FROM openapi_svc;
--   DROP TABLE map.daycare;
