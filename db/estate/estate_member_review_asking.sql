-- ============================================================================
-- 임장 기록 보강 — 호가와 중개사
--
--   대상 DB : sjlab  (개발 = 운영 같은 인스턴스)
--   실행    : DB 담당자. 에이전트는 실행하지 않는다.
--   쓰는 곳 : sj-lab-estate 의 /estate/member/reviews 계열
--   상태    : 2026-12-16 실행 확인 (서비스가 재기동 없이 review_asking_ready:true 로 바뀜)
--
-- ── 왜 필요한가 ────────────────────────────────────────────────────────────
-- 지금 노트에 담기는 가격은 **실거래가뿐**이고 이것은 이미 지나간 값이다. 정작 현장에서
-- 듣는 "지금 부르는 값은 15억 2천, 급매는 14억 8천" 은 적을 칸이 없어 머리에만 남는다.
-- 임장에서 실제로 얻는 정보가 노트에 들어오지 않는 셈이다.
--
-- 호가를 적어 두면 비교 창에서 **실거래 평균 옆에 내가 들은 값**이 선다. 그때부터
-- 비교가 지금 살 수 있는 값으로 바뀐다.
--
-- ── 왜 평형을 함께 적는가 ──────────────────────────────────────────────────
-- 한 단지에 24평·34평이 있어 **평형 없는 호가는 비교할 수 없다.** 목표가에 평형을 함께
-- 적는 것과 같은 까닭이다(단지 전체에 금액을 걸면 작은 평형 때문에 늘 도달한다).
-- 값은 다른 조회와 같은 **분양 평형**이다.
--
-- ── 왜 새 표가 아닌가 ──────────────────────────────────────────────────────
-- 호가는 "그 단지를 보고 와서 적는 것" 이라 임장 기록과 한 몸이다. 표를 나누면 같은
-- 날 적은 것이 두 군데로 갈라지고 화면도 두 번 묻는다. 한 단지에서 여러 매물을 적는
-- 일(동·층별)은 기록 자체를 1:N 으로 바꾸는 별도 작업이다.
--
-- ── 실행하지 않으면 ────────────────────────────────────────────────────────
-- **오류가 아니라 호가 칸만 꺼진다.** `GET /estate/member/status` 가
-- `review_asking_ready:false` 로 답하고 화면이 호가·중개사 영역만 숨긴다.
-- 점수·한 줄평·사진·비교·보고서는 **그대로 동작한다.** 60초마다 다시 확인하므로
-- 실행하면 재기동 없이 켜진다.
-- ============================================================================

-- ----------------------------------------------------------------------------
-- 1) 칸
-- ----------------------------------------------------------------------------
ALTER TABLE member.estate_review
    ADD COLUMN IF NOT EXISTS asking_price  bigint,
    ADD COLUMN IF NOT EXISTS asking_pyeong smallint,
    ADD COLUMN IF NOT EXISTS agent_nm      varchar(60),
    ADD COLUMN IF NOT EXISTS agent_tel     varchar(30),
    ADD COLUMN IF NOT EXISTS agent_memo    varchar(300);

COMMENT ON COLUMN member.estate_review.asking_price IS
    '중개사에게 들은 호가(만원). 실거래가와 다른 값이라 따로 둔다';
COMMENT ON COLUMN member.estate_review.asking_pyeong IS
    '그 호가가 몇 평짜리인지(분양 평형). 평형 없는 호가는 비교할 수 없다';
COMMENT ON COLUMN member.estate_review.agent_nm IS
    '중개사무소 이름. 다시 연락할 때 쓴다';
COMMENT ON COLUMN member.estate_review.agent_tel IS
    '중개사 연락처';
COMMENT ON COLUMN member.estate_review.agent_memo IS
    '중개사에게 들은 말(급매 사정·수리 상태 등). 내 느낌은 한 줄평에 적는다';

/*
  **기존 제약 하나를 다시 만든다.** 칸만 더하면 빈 행 금지 제약
  (`ck_estate_review_not_empty`)이 호가를 세지 않아 **호가만 적은 기록이 거부된다.**
  주차 점수를 더할 때 겪은 것과 같은 자리다.

  점수 범위 제약(`ck_estate_review_score`)은 건드리지 않는다 — 호가는 1~5 가 아니라
  범위가 전혀 다르다. 호가·평형은 아래에 제 몫의 제약을 따로 건다.
*/
ALTER TABLE member.estate_review DROP CONSTRAINT IF EXISTS ck_estate_review_not_empty;
ALTER TABLE member.estate_review ADD CONSTRAINT ck_estate_review_not_empty CHECK (
    score_traffic IS NOT NULL
 OR score_school  IS NOT NULL
 OR score_quiet   IS NOT NULL
 OR score_manage  IS NOT NULL
 OR score_parking IS NOT NULL
 OR visit_date    IS NOT NULL
 OR asking_price  IS NOT NULL
 OR btrim(COALESCE(remark,     '')) <> ''
 OR btrim(COALESCE(agent_nm,   '')) <> ''
 OR btrim(COALESCE(agent_tel,  '')) <> ''
 OR btrim(COALESCE(agent_memo, '')) <> ''
);

/*
  **0 원 호가와 음수를 막는다.** 화면에서 지우면 서비스가 null 로 넣는다 — 0 이 들어오면
  "0원에 나왔다" 라는 틀린 정보가 그대로 쌓인다. 위는 1조(1억만원)로 둔다.
  평형은 1~200 이다(국내에 200평 넘는 아파트 분양 평형은 사실상 없다).
*/
ALTER TABLE member.estate_review DROP CONSTRAINT IF EXISTS ck_estate_review_asking;
ALTER TABLE member.estate_review ADD CONSTRAINT ck_estate_review_asking CHECK (
    (asking_price  IS NULL OR asking_price  BETWEEN 1 AND 100000000)
AND (asking_pyeong IS NULL OR asking_pyeong BETWEEN 1 AND 200)
);

-- ----------------------------------------------------------------------------
-- 2) 확인
-- ----------------------------------------------------------------------------
--   SELECT count(*) FROM information_schema.columns
--    WHERE table_schema = 'member' AND table_name = 'estate_review'
--      AND column_name IN ('asking_price','asking_pyeong','agent_nm','agent_tel','agent_memo');
--   -- 5 가 나오면 끝이다.
--
--   -- 서비스가 보는 상태 — review_asking_ready 가 true 가 되면 화면에 나타난다
--   -- curl "http://localhost:8100/estate/member/status"

-- ----------------------------------------------------------------------------
-- 3) 되돌리기
-- ----------------------------------------------------------------------------
--   ALTER TABLE member.estate_review
--       DROP COLUMN asking_price, DROP COLUMN asking_pyeong,
--       DROP COLUMN agent_nm, DROP COLUMN agent_tel, DROP COLUMN agent_memo;
--   -- 빈 행 금지 제약도 호가 없는 형태로 다시 만들어야 한다.
--   ALTER TABLE member.estate_review DROP CONSTRAINT IF EXISTS ck_estate_review_asking;
