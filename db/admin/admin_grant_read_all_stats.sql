-- =============================================================================
-- DB 상태판에서 다른 계정의 쿼리까지 보기 (pg_read_all_stats) — 2026-12-23
--
-- 쓰는 곳 : sj-lab-admin  GET /admin/db  (관리자 페이지 "DB 상태" 탭)
--
-- 실행은 DB 담당자가 한다(에이전트는 실행하지 않는다). 개발 DB = 운영 DB 이므로 한 번이면 된다.
-- 실행 권한: 슈퍼유저, 또는 pg_read_all_stats 를 남에게 줄 수 있는(ADMIN OPTION) 계정.
--
-- 실행 전에도 "DB 상태" 탭은 동작한다. 다만
--   - 연결 수는 계정 · 프로그램별로 모두 세지만, 다른 계정 연결의 상태(도는 중 · 쉬는 중)는 "확인 불가" 로 보이고
--   - "지금 도는 쿼리" · 잠금 대기는 관리자 서버 계정(openapi_svc) 자신의 연결만 보인다.
-- 실행하면 모든 계정의 상태 · 쿼리 글 · 잠금 대기가 보인다(관리자 서버 재기동 필요 없음, 30초 안에 반영).
--
-- 주의
--   - openapi_svc 는 공개 API(sj-lab-openapi) · 임장 노트(sj-lab-estate) · 관리자(sj-lab-admin)가 함께 쓰는 계정이다.
--     세 서버 모두 다른 계정의 쿼리 글을 읽을 수 있게 된다. 표 데이터를 읽는 권한은 늘지 않는다
--     (pg_read_all_stats 는 통계 · 활동 뷰만 연다. pg_read_all_data 와 다르다).
--   - 쿼리 글에는 값이 그대로 박힌 SQL 이 보일 수 있다(DB 도구에서 손으로 친 쿼리 등). 관리자 페이지는
--     둘러보기(관리자가 아닌 계정)에서 쿼리 글을 가린다(TourMasker.db).
--   - 되돌리기: revoke pg_read_all_stats from openapi_svc;
-- =============================================================================

grant pg_read_all_stats to openapi_svc;

-- 확인(true 면 적용됨)
select pg_has_role('openapi_svc', 'pg_read_all_stats', 'USAGE') as can_read_all_stats;
