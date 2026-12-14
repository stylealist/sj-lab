-- ============================================================================
-- map.traffic_event — 실시간 도로 돌발상황(사고 · 공사 · 통제 · 기상)
--
--   대상 DB : sjlab  (개발 = 운영 같은 인스턴스)
--   실행    : **DB 담당자**(프로젝트 규칙). 에이전트는 실행하지 않는다
--   쓰는 곳 : sj-lab-scheduler(적재) · sj-lab-estate(조회, 부동산 지도 "교통" 묶음)
--   상태    : 미실행
--
-- ── 원천 ───────────────────────────────────────────────────────────────────
-- ITS 국가교통정보센터 **돌발정보**(`GET https://openapi.its.go.kr:9443/eventInfo`).
-- **이미 쓰고 있는 ITS 키를 그대로 쓴다** — CCTV 를 받는 그 키다. 그래서 공공데이터포털
-- 활용신청 같은 사람 손이 **필요 없다**(2026-12-10 실제 호출로 확인).
--
-- 전국 한 번 호출로 **397건**, 좌표는 **100%** 들어 있다. 종류는 공사 186 · 기상 154 ·
-- 기타돌발 20 · 교통사고 14 · 기타 13 · 재난 10 이고, 도로는 고속도로 298 · 국도 63 ·
-- 시군도 24 · 기타 10 · 지방도 2 다.
--
-- ── 이 표의 성격: **지금 이 순간**이다 ─────────────────────────────────────
-- 다른 지도 표(학교 · 공원 · 병원)는 "거기 그것이 있다" 는 사실이라 하루 한 번 받으면
-- 되지만, 이것은 **사고가 나면 생기고 끝나면 사라진다.** 그래서
--
--   * 수집기가 **10분마다** 전국을 통째로 다시 받아 **이번에 안 온 행은 지운다**
--     (`collected_at` 이 이번 수집 시각보다 이른 행 삭제). 끝난 사고가 지도에 남으면
--     **틀린 정보**가 된다.
--   * 수집기가 멈추면 표가 그대로 굳는다. 그래서 화면 팝업에 **"받은 시각"** 을 함께
--     적는다 — 몇 시 기준인지 모르면 지금 상황으로 읽힌다.
--
-- ── 열쇠 ───────────────────────────────────────────────────────────────────
-- **원천에 식별자가 없다.** 그래서 링크·시작시각·종류·좌표를 이어 붙여 만든다
-- (공원에서 관리번호가 겹쳐 751곳이 사라진 일을 겪고 난 뒤의 방식이다).
-- 같은 사건이 다음 수집에도 오면 **같은 열쇠**라 행이 늘지 않고 `collected_at` 만 바뀐다.
--
-- ── 시각은 한국 시간이다 ───────────────────────────────────────────────────
-- `collected_at` 은 수집기가 **한국 시간으로 못 박아** 넣는다. 이 값이 화면 팝업의
-- "받은 시각" 으로 그대로 보이는데, 서버 시간대가 UTC 면 9시간 전으로 찍혀 보는 사람이
-- "수집이 멈췄나" 로 읽는다.
--
-- ── 실행 전에는 ────────────────────────────────────────────────────────────
-- 오류가 아니라 **그 종류만 조용히 빠진다** — `GET /estate/status` 의 `facilityKinds`
-- 에서 빠지고 화면이 단추를 그리지 않는다(60초마다 다시 보므로 재기동 불필요).
-- ============================================================================

CREATE TABLE IF NOT EXISTS map.traffic_event (
    event_key         varchar(200) PRIMARY KEY,
    road_type         varchar(30),              -- 고속도로 / 국도 / 지방도 / 시군도 / 기타
    event_type        varchar(60),              -- 공사 / 기상 / 교통사고 / 재난 / 기타돌발 / 기타
    event_detail_type varchar(100),             -- 강우 · 시설물보수작업 · 차량증가/정체 …
    road_name         varchar(200),
    road_no           varchar(30),
    road_drc_type     varchar(30),              -- 기점 / 종점
    lanes_block_type  varchar(60),              -- 차로 통제 방식
    lanes_blocked     varchar(60),              -- 통제된 차로
    message           text,                     -- 안내 문구("빗길"주의 …)
    start_at          timestamp,
    end_at            timestamp,
    link_id           varchar(40),
    lat               double precision,
    lon               double precision,
    geom              geometry(Point, 3857),
    raw               jsonb,
    collected_at      timestamp DEFAULT CURRENT_TIMESTAMP
);

-- 화면 영역(bbox)으로 자르는 조회라 공간 인덱스가 핵심이다
CREATE INDEX IF NOT EXISTS ix_traffic_event_geom ON map.traffic_event USING gist (geom);
-- 수집 끝에 "이번에 안 온 행 지우기" 를 하므로 이 칸으로도 찾는다
CREATE INDEX IF NOT EXISTS ix_traffic_event_collected ON map.traffic_event (collected_at);

COMMENT ON TABLE  map.traffic_event           IS 'ITS 돌발정보(사고·공사·통제·기상). 10분마다 전국을 통째로 갈아끼운다';
COMMENT ON COLUMN map.traffic_event.event_key IS '원천에 식별자가 없어 링크·시작시각·종류·좌표로 만든 열쇠';
COMMENT ON COLUMN map.traffic_event.collected_at IS '이 행을 마지막으로 받은 시각. 이번 수집에 안 온 행은 지운다';

-- 부동산 서비스 계정이 읽을 수 있어야 한다(학교·공원과 같다)
GRANT SELECT ON map.traffic_event TO openapi_svc;

-- ----------------------------------------------------------------------------
-- 확인
-- ----------------------------------------------------------------------------
--   SELECT count(*) AS 전체, count(geom) AS 좌표있음, max(collected_at) AS 마지막수집
--     FROM map.traffic_event;
--
--   SELECT event_type, count(*) FROM map.traffic_event GROUP BY 1 ORDER BY 2 DESC;
