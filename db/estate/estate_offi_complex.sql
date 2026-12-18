-- ============================================================================
-- estate.offi_complex — 오피스텔 단지 마스터 (지도용 좌표 · 필지 테두리)
--
-- 왜 필요한가
--   국토교통부 오피스텔 실거래 공개 API 는 좌표를 주지 않는다.
--   매매 66만 건 + 전월세 200만 건 = 266만 건 전체가 아니라,
--   고유 오피스텔 약 20,054개만 지오코딩해 (sgg_cd, umd_nm, jibun, offi_nm)
--   또는 결정적 키 offi_seq 로 거래에 연결한다.
--
-- 키 설계(offi_seq)
--   오피스텔 원천 API 는 apt_seq 가 없다. 대신
--     sgg_cd || '-O' || left(md5(sgg_cd || '|' || coalesce(umd_nm,'') || '|' || coalesce(jibun,'') || '|' || coalesce(offi_nm,'')), 13)
--   로 20자리 결정적 키를 만든다(예: 11680-Oa1b2c3d4e5f6).
--     - 앞 5자리 = sgg_cd (sj-lab-estate 의 sggCdOf() 규칙과 호환)
--     - '-O' 접두사로 아파트 apt_seq(숫자)와 절대 충돌하지 않음
--     - 길이 20자라 member.estate_favorite / estate_recent / estate_review 의
--       apt_seq varchar(20) 컬럼에 그대로 저장 가능
--
-- 실행
--   에이전트가 실행하지 않는다(프로젝트 규칙). DB 권한이 있는 담당자가 실행한다.
--   대상 DB: sjlab (개발·운영 같은 인스턴스)
--   재실행해도 안전하다(IF NOT EXISTS).
--
-- 채우는 순서
--   1) 이 스크립트로 표를 만든다
--   2) /scheduler/estate/offi/complex/sync     거래 표에서 오피스텔 단지를 긁어 넣는다
--   3) /scheduler/estate/offi/complex/geocode  좌표 · PNU 를 채운다(VWorld → Kakao 폴백)
--   4) /scheduler/estate/offi/complex/boundary 연속지적도 필지 테두리를 채운다(선택)
--
-- 2026-12-18 작성.
-- ============================================================================

CREATE SCHEMA IF NOT EXISTS estate;

CREATE TABLE IF NOT EXISTS estate.offi_complex (
    -- 결정적 단지 키(20자): {sgg_cd}-O{md5 앞 13자}
    offi_seq            varchar(20)      PRIMARY KEY,

    -- ── 주소 조각 (거래 표에서 옮긴다. 지오코딩 입력 + 거래 조인 키) ─────────
    sgg_cd              varchar(5)       NOT NULL,
    sgg_nm              varchar(50),
    umd_nm              varchar(100),
    jibun               varchar(50),
    offi_nm             varchar(200)     NOT NULL,
    build_year          integer,
    road_addr           varchar(200),              -- Kakao 보조 지오코딩 시 채워지는 도로명 주소

    -- ── 좌표 · 필지 테두리 ───────────────────────────────────────────────────
    lon                 double precision,
    lat                 double precision,
    geom                geometry(Point, 3857),     -- 지도 뷰 좌표계(EPSG:3857)
    pnu                 varchar(19),               -- 필지 고유번호 19자리(VWorld level4LC)
    boundary            geometry(MultiPolygon, 3857),
    boundary_source     varchar(20),
    boundary_at         timestamp,

    -- ── 지오코딩 상태 ────────────────────────────────────────────────────────
    -- PENDING  아직 시도 안 함        OK      좌표를 받음
    -- FAILED   시도했으나 못 받음      SKIPPED 주소 조각이 모자라 시도 불가
    geocode_status      varchar(10)      NOT NULL DEFAULT 'PENDING',
    geocode_source      varchar(20),               -- VWORLD / KAKAO_ADDR / KAKAO_KW / MANUAL
    geocode_accuracy    varchar(20),               -- PARCEL / KEYWORD 등
    geocode_tried       integer          NOT NULL DEFAULT 0,
    geocode_error       varchar(200),              -- 마지막 실패 사유(키·원문 본문 금지)
    geocoded_at         timestamp,

    -- ── 거래 건수 · 갱신 시각 ────────────────────────────────────────────────
    trade_count         integer          NOT NULL DEFAULT 0,
    rent_count          integer          NOT NULL DEFAULT 0,
    reg_date            timestamp        NOT NULL DEFAULT now(),
    update_at           timestamp        NOT NULL DEFAULT now(),

    CONSTRAINT ck_offi_complex_status
        CHECK (geocode_status IN ('PENDING', 'OK', 'FAILED', 'SKIPPED'))
);

-- 거래 표와 자연키 조인용 유니크 인덱스
CREATE UNIQUE INDEX IF NOT EXISTS ux_offi_complex_natural
    ON estate.offi_complex (sgg_cd, umd_nm, jibun, offi_nm) NULLS NOT DISTINCT;

-- 지도 화면 영역(bbox) 핀 조회용
CREATE INDEX IF NOT EXISTS ix_offi_complex_geom
    ON estate.offi_complex USING gist (geom)
    WHERE geom IS NOT NULL;

-- 지도 화면 영역(bbox) 필지 테두리 조회용
CREATE INDEX IF NOT EXISTS ix_offi_complex_boundary_gist
    ON estate.offi_complex USING gist (boundary)
    WHERE boundary IS NOT NULL;

-- 테두리 미수집 단지 조회용
CREATE INDEX IF NOT EXISTS ix_offi_complex_boundary_null
    ON estate.offi_complex (sgg_cd)
    WHERE boundary IS NULL;

-- 시군구 필터 · 배치 상태 조회 · 단지명 검색
CREATE INDEX IF NOT EXISTS ix_offi_complex_sgg
    ON estate.offi_complex (sgg_cd);

CREATE INDEX IF NOT EXISTS ix_offi_complex_status
    ON estate.offi_complex (geocode_status, sgg_cd);

CREATE INDEX IF NOT EXISTS ix_offi_complex_offi_nm
    ON estate.offi_complex (offi_nm);

COMMENT ON TABLE  estate.offi_complex IS '오피스텔 단지 마스터. 실거래에 없는 좌표·PNU·필지 테두리를 지오코딩해 보관한다';
COMMENT ON COLUMN estate.offi_complex.offi_seq        IS '결정적 단지 키(20자): sgg_cd || ''-O'' || left(md5(sgg_cd|umd_nm|jibun|offi_nm), 13)';
COMMENT ON COLUMN estate.offi_complex.geom            IS '지도용 좌표(EPSG:3857)';
COMMENT ON COLUMN estate.offi_complex.pnu             IS '필지 고유번호 19자리(VWorld 지오코더 level4LC)';
COMMENT ON COLUMN estate.offi_complex.boundary        IS '단지 필지 테두리(연속지적도, EPSG:3857)';
COMMENT ON COLUMN estate.offi_complex.geocode_status  IS 'PENDING 미시도 / OK 성공 / FAILED 실패 / SKIPPED 주소 부족';
COMMENT ON COLUMN estate.offi_complex.geocode_source  IS '좌표 출처: VWORLD / KAKAO_ADDR / KAKAO_KW / MANUAL';
COMMENT ON COLUMN estate.offi_complex.geocode_error   IS '마지막 실패 사유(짧게, 키·본문 저장 금지)';

-- ----------------------------------------------------------------------------
-- 권한 — 조회 서비스(sj-lab-estate · sj-lab-admin)는 읽기 전용
-- ----------------------------------------------------------------------------
GRANT USAGE ON SCHEMA estate TO openapi_svc;
GRANT SELECT ON estate.offi_complex TO openapi_svc;

GRANT USAGE ON SCHEMA estate TO mcp_readonly;
GRANT SELECT ON estate.offi_complex TO mcp_readonly;

-- ----------------------------------------------------------------------------
-- 확인
-- ----------------------------------------------------------------------------
-- SELECT geocode_status, count(*) FROM estate.offi_complex GROUP BY geocode_status;
-- SELECT count(*) FILTER (WHERE geom IS NOT NULL) AS 좌표있음,
--        count(*) FILTER (WHERE boundary IS NOT NULL) AS 테두리있음,
--        count(*) AS 전체
--   FROM estate.offi_complex;
