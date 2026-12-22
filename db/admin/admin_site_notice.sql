-- =============================================================================
-- 사이트 공지 (admin.site_notice) — 2026-12-22
--
-- 쓰는 곳 : sj-lab-admin  POST · PUT · DELETE /admin/notices  (관리자 페이지 "공지" 탭, 관리자만)
-- 읽는 곳 : sj-lab-admin  GET /admin/notices          (관리자 페이지 목록)
--           sj-lab-admin  GET /admin/notices/active   (다섯 사이트의 로그인 확인 코드가 화면 아래쪽에 띄운다)
--
-- 실행은 DB 담당자가 한다(에이전트는 실행하지 않는다). 개발 DB = 운영 DB 이므로 한 번이면 된다.
-- 실행 전에는 "공지" 탭이 "표 없음" 으로 보이고, 사이트에는 아무것도 뜨지 않는다.
-- 관리자 서버는 60초마다 다시 확인하므로 재기동 없이 켜진다.
--
-- 지우지 않는다: "내리기" 는 use_yn = 'n' 으로 바꾸기만 한다(언제 무엇을 띄웠는지 남긴다).
-- 시각은 timestamptz 다 — 관리자 서버 · DB 의 시간대가 달라도 "지금 게시 중인가" 가 어긋나지 않는다.
-- =============================================================================

create schema if not exists admin;

create table if not exists admin.site_notice (
    notice_id   bigserial    primary key,
    message     varchar(300) not null,                -- 사이트에 보일 글(줄바꿈 없이 한 덩어리)
    level       varchar(10)  not null default 'INFO', -- INFO 안내 · WARN 점검 · CRITICAL 긴급
    sites       varchar(100),                         -- 보일 사이트(쉼표로 이음). 비우면 다섯 사이트 전부
    link_url    varchar(300),                         -- "자세히" 주소(선택, http · https 만)
    starts_at   timestamptz  not null default now(),  -- 이때부터 보인다
    ends_at     timestamptz,                          -- 이때까지 보인다. 비우면 내릴 때까지
    use_yn      char(1)      not null default 'y',    -- n = 내림
    created_by  varchar(200) not null,
    created_at  timestamptz  not null default now(),
    updated_by  varchar(200),
    updated_at  timestamptz,
    constraint site_notice_level_ck  check (level in ('INFO', 'WARN', 'CRITICAL')),
    constraint site_notice_use_ck    check (use_yn in ('y', 'n')),
    constraint site_notice_period_ck check (ends_at is null or ends_at > starts_at),
    constraint site_notice_msg_ck    check (length(btrim(message)) > 0)
);

comment on table admin.site_notice is '사이트 공지 — sj-lab-admin 이 쓰고 다섯 사이트가 화면 아래쪽에 띄운다. 지우지 않고 use_yn 으로 내린다.';

-- 게시 중인 것만 자주 읽는다(사이트를 열 때마다. 관리자 서버가 30초 담아 둔다).
create index if not exists site_notice_live_idx on admin.site_notice (starts_at) where use_yn = 'y';

-- 관리자 서버 계정(openapi-db-credentials Secret 의 openapi_svc)에 읽기 · 쓰기 · 고치기만 준다(삭제 없음).
grant usage on schema admin to openapi_svc;
grant select, insert, update on admin.site_notice to openapi_svc;
grant usage on sequence admin.site_notice_notice_id_seq to openapi_svc;

-- 확인
-- select has_table_privilege('openapi_svc', 'admin.site_notice', 'INSERT') as can_insert,
--        has_table_privilege('openapi_svc', 'admin.site_notice', 'UPDATE') as can_update,
--        has_sequence_privilege('openapi_svc', 'admin.site_notice_notice_id_seq', 'USAGE') as can_seq;
-- select notice_id, level, sites, starts_at, ends_at, use_yn, message from admin.site_notice order by notice_id desc;
