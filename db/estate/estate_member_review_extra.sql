-- ============================================================================
-- 임장 체크리스트 보강 — 주차 점수 · 사진 한 줄 설명
--
--   대상 DB : sjlab  (개발 = 운영 같은 인스턴스)
--   실행    : DB 담당자. 에이전트는 실행하지 않는다.
--   쓰는 곳 : sj-lab-estate 의 /estate/member/reviews  계열
--   상태    : 미실행 (2026-12-02 작성)
--
-- ── 왜 필요한가 ────────────────────────────────────────────────────────────
-- ① **주차**: 임장에서 가장 많이 보는 항목인데 빠져 있었다(교통·학군·소음·관리 넷뿐).
-- ② **사진 설명**: 사진이 여러 장 쌓이면 "이게 어디였지" 가 된다. 한 줄이면 충분하다.
--
-- ── 두 가지를 한 스크립트에 담은 이유 ──────────────────────────────────────
-- 표가 달라도(`estate_review` · `estate_review_file`) **한 번에 실행하는 편이 안전하다** —
-- 나눠 두면 한쪽만 돌아간 상태가 생기고, 서비스가 그 둘을 함께 확인하기 때문이다.
--
-- ── 실행하지 않으면 ────────────────────────────────────────────────────────
-- **오류가 아니라 그 두 가지만 꺼진다.** `GET /estate/member/status` 가
-- `review_extra_ready:false` 로 답하고, 화면이 주차 줄과 사진 설명 칸만 숨긴다.
-- 교통·학군·소음·관리 점수, 한 줄평, 사진·동영상은 **그대로 동작한다.**
-- 60초마다 다시 확인하므로 실행하면 재기동 없이 켜진다.
-- ============================================================================

-- ----------------------------------------------------------------------------
-- 1) 주차 점수
-- ----------------------------------------------------------------------------
ALTER TABLE member.estate_review
    ADD COLUMN IF NOT EXISTS score_parking smallint;

COMMENT ON COLUMN member.estate_review.score_parking IS
    '주차 점수(1~5). 안 매겼으면 null — 0 으로 두면 "최악" 과 "안 봤음" 이 같은 값이 된다';

/*
  **기존 제약 두 개를 다시 만든다.** 컬럼만 더하면
    - 점수 범위 제약(`ck_estate_review_score`)이 주차를 검사하지 않아 7점도 들어가고,
    - 빈 행 금지 제약(`ck_estate_review_not_empty`)이 주차를 세지 않아
      **주차만 매긴 기록이 거부된다.**
  둘 다 CHECK 이라 지우고 다시 거는 것이 가장 단순하다(행을 다시 읽지 않는다).
*/
ALTER TABLE member.estate_review DROP CONSTRAINT IF EXISTS ck_estate_review_score;
ALTER TABLE member.estate_review ADD CONSTRAINT ck_estate_review_score CHECK (
    (score_traffic IS NULL OR score_traffic BETWEEN 1 AND 5)
AND (score_school  IS NULL OR score_school  BETWEEN 1 AND 5)
AND (score_quiet   IS NULL OR score_quiet   BETWEEN 1 AND 5)
AND (score_manage  IS NULL OR score_manage  BETWEEN 1 AND 5)
AND (score_parking IS NULL OR score_parking BETWEEN 1 AND 5)
);

ALTER TABLE member.estate_review DROP CONSTRAINT IF EXISTS ck_estate_review_not_empty;
ALTER TABLE member.estate_review ADD CONSTRAINT ck_estate_review_not_empty CHECK (
    score_traffic IS NOT NULL
 OR score_school  IS NOT NULL
 OR score_quiet   IS NOT NULL
 OR score_manage  IS NOT NULL
 OR score_parking IS NOT NULL
 OR visit_date    IS NOT NULL
 OR btrim(COALESCE(remark, '')) <> ''
);

-- ----------------------------------------------------------------------------
-- 2) 사진·동영상 한 줄 설명
-- ----------------------------------------------------------------------------
ALTER TABLE member.estate_review_file
    ADD COLUMN IF NOT EXISTS caption varchar(200);

COMMENT ON COLUMN member.estate_review_file.caption IS
    '첨부 한 줄 설명(예: 지하주차장 입구). 비우면 null';

-- ----------------------------------------------------------------------------
-- 3) 확인
-- ----------------------------------------------------------------------------
--   SELECT count(*) FROM information_schema.columns
--    WHERE (table_schema='member' AND table_name='estate_review'      AND column_name='score_parking')
--       OR (table_schema='member' AND table_name='estate_review_file' AND column_name='caption');
--   -- 2 가 나오면 끝이다.
--
--   -- 서비스가 보는 상태 — review_extra_ready 가 true 가 되면 화면에 나타난다
--   -- curl "http://localhost:8100/estate/member/status"

-- ----------------------------------------------------------------------------
-- 4) 되돌리기
-- ----------------------------------------------------------------------------
--   ALTER TABLE member.estate_review      DROP COLUMN score_parking;
--   ALTER TABLE member.estate_review_file DROP COLUMN caption;
--   -- 위 CHECK 두 개도 주차 없는 형태로 다시 만들어야 한다.
