-- =============================================================================
-- 사이트 접속 기록 (stats.site_visit) — 2026-12-18
--
-- 쓰는 곳 : sj-lab-admin  POST /admin/visits  (사이트를 열 때 화면이 한 번 알린다)
-- 읽는 곳 : sj-lab-admin  GET  /admin/visits  (관리자 페이지 "접속 현황" 탭)
--
-- 실행은 DB 담당자가 한다(에이전트는 실행하지 않는다). 개발 DB = 운영 DB 이므로 한 번이면 된다.
-- 실행 전에는 접속 기록이 쌓이지 않고(화면은 조용히 넘어간다) 접속 현황 탭이 "표 없음" 으로 보인다.
-- 관리자 서버는 60초마다 다시 확인하므로 재기동 없이 켜진다.
--
-- 아이디 · IP 를 함께 남기는 칸은 stats_site_visit_identity.sql 이 더한다(2026-12-18 사용자 지정).
-- 아래 "개인정보" 설명은 그 스크립트를 실행하기 전의 상태다.
--
-- 개인정보:
--   * 계정 이름 · IP 를 저장하지 않는다. visitor_key 는 "그날만 쓰는 무작위 값 + 계정(로그인
--     화면은 IP)" 을 SHA-256 으로 바꾼 값이다. 무작위 값은 관리자 서버 메모리에만 있고 날이
--     바뀌면 버린다 — 그래서 날짜가 지나면 누구의 기록인지 되짚을 수 없다.
--   * 같은 날 같은 사람은 같은 값이라 "하루 방문자 수" 는 셀 수 있다. 날짜가 바뀌면 값도
--     바뀌므로 기간 방문자는 "일별 방문자 합" 이다.
--   * 관리자 서버가 하루 중간에 재시작하면 새 무작위 값을 쓰므로 그날 방문자가 조금 늘어날 수 있다.
-- =============================================================================

create schema if not exists stats;

create table if not exists stats.site_visit (
    visit_id    bigserial    primary key,
    site        varchar(16)  not null,               -- hub · map · estate · openapi · admin · login
    path        varchar(200),                        -- 주소의 경로만(쿼리 · 해시 없음 — 해시에 출입증이 실려 올 수 있다)
    visitor_key varchar(64)  not null,               -- 그날만 유효한 익명 값(위 설명)
    signed_in   boolean      not null,               -- 로그인한 채 연 사이트면 true, 로그인 화면은 false
    is_mobile   boolean      not null default false, -- 화면 폭 760px 이하
    visit_date  date         not null default (now() at time zone 'Asia/Seoul')::date,
    visited_at  timestamptz  not null default now(),
    constraint site_visit_site_ck check (site in ('hub', 'map', 'estate', 'openapi', 'admin', 'login'))
);

comment on table stats.site_visit is '사이트 접속 기록 — sj-lab-admin 이 쌓고 읽는다. 계정 · IP 는 저장하지 않는다.';

-- 기간 · 사이트별 집계가 모두 visit_date 로 좁힌다.
create index if not exists site_visit_date_site_idx on stats.site_visit (visit_date, site);

-- 관리자 서버 계정(openapi-db-credentials Secret 의 openapi_svc)에 쓰기 · 읽기만 준다(수정 · 삭제 없음).
grant usage on schema stats to openapi_svc;
grant select, insert on stats.site_visit to openapi_svc;
grant usage on sequence stats.site_visit_visit_id_seq to openapi_svc;

-- 확인
-- select has_table_privilege('openapi_svc', 'stats.site_visit', 'INSERT') as can_insert,
--        has_sequence_privilege('openapi_svc', 'stats.site_visit_visit_id_seq', 'USAGE') as can_seq;
-- select visit_date, site, count(*) as views, count(distinct visitor_key) as visitors
--   from stats.site_visit group by 1, 2 order by 1 desc, 2;
