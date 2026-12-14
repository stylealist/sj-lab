-- ============================================================================
-- map.library — 전국 도서관 위치
--
--   대상 DB : sjlab  (개발 = 운영 같은 인스턴스)
--   실행    : DB 담당자. 에이전트는 실행하지 않는다.
--   채우는 곳 : sj-lab-scheduler  GET /scheduler/apis/library/list  (cron: 매일 05:10)
--   읽는 곳  : sj-lab-estate  /estate/{propertyType}/map/facilities?kinds=library
--                             /estate/{propertyType}/complexes/{aptSeq}/nearby
--   상태    : 미실행 (2026-12-10 작성)
--
-- ── 왜 필요한가 ────────────────────────────────────────────────────────────
-- 학교·어린이집과 함께 **교육 묶음**을 채운다. 아이가 걸어서 갈 수 있는 도서관이 있는지는
-- 학군 다음으로 자주 보는 조건이다.
--
-- 원천: 공공데이터포털 **전국도서관표준데이터**(지자체·교육청 제공, 15013109).
--   위도·경도(WGS84)가 함께 온다.
--
-- ── 설계에서 조심한 것 ─────────────────────────────────────────────────────
-- * **`library_id` 는 이름 + 좌표**다(원천이 고유번호를 주지 않는다. `map.daycare` 와 같은 규칙).
--   `중앙도서관` 처럼 같은 이름이 전국에 수십 곳이라 이름만으로는 서로를 덮어쓴다.
-- * **장서 수와 좌석 수를 담는다.** 같은 "도서관" 이라도 규모가 크게 다르다 — 작은도서관
--   한 칸과 시립도서관을 같은 점으로 보여 주면 알려 주는 바가 없다.
-- * **명세의 항목 이름에 오타가 있다** — 평일 닫는 시각이 `WEEKDAY_OPER_COLSE_HHMM`
--   (CLOSE 가 아니다). 바로잡힐 수도 있어 수집기가 두 꼴을 함께 후보로 둔다.
-- * **`raw` 를 함께 저장**하고 **좌표는 3857 로** 바꿔 담는다(학교·공원과 같다).
--
-- ── 실행하지 않으면 ────────────────────────────────────────────────────────
-- **오류가 아니라 그 레이어만 안 켜진다**(부동산 서비스가 표 권한을 확인한다).
-- 수집기는 표가 없으면 적재 단계에서 실패하므로 **이 스크립트를 먼저 실행**할 것.
-- ============================================================================

-- ----------------------------------------------------------------------------
-- 1) 표
-- ----------------------------------------------------------------------------
CREATE TABLE IF NOT EXISTS map.library (
    library_id       varchar(200) PRIMARY KEY,              -- 이름@위도,경도 (원천에 고유번호가 없다)
    library_nm       varchar(200) NOT NULL,                 -- 도서관명
    library_se       varchar(60),                           -- 도서관 구분 (공공/작은/전문/대학…)
    ctprvn_nm        varchar(60),                           -- 시도명
    signgu_nm        varchar(60),                           -- 시군구명
    rdnmadr          varchar(300),                          -- 소재지 도로명주소
    close_day        varchar(200),                          -- 휴관일
    weekday_open     varchar(20),                           -- 평일 운영 시작시각
    weekday_close    varchar(20),                           -- 평일 운영 종료시각
    seat_cnt         integer,                               -- 열람 좌석수
    book_cnt         integer,                               -- 자료수 — 도서
    pblictn_cnt      integer,                               -- 자료수 — 연속간행물
    non_book_cnt     integer,                               -- 자료수 — 비도서
    oper_institution varchar(200),                          -- 운영기관명
    phone_number     varchar(60),                           -- 전화번호
    homepage_url     varchar(300),                          -- 홈페이지 주소
    lat              double precision,                      -- 위도 (WGS84, 원천 값 그대로)
    lon              double precision,                      -- 경도 (WGS84, 원천 값 그대로)
    geom             geometry(Point, 3857),                 -- 지도 조회용 좌표 (3857)
    raw              jsonb,                                 -- 원천 응답 한 건 통째로
    reference_date   date,                                  -- 데이터 기준일자
    collected_on     date         DEFAULT CURRENT_DATE,     -- 우리가 받은 날
    created_at       timestamp    DEFAULT CURRENT_TIMESTAMP,
    updated_at       timestamp    DEFAULT CURRENT_TIMESTAMP
);

COMMENT ON TABLE  map.library               IS '전국 도서관 위치(공공데이터포털 전국도서관표준데이터)';
COMMENT ON COLUMN map.library.library_id    IS '이름@위도,경도(소수 4자리). 원천이 고유번호를 주지 않아 이름과 좌표로 만든다';
COMMENT ON COLUMN map.library.book_cnt      IS '장서 수 — 작은도서관과 시립도서관을 가려 보는 데 쓴다';
COMMENT ON COLUMN map.library.weekday_close IS '평일 닫는 시각. 원천 명세의 항목 이름에 오타가 있다(COLSE)';
COMMENT ON COLUMN map.library.geom          IS '3857 좌표. 주변시설 조회가 화면 영역 사각형으로 추린다';

-- ----------------------------------------------------------------------------
-- 2) 인덱스
-- ----------------------------------------------------------------------------
CREATE INDEX IF NOT EXISTS ix_library_geom ON map.library USING gist (geom);
CREATE INDEX IF NOT EXISTS ix_library_se   ON map.library (library_se);

-- ----------------------------------------------------------------------------
-- 3) 권한 — 부동산 서비스는 읽기만
-- ----------------------------------------------------------------------------
GRANT SELECT ON map.library TO openapi_svc;

-- ----------------------------------------------------------------------------
-- 4) 확인
-- ----------------------------------------------------------------------------
--   SELECT count(*) AS 전체, count(geom) AS 좌표있음 FROM map.library;
--   SELECT library_se, count(*) FROM map.library GROUP BY 1 ORDER BY 2 DESC;
--   SELECT library_nm, book_cnt, seat_cnt FROM map.library ORDER BY book_cnt DESC NULLS LAST LIMIT 10;
--   SELECT count(*) FROM map.library WHERE collected_on < CURRENT_DATE - 30;

-- ----------------------------------------------------------------------------
-- 5) 되돌리기
-- ----------------------------------------------------------------------------
--   REVOKE SELECT ON map.library FROM openapi_svc;
--   DROP TABLE map.library;
