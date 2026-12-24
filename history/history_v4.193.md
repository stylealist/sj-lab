# 임장노트 대규모·준대규모점포(`map.mart`) 레이어 추가 및 전국 전수 수집

- 날짜: 2026-12-24

## 1. 뭐 했는지

임장노트 지도 주변시설(`생활·편의`)과 단지 상세 주변 환경 요약에 **대형마트 · 백화점 · 복합쇼핑몰 · 준대규모점포(SSM)** 레이어(`mart`)를 추가했습니다. 행정안전부 `대규모점포 조회서비스` API를 통해 전국 영업 중 점포 `2,982건`을 수집·적재하고, 원천 TM 좌표(`EPSG:5174`) 변환 및 누락분 Kakao 지오코딩 보완을 통해 `2,901건(97.3%)`의 공간 좌표(`geom`)를 확보했습니다.

```
임장노트에서 받을만한 레이어 추천해줘
4번 실제로 받을 수 있는지 체크해줘
신청 완료했어
ddl 실행했어 진행해줘
이어서 진행해줘
```

## 2. 본 파일 / 바뀐 파일

- `sj-lab` `db/map/map_mart.sql` (새 파일 — `map.mart` DDL 및 `openapi_svc` 조회 권한)
- `sj-lab-scheduler` `src/main/java/com/example/scheduler/dto/MartInfoDto.java` (새 파일, `264c4ba`)
- `sj-lab-scheduler` `src/main/java/com/example/scheduler/controller/ApisDataSchedulerController.java` (`264c4ba`)
- `sj-lab-scheduler` `src/main/java/com/example/scheduler/service/ApisDataService.java` (`264c4ba`)
- `sj-lab-scheduler` `src/main/java/com/example/scheduler/service/impl/ApisDataServiceImpl.java` (`264c4ba`)
- `sj-lab-scheduler` `src/main/java/com/example/scheduler/mapper/ApisDataMapper.java` (`264c4ba`)
- `sj-lab-scheduler` `src/main/resources/mapper/ApisDataApi.xml` (`264c4ba`)
- `sj-lab-estate` `src/main/java/com/sjlab/estate/service/EstateService.java` (`553c951`)
- `sj-lab-estate` `src/main/resources/mapper/EstateMapper.xml` (`553c951`)
- `sj-lab-estate-web` `src/assets/facility-icons/mart.png` (새 파일, `585e258`)
- `sj-lab-estate-web` `src/components/FacilityLayers.js` (`585e258`)
- `sj-lab` `history/history_v4.193.md` (새 파일)

## 3. 구현 및 수집한 내용

- ✓ **DB 스키마 (`sj-lab/db/map/map_mart.sql`)**: `map.mart` 테이블(`mng_no` PK, `geom geometry(Point, 3857)` GiST 인덱스, `sals_stts_cd` 상태 인덱스, `GRANT SELECT TO openapi_svc`) 정의 및 사용자 실행 확인.
- ✓ **수집 파이프라인 (`sj-lab-scheduler`)**:
  - `GET /scheduler/apis/mart/list` 엔드포인트 및 매일 `05:50` 정기 스케줄(`@Scheduled(cron = "0 50 05 * * *")`) 추가.
  - 공공데이터포털 `https://apis.data.go.kr/1741000/large_scale_retail_stores/info` (`returnType=json`, `numOfRows=100`, `cond[SALS_STTS_CD::EQ]=01`) 연동, 활용신청 키(`APIS_SERVICE_KEY` → `APIS_SERVICE_KEY_2`) 자동 선택.
  - 원천 좌표(`CRD_INFO_X/Y`)를 Bessel 중부원점 `EPSG:5174`로 확인(Kakao 실측 오차 7.6m)해 PostGIS `ST_Transform`으로 `EPSG:3857` `geom` · `EPSG:4326` `lon/lat` 저장.
  - 원천 좌표 누락 건은 Kakao 지오코딩(도로명 → 정제 도로명 → 지번 → 시군구+점포명 키워드 폴백, 연속 5회 오류 서킷 브레이커)으로 보완.
- ✓ **백엔드 조회 (`sj-lab-estate`)**:
  - `EstateService`의 `NEARBY_LABELS`(`"대형마트·백화점"`), `FACILITY_KINDS`, `OPTIONAL_KIND_TABLES`(`"mart" → "map.mart"`) 등록.
  - `EstateMapper.xml`의 `existsKindRow`, `selectFacilityPins`(bbox 격자 샘플링 + 점포명·구분·규모·주소 팝업 JSON), `selectNearbyFacilities`, `selectNearestFacilities`에 영업 중(`coalesce(sals_stts_cd, '01') = '01'`) 조건 반영.
- ✓ **프론트엔드 (`sj-lab-estate-web`)**:
  - `mart.png`(32×32 RGBA 쇼핑카트 아이콘) 추가 및 `FacilityLayers.js`의 `생활·편의(life)` 그룹에 `대형마트·백화점`(`needsServer: true`) 토글 추가.
- ✓ **전국 전수 수집 결과** (소요 `56.3초`, 30페이지):
  - 총 적재 **`2,982건`**, 좌표(`geom`) 확보 **`2,901건` (97.3%)** — 원천 `EPSG:5174` 변환 `2,493건` + Kakao 보완 `408건` (미확보 `81건`은 주소 미기재·개시전 신축 부지).
  - 주요 업태: 대형마트 `495건`, 복합쇼핑몰 `223건`(스타필드 하남·고양·수원·청라·안성·창원 등), 쇼핑센터 `185건`, 전문점 `101건`, 백화점 `98건`(현대백화점 판교점 등), 시장 `177건`, 준대규모점포(SSM)·기타 `1,703건`.

## 4. 건드리지 않은 것

- 에이전트에서 DB DDL/DML을 직접 실행하지 않았으며, DDL은 사용자 실행 후 `sj-lab-scheduler` API로만 적재했습니다.
- 동시 작업 중인 타 세션 변경분(`sj-lab-estate` `EstateService.java`의 캐시 예열 변경분, `sj-lab-estate-web` `api.js`·`ComplexDetail.js`·`SimilarComplexes.js`, `sj-lab` `trash/`)은 커밋에 섞지 않고 작업 트리 그대로 보존했습니다.

## 5. 예외 처리

- API 키 1번이 미신청(HTTP 403 code 30)인 경우 자동으로 2번 키로 폴백합니다.
- Kakao 지오코딩은 연속 5회 오류 시 즉시 중단(서킷 브레이커)해 전체 적재가 실패하지 않도록 보호합니다.
- `map.mart` 테이블이 없거나 비어 있는 환경에서는 `OPTIONAL_KIND_TABLES` 검사로 `mart` 레이어만 자동으로 숨겨져 기존 주변시설 조회에 영향이 없습니다.

## 6. 확인한 것

- ✓ `sj-lab-scheduler` 패키징(`mvnw.cmd package -DskipTests`) 성공 및 `GET /scheduler/apis/mart/list` 실수집 `2,982건` 적재 확인.
- ✓ `sj-lab-estate` 단위 테스트 **55/55 통과**(`Failures: 0, Errors: 0`) 및 로컬 재빌드·기동 후 `mart` API 실응답 검증.
- ✓ `sj-lab-estate-web` 프로덕션 웹팩 빌드(`npm run build`) 성공.
- ✓ `map.mart` `openapi_svc` `SELECT` 권한 `True` 확인.
