-- ============================================================================
-- 임장 기록 보강 — 한 단지에 매물 여러 개
--
--   대상 DB : sjlab  (개발 = 운영 같은 인스턴스)
--   실행    : DB 담당자. 에이전트는 실행하지 않는다.
--   쓰는 곳 : sj-lab-estate 의 /estate/member/reviews 계열
--   먼저    : estate_member_review.sql · estate_member_review_asking.sql
--   상태    : 2026-12-17 실행 확인 — 표 · 옮겨 적기(1건) · CHECK 는 됐고 **시퀀스 권한(4번)만 빠져**
--             저장이 거부됐다. 4번의 시퀀스 GRANT 한 줄을 실행하면 끝난다
--
-- ── 왜 필요한가 ────────────────────────────────────────────────────────────
-- 호가 칸(`estate_member_review_asking.sql`)은 임장 기록 한 줄에 **하나**다. 그런데 현장에서는
-- 한 단지에서 매물을 여러 개 본다 — "101동 12층 15억 2천", "105동 3층 14억 5천" 처럼
-- 동 · 층 · 중개사가 다르다. 지금은 그중 하나만 남기고 나머지는 머리에만 남는다.
--
-- ── 왜 표를 따로 두는가 ────────────────────────────────────────────────────
-- 기록 한 줄 : 매물 여러 개(1:N)라 칸을 늘려서는 담을 수 없다. 기록이 지워지면 매물도
-- 함께 지운다(ON DELETE CASCADE) — 기록 없이 매물만 남으면 어느 화면에서도 보이지 않는다.
--
-- ── 기록 표에 칸 하나를 더하는 까닭 ────────────────────────────────────────
-- 기록 표의 빈 행 금지 제약(`ck_estate_review_not_empty`)은 **다른 표를 볼 수 없다.**
-- 점수 없이 매물만 적은 기록이 흔한데, 그대로 두면 저장하자마자 거부된다(주차 · 호가 칸을
-- 더할 때 겪은 것과 같은 자리). 그래서 기록 표에 매물 수(`listing_count`)를 두고 제약이
-- 그것을 세게 한다. 값은 서비스가 매물을 저장할 때 함께 적는다.
--
-- ── 예전 호가 칸은 어떻게 되는가 ──────────────────────────────────────────
-- 지우지 않는다. 이 스크립트가 **그 값을 매물 한 개로 옮겨 적고**(아래 3번), 서비스는 이 표가
-- 생기면 예전 칸을 읽지 않는다. 그 기록을 다시 저장할 때 예전 칸을 비운다. 되돌릴 때 예전
-- 칸이 남아 있으면 그대로 다시 쓸 수 있다.
--
-- ── 실행하지 않으면 ────────────────────────────────────────────────────────
-- **오류가 아니라 매물이 하나로 묶일 뿐이다.** `GET /estate/member/status` 가
-- `review_listing_ready:false` 로 답하고, 임장 기록 창은 지금처럼 호가를 한 건만 받는다.
-- 점수 · 한 줄평 · 사진 · 비교 · 보고서는 그대로 동작한다. 60초마다 다시 확인하므로
-- 실행하면 재기동 없이 켜진다.
-- ============================================================================

-- ----------------------------------------------------------------------------
-- 1) 표
-- ----------------------------------------------------------------------------
CREATE TABLE IF NOT EXISTS member.estate_review_listing (
    listing_id      bigserial     NOT NULL,
    username        varchar(120)  NOT NULL,
    apt_seq         varchar(20)   NOT NULL,
    -- 창에서 적은 순서. 사람이 위에서부터 적은 순서가 곧 본 순서다
    sort_no         smallint      NOT NULL DEFAULT 0,

    -- 호가(만원)와 그 평형(분양 평형). 평형 없는 호가는 비교할 수 없지만 **필수로 막지 않는다**
    asking_price    bigint,
    asking_pyeong   smallint,
    -- 어느 집인지. "101동" · "12층"(또는 "저층") — 글로 받는다(층을 모르고 "고층" 만 듣는 일이 흔하다)
    dong            varchar(20),
    floor_info      varchar(20),

    -- 이 매물을 보여 준 중개사. 매물마다 다른 경우가 많다
    agent_nm        varchar(60),
    agent_tel       varchar(30),
    agent_memo      varchar(300),

    reg_date        timestamp     NOT NULL DEFAULT now(),
    update_at       timestamp     NOT NULL DEFAULT now(),

    CONSTRAINT pk_estate_review_listing PRIMARY KEY (listing_id),

    CONSTRAINT fk_estate_review_listing_review
        FOREIGN KEY (username, apt_seq)
        REFERENCES member.estate_review (username, apt_seq)
        ON DELETE CASCADE,

    -- 0 원 · 음수 · 자릿수를 잘못 친 값을 막는다(예전 호가 칸과 같은 범위)
    CONSTRAINT ck_estate_review_listing_range CHECK (
        (asking_price  IS NULL OR asking_price  BETWEEN 1 AND 100000000)
    AND (asking_pyeong IS NULL OR asking_pyeong BETWEEN 1 AND 200)
    ),

    -- 아무것도 안 적은 매물은 남기지 않는다
    CONSTRAINT ck_estate_review_listing_not_empty CHECK (
        asking_price IS NOT NULL
     OR asking_pyeong IS NOT NULL
     OR btrim(COALESCE(dong,       '')) <> ''
     OR btrim(COALESCE(floor_info, '')) <> ''
     OR btrim(COALESCE(agent_nm,   '')) <> ''
     OR btrim(COALESCE(agent_tel,  '')) <> ''
     OR btrim(COALESCE(agent_memo, '')) <> ''
    )
);

COMMENT ON TABLE member.estate_review_listing IS
    '임장에서 본 매물(호가 · 동 · 층 · 중개사). 임장 기록 한 줄에 여러 개다';

CREATE INDEX IF NOT EXISTS ix_estate_review_listing_review
    ON member.estate_review_listing (username, apt_seq, sort_no);

-- ----------------------------------------------------------------------------
-- 2) 기록 표 — 매물 수 칸과 빈 행 금지 제약
-- ----------------------------------------------------------------------------
ALTER TABLE member.estate_review
    ADD COLUMN IF NOT EXISTS listing_count smallint NOT NULL DEFAULT 0;

COMMENT ON COLUMN member.estate_review.listing_count IS
    '이 기록에 적은 매물 수(estate_review_listing). 빈 행 금지 제약이 다른 표를 볼 수 없어 여기에 센다';

ALTER TABLE member.estate_review DROP CONSTRAINT IF EXISTS ck_estate_review_not_empty;
ALTER TABLE member.estate_review ADD CONSTRAINT ck_estate_review_not_empty CHECK (
    score_traffic IS NOT NULL
 OR score_school  IS NOT NULL
 OR score_quiet   IS NOT NULL
 OR score_manage  IS NOT NULL
 OR score_parking IS NOT NULL
 OR visit_date    IS NOT NULL
 OR asking_price  IS NOT NULL
 OR listing_count > 0
 OR btrim(COALESCE(remark,     '')) <> ''
 OR btrim(COALESCE(agent_nm,   '')) <> ''
 OR btrim(COALESCE(agent_tel,  '')) <> ''
 OR btrim(COALESCE(agent_memo, '')) <> ''
);

-- ----------------------------------------------------------------------------
-- 3) 예전 호가 칸을 매물 한 개로 옮긴다
-- ----------------------------------------------------------------------------
-- 이미 매물이 있는 기록은 건너뛴다(두 번 실행해도 두 벌이 생기지 않는다).
INSERT INTO member.estate_review_listing
       (username, apt_seq, sort_no, asking_price, asking_pyeong,
        agent_nm, agent_tel, agent_memo, reg_date, update_at)
SELECT v.username, v.apt_seq, 0, v.asking_price, v.asking_pyeong,
       NULLIF(btrim(v.agent_nm), ''), NULLIF(btrim(v.agent_tel), ''),
       NULLIF(btrim(v.agent_memo), ''), v.update_at, v.update_at
  FROM member.estate_review v
 WHERE (v.asking_price IS NOT NULL OR v.asking_pyeong IS NOT NULL
        OR btrim(COALESCE(v.agent_nm,   '')) <> ''
        OR btrim(COALESCE(v.agent_tel,  '')) <> ''
        OR btrim(COALESCE(v.agent_memo, '')) <> '')
   AND NOT EXISTS (SELECT 1 FROM member.estate_review_listing l
                    WHERE l.username = v.username AND l.apt_seq = v.apt_seq);

UPDATE member.estate_review v
   SET listing_count = (SELECT count(*) FROM member.estate_review_listing l
                         WHERE l.username = v.username AND l.apt_seq = v.apt_seq);

-- ----------------------------------------------------------------------------
-- 4) 권한
-- ----------------------------------------------------------------------------
-- bigserial 이라 시퀀스 권한도 함께 줘야 한다(없으면 INSERT 가 거부된다).
GRANT SELECT, INSERT, UPDATE, DELETE ON member.estate_review_listing TO openapi_svc;
GRANT USAGE, SELECT ON SEQUENCE member.estate_review_listing_listing_id_seq TO openapi_svc;

-- ----------------------------------------------------------------------------
-- 5) 확인
-- ----------------------------------------------------------------------------
--   SELECT count(*) FROM member.estate_review_listing;            -- 옮긴 매물 수(2026-12-17 기준 1)
--   SELECT apt_seq, listing_count FROM member.estate_review;      -- 옮긴 기록은 1
--
--   -- 서비스가 보는 상태 — review_listing_ready 가 true 가 되면 화면에 나타난다
--   -- curl "http://localhost:8100/estate/member/status"

-- ----------------------------------------------------------------------------
-- 6) 되돌리기
-- ----------------------------------------------------------------------------
--   DROP TABLE member.estate_review_listing;
--   -- 빈 행 금지 제약을 listing_count 없는 꼴(estate_member_review_asking.sql)로 다시 건 뒤
--   ALTER TABLE member.estate_review DROP COLUMN listing_count;
--   -- 예전 호가 칸은 지우지 않았으므로, 다시 저장하지 않은 기록은 그대로 돌아온다.
