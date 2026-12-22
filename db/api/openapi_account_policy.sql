-- =============================================================================
-- OpenAPI 계정별 사용 정책 (api.openapi_account_policy) — 2026-12-22
--
-- 쓰는 곳 : sj-lab-admin    PUT /admin/openapi/policy   (관리자 페이지 "API 사용량" 탭의 키 목록, 관리자만)
-- 읽는 곳 : sj-lab-openapi  키 확인 · 키 발급 때마다(정지된 계정은 403, 하루 한도는 이 값이 먼저)
--           sj-lab-admin    GET /admin/openapi          (키 목록에 정지 · 한도를 함께 보여 준다)
--
-- 실행은 DB 담당자가 한다(에이전트는 실행하지 않는다). 개발 DB = 운영 DB 이므로 한 번이면 된다.
-- 실행 전에는 키 관리 버튼이 숨고, 공개 API 는 예전 그대로 키 표의 daily_quota 만 본다.
-- 두 서버 모두 60초마다 다시 확인하므로 재기동 없이 켜진다.
--
-- 왜 키 표(openapi_api_key)를 고치지 않고 표를 따로 두는가:
--   * 키는 계정당 1개이고 주인이 폐기하면 새 키가 저절로 생긴다. 키에 정지 · 한도를 적으면
--     폐기 한 번으로 정지가 풀리고 한도가 기본값(1000)으로 돌아간다. 계정에 적어야 따라간다.
--   * 키 표는 sj-lab-openapi 가 주인이다. 관리자 서버는 이 표에만 쓴다.
-- =============================================================================

create table if not exists api.openapi_account_policy (
    owner_username varchar(200) primary key,          -- openapi_api_key.owner_username 과 같은 값
    daily_quota    integer,                           -- 하루 한도. 비우면 키 표의 값(기본 1000)
    suspended_yn   char(1)      not null default 'n', -- y = 정지(키 호출 · 새 키 발급 모두 403)
    suspend_reason varchar(200),                      -- 정지 사유(본인에게 403 메시지로 보인다)
    updated_by     varchar(200) not null,
    updated_at     timestamptz  not null default now(),
    constraint openapi_account_policy_quota_ck check (daily_quota is null or daily_quota between 0 and 1000000),
    constraint openapi_account_policy_susp_ck  check (suspended_yn in ('y', 'n'))
);

comment on table api.openapi_account_policy is 'OpenAPI 계정별 정지 · 하루 한도 — sj-lab-admin 이 쓰고 sj-lab-openapi 가 호출마다 읽는다.';

-- 두 서버가 같은 계정(openapi_svc)을 쓴다. 되돌리기(기본값으로)는 행을 지우는 것으로 한다.
grant select, insert, update, delete on api.openapi_account_policy to openapi_svc;

-- 확인
-- select has_table_privilege('openapi_svc', 'api.openapi_account_policy', 'INSERT') as can_insert,
--        has_table_privilege('openapi_svc', 'api.openapi_account_policy', 'DELETE') as can_delete;
-- select * from api.openapi_account_policy order by updated_at desc;
