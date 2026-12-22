# 연립·다세대 · 단독·다가구 실거래 수집 · 백필 추가

- 날짜: 2026-12-22

## 1. 뭐 했는지

공공데이터포털(국토교통부)의 연립·다세대(빌라, `rh`) 매매·전월세와 단독·다가구(`sh`) 매매·전월세 실거래가 4종을 수집할 수 있도록 DB DDL 스크립트, 스케줄러 정기 수집 · 수동 백필 API, 대용량 적재 최적화, 자동 백필 드라이버 스크립트를 추가했습니다. 전국 전체 과거 기간(`2006-01 ~ 2026-12` 매매 252개월, `2011-01 ~ 2026-12` 전월세 192개월)에 대해 총 13,774,828건을 누락 월 0개로 적재했습니다.

```
이제 빌라, 다가구 데이터 받고 싶어
활용신청 끝났어
파일 실행했어
5분마다 알려줄수있어?
속도 개선해줘
데이터 받는데에 사용하는 서버 말고 다 내려줘
이어서 진행해줘
5분마다 공유해줘
db 내리고있어서 잠시 멈춰줘
이어서 진행해줘
```

## 2. 본 파일 / 바뀐 파일

- `sj-lab-scheduler` `src/main/java/com/example/scheduler/dto/RhTradesInfoDto.java` (새 파일) · `src/main/java/com/example/scheduler/dto/RhRentsInfoDto.java` (새 파일) · `src/main/java/com/example/scheduler/dto/ShTradesInfoDto.java` (새 파일) · `src/main/java/com/example/scheduler/dto/ShRentsInfoDto.java` (새 파일) · `src/main/java/com/example/scheduler/mapper/ApisDataMapper.java` · `src/main/resources/mapper/ApisDataApi.xml` · `src/main/java/com/example/scheduler/service/ApisDataService.java` · `src/main/java/com/example/scheduler/service/impl/ApisDataServiceImpl.java` · `src/main/java/com/example/scheduler/controller/ApisDataSchedulerController.java` · `src/main/java/com/example/scheduler/SchedulerRestApplication.java`
- `sj-lab` `db/estate/estate_rh.sql` (새 파일) · `db/estate/estate_sh.sql` (새 파일) · `db/README.md` · `scripts/estate-villa-backfill.ps1` (새 파일) · `history/history_v4.161.md` (새 파일) · `history/web/index.html` · `history/web/artifact.html`
- 연관 API: `GET /scheduler/apis/housing/rhTrades` · `GET /scheduler/apis/housing/rhRents` · `GET /scheduler/apis/housing/shTrades` · `GET /scheduler/apis/housing/shRents`
- 연관 표: `estate.rh_trade` · `estate.rh_rent` · `estate.sh_trade` · `estate.sh_rent` · `estate.v_rh_trade_monthly` · `estate.v_rh_rent_monthly` · `estate.v_sh_trade_monthly` · `estate.v_sh_rent_monthly`

## 3. 구현한 내용

- ✓ 연립·다세대(`estate_rh.sql`)와 단독·다가구(`estate_sh.sql`) 실거래 테이블 4개, 자연키 유니크 인덱스, 조회 인덱스, 월별 집계 뷰 4개, `openapi_svc` · `mcp_readonly` 조회 권한 DDL을 작성했고 담당자 실행 후 DB 객체 8종 생성을 확인했습니다.
- ✓ 공공데이터포털 4종 API(연립·다세대 매매 `RTMSDataSvcRHTrade2`, 전월세 `RTMSDataSvcRHRent`, 단독·다가구 매매 `RTMSDataSvcSHTrade`, 전월세 `RTMSDataSvcSHRent`)용 DTO 4개, MyBatis 배치 INSERT(`ON CONFLICT DO NOTHING RETURNING id::text`), 매일 정기 크론(`08:00` · `08:30` · `09:00` · `09:30`), 수동 백필 엔드포인트를 구현했습니다.
- ✓ 대용량 적재 속도를 개선했습니다. 시군구 목록을 `sggCd` 오름차순으로 정렬하고, 배치 단위를 1,200건으로 키웠으며, 적재 전 DTO를 유니크 인덱스 선두 컬럼 기준으로 정렬한 뒤 트랜잭션 내에서 `SET LOCAL synchronous_commit = off`를 적용했습니다.
- ✓ `@EnableScheduling`을 `spring.task.scheduling.enabled` 프로퍼티 조건부 설정(`SchedulerRestApplication.SchedulingConfig`)으로 분리해 로컬 백필 중 다른 정기 크론이 끼어들어 커넥션 풀을 점유하지 않도록 고쳤습니다.
- ✓ 6개월 단위 재개형 백필 스크립트(`scripts/estate-villa-backfill.ps1`)를 작성해 전국 252개월(`2006-01 ~ 2026-12`) 전체 수집을 완료했습니다.
- ☐ 부동산 조회 서비스(`sj-lab-estate`)와 지도 화면(`sj-lab-estate-web`)의 연립·다세대 · 단독·다가구 연동 및 연립·다세대 단지 마스터 좌표 적재는 다음 단계로 남겨 두었습니다.

## 4. 건드리지 않은 것

- 기존 아파트(`apt`)와 오피스텔(`offi`) 수집 로직, 스케줄 시각, 테이블 구조는 변경하지 않았습니다.
- `sj-lab-estate`와 `sj-lab-estate-web` 코드는 이번 수집 단계에서 수정하지 않았습니다.
- 임시 보관 폴더(`trash/2026-12-17/`, `trash/2026-12-22/`)는 커밋 대상에서 제외했습니다.

## 5. 예외 처리

- 공공데이터포털 원천 자료에 `numeric(12,4)` 범위를 넘는 오기 면적(예: `2013-09` 천안시 서북구 `landAr = 448128851.9`)이 들어올 때 전체 배치가 실패하지 않도록 `safeArea`로 범위 초과 값만 `null` 처리해 나머지 정상 행이 유실되지 않게 했습니다.
- 6개월 구간 수집 시 시군구 내 연속 월 호출 사이에 `pauseBetweenCalls()` 지연을 넣어 단기 호출 폭주(`HTTP 429`)를 방지했고, 백필 드라이버는 스킵 건수 20건 이상일 때만 호출 한도로 판단해 대기 후 재시도하도록 했습니다.
- 전월세 API 2종은 원천 데이터가 없는 `2010`년 구간에서 연속 12개월 0건이 확인되면 자동으로 수집을 종료하고 `2009 ~ 2006`년 구간은 매매 2종만 수집하도록 처리했습니다.

## 6. 확인한 것

- `sj-lab-scheduler` JDK 17 빌드(`mvnw.cmd clean package -DskipTests`)가 오류 없이 통과했습니다.
- `sjlab` DB 최종 검증 결과 누락 월 0개로 총 13,774,828건(4개 테이블 합계 약 4.60 GB, 전체 DB 17 GB)이 적재되었습니다.
- `estate.rh_trade` 2,614,109건 (`2006-01 ~ 2026-12`, 252/252개월, 919 MB)을 확인했습니다.
- `estate.rh_rent` 3,075,030건 (`2011-01 ~ 2026-12`, 192/192개월, 1,151 MB)을 확인했습니다.
- `estate.sh_trade` 1,525,945건 (`2006-01 ~ 2026-12`, 252/252개월, 471 MB)을 확인했습니다.
- `estate.sh_rent` 6,559,744건 (`2011-01 ~ 2026-12`, 192/192개월, 2,058 MB)을 확인했습니다.
