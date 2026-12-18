-- =============================================================================
-- 사이트 접속 기록에 아이디 · IP 칸 더하기 (stats.site_visit) — 2026-12-18
--
-- 먼저 필요한 것: stats_site_visit.sql (표가 있어야 한다)
-- 쓰는 곳 : sj-lab-admin  POST /admin/visits    — 아이디(로그인한 사람) · IP 를 함께 적는다
-- 읽는 곳 : sj-lab-admin  GET  /admin/visits    — "누가 들어왔나" · "최근 접속" 목록
--
-- 실행은 DB 담당자가 한다(에이전트는 실행하지 않는다). 개발 DB = 운영 DB 이므로 한 번이면 된다.
-- 실행 전에는 예전처럼 익명 값만 쌓이고 목록 두 개가 보이지 않는다.
-- 관리자 서버는 60초마다 다시 확인하므로 재기동 없이 켜진다.
--
-- 개인정보:
--   * 2026-12-18 사용자 지정: "ip와 아이디 모두 남겨줘 90일뒤 지우지말고". 저절로 지우지 않고,
--     화면에서 지우는 기능도 두지 않는다(같은 날 "기록 지우기 기능 없애줘"). 지울 일이 있으면
--     DB 담당자가 맨 아래 예시 SQL 로 지운다.
--   * 관리자가 아닌 로그인 계정(일반계정)에는 아이디를 "회원 01" 꼴로, IP 를 앞 두 마디만 보여 준다.
--   * 이 칸을 다른 서비스 · 공개 API 로 내보내지 않는다.
-- =============================================================================

alter table stats.site_visit add column if not exists username  varchar(100);  -- 로그인한 사람의 아이디(로그인 화면은 null)
alter table stats.site_visit add column if not exists client_ip varchar(64);   -- 접속한 곳의 IP(X-Forwarded-For 첫 값)

comment on column stats.site_visit.username  is '로그인한 사람의 아이디. 저절로 지우지 않는다.';
comment on column stats.site_visit.client_ip is '접속한 곳의 IP. 저절로 지우지 않는다.';
comment on table  stats.site_visit is '사이트 접속 기록 — sj-lab-admin 이 쌓고 읽는다. 아이디 · IP 는 저절로 지우지 않는다(DB 담당자가 지운다).';

-- "최근 접속" 목록이 시각 역순으로 읽는다.
create index if not exists site_visit_visited_at_idx on stats.site_visit (visited_at desc);

-- 권한은 stats_site_visit.sql 이 준 SELECT · INSERT 그대로다(새 칸에도 적용된다). 지우기 권한은 주지 않는다.

-- 확인
-- select count(*) filter (where column_name in ('username', 'client_ip')) as cols
--   from information_schema.columns where table_schema = 'stats' and table_name = 'site_visit';   -- 2
-- select has_column_privilege('openapi_svc', 'stats.site_visit', 'client_ip', 'INSERT') as can_write;   -- true
-- select visited_at, site, username, client_ip from stats.site_visit order by visited_at desc limit 20;

-- 지울 일이 생기면(DB 담당자가 직접, 에이전트는 실행하지 않는다)
-- 아이디 · IP 만 비우기(숫자 집계는 남는다):
--   update stats.site_visit set username = null, client_ip = null where visit_date <= date '2026-09-30';
-- 기록 통째로 지우기:
--   delete from stats.site_visit where visit_date <= date '2026-09-30';
