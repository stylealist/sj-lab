-- ============================================================================
-- 임장 체크리스트의 사진·동영상
--
--   대상 DB : sjlab  (개발 = 운영 같은 인스턴스)
--   실행    : DB 담당자. 에이전트는 실행하지 않는다.
--   쓰는 곳 : sj-lab-estate 의 /estate/member/reviews/{aptSeq}/files
--   상태    : 2026-12-01 실행 완료 (재기동 없이 review_file_ready:true 로 바뀐 것 확인)
--
-- ── 왜 필요한가 ────────────────────────────────────────────────────────────
-- 점수와 한 줄평만으로는 **나중에 기억이 안 난다**. "주차 빡빡함" 이 어느 정도였는지는
-- 사진 한 장이 글 열 줄보다 빠르다. 단지를 비교할 때도 같은 자리에서 사진을 본다.
--
-- ── 왜 DB 에 바이너리로 두는가 ─────────────────────────────────────────────
-- 플랫폼에 **같은 방식이 이미 있다**(`map.facility_office_work_photo`, 내업 처리 사진).
-- 파일 서버·오브젝트 스토리지를 새로 들이면 백업·권한·수명주기를 또 하나 관리해야 하고,
-- 이 기능의 양(한 사람이 단지 몇 곳)에는 과하다. 양이 커지면 그때 옮긴다.
--
-- ── 용량 ───────────────────────────────────────────────────────────────────
-- 사진 10MB · 동영상 30MB, 단지 한 곳에 사진 10장 · 동영상 2개까지다(서비스가 막는다).
-- **동영상을 크게 열어 두지 않는다** — 화면이 파일을 통째로 받아 재생하므로 크면 한참
-- 기다리고, DB 백업도 그만큼 무거워진다. 바꾸려면 서비스의 상한과 `application.yml` 의
-- `spring.servlet.multipart.*` 를 **함께** 고칠 것(한쪽만 고치면 톰캣이 먼저 거절한다).
--
-- ── 실행하지 않으면 ────────────────────────────────────────────────────────
-- **오류가 아니라 첨부만 막힌다.** `GET /estate/member/status` 가 `review_file_ready:false`
-- 로 답하고 화면이 사진·동영상 영역을 숨긴다. 점수·한 줄평은 그대로 쓴다.
-- 60초마다 다시 확인하므로 실행하면 재기동 없이 켜진다.
-- ============================================================================

-- ----------------------------------------------------------------------------
-- 1) 표
-- ----------------------------------------------------------------------------
CREATE TABLE IF NOT EXISTS member.estate_review_file (
    file_id     bigserial     PRIMARY KEY,

    -- **임장 기록(`member.estate_review`)의 논리적 FK** 다. 물리 FK 를 걸지 않는 이유:
    -- 점수를 매기기 전에 사진부터 올리는 순서가 자연스럽고, 물리 FK 면 그게 막힌다.
    -- 대신 서비스가 "내 것인지" 를 username 으로 확인한 뒤에만 내려준다.
    username    varchar(120)  NOT NULL,
    apt_seq     varchar(20)   NOT NULL,

    kind        varchar(10)   NOT NULL,          -- PHOTO | VIDEO
    file_name   varchar(255)  NOT NULL,
    mime_type   varchar(60)   NOT NULL,
    file_size   integer       NOT NULL,
    content     bytea         NOT NULL,

    reg_date    timestamp     NOT NULL DEFAULT now(),
    -- 지우기는 **소프트 삭제** 다(내업 사진과 같은 규칙). 잘못 지웠을 때 되살릴 길을 남긴다.
    use_yn      char(1)       NOT NULL DEFAULT 'y',

    CONSTRAINT ck_estate_review_file_kind CHECK (kind IN ('PHOTO', 'VIDEO')),
    CONSTRAINT ck_estate_review_file_size CHECK (file_size > 0)
);

COMMENT ON TABLE member.estate_review_file IS
    '임장 기록에 붙는 사진·동영상. 바이너리를 그대로 담는다(내업 사진과 같은 방식)';

-- 한 단지의 첨부를 올린 순서대로 읽는다
CREATE INDEX IF NOT EXISTS ix_estate_review_file_owner
    ON member.estate_review_file (username, apt_seq, file_id);

-- ----------------------------------------------------------------------------
-- 2) 권한
-- ----------------------------------------------------------------------------
GRANT SELECT, INSERT, UPDATE, DELETE ON member.estate_review_file TO openapi_svc;
-- bigserial 이 쓰는 시퀀스 권한도 함께 줘야 INSERT 가 된다
GRANT USAGE, SELECT ON SEQUENCE member.estate_review_file_file_id_seq TO openapi_svc;

-- ----------------------------------------------------------------------------
-- 3) 확인
-- ----------------------------------------------------------------------------
--   SELECT count(*) FROM information_schema.tables
--    WHERE table_schema = 'member' AND table_name = 'estate_review_file';   -- 1 이면 끝
--
--   -- 서비스가 보는 상태 — review_file_ready 가 true 가 되면 화면에 나타난다
--   -- curl "http://localhost:8100/estate/member/status"

-- ----------------------------------------------------------------------------
-- 4) 되돌리기
-- ----------------------------------------------------------------------------
--   DROP TABLE member.estate_review_file;
