-- ============================================================================
-- map.school — 전국 초·중·고 학교 위치
--
--   대상 DB : sjlab  (개발 = 운영 같은 인스턴스)
--   실행    : DB 담당자. 에이전트는 실행하지 않는다.
--   채우는 곳 : sj-lab-scheduler  GET /scheduler/apis/school/list  (cron: 매월 2일 04:40)
--   읽는 곳  : sj-lab-estate  /estate/{propertyType}/map/facilities?kinds=school
--   상태    : 미실행 (2026-12-09 작성)
--
-- ── 왜 필요한가 ────────────────────────────────────────────────────────────
-- 부동산 지도에 **학군**이 없다. 집을 고르는 1순위 조건인데 지도에서는 알 수 없었다.
-- 편의점·버스정류장과 같은 자리(주변시설 레이어)에 초·중·고를 찍는다.
--
-- 원천: 공공데이터포털 **전국초중등학교위치표준데이터**(한국교육시설안전원, 15021148).
--   위도·경도(WGS84)가 함께 오므로 지오코딩이 필요 없다 — 아파트 단지 좌표와 다르다.
--
-- ── 설계에서 조심한 것 ─────────────────────────────────────────────────────
-- * **`raw` 를 함께 저장한다.** 표준데이터는 항목이 조용히 늘거나 이름이 바뀐다.
--   응답 한 건을 통째로 담아 두면 **다시 받지 않고** 칸을 늘릴 수 있다
--   (`map.convenience_store` 도 같은 이유로 `raw` 를 들고 있다).
-- * **좌표는 3857 로 바꿔 담는다.** 주변시설 조회가 화면 영역(3857 사각형)으로 추리므로
--   다른 여섯 표와 같은 좌표계여야 한 질의에 섞을 수 있다.
-- * **운영 상태를 지우지 않는다.** 폐교도 그대로 받아 두고 화면에서 거른다 —
--   원천이 다시 '운영' 으로 바꾸는 경우가 있어, 지워 두면 되살릴 길이 없다.
-- * `school_id` 가 기본키라 **같은 달을 다시 받아도 쌓이지 않는다**(ON CONFLICT DO UPDATE).
--   좌표·주소가 바뀌는 일이 있어 DO NOTHING 이 아니라 **갱신**이다.
--
-- ── 실행하지 않으면 ────────────────────────────────────────────────────────
-- **오류가 아니라 그 레이어만 안 켜진다.** 부동산 서비스가 표 권한을 확인해서 없으면
-- 주변시설 목록에서 '학교' 를 빼고 답하고, 화면도 그 단추를 그리지 않는다.
-- 수집기는 표가 없으면 적재 단계에서 실패하므로 **이 스크립트를 먼저 실행**할 것.
-- ============================================================================

-- ----------------------------------------------------------------------------
-- 1) 표
-- ----------------------------------------------------------------------------
CREATE TABLE IF NOT EXISTS map.school (
    school_id        varchar(40)  PRIMARY KEY,              -- 학교ID (원천 키)
    school_nm        varchar(200) NOT NULL,                 -- 학교명
    school_level     varchar(40),                           -- 학교급구분 (초등학교/중학교/고등학교/특수학교…)
    establish_type   varchar(40),                           -- 설립형태 (공립/사립…)
    main_branch      varchar(40),                           -- 본교/분교 구분
    operation_state  varchar(40),                           -- 운영상태 (운영/폐교…)
    lnmadr           varchar(300),                          -- 소재지 지번주소
    rdnmadr          varchar(300),                          -- 소재지 도로명주소
    edofc_nm         varchar(100),                          -- 시도교육청명
    sprt_edofc_nm    varchar(100),                          -- 교육지원청명
    establish_date   date,                                  -- 설립일자
    lat              double precision,                      -- 위도 (WGS84, 원천 값 그대로)
    lon              double precision,                      -- 경도 (WGS84, 원천 값 그대로)
    geom             geometry(Point, 3857),                 -- 지도 조회용 좌표 (3857)
    raw              jsonb,                                 -- 원천 응답 한 건 통째로
    reference_date   date,                                  -- 데이터 기준일자
    collected_on     date         DEFAULT CURRENT_DATE,     -- 우리가 받은 날
    created_at       timestamp    DEFAULT CURRENT_TIMESTAMP,
    updated_at       timestamp    DEFAULT CURRENT_TIMESTAMP
);

COMMENT ON TABLE  map.school                 IS '전국 초·중·고 학교 위치(공공데이터포털 전국초중등학교위치표준데이터)';
COMMENT ON COLUMN map.school.school_level    IS '학교급구분 — 화면 레이어가 초/중/고를 색으로 나눌 때 쓴다';
COMMENT ON COLUMN map.school.operation_state IS '운영상태 — 폐교도 담아 두고 조회에서 거른다';
COMMENT ON COLUMN map.school.geom            IS 'EPSG:3857. 주변시설 조회가 화면 영역으로 추리므로 다른 map 표와 좌표계를 맞춘다';
COMMENT ON COLUMN map.school.raw             IS '원천 응답 한 건(JSON). 항목이 늘어도 다시 받지 않고 칸을 늘릴 수 있다';

-- ----------------------------------------------------------------------------
-- 2) 인덱스
-- ----------------------------------------------------------------------------
-- 화면 영역으로 추리는 질의(`geom && ST_MakeEnvelope(...)`)가 타는 인덱스. 없으면 전수 훑기다.
CREATE INDEX IF NOT EXISTS ix_school_geom  ON map.school USING gist (geom);
-- 레이어를 학교급으로 나눠 켤 때(초등학교만 보기 등)
CREATE INDEX IF NOT EXISTS ix_school_level ON map.school (school_level);

-- ----------------------------------------------------------------------------
-- 3) 권한 — 부동산 서비스는 읽기만
-- ----------------------------------------------------------------------------
-- `map` 스키마는 지도 서비스와 수집기의 영역이다. INSERT/UPDATE/DELETE 를 주지 말 것
-- (db/map/map_grant_openapi_svc.sql 과 같은 규칙).
GRANT SELECT ON map.school TO openapi_svc;

-- ----------------------------------------------------------------------------
-- 4) 확인
-- ----------------------------------------------------------------------------
--   SELECT count(*) AS 전체,
--          count(geom) AS 좌표있음,
--          count(*) FILTER (WHERE operation_state <> '폐교') AS 운영중
--     FROM map.school;
--
--   SELECT school_level, count(*) FROM map.school GROUP BY 1 ORDER BY 2 DESC;
--
--   -- 서비스가 보는 상태(로컬) — 점이 돌아오면 끝이다
--   -- curl "http://localhost:8100/estate/apt/map/facilities?bbox=14135000,4518000,14140000,4522000&kinds=school"

-- ----------------------------------------------------------------------------
-- 5) 되돌리기
-- ----------------------------------------------------------------------------
--   REVOKE SELECT ON map.school FROM openapi_svc;
--   DROP TABLE map.school;
