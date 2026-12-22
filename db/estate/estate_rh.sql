-- ============================================================================
-- estate 스키마 — 연립·다세대(빌라) 실거래가(매매) · 전월세 (2026-12-18)
--
-- 적재 주체: sj-lab-scheduler (공공데이터포털 국토교통부 실거래가 API)
--   매매   RTMSDataSvcRHTrade2/getRTMSDataSvcRHTrade2 — 매일 08:00
--   전월세 RTMSDataSvcRHRent/getRTMSDataSvcRHRent     — 매일 08:30
--   백필   GET /scheduler/apis/housing/rhTrades?from=202601&to=202612
--          GET /scheduler/apis/housing/rhRents?from=202601&to=202612
--
-- 읽기 주체: sj-lab-estate (임장 노트 조회 API), sj-lab-admin (관리자 배치 현황)
--
-- 실행은 에이전트가 하지 않는다(프로젝트 규칙). DB 권한이 있는 담당자가 실행한다.
-- 재실행해도 안전하다(IF NOT EXISTS / OR REPLACE).
-- ============================================================================

CREATE SCHEMA IF NOT EXISTS estate;

-- ----------------------------------------------------------------------------
-- 1) 연립·다세대 매매 실거래
--    실측 응답(2026-12-18, 강남구 11680, RTMSDataSvcRHTrade2) 기준 20개 필드 반영.
-- ----------------------------------------------------------------------------
CREATE TABLE IF NOT EXISTS estate.rh_trade (
    id                  bigserial PRIMARY KEY,

    -- 지역
    sgg_cd              varchar(10),        -- 법정동 시군구 코드 5자리(LAWD_CD)
    umd_nm              varchar(100),       -- 법정동명
    jibun               varchar(50),        -- 지번

    -- 연립·다세대 건물
    mhouse_nm           varchar(200),       -- 연립다세대명(빌라명)
    house_type          varchar(30),        -- 주택유형(연립 / 다세대)
    build_year          integer,            -- 건축연도
    exclu_use_ar        numeric(10,4),      -- 전용면적(㎡)
    land_ar             numeric(12,4),      -- 대지권면적(㎡)
    floor               integer,            -- 층

    -- 거래
    deal_year           integer,            -- 계약연도
    deal_month          integer,            -- 계약월
    deal_day            integer,            -- 계약일
    deal_amount         bigint,             -- 거래금액(만원)
    dealing_gbn         varchar(20),        -- 거래유형(중개거래 / 직거래)
    cdeal_type          varchar(10),        -- 해제여부
    cdeal_day           varchar(20),        -- 해제사유발생일
    rgst_date           varchar(20),        -- 등기일자
    estate_agent_sgg_nm varchar(100),       -- 중개사 소재지
    sler_gbn            varchar(50),        -- 매도자 구분
    buyer_gbn           varchar(50),        -- 매수자 구분

    created_at          timestamp DEFAULT now()
);

COMMENT ON TABLE estate.rh_trade IS '연립·다세대(빌라) 매매 실거래가(국토교통부 공개데이터). 금액 단위는 만원';

-- ----------------------------------------------------------------------------
-- 2) 연립·다세대 전월세 실거래
--    실측 응답(2026-12-18, 강남구 11680, RTMSDataSvcRHRent) 기준 18개 필드 반영.
-- ----------------------------------------------------------------------------
CREATE TABLE IF NOT EXISTS estate.rh_rent (
    id                  bigserial PRIMARY KEY,

    -- 지역
    sgg_cd              varchar(10),        -- 법정동 시군구 코드 5자리(LAWD_CD)
    umd_nm              varchar(100),       -- 법정동명
    jibun               varchar(50),        -- 지번

    -- 연립·다세대 건물
    mhouse_nm           varchar(200),       -- 연립다세대명(빌라명)
    house_type          varchar(30),        -- 주택유형(연립 / 다세대)
    build_year          integer,            -- 건축연도
    exclu_use_ar        numeric(10,4),      -- 전용면적(㎡)
    floor               integer,            -- 층

    -- 계약
    deal_year           integer,            -- 계약연도
    deal_month          integer,            -- 계약월
    deal_day            integer,            -- 계약일
    deposit             bigint,             -- 보증금(만원)
    monthly_rent        bigint,             -- 월세(만원). 0 이면 전세
    contract_term       varchar(50),        -- 계약기간
    contract_type       varchar(20),        -- 계약구분(신규 / 갱신)
    use_rr_right        varchar(20),        -- 갱신요구권 사용 여부
    pre_deposit         bigint,             -- 종전 보증금(만원)
    pre_monthly_rent    bigint,             -- 종전 월세(만원)

    created_at          timestamp DEFAULT now()
);

COMMENT ON TABLE estate.rh_rent IS '연립·다세대(빌라) 전월세 실거래(국토교통부 공개데이터). monthly_rent = 0 이면 전세';

-- ----------------------------------------------------------------------------
-- 2-1) 컬럼 주석
-- ----------------------------------------------------------------------------
COMMENT ON COLUMN estate.rh_trade.id                  IS '자동 증가 PK';
COMMENT ON COLUMN estate.rh_trade.sgg_cd              IS '법정동 시군구 코드 5자리(원천 LAWD_CD)';
COMMENT ON COLUMN estate.rh_trade.umd_nm              IS '법정동명';
COMMENT ON COLUMN estate.rh_trade.jibun               IS '지번';
COMMENT ON COLUMN estate.rh_trade.mhouse_nm           IS '연립다세대명(빌라명)';
COMMENT ON COLUMN estate.rh_trade.house_type          IS '주택유형(연립 / 다세대)';
COMMENT ON COLUMN estate.rh_trade.build_year          IS '건축연도';
COMMENT ON COLUMN estate.rh_trade.exclu_use_ar        IS '전용면적(㎡)';
COMMENT ON COLUMN estate.rh_trade.land_ar             IS '대지권면적(㎡)';
COMMENT ON COLUMN estate.rh_trade.floor               IS '층';
COMMENT ON COLUMN estate.rh_trade.deal_year           IS '계약 연도';
COMMENT ON COLUMN estate.rh_trade.deal_month          IS '계약 월(1~12)';
COMMENT ON COLUMN estate.rh_trade.deal_day            IS '계약 일';
COMMENT ON COLUMN estate.rh_trade.deal_amount         IS '거래금액(만원)';
COMMENT ON COLUMN estate.rh_trade.dealing_gbn         IS '거래유형(중개거래 / 직거래)';
COMMENT ON COLUMN estate.rh_trade.cdeal_type          IS '해제 여부';
COMMENT ON COLUMN estate.rh_trade.cdeal_day           IS '해제사유 발생일';
COMMENT ON COLUMN estate.rh_trade.rgst_date           IS '등기일자';
COMMENT ON COLUMN estate.rh_trade.estate_agent_sgg_nm IS '중개사 소재지(시군구)';
COMMENT ON COLUMN estate.rh_trade.sler_gbn            IS '매도자 구분';
COMMENT ON COLUMN estate.rh_trade.buyer_gbn           IS '매수자 구분';
COMMENT ON COLUMN estate.rh_trade.created_at          IS '이 행을 적재한 일시(거래일이 아니다)';

COMMENT ON COLUMN estate.rh_rent.id                   IS '자동 증가 PK';
COMMENT ON COLUMN estate.rh_rent.sgg_cd               IS '법정동 시군구 코드 5자리(원천 LAWD_CD)';
COMMENT ON COLUMN estate.rh_rent.umd_nm               IS '법정동명';
COMMENT ON COLUMN estate.rh_rent.jibun                IS '지번';
COMMENT ON COLUMN estate.rh_rent.mhouse_nm            IS '연립다세대명(빌라명)';
COMMENT ON COLUMN estate.rh_rent.house_type           IS '주택유형(연립 / 다세대)';
COMMENT ON COLUMN estate.rh_rent.build_year           IS '건축연도';
COMMENT ON COLUMN estate.rh_rent.exclu_use_ar         IS '전용면적(㎡)';
COMMENT ON COLUMN estate.rh_rent.floor                IS '층';
COMMENT ON COLUMN estate.rh_rent.deal_year            IS '계약 연도';
COMMENT ON COLUMN estate.rh_rent.deal_month           IS '계약 월(1~12)';
COMMENT ON COLUMN estate.rh_rent.deal_day             IS '계약 일';
COMMENT ON COLUMN estate.rh_rent.deposit              IS '보증금(만원)';
COMMENT ON COLUMN estate.rh_rent.monthly_rent         IS '월세(만원). 0 이면 전세';
COMMENT ON COLUMN estate.rh_rent.contract_term        IS '계약기간';
COMMENT ON COLUMN estate.rh_rent.contract_type        IS '계약구분(신규 / 갱신)';
COMMENT ON COLUMN estate.rh_rent.use_rr_right         IS '계약갱신요구권 사용 여부';
COMMENT ON COLUMN estate.rh_rent.pre_deposit          IS '종전 계약 보증금(만원)';
COMMENT ON COLUMN estate.rh_rent.pre_monthly_rent     IS '종전 계약 월세(만원)';
COMMENT ON COLUMN estate.rh_rent.created_at           IS '이 행을 적재한 일시(계약일이 아니다)';

-- ----------------------------------------------------------------------------
-- 3) 중복 방지 유니크 인덱스 (NULLS NOT DISTINCT, PostgreSQL 15+)
--    ON CONFLICT DO NOTHING 으로 재수집·백필 시 중복 적재를 막는다.
-- ----------------------------------------------------------------------------
CREATE UNIQUE INDEX IF NOT EXISTS ux_rh_trade_natural
    ON estate.rh_trade (
        sgg_cd, umd_nm, jibun, mhouse_nm, house_type,
        exclu_use_ar, land_ar, floor,
        deal_year, deal_month, deal_day, deal_amount
    ) NULLS NOT DISTINCT;

CREATE UNIQUE INDEX IF NOT EXISTS ux_rh_rent_natural
    ON estate.rh_rent (
        sgg_cd, umd_nm, jibun, mhouse_nm, house_type,
        exclu_use_ar, floor,
        deal_year, deal_month, deal_day,
        deposit, monthly_rent, contract_term, contract_type
    ) NULLS NOT DISTINCT;

-- ----------------------------------------------------------------------------
-- 4) 조회용 인덱스
-- ----------------------------------------------------------------------------
CREATE INDEX IF NOT EXISTS ix_rh_trade_region_period
    ON estate.rh_trade (sgg_cd, deal_year, deal_month);
CREATE INDEX IF NOT EXISTS ix_rh_trade_period
    ON estate.rh_trade (deal_year, deal_month);
CREATE INDEX IF NOT EXISTS ix_rh_trade_mhouse_nm
    ON estate.rh_trade (mhouse_nm);

CREATE INDEX IF NOT EXISTS ix_rh_rent_region_period
    ON estate.rh_rent (sgg_cd, deal_year, deal_month);
CREATE INDEX IF NOT EXISTS ix_rh_rent_period
    ON estate.rh_rent (deal_year, deal_month);
CREATE INDEX IF NOT EXISTS ix_rh_rent_mhouse_nm
    ON estate.rh_rent (mhouse_nm);

-- ----------------------------------------------------------------------------
-- 5) 월·지역 집계 뷰 (아파트·오피스텔 집계 뷰와 같은 컬럼 계약)
-- ----------------------------------------------------------------------------
CREATE OR REPLACE VIEW estate.v_rh_trade_monthly AS
SELECT
    sgg_cd,
    deal_year,
    deal_month,
    count(*)                                             AS deal_count,
    round(avg(deal_amount))                              AS avg_amount,
    percentile_cont(0.5) WITHIN GROUP (ORDER BY deal_amount) AS median_amount,
    min(deal_amount)                                     AS min_amount,
    max(deal_amount)                                     AS max_amount,
    round(avg(exclu_use_ar), 2)                          AS avg_area,
    round(avg(deal_amount / NULLIF(exclu_use_ar, 0)), 1) AS avg_amount_per_m2
FROM estate.rh_trade
WHERE deal_amount IS NOT NULL
GROUP BY sgg_cd, deal_year, deal_month;

COMMENT ON VIEW estate.v_rh_trade_monthly IS '연립·다세대 매매 월·시군구 집계(건수·평균·중위·㎡당). 금액 단위 만원';

CREATE OR REPLACE VIEW estate.v_rh_rent_monthly AS
SELECT
    sgg_cd,
    deal_year,
    deal_month,
    count(*)                                               AS deal_count,
    count(*) FILTER (WHERE COALESCE(monthly_rent, 0) = 0)  AS jeonse_count,
    count(*) FILTER (WHERE COALESCE(monthly_rent, 0) > 0)  AS wolse_count,
    round(avg(deposit) FILTER (WHERE COALESCE(monthly_rent, 0) = 0)) AS avg_jeonse_deposit,
    round(avg(deposit) FILTER (WHERE COALESCE(monthly_rent, 0) > 0)) AS avg_wolse_deposit,
    round(avg(monthly_rent) FILTER (WHERE COALESCE(monthly_rent, 0) > 0)) AS avg_monthly_rent,
    round(avg(exclu_use_ar), 2)                            AS avg_area
FROM estate.rh_rent
GROUP BY sgg_cd, deal_year, deal_month;

COMMENT ON VIEW estate.v_rh_rent_monthly IS '연립·다세대 전월세 월·시군구 집계. monthly_rent=0 을 전세로 센다';

-- ----------------------------------------------------------------------------
-- 6) 조회 권한 (sj-lab-estate · sj-lab-admin 공유 계정 openapi_svc + mcp_readonly)
-- ----------------------------------------------------------------------------
GRANT USAGE ON SCHEMA estate TO openapi_svc;
GRANT SELECT ON estate.rh_trade, estate.rh_rent,
                estate.v_rh_trade_monthly, estate.v_rh_rent_monthly
    TO openapi_svc;

GRANT USAGE ON SCHEMA estate TO mcp_readonly;
GRANT SELECT ON estate.rh_trade, estate.rh_rent,
                estate.v_rh_trade_monthly, estate.v_rh_rent_monthly
    TO mcp_readonly;
