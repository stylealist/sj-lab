-- ============================================================================
-- 관리자 페이지 "시설물 보수" 탭이 현장조사 시설물과 내업 기록을 읽을 수 있게 — 조회 권한만
--
--   대상 DB : sjlab  (개발 = 운영 같은 인스턴스)
--   실행    : DB 담당자. 에이전트는 실행하지 않는다.
--   쓰는 곳 : sj-lab-admin 의 GET /admin/facility-repairs (FacilityRepairService)
--   상태    : 2026-12-23 실행 완료 (담당자). 네 권한 모두 확인, 기본 권한도 뷰 주인 계정으로 걸림
--
-- ── 왜 필요한가 ────────────────────────────────────────────────────────────
-- 관리자 서버는 openapi_svc 계정으로 붙는데, 그 계정은 두 표를 읽을 수 없다(2026-12-23 확인).
--   qfield.facility_total_view  : 현장조사 앱으로 올라온 시설물 통합 뷰  → 권한 없음, qfield 스키마 USAGE 도 없음
--   map.facility_office_work    : 내업(보수 처리) 기록                    → 권한 없음(map 스키마 USAGE 는 있음)
--
-- ── 1) 의 기본 권한이 왜 필요한가 ──────────────────────────────────────────
-- 통합 뷰는 sj-qfieldsync 가 프로젝트 표가 늘거나 줄 때마다 **DROP VIEW 후 다시 만든다**
-- (qfield_data_sync.py 의 update_facility_total_view). 뷰에 준 GRANT 는 뷰와 함께 사라지므로
-- 뷰 하나에만 주면 다음 재생성 때 탭이 다시 "권한 없음" 으로 돌아간다.
-- 그래서 **앞으로 만들어질 표 · 뷰에도 조회 권한이 붙게** 스키마 기본 권한을 함께 건다.
--
--   ALTER DEFAULT PRIVILEGES 는 **그 명령을 실행한 계정이 만드는 객체**에만 적용된다.
--   → 반드시 **sj-qfieldsync 가 쓰는 계정(지금 뷰의 주인)으로 접속해** 실행할 것.
--     다른 계정으로 실행하면 오류 없이 끝나지만 뷰를 다시 만들 때 권한이 붙지 않는다.
--     뷰 주인 확인: SELECT pg_get_userbyid(relowner) FROM pg_class WHERE oid = 'qfield.facility_total_view'::regclass;
--
-- ── 알고 실행할 것 ──────────────────────────────────────────────────────────
-- * openapi_svc 는 공개 API(sj-lab-openapi) · 임장 노트(sj-lab-estate) · 관리자(sj-lab-admin)가 **함께 쓰는 계정**이다.
--   실행하면 그 두 서버 계정도 현장조사 시설물을 읽을 수 있게 된다(두 서버 코드는 이 표를 읽지 않는다).
-- * 뷰에는 담당자 이름 · 전화 · 메일 칸(pic_nm · pic_telno · pic_eml)이 있다. 칸 단위로 막을 수 없다
--   (뷰를 다시 만들면 칸 권한도 사라지고, 기본 권한은 칸 단위를 지원하지 않는다).
--   관리자 서버는 그 칸을 SELECT 하지 않는다.
-- * 기본 권한은 qfield 스키마에 새로 생기는 **프로젝트 표에도** 붙는다. 통합 뷰가 그 표들을 묶은 것이라
--   새로 보이는 내용은 없다.
-- * 조회만 준다. INSERT/UPDATE/DELETE 를 주지 말 것 — qfield 는 sj-qfieldsync, 내업 기록은 지도 서비스의 영역이다.
--
-- ── 실행하지 않으면 ────────────────────────────────────────────────────────
-- 오류가 아니라 그 탭만 "권한이 없습니다" 안내와 이 스크립트 이름을 보여 준다. 다른 탭은 그대로다.
-- 내업 표 권한만 없으면 시설물은 보이고 처리 상태가 모두 "미접수" 로 보이며 경고가 뜬다.
-- 관리자 서버가 10분마다 다시 읽으므로 실행하면 재기동 없이 켜진다.
-- ============================================================================

-- ----------------------------------------------------------------------------
-- 1) 현장조사 시설물 (sj-qfieldsync 계정으로 실행)
-- ----------------------------------------------------------------------------
GRANT USAGE ON SCHEMA qfield TO openapi_svc;
GRANT SELECT ON qfield.facility_total_view TO openapi_svc;
ALTER DEFAULT PRIVILEGES IN SCHEMA qfield GRANT SELECT ON TABLES TO openapi_svc;

-- ----------------------------------------------------------------------------
-- 2) 내업 기록
-- ----------------------------------------------------------------------------
GRANT SELECT ON map.facility_office_work TO openapi_svc;

-- ----------------------------------------------------------------------------
-- 3) 확인
-- ----------------------------------------------------------------------------
--   SELECT has_schema_privilege('openapi_svc', 'qfield', 'USAGE')                          AS 스키마,
--          has_table_privilege('openapi_svc', 'qfield.facility_total_view', 'SELECT')        AS 시설물,
--          has_table_privilege('openapi_svc', 'map.facility_office_work', 'SELECT')          AS 내업;
--
--   -- 기본 권한이 걸렸는지(qfield 줄에 openapi_svc=r 가 보이면 된다)
--   SELECT defaclnamespace::regnamespace AS 스키마, pg_get_userbyid(defaclrole) AS 만드는계정, defaclacl
--     FROM pg_default_acl WHERE defaclnamespace = 'qfield'::regnamespace;

-- ----------------------------------------------------------------------------
-- 4) 되돌리기 (1) 을 실행한 계정으로)
-- ----------------------------------------------------------------------------
--   ALTER DEFAULT PRIVILEGES IN SCHEMA qfield REVOKE SELECT ON TABLES FROM openapi_svc;
--   REVOKE SELECT ON qfield.facility_total_view FROM openapi_svc;
--   REVOKE USAGE ON SCHEMA qfield FROM openapi_svc;
--   REVOKE SELECT ON map.facility_office_work FROM openapi_svc;
