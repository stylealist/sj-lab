-- ============================================================================
-- map.market — 전국 전통시장 위치
--
--   대상 DB : sjlab  (개발 = 운영 같은 인스턴스)
--   실행    : DB 담당자. 에이전트는 실행하지 않는다.
--   채우는 곳 : sj-lab-scheduler  GET /scheduler/apis/market/list  (cron: 매일 05:40)
--   읽는 곳  : sj-lab-estate  /estate/{propertyType}/map/facilities?kinds=market
--                             /estate/{propertyType}/complexes/{aptSeq}/nearby
--   상태    : 미실행 (2026-12-10 작성)
--
-- ── 왜 필요한가 ────────────────────────────────────────────────────────────
-- 생활·편의 묶음에 편의점·관공서뿐이라 **장을 보는 곳**이 비어 있었다.
--
-- **대형마트·백화점이 아니라 전통시장인 이유**: 대규모점포는 **전국을 아우르는 공개
-- 데이터가 없다**(지자체가 저마다 올려 전국을 모으면 조각난다, 2026-12-10 확인).
-- 전통시장은 소상공인시장진흥공단이 **전국을 한 자료로** 낸다.
--
-- 원천: 공공데이터포털 **전국전통시장표준데이터**(소상공인시장진흥공단, 15012894).
--   위도·경도(WGS84)가 함께 온다.
--
-- ── 설계에서 조심한 것 ─────────────────────────────────────────────────────
-- * **`market_id` 는 이름 + 좌표**다(원천이 고유번호를 주지 않는다. `map.daycare` 와 같은 규칙).
--   `중앙시장` 은 전국에 수십 곳이다.
-- * **개설 주기를 담는다**(`estbl_cycle`). 상설시장과 **닷새마다 서는 장**을 같은 점으로
--   보여 주면 "여기서 장을 볼 수 있는가" 를 알 수 없다.
-- * **점포 수 · 취급 품목 · 주차장 여부**도 담는다 — 규모와 성격이 크게 다르다.
-- * **`raw` 를 함께 저장**하고 **좌표는 3857 로** 바꿔 담는다(학교·공원과 같다).
--
-- ── 실행하지 않으면 ────────────────────────────────────────────────────────
-- **오류가 아니라 그 레이어만 안 켜진다**(부동산 서비스가 표 권한을 확인한다).
-- 수집기는 표가 없으면 적재 단계에서 실패하므로 **이 스크립트를 먼저 실행**할 것.
-- ============================================================================

-- ----------------------------------------------------------------------------
-- 1) 표
-- ----------------------------------------------------------------------------
CREATE TABLE IF NOT EXISTS map.market (
    market_id        varchar(200) PRIMARY KEY,              -- 이름@위도,경도 (원천에 고유번호가 없다)
    market_nm        varchar(200) NOT NULL,                 -- 시장명
    market_se        varchar(60),                           -- 시장 유형 (상설시장/정기시장/상점가…)
    estbl_cycle      varchar(60),                           -- 개설 주기 (상설 · 5일 · 매월 …)
    rdnmadr          varchar(300),                          -- 소재지 도로명주소
    lnmadr           varchar(300),                          -- 소재지 지번주소
    stor_cnt         integer,                               -- 점포 수
    trtmnt_prdlst    text,                                  -- 취급 품목(긴 글로 온다)
    use_gcct         varchar(20),                           -- 온누리상품권 사용 여부
    toilet_yn        varchar(10),                           -- 공중화장실 보유 여부
    parking_yn       varchar(10),                           -- 주차장 보유 여부
    estbl_year       varchar(20),                           -- 개설 연도
    phone_number     varchar(60),                           -- 전화번호
    homepage_url     varchar(300),                          -- 홈페이지 주소
    instt_nm         varchar(200),                          -- 제공기관명
    lat              double precision,                      -- 위도 (WGS84, 원천 값 그대로)
    lon              double precision,                      -- 경도 (WGS84, 원천 값 그대로)
    geom             geometry(Point, 3857),                 -- 지도 조회용 좌표 (3857)
    raw              jsonb,                                 -- 원천 응답 한 건 통째로
    reference_date   date,                                  -- 데이터 기준일자
    collected_on     date         DEFAULT CURRENT_DATE,     -- 우리가 받은 날
    created_at       timestamp    DEFAULT CURRENT_TIMESTAMP,
    updated_at       timestamp    DEFAULT CURRENT_TIMESTAMP
);

COMMENT ON TABLE  map.market              IS '전국 전통시장 위치(공공데이터포털 전국전통시장표준데이터)';
COMMENT ON COLUMN map.market.market_id    IS '이름@위도,경도(소수 4자리). 원천이 고유번호를 주지 않아 이름과 좌표로 만든다';
COMMENT ON COLUMN map.market.estbl_cycle  IS '개설 주기 — 상설과 닷새장을 구분해야 "장을 볼 수 있는가" 가 드러난다';
COMMENT ON COLUMN map.market.geom         IS '3857 좌표. 주변시설 조회가 화면 영역 사각형으로 추린다';

-- ----------------------------------------------------------------------------
-- 2) 인덱스
-- ----------------------------------------------------------------------------
CREATE INDEX IF NOT EXISTS ix_market_geom ON map.market USING gist (geom);
CREATE INDEX IF NOT EXISTS ix_market_se   ON map.market (market_se);

-- ----------------------------------------------------------------------------
-- 3) 권한 — 부동산 서비스는 읽기만
-- ----------------------------------------------------------------------------
GRANT SELECT ON map.market TO openapi_svc;

-- ----------------------------------------------------------------------------
-- 4) 확인
-- ----------------------------------------------------------------------------
--   SELECT count(*) AS 전체, count(geom) AS 좌표있음 FROM map.market;
--   SELECT market_se, count(*) FROM map.market GROUP BY 1 ORDER BY 2 DESC;
--   SELECT market_nm, stor_cnt, estbl_cycle FROM map.market ORDER BY stor_cnt DESC NULLS LAST LIMIT 10;
--   SELECT count(*) FROM map.market WHERE collected_on < CURRENT_DATE - 30;

-- ----------------------------------------------------------------------------
-- 5) 되돌리기
-- ----------------------------------------------------------------------------
--   REVOKE SELECT ON map.market FROM openapi_svc;
--   DROP TABLE map.market;
