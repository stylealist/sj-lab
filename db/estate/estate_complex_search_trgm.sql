-- ============================================================================
-- 단지 표 주소 검색용 인덱스 (2026-12-21)
--
-- 왜 필요한가
--   estate.apt_complex 는 단지 테두리(boundary) 때문에 표 전체가 약 207MB 이다.
--   관리자 데이터 관리에서 지번 · 도로명 · 동 이름으로 찾을 때 표 전체를 읽으면
--   원격 DB 에서 20초를 넘겨 조회가 끊긴다. pg_trgm 인덱스가 있으면 맞는 줄만 읽는다.
--   이름 검색과 좌표 없는 단지 조회는 기존 btree 인덱스로 동작한다.
--
-- 실행
--   **에이전트가 실행하지 않는다.** DB 권한이 있는 담당자가 실행한다.
--   대상 DB: sjlab (개발 · 운영 같은 인스턴스)
--   pg_trgm 확장은 이미 있다. CREATE EXTENSION 은 다시 하지 않아도 된다.
--   DB 툴이 문장을 트랜잭션으로 감싸면 CONCURRENTLY 는 쓰지 않는다.
--
-- 실행 전에는?
--   관리자 데이터 관리에서 단지 이름 · 단지 키 검색과 좌표 없는 단지 보기는 된다.
--   주소로 찾으면 이름 · 키에 걸린 줄만 나오고, 화면에 주소 검색 인덱스가 없다는 안내가 뜬다.
--
-- 다시 실행해도 안전하다(IF NOT EXISTS).
-- ============================================================================

CREATE INDEX IF NOT EXISTS ix_apt_complex_jibun_trgm
    ON estate.apt_complex USING gin (jibun gin_trgm_ops);

CREATE INDEX IF NOT EXISTS ix_apt_complex_road_nm_trgm
    ON estate.apt_complex USING gin (road_nm gin_trgm_ops);

CREATE INDEX IF NOT EXISTS ix_apt_complex_umd_nm_trgm
    ON estate.apt_complex USING gin (umd_nm gin_trgm_ops);

CREATE INDEX IF NOT EXISTS ix_offi_complex_jibun_trgm
    ON estate.offi_complex USING gin (jibun gin_trgm_ops);

CREATE INDEX IF NOT EXISTS ix_offi_complex_road_addr_trgm
    ON estate.offi_complex USING gin (road_addr gin_trgm_ops);

CREATE INDEX IF NOT EXISTS ix_offi_complex_umd_nm_trgm
    ON estate.offi_complex USING gin (umd_nm gin_trgm_ops);

CREATE INDEX IF NOT EXISTS ix_offi_complex_sgg_nm_trgm
    ON estate.offi_complex USING gin (sgg_nm gin_trgm_ops);

-- 확인
-- SELECT indexname FROM pg_indexes
--  WHERE schemaname = 'estate'
--    AND indexname LIKE '%_trgm'
--  ORDER BY indexname;
