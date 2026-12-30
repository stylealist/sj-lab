-- ============================================================================
-- 임장 보고서 같이 보기 — 링크로 공유한 보고서
--
--   대상 DB : sjlab  (개발 = 운영 같은 인스턴스)
--   실행    : DB 담당자. 에이전트는 실행하지 않는다.
--   쓰는 곳 : sj-lab-estate 의 /estate/member/shares 계열(만들기 · 목록 · 끄기)과
--             /estate/share/{token}(링크를 받은 사람이 로그인 없이 본다)
--   먼저    : estate_member.sql · estate_member_review.sql
--   상태    : 2026-12-30 작성 · 같은 날 실행 확인(표 · openapi_svc 권한 · 시퀀스 권한)
--
-- ── 왜 필요한가 ────────────────────────────────────────────────────────────
-- 임장 보고서는 PDF 로 저장해 파일을 건네야만 남에게 보여 줄 수 있었다. 같이 집을 보러 다니는
-- 가족 · 친구는 sj-lab 계정이 없는 경우가 많아, 사이트에서 함께 볼 길이 없었다.
-- 링크 하나를 보내면 계정 없이 보고서를 볼 수 있게 한다(2026-12-30 사용자 결정: 링크가 있는
-- 누구나 · 사진 · 중개사 · 메모까지 모두 · 끌 때까지 열어 둠).
--
-- ── 무엇을 담는가 ──────────────────────────────────────────────────────────
-- 링크 주인(username)과 담은 단지 목록(items)만 담는다. **점수 · 사진 · 메모는 복사하지 않는다**
-- — 링크를 열 때마다 주인의 지금 기록을 읽는다. 그래서 기록을 고치면 링크에도 바로 반영되고,
-- 기록을 지우면 링크에서도 빠진다. items 에는 단지 이름 · 동네 · 지번 · 준공 연도처럼 머리말에
-- 쓰는 글만 있다(만들 때 화면이 들고 있던 값).
--
-- ── 링크 값(share_token) ───────────────────────────────────────────────────
-- 서버가 24바이트 난수로 만든 32자 글자다. 짐작해서 맞힐 수 없다. 주인이 목록에서 다시 복사할
-- 수 있어야 해서 원문으로 둔다(공개 API 키의 key_plain 과 같은 판단).
--
-- ── 끄기 ───────────────────────────────────────────────────────────────────
-- 지우지 않고 revoked_at 을 적는다. 꺼진 링크는 "꺼진 링크입니다" 로 답하고 다시 켜지 않는다
-- (다시 나누려면 새 링크를 만든다 — 한 번 끈 주소가 되살아나면 끈 뜻이 없어진다).
--
-- ── 실행하지 않으면 ────────────────────────────────────────────────────────
-- 오류가 아니라 공유 버튼만 숨는다. `GET /estate/member/status` 가 `share_ready:false` 로 답한다.
-- 보고서 뽑기 · 비교 · 임장 기록은 그대로 동작한다. 60초마다 다시 확인하므로 실행하면 재기동 없이
-- 켜진다.
-- ============================================================================

-- ----------------------------------------------------------------------------
-- 1) 표
-- ----------------------------------------------------------------------------
CREATE TABLE IF NOT EXISTS member.estate_report_share (
    share_id        bigserial     NOT NULL,
    share_token     varchar(64)   NOT NULL,
    username        varchar(120)  NOT NULL,
    -- 링크를 연 사람이 처음 보는 제목. 비우면 화면이 "임장 보고서 · N개 단지" 로 적는다
    title           varchar(100),
    -- 담은 단지 [{apt_seq, property_type, apt_nm, sgg_nm, umd_nm, jibun, build_year}] — 1 ~ 4곳
    items           jsonb         NOT NULL,
    -- 열어 본 횟수와 마지막으로 연 때(주인이 "봤나" 를 안다). 누가 열었는지는 남기지 않는다
    view_count      integer       NOT NULL DEFAULT 0,
    last_view_at    timestamp,
    revoked_at      timestamp,
    reg_date        timestamp     NOT NULL DEFAULT now(),

    CONSTRAINT pk_estate_report_share PRIMARY KEY (share_id),
    CONSTRAINT uq_estate_report_share_token UNIQUE (share_token),
    CONSTRAINT ck_estate_report_share_items CHECK (
        jsonb_typeof(items) = 'array'
    AND jsonb_array_length(items) BETWEEN 1 AND 4
    )
);

COMMENT ON TABLE member.estate_report_share IS
    '링크로 공유한 임장 보고서. 열 때마다 주인의 지금 기록을 읽는다(점수 · 사진을 복사하지 않음)';
COMMENT ON COLUMN member.estate_report_share.share_token IS
    '링크에 들어가는 32자 난수. 주인이 다시 복사할 수 있게 원문으로 둔다';
COMMENT ON COLUMN member.estate_report_share.revoked_at IS
    '끈 때. 값이 있으면 링크가 닫힌다(다시 켜지 않는다)';

-- 내 공유 목록(최근 것부터)
CREATE INDEX IF NOT EXISTS ix_estate_report_share_owner
    ON member.estate_report_share (username, reg_date DESC);

-- ----------------------------------------------------------------------------
-- 2) 권한
-- ----------------------------------------------------------------------------
-- bigserial 이라 시퀀스 권한도 함께 줘야 한다(없으면 INSERT 가 거부된다 — 매물 표에서 겪었다).
GRANT SELECT, INSERT, UPDATE ON member.estate_report_share TO openapi_svc;
GRANT USAGE, SELECT ON SEQUENCE member.estate_report_share_share_id_seq TO openapi_svc;

-- ----------------------------------------------------------------------------
-- 3) 확인
-- ----------------------------------------------------------------------------
--   SELECT share_id, username, jsonb_array_length(items), view_count, revoked_at, reg_date
--     FROM member.estate_report_share ORDER BY share_id DESC LIMIT 20;
--
--   -- 서비스가 보는 상태 — share_ready 가 true 가 되면 공유 버튼이 나타난다
--   -- curl "http://localhost:8100/estate/member/status"

-- ----------------------------------------------------------------------------
-- 4) 되돌리기
-- ----------------------------------------------------------------------------
--   DROP TABLE member.estate_report_share;
--   -- 표가 없어지면 이미 보낸 링크는 모두 "링크를 찾을 수 없습니다" 가 된다.
