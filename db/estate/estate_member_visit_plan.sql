-- ============================================================================
-- 임장 계획 — 가 볼 단지와 날짜를 미리 적어 두는 표
--
--   대상 DB : sjlab  (개발 = 운영 같은 인스턴스)
--   실행    : DB 담당자. 에이전트는 실행하지 않는다.
--   쓰는 곳 : sj-lab-estate 의 /estate/member/plans
--   상태    : 2026-12-15 실행 완료 (재기동 없이 `plan_ready:true` 로 바뀐 것 확인)
--
-- ── 왜 필요한가 ────────────────────────────────────────────────────────────
-- 지금은 **다녀온 뒤**에만 적을 수 있다(`member.estate_review`). 후보를 고르고 나면
-- "이번 주말에 이 세 곳을 본다" 를 적을 자리가 없어 노트가 거기서 끊긴다.
--
--   후보 고르기 → 담기 → 기다리기 → [가 볼 날 정하기] → 가 보기 → 비교 → 정하기
--                                     ↑ 이 표가 채우는 칸
--
-- 현장에서 폰으로 "오늘 갈 곳" 을 열고, 보고 나서 그 자리에서 점수를 매긴다.
--
-- ── 왜 관심 단지에 컬럼을 더하지 않는가 ────────────────────────────────────
-- 목표가(`estate_favorite.target_*`)는 단지 하나에 하나라 컬럼으로 뒀다. 계획은 다르다 —
-- **같은 단지를 여러 날 볼 수 있고**(낮에 한 번, 밤에 한 번), 지난 계획을 남겨 둬야
-- "언제 다녀왔더라" 를 알 수 있다. 1:N 이므로 표를 따로 만든다.
--
-- ── 왜 상태를 글자로 두는가 ────────────────────────────────────────────────
-- `PLANNED`(갈 예정) · `DONE`(다녀옴) · `CANCELED`(취소) 셋뿐이다. 날짜만 보고
-- "지났으니 다녀온 것" 으로 치면 **비가 와서 못 간 날**과 구분되지 않는다.
--
-- ── 실행하지 않으면 ────────────────────────────────────────────────────────
-- **오류가 아니라 그 기능만 꺼진다.** `GET /estate/member/status` 가
-- `plan_ready:false` 로 답하고 화면이 임장 계획 탭과 "가 볼 날 정하기" 를 숨긴다.
-- 관심 단지·메모·목표가·임장 기록·지도는 전혀 영향이 없다. 60초마다 다시 확인하므로
-- 실행하면 재기동 없이 켜진다.
-- ============================================================================

-- ----------------------------------------------------------------------------
-- 1) 표
-- ----------------------------------------------------------------------------
CREATE TABLE IF NOT EXISTS member.estate_visit_plan (
    plan_id         bigserial     NOT NULL,
    username        varchar(120)  NOT NULL,
    apt_seq         varchar(20)   NOT NULL,
    property_type   varchar(10)   NOT NULL DEFAULT 'apt',

    -- 가 볼 날. **필수다** — 날짜 없는 계획은 관심 단지와 다를 것이 없다.
    plan_date       date          NOT NULL,
    -- 시간은 선택이다(`14:30`). 몇 시에 보는지가 중요한 단지가 있다(해 드는 방향·소음).
    plan_time       varchar(5),

    -- 갈 예정 / 다녀옴 / 취소
    plan_status     varchar(10)   NOT NULL DEFAULT 'PLANNED',

    -- 가기 전에 적어 두는 것("관리사무소에 주차 물어보기"). 다녀온 뒤 느낌은
    -- 임장 기록(`estate_review`)에 적는다 — 여기에 또 두면 어디에 적었는지 헷갈린다.
    memo            varchar(300),

    reg_date        timestamp     NOT NULL DEFAULT now(),
    update_at       timestamp     NOT NULL DEFAULT now(),

    CONSTRAINT pk_estate_visit_plan PRIMARY KEY (plan_id),

    -- 같은 단지를 같은 날 두 번 적는 것은 실수다(시간이 다르면 메모로 적는다).
    CONSTRAINT uq_estate_visit_plan_day
        UNIQUE (username, apt_seq, plan_date),

    CONSTRAINT ck_estate_visit_plan_status
        CHECK (plan_status IN ('PLANNED', 'DONE', 'CANCELED')),

    -- `14:30` 꼴만 받는다. 화면이 보내는 값이라 DB 에서도 막아 둔다.
    CONSTRAINT ck_estate_visit_plan_time
        CHECK (plan_time IS NULL OR plan_time ~ '^([01][0-9]|2[0-3]):[0-5][0-9]$')
);

COMMENT ON TABLE member.estate_visit_plan IS
    '임장 계획. 같은 단지를 여러 날 볼 수 있어 1:N 이다. 상태는 PLANNED/DONE/CANCELED';

-- 화면이 늘 "가까운 날 먼저" 로 읽는다.
CREATE INDEX IF NOT EXISTS ix_estate_visit_plan_user_date
    ON member.estate_visit_plan (username, plan_date);

-- ----------------------------------------------------------------------------
-- 2) 권한
-- ----------------------------------------------------------------------------
-- `estate_member.sql` 의 ALTER DEFAULT PRIVILEGES 로 따라붙었을 수 있지만,
-- **표를 만든 계정이 다르면 따라붙지 않는다.** 명시해 두는 편이 안전하다.
-- bigserial 이라 시퀀스 권한도 함께 줘야 한다(없으면 INSERT 가 거부된다).
GRANT SELECT, INSERT, UPDATE, DELETE ON member.estate_visit_plan TO openapi_svc;
GRANT USAGE, SELECT ON SEQUENCE member.estate_visit_plan_plan_id_seq TO openapi_svc;

-- ----------------------------------------------------------------------------
-- 3) 확인
-- ----------------------------------------------------------------------------
--   SELECT count(*) FROM information_schema.tables
--    WHERE table_schema = 'member' AND table_name = 'estate_visit_plan';   -- 1 이면 끝
--
--   -- 서비스가 보는 상태 — plan_ready 가 true 가 되면 화면에 나타난다
--   -- curl "http://localhost:8100/estate/member/status"

-- ----------------------------------------------------------------------------
-- 4) 되돌리기
-- ----------------------------------------------------------------------------
--   DROP TABLE member.estate_visit_plan;
