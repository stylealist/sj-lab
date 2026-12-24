-- ============================================================================
-- map.mart — 전국 대규모 · 준대규모점포 (대형마트 · 백화점 · 복합쇼핑몰 · 쇼핑센터 · SSM)
--
--   대상 DB : sjlab  (개발 = 운영 같은 인스턴스)
--   실행    : DB 담당자. 에이전트는 실행하지 않는다.
--   채우는 곳 : sj-lab-scheduler  GET /scheduler/apis/mart/list  (cron: 매일 05:50)
--   읽는 곳  : sj-lab-estate  /estate/{propertyType}/map/facilities?kinds=mart
--                             /estate/{propertyType}/complexes/{aptSeq}/nearby
--   상태    : 미실행 (2026-12-24 작성)
--
-- ── 왜 필요한가 ────────────────────────────────────────────────────────────
-- 임장노트 생활·편의 묶음에 전통시장·편의점·관공서만 있어 이마트·홈플러스·롯데마트·
-- 코스트코·백화점·복합쇼핑몰 같은 핵심 상권·장보기 거점이 비어 있었다.
--
-- 원천: 공공데이터포털 **행정안전부_생활_대규모점포 조회서비스**
--   (`https://apis.data.go.kr/1741000/large_scale_retail_stores/info`, 지방행정 인허가 통합).
--   영업/정상(`SALS_STTS_CD = '01'`) 전국 약 2,982곳을 일간 갱신으로 받아 적재한다.
--
-- ── 좌표 처리 ──────────────────────────────────────────────────────────────
-- * 원천 좌표(`CRD_INFO_X`, `CRD_INFO_Y`)는 Bessel 중부원점 TM(EPSG:5174)이다
--   (실측 검증: PostGIS `ST_Transform(..., 5174 -> 4326)` 오차 약 7.6m).
-- * 원천 좌표가 비어 있는 약 18% 행은 수집기가 Kakao 주소/키워드 지오코딩으로
--   `lon`/`lat`(EPSG:4326)을 채워 넣고, PostGIS 가 EPSG:3857 `geom` 으로 저장한다.
--
-- ── 실행하지 않으면 ────────────────────────────────────────────────────────
-- **오류가 아니라 그 레이어만 안 켜진다**(부동산 서비스가 표 권한·비어있음을 확인).
-- 수집기는 표가 없으면 적재 단계에서 실패하므로 **이 스크립트를 먼저 실행**할 것.
-- ============================================================================

-- ----------------------------------------------------------------------------
-- 1) 표
-- ----------------------------------------------------------------------------
CREATE TABLE IF NOT EXISTS map.mart (
    mng_no            varchar(60) PRIMARY KEY,              -- 인허가 관리번호 (원천 고유키)
    bplc_nm           varchar(200) NOT NULL,                -- 사업장명 (이마트·백화점·노브랜드 등)
    stor_se_nm        varchar(60),                          -- 점포구분 (대규모점포 / 준대규모점포)
    bzstat_se_nm      varchar(60),                          -- 업태구분 (대형마트 / 백화점 / 복합쇼핑몰 / 쇼핑센터 / 전문점 …)
    sals_stts_cd      varchar(10),                          -- 영업상태코드 (01: 영업/정상)
    sals_stts_nm      varchar(40),                          -- 영업상태명
    dtl_sals_stts_nm  varchar(40),                          -- 상세영업상태명 (정상영업 / 영업개시전 / 휴업 …)
    lctn_area         double precision,                     -- 소재지면적 (㎡)
    rdnmadr           varchar(300),                         -- 소재지 도로명주소
    lnmadr            varchar(300),                         -- 소재지 지번주소
    phone_number      varchar(60),                          -- 전화번호
    lcpmt_ymd         varchar(20),                          -- 인허가일자
    tm_x              double precision,                     -- 원천 X좌표 (EPSG:5174)
    tm_y              double precision,                     -- 원천 Y좌표 (EPSG:5174)
    lat               double precision,                     -- 위도 (WGS84)
    lon               double precision,                     -- 경도 (WGS84)
    geom              geometry(Point, 3857),                -- 지도 조회용 좌표 (EPSG:3857)
    raw               jsonb,                                -- 원천 응답 한 건 통째로
    reference_date    date,                                 -- 최종 갱신일자
    collected_on      date         DEFAULT CURRENT_DATE,    -- 우리가 받은 날
    created_at        timestamp    DEFAULT CURRENT_TIMESTAMP,
    updated_at        timestamp    DEFAULT CURRENT_TIMESTAMP
);

COMMENT ON TABLE  map.mart                  IS '전국 대규모·준대규모점포 위치(행정안전부_생활_대규모점포 조회서비스)';
COMMENT ON COLUMN map.mart.mng_no           IS '지방행정 인허가 고유 관리번호';
COMMENT ON COLUMN map.mart.stor_se_nm       IS '점포구분명 — 대규모점포(대형마트·백화점·쇼핑몰) vs 준대규모점포(SSM)';
COMMENT ON COLUMN map.mart.bzstat_se_nm     IS '업태구분명 — 대형마트·백화점·복합쇼핑몰·쇼핑센터·전문점 등';
COMMENT ON COLUMN map.mart.geom             IS 'EPSG:3857 좌표. 주변시설 조회가 화면 영역 사각형으로 추린다';

-- ----------------------------------------------------------------------------
-- 2) 인덱스
-- ----------------------------------------------------------------------------
CREATE INDEX IF NOT EXISTS ix_mart_geom   ON map.mart USING gist (geom) WHERE geom IS NOT NULL;
CREATE INDEX IF NOT EXISTS ix_mart_status ON map.mart (sals_stts_cd, bzstat_se_nm);

-- ----------------------------------------------------------------------------
-- 3) 권한 — 부동산 서비스는 읽기만
-- ----------------------------------------------------------------------------
GRANT SELECT ON map.mart TO openapi_svc;

-- ----------------------------------------------------------------------------
-- 4) 확인
-- ----------------------------------------------------------------------------
--   SELECT count(*) AS 전체, count(geom) AS 좌표있음 FROM map.mart;
--   SELECT stor_se_nm, bzstat_se_nm, count(*) FROM map.mart GROUP BY 1, 2 ORDER BY 3 DESC;
--   SELECT bplc_nm, bzstat_se_nm, round(lctn_area::numeric) AS 면적 FROM map.mart ORDER BY lctn_area DESC NULLS LAST LIMIT 10;

-- ----------------------------------------------------------------------------
-- 5) 되돌리기
-- ----------------------------------------------------------------------------
--   REVOKE SELECT ON map.mart FROM openapi_svc;
--   DROP TABLE map.mart;
