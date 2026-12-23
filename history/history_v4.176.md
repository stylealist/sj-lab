# 부동산 4종 미수집 데이터 최신화 · 미확보 좌표·바운더리 복구 API 추가 및 전수 복구

- 날짜: 2026-12-23

## 1. 뭐 했는지

아파트 · 오피스텔 · 빌라(연립·다세대) · 단독·다가구 8개 실거래 테이블의 누락 월 전수 점검 및 `2026-12` 최신화 백필을 수행하고, 좌표·바운더리가 누락된 단지 마스터(`apt_complex` · `offi_complex` · `rh_complex`)를 Kakao 주소/키워드 검색과 VWorld `POINT(lon lat)` 공간 조회로 복구하는 API 4종 및 배치 쿼리 최적화를 추가해 전국 단위로 전수 복구를 완료했습니다.

```
아파트, 오피스텔, 빌라, 다가구 데이터가 받아지지않은부분을 받고 바운더리도 받아지지않은곳을 변환해줘
이어서 진행해줘
커밋푸시해줘
```

## 2. 본 파일 / 바뀐 파일

- `sj-lab-scheduler` `src/main/java/com/example/scheduler/controller/EstateGeocodeController.java` (`989cd5a`)
- `sj-lab-scheduler` `src/main/java/com/example/scheduler/service/EstateGeocodeService.java` (`989cd5a`)
- `sj-lab-scheduler` `src/main/java/com/example/scheduler/mapper/ApisDataMapper.java` (`989cd5a`)
- `sj-lab-scheduler` `src/main/resources/mapper/ApisDataApi.xml` (`989cd5a`)
- `sj-lab` `history/history_v4.176.md` (새 파일)

## 3. 구현 및 복구한 내용

- ✓ **실거래 8개 테이블 감사 · 최신화**: 매매(`2006-01~2026-12`, 252개월) · 전월세(`2011-01~2026-12`, 192개월) 누락 월 0건 확인 및 `2026-12` 최신분 **`+25,289건`** 신규 적재 (스킵 0건).
- ✓ **미확보 좌표·바운더리 복구 API 4종 추가 (`sj-lab-scheduler`)**:
  - `GET /scheduler/estate/complex/recover`: 아파트 도로명·지번·키워드 + VWorld `POINT(lon lat)` 필지 복구 (`RECOVER_MISS_V11` 마킹)
  - `GET /scheduler/estate/offi/complex/recover`: 오피스텔 좌표·포인트 필지 복구 (`RECOVER_MISS` 마킹)
  - `GET /scheduler/estate/rh/complex/recover-boundary`: 좌표 보유·바운더리 미확보 빌라 VWorld `POINT(lon lat)` 복구 + 동일 PNU 전파
  - `GET /scheduler/estate/rh/complex/recover-failed`: `FAILED` 빌라 Kakao 키워드 + VWorld `POINT(lon lat)` 재시도
- ✓ **대용량 배치 성능 최적화**:
  - 연립·다세대 5개 배치 엔드포인트에 `includeStats` 옵션(기본 `true`, 배치 루프 시 `false`) 추가해 매 배치마다 26.7만 건 PostGIS 테이블 풀스캔(`rhStats`)을 생략하도록 개선
  - `selectPendingRhBoundaryDongs` · `selectRhComplexesForBoundary`에 `geom IS NOT NULL` 조건을 맞춰 부분 인덱스(`ix_rh_complex_boundary_pending`) 활용
  - `selectRhComplexesForPointBoundary` · `selectFailedRhComplexesForRecovery`에서 불필요한 전체 정렬(`ORDER BY`)을 제거해 조기 종료 `LIMIT` 스캔으로 전환
- ✓ **전수 복구 결과**:
  - `estate.apt_complex`: 바운더리 `44,089 → 44,389 / 44,633` (**+300건**, **99.45%**)
  - `estate.offi_complex`: 바운더리 `19,947 → 20,005 / 20,056` (**+58건**, **99.75%**, 좌표 보유분 100%)
  - `estate.rh_complex`: 신규 `+15건` 동기화(`266,867건`) · PNU 파생 `+8,560건` · 좌표 **`+3,445건`**(`~260,073건`, `PENDING` 0건) · 바운더리 **`+3,559건+`**(`~259,818+건`, **97.36%+**, 좌표 보유분 99.9%+ · 전국 252개 시군구 `FAILED` 재시도 완료)

## 4. 건드리지 않은 것

- DB 스키마(DDL) 및 에이전트 직접 DML은 실행하지 않았고, 모든 데이터 적재·복구는 `sj-lab-scheduler` API를 통해 수행했습니다.
- `sj-lab`의 타 작업 변경분(`README.md`, `docs/system-architecture.md`, `trash/2026-12-17/`)은 건드리지 않았습니다.

## 5. 예외 처리

- 모든 복구 엔드포인트에 연속 5회 오류 · API 할당량 초과(`QuotaExceededException`) 서킷 브레이커를 적용해 미응답 건이 오탐 마킹되지 않도록 보호했습니다.
- 조회 불가한 철거·구지번·비정형 건물명 건은 `RECOVER_MISS` / `RECOVER_MISS_V11`로 마킹해 무한 재시도를 방지했습니다.

## 6. 확인한 것

- `sj-lab-scheduler` JDK 17 패키징(`mvnw.cmd package -DskipTests`) `BUILD SUCCESS` 확인 및 푸시 완료(`989cd5a`).
- 아파트 · 오피스텔 · 빌라 전 단계 복구 배치 및 전국 252개 시군구 `FAILED` 스윕 정상 종료 확인.
