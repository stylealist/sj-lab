-- ============================================================================
-- map.traffic_vms — 도로전광표지(VMS)에 지금 떠 있는 문구
--
--   대상 DB : sjlab  (개발 = 운영 같은 인스턴스)
--   실행    : **DB 담당자**(프로젝트 규칙). 에이전트는 실행하지 않는다
--   쓰는 곳 : sj-lab-scheduler(적재) · sj-lab-estate(조회, 부동산 지도 "교통" 묶음)
--   상태    : 미실행
--
-- ── 원천 ───────────────────────────────────────────────────────────────────
-- ITS 국가교통정보센터 **도로전광표지**(`GET https://openapi.its.go.kr:9443/vmsInfo`).
-- **CCTV 와 같은 ITS 키**를 쓴다 — 활용신청 같은 사람 손이 필요 없다(2026-12-10 확인).
-- 전국 **3,132건**, 좌표 **100%**.
--
-- ── 왜 이것이 "소통정보" 구실을 하는가 ─────────────────────────────────────
-- ITS 의 진짜 소통정보(`trafficInfo`)는 **링크별 속도**를 주는데 **좌표가 없다** —
-- 도로 모양은 표준노드링크(로그인 자료실의 파일)에만 있어 지도에 그릴 수가 없다.
-- 반면 전광판 문구는 **좌표와 함께** 오고, 내용이 바로 소통 상황이다
-- ("북대구 부근 정체 1,2차로 사고" · "독립기념관-안성 차로교대 작업").
--
-- ── 한 전광판에 문구가 여러 개다 ───────────────────────────────────────────
-- 3,132줄 중 **925개 전광판이 문구를 둘 이상** 띄우고 있다. 그래서 열쇠는
-- `(vms_id, message_no)` 두 칸이고(이 조합은 유일함을 확인했다: 3,132/3,132),
-- **지도에 찍을 때는 전광판 하나로 묶어** 문구를 이어 붙인다 — 같은 자리에 점을
-- 여러 개 찍으면 겹쳐서 읽히지 않는다.
--
-- ── 이 표의 성격: **지금 이 순간**이다 ─────────────────────────────────────
-- 문구는 수시로 바뀐다. 수집기가 **10분마다** 전국을 다시 받고 **이번에 안 온 행은
-- 지운다.** 화면 팝업에는 **"받은 시각"** 을 함께 적는다 — 몇 시 기준인지 모르면
-- 지금 상황으로 읽힌다.
--
-- ── 시각은 한국 시간이다 ───────────────────────────────────────────────────
-- `collected_at` 은 수집기가 **한국 시간으로 못 박아** 넣는다. 이 값이 화면 팝업의
-- "받은 시각" 으로 그대로 보이는데, 서버 시간대가 UTC 면 9시간 전으로 찍혀 보는 사람이
-- "수집이 멈췄나" 로 읽는다.
--
-- ── 실행 전에는 ────────────────────────────────────────────────────────────
-- 오류가 아니라 **그 종류만 조용히 빠진다**(`facilityKinds` 에서 빠지고 단추가 안 뜬다).
-- ============================================================================

CREATE TABLE IF NOT EXISTS map.traffic_vms (
    vms_id        varchar(40)  NOT NULL,
    message_no    varchar(10)  NOT NULL,
    message       text,
    road_grad     varchar(30),              -- 도로 등급 코드
    road_name     varchar(200),
    route_no      varchar(30),
    road_drc_type varchar(30),
    source_at     timestamp,                -- 원천이 적어 준 문구 생성 시각
    lat           double precision,
    lon           double precision,
    geom          geometry(Point, 3857),
    raw           jsonb,
    collected_at  timestamp DEFAULT CURRENT_TIMESTAMP,
    PRIMARY KEY (vms_id, message_no)
);

CREATE INDEX IF NOT EXISTS ix_traffic_vms_geom      ON map.traffic_vms USING gist (geom);
CREATE INDEX IF NOT EXISTS ix_traffic_vms_collected ON map.traffic_vms (collected_at);

COMMENT ON TABLE  map.traffic_vms            IS 'ITS 도로전광표지 문구. 10분마다 전국을 통째로 갈아끼운다';
COMMENT ON COLUMN map.traffic_vms.message_no IS '한 전광판이 문구를 여러 개 띄운다(925개 전광판). 지도에서는 묶어서 보여 준다';
COMMENT ON COLUMN map.traffic_vms.collected_at IS '이 행을 마지막으로 받은 시각. 이번 수집에 안 온 행은 지운다';

GRANT SELECT ON map.traffic_vms TO openapi_svc;

-- ----------------------------------------------------------------------------
-- 확인
-- ----------------------------------------------------------------------------
--   SELECT count(*) AS 문구, count(DISTINCT vms_id) AS 전광판, max(collected_at) AS 마지막수집
--     FROM map.traffic_vms;
