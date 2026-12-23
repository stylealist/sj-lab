-- ============================================================================
-- 실거래 표 여덟 개 정리(VACUUM) — 데이터는 바뀌지 않는다
--
--   대상 DB : sjlab  (개발 = 운영 같은 인스턴스)
--   실행    : DB 담당자. 에이전트는 실행하지 않는다.
--   계정    : 표 주인 계정 또는 관리자 계정(조회 전용 계정으로는 할 수 없다)
--   상태    : 미실행 (2026-12-23 작성)
--
-- ── 왜 필요한가 ────────────────────────────────────────────────────────────
-- 관리자 페이지 "수집 달력" 은 표마다 (deal_year, deal_month) 인덱스만 읽어 거래 연월별 건수를 센다.
-- 그런데 PostgreSQL 은 "이 페이지의 줄은 모두 보인다" 는 표시(visibility map)가 없는 페이지를
-- 인덱스만으로 끝내지 못하고 표 본문을 다시 읽는다. 2026-12-23 확인한 표시 비율:
--
--     offi_trade 10.3%  offi_rent 24.5%  apt_trade 84.3%  rh_trade 87.4%
--     rh_rent    88.0%  apt_rent  89.2%  sh_trade  91.2%  sh_rent  94.9%
--
-- 그래서 전 기간을 세는 데 39분 40초가 걸렸다(아파트 매매 8.6분, 아파트 전월세 15분 넘음).
-- VACUUM 이 그 표시를 채운다. 끝나면 같은 세기가 인덱스만 읽고 끝나 몇 분으로 줄 것으로 본다.
-- 지역 · 기간 조회(임장 노트 화면)도 같은 인덱스를 쓰므로 함께 빨라진다.
--
-- ── 왜 저절로 안 됐나 ───────────────────────────────────────────────────────
-- autovacuum 은 켜져 있다. 다만
--   1) 표 활동 숫자(pg_stat_all_tables)가 모두 0 이다 — DB 가 다시 시작되며 숫자가 비워진 것으로 보인다.
--      autovacuum 은 그 숫자로 "새 줄이 얼마나 쌓였나" 를 보고 움직이므로 지금은 할 일이 없다고 여긴다.
--   2) 줄을 넣기만 하는 표는 새 줄이 표의 20%(+1000)를 넘어야 돈다. 아파트 전월세면 약 235만 줄이다.
-- 그래서 한 번 손으로 돌리고, 원하면 아래 4) 로 그 기준을 낮춘다.
--
-- ── 알고 실행할 것 ──────────────────────────────────────────────────────────
-- * VACUUM(FULL 아님)은 읽기 · 쓰기를 막지 않는다. 화면 · 수집 배치가 도는 중에도 된다.
--   다만 디스크를 많이 읽으므로 사람이 덜 쓰는 시간(새벽)이 좋다. 합계 약 7.6GB 다.
-- * VACUUM 은 트랜잭션 안에서 돌릴 수 없다. psql 에서 이 파일을 그대로 돌리거나(-f), 한 줄씩 실행할 것.
--   BEGIN ... COMMIT 으로 감싸거나 "트랜잭션으로 실행" 하는 도구 설정이면 오류가 난다.
-- * VACUUM FULL 을 쓰지 말 것 — 표를 통째로 다시 쓰며 그동안 읽기까지 막는다. 여기서는 필요 없다.
-- * ANALYZE 를 함께 해 질의 계획용 통계도 새로 만든다(통계도 함께 비워졌을 수 있다).
-- * 작은 표부터 적었다. 중간에 끊어도 끝난 표는 그대로 효과가 있다.
-- ============================================================================

-- ----------------------------------------------------------------------------
-- 1) 실행 전 확인 (표시 비율 · 크기)
-- ----------------------------------------------------------------------------
--   SELECT c.relname, pg_size_pretty(pg_relation_size(c.oid)) AS 크기,
--          round(100.0 * c.relallvisible / nullif(c.relpages, 0), 1) AS 표시비율
--     FROM pg_class c JOIN pg_namespace n ON n.oid = c.relnamespace
--    WHERE n.nspname = 'estate' AND c.relname ~ '_(trade|rent)$'
--    ORDER BY 3;

-- ----------------------------------------------------------------------------
-- 2) 정리 (작은 표부터, 표마다 몇 분 ~ 수십 분)
-- ----------------------------------------------------------------------------
VACUUM (ANALYZE, VERBOSE) estate.offi_trade;
VACUUM (ANALYZE, VERBOSE) estate.sh_trade;
VACUUM (ANALYZE, VERBOSE) estate.offi_rent;
VACUUM (ANALYZE, VERBOSE) estate.rh_trade;
VACUUM (ANALYZE, VERBOSE) estate.rh_rent;
VACUUM (ANALYZE, VERBOSE) estate.sh_rent;
VACUUM (ANALYZE, VERBOSE) estate.apt_trade;
VACUUM (ANALYZE, VERBOSE) estate.apt_rent;

-- ----------------------------------------------------------------------------
-- 3) 실행 뒤 확인 — 1) 을 다시 돌려 표시비율이 99~100% 가까이 되면 된다
-- ----------------------------------------------------------------------------
--   (1) 과 같은 질의)
--   관리자 페이지 "수집 달력" 에서 "최근 두 해 다시 세기" 를 누르면 세는 시간이 로그에
--   "실거래 달력 최근 세기 n ms" 로 남는다.

-- ----------------------------------------------------------------------------
-- 4) (선택) 앞으로 저절로 정리되게 — 넣기만 하는 표의 기준을 20% → 1% 로 낮춘다
-- ----------------------------------------------------------------------------
-- 실거래 수집은 날마다 몇만 줄을 넣는다. 기준이 20% 면 큰 표는 몇 달에 한 번만 정리된다.
-- 1% 로 낮추면 아파트 전월세는 약 12만 줄마다 정리된다. 표 설정만 바꾸고 데이터는 건드리지 않는다.
-- 필요할 때만 주석을 풀어 실행할 것.
--
--   ALTER TABLE estate.apt_trade  SET (autovacuum_vacuum_insert_scale_factor = 0.01);
--   ALTER TABLE estate.apt_rent   SET (autovacuum_vacuum_insert_scale_factor = 0.01);
--   ALTER TABLE estate.offi_trade SET (autovacuum_vacuum_insert_scale_factor = 0.01);
--   ALTER TABLE estate.offi_rent  SET (autovacuum_vacuum_insert_scale_factor = 0.01);
--   ALTER TABLE estate.rh_trade   SET (autovacuum_vacuum_insert_scale_factor = 0.01);
--   ALTER TABLE estate.rh_rent    SET (autovacuum_vacuum_insert_scale_factor = 0.01);
--   ALTER TABLE estate.sh_trade   SET (autovacuum_vacuum_insert_scale_factor = 0.01);
--   ALTER TABLE estate.sh_rent    SET (autovacuum_vacuum_insert_scale_factor = 0.01);
--
--   되돌리기: ALTER TABLE estate.<표> RESET (autovacuum_vacuum_insert_scale_factor);
