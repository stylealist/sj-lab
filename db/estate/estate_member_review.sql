-- ============================================================================
-- 임장 체크리스트 — 단지를 직접 보고 매긴 내 점수
--
--   대상 DB : sjlab  (개발 = 운영 같은 인스턴스)
--   실행    : DB 담당자. 에이전트는 실행하지 않는다.
--   쓰는 곳 : sj-lab-estate 의 /estate/member/reviews
--   상태    : 2026-12-01 실행 완료 (재기동 없이 `review_ready:true` 로 바뀐 것 확인)
--
-- ── 왜 필요한가 ────────────────────────────────────────────────────────────
-- 지금 있는 **메모**(`member.estate_note`)는 자유 글이라 **단지끼리 비교가 안 된다.**
-- "주차 빡빡함" 과 "역까지 7분" 을 나란히 놓아도 어느 단지가 나은지 읽히지 않는다.
-- 점수를 붙이면 비교가 된다 — 그리고 비교 창(`ComplexCompare.js`)이 이미 있다.
--
--   가격·거래는 공공데이터(객관) · 점수는 내가 가 보고 매긴 것(주관)
--   둘을 한 화면에 나란히 놓는 것이 이 표의 목적이다.
--
-- ── 왜 항목을 컬럼으로 두는가 ──────────────────────────────────────────────
-- JSON 한 칸에 담으면 **정렬·평균·비교가 안 된다.** 이 표의 존재 이유가 비교라서
-- 항목을 컬럼으로 고정했다. 항목을 늘리려면 컬럼을 더하고 **서비스의 확인 개수
-- (`MemberService.reviewColumnsReady`)도 함께 고칠 것** — 일부만 있는 상태로 질의하면
-- 목록 전체가 오류가 된다(목표가 컬럼에서 겪은 규칙과 같다).
--
-- ── 실행하지 않으면 ────────────────────────────────────────────────────────
-- **오류가 아니라 그 기능만 꺼진다.** `GET /estate/member/status` 가
-- `review_ready:false` 로 답하고 화면이 임장 기록 영역을 숨긴다. 관심 단지·메모·
-- 목표가·지도는 전혀 영향이 없다. 60초마다 다시 확인하므로 실행하면 재기동 없이 켜진다.
-- ============================================================================

-- ----------------------------------------------------------------------------
-- 1) 표
-- ----------------------------------------------------------------------------
-- 단지 하나에 기록 하나다(메모와 같은 규칙). 여러 번 가 봤다면 마지막 방문으로 고친다 —
-- 방문 이력을 쌓으면 화면에 목록이 또 하나 생기고, 사람들이 원하는 것은 "지금 이 단지를
-- 어떻게 보고 있나" 하나다.
CREATE TABLE IF NOT EXISTS member.estate_review (
    username        varchar(120)  NOT NULL,
    apt_seq         varchar(20)   NOT NULL,
    property_type   varchar(10)   NOT NULL DEFAULT 'apt',

    -- 1~5점. **안 매긴 항목은 null** 이다(0 이 아니다) — 0 으로 두면 "최악" 과
    -- "안 봤음" 이 같은 값이 되어 평균이 깎인다.
    score_traffic   smallint,                 -- 교통
    score_school    smallint,                 -- 학군
    score_quiet     smallint,                 -- 소음(조용할수록 높다)
    score_manage    smallint,                 -- 관리 상태

    visit_date      date,                     -- 다녀온 날
    remark          varchar(300),             -- 한 줄평

    reg_date        timestamp     NOT NULL DEFAULT now(),
    update_at       timestamp     NOT NULL DEFAULT now(),

    CONSTRAINT pk_estate_review PRIMARY KEY (username, apt_seq),

    -- 1~5 를 벗어난 값은 화면 버그다. DB 에서도 막아 둔다.
    CONSTRAINT ck_estate_review_score CHECK (
        (score_traffic IS NULL OR score_traffic BETWEEN 1 AND 5)
    AND (score_school  IS NULL OR score_school  BETWEEN 1 AND 5)
    AND (score_quiet   IS NULL OR score_quiet   BETWEEN 1 AND 5)
    AND (score_manage  IS NULL OR score_manage  BETWEEN 1 AND 5)
    ),

    -- **전부 빈 행을 만들지 않는다.** 화면에서 모두 지우면 서비스가 행을 삭제한다
    -- (메모와 같은 규칙: 사람들은 "삭제" 를 찾지 않고 내용을 비운다).
    CONSTRAINT ck_estate_review_not_empty CHECK (
        score_traffic IS NOT NULL
     OR score_school  IS NOT NULL
     OR score_quiet   IS NOT NULL
     OR score_manage  IS NOT NULL
     OR visit_date    IS NOT NULL
     OR btrim(COALESCE(remark, '')) <> ''
    )
);

COMMENT ON TABLE member.estate_review IS
    '임장 체크리스트. 단지 하나에 기록 하나. 안 매긴 항목은 null(0 아님)';

-- 마이페이지 목록이 "최근 고친 순" 으로 읽는다. 한 사람의 행이 수백 개를 넘지 않아
-- 기본키만으로도 충분하지만, 정렬이 매번 도는 자리라 함께 둔다.
CREATE INDEX IF NOT EXISTS ix_estate_review_user_updated
    ON member.estate_review (username, update_at DESC);

-- ----------------------------------------------------------------------------
-- 2) 권한
-- ----------------------------------------------------------------------------
-- `estate_member.sql` 의 ALTER DEFAULT PRIVILEGES 로 이미 따라붙었을 수 있지만,
-- **표를 만든 계정이 다르면 따라붙지 않는다.** 명시해 두는 편이 안전하다.
GRANT SELECT, INSERT, UPDATE, DELETE ON member.estate_review TO openapi_svc;

-- ----------------------------------------------------------------------------
-- 3) 확인
-- ----------------------------------------------------------------------------
--   SELECT count(*) FROM information_schema.tables
--    WHERE table_schema = 'member' AND table_name = 'estate_review';   -- 1 이면 끝
--
--   -- 서비스가 보는 상태 — review_ready 가 true 가 되면 화면에 나타난다
--   -- curl "http://localhost:8100/estate/member/status"

-- ----------------------------------------------------------------------------
-- 4) 되돌리기
-- ----------------------------------------------------------------------------
--   DROP TABLE member.estate_review;
