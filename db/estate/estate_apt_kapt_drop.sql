-- 단지 기본 정보(K-apt) 표 지우기 (2026-12-29)
--
-- 사용자가 K-apt 기능을 진행하지 않기로 했다("해당 기능 진행하지않을래 롤백하고 데이터 삭제해줘").
-- 코드는 다섯 저장소에서 되돌렸고, 표를 만든 스크립트는 trash/2026-12-29/sj-lab/db/estate/estate_apt_kapt.sql 에 있다.
--
-- 실행: DB 담당자가 표 주인 계정(scheduler 수집 계정)으로 한 번 실행한다. 개발 DB = 운영 DB 라 한 번이면 된다.
-- 순서: 임장 노트 서버 · 관리자 서버 · scheduler 의 되돌린 판이 배포된 뒤가 깔끔하다.
--       먼저 지워도 옛 판은 표가 없으면 그 칸만 끄도록 만들어져 있어 오류가 나지 않는다.
-- 되돌릴 수 없다: 지운 뒤 다시 쓰려면 위 스크립트로 표를 만들고 처음부터 다시 받아야 한다
--       (단지 목록 22,442곳 · 기본 정보 1,728곳 · 상세 정보 801곳, 포털 04 오류 때문에 며칠이 걸린다).

-- 지우기 전 확인(선택)
SELECT count(*) AS rows_now,
       count(*) FILTER (WHERE basis_status = 'OK') AS basis_ok,
       count(*) FILTER (WHERE detail_status = 'OK') AS detail_ok
  FROM estate.apt_kapt;

DROP TABLE IF EXISTS estate.apt_kapt;

-- 지운 뒤 확인: 0 이면 끝
SELECT count(*) AS left_tables
  FROM information_schema.tables
 WHERE table_schema = 'estate' AND table_name = 'apt_kapt';
