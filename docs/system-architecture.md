# sj-lab 시스템 전체 구조 (DB → 프론트엔드)

총괄 저장소(`sj-lab`)에서 띄운 세션이 DB부터 프론트엔드까지 한 번에 보고 작업하기 위한 지도입니다. 로컬 경로·포트·CORS는 `docs/dev-environment.md`, MCP·DB 접속은 `docs/mcp.md`를 봅니다. 각 저장소 코드 규칙의 원본은 그 저장소의 `CLAUDE.md`이며, 여기에는 저장소를 넘나들 때 필요한 사실만 요약합니다.

## 계층 구성

```
[브라우저] sj-lab-hub (첫 화면) · sj-lab-mapservice (지도) · sj-lab-openapi-web (API 활용 페이지)
           sj-lab-estate-web (임장 노트) · sj-lab-admin-web (관리자 페이지)
     │  getApiUrl("/map/...")  로컬 http://localhost:8100 / 운영 https://api.sj-lab.co.kr
     ▼
[게이트웨이] sj-lab-apigateway :8100 (Spring Cloud Gateway, CORS)
     │  /map/**        → lb://MAPSERVICE-REST
     │  /scheduler/**  → lb://SJ-LAB-SCHEDULER
     │  /fast-api-ai/** → lb://FAST-API-AI        (모두 Eureka에서 인스턴스 조회)
     │  /auth/**       → lb://SJ-LAB-AUTHSERVER
     │  /open-api/**   → lb://SJ-LAB-OPENAPI        (공개 API — 데이터는 mapservice-rest 중계)
     │  /estate/**     → lb://SJ-LAB-ESTATE          (부동산 실거래 조회)
     │  /admin/**      → lb://SJ-LAB-ADMIN           (관리자 페이지 조회, 조직 admin 은 전부 · 그 밖은 가린 값)
     ▼                                              ▲ 등록/조회
[백엔드] mapservice-rest   (조회, context-path /map) ─┐
[배치]   sj-lab-scheduler  (수집, context-path /scheduler) ─┼─ [디스커버리] sj-lab-discoveryServer :8761 (Eureka)
[AI]     fast-api-ai       (FastAPI :8000, root_path /fast-api-ai) ─┤
[인증]   sj-lab-authserver (로그인, context-path /auth) ─────────────┤
[부동산] sj-lab-estate     (조회, context-path /estate) ─────────────┤
[관리]   sj-lab-admin      (조회, context-path /admin) ──────────────┘
     │ 읽기: mapservice-rest (MyBatis, GeoJSON을 DB에서 조립)
     │ 쓰기: sj-lab-scheduler (공공 API 수집 → INSERT + CREATE OR REPLACE VIEW map.v_*_geojson)
     ▼
[DB] PostgreSQL 17 + PostGIS 3.4 (sjlab)            ← [외부] 공공데이터포털 · ITS · 생활안전지도
  ▲ qfield 스키마 적재
[동기화] sj-qfieldsync (파이썬 워커, 30초 주기) ← QFieldCloud ← [현장조사 앱] infra-manage-app (QField 포크)
```

**데이터가 지도에 뜨기까지**: scheduler cron이 외부 API 수집 → `map.*` 테이블 적재 → `map.v_*_geojson` 뷰 재생성 → mapservice-rest가 뷰의 `geojson` 컬럼 select → 게이트웨이 → 프론트 `map-wfs.js`. 즉 WFS 레이어의 **뷰 정의 원본은 DB가 아니라 scheduler의 매퍼 XML**입니다.

| 계층 | 저장소 · 로컬 경로 | 기술 스택 | Eureka 이름 | 코드 규칙 |
|---|---|---|---|---|
| 첫 화면 | `sj-lab-hub` · `C:\vscode_develop\sj-lab-hub` | React 18 + Webpack, 라우터 없이 `window.location.href`로 이동 | - | 그 저장소 `CLAUDE.md` |
| 지도 프론트엔드 | `sj-lab-mapservice` · `C:\vscode_develop\sj-lab-mapservice` | 순수 정적 JS(ES 모듈), OpenLayers·hls.js 벤더링, 빌드 도구 없음 | - | 그 저장소 `CLAUDE.md` + `docs/map-architecture.md`, `ui-conventions.md`, `external-services.md` |
| 게이트웨이 | `sj-lab-apigateway` · `C:\developer\workspace\sj-lab-apigateway` | Spring Boot 3.3.2, Spring Cloud 2023.0.3, Gateway(WebFlux) | `apigateway-service` | 그 저장소 `CLAUDE.md` |
| 디스커버리 | `sj-lab-discoveryServer` · `C:\developer\workspace\sj-lab-discoveryServer` | Spring Boot 3.3.2, Eureka Server | `discoveryservice` (자기 등록 안 함) | 그 저장소 `CLAUDE.md` |
| 총괄 | `sj-lab` · `C:\developer\workspace\sj-lab` | 문서·설정·스크립트·history (코드 없음) | - | 이 저장소 `CLAUDE.md` |
| 백엔드 | `mapservice-rest` · `C:\developer\workspace\mapservice-rest` | Spring Boot 3.3.2, MyBatis, PostgreSQL 드라이버 | `MAPSERVICE-REST` (`spring.application.name: mapservice-rest`) | 그 저장소 `CLAUDE.md` |
| 공개 API | `sj-lab-openapi` · `C:\developer\workspace\sj-lab-openapi` | Spring Boot 3.3.2, 카탈로그 JSON + RestTemplate 중계 | `SJ-LAB-OPENAPI` | 그 저장소 `CLAUDE.md` |
| 부동산 백엔드 | `sj-lab-estate` · `C:\developer\workspace\sj-lab-estate` | Spring Boot 3.3.2, MyBatis, PostgreSQL(읽기 전용) | `SJ-LAB-ESTATE` | 그 저장소 `CLAUDE.md` |
| 활용 페이지 | `sj-lab-openapi-web` · `C:\vscode_develop\sj-lab-openapi-web` | React 18 + Webpack(허브와 같은 구성) | - | 그 저장소 `CLAUDE.md` |
| 임장 노트(부동산 프론트) | `sj-lab-estate-web` · `C:\vscode_develop\sj-lab-estate-web` | React 18 + Webpack(활용 페이지와 같은 구성) | - | 그 저장소 `CLAUDE.md` |
| 관리자 백엔드 | `sj-lab-admin` · `C:\developer\workspace\sj-lab-admin` | Spring Boot 3.3.2, MyBatis, PostgreSQL(읽기 전용) | `SJ-LAB-ADMIN` | 그 저장소 `CLAUDE.md` |
| 관리자 페이지 | `sj-lab-admin-web` · `C:\vscode_develop\sj-lab-admin-web` | React 18 + Webpack(임장 노트와 같은 구성) | - | 그 저장소 `CLAUDE.md` |
| 배치 | `sj-lab-scheduler` · `C:\developer\workspace\sj-lab-scheduler` | Spring Boot 3.3.2, MyBatis, `@Scheduled` | `SJ-LAB-SCHEDULER` | 그 저장소 `CLAUDE.md`(도메인별 cron 표 포함) |
| AI | `fast-api-ai` · `C:\developer\workspace\fast-api-ai` | Python 3.12, FastAPI, py-eureka-client | `FAST-API-AI` (`APP_NAME: fast-api-ai`) | 그 저장소 `CLAUDE.md` |
| 인증 | `sj-lab-authserver` · `C:\developer\workspace\sj-lab-authserver` | Spring Boot 3.3.2, JWT(jjwt), QFieldCloud 로그인 위임 | `SJ-LAB-AUTHSERVER` | 그 저장소 `CLAUDE.md` |
| DB | 개발 DB `sjlab` (MCP `sjlabDevDb`, 읽기 전용) | PostgreSQL 17.0 + PostGIS 3.4.3 | - | `docs/analysis/*.md` |
| 배포 | `sj-lab-k8s-manifests` · `C:\developer\workspace\sj-lab-k8s-manifests` | 서비스별 Helm 차트, ArgoCD GitOps 소스 | - | 그 저장소 `CLAUDE.md` |
| 현장조사 앱 | `infra-manage-app` · `C:\vscode_develop\infra-manage-app` | QField 포크(C++/QML, CMake+vcpkg). 기본 브랜치 `master` | - | 그 저장소 `CLAUDE.md` |
| 수집 동기화 | `sj-qfieldsync` · `C:\vscode_develop\sj-qfieldsync` | 파이썬 단일 워커(30초 주기), QFieldCloud → PostGIS | - | 그 저장소 `CLAUDE.md` |

**뷰와 생성 주체 (scheduler 매퍼 XML 기준)**: `map.v_convenience_store_geojson`, `v_bus_stop_info_geojson`, `v_cctv_info_geojson`, `v_pharmacy_info_geojson`, `v_hospital_info_geojson`, `v_government_office_geojson`, `v_fclt_info`, `v_fclt_info_geojson`. `qfield.facility_total_view`와 `public.g_sido/g_sgg/g_emd`는 scheduler가 만들지 않습니다.

**시설물 데이터의 출처 (QField 계열)**: 현장조사 앱 `infra-manage-app`(QField 포크)으로 입력한 데이터가 QFieldCloud(**https://qfield.sj-lab.co.kr**)에 올라가고, `sj-qfieldsync` 워커가 30초 주기로 변경된 프로젝트만 감지해 GPKG를 내려받아 PostGIS `qfield` 스키마로 적재합니다. 프로젝트 테이블이 추가·삭제되면 같은 워커가 **`qfield.facility_total_view`(통합 뷰)를 재생성**합니다 — 즉 이 뷰의 정의 주체는 `sj-qfieldsync`입니다. 시설물 컬럼이 바뀌면 그 저장소부터 확인하세요.

**설정 테이블 `map.facility_icon`**: 지도 시설물 아이콘(종류 판별 키워드·라벨·SVG 글리프·색상)을 담습니다. 생성·초기데이터 스크립트는 `sj-lab/db/map/map_facility_icon.sql`이며, **DDL 실행은 에이전트가 하지 않고 DB 권한이 있는 담당자가 직접 합니다**(프로젝트 규칙). 테이블이 없으면 API가 빈 배열을 돌려주고 프론트는 내장 기본 아이콘으로 동작하므로, 스크립트 실행 전에도 지도는 정상입니다. 아이콘을 추가·변경할 때는 프론트 코드가 아니라 이 테이블 행을 고칩니다.

**표 생성 스크립트(DDL)는 이 저장소의 `db/<스키마>/*.sql`에 모여 있습니다**(`map/`은 mapservice-rest, `api/`는 sj-lab-openapi가 씁니다). 실행은 에이전트가 하지 않고 DB 담당자가 합니다 — 순서와 "실행 전에는 무엇이 막히는지"는 `db/README.md` 참고.

## API 계약 (DB ↔ 백엔드 ↔ 프론트)

게이트웨이는 경로를 벗기지 않고 `/map/...`을 그대로 넘기며, 백엔드 context-path가 `/map`이므로 컨트롤러 매핑은 `/map` 뒤 부분입니다.

| 외부 경로 (게이트웨이) | 백엔드 컨트롤러 | DB 원천 | 프론트 호출 위치 |
|---|---|---|---|
| `GET /map/convenience-store?bbox=&limit=` | `WfsController` | `map.convenience_store`(bbox) / `map.v_convenience_store_geojson`(전체) | `js/modules/map/map-wfs.js` |
| `GET /map/busStop-info?bbox=&limit=` | `WfsController` | `map.bus_stop_info`(bbox) / `map.v_bus_stop_info_geojson`(전체) | `map-wfs.js` |
| `GET /map/cctv-info?bbox=&limit=` | `WfsController` | `map.cctv_info`(bbox) / `map.v_cctv_info_geojson`(전체) | `map-wfs.js` |
| `GET /map/pharmacy-info?bbox=&limit=` | `WfsController` | `map.pharmacy`(bbox) / `map.v_pharmacy_info_geojson`(전체) | `map-wfs.js` |
| `GET /map/hospital-info?bbox=&limit=` | `WfsController` | `map.hospital`(bbox) / `map.v_hospital_info_geojson`(전체) | `map-wfs.js` |
| `GET /map/governmentOffice-info?bbox=&limit=` | `WfsController` | `map.government_office`(bbox) / `map.v_government_office_geojson`(전체) | `map-wfs.js` |
| `GET /map/school-info?bbox=&limit=` | `WfsController` | `map.school`(bbox · 폐교 제외) | 공개 API `/v1/school` |
| `GET /map/park-info?bbox=&limit=` | `WfsController` | `map.park`(bbox) | 공개 API `/v1/park` |
| `GET /map/library-info?bbox=&limit=` | `WfsController` | `map.library`(bbox) | 공개 API `/v1/library` |
| `GET /map/market-info?bbox=&limit=` | `WfsController` | `map.market`(bbox) | 공개 API `/v1/market` |
| `GET /map/mart-info?bbox=&limit=` | `WfsController` | `map.mart`(bbox · 영업 중) | 공개 API `/v1/mart` |
| `GET /map/qfield/facilities?sidoCd=&sggCd=&emdCd=` | `QfieldFacilityController` | `qfield.facility_total_view` + `public.g_emd` | `js/modules/map/map-facility.js` |
| `GET /map/qfield/facilities/{totalId}` | `QfieldFacilityController` | `qfield.facility_total_view`, `public.g_emd/g_sgg/g_sido` | `map-facility.js` |
| `GET /map/qfield/facilities/{totalId}/media?path=` | `QfieldFacilityController` → `QfieldMediaService` | `qfield.facility_total_view` + QFieldCloud 원본 파일 | `map-facility.js` (`buildFacilityMediaUrl`) |
| `GET /map/qfield/facility-icons` | `QfieldFacilityController` | `map.facility_icon` | `map-facility.js` (`loadFacilityIconConfig`) |
| `GET /map/qfield/facilities/{totalId}/office-works` | `QfieldOfficeWorkController` | `map.facility_office_work` (+ `facility_total_view` 존재 확인) | 프론트 내업 화면 |
| `POST /map/qfield/facilities/{totalId}/office-works` | `QfieldOfficeWorkController` | `map.facility_office_work` | 프론트 내업 화면 |
| `PUT /map/qfield/office-works/{workId}` | `QfieldOfficeWorkController` | `map.facility_office_work` | 프론트 내업 화면 |
| `DELETE /map/qfield/office-works/{workId}` | `QfieldOfficeWorkController` | `map.facility_office_work` (소프트 삭제) | 프론트 내업 화면 |
| `POST /map/qfield/office-works/{workId}/photos` (multipart `file`, `kind`) | `QfieldOfficeWorkPhotoController` | `map.facility_office_work_photo` (바이너리) | 프론트 내업 화면 |
| `GET /map/qfield/office-works/{workId}/photos` | `QfieldOfficeWorkPhotoController` | `map.facility_office_work_photo` | 프론트 내업 화면 |
| `GET /map/qfield/office-works/{workId}/photos/{photoId}` | `QfieldOfficeWorkPhotoController` | `map.facility_office_work_photo.content` | 프론트 내업 화면 (`<img src>`) |
| `DELETE /map/qfield/office-works/{workId}/photos/{photoId}` | `QfieldOfficeWorkPhotoController` | `map.facility_office_work_photo` (소프트 삭제) | 프론트 내업 화면 |
| `GET /check` | `GatewayCheckController`(sj-lab-apigateway) | 없음(게이트웨이가 직접 답함) | `sj-lab-hub` 첫 화면 상태 띠 |
| `GET /open-api/catalog` | `ApiCatalogController`(sj-lab-openapi) | 없음(정적 JSON) | `sj-lab-openapi-web` 전체 화면 |
| `GET /open-api/v1/...` (31개) | `ApiProxyController`(sj-lab-openapi) | mapservice-rest `/map/**` · sj-lab-estate `/estate/**` · fast-api-ai `/fast-api-ai/**` 중계 | `sj-lab-openapi-web` 실행해보기 |
| `GET /open-api/v1/estate/{propertyType}/...` (13개, `apt`·`offi`·`villa`) | 같음 | sj-lab-estate 중계 — 매매·전월세·순위·단지(검색·상세·추세·내역·**주변 환경**·**단지 영역**) | **집계가 무거운 것은 `sggCd`·`sidoCd` 필수** |
| `GET /open-api/v1/similar/{propertyType}/{seq}?limit=` | 같음 | fast-api-ai `/fast-api-ai/similar/**` 중계(2026-12-24) | 비슷한 단지 — 색인 준비 전이면 200 + `ready:false`, 빌라는 연립다세대(`-R`)만 |
| `GET /open-api/v1/{편의점·버스정류장·CCTV·약국·병원·관공서·학교·도시공원·도서관·전통시장·대형마트}?bbox=&limit=` | `ApiProxyController` | 위와 같음 (공공데이터 11종) | **`bbox` 필수**(없으면 400 `MISSING_PARAMETER`) |
| `GET /map/admin-area/sido` | `QfieldFacilityController` | `public.g_sido` | `map-facility.js` |
| `GET /map/admin-area/sgg?sidoCd=` | `QfieldFacilityController` | `public.g_sgg` | `map-facility.js` |
| `GET /map/admin-area/emd?sggCd=` | `QfieldFacilityController` | `public.g_emd` | `map-facility.js` |
| `GET /estate/status` | `EstateController`(sj-lab-estate) | 없음(설정) | `sj-lab-estate-web` `App.js` |
| `GET /estate/{propertyType}/meta` | 같음 | `estate.apt_trade`·`estate.apt_rent`(건수는 `reltuples` 추정) | 요약 카드 |
| `GET /estate/{propertyType}/regions` | 같음 | `estate.apt_trade` + `public.g_sgg`·`g_sido` | 시도·시군구 선택(한 응답으로 둘 다) |
| `GET /estate/{propertyType}/regions/emd?sggCd=` | 같음 | `estate.apt_trade`(자연키 인덱스) | 읍면동 선택 |
| `GET /estate/{propertyType}/trade?sggCd=&umdNm=&aptNm=...` | 같음 | `estate.apt_trade` | 매매 목록 |
| `GET /estate/{propertyType}/trade/monthly?...` | 같음 | `estate.v_apt_trade_monthly` | 매매 추세 |
| `GET /estate/{propertyType}/rent/monthly?...` | 같음 | `estate.v_apt_rent_monthly` | 전월세 추세 |
| `GET /estate/{propertyType}/trade/ranking?sidoCd=...` | 같음 | `estate.apt_trade` | 지역 순위(시도 범위) |
| `GET /estate/{propertyType}/complexes?sggCd=&umdNm=&q=` | 같음 | `estate.apt_trade` | 단지 찾기 |
| `GET /estate/{propertyType}/complexes/search?q=&limit=` | 같음 | `estate.apt_complex` + `public.g_sgg` (메모리 색인 6시간) | 지도 위 전국 단지 검색 — **이름·지번·도로명**(`ComplexSearch.js`, `matched_by`) |
| `GET /estate/{propertyType}/complexes/{aptSeq}` | 같음 | `estate.apt_trade`, 매매가 없으면 `estate.apt_rent` | 단지 기본 + 평형별 요약(`trade_available`, `sgg_cd`·`sgg_nm`) |
| `GET /estate/{propertyType}/complexes/{aptSeq}/monthly` | 같음 | `estate.apt_trade` | 단지(평형) 매매 추세 |
| `GET /estate/{propertyType}/complexes/{aptSeq}/rent/monthly` | 같음 | `estate.apt_rent` | 단지(평형) 전월세 추세 |
| `GET /estate/{propertyType}/complexes/{aptSeq}/trades` | 같음 | `estate.apt_trade` | 단지(평형) 매매 거래 내역 |
| `GET /estate/{propertyType}/complexes/{aptSeq}/rent/trades` | 같음 | `estate.apt_rent` | 단지(평형) 전월세 거래 내역 |
| `GET /estate/{propertyType}/complexes/{aptSeq}/nearby?radius=` | 같음 | `estate.apt_complex` + `map.school`·`park`·`library`·`market`·`mart`·`bus_stop_info`·`convenience_store`·`pharmacy`·`hospital`·`government_office`·`cctv_info` | 단지 주변 환경 — **가장 가까운 한 곳의 이름·거리**(`ComplexDetail.js`) |
| `GET /estate/{propertyType}/map/regions?level=sido\|sgg\|emd&sidoCd=&sggCd=&fromYm=&toYm=&stats=` | 같음 | `public.g_sido/g_sgg/g_emd` + `estate.apt_trade` | 지도 경계 색칠(`EstateMap.js`) |
| `GET /estate/{propertyType}/map/complexes?bbox=&fromYm=&toYm=&limit=` | 같음 | `estate.apt_complex` + `estate.apt_trade`, 매매가 없는 단지는 `estate.apt_rent` | 지도 아파트 핀(`EstateMap.js`, `trade_available`) |
| `GET /estate/{propertyType}/map/facilities?bbox=&kinds=` | 같음 | `map.convenience_store`·`bus_stop_info`·`pharmacy`·`hospital`·`government_office`·`cctv_info`·**`school`**·**`park`**·**`daycare`**·**`library`**·**`market`**·**`mart`**(읽기만) | 지도 주변시설 레이어(`FacilityLayers.js`·`EstateMap.js`) — **교통·의료·교육·생활·녹지로 묶여 있다**(12종류) |
| `GET /fast-api-ai/similar/status` | `routes/similar/similar_complex.py`(fast-api-ai) | 없음(서버 메모리의 색인 상태) | 비슷한 단지 색인 준비 여부 · 단지 수 · 유형 8개(로그인 불필요, 2026-12-24) |
| `GET /fast-api-ai/similar/{propertyType}/{seq}?limit=` (`apt`·`offi`·`villa`) | 같음 → `service/similar_complex.py` | 하루 한 번 `estate.apt_*`·`offi_*`·`rh_*`(단지 · 매매 · 전월세) + `map.school`·`park`·`bus_stop_info`·`convenience_store`·`hospital` 을 읽어 **종류마다 따로** 만든 메모리 색인(읽기 전용 연결) | 단지 상세 "비슷한 단지"(`SimilarComplexes.js`) — **같은 종류끼리 20km 안 한 목록**(가까울수록 · 같은 구일수록 앞) · 이유 · 유형. 빌라는 연립다세대(`-R`)만, 단독 · 다가구(`-S`)는 200 + `NOT_SUPPORTED`. 준비 전이면 200 + `ready:false`. 옛 주소 `/similar/apt/{aptSeq}` 도 그대로 된다 |
| `GET /fast-api-ai/compare/status` | `routes/compare/compare_summary.py`(fast-api-ai) | 없음(서버 메모리 · 언어 모델 서버 상태) | 비교 요약 준비 여부 · 언어 모델 상태(`llm.reason`) · 오늘 만든 요약 수 · 쓴 수 · 버린 수(로그인 불필요, 2026-12-28). 관리자 수집 현황 "AI 분석" 의 "비교 요약 · 언어 모델" 줄 |
| `POST /fast-api-ai/compare/summary` (`{property_type, llm, complexes:[…]}`, 2 ~ 4곳) | 같음 → `service/compare_summary.py` · `service/llm_writer.py` | 없음 — 화면이 보낸 숫자 · 이름만(DB 를 읽지 않는다). 작은 언어 모델 Qwen3 1.7B 를 이 서버 안 `llama-server`(127.0.0.1)로 돌린다 | 나란히 비교 창 "한눈에 보기"(`ComplexCompare.js`, 2026-12-28) — 사실 목록(`facts`) · 표 문장(`template`) · 요약(`summary`, `by`=`template`/`llm`, 걸러 버리면 `llm_reason`). **로그인 필요**(authserver `/auth/me`), 한 사람 10분에 모델 30 · 표 120번(넘으면 429). 공개 API 에는 열지 않음 |
| `GET /estate/member/status` | `MemberController`(sj-lab-estate) | 없음(표 유무 확인) | 회원 기능 켤지 판단(`App.js`) — **로그인 불필요** |
| `GET /estate/member/me` | 같음 | `member.estate_*` | 내 정보(`MyEstate.js`) |
| `GET /estate/member/favorites` · `/favorites/keys` | 같음 | `member.estate_favorite` + `estate.apt_trade`·`apt_rent`(새 거래 수) | 관심 단지 목록 · 별 모양 판단 |
| `POST`·`DELETE /estate/member/favorites/{aptSeq}`, `POST .../seen` | 같음 | `member.estate_favorite` | 담기 · 빼기 · "새 거래" 지우기 |
| `GET /estate/member/favorites/targets` | 같음 | `member.estate_favorite`(`target_*`) + `apt_trade`·`apt_rent` | 목표가를 정해 둔 단지만 — 지도 🔔 표시 |
| `PUT`·`DELETE /estate/member/favorites/{aptSeq}/target` | 같음 | `member.estate_favorite` | 목표가 정하기 · 끄기 |
| `GET /estate/member/kakao/status` · `/authorize-url` | `KakaoController`(sj-lab-estate) | `member.estate_kakao` | 카카오톡 알림 연결 상태 · 동의 화면 주소. `visit_notify_ready` 는 임장 날 알림 칸이 있는지만 알려 준다 |
| `PUT`·`DELETE /estate/member/kakao/link`, `PUT /enabled`, `POST /test` | 같음 | `member.estate_kakao` + 카카오 API | 연결 · 해제 · 켜고 끄기 · 시험 발송 |
| `PUT /estate/member/kakao/new-deal` | 같음 | `member.estate_kakao.notify_new_deal` | **새 거래도 받을지**(2026-12-08, 기본 꺼짐) |
| `GET`·`DELETE /estate/member/recent`, `POST /estate/member/recent/{aptSeq}` | 같음 | `member.estate_recent` | 최근 본 단지 |
| `GET /estate/member/notes`, `GET`·`PUT`·`DELETE /estate/member/notes/{aptSeq}` | 같음 | `member.estate_note` | 단지 메모 |
| `GET /estate/member/reviews`, `GET`·`PUT`·`DELETE /estate/member/reviews/{aptSeq}` | 같음 | `member.estate_review` + `member.estate_review_listing` + `estate.apt_trade`(호가 비교) | 임장 체크리스트 + **본 매물 여러 개**(`listings`·`listing_max`, 매물마다 `asking_ref_*`·`asking_gap_pct`)(`VisitReview.js`·`ComplexCompare.js`·`askingRef.js`) |
| `POST`·`GET /estate/member/reviews/{aptSeq}/files`, `GET`·`DELETE .../files/{fileId}` | 같음 | `member.estate_review_file`(바이너리) | 임장 사진·동영상(`VisitReview.js`) |
| `GET /estate/member/plans?status=&from=` · `POST /estate/member/plans/{aptSeq}` | 같음 | `member.estate_visit_plan` | 임장 계획 — 가 볼 단지·날짜. 저장 본문에 `notify_kakao` 가 있으면 임장 날 카카오톡 알림, **고칠 때는 `from_plan_id`**(날짜를 옮기면 옛 날짜 계획을 지운다)(`VisitPlans.js`) |
| `PUT /estate/member/plans/{planId}/status` · `DELETE /estate/member/plans/{planId}` | 같음 | 같음 | 다녀옴 · 취소 · 되돌림 · 지우기 |
| `PUT /estate/member/plans/{planId}/notify` | 같음 | `member.estate_visit_plan.notify_kakao` | 임장 날 카카오톡 알림 켜기·끄기. 갈 예정만. 다시 켜면 보낸 기록을 비운다 |
| `POST`·`GET /estate/member/shares`, `DELETE /estate/member/shares/{shareId}` | `ShareController`(sj-lab-estate) | `member.estate_report_share` | 임장 보고서 링크 공유 만들기 · 내 링크 · 끄기(2026-12-30, `ShareLinkButton.js`·`SharedReports.js`). 열린 링크 한 사람 50개, 끈 링크는 다시 켜지 않는다 |
| `GET /estate/share/{token}` · `GET /estate/share/{token}/files/{aptSeq}/{fileId}` | 같음 | `member.estate_report_share` + 주인의 `estate_review`·`estate_review_listing`·`estate_review_file`·`estate_note`(열 때마다 지금 값) | 링크로 받은 보고서 · 사진(`share.html` · `share.js`). **로그인 없이** 열린다. 주인 아이디는 싣지 않고, 사진은 링크에 담긴 단지 것만. 공개 API 에는 열지 않음 |
| `GET /estate/member/route/status` | `RouteController`(sj-lab-estate) | 없음(TMAP 키 유무 · `bike_ready` · `transit_ready` · `intercity_ready`) | 동선 카드에 걷기 · 차 · 자전거 버튼을 그릴지 — **로그인 불필요** |
| `POST /estate/member/route` (`{mode: walk\|car\|bike, stops:[{lon,lat}]}`) | 같음 | 없음 — 걷기 · 차는 **TMAP(SK open API) 중계**(구간마다 갈림길 안내 `guide`), 자전거는 **OpenStreetMap 자전거 길(OSRM)**, 10분 메모리 보관 | 임장 동선 · 단지까지 길찾기의 구간별 실제 길 · 거리 · 시간(`useRoadRoute.js`·`RouteCard.js`·`EstateMap.js`·`DirectionsDetail.js`) |
| `GET /estate/member/route/places?q=&lon=&lat=` | 같음 | 없음 — **TMAP 장소 검색 중계** | 길찾기의 출발 · 도착 찾기(`DirectionsPicker.js`) |
| `GET /estate/member/route/address?lon=&lat=` | 같음 | 없음 — **TMAP 리버스 지오코딩 중계** | 지도 오른쪽 클릭 · 길게 누르기로 고른 점의 이름(`EstateMap.js`) |
| `POST /estate/member/route/transit` (`{from:{lon,lat}, to:{lon,lat}}`) | 같음 | 없음 — **카카오 대중교통 중계(전국)**, 안 되면 공공데이터포털 서울 환승경로(수도권). 10분 메모리 보관 | 길찾기의 대중교통 경로 · 요금 · 지도 위 버스 · 지하철 선(`transitRoute.js`·`DirectionsCard.js`·`EstateMap.js`). 키 없음 · 결과 없음 · 한도는 200 + `ok:false`, `provider` 가 어느 쪽 답인지 알린다 |
| `GET /admin/status` | `AdminController`(sj-lab-admin) | 없음(`select 1` DB 확인) | 관리자 서버 가동·DB 준비·관리자 판정 기준(`admin_source`)(비인증, Verify 용) |
| `GET /admin/me` | 같음 | authserver `/auth/me` 의 `qfc_org_admin` | 로그인 계정 및 관리자 권한 여부(`is_admin`, `view_mode`=`admin`/`tour`, `admin_source`)(`App.js`, 관리자가 아니면 둘러보기 모드) |
| `GET /admin/overview?refresh=` | 같음 | Eureka + `member`·`api`·`estate`·`map`·`qfield` | 종합 대시보드 KPI(`OverviewPanel.js`) — 다섯 묶음을 함께 읽고(2026-12-22, 1.4초 → 0.25초) 서비스 상태 말고는 서버가 2분마다 뒤에서 미리 채워 둠(한동안 안 본 뒤 첫 화면도 0.1초 안팎). 로그인 필요, 관리자가 아니면 `masked:true` |
| `GET /admin/services?refresh=` | 같음 | Eureka `DiscoveryClient` + 경량 HTTP 응답 측정(15초 캐시) | "서비스 상태" 탭(`ServicesPanel.js`, 2026-12-23 부터 `/admin/deploys` 와 함께 서비스마다 카드 한 장) — 로그인 필요, 둘러보기는 내부 주소 가림 |
| `GET /admin/members` | 같음 | `member.estate_*`(토큰 컬럼 미조회, 임장 사진은 바이너리 · 본 매물은 중개사 칸 미조회) | 회원 활동 요약 · 회원별 집계(2026-12-24 부터 임장 사진 · 영상과 본 매물 건수도) · 최근 활동 20건(`MembersPanel.js`) — 로그인 필요, 둘러보기는 아이디 · 단지 가림 |
| `GET /admin/openapi?days=` | 같음 | `api.openapi_api_key`·`api.openapi_api_usage`(`key_hash` 미조회) | OpenAPI 키 요약 · 일별 호출량 · API별 통계 · 키 목록(`OpenApiPanel.js`) — 로그인 필요, 둘러보기는 키 주인 · 앞자리 · 이름 가림 |
| `GET /admin/batches?refresh=` | 같음 | `estate.*`·`map.*`·`qfield.facility_total_view` + fast-api-ai `/similar/status`(60초 캐시, 2분마다 뒤에서 다시 셈) | 수집 표별 건수(대용량은 `reltuples` 추정) · 최근 적재 시각. 2026-12-24 부터 표 25개(연립다세대 · 단독다가구 실거래, 오피스텔 · 연립다세대 단지, 내업 기록을 더함)와 비슷한 단지 AI 색인 3줄(묶음 "AI 분석")("수집 현황" 탭 `BatchesPanel.js` 위쪽, 2026-12-23 부터 아래에 수집 달력이 함께 선다) — 로그인 필요 |
| `GET /admin/estate-calendar?refresh=` | 같음 | `estate.apt_trade`·`apt_rent`·`offi_*`·`rh_*`·`sh_*`의 `(deal_year, deal_month)` 인덱스(읽기만) | 실거래 수집 달력(`EstateCalendarPanel.js`, 2026-12-23, 같은 날 따로 된 탭에서 "수집 현황" 탭 아래쪽으로 옮김. 칸을 고르면 데이터 관리를 그 표 · 그 달로 연다) — 거래 연월별 건수 · 빠진 달(`MISSING`) · 적게 들어온 달(`LOW`, 앞뒤 6달 가운데값의 25% 아래) · 수집 멈춤(`stale`) · 경고. 4천만 건이라 화면을 열 때 세지 않고 마지막으로 센 값을 바로 줌 — 전 기간 일주일에 한 번(과 서버가 뜬 직후) · 최근 두 해 3시간마다, 이 서비스만의 일꾼에서(DB 가 느리면 한 표에 몇 분, 표 정리는 `db/estate/estate_vacuum_trade.sql`). 세는 중이면 `counting:true`, 화면이 20초마다 다시 물음 — 로그인 필요, 둘러보기도 같은 값 |
| `GET /admin/facility-repairs?refresh=` | 같음 | `qfield.facility_total_view` + `map.facility_office_work` + `public.g_emd`·`g_sgg`·`g_sido`(읽기만, 5분 캐시, 10분마다 뒤에서 다시 읽음) | 시설물 보수 처리 현황(`FacilityRepairPanel.js`, 2026-12-23) — 보수 필요 시설물의 최신 내업 상태(지도 서비스와 같은 규칙, 기록 없음 = `PENDING`) · 완료율 · 평균 처리 기간 · 시군구별 · 최근 12개월 · 목록 · 경고. 담당자 이름 · 전화 칸은 읽지 않음. 권한은 `db/admin/admin_grant_facility_read.sql`(뷰를 다시 만들어도 남게 스키마 기본 권한, 2026-12-23 실행 완료), 없으면 `NO_PRIVILEGE`. 다시 읽기가 실패하면 마지막으로 잘 읽은 값 + 경고(`stale:true`) — 로그인 필요, 둘러보기도 같은 값 |
| `GET /admin/deploys?refresh=` | 같음 | 없음 — 쿠버네티스 API(`sj-lab` 네임스페이스의 pods · deployments · statefulsets · metrics.k8s.io, 읽기 전용 Role `sj-lab-admin-read-workloads`). 클러스터 밖이면 Eureka 등록 시각(20초 캐시) | 배포 · 가동(2026-12-23, 같은 날 "서비스 상태" 탭 `ServicesPanel.js` 에 합침 — 서비스마다 카드 한 장) — 서비스마다 지금 떠 있는 판(이미지 태그) · 바꾸는 중인 판 · 가동 시간 · 재시작 · 마지막 종료 이유(OOMKilled 등)와 시각 · 메모리 사용량과 한도 · 경고(배포 멈춤 · OOMKilled · 한도 85 · 95% · Pending · Evicted). 파드 목록에 함께 오는 환경변수 값은 응답에 옮기지 않는다 — 로그인 필요, 둘러보기는 노드 · 인스턴스 이름 가림 |
| `GET /admin/integrations?refresh=` | 같음 | 없음 — Eureka 로 `SJ-LAB-ESTATE` · `SJ-LAB-AUTHSERVER` · `MAPSERVICE-REST` 서버를 하나하나 찾아 `/estate` · `/auth` · `/map` + `/internal/integrations` 를 받아 합침(30초 캐시) | 외부 연동(`IntegrationsPanel.js`, 2026-12-23, "모니터링" 묶음의 새 탭) — 연동마다 오늘 호출 · 성공 · 실패 · 평균 응답 · 실패 이유별 수 · 마지막 성공과 실패 · 우리 쪽 하루 한도와 가장 많이 쓴 서버의 수(`cap_peak`) · 잠시 멈춤 · 상태(`OK`·`IDLE`·`OFF`·`BLOCKED`·`KEY_ERROR`·`QUOTA`·`PARTIAL`·`CAP_REACHED`·`CAP_NEAR`·`DEGRADED`) · 경고. 서버 메모리에 센 값이라 다시 띄우면 0 부터. 수집 배치(scheduler)의 공공데이터 키는 없음(수집 현황 탭으로 봄) — 로그인 필요, 키 · 주소가 없어 둘러보기도 같은 값 |
| `GET <context>/internal/integrations` (estate · auth · map) | `IntegrationController`(세 서비스에 같은 클래스 복사) | 없음 — 서버 메모리의 `IntegrationMeter` | 관리자 서버만 부른다. **게이트웨이가 `/*/internal/**` 를 404 로 막고**, 게이트웨이를 거친 요청(`X-Sj-Lab-Gateway` 헤더)은 서비스도 404. 응답 판 `format:1` 을 바꾸면 관리자 `IntegrationStatusService` 와 함께 고칠 것 |
| `GET /admin/sites?refresh=` | 같음 | 없음 — 다섯 정적 사이트를 HTTP 로 받아 봄(60초 캐시, 5분마다 뒤에서 다시 점검) | 운영 사이트 점검(`SitesPanel.js`, 2026-12-23, 같은 날 따로 된 탭에서 "서비스 상태" 탭 아래쪽 칸으로 옮김, 경고는 그 탭 맨 위에 함께) — 사이트마다 표식 · 허브 화면이 대신 나오는지(`HUB_FALLBACK`) · 스크립트 파일 · 응답 시간 · 마지막 배포 시각(`Last-Modified`) · https 인증서 남은 날 · 경고. 판단은 `scripts/check-prod-sites.ps1` 과 같다 — 로그인 필요, 공개 주소라 둘러보기도 같은 값 |
| `GET /admin/db?refresh=` | 같음 | `pg_stat_database`·`pg_stat_activity`·`pg_class`·`pg_stat_all_tables`(읽기만, 30초 캐시, 2분마다 뒤에서 다시 읽음) | DB 상태판(`DbPanel.js`, 2026-12-23) — 크기(`relpages` 어림, 실제 파일 크기를 재면 60초) · 스키마별 · 큰 표 15개 · 연결(계정 · 프로그램별, `max_connections` 대비) · 지금 도는 쿼리 · 잠금 대기 · 캐시 적중률 · 경고(`alerts`). 조각마다 따로 읽어 하나가 시간을 넘겨도 나머지를 준다(`failed_parts`). 다른 계정의 상태 · 쿼리는 `pg_read_all_stats` 가 있어야 보인다(`activity.scope`, `db/admin/admin_grant_read_all_stats.sql`) — 로그인 필요, 둘러보기는 DB 계정 · 프로그램 이름 · 쿼리 글 가림 |
| `GET /admin/data/tables` | 같음 | `estate` · `map` · `qfield` 중 허용 목록 | 데이터 관리 표 목록(`DataPanel.js`) — 로그인 필요. 회원 표 · API 키 표는 없음 |
| `GET /admin/data/rows?table=&page=&q=&year=&month=&sgg_cd=&missing_coord=` | 같음 | 허용 목록의 표 | 고른 표의 줄, 한 쪽 50줄 + 쪽 번호용 `total_count` · `total_more` · `last_page`(1만 줄까지 셈). 실거래는 연도 · 월을 비우면 가장 최근 거래월, 시군구를 비우면 전국이고 최근 거래부터 줌(2026-12-22). 단지 표는 좌표 없는 줄만 볼 수 있음. 단지 주소 검색은 `db/estate/estate_complex_search_trgm.sql` 실행 후 — 로그인 필요, 둘러보기는 이름 · 주소 · 좌표 · 전화 가림 |
| `GET /admin/visits?days=` | 같음 | `stats.site_visit` | 사이트 접속 현황 — 오늘 · 기간 접속과 하루 방문자, 일별 추세, 사이트별(폰 비율 · 로그인 화면 본 수 값도 오지만 화면은 쓰지 않는다), **누가 들어왔나 · 최근 접속**(`people`·`recent`, 내 IP 는 `mine`)(`VisitsPanel.js`) — 로그인 필요, 둘러보기는 아이디 · IP 가림 |
| `POST /admin/visits` (`{site, path, mobile}`) | 같음 | `stats.site_visit`(쓰기 예외 ①, INSERT 만 · 아이디 · IP 함께) | 다섯 사이트의 로그인 확인 코드(`public/index.html` · 지도 `js/auth-gate.js`)와 authserver `login.html` — 늘 204, 로그인 화면만 출입증 없이 |
| `PUT /admin/openapi/policy` (`{owner_username, daily_quota, suspended, reason}`) | 같음 | `api.openapi_account_policy`(쓰기 예외 ②, 2026-12-22) | "API 관리" 탭 키 목록의 "관리"(`OpenApiPanel.js`) — 관리자만. 공개 API(`sj-lab-openapi`)가 호출마다 읽어 정지면 403 `API_KEY_SUSPENDED`, 한도가 있으면 그 값으로 429 |
| `GET /admin/notices` · `POST /admin/notices` · `PUT`·`DELETE /admin/notices/{noticeId}` | 같음 | `admin.site_notice`(쓰기 예외 ②, 내리기는 `use_yn='n'`) | "공지" 탭(`NoticesPanel.js`) — 목록은 로그인, 쓰기는 관리자만. 둘러보기는 작성자 가림 |
| `GET /admin/notices/active?site=` | 같음 | `admin.site_notice`(30초 캐시) | 다섯 사이트 로그인 확인 코드의 `loadNotices()` — **출입증 없이**, 화면 위쪽 헤더 바로 아래 공지 띠(2026-12-23 아래쪽에서 옮김, 지도 화면은 옆 패널 · 지도 버튼을 피한 지도 위쪽). 오류 때도 빈 목록 |

**게이트웨이 접속 확인(`GET /check`, 2026-12-03 신설)**: 게이트웨이가 **라우팅을 타지 않고 직접**
답한다. 종전에는 `/map/check`(mapservice-rest)로만 확인할 수 있어 응답이 없을 때 **게이트웨이가
죽은 것인지 백엔드가 죽은 것인지 구분되지 않았다.** 응답은
`{service, status, message, checkedAt}` 이고 허브 첫 화면이 이 키를 그대로 읽는다.

- **컨트롤러가 라우팅보다 먼저 잡힌다** — `RequestMappingHandlerMapping`(order 0)이
  `RoutePredicateHandlerMapping`(order 1)보다 앞이다. `/check` 를 받는 라우트도 없다.
- **`globalcors` 는 컨트롤러 응답에 붙지 않는다**(라우팅 핸들러와 웹소켓 매핑에만 붙는다).
  그래서 `ControllerCorsConfig` 가 `'[/**]'` 설정을 **값 복사 없이 그대로 읽어** 컨트롤러에
  입힌다 — 오리진 목록이 두 군데로 갈라지면 한쪽만 고쳐진다.
- 허브 dev server(3000)가 이 API 를 부르므로 `'[/**]'` 의 `allowedOrigins` 에 `http://localhost:3000`
  을 더했다. 블록 순서(`/open-api/**` · 키 API 가 `/**` 보다 먼저)는 그대로 둘 것.
- 실측(별도 포트 8101 격리 검증): `localhost:3000`·`sj-lab.co.kr` → 200 + `Access-Control-Allow-Origin`,
  허용 밖 오리진 → 403(기존 정책 유지), 기존 `/map/check` 라우팅도 그대로 200.
**공개 API(`sj-lab-openapi`, 게이트웨이 `/open-api/**`)**: 지도·시설물 데이터를 외부에서 쓸 수 있게 여는 서비스다. `GET /open-api/catalog` 가 공개 API 목록(경로·파라미터·예시)을 내려주고, 활용 페이지는 그 JSON으로 화면을 그린다. `GET /open-api/v1/...` 는 카탈로그에 **정의된 경로·파라미터만** mapservice-rest 로 올려보내고 응답을 그대로 전달한다 (정의 밖은 404·400). **DB를 직접 읽지 않는다** — 같은 SQL이 두 저장소에 생기면 뷰가 바뀔 때 한쪽만 고쳐지기 때문이다.
- 공개 범위는 `src/main/resources/catalog/api-catalog.json` 한 파일이 정한다(현재 31개, 모두 GET, v1.4). 공공데이터 11종(편의점·버스정류장·CCTV·약국·병원·관공서·학교·도시공원·도서관·전통시장·대형마트) · 시설물 목록/상세/아이콘 · 행정구역 3단계 · **부동산 실거래 13개** · **비슷한 단지 1개**(묶음 `ai`, 2026-12-24). **내업 쓰기·사진·첨부 중계와 내업 기록 조회 · 시설물 보고서 PDF(담당자 이름 · 전화가 들어 있다)는 열지 않는다.** 연 것과 열지 않은 것의 목록과 까닭은 `docs/feature-sync-checklist.md` · `scripts/check-feature-sync.py` 가 원본이다.
  - **원천이 셋이 됐다**(2026-12-24, `fast-api-ai` 의 비슷한 단지. 원천 이름 `fast-api-ai`, 주소 `openapi.upstream.services.fast-api-ai`). 그 전 **원천이 둘이 됐다**(2026-12-08). 부동산은 `mapservice-rest` 가 아니라 `sj-lab-estate` 가 가지고 있어, 카탈로그 항목의 `upstreamService`(`map`/`estate`, 생략하면 `map`)가 어느 쪽을 부를지 정한다. 주소는 `openapi.upstream.base-url` 과 `openapi.upstream.services.<이름>` 이다. **DB 를 직접 읽지 않는 규칙은 그대로다** — 어느 쪽이든 그 서비스를 불러 중계한다.
  - **부동산에서 연 것과 열지 않은 것**: 매매 목록/월별 · 전월세 월별 · 지역 순위 · 단지(지역 목록·전국 검색·상세·평형 추세·거래 내역)를 열었다. **지역 코드·이름은 넣지 않는다** — 행정구역 묶음과 같은 값이라(강남구 읍면동 14개가 이름까지 일치) 같은 것이 두 군데 있으면 어느 쪽이 맞는지 고르는 일이 쓰는 사람 몫이 된다. 적재 현황(`/meta`)도 거래 자료가 아니라 수집이 언제 돌았는지 같은 운영 정보라 넣지 않는다(2026-12-08 사용자 지적). **회원 기능(`/estate/member/**`)은 로그인이 필요한 개인 기록이라 열지 않는다.** 지도용 경계·핀(`/estate/{type}/map/**`)도 열지 않았다 — 전국 시도 집계가 캐시에 없으면 28초라 외부에 열기에는 위험하다.
  - **집계가 무거운 API 는 지역이 필수다**: 매매 목록·매매 월별·전월세 월별은 `sggCd`, 지역 순위는 `sidoCd`. 공공데이터 6종의 `bbox` 와 같은 이유다(호출자 한 명이 서비스를 흔들 수 있다).
- **공공데이터 11종은 `bbox` 필수(카탈로그 v1.1→v1.3)** — 없이 부르면 `400 MISSING_PARAMETER`. 전국을 통째로 조립하면 응답이 수십 MB(버스정류장 85MB·병원 61MB)라 원천 호출이 `read-timeout-ms: 20000`을 넘기고, 외부에 열린 API라 호출자 한 명이 서비스를 흔들 수 있다. `limit`은 선택(기본 3000·최대 20000). 되돌리려면 `sj-lab-openapi/CLAUDE.md`의 같은 항목도 함께 볼 것.
- **브라우저에서 부를 수 있다(2026-09-30)** — 게이트웨이가 `/open-api/**`에만 CORS 오리진을 열었다. `allowedOrigins: "*"` + `allowCredentials: false`, `GET`·`OPTIONS`만, 요청 헤더는 `Content-Type`·`X-API-Key`만. 그 밖의 경로는 종전처럼 sj-lab 도메인 3개만 허용(그 외 Origin은 403). 설정 맵에서 `'[/open-api/**]'`가 `'[/**]'`보다 **먼저** 와야 한다 — 처음 맞는 패턴이 이기므로 순서가 바뀌면 다시 403이 된다.
  - **키 API(`/open-api/keys`, `/open-api/keys/**`)는 그보다 더 앞에 따로 열어야 한다**(2026-10-01). 이 경로는 `POST`·`DELETE`와 `Authorization` 헤더를 쓰는데, 위의 공개 블록은 `GET`·`OPTIONS`에 헤더 2개만 허용하므로 `/open-api/**`에 먹히면 **예비요청이 403**이 되어 운영 화면에 "Failed to fetch"가 난다(실제 발생). 키 API 블록은 오리진을 sj-lab 도메인 + 로컬 4000·4100으로 두고 `allowCredentials: true`로 둔다.
- **API 키·사용량(2026-09-29 구현, 2026-09-30 운영 켜짐, 2026-10-01 키 필수화)**: 운영은 차트 `sj-lab-openapi/values.yaml`의 `apiKey.enabled: true` + Secret `openapi-db-credentials`로 동작합니다(`GET /open-api/keys/status` → `ready: true`). 호출은 `api.openapi_api_usage` 에 기록되고 하루 한도(기본 1000회)를 넘으면 429. 로그인 확인은 authserver `/auth/me` 위임. 표는 **`api` 스키마**(`api.openapi_api_key`, `api.openapi_api_usage`)에 둔다 — 공개 API 관련 표는 지도 데이터(`map`)와 분리한다(2026-09-29). **표가 없거나 기능이 꺼져 있으면 키 API 만 503이고 공개 조회는 정상** — 생성 스크립트는 `sj-lab/db/api/openapi_api_key.sql`·`openapi_api_usage.sql`이며 DDL 실행은 담당자가 한다. 스키마 이름은 `OPENAPI_DB_SCHEMA`(기본 `api`)로 바꿀 수 있다.
  - **키가 필수다(2026-10-01, `OPENAPI_API_KEY_REQUIRED=true`)**: 키도 로그인 토큰도 없으면 `401 API_KEY_REQUIRED`. 그래서 하루 한도가 실제로 걸린다. 다시 열려면 사용자와 먼저 상의할 것. 키를 막도록 설정했는데 키 저장소가 준비되지 않았으면 **통과시키지 않고 503** 이다 — "필수"가 조용히 풀리지 않게 한 분기다.
  - **계정당 1개가 자동 배정된다(2026-10-01)**: `GET /open-api/keys` 가 키가 없으면 그 자리에서 하나 만들어 돌려주므로 화면에 발급 버튼이 없다. 바꿀 때는 폐기(`DELETE`) 후 다시 조회한다.
  - **키 원문(`key_plain`)도 저장한다(2026-10-01, 종전 방침 변경)**: 다른 서버·프로그램에서 부를 때 키를 모르면 쓸 수 없어, 본인 화면에서 전체 값을 보고 복사할 수 있게 했다. **검증은 계속 `key_hash`(SHA-256)로만 하고 원문은 로그에 찍지 않는다.** 컬럼이 없는 DB 에서도 그대로 동작한다(앞자리만 표시). 스크립트 `sj-lab/db/api/openapi_api_key_plain.sql` — 그 안에 "조회 전용 계정(`mcp_readonly`)은 `pg_read_all_data` 때문에 컬럼 REVOKE 로 막을 수 없다"는 확인 내용이 함께 있다.
  - **호출자를 정하는 순서**: ① `X-API-Key`/`?apiKey=` → ② `Authorization: Bearer`(로그인한 화면용. 키 원문을 몰라도 그 계정 키로 호출되고 사용량도 그 키에 쌓인다) → ③ 둘 다 없으면 401. 단 활용 페이지의 **실행해 보기는 ②를 쓰지 않는다** — 밖에서 부르는 것과 똑같이 키로만 보내 키를 비우면 진짜 401 이 보이게 한다.
- **활용 페이지(`sj-lab-openapi-web`, 운영 `sj-lab.co.kr/openapi/`)**: 화면을 코드에 적지 않고 `GET /open-api/catalog` 응답으로 그린다 — API가 늘면 페이지를 고치지 않아도 항목이 함께 늘어난다. 파라미터 입력 → **실행해 보기**(상태·시간·크기·본문) → curl/JS/Python 샘플 코드 복사까지 한 화면에서 한다. 로컬은 webpack dev server 프록시로 게이트웨이에 넘겨 CORS 없이 동작하고, 운영은 `sj-lab.co.kr` → `api.sj-lab.co.kr`(게이트웨이가 이미 허용한 오리진)로 직접 부른다. 로그인 게이트 스크립트는 hub·mapservice·부동산 프론트와 **같은 코드가 네 곳에 복제**돼 있으니 한쪽을 고치면 나머지도 고칠 것.
  - **파라미터 입력 규칙(2026-10-01)**: API 마다 `apiKey` 를 필수 파라미터로 함께 보여 주고 내 키를 자동으로 채운다(화면 맨 위 "내 API 키"에서 받아 온다). 목록은 **필수 → 선택** 순서로 정렬한다. 값이 비어도 **버튼을 잠그지 않는다** — 눌러서 응답에 "무엇이 없는지"가 나오는 쪽이 배우기 쉽기 때문이다. 다만 경로 값(`{totalId}`)을 비운 채 보내면 Tomcat 이 중괄호를 먼저 거부해 **본문 없는 400** 만 돌아오므로, 그 경우는 화면이 응답 칸에 `MISSING_PATH_PARAMETER` 메시지를 직접 적어 준다.
  - **샘플 코드는 주소 한 줄이 아니라 파라미터를 모은 형태**로 낸다(2026-10-01) — curl 은 `-G` + `--data-urlencode`, JS 는 `URLSearchParams`, Python 은 `params=`. `apiKey` 가 다른 값들과 나란히 보여 "이게 필요하다"가 드러나고, 쉼표가 들어가는 `bbox` 를 각 언어가 알아서 인코딩한다.
  - 키 원문을 모르는 경우(`key_plain` 컬럼이 생기기 **전에** 만들어진 키)에는 주소·샘플 코드에 키가 들어가지 않는다. 그때는 화면이 "값을 저장하기 전에 만들어진 키 — 새 키로 바꾸면 값이 보인다"고 알려 준다.

**부동산 실거래(`sj-lab-estate`, 게이트웨이 `/estate/**`)**: 국토교통부 실거래 공개 API 를 scheduler 가 모아 둔 `estate` 스키마를 읽어 매매·전월세 추세와 지역 순위를 내려준다. 지도와 달리 GeoJSON 이 아니라 집계 JSON 이다.

- **2026-10-12 에 `fast-api-ai` 에서 떼어낸 별도 Spring 서비스다**(`fast-api-ai` 는 AI 기능만 담는다). 응답·오류 형태를 그대로 유지해 화면은 호출 주소만 바꿨다 — 목록은 `{"items": [...]}`, 오류는 `{"detail": {"code", "message"}}`, 키는 **DB 컬럼명 그대로**다. 그래서 결과를 DTO 가 아니라 `Map` 으로 받는다(DTO 면 Jackson 이 camelCase 로 바꿔 내보낸다). 옛 파이썬 코드는 `trash/2026-10-12/fast-api-ai/` 에 있다.
- **운영 DB 접속은 `openapi-db-credentials` Secret 을 공개 API 와 공유한다**(2026-10-13). 새 Secret 을 만들지 않으려고 차트의 `db.secretName` 만 바꿨고, 그 계정(`openapi_svc`)에 estate 읽기 권한을 주는 스크립트 `db/estate/estate_grant_openapi_svc.sql` 를 DB 담당자가 실행해야 한다. 계정을 공유하므로 **비밀번호를 바꾸면 두 서비스가 함께 영향**을 받는다.
- **준비 확인(probe)은 통계가 아니라 실제 표를 한 행 읽는다** — `pg_class` 는 권한 없는 계정도 읽을 수 있어, 통계로만 확인하면 권한이 없는데 `ready: true` 로 보고된다(2026-10-13 계정을 바꾸며 확인). `status` 응답의 `reason` 은 `NOT_CONFIGURED`(설정 없음) / `CONNECT_FAILED`(권한·주소 문제) / `READY` 세 가지다.
- **DB 접속 정보가 없어도 서비스는 뜬다** — `EstateDataSourceConfig` 가 DataSource 를 만들지 않아 MyBatis 자동설정이 건너뛰어지고, 조회만 503(`NOT_CONFIGURED`)·`/estate/status` 는 `ready: false` 로 답한다. 기동을 막으면 화면이 그 사실조차 알릴 수 없다. `DataSourceAutoConfiguration` 을 되살리지 말 것(켜면 접속 정보 없이 기동이 실패한다).

- **매물 종류를 경로 조각으로 받는다**(`/estate/{propertyType}/...`, `apt`·`offi`·`villa`). 국토교통부가 아파트·오피스텔·연립다세대를 **서로 다른 API 로 주고 컬럼도 달라** DB 표가 종류별로 나뉘기 때문이다. 지금은 `apt` 만 서비스하고 나머지는 **503 + 이유**로 답한다(404 로 두면 "주소가 틀렸나"로 읽혀 원인을 찾기 어렵다). 모르는 종류는 400.
- `GET /estate/status` 가 종류와 서비스 여부를 함께 돌려주고 화면이 그 값으로 탭을 그린다 — **새 종류를 열 때 서버만 바꾸면 화면이 따라온다**(화면에 하드코딩하지 말 것).
- 건수는 `count(*)` 가 아니라 `reltuples` 추정치이고 응답에 `rows_estimated: true` 로 밝힌다(2,100만 행에서 정확히 세는 것만으로 느리다). 그래서 화면이 "약"을 붙인다.
- **기간 조건을 `deal_year * 100 + deal_month` 같은 식으로 비교하지 말 것** — 인덱스를 못 타 지역 순위가 23.5초였다. 연도를 `between` 으로 좁힌 뒤 경계 연도에서만 월을 본다(1.5초).
- **지역 목록(`/regions`)은 서비스가 6시간 캐시하고 기동 직후 예열한다**(2026-10-13). `group by sgg_cd` + `count(*)` 가 인덱스를 타도 990만 건을 끝까지 읽어 5.1초였고, 이것이 **첫 화면 렉의 주원인**이었다(6.4초 → 40ms). 수집이 돌 때만 바뀌는 값이라 캐시가 맞다.
- **단지(아파트) 단위 조회가 있다**(2026-10-14, 호갱노노식 단지 패널). 단지 키 `apt_seq` 에는 **인덱스가 없어** 앞 5자리(시군구 코드)를 함께 조건으로 걸어야 한다 — 단독 조회는 990만 건 전수 훑기다. **평형은 분양 평형(공급면적 기준)**이다(2026-10-28 바뀜) — 원천에 공급면적이 없어 통상 전용률 0.75 로 환산한다(전용 84㎡ → 34평). 종전에는 전용 평을 그대로 써 "25평"으로 보였고 시장에서 부르는 이름과 달랐다. 추정이므로 응답에 전용 ㎡ 범위를 함께 담는다. 지도 좌표가 생기면 핀을 눌렀을 때 이 API 들을 그대로 쓰면 된다.
- **지역은 시도 → 시군구 → 읍면동 3단계로 고른다**(2026-10-13). 시도는 시군구 코드 앞 2자리이고, 시군구 목록 응답에 시도 코드·이름이 함께 담겨 화면이 호출을 늘리지 않는다. **읍면동은 코드가 아니라 이름(`umd_nm`)** 으로 가린다 — 전월세 표에 `umd_cd` 가 없어 두 표에 공통인 키가 이름뿐이다. 읍면동까지 좁힌 추세는 집계 뷰(시군구 단위)를 쓸 수 없어 원본에서 계산하지만 자연키 인덱스를 타 수십 ms 다.
- **이름 조인을 무거운 집계에 더 넣지 말 것** — 시도 이름까지 `group by` 에 넣었더니 지역 목록이 5.1초 → 19.7초가 됐다(2026-10-13 실측). 이름은 17행짜리 표에서 따로 읽어 서비스가 붙인다.
- **순위는 `sidoCd` 로 좁힐 수 있다**(전국 4.7초 → 시도 0.6초 실측). 화면은 고른 시도를 그대로 넘긴다.
- 지역 목록 캐시는 **기한이 지나도 사용자를 기다리게 하지 않는다** — 가진 값을 바로 주고 갱신은 뒤에서 한다.
- **지도 핀 · 경계 · 시군구 목록 · 좌표 진행률도 같은 규칙이다**(2026-12-24 사용자 지적: "아파트, 오피스텔, 빌라다가구로 탭 최초 변경시에 너무 느린거같아"). 종전에는 핀(10분) · 진행률(1분)의 기한이 지나면 다음 사람이 그 자리에서 다시 읽어, 한동안 아무도 안 본 뒤 빌라 탭을 누르면 핀 9초 · 오피스텔 2.3초를 기다렸다. 진행률을 세는 질의는 연립 · 다세대 단지 표 26만 줄(350MB)을 끝까지 읽어 DB 가 식어 있으면 3.7초였다. 지금은 기한이 지나도 가진 값을 바로 주고(핀은 6시간까지) 뒤의 일꾼 2개가 다시 읽는다(같은 키는 한 번만). 5분마다 세 종류의 첫 화면(적재 현황 · 지역 · 패널 · 강남 둘레 핀)도 캐시를 거쳐 데운다. 서버가 뜬 지 40분 뒤(모든 기한이 지난 때) 첫 전환이 오피스텔 0.15초 · 빌라 0.05초였다(로컬 실측). 데워 두지 않은 동네로 지도를 옮기면 그 자리의 첫 조회는 여전히 DB 를 읽는다.
- **광주광역시·전라남도 실거래는 새 코드 `12xxx`("전남광주통합특별시")로 받아야 한다**(2026-12-29 확인 — 아래 2026-11-11 의 "포털에 문의할 사안" 은 틀렸다). 원천이 지난 거래까지 모두 새 코드로 바꿨다 — 광주 북구 2026-11 은 `12300` 340건 · 옛 `29170` 0건, 목포시는 `12110` 182건 · 옛 `46110` 0건이고, 2020-01 ~ 2026-12 어느 달이나 같았다(주 키 · 예비 키 둘 다). 수집기는 `public.g_sgg` 의 옛 코드로 묻기 때문에 늘 0건이었다. **같은 날 고쳤다**(B5): 응답의 단지 키 `aptSeq` 는 옛 코드 그대로라(`29170-723`), scheduler 가 **새 코드로 묻고 저장은 옛 코드로** 한다(`sj-lab-scheduler` `util/RtmsSggCode`, 27곳 짝). 그래서 지도 경계 · 지역 선택 · 단지 좌표 · 화면은 고치지 않았다. **좌표 · 영역 API(행안부 · 브이월드 · 카카오)도 새 코드로만 찾는다**(2026-12-30 확인, 건물관리번호만 옛 코드) — scheduler 좌표 수집이 그 차이를 맞춘다(`sj-lab-scheduler/CLAUDE.md` 같은 절). 지난 거래는 지난 기간 받기 주소에 새로 붙인 `sgg=29,46` 으로 여덟 표를 2006년(전월세 2011년)부터 다시 받았다(`history/history_v4.209.md`). 아래는 그 전에 적은 내용이다.
- (2026-11-11 기록) **광주광역시·전라남도는 실거래 데이터가 0건이고, 다시 받아도 들어오지 않는다**(2026-11-11 확인). 종전에는 "백필 도중 조용히 빠진 것"으로 적어 두었는데 **사실이 아니다** — **원천 API 가 그 지역 코드에 0건을 돌려준다.** 수집기는 `public.g_sgg` 의 251개 시군구를 전부 순회하고 코드도 표준값이 맞다(광주 북구 `29170` · 목포시 `46110`). 그런데 매매·전월세 두 엔드포인트 모두 `resultCode=000`(정상) + `totalCount=0` 으로 답한다(같은 호출로 강남구 112건 · 분당구 203건). `29` 로 시작하는 코드를 전 범위 훑어도 데이터가 있는 코드가 없었고 여러 달(2025-09 · 2026-10)에서 같았다. **재수집으로는 해결되지 않으므로 공공데이터포털에 문의할 사안이다.** 예비 키(`APIS_SERVICE_KEY_2`)가 비어 있어 다른 키로 교차 확인은 하지 못했다.
- **화면 첫 기본 지역은 서울 강남구(`11680`)다**(2026-10-13). 전국을 기본으로 두면 첫 화면이 몇 초 멈춘다. 이 두 가지로 첫 화면 호출 합계가 **290ms** 가 됐다(실측).
- 전국 조회는 평균·중위 때문에 아직 느리다(매매 8.6초·전월세 28.7초. 지역 한 곳은 0.04초). 미리 집계해 두는 스크립트가 `db/estate/estate_apt_monthly_matview.sql` 이며 **실행은 DB 담당자가** 한다(실행 전에도 화면은 동작하고 전국 조회만 느리다).
- 수집·백필 절차와 함정은 `docs/backfill-workflow.md`, 표·뷰 정의는 `db/estate/estate_apt.sql`.
- **화면 본문이 지도다**(2026-10-15, 호갱노노 형태). 헤더만 남기고 아래 전부를 지도가 쓰고, 목록·추세·순위는 지도 위 왼쪽 패널(`MapSidePanel.js`)로 들어갔다. **줌이 단계를 정한다** — 9.2 미만 시도 / 11.6 미만 시군구 / 그 이상 읍면동이고, **지도 중심이 어느 지역 안인지로 대상 코드를 정한다**(서버에 역지오코딩을 묻지 않는다). 그래서 지도는 보이지 않는 시도 경계도 들고 있다.
  - **지도용 경계 API 는 집계와 경계를 나눠 캐시한다**: 경계는 기간과 무관해 한 번만 깎고(전국 시군구 원본 37MB), 기간이 걸린 집계만 그때그때 읽는다. 실측 서울 시군구 0.7초 · 강남구 읍면동 0.9초.
  - **시군구·읍면동은 조립까지 끝낸 응답을 6시간 캐시한다**(2026-10-28, `mapJsonCache`). 경계만 캐시해서는 집계를 호출마다 읽어 **지도를 옮길 때마다 경기도가 1.1초**였다(`stats=0` 은 시도에만 있어 "경계만" 받는 호출도 같았다) — 지도 이동이 느린 원인이었다. 실측 **경기 1.1초 → 205ms · 서울 0.5초 → 25ms · 읍면동 → 44ms**. 예열도 화면 기본 기간(최근 12개월)으로 맞췄다 — 기간 없이 예열하면 화면이 부르는 캐시 키와 어긋난다.
  - **읍면동 경계는 화면에 그리지 않는다**(2026-10-28 사용자 요청, 프론트 `EstateMap.js`). 선이 촘촘하고 지역 평균가 라벨까지 붙어 단지 영역·핀과 겹치면 읽히지 않는다. 경계는 계속 받아 두고 패널에서 읍면동을 고를 때 지도를 옮기는 데만 쓴다.
  - **전국(시도) 평균은 990만 건을 모두 읽어 28초다**(2026-10-15 실측). 그래서 ① 기동 시 **화면 기본 기간(최근 12개월)으로 미리 계산**하고 ② 캐시에 없으면 **경계만 먼저 보내고(`stats_pending:true`) 뒤에서 계산**한다(화면이 6초 뒤 한 번 더 묻는다) ③ 지도가 "지금 어느 시도인가"만 알려고 부를 때는 **`stats=0`**(경계만)으로 불러 무거운 집계를 깨우지 않는다. **이 세 가지를 지울 경우 첫 화면이 수십 초 멈춘다.**
  - **첫 화면 핀은 `/meta` 를 기다리지 않는다**(2026-12-18 사용자 지적: "처음 들어가면 핀이 3~4초 뒤에 뜬다"). 화면이 기간(최근 12개월)을 브라우저에 기억해 둔 자료 끝 달로, 처음이면 이번 달로 먼저 정해 핀을 `/meta` 와 동시에 부르고, `/meta` 가 다른 값을 주면 그때 바꾼다. 핀을 받는 동안에는 지도 아래에 "아파트 단지 불러오는 중" 을 띄운다(0.25초 넘을 때만). 서버는 기동 직후 첫 화면 부근(강남구 둘레 30×16km) 핀 조회를 한 번 돌려 그 지역 거래를 DB 가 읽어 두게 한다. 실측: 빈 브라우저 첫 접속에서 핀 도착 약 1.0초 → 0.33~0.87초. **새 API 는 없다.**
  - **단지 거래 내역은 매매·전월세 둘 다 500건까지 보여 준다**(2026-11-11). 종전에는 매매 12건만 "최근 거래"로 보였다. 전월세 목록 API(`/complexes/{aptSeq}/rent/trades`)를 새로 열었고 매매와 **파라미터·상한이 같다**(기본 50 · 최대 500). 화면은 높이를 제한한 상자 안에서 스크롤하고 표 머리말을 위에 붙인다. **단지 조회는 시군구 하나를 끝까지 훑으므로**(`apt_seq` 에 인덱스가 없다) 그 시군구를 처음 건드릴 때 2초가 들고 그다음은 0.05~0.15초다 — 상세의 네 호출이 같은 스캔을 함께 써서 **호출을 늘려도 느려지지 않는다.** 없애려면 `(sgg_cd, apt_seq)` 인덱스가 필요하다(제안 스크립트 `db/estate/estate_apt_complex_index.sql`, 실행은 담당자).
  - **매매 거래가 없는 단지도 상세가 열린다**(2026-11-17). 단지 표 44,616개 중 **3,053개(6.8%)는
    전월세만** 있어, 매매 표만 보던 상세가 **404** 였다(전국 검색으로 고를 수 있게 되자 드러났다 —
    덕운포레스트힐 `11410-3674`). 이제 매매가 비면 `estate.apt_rent` 에서 **같은 키로** 만들고
    `trade_available: false` 로 알린다. 화면은 전월세 탭을 먼저 펴고 그 사실을 적는다. 둘 다
    없으면 그때는 404 다. 검색 응답에도 `trade_count`·`rent_count` 가 따로 담겨 목록에서 미리
    "전월세만" 을 알린다.
  - **그 단지들이 지도 핀에도 올라온다**(2026-11-24). 상세는 열어 뒀지만 **핀 쿼리가 매매 표만 봐서
    지도에서는 보이지 않았다** — 들어갈 길이 전국 검색뿐이었다. 핀 응답에 `trade_available` 과
    `rent_count`·`main_deposit`·`main_monthly_rent` 가 더해지고, 화면은 **청록 말풍선에 "34평 전세
    5.5억"** 으로 그린다(같은 색이면 보증금을 매매가로 읽는다). **전월세 표는 그 6.8% 단지에만
    조인한다** — 화면의 모든 단지에 걸면 매매와 같은 크기의 조인이 하나 더 붙는다. 단지를 고르는
    순서도 `trade_count` → `trade_count + rent_count` 로 바꿨다(전월세만 있는 단지는 `trade_count=0`
    이라 도심에서 `limit` 에 잘려 나갔다).
  - **단지 상세는 지도 왼쪽 패널에서 본다**(2026-10-21, `ComplexDetail.js`). 핀이나 목록에서 단지를
    고르면 패널의 지역 보기가 그 단지 상세로 바뀌고 **평형별 · 월 단위 매매와 전월세**를 한 화면에서
    본다(새 API 는 없다 — 이미 있는 `/complexes/{aptSeq}` 계열 4개를 쓴다). 2026-10-15 ~ 10-21 에는
    핀에 붙는 팝업이었는데 창이 작아 월별 표가 읽히지 않아 패널로 옮겼다. 보증금이 비면 금액 대신
    건수와 "보증금 없음"을 적는다 — 빈 칸으로 두면 "거래 없는 달"로 읽힌다.
    - **전월세 보증금은 이제 99.9% 채워져 있다**(2026-12-08 DB 확인, 표본 5.9만 건 · 연도별 빈 비율도
      0.4% 아래). 한때 수집기가 천 단위 쉼표를 떼지 않아 **약 4%만** 들어 있었는데, **고쳐 다시 받은
      뒤에도 이 문서와 화면 문구가 "재수집 대기" 로 남아 있었다**(그래서 멀쩡한 데이터에 경고가 붙었다).
      대비 동작은 그대로 두고 **안내 문구에서 수집기 탓만 뺐다** — 원천에 금액이 없는 거래는 드물게 있다.
  - **지도 마커는 "대표 평형 + 그 평형의 평균가"를 적는다**(2026-10-21). 핀 응답에
    `main_pyeong`·`main_avg_amount`·`main_deal_count`(그 기간 거래가 가장 많은 평형)가 함께 오고,
    화면은 그것으로 SVG 말풍선 마커를 그린다. 단지 팝업은 그 단지 **영역을 가리지 않게 옆으로**
    띄우고 머리말을 끌어 옮길 수 있다.
  - **핀 GeoJSON 은 DB 가 조립하고 응답도 캐시한다**(2026-10-28). 행 목록을 `Map` 으로 옮기는 것만으로 단지 381개에 400ms 가 들었다(DB 쿼리는 62ms). `json_agg` 로 한 행·한 컬럼으로 받고, bbox(화면이 1km 격자로 끊어 보낸다)를 키로 10분 캐시한다. 좌표 진행률도 1분 캐시 — 화면 안내용 숫자인데 핀마다 4.4만 행을 다시 셌다. 실측 **지도 이동 1회 1.4~1.9초 → 200~570ms**(재방문 100ms 대).
  - **아파트 핀(`/map/complexes`)은 `estate.apt_complex` 가 있어야 나온다.** 표가 없으면 오류가 아니라 **빈 목록 + `coordinates_ready:false` + 사유**로 답하고, 화면이 "좌표 받은 단지 N / 44,581개"를 띄운다. 핀 쿼리는 **bbox 로 단지를 먼저 고르고 그 단지들의 시군구에서만 거래를 묶는다** — 단지별로 하나씩 조회하면 300개 × 100ms 가 된다(`apt_seq` 에는 인덱스가 없다).
- **단지 상세에 "주변 환경" 이 뜬다**(2026-12-09, `/complexes/{aptSeq}/nearby`). 종류마다
  **가장 가까운 한 곳의 이름과 거리**다 — 초·중·고를 나눠 주므로 **"초등학교를 품은 아파트"**
  인지 한눈에 보인다. 새 수집은 없다(이미 모아 둔 `map` 스키마를 읽는다).
  - **엔드포인트는 2026-11 에 이미 있었지만 화면이 쓰지 않았다** — 반경 안 **개수와 최단 거리**
    만 줘서 "어느 학교인지" 가 빠져 있었다. 이번에 이름·학교급을 더해 화면에 붙였다.
  - **가장 가까운 한 곳에는 반경을 걸지 않는다**(개수만 500m 기준). 800m 떨어진 초등학교도
    "가장 가까운 초등학교" 로서 알 값어치가 있고, 반경을 두면 외곽 단지는 줄이 통째로 빈다.
  - **KNN 정렬(`geom <-> 점`)로 인덱스를 탄다.** 거리를 재서 정렬하면 표를 전부 훑는다.
    정렬은 3857 로 하고 **돌려주는 거리는 지구 거리(m)** 로 다시 잰다(3857 거리는 위도 37도에서
    25% 가량 부풀려진다). **컬럼을 함수로 감싸면 인덱스를 못 쓴다** — 편의점 표는
    `geometry_columns` 에 SRID 0 으로 적혀 있지만 **값은 3857** 이라 `ST_SetSRID` 로 감쌀
    필요가 없다(감쌌더니 5.6만 행 전수 훑기였다).
  - **좌표가 없는 단지는 줄이 0개**이고 `coordinates_ready:false` 다. 학교 표가 없으면
    학교 세 줄만 빠진다(`school_ready`). 화면은 그 칸만 숨긴다. **공원 줄도 같다**
    (`park_ready`, 2026-12-10) — 표가 없으면 그 한 줄만 빠진다.
  - **거리는 직선거리다** — 화면이 그렇게 적는다. 도보 시간은 부동산에서 쓰는 **분당 80m**
    환산이고 식은 서버 한 곳에만 둔다.
- **지도에 주변시설을 켤 수 있다**(2026-11-27, `/estate/{propertyType}/map/facilities`). 편의점 ·
  버스정류장 · 약국 · 병원 · 관공서 · CCTV 를 **지도 서비스가 이미 모아 둔 `map` 스키마에서 읽기만**
  한다 — 새로 수집하지 않는다. 오른쪽 "주변시설" 단추로 종류를 켜고 끄고, 점을 누르면 주소·전화번호
  같은 세부 항목이 뜬다. **아이콘은 지도 서비스(`sj-lab-mapservice/images/icon/`)와 같은 PNG** 를 쓴다
  — 같은 데이터가 사이트마다 다른 그림이면 같은 것으로 읽히지 않는다(웹팩이 번들에 넣는다, 합쳐 12KB).
  - **서비스 계정에 `map` 조회 권한이 필요하다**(`db/map/map_grant_openapi_svc.sql`, 2026-11-27 실행
    완료). 없으면 오류가 아니라 **그 기능만 꺼진다**(`ready:false` → 화면이 단추를 숨긴다).
  - **아파트 핀이 보이는 배율부터 함께 그린다**(`PIN_ZOOM`, 2026-11-27 사용자 요청). 종전에는 시설만
    14.5 로 더 당겨야 나와 "켰는데 안 보인다" 가 됐다 — **보이기 시작하는 때가 하나**여야 한다.
    종류마다 300개 상한과 글자 declutter 가 있어 이 배율에서도 읽힌다. 이름은 늘 아이콘 아래 붙인다.
  - **상한(종류당 300)에 걸릴 때 격자로 골라 뽑는다**(2026-12-01). 그냥 `limit` 만 걸면 DB 가 읽은
    순서대로 앞에서 끊어 **화면 넓이의 1/10 안에만 300개가 몰린다**(편의점 실측 0.0665°×0.0496° /
    화면 0.2515°×0.1352°) — 줌아웃했을 때 "한 곳에만 모여 나오던" 원인이다. bbox 를 `perKind` 개
    칸으로 나눠 칸마다 하나씩 먼저 뽑고 그다음 두 번째를 뽑는 순서로 자른다(`row_number` →
    `order by rn`). **지도 서비스의 WFS 조회(`wfs-geojson.xml`)와 같은 방식**이다.
    - **고를 때는 좌표만 읽고 주소·운영시간은 뽑힌 것에만 붙인다**(`ctid` 로 되짚는다). 한 번에
      하면 버려질 1만 2천 건의 `json_build_object` 까지 만들어 170ms → 나눠서 **36ms**(병원 실측).
      6종 동시 조회가 가장 넓은 배율에서 **0.48초**다.
  - **학교(초·중·고)를 켤 수 있다**(2026-12-09). 부동산에서 **학군은 집을 고르는 1순위 조건**
    인데 지도에 그 정보가 하나도 없었다. 원천은 공공데이터포털 **전국초중등학교위치표준데이터**
    (위도·경도가 함께 와 지오코딩이 필요 없다)이고, scheduler 가 **매일 03:40** 에
    `map.school` 로 받는다(`GET /scheduler/apis/school/list`). 표 생성은
    `db/map/map_school.sql`(**2026-12-09 실행 완료 — 12,004곳 적재**).
    - **쓰려면 사람이 할 일이 둘이다**: 표 생성 스크립트 실행 + 공공데이터포털 **활용신청**
      (키마다 서비스별로 따로 걸린다). 둘 다 전에는 수집이 0건으로 끝난다.
    - **나머지 여섯 종류와 따로 확인한다** — 나중에 생긴 표라 권한 묶음에 없고, 함께 묶으면
      학교 하나 때문에 주변시설이 통째로 꺼진다. 표가 없으면 **그 종류만 조용히 빠지고**
      `GET /estate/status` 의 **`facilityKinds`** 에서도 빠져 화면이 단추를 그리지 않는다.
      60초마다 다시 보므로 스크립트를 실행하면 재기동 없이 켜진다.
    - **폐교는 표에 남겨 두고 조회에서 거른다** — 지우면 원천이 다시 '운영' 으로 바꿀 때
      되살릴 길이 없다. 적재는 `ON CONFLICT DO UPDATE`(좌표·주소가 바뀐다) + `coalesce` 로
      **빈 값이 기존 값을 지우지 않게** 한다.
  - **공원(숲세권)을 켤 수 있다**(2026-12-10). 학군 다음으로 집을 고르는 데 쓰이는 조건인데
    지도에 없었다. 원천은 공공데이터포털 **전국도시공원정보표준데이터**(위도·경도가 함께
    온다)이고, scheduler 가 **매일 04:40** 에 `map.park` 로 받는다
    (`GET /scheduler/apis/park/list`). 표 생성은 `db/map/map_park.sql`(**2026-12-10 실행 완료 — 17,696곳 적재**).
    - **학교와 똑같이 사람이 할 일이 둘이었다**: 표 생성 + 공공데이터포털 **활용신청**.
      둘 다 전에는 수집이 0건으로 끝난다.
    - **학교와 또 따로 확인한다**(`park_ready`). 한 플래그로 묶으면 한쪽이 없을 때 다른
      쪽까지 꺼진다 — 표가 없으면 `facilityKinds` 에서 빠지고 **그 종류만** 조용히 빠진다.
    - **단지 상세 "주변 환경" 에도 한 줄이 는다** — 가장 가까운 공원의 이름과 거리다.
      줄 이름을 서버가 주므로 **화면은 고치지 않았다.**
    - **면적을 사람이 읽는 꼴로 서버가 만들어 보낸다**(`12,345㎡`). 면적을 안 적은 공원이
      있어 **0 은 비워 보낸다** — "0㎡" 로 보이면 틀린 정보가 된다. 보유시설 글(`놀이터+
      그네+시소…`)은 수백 자가 오는 곳이 있어 **60자에서 자른다.**
    - **포털 명세와 실제 응답의 항목 이름이 다르다**(2026-12-10 확인). 명세표는
      `PARK_NM`(대문자)인데 **실제 JSON 은 `parkNm`(카멜)** 이다 — 명세만 믿고 한 이름으로
      못 박았으면 **모든 칸이 조용히 비어** 들어왔을 것이다. 두 꼴을 함께 후보로 둔 덕에
      그대로 동작했다. 전국 **18,558곳**.
  - **어린이집 · 도서관 · 전통시장을 켤 수 있다**(2026-12-10). 학교·공원과 **똑같은 틀**이다 —
    원천이 모두 공공데이터포털 **표준데이터**(위도·경도가 함께 온다)이고 scheduler 가 받는다.
    어린이집 **03:10**(`map.daycare`) · 도서관 **05:10**(`map.library`) · 전통시장
    **05:40**(`map.market`). 표 생성은 `db/map/map_daycare.sql` · `map_library.sql` ·
    `map_market.sql`(**2026-12-14 실행 완료**). 도서관 **3,458곳** · 전통시장 **1,382곳** 적재
    완료(2026-12-14), **어린이집만 0건**(아래).
    - **사람이 할 일이 둘이다**(학교·공원과 같다): 표 생성 + 공공데이터포털 **활용신청**
      (세 가지를 따로 신청해야 한다). 둘 다 전에는 수집이 0건으로 끝난다.
      도서관·전통시장은 **2026-12-14 에 둘 다 끝나 첫 수집까지 돌렸다.**
    - **좌표가 없는 행은 빠진다** — 도서관은 받은 3,627곳 중 **107곳**, 전통시장은 1,403곳 중
      **21곳**이 위도·경도가 비어 있다(지도에 찍을 수 없다). 남은 수에서 이름@좌표가 겹치는
      도서관 62곳이 더 합쳐져 3,458곳이 됐다 — **받은 수와 적재 수가 다른 것은 정상**이다.
    - **포털 명세와 실제 항목 이름이 이번에는 모두 같았다**(2026-12-14 첫 응답으로 확인).
      도서관의 `weekdayOperColseHhmm`(CLOSE 가 아니라 **COLSE**) 오타도 **실제로 그대로** 왔다 —
      두 꼴을 함께 후보로 둔 것이 맞았다. 어느 칸도 비지 않았다.
    - **활용신청 단추는 페이지 아래 "오픈 API 정보" 칸에 있다**(2026-12-14 확인). 포털이 새
      디자인으로 바뀌며 맨 위 단추줄에는 "관심목록에 추가 · 바로가기" 만 남았고, 파란
      **활용신청** 단추는 **요청주소(`https://api.data.go.kr/openapi/...`) 줄 오른쪽 끝**으로
      내려갔다 — **로그인해야 보인다**(로그아웃 상태로 받은 페이지에는 "활용신청 수" 통계뿐).
    - **어린이집만 포털로는 받을 수 없다**(2026-12-14 확인, 2026-12-10 판단 정정). 표준데이터
      (15013108)도, 대안으로 본 "한국사회보장정보원_어린이집별 기본정보 조회"(15101154)도
      **API 유형이 LINK** 다 — 포털이 API 를 주지 않고 **제공처로 넘기는** 방식이라 활용신청
      단추 자체가 없고(대신 "바로가기", 누르면 신청이 자동 기록된다)
      `api.data.go.kr/openapi/tn_pubr_public_child_house_api` 는 **두 키 모두 403** 이다.
      받으려면 **어린이집정보공개포털의 인증키**가 필요하다 — 그 API 는 살아 있다(실측
      `api.childcare.go.kr/mediate/rest/cpmsapi030/cpmsapi030/request` → `INFO-100 인증키가
      유효하지 않습니다`). **키를 받은 뒤 수집기를 그 API 에 맞춰 고쳐야 한다** — 주소·파라미터가
      다르고 응답이 XML 이며 **지역 코드를 돌며** 받는 꼴이라 표준데이터 틀을 그대로 쓸 수 없다.
      항목 이름은 포털이 글로 주지 않으므로 **첫 응답을 보고 확정**한다.
    - **어린이집을 먼저 넣은 이유**: 학교는 넣었는데 **초등학교 들어가기 전 아이**를 키우는
      집에는 보육이 먼저다. **정원과 현원이 함께 와** "자리가 있는 동네인가" 까지 보인다
      (빈 값은 비운 채로 보낸다 — 0 으로 채우면 "정원 0명" 이라는 틀린 정보가 된다).
    - **대형마트가 아니라 전통시장인 이유**: 대규모점포는 **전국을 아우르는 공개 데이터가
      없다**(지자체가 저마다 올린다, 2026-12-10 확인). 전통시장은 전국이 한 자료다.
    - **표가 있어도 비어 있으면 그 종류를 뺀다**(2026-12-14, `existsKindRow`). 처음에는 표
      유무만 봐서 **어린이집 단추가 생기고 켜도 점이 하나도 없었다**(사용자 지적). 쓰는 사람
      에게는 **표가 없는 것과 똑같은 일**이라 판단도 같이 한다 — `facilityKinds` 에서 빠지고
      질의에서도 조용히 빠진다. 수집이 한 번 돌면 **60초 안에 재기동 없이** 단추가 생긴다.
      **표 이름을 질의에 글자로 끼워 넣지 않는다**(`${}` 는 주입 통로다) — 종류 이름으로
      가지만 고르고 표 이름은 XML 에 박아 둔다. **종류를 늘릴 때 그 가지도 함께 늘릴 것.**
    - **종류별 표 확인을 한 틀로 모았다**(`kindReady(kind)` + `existsKindGrant(table)`).
      따로 보는 종류가 다섯이 되자 같은 코드가 다섯 벌 복사될 참이었다. 질의도 깃발 두 개
      (`withSchool`·`withPark`)에서 **`optional` 목록**으로 바꿨다 — 종류를 늘릴 때마다
      메서드 인자가 늘지 않는다.
    - **어린이집은 항목의 영문 이름을 포털이 공개하지 않는다**(한글 이름만 있다). 후보 이름을
      세 꼴로 늘어놓고, **한 건도 못 읽으면 실제 항목 이름을 ERROR 로 찍는다** — 공원에서 겪은
      "값만 조용히 비는" 일을 막는 장치다. **첫 수집 로그를 반드시 볼 것.**
    - **기본키는 "이름@좌표"** 다(세 원천 모두 고유번호를 주지 않는다). 공원과 **반대로 이름을
      넣는다** — 번호가 없는데 이름까지 빼면 열쇠가 좌표뿐이 되어 한 건물에 두 시설이 있을 때
      한쪽이 사라진다.
    - **단지 상세 "주변 환경" 에 세 줄이 늘고 화면은 고치지 않았다**(줄 이름을 서버가 준다).
  - **주변시설 단추가 묶음(카테고리)으로 나뉘어 있다**(2026-12-10 사용자 요청). **교통 · 의료 ·
    교육 · 생활·편의 · 녹지**(11종류) 이고 **묶음 이름을 누르면 그 묶음을 통째로** 켜고 끈다. 묶음은 화면
    쪽(`FacilityLayers.js` 의 `FACILITY_GROUPS`)에 있고 **서버는 종류 목록만** 준다(종전과 같다) —
    묶음을 안 단 종류는 "그 밖" 으로 모여 **단추가 사라지지 않는다.**
  - **bbox 를 1km 격자로 끊을 때 바깥쪽으로 끊는다**(내림·올림). 양쪽 다 반올림하면 **크게 확대했을 때
    두 끝이 같은 값이 돼 상자가 납작해지고 아무것도 안 나온다**(2026-11-27 실제 발생). 단지 핀도 같다.
  - **`declutter` 는 글자에만 건다**(`declutterMode: "none"` 을 아이콘에). 레이어 전체에 걸면 겹친
    아이콘이 통째로 사라져 "몇 개 있는지" 가 보이지 않는다.
  - **CCTV 는 누르면 그 자리에서 영상이 나온다**(2026-12-01 사용자 요청). `map.cctv_info` 는 전부
    **HLS**(`cctv_format='HLS'`, 12,561건)라 응답에 `stream`(영상 주소)을 CCTV 에만 담고
    (나머지 종류는 `null`), 화면이 `hls.js` 로 튼다 — 크롬·엣지는 HLS 를 스스로 못 틀고
    사파리만 자체 지원한다. **지도 서비스와 같은 `hls.js` 파일**을 복사해 쓰고
    (`sj-lab-estate-web/src/vendor/hls.js`), 1.2MB 라 **CCTV 를 처음 누를 때만** 내려받는다
    (웹팩이 `hls.js` 라는 별도 파일로 떼어 둔다 — 본 번들은 그대로).
    - **주소를 `info`(글로 늘어놓는 항목)에 넣지 않는다** — 영상에 쓰는 값이라 섞으면 팝업에
      긴 주소가 한 줄 찍힌다. 그리고 이 주소는 **두 시간이면 만료**된다(scheduler 가 다시 받는다).
    - **화면이 https 면 영상 주소도 https 로 바꾼다** — 원천이 `http://` 로 주는데 운영은
      https 라, 그대로 두면 브라우저가 "섞인 내용" 으로 막아 검은 화면만 남는다. 원천은
      `Access-Control-Allow-Origin: *` 라 브라우저에서 바로 받을 수 있다(중계가 필요 없다).
    - **창을 닫으면 연결을 끊는다**(`hls.destroy()`). 안 끊으면 뒤에서 계속 받는다.
    - CCTV 는 **고속도로·국도 카메라**라 도심에는 드물다(강남 한 화면에 2개). "안 나온다" 로
      보이기 쉬우니 확인할 때는 고속도로가 지나는 곳에서 볼 것.
  - **정보 창은 머리말을 잡고 끌어 옮길 수 있고, CCTV 창은 크기도 조절된다**(2026-12-01 사용자
    요청). 옮긴 뒤에도 **아이콘을 계속 따라간다** — 자리를 통째로 기억하지 않고 "아이콘에서
    얼마나 밀렸는지" 만 기억한다. CCTV 창 기본 너비는 400px(320px 에서는 차로가 구분되지
    않았다), 오른쪽 아래 모서리로 300~900px 조절하고 맞춰 둔 크기를 기억한다. 세로는 영상
    비율(3:2)이 정하므로 **가로만** 받는다.
    - **자리 계산은 늘 "기본 크기" 로 한다.** 늘어난 크기로 다시 따지면 모서리를 끄는 동안
      창이 위아래로 튀고 왼쪽으로 밀린다(실제 발생).
    - **한 번 옮긴 창은 좌우로 넘기지(flip) 않는다.** 아이콘이 화면 끝에 가까워질 때 반대쪽으로
      넘기는 규칙이 일부러 놓아 둔 자리를 무너뜨린다(실제 발생: 가로로 333px 날아갔다).
  - **정보 창은 화면 위치가 아니라 시설 좌표에 묶는다**(2026-12-01). 종전에는 누른 순간의 픽셀만
    적어 두고 `pointermove` 에서 창을 닫았는데, **마우스를 1px 만 움직여도 닫혀** 사실상 열리지
    않았다(사용자 지적: "레이어 팝업이 바로 사라진다"). 지금은 좌표를 들고 있다가 지도가 다시
    그려질 때마다(`postrender`) 픽셀을 계산해 **창이 아이콘을 따라간다** — 시설물관리와 같은 동작.
    켜 둔 종류에서 빠지거나 배율이 모자라 레이어를 지우면 그때 창도 함께 닫는다.
- **회원 기능이 있다**(2026-11-24, `/estate/member/**`). 로그인한 사람의 **관심 단지 · 최근 본 단지 ·
  단지 메모 · 내 정보**다. 화면은 왼쪽 패널의 "내 단지" 탭(`MyEstate.js`)과 단지 상세 맨 위의
  관심 담기·메모(`FavoriteBar.js`), 그리고 2~4개를 나란히 놓는 비교 창(`ComplexCompare.js`)이다.
  - **조회 전용 규칙의 유일한 예외다.** 실거래 커넥션은 종전대로 읽기 전용이고, 회원 데이터는
    전용 스키마(`member`)에 **별도 커넥션**(`estate-member-pool`)으로만 쓴다. DB 권한도 그렇게
    나눠 둔다 — 서비스 계정은 `estate` 에는 조회만, `member` 에만 쓰기다. 같은 구조가 이미 있다
    (`mapservice-rest` 도 조회 서비스지만 내업 기록은 직접 쓴다). **새 서비스를 만들지 않아**
    차트·Jenkins 잡·ArgoCD 등록이 필요 없었다.
  - **누구인지는 토큰으로만 정한다** — 확인은 `sj-lab-authserver` 의 `GET /auth/me` 에 위임하고
    토큰 → 계정을 60초 기억한다(JWT 서명 키를 서비스마다 복사하지 않기 위해. 공개 API 와 같은 방식).
  - **표가 없으면 오류가 아니라 기능만 꺼진다** — `GET /member/status` 가 `ready:false` 로 답하고
    화면이 관심 단추를 숨긴다. 스크립트는 `db/estate/estate_member.sql`(실행은 담당자, **미실행**)이고
    60초마다 다시 확인하므로 실행하면 재기동 없이 켜진다.
  - **관심 단지에 "목표가" 를 적을 수 있다**(2026-11-25). "이 단지 34평이 15억 이하가 되면
    알려 줘" 를 적어 두면, **정한 뒤에 올라온** 거래 중 조건을 만족하는 것이 있을 때 목록·지도에
    🔔 배지가 뜬다. 새 표가 아니라 `member.estate_favorite` 에 컬럼 6개(`target_*`)를 더한 것이고
    스크립트는 `db/estate/estate_member_target.sql`(**2026-11-26 실행 완료**). **컬럼이 없으면 이 기능만 꺼진다** —
    `GET /member/status` 가 `target_ready:false` 로 답하고 화면이 🎯 단추만 숨긴다.
    - **평형을 함께 적는 것이 핵심이다** — 한 단지에 24평·34평이 있어 단지 전체에 금액을 걸면
      작은 평형 때문에 늘 도달한다. 평형 식은 다른 조회와 같은 분양 평형이다.
    - 지도 표시는 `/favorites/targets`(정해 둔 단지만)로 받는다. 목록 전체(`/favorites`)는 단지마다
      거래를 세는 무거운 질의라 화면을 열 때마다 부르면 안 된다.
    - **회원 데이터라 공개 API(`sj-lab-openapi`)에는 열지 않는다** — 특정 계정의 개인 기록이다.
  - **목표가 도달을 카카오톡으로도 알린다**(2026-11-26, `/estate/member/kakao/**`). 카카오톡
    **"나에게 보내기"** 다 — 사용자가 자기 카카오로 한 번 동의하면 서버가 그 사람의 "나와의
    채팅" 으로 보낸다. **사업자등록·심사·발송 비용이 없다**(알림톡은 셋 다 필요하다). 대신
    **본인에게만** 간다.
    - 표는 `member.estate_kakao`(갱신 토큰 보관)이고 중복 발송을 막는 컬럼
      `estate_favorite.target_notified_ymd` 가 함께 생긴다. 스크립트
      `db/estate/estate_member_kakao.sql`(**2026-11-26 실행 완료**).
    - **세 겹으로 꺼진다** — 키(`KAKAO_REST_API_KEY`)가 없거나 · 표가 없거나 · 사용자가 연결하지
      않았으면 조용히 꺼지고 화면 배지는 그대로 돈다.
    - **키는 환경변수로만 받는다**(저장소 public). 카카오 개발자 화면의 앱 등록·동의항목
      (`talk_message`) 설정은 **사용자가 직접** 한다(외부 포털 작업).
    - **쓰려는 자리에서 연결시킨다**(2026-11-26) — 카카오 연결이 안 된 채 목표가를 정하면 그
      쪽지 안에서 바로 동의 화면으로 보낸다. 연결 단추를 마이페이지에만 두었더니 **기능이 있는
      줄도 모르고** 지나갔다. 동의 화면 주소는 화면이 조립하지 않고 서버가 준다
      (`GET /member/kakao/authorize-url`) — 앱 키가 화면 코드에 박히지 않게 한다.
    - **설정 오류는 코드로 구분한다** — `KOE006`(redirect URI 미등록) · `KOE010`(Client Secret
      누락) · `KOE320`(코드만 틀림 = 자격증명 통과). **가짜 code 로 토큰을 요청하면 사용자가
      카카오 로그인을 하지 않아도 설정이 맞는지 알 수 있다**(KOE320 이 나오면 통과).
      자세한 내용은 `sj-lab-estate/CLAUDE.md`.
    - 감시는 `sj-lab-estate` 안의 `@Scheduled`(기본 30분)다. 수집이 끝나는 시각이 일정하지 않아
      간격으로 훑고, 조건이 "연결한 사람 × 목표가를 정한 단지 × 아직 안 알린 도달" 이라 평소에는
      행이 0개다. **보내기 전에 DB 에 먼저 적고 보낸다** — 순서를 바꾸면 서버가 여러 대일 때
      같은 알림이 두 번 간다(카카오톡은 취소할 수 없다).
  - **새 거래도 카카오톡으로 알린다**(2026-12-08). 종전에는 목표가 도달만 보냈고 "새 거래" 는
    **들어와야 보이는 배지**였다. 마이페이지 카카오 칸의 **"새 거래도 받기"** 로 켠다.
    - **목표가 스위치와 따로다**(`estate_kakao.notify_new_deal`, **기본 꺼짐**). 목표가 도달은
      드물지만 새 거래는 흔해, 하나로 묶으면 목표가만 받던 사람이 갑자기 날마다 받는다.
    - **사람별로 묶어 한 통**이다(5곳까지, 넘으면 "외 N곳" 을 적고 나머지는 다음 번에). 단지마다
      보내면 담아 둔 단지가 다섯 곳일 때 쪽지가 다섯 통 온다.
    - 기준일은 **담은(또는 마지막으로 열어 본) 시점과 마지막으로 알린 시점 중 뒤쪽**이다. 하나만
      보면 켜자마자 과거 거래가 쏟아지거나 같은 거래를 또 보낸다. **화면 배지용 `seen_deal_ymd`
      를 알림 기록으로 돌려쓰지 않는다** — 보내는 순간 배지가 꺼진다.
    - **컬럼 2개가 둘 다 있어야 켜진다**(`db/estate/estate_member_new_deal.sql`,
      **2026-12-09 DB 에서 둘 다 확인** — 종전에 "미실행" 으로 적혀 있었으나 사실이 아니다).
      없으면 오류가 아니라 그 스위치만 숨고, 실행하면 60초 안에 재기동 없이 켜진다.
  - **지도에 "내 단지" 가 드러난다**(2026-12-02). 종전에는 그 단지를 **직접 열어야만** 내 점수가
    보였다 — 열 단지를 고르려고 기록을 남기는 것인데 순서가 거꾸로였다.
    - 말풍선 금액 뒤에 **★점수**를 적는다. 색을 늘리지 않는다 — 말풍선 색은 이미 네 가지 뜻
      (선택·관심·메모·전월세)을 지고 있어 다섯 번째 색은 아무 뜻도 못 가진다.
    - 조건(거르개)에 **"내 기록 → 가 본 곳 / 관심 단지"** 가 있다. 이 조건만 단지 속성이 아니라
      내 기록을 보므로 판정 함수가 표시를 함께 받는다. **표시를 아직 못 받았으면 거르지 않는다**
      (받는 사이에 핀이 통째로 사라지면 안 된다). 로그인하지 않았으면 그 줄을 그리지 않는다.
    - **핀 상한에 걸려도 내 단지는 먼저 고른다**(`keys` 파라미터). 속도 때문에 거래가 많은 순으로
      자르는데, 빽빽한 동네에서는 표시해 둔 단지가 그대로 잘려 나갔다(실측: 상한 3에서 내 단지
      1곳만 들어옴 → 고친 뒤 3곳 전부). 상한이 한 사람의 표시 개수보다 커서 반드시 들어온다.
      - **캐시 키에 그 목록도 넣는다.** 이 조회는 로그인 없이도 부를 수 있어 bbox 로 10분
        캐시하는데, 넣지 않으면 먼저 담긴 사람의 지도가 다른 사람에게 그대로 나간다.
        응답도 목록이 실리면 `public` 대신 **`private`** 으로 내려보낸다.
      - 목록은 서버가 **중복 제거 + 400개 상한**으로 정리해 쓴다 — 화면이 보내는 값이라 길이를
        믿을 수 없고, `in (...)` 이 끝없이 길어지면 질의 계획이 나빠진다.
    - **내 단지 말풍선은 declutter 대상에서 뺀다**(`declutterMode: "none"`). 핀 레이어는 겹치는
      말풍선을 지우는데, 빽빽한 동네에서 **표시해 둔 단지가 그 규칙에 걸려 사라졌다**(2026-12-02
      실제 발생: 서버는 6개를 내려주는데 화면에 3개만). 몇 개뿐이라 조금 겹쳐도 보이는 쪽이 맞다.
    - **배율이 낮으면 내 단지도 그리지 않는다.** 2026-12-02 에 "내 단지만이라도 띄우자" 로
      바꿨다가 **되돌렸다**(사용자 지적). 배율이 단계를 정한다는 규칙에 예외를 두면 그 화면이
      무엇을 보여 주는 곳인지가 흐려진다.
  - **메모·임장·목표가를 남기면 그 단지를 관심에도 함께 담는다**(2026-12-01 사용자 결정).
    종전에는 담지 않고도 메모를 남길 수 있어 **"메모만 남긴 단지"** 라는 따로 관리해야 하는
    상태가 생겼다(마이페이지에 그 탭이 따로 있고, 지도 표시도 관심과 메모를 따로 들고 다녔다).
    **막지 않고 담는 쪽을 골랐다** — "먼저 별부터 누르세요" 로 막으면 걸음만 하나 늘고 얻는
    것이 없다. 규칙은 **서비스 한 곳**(`ensureFavorite`)에 둔다. 화면이 저마다 담기를 먼저
    부르게 하면 한 곳만 빠뜨려도 규칙이 깨진다.
    - 이름·지역은 단지 표에서 채우고, 관심 상한(200)에 걸리면 **조용히 넘어간다**(하려던
      일이 먼저다). **목표가를 끄는 쪽은 담지 않는다**.
    - 화면도 **담기 전에 세 단추를 모두 보여 준다**(2026-12-02). 종전에는 목표가만 숨어 있어
      그런 기능이 있는 줄도 모르고 지나갔다.
  - **임장 체크리스트가 있다**(2026-12-01, `member.estate_review`). 단지를 직접 보고 매긴
    **교통·학군·소음·관리 점수(1~5) + 다녀온 날 + 한 줄평**이다. 메모는 자유 글이라 **단지끼리
    비교가 안 되는데**, 점수를 붙이면 이미 있는 비교 창(`ComplexCompare.js`)에서 가격 옆에
    그대로 선다 — **공공데이터(객관) 옆에 내가 가 보고 매긴 것(주관)** 이 서는 것이 목적이다.
    - **항목을 JSON 한 칸이 아니라 컬럼으로 둔다.** 이 표의 존재 이유가 비교라서, JSON 이면
      정렬·평균·비교가 안 된다. 항목을 늘리면 `MemberService.reviewTableReady()` 가 세는
      컬럼 개수도 **함께** 고칠 것(일부만 있는 상태로 질의하면 목록 전체가 오류다).
    - **안 매긴 항목은 null 이다(0 이 아니다).** 0 이면 "최악" 과 "안 봤음" 이 같은 값이 되어
      평균이 깎인다. 평균은 **DB 가 낸다** — 화면 두 곳이 같은 식을 따로 쓰면 언젠가 어긋난다.
    - **표가 없으면 그 기능만 꺼진다** — `GET /member/status` 가 `review_ready:false` 로 답하고
      화면이 그 영역을 숨긴다. 스크립트는 `db/estate/estate_member_review.sql`
      (**2026-12-01 실행 완료**).
    - **비교 창은 `document.body` 로 내보낸다**(`createPortal`). 왼쪽 패널이 접고 펴는 데 쓰는
      `transform` 이 **그 안의 `position: fixed` 를 가두는 기준**이 되어, 창이 폭 380px 패널 안에
      갇혀 단지 셋째 칸이 잘렸다(2026-12-01 실제 발생). 패널의 transform 은 없앨 수 없다.
    - 비교 창은 단지마다 따로 묻지 않고 **`GET /reviews` 한 번**으로 받아 단지 키로 찾아 쓴다.
    - **호가와 중개사를 함께 적는다**(2026-12-16, `db/estate/estate_member_review_asking.sql`,
      **2026-12-16 실행 확인** — 재기동 없이 `review_asking_ready:true`). 노트에 담기는 가격이 **실거래가뿐**이라 현장에서 듣는 값("지금 부르는
      값은 15억 2천")을 적을 자리가 없었다. 실거래는 지나간 값이고 호가는 지금 살 수 있는
      값이라 **한 칸에 섞지 않는다.** 칸은 `asking_price`(만원) · `asking_pyeong` ·
      `agent_nm` · `agent_tel` · `agent_memo` 다.
      - **평형을 함께 적는다** — 한 단지에 24평·34평이 있어 **평형 없는 호가는 비교할 수
        없다**(목표가와 같은 까닭). 다만 **필수로 막지는 않는다**(평형을 못 들었다고 호가까지
        못 적게 하면 적을 것이 없어진다). 비교 창은 **대표 평형과 다르면 그 사실을 적는다.**
      - **새 표가 아니라 임장 기록의 칸이다.** 호가는 그 단지를 보고 와서 적는 것이라 기록과
        한 몸이다. 한 단지에서 **여러 매물**(동·층)을 적는 일은 기록을 1:N 으로 바꾸는 별도
        작업이다.
      - **다섯 칸이 모두 있을 때만 켠다**(`review_asking_ready`). 없으면 임장 기록 창의 호가
        영역과 비교 창의 호가 줄만 빠지고 점수·사진·보고서는 그대로다.
      - **빈 행 금지 CHECK 를 함께 고친다** — 점수 없이 호가만 적는 일이 흔한데, 빼먹으면
        저장하자마자 행이 지워진다(주차 칸에서 겪은 자리와 같다). 0 과 빈 값은 "지움" 이고,
        위는 1조로 막는다(자릿수를 잘못 친 값을 걸러 낸다).
      - **호가를 최근 실거래와 견줘 함께 돌려준다**(2026-12-16). 같은 단지 · 같은 분양 평형 ·
        최근 12개월 중 **가장 최근 3건의 평균**과 견주고 **해제된 거래(`cdeal_type='O'`)는
        뺀다.** 새 칸 · 새 API 는 없다 — 기록 응답에 `asking_ref_count`·`asking_ref_avg`·
        `asking_ref_from`·`asking_ref_to`·`asking_ref_months`·`asking_gap_pct` 가 붙는다.
        차이(%)는 **DB 가 낸다**(화면 네 곳이 같은 식을 따로 쓰지 않게). 평형이 없거나 그
        평형 거래가 없으면 건수 0 이고 화면이 이유를 적는다. 호가가 없는 기록은 거래 표를
        읽지 않는다(One-Time Filter), 읽어도 `(sgg_cd, apt_seq)` 인덱스로 10ms 대다.
    - **한 단지에 매물을 여러 개 적는다**(2026-12-17, `member.estate_review_listing`,
      `db/estate/estate_member_review_listing.sql`, **2026-12-17 실행 확인 · 시퀀스 권한만 빠짐**).
      호가 칸이 기록 한 줄에 하나라 현장에서 본 매물 여럿(동 · 층 · 중개사가 다른)을 담을 수 없었다.
      매물은 호가 · 평형 · 동 · 층 · 중개사 · 연락처 · 들은 말이고 한 기록에 10개까지다.
      - 기록 응답에 **`listings`(매물마다 실거래 견주기 포함)와 `listing_max`** 가 붙는다. 표가 없으면
        서버가 예전 호가 칸을 한 개로 꾸며 주고 `listing_max` 는 1 이다 — 화면은 이 목록만 읽는다.
      - 저장은 `listings` 로 받아 통째로 바꾸고 기록과 **한 트랜잭션**이다. `listings` 가 없는 저장
        (옛 화면)은 매물을 건드리지 않는다. 기록 표의 `listing_count` 를 함께 적어 빈 행 금지 CHECK 가
        매물만 적은 기록을 받아 준다.
      - 비교 창은 단지마다 **대표 평형과 같은 매물 중 가장 싼 것**을 세운다.
    - **주차 점수·사진 한 줄 설명은 나중에 더한 칸이다**(2026-12-02,
      `db/estate/estate_member_review_extra.sql`, **2026-12-08 실행 확인**). 점수 표·첨부 표와 **또 따로**
      확인해(`review_extra_ready`) 없으면 그 둘만 꺼진다 — 나머지는 그대로 쓴다.
      - 점수 칸 목록을 **한 곳**에서 가져다 SQL(저장·조회·평균)을 **만들어 쓴다.** 항목을
        늘릴 때 평균 식을 손으로 고치다 빠뜨리는 일이 없고, 컬럼이 없는 DB 에서도 같은 코드가 돈다.
      - 컬럼을 더할 때 **기존 CHECK 두 개를 다시 걸어야 한다** — 점수 범위 제약이 새 칸을
        검사하지 않고, 빈 행 금지 제약이 새 칸을 세지 않아 **그 항목만 매긴 기록이 거부된다.**
      - 사진 설명은 **크게 보는 창에서** 적는다(썸네일 아래에 칸을 두면 작은 칸이 줄줄이
        늘어서 사진을 훑기 어렵다). 저장은 칸을 벗어날 때만 한다.
    - **사진·동영상을 붙인다**(2026-12-01, `member.estate_review_file`). 점수와 한 줄평만으로는
      나중에 기억이 안 난다. **DB 에 바이너리로 담는다** — 같은 방식이 이미 있고
      (`map.facility_office_work_photo`), 이 양에 파일 서버를 새로 들이는 것은 과하다.
      - **사진 10MB · 동영상 30MB**, 단지당 사진 10장 · 동영상 2개. 서비스 상한과
        `application.yml` 의 `spring.servlet.multipart.*` 를 **함께** 고칠 것(톰캣이 먼저
        거절하면 화면이 이유를 알릴 수 없다).
      - **확장자·Content-Type 을 믿지 않고 파일 앞부분(시그니처)으로 가린다**(JPG·PNG·WebP /
        MP4·WebM). 내려줄 때는 **`username` 까지 조건에 넣는다** — 번호만으로 내려주면 번호를
        바꿔 가며 남의 사진을 받아 갈 수 있다.
      - **주소에 토큰을 싣지 않는다.** 화면이 `fetch` 로 받아 blob 으로 재생한다(`<img src>` 에는
        헤더를 붙일 수 없다). 동영상 상한이 작은 것도 이 때문이다 — 통째로 받아 재생한다.
      - **점수를 다 지워도 첨부가 있으면 행을 남긴다.** 별을 모두 끄면 기록이 사라지는데 그때
        사진까지 없어지면 안 된다. "지우기" 를 누를 때만 함께 지우고, 몇 개가 사라지는지 먼저 묻는다.
    - **화면은 단추 밑 쪽지가 아니라 화면 가운데 모달이다**(2026-12-01 사용자 지적: "너무 왼쪽에
      몰려 있어" · "사진이 아직도 작다"). 쪽지는 **패널 폭 420px 에 갇혀** 사진을 키울 자리가
      없었다. 모달(720px)로 내보내니 사진이 78×58 → **221×165** 가 됐다.
      `document.body` 로 내보내고(패널 `transform` 함정), 큰 창(사진 전체 보기)은 **헤더(1000)
      보다 위(1100)** 에 둔다 — 닫기 단추가 헤더에 가렸다.
  - **"새 거래" 알림은 저장하지 않고 그때그때 센다** — 관심 단지마다 "담은(또는 마지막으로 열어 본)
    시점의 최근 계약일"을 적어 두고 그보다 뒤의 거래를 센다. 단지마다 따로 묻지 않고
    `left join lateral` 로 한 질의에 가져오며, **2026-11-17 의 `(sgg_cd, apt_seq)` 인덱스가 전제다**
    (없으면 단지 하나에 2초). 밀어 주는 알림(푸시·메일)은 아니고 화면 배지다.
    - **인덱스를 타도 단지 거래를 전부 읽으면 느리다**(2026-12-17). 관심 단지 12곳에 7.5만 건을 읽어 목록이
      3.7~15초였다(게이트웨이 502). 지금은 **최근 한 건**(`limit 1`)과 **기준일이 있는 달부터**
      (`(deal_year, deal_month) >= (연, 월)` 행 비교, 인덱스 범위 조건)만 읽어 17ms 다. 응답은 같다.
- **단지 검색이 주소도 받는다**(2026-12-08). 이름을 모르고 "대치동 316" · "삼성로 212" 만
  아는 경우를 받지 못했다. 메모리 색인에 지번 주소(시군구+읍면동+번지)와 도로명 주소(도로명+
  건물번호)를 함께 담고, **이름에서 못 찾을 때만** 그 둘로 찾는다 — 같은 순위에 두면
  "테헤란로" 로 쳤을 때 그 이름의 단지가 주소 수백 건에 밀린다. 응답에 `address_jibun`·
  `address_road`·`matched_by`(`name`/`address`)가 더해지고, 화면은 **주소로 걸린 줄에만**
  주소를 보여 준다. 건물번호는 원천이 `00310` 처럼 0 으로 채워 주므로 **앞의 0 을 떼고** 비교한다.
  단지 상세에도 `sgg_cd`·`sgg_nm` 이 더해졌다(이름은 캐시에 있을 때만, 없으면 `null`).
- **가 볼 날을 미리 적어 둔다**(2026-12-15, `/estate/member/plans`). 지금까지는 **다녀온
  뒤**에만 적을 수 있어(임장 기록) "이번 주말에 이 세 곳을 본다" 를 적을 자리가 없었다 —
  후보를 고르고 나면 노트가 거기서 끊겼다.
  - **표가 또 하나다**(`member.estate_visit_plan`, 스크립트 `db/estate/estate_member_visit_plan.sql`,
    **2026-12-15 실행 완료**). 목표가처럼 관심 단지에 컬럼을 더하지 않은 까닭은 **같은 단지를 여러 날**
    볼 수 있고(낮에 한 번 · 밤에 한 번) 지난 계획도 남겨야 "언제 다녀왔나" 를 알 수 있어서다.
  - **상태를 날짜로 넘겨짚지 않는다**(`PLANNED`/`DONE`/`CANCELED`). "지났으니 다녀온 것" 으로
    치면 **비가 와서 못 간 날**과 구분되지 않는다.
  - **같은 단지·같은 날이면 덮어쓴다.** 날짜를 다시 고르는 것은 그날 간다는 뜻을 고치는
    일이지 계획을 하나 더 만드는 일이 아니다.
    - **그래서 고칠 때는 번호(`from_plan_id`)를 함께 보낸다**(2026-12-16). 덮어쓰기 키에
      날짜가 들어 있어 날짜를 바꾸면 새 행이 생기고 옛 행이 남는다. 서버는 그 번호가 **같은
      단지이고 날짜가 달라졌을 때만** 옛 행을 지운다(다른 단지 번호는 무시). 옮기는 것은
      상한에 세지 않고, 화면은 상태(`plan_status`)도 함께 보내 다녀옴이 풀리지 않게 한다.
      내 임장 노트의 계획 줄에 **`수정`** 이 생기면서 드러난 문제다(그 전에는 📅 에서만 고쳤다). 상한(200)은 **갈 예정만** 센다 — 다녀온
    계획이 쌓였다고 새 계획을 막으면 오래 쓴 사람일수록 기능을 못 쓰게 된다.
  - 화면은 세 곳이다: 단지 상세 머리말의 📅 · 내 임장 노트의 "임장 계획" 탭 · 지도 왼쪽
    패널 "내 단지" 의 **"일정" 탭(맨 앞)**. 마지막 것이 **폰에서 현장에 들고 나가는 화면**이라
    지난 일정은 빼고 앞으로 올 것만 보여 준다.
  - **같은 날 두 곳 이상이면 동선을 지도에 그린다**(2026-12-16). 계획 목록
    응답의 단지 좌표(`lon`·`lat`)로 순서를 정해 번호 핀과 선을 그리고, 단지 사이 거리와
    합계를 카드에 적는다. 시각을 적은 곳은 시각 순서, 나머지는 가까운 곳부터 잇는다.
    자세한 규칙은 `sj-lab-estate-web/CLAUDE.md` 의 "같은 날 동선 보기".
    - **실제 길(걷기 · 차)은 TMAP 에 묻는다**(같은 날 사용자 요청: "직선거리가 아니라 외부
      길찾기 서비스"). 화면이 정한 순서대로 좌표를 `POST /estate/member/route` 로 보내면
      서버가 이웃한 두 곳마다 TMAP 을 불러 **구간별 거리 · 시간 · 길 좌표**를 돌려준다.
      차는 택시 예상 요금도 함께 온다. **키는 서버 환경변수(`TMAP_APP_KEY`)로만** 받는다.
      화면에 두면 public 저장소라 누구나 가져다 하루 무료 한도를 써 버린다. 같은 까닭으로
      **로그인한 사람만** 부를 수 있고 공개 API 에도 열지 않는다.
    - **키가 없으면 그 기능만 꺼진다**(`/route/status` 가 `ready:false`, 화면은 직선거리).
      운영 Secret 은 `tmap-credentials`(선택), 만드는 명령은 `docs/k8s-runbook.md` 4-2.
    - **한도를 지키는 장치**: 같은 두 점 · 같은 방법은 10분 동안 다시 묻지 않는다(서버 메모리.
      TMAP 약관이 24시간 넘는 저장을 막아 DB 에 넣지 않는다) · 한 사람 하루 200구간 ·
      한 번에 10곳 · 국내 좌표만. 화면도 동선 · 방법별로 받은 길을 들고 있어 걷기 ↔ 차를
      오가도 다시 묻지 않는다.
    - **구간 하나가 실패해도 나머지는 그린다.** 그 구간만 점선 직선으로 잇고 카드에
      "길을 찾지 못했습니다" 를 적는다. 길찾기 전체가 실패하면 직선거리로 돌아간다.
    - **단지까지 길찾기도 같은 길로 그린다**(2026-12-16 사용자 요청: "길찾기 기능을 넣어줄
      수 있어?"). 단지 상세 머리말의 🧭 를 누르면 출발지 창이 뜨고(**지금 내 위치** · 역 ·
      주소 · 건물 이름 찾기 · 최근 출발지 다섯 곳), 고르면 **출발지 → 단지 두 곳짜리 동선**으로
      만들어 위 카드 · 지도 선 · 걷기/차 전환을 그대로 쓴다. 출발지 찾기는
      `GET /estate/member/route/places`(TMAP 장소 검색 중계, 로그인 필요)이고, 도착점은
      단지 상세 응답에 새로 담긴 **`lon`·`lat`** 이다(좌표가 없는 단지는 🧭 를 그리지 않는다).
    - **지도에서 오른쪽 클릭(폰은 길게 누르기)으로 출발 · 도착을 정한다**(같은 날 사용자 요청).
      메뉴가 그 자리의 이름(`GET /estate/member/route/address`, TMAP 리버스 지오코딩)을 보여 주고
      "여기서 출발 · 여기로 도착" 을 고른다. 단지 핀 위면 그 단지가 된다. 길찾기 카드
      (`DirectionsCard.js`)는 두 끝을 각각 바꾸고 ⇅ 로 서로 바꾸며, 걸리는 시간을 크게 적는다.
      출발 · 도착은 **사이트 색 아이콘**(출발 = 남색 고리, 도착 = 파랑 깃발)으로 가르고,
      길 선도 남색 테두리 + 밝은 파랑 속이다(`RouteEndIcon.js`).
    - **대중교통도 고를 수 있다**(2026-12-17 사용자 요청: "길찾기에서 대중교통도" · "무료로,
      적어도 하루 1,000건"). TMAP 대중교통은 무료가 하루 10건, ODsay 는 30건이라 쓰지 않았다.
      두 가지를 함께 쓴다.
      - **우리 지도에 그리기**: 공공데이터포털 **서울특별시_대중교통환승경로 조회 서비스**
        (15000414, 무료 · 개발계정 하루 1,000건)를 서버가 중계한다(`POST /estate/member/route/transit`).
        **서울시 서비스라 수도권만** 묻는다(밖이면 묻지 않고 `OUT_OF_AREA`). 서버 전체 하루 900건 ·
        한 사람 50건에서 멈추고 같은 두 점은 10분 다시 묻지 않는다. 키는 `SEOUL_TRANSIT_SERVICE_KEY`
        (운영 Secret `transit-credentials`, 선택). 버스 초록 · 지하철 파랑, 걷는 구간은 점선이다.
      - **탄 구간은 실제 모양으로 그린다**(같은 날 사용자 요청: "실제 도로와 지하철 노선 경로로").
        원천은 타는 곳 · 내리는 곳만 주므로 서버가 구간마다 `shape` 를 붙인다. **지하철**은
        OpenStreetMap 수도권 전철 선로를 받아 둔 자료(`sj-lab-estate` 의 `transit/subway-lines.json`,
        노선 24개 · 317KB, 화면에 OSM 출처를 적는다)에서 선로를 따라 잇고, **버스**는 서울시
        **노선정보조회**(15000193, 같은 키로 **따로 활용신청**)의 노선 길을 잘라 낸다. 노선 길이
        없으면(신청 전 · 경기 버스) TMAP 차 길로 어림한다. 이동 방법은 **대중교통 · 차 · 걷기**
        순서이고 직선 버튼은 없앴다.
      - **카카오 대중교통이 먼저다**(같은 날 사용자 요청: "전국을 길찾기 할 수 있도록" · "카카오
        대중교통 길찾기 붙여줘"). 카카오맵 **대중교통 경로 조회**(전국 · 무료 하루 1,000건, 서버는 900건에서
        멈춘다)를 먼저 묻고, 키가 막혔거나 한도를 넘었을 때만 아래 서울시로 넘어간다. 탄 구간마다 실제 길과
        **요금**이 함께 와 따로 모양을 구하지 않는다. 키는 카카오톡 알림 키(`kakao-credentials`)를 같이 쓰므로
        **그 앱에서 카카오맵을 켜 두어야 한다** — 무료 한도가 "처음 카카오맵을 켠 앱" 에만 있어 키를 그 앱
        것으로 바꿨다(`docs/k8s-runbook.md` 4-1). 강남 · 수원 · 부산 · 대전 · 광주 · 제주 · 천안 실측 0.2~0.6초.
        카카오가 출발 시각을 받지 않아 **심야 노선뿐인 경로는 뒤로 미룬다.** 아래 서울시 쪽 내용은 대비 동작이다.
        **KTX · 고속버스는 없다** — 서울 → 부산은 결과 없음, 서울 → 대전은 시외버스 세 번짜리 길뿐이다. 직선 60km 를
        넘으면 응답에 `far:true` 를 붙인다. 화면은 **버튼을 경로를 못 그렸을 때만** 보인다(같은 날 사용자 요청).
      - **먼 거리는 기차 · 고속버스 시각표로 잇는다**(같은 날 사용자 지적: "강남에서 부산으로 찍었을 때 안내되지 않아").
        출발지 → 가까운 역(카카오) · 역 → 역(공공데이터포털 **TAGO 열차정보 · 고속버스정보**, 코레일 · SRT · 고속버스) ·
        역 → 도착지(카카오)로 잇고, 탈 수 있는 편 중 **가장 일찍 도착하는 편**을 고른다. 역 위치는 TAGO 가 주지 않아
        주요 역 79곳 · 터미널 46곳을 `transit/intercity-hubs.json` 에 담았다. 서울시 환승경로와 **같은 포털 키**
        (`transit-credentials`)이고 두 서비스를 따로 활용신청해야 한다. 기차 · 고속버스 구간은 두 역을 곧게 잇는다.
        신사동 → 부산역 실측: 서울역 14:19 KTX → 부산역 16:50, 3시간 34분(기다림 포함) · 55,950원.
      - **자전거도 고를 수 있다**(같은 날 사용자 요청: "걷기 오른쪽에"). TMAP 에 자전거 길이 없어 **OpenStreetMap
        자전거 길찾기**(`routing.openstreetmap.de`, 키 없음 · 무료, 서버 하루 2,000구간)를 쓴다. TMAP 키와 따로
        켜진다(`bike_ready`).
      - **길 자세히 보기 창이 있다**(같은 날 사용자 요청). 대중교통은 걷기 · 탄 구간(정거장 수 · 탄 시간) · 갈아타기를
        세로 줄로, 차 · 걷기는 TMAP 갈림길 안내(`guide`)를 차례로 보여 준다. 카카오맵 · 네이버지도 넘기기는
        **작은 글자 한 줄로 늘 보이고** 고른 이동 방법 그대로 연다.
      - **되는 곳**(2026-12-17 실측, 서울시 쪽): 서울 안과 서울을 오가는 길. 인천 · 의정부 · 고양 안에서도 나오지만
        광역 노선 위주이고, 수원 · 평택 · 동탄 · 춘천 안에서만 오가는 길은 원천이 코드 1
        (`XML Parsing Error`)로 답한다 — 결과 없음으로 다루고 카카오맵 · 네이버지도로 넘긴다.
      - 지도 오른쪽 클릭(폰은 길게 누르기)으로 출발 · 도착을 고를 때는 고르기 창을 띄우지 않는다
        (같은 날 사용자 요청). 비어 있는 쪽은 카드의 빈 줄로 남는다.
      - **카카오맵 · 네이버지도로 넘기기**: 출발 · 도착을 채운 주소를 연다(무료 · 한도 없음 ·
        전국 · 실시간 도착). **키가 없거나 수도권 밖이어도 늘 쓸 수 있다.**
      - **실제 응답으로 확인했다**(2026-12-17 활용신청 뒤). `time` 은 분이 맞고(강남역 → 은마 23),
        지하철 구간에는 `railLinkList` 가 목록으로, 버스는 `null` 로 온다. **`distance` 는 믿지
        않는다** — 서울역 → 판교가 4,176 으로 와(실제 20km 넘음) 응답에서 뺐다.
      - **같은 정류장에서 타고 내리는 경로는 하나로 묶는다**(그 구간의 `also` 에 다른 노선).
        서울역 → 판교는 앞의 셋이 버스 번호만 다른 같은 길이었다. **700m 안쪽은 묻지 않는다**
        (`TOO_CLOSE`) — 걸어서 갈 거리이고, 너무 가까우면 원천이 시스템 오류(코드 1)로 답한다.
  - **임장 기록을 남기면 그날 계획이 다녀옴으로 바뀐다**(2026-12-15). 계획과 기록이
    이어지지 않아 점수를 매긴 뒤에도 계획은 "갈 예정" 으로 남았다 — 기록을 남긴 것보다
    분명한 증거는 없다. **날짜가 같은 계획만** 바꾼다(가장 가까운 계획을 찾아 바꾸면
    비가 와서 못 간 계획까지 다녀온 것이 된다). 기록 저장 응답에 `plan_done` 이 담긴다.
    화면의 계획 줄은 **두 줄**이다(2026-12-15 사용자 지정) — 위는 언제 · 어디, 아래는
    할 수 있는 일이다. 아래 줄 왼쪽이 **해당 단지로 이동 · 임장 기록하기 · 다녀옴**,
    오른쪽이 **일정 취소 · 삭제** 다. 이동은 지도에서 그 단지를 보는 것이고 **기록은
    그 자리에서 점수 창만** 띄운다(한 버튼에 묶으면 적기만 하려는데 화면이 넘어간다).
    취소는 못 간 날로 남기는 것이고 삭제는 아예 없애는 것이라 **글자로 적는다.**
  - 메모·임장과 같은 규칙으로 **관심 단지에도 함께 담고**, **회원 데이터라 공개 API 에는
    열지 않는다**.
  - **임장 날 카카오톡 알림**(2026-12-15). 계획을 저장할 때 켠 것만, 가 볼 날 그 시각에
    나와의 채팅으로 한 번 보낸다. 시각이 없으면 그날 한 번이다. 지난 날은 보내지 않는다.
    칸은 `notify_kakao`·`kakao_notified_at`(`db/estate/estate_member_visit_plan_kakao.sql`,
    **2026-12-15 실행 완료**). 둘 다 있어야 `GET /estate/member/kakao/status` 의 `visit_notify_ready` 가
    true 가 되고, 그 전에는 계획 창이 그 줄을 숨긴다. 기본값은 꺼짐이라 예전에 저장한 계획은
    쪽지를 보내지 않는다. 시각을 바꾸거나 알림을 다시 켜면 보낸 기록을 비워 새 시각에 다시
    보낸다. 메모만 고치면 다시 보내지 않는다. 같은 날 여러 곳이면 한 통으로 묶고, 보내기
    전에 기록한 뒤 실패하면 전부 되돌린다. 새 거래 스위치와는 따로이고, 카카오 연결의
    `enabled` 만 따른다. 내 임장 노트의 갈 예정 일정마다 켜짐·꺼짐을 보여주고
    `PUT /estate/member/plans/{planId}/notify` 로 바꾼다. 연결 전에 켜면 동의 화면으로 간다.
- **임장 기록을 한 장짜리 보고서로 뽑는다**(2026-12-04, 색 맞춤 2026-12-08, 화면 쪽 기능).
  **새 API 는 없다** — 화면이 새 창에 보고서 HTML 을 그리고 브라우저 인쇄의 "PDF 로 저장" 을
  쓴다(`sj-lab-estate-web/src/components/visitReport.js`). 사진은 출입증이 있어야 받을 수 있어
  화면이 받아 **글자(data URL)로 바꿔** 넣는다. 색·구성은 사이트와 같고 본문 바탕만 흰색이다.

- **지도용 좌표는 따로 받는다**(2026-10-14 준비 완료, 키 발급 대기). 실거래 API 가 좌표를 주지 않아 단지 4.5만 개를 지오코딩해 `estate.apt_complex` 에 넣는다 — scheduler 의 `/scheduler/estate/complex/*` 와 `scripts/estate-geocode.ps1`. 절차·함정은 `docs/estate-geocode-workflow.md`, 왜 그 API 인지는 `docs/estate-map-plan.md`.
- **휴대폰에서 쓸 수 있다**(2026-12-02). 그 전에는 화면 폭 390px 에서 **문서가 794px 로 넓어져
  전체가 축소**돼 보였다(헤더가 가로로 넘쳐서). **임장 체크리스트는 현장에서 폰으로 쓰는
  기능**인데 정작 폰에서 못 쓰던 상태였다 — 만든 것이 제 몫을 못 하고 있었다.
  - 기준은 **`src/useIsPhone.js` 한 곳**(`max-width: 760px`)이다. CSS 파일 없이 인라인
    스타일만 쓰므로 `matchMedia` 로 직접 본다. 760px 은 **왼쪽 패널(380~420px)과 지도를
    나란히 둘 수 있는 한계**다.
  - 폰에서 **패널은 옆칸이 아니라 지도를 덮는 창**이다(폭 100%, 접은 채로 열린다). 지도 위
    겹침(검색창·"내 단지")은 펼치면 감추고, 패널 폭만큼 밀지 않는다 — 밀면 화면 밖으로 나가
    다시 가로로 넓어진다.
  - 헤더는 **두 줄**(로고 + 메뉴)이고 메뉴는 가로로 민다. **오른쪽 묶음 안에 줄어들지 않는
    안쪽 줄이 늘 있어야 한다** — 없으면 큰 화면에서 메뉴가 네 줄로 쌓인다(실제 발생).
  - 360 · 390 · 430 · 844(가로) · 768 · 1024 · 1500 에서 **가로 넘침 0** 을 확인했다.
- **프론트(`sj-lab-estate-web`, 로컬 4200)**: 활용 페이지와 같은 구성(React 18 + Webpack, 인라인 스타일, 차트 라이브러리 없이 SVG). 헤더와 접기 버튼은 지도 사이트와 같은 톤이고 **지도 · 내 임장 노트 · 소개 · 저장소 · 문의** 화면이 있다.
  - **이 사이트의 컨셉은 "임장 노트" 다**(2026-12-15 사용자 결정). 이름이 `SJ 임장 노트` 이고,
    가 본 단지를 기록하고 비교하는 것이 중심이다 — 임장 체크리스트 → 나란히 비교 → 보고서 한 장.
    **실거래 시세와 주변 환경은 그 판단을 돕는 재료**로 붙어 있다. 허브 카드 이름(`임장 노트`)과
    README 의 서비스 표도 같은 이름이다. **서버(`sj-lab-estate`)와 API 경로는 바뀌지 않았다** —
    이름과 화면 순서만 바꾼 것이다.
    **브라우저 탭 제목이 옛 이름(`SJ-LAB 부동산 실거래`)으로 남아 있어 2026-12-17 에 고쳤다.** 그 제목을
    배포 확인 표식으로 쓰던 Jenkins 잡 둘과 `scripts/check-prod-sites.ps1` 은 이제
    `<meta name="sj-lab-site" content="estate">` 를 본다(옛 제목도 함께 받는다 — 새 화면이 올라가기 전 대비).
    **운영 빌드는 이 줄의 따옴표를 떼어** `<meta name=sj-lab-site content=estate>` 로 낸다(2026-12-18 첫 배포의
    Verify 실패로 확인) — 확인 식은 따옴표가 있든 없든 맞게 둔다(`docs/jenkins/README.md`).
  - 사람이 따라가는 길: 후보 고르기(지도·검색) → 담기(관심) → 기다리기(목표가·새 거래 알림)
    → **가 보기(폰으로 임장)** → 비교하기 → 정하기(보고서). 기능을 더할 때 이 순서 중
    어디에 놓을지 먼저 정한다. **안 하는 것**: 매물 등록·중개 · 커뮤니티 · 가격 예측. API 는 dev server 프록시(`/estate` → 8100)로 넘긴다. **authserver `login.html` 의 `ALLOWED_REDIRECT_ORIGINS` 에 주소를 넣어야** 로그인 후 되돌아온다(2026-10-12 `localhost:4200` 누락 때문에 허브 카드를 눌러도 페이지가 열리지 않았다).

**로그인 및 SSO(`sj-lab-authserver`, 게이트웨이 `/auth/**`)**: 별도 회원 DB 없이 QFieldCloud 계정을 그대로 쓴다. `POST /auth/login {username,password}` → QFieldCloud `POST /api/v1/auth/login/`에 위임 검증(위 중계 흐름과 같은 계약) → 성공 시 이 서버가 서명한 sj-lab 전용 JWT 발급(`{accessToken, tokenType, expiresIn, username}`). `GET /auth/me`(`Authorization: Bearer`)로 토큰 유효성 확인. **`POST /auth/signup`**(2026-12-18)은 로그인 화면의 회원가입이다 — QFieldCloud 에 가입 API 가 없어 웹 가입 양식(`/accounts/signup/`)에 대신 보내고, 칸마다 오류를 한글로 돌려준다. 가입되면 곧바로 로그인한다(IP 당 10분 10번 · 하루 3개 제한). **`POST /auth/account/recover`**(2026-12-18)는 아이디 · 비밀번호 찾기다. 이메일을 QFieldCloud 비밀번호 재설정 양식(`/accounts/password/reset/`)에 대신 보낸다. 계정이 있으면 그 메일로 아이디와 비밀번호를 바꾸는 링크가 가고, 없어도 같은 안내를 돌려준다(있는 이메일인지 알려 주지 않는다). IP 당 10분 5번. 공개 API 카탈로그에는 넣지 않는다. **가입 전에 카카오로 본인 확인을 한다**(같은 날 사용자 요청: 휴대폰 → 카카오 → 이메일 순으로 되는 것 중 높은 것. 문자 발송 키가 없어 카카오) — `GET /auth/signup/status` · `GET /auth/signup/kakao/authorize-url` · `POST /auth/signup/kakao/verify` 가 15분짜리 확인증을 주고, 가입은 그것이 있어야 받는다. 카카오 회원번호는 해시로만 다루고 저장하지 않으며 카카오 계정 하나로 하루 한 개다. 키는 임장 노트와 같은 `kakao-credentials` 이고, 없으면 가입만 닫힌다(`open:false`).

- **SSO(2026-09-22 추가)**: `sj-lab-hub`·`sj-lab-mapservice`는 각자 로그인 화면을 만들지 않고, authserver가 서빙하는 공유 로그인 페이지(`GET /auth/login.html?redirect_uri=...`)로 리다이렉트하는 방식으로 로그인한다. 로그인 성공 시 `redirect_uri`로 되돌아가며 URL 해시(`#auth_token=...`)에 토큰을 실어 전달하고, 각 사이트는 그 토큰을 **자기 자신의 `localStorage`**에 저장한다(사이트 간 쿠키 공유는 쓰지 않음). authserver 자신의 오리진에는 세션 쿠키(`sj_session`)가 있어, 로그인 페이지를 다시 방문하면(`GET /auth/session`) 폼 없이 새 토큰을 조용히 재발급받는다 — 이 쿠키가 "한 번 로그인하면 다른 사이트도 로그인 상태"의 실질적인 메커니즘이다.
- **이번 범위는 hub·mapservice 전체를 로그인 후에만 볼 수 있게 하는 프론트 화면 게이트까지다.** 백엔드 API(mapservice-rest, scheduler)는 여전히 이 토큰 검증을 강제하지 않는다 — 직접 호출하면 토큰 없이도 그대로 동작한다. 진짜 single-logout(한 사이트 로그아웃 시 다른 사이트도 즉시 로그아웃)도 구현하지 않았다.
- **관리자 페이지에는 QFieldCloud 조직(Organizations)에서 admin 역할인 계정만 들어간다**(2026-12-18 사용자 지정, 전에는 쿠버네티스 Secret `admin-credentials` 의 `ADMIN_USERNAMES` 목록).
  - 로그인 서버가 로그인할 때 **그 사람 자신의 QFieldCloud 토큰**으로 `GET /api/v1/users/{아이디}/organizations/` 를 불러 `membership_role` 이 `admin` 인 조직이 있는지 본다(조직 소유자도 `admin` 으로 온다). 서비스 계정으로는 자기가 속하지 않은 조직의 구성원 목록을 볼 수 없어(403) 이 방법을 썼다. **QFieldCloud DB 에 붙지 않는다.**
  - 결과는 출입증(JWT)에 `qfc_org_admin` 으로 서명해 담고 `GET /auth/me` 가 함께 돌려준다. `sj-lab-admin` 은 그 값만 본다(계정 목록 설정이 없다). 다른 서비스(공개 API · 부동산)는 `username` 만 읽으므로 영향이 없다.
  - **역할은 로그인할 때 정해진다.** QFieldCloud 에서 역할을 주거나 빼면 다시 로그인해야 반영된다. 세션 쿠키로 조용히 다시 받는 출입증(`/auth/session`)은 QFieldCloud 토큰이 없어 다시 묻지 못하고 로그인 때 값을 이어받는다(쿠키 수명 12시간).
  - 역할 조회가 실패해도 로그인은 막지 않고 관리자 아님으로 둔다. 로그인 서버가 옛 판이라 값이 없을 때도 관리자 아님이다(문을 여는 쪽으로 넘겨짚지 않는다). **그래서 배포는 로그인 서버 → 관리자 서버 순서**다.
  - **공지와 OpenAPI 계정 정책을 관리자 서버가 쓴다**(2026-12-22 사용자 요청: "11,12번 먼저 진행해줘"). 접속 기록과 같은 방식으로 작은 쓰기 풀(`admin-manage-pool`)을 따로 열어 **새 표 두 개에만** 쓴다(`admin.site_notice` · `api.openapi_account_policy`). `api.openapi_api_key` 는 건드리지 않는다 — 정책은 키가 아니라 계정에 둔다(키는 폐기하면 새로 저절로 생겨, 키에 건 정지는 폐기 한 번으로 풀린다). 쓰기는 관리자만, 둘러보기는 보기만. 표 생성은 `db/admin/admin_site_notice.sql` · `db/api/openapi_account_policy.sql`(담당자 실행). 공지 띠는 화면 위쪽, 헤더 바로 아래에 뜬다(2026-12-23, 지도 화면은 옆 패널 · 지도 버튼을 피해 지도 위쪽 가운데). 공지 띠 코드도 다섯 사이트에 복제돼 있으니 **한쪽을 고치면 나머지도 고칠 것.**
  - **사이트 접속 기록을 관리자 서버가 쌓는다**(2026-12-18 사용자 지정). 다섯 사이트의 로그인 확인 코드가 사이트를 열 때(`DOMContentLoaded` 뒤) 한 번, `login.html` 은 폼이 보일 때 한 번 `POST /admin/visits` 를 보낸다. 조회 전용 서비스의 유일한 예외로, 별도 쓰기 풀이 `stats.site_visit` 에 INSERT 만 한다. **아이디 · IP 를 함께 남기고 저절로 지우지 않는다**(같은 날 사용자 지정). 화면에서 지우는 기능은 같은 날 만들었다가 없앴다 — 지울 일이 있으면 DB 담당자가 SQL 로 지운다. 일반계정에는 아이디가 가명, IP 가 앞 두 마디만 간다. 방문자 수는 그날만 쓰는 무작위 값(메모리)과 섞은 SHA-256 으로 따로 센다. 표 생성은 `db/stats/stats_site_visit.sql`, 아이디 · IP 칸은 `db/stats/stats_site_visit_identity.sql`(둘 다 담당자 실행). 같은 로그인 확인 코드가 다섯 곳에 복제돼 있으니 **한쪽을 고치면 나머지도 고칠 것.**
  - **다섯 사이트 헤더의 아이디 옆에 "관리자 / 일반계정" 이 붙는다**(2026-12-18 사용자 요청). 로그인 확인 코드의 `SjLabAuth.isOrgAdmin()` 이 출입증의 `qfc_org_admin` 을 서명 확인 없이 읽어 **표시에만** 쓴다(관리자 페이지만 `/admin/me` 로 정한다). 로그인 서버 배포 전에 받은 출입증은 "일반계정" 으로 보인다.
  - **관리자가 아닌 로그인 계정은 둘러보기 모드다**(2026-12-18 사용자 지정, 포트폴리오 공개용). 403 대신 **서버가 가린 응답**(`masked:true`)을 준다 — 회원 아이디는 "회원 01" 꼴, 활동 대상 단지 · 관심 단지의 동 · API 키 앞자리 · 키 이름 · 서비스 내부 주소는 가린다. 숫자 · 차트 · 상태는 실제 값이다. 새로 고침(`refresh=true`)은 관리자만 먹는다. 가리는 곳은 `sj-lab-admin` 의 `TourMasker` 한 곳이고, **새 응답 항목에 사람 · 지역 · 키 · 주소가 들어가면 그곳도 함께 고칠 것.**
- **새 프론트를 추가하면 `sj-lab-authserver`의 `login.html` 안 `ALLOWED_REDIRECT_ORIGINS` 에 그 주소를 넣어야 한다.** 빠뜨리면 로그인은 되는데 원래 사이트로 돌아오지 않고 로그인 화면에 "…님, 로그인되었습니다."만 뜬다(2026-09-29 `localhost:4100` 에서 실제 발생). 운영은 `sj-lab.co.kr` 하위 경로라 추가가 필요 없다.
- 자세한 흐름·남은 작업은 `sj-lab-authserver`의 `CLAUDE.md`("SSO" 절) 참고.

- **시설물 첨부 파일(사진·음성·영상)**: `photo_1`~`photo_5`, `audio_memo`, `video` 컬럼에는 URL이 아니라 **QField 프로젝트 안의 상대 경로**가 들어 있습니다(예: `DCIM/JPEG_20260916071830596.jpg`, `audio/AUDIO_...m4a`, `video/VIDEO_...mp4`). 원본 파일은 QFieldCloud(**https://qfield.sj-lab.co.kr**)에 있고 **API가 인증을 요구**하며(`/api/v1/` → 401), `sj-qfieldsync`는 처리 후 내려받은 폴더를 삭제하고(`shutil.rmtree`) 차트 볼륨도 `emptyDir`라 파일이 남지 않습니다. 그래서 **백엔드가 대신 받아 전달하는 중계 엔드포인트**(`/map/qfield/facilities/{totalId}/media?path=...`)를 통해 재생합니다 — 프론트는 상대 경로를 이 URL로 조립하기만 합니다.
  - 중계 흐름: `POST /api/v1/auth/login/`(토큰, 6시간 캐시) → `GET /api/v1/projects/`(`source_table`의 접두어로 프로젝트 식별, 캐시) → `GET /api/v1/files/{projectId}/{경로}/`.
  - **요청된 경로가 그 시설물의 첨부인지 DB로 확인한 뒤에만 전달**합니다(아니면 403). 임의 파일 접근 차단용이므로 이 검증을 빼지 마세요.
  - QFieldCloud가 돌려주는 `Content-Type`은 `application.force-download`라 브라우저가 재생하지 못합니다. 백엔드가 **확장자로 실제 타입을 정해** 내려줍니다.
  - 계정은 `QFIELD_USERNAME`/`QFIELD_PASSWORD` 환경변수로만 주입합니다(미설정 시 이 엔드포인트만 503, 나머지 기능은 정상).
- 시설물 목록(`/map/qfield/facilities`)의 `properties`는 `total_id`, `fclt_nm`, `inst_nm`, `daddr`, `facility_condition`, `repair_required_yn`, `emd_cd`, `office_work_status`, `office_work_complete_date`입니다. 뒤의 두 키는 **보수 필요(`repair_required_yn='Y'`) 시설물에만** 값이 있습니다. `office_work_status`는 최신 내업 기록(`work_id` 최대, `use_yn='y'`)의 `work_status`(`RECEIVED` 접수 / `IN_PROGRESS` 처리중 / `DONE` 완료 / `HOLD` 보류), 기록이 없으면 `PENDING`(미완료)이고, 보수 필요가 아니면 `null`입니다. `office_work_complete_date`는 그 최신 기록의 완료일(`YYYY-MM-DD`) 또는 `null`입니다(`LEFT JOIN LATERAL ... LIMIT 1`이라 건수는 그대로). `inst_nm`·`daddr`는 같은 이름(예: "강당")이 반복될 때 목록에서 구분하기 위한 보조 정보이므로 빼지 마세요.
- **시설물 내업 기록(`map.facility_office_work`)**: 외업에서 보수 요청(`repair_required_yn='Y'`)된 시설물을 내업에서 처리한 기록입니다. 기록은 웹사이트 내업 작성 화면에서 API로만 쌓습니다(DB에 직접 넣지 않음). 생성 스크립트 `sj-lab/db/map/map_facility_office_work.sql`(2026-09-18 개발 DB 실행). `total_id`는 `facility_total_view`의 **논리적 FK**(뷰라 물리 FK 불가)이므로 등록·조회 전에 백엔드가 시설물 존재를 확인합니다(없으면 404). **보수 필요가 아닌 시설물에 POST 하면 400**입니다.
  - **스키마 주의**: 이 테이블과 `map.facility_icon`은 `map` 스키마에 둡니다. `qfield` 스키마의 비(非)프로젝트 테이블은 `sj-qfieldsync`의 `cleanup_deleted_projects`가 "삭제된 프로젝트 테이블"로 보고 아카이브 후 DROP 하기 때문입니다(두 테이블 모두 처음엔 `qfield`에 만들었다가 실제로 삭제됨).
  - 조회 응답: `{"totalId": "...", "items": [...]}` — `use_yn='y'`만, `work_id` 내림차순. 항목 키는 DB 컬럼명 그대로(`work_id`, `total_id`, `work_status`, `work_content`, `dept_nm`, `manager_nm`, `manager_tel`, `plan_date`, `complete_date`, `cost`, `vendor_nm`, `contract_no`, `before_photo`, `after_photo`, `remark`, `reg_date`, `update_at`). 날짜는 `YYYY-MM-DD`, 일시는 `YYYY-MM-DD HH:MM:SS` 문자열.
  - POST(201)·PUT(200, 전체 갱신·`update_at` 갱신)은 같은 형식의 항목 1건을 돌려줍니다. `work_status`는 필수이며 `RECEIVED`/`IN_PROGRESS`/`DONE`/`HOLD`만(DB CHECK 제약도 있음), 날짜 형식·길이·비용(정수 15자리) 오류는 400. DELETE는 소프트 삭제(`use_yn='n'`) 후 204, 없는(또는 이미 삭제된) `workId`는 404.
  - `work_status=DONE`이면 `complete_date`가 필수입니다(없으면 400, 프론트와 같은 규칙).
  - **배포 순서 경고**: 내업 기능을 배포하기 전에 대상 DB에 `sj-lab/db/map/map_facility_office_work.sql`을 먼저 실행할 것. 실행하지 않아도 시설물 목록은 폴백으로 동작하지만(보수 필요 시설물은 `PENDING`, 그 외 `null`, 키는 유지) 내업 기록은 저장·조회되지 않습니다(내업 API는 500). 백엔드는 테이블 유무를 캐시하고 없으면 60초마다 재확인하므로, 스크립트 실행 후 재기동 없이 반영됩니다.
  - **처리 전·후 사진 업로드(`map.facility_office_work_photo`)**: 사진 파일은 DB에 바이너리(`bytea`)로 저장합니다(생성 스크립트 `sj-lab/db/map/map_facility_office_work_photo.sql`, 2026-09-18 개발 DB 실행). `work_id`는 `map.facility_office_work`의 **물리 FK**(ON DELETE CASCADE 없음 — 내업 기록은 소프트 삭제). 기존 `before_photo`/`after_photo` 텍스트 컬럼은 호환용으로 그대로 두고, 새 업로드는 이 테이블을 씁니다.
    - `POST .../office-works/{workId}/photos`: `multipart/form-data`로 `file`(필수)·`kind`(`BEFORE`/`AFTER`, 대소문자 무관). 구분별 **최대 5장**(넘으면 409), 장당 **10MB**(넘으면 413. `spring.servlet.multipart.max-file-size`와 `QfieldOfficeWorkPhotoService.maxFileSize`를 함께 맞출 것), 확장자 `jpg/jpeg/png/webp`·`Content-Type` `image/jpeg|png|webp`가 아니면 400. **파일 시그니처(magic number)로 실제 JPEG/PNG/WebP인지 확인**하고 판별된 타입을 저장합니다(헤더만 맞춘 가짜 이미지는 400). 내업 기록(`use_yn='y'`)이 없으면 404. 성공 201 + `{photo_id, work_id, kind, file_name, mime_type, file_size, reg_date}`(content 없음).
    - `GET .../photos`: `{"workId": n, "items": [{photo_id, kind, file_name, mime_type, file_size, reg_date}]}` — `use_yn='y'`만, BEFORE 먼저 → `photo_id` 순. 내업 기록이 없거나 삭제됐으면 404.
    - `GET .../photos/{photoId}`: 이미지 바이너리. 저장된 `mime_type`, `Content-Length`, `Content-Disposition: inline`(UTF-8 파일명), `Cache-Control: private, max-age=3600`. 사진은 바뀌지 않으므로(교체 = 삭제 후 재등록) 캐시해도 됩니다. 없거나 삭제된 사진(또는 삭제된 내업 기록의 사진)은 404.
    - `DELETE .../photos/{photoId}`: 소프트 삭제(`use_yn='n'`) 후 204, 없으면 404.
    - 게이트웨이는 본문을 읽는 필터가 없어 multipart를 그대로 넘기고, 운영 ingress(`sj-lab-webserver`)의 `proxy-body-size`는 500M라 10MB 업로드가 통과합니다. 게이트웨이 CORS `exposedHeaders`에 `Content-Disposition`이 없으므로 파일명은 목록 응답의 `file_name`을 쓰세요.
    - 내업 기록 조회(`GET .../office-works`) 응답에는 사진 개수를 넣지 않았습니다(사진 테이블이 없는 DB에서 기존 API까지 실패하지 않도록). 개수는 사진 목록 API로 확인합니다.
  - 내업 응답은 모두 `Cache-Control: no-store`(사진 바이너리 조회만 예외). 단 시설물 목록은 기존대로 60초 캐시이므로, 내업 저장 직후 목록의 `office_work_status`를 바로 반영하려면 프론트가 캐시를 우회해 다시 불러와야 합니다.
- **WFS 레이어의 화면 영역 조회(`bbox`·`limit`)**: 전국 데이터를 통째로 내려주면 버스정류장 85MB·병원 61MB(합계 약 200MB)라 최초 표출이 수십 초 걸렸습니다. 그래서 두 가지 모드를 둡니다.
  - `bbox=minX,minY,maxX,maxY`(**EPSG:3857**, 지도 뷰와 같은 좌표계)를 주면 그 영역 안의 피처만 조립합니다. `limit`은 개수 상한(기본 3000, 최대 20000)이며, 상한을 넘으면 bbox 를 `limit`개 격자로 나눠 **칸마다 하나씩 뽑는 방식으로 화면 전체에 고르게 퍼진 표본**을 내려줍니다(한쪽에 몰리지 않음). bbox 형식이 틀리면 400.
  - `bbox` 없이 부르면 **기존대로 전국 전체**를 내려줍니다(뷰 그대로). 이전 버전 프론트가 붙어도 동작하게 하려고 남겨 둔 경로입니다.
  - bbox 모드의 SQL은 뷰가 아니라 원본 테이블(`map.bus_stop_info` 등)을 직접 조회합니다. **뷰와 같은 중복 제거(`distinct on` 좌표)와 같은 properties 구성을 `wfs-geojson.xml`에 옮겨 적어 둔 것이므로, scheduler 쪽 뷰 정의가 바뀌면 이 XML도 같은 작업에서 함께 고쳐야 합니다.**
  - 프론트는 화면보다 가로·세로 50% 넓은 영역을 받아 두고, 그 안에서 움직이는 동안은 요청하지 않습니다(`map-wfs.js`의 `wfsFetchState`).
- **응답 압축**: `server.compression`이 켜져 있어 GeoJSON 응답은 gzip으로 나갑니다(실측 10배 이상 축소). 게이트웨이는 `Accept-Encoding`을 그대로 넘기므로 브라우저까지 적용됩니다.
- 응답 형식: WFS 레이어는 `geojson` 텍스트(FeatureCollection), 오류 시 **HTTP 200 + 빈 바디**. QField/행정구역은 JSON 문자열 + 400/404 명시, `Cache-Control` 60초(시설물)·3600초(행정구역), WFS 300초.
- 좌표계: 시설물 `geom`은 EPSG:3857, 행정구역 경계는 EPSG:4326. 프론트 지도 뷰는 EPSG:3857입니다.
- 행정구역 코드는 접두어 계층(sido 2자리 → sgg 5자리 → emd 8자리)이며 백엔드와 프론트가 같은 자릿수 검증을 가정합니다.
- 이 표는 코드에서 확인한 사실만 담습니다. 엔드포인트를 추가·변경하면 이 표도 함께 고칩니다.

## 저장소를 넘나드는 변경 체크리스트

**새 지도 · 주변시설 레이어 (DB → 수집 → WFS/공개 API → 임장노트 → 관리자)** — 상세: `docs/layer-add-checklist.md`
0. 데이터 수집(scheduler): 외부 API에서 새로 가져와야 하면 scheduler의 `add-data-scheduler` 스킬 패턴(그 저장소 `.claude/skills/`)으로 수집·적재 배치를 추가하고, cron 표에서 시간대가 겹치지 않는지 확인.
1. DB 표·뷰: `db/map/map_<kind>.sql` 작성(`GRANT SELECT ON map.<kind> TO openapi_svc`). 개발 DB는 MCP로 읽기 전용 조회만 가능하므로 수동 DDL은 사용자에게 요청.
2. 지도 WFS 백엔드(`mapservice-rest`): `WfsController` · `WfsService` · `WfsMapper` · `wfs-geojson.xml`에 `/<kind>-info` (`bbox` + `limit` 격자 샘플링 GeoJSON) 추가.
3. 게이트웨이: `/map/**` 아래 경로면 변경 불필요.
4. 임장노트(`sj-lab-estate` · `sj-lab-estate-web`): `EstateService`(`NEARBY_LABELS`, `FACILITY_KINDS`, `OPTIONAL_KIND_TABLES`), `EstateMapper.xml`, 아이콘 PNG + `FacilityLayers.js` 추가. (지도 사이트에 올릴 레이어면 `map-wfs.js`도 갱신.)
5. **공개 API(`sj-lab-openapi`)**: 데이터가 적재된 조회 레이어면 `catalog/api-catalog.json`의 `public-data` 그룹에 항목 1개 추가(활용 페이지는 자동 반영). 판단 기준·형식·확인 방법은 `docs/openapi-expose-checklist.md`. 쓰기·첨부 중계는 열지 않음.
6. **관리자 페이지(`sj-lab-admin`)**: `AdminService.MAP_TABLES`, `AdminMapper.xml`(`selectMapTableStats`), `DataBrowseCatalog.java`, `TourMasker.HIDE_IN_DATA`에 새 표와 마스킹 컬럼 추가(관리자 화면은 자동 반영).
7. 동기화 검증 및 문서 갱신: `python scripts/check-layer-sync.py` 통과 확인 후 이 문서의 API 계약 표와 `history/history_v*.md` 갱신.

**새 마이크로서비스 / 경로 prefix**
- 서비스는 Eureka에 등록(`spring.application.name`), 게이트웨이 `application.yml`의 `spring.cloud.gateway.routes`에 `lb://SERVICE-ID` + `Path=/prefix/**` + `CustomFilter`·`PreserveHostHeader` 추가. `FilterConfig.java`(주석 처리된 예시)는 건드리지 않음.

**새 프론트 도메인·포트**
- 게이트웨이 `globalcors`의 `'[/**]'` 블록 `allowedOrigins`에 추가해야 합니다. 추가하지 않으면 브라우저에서 403.
- `'[/open-api/**]'` 블록은 이미 모든 오리진을 허용하므로 공개 API만 쓰는 페이지라면 추가가 필요 없습니다. 두 블록의 **순서를 바꾸지 마세요**(공개 API 블록이 먼저).

**응답 형식 변경**
- 프론트 `map-wfs.js`/`map-facility.js`의 파싱·스타일 코드를 같은 작업에서 함께 수정합니다. 백엔드만 바꾸면 지도에서 조용히 사라집니다(WFS는 200 + 빈 바디).

**뷰·테이블 컬럼 변경**
- scheduler의 뷰 정의(`CREATE OR REPLACE VIEW`)나 적재 컬럼을 바꾸면 mapservice-rest 매퍼 XML과 프론트 속성 표시(팝업·스타일)까지 같은 작업에서 확인합니다. 뷰는 다음 배치 실행 때 재생성되므로, 배포 직후 기존 뷰와 코드가 어긋날 수 있습니다.

**비슷한 단지 찾기(`fast-api-ai`, 2026-12-24)**: 임장 노트 단지 상세에서 "닮은 단지" 를 골라 준다. 유료 AI API 없이 우리 데이터로 직접 계산한다(사용자 지정). 기동하면 뒤쪽 스레드가 시군구 220곳을 차례로 읽어(전국을 한 문장으로 모으면 33초 · 시군구별은 0.2 ~ 2초) 단지마다 특징 12개(단지 규모는 세대수가 없어 단지 영역 넓이로 대신)를 만들고, 표준화 · 무게 · 최근접 이웃 · k-평균 유형으로 메모리 색인을 둔다(전국 약 2분, 매일 06:40 다시). 결과는 20km 안에서만 고른 한 목록이고, 특징 거리에 떨어진 거리 · 다른 시군구 · 다른 시도 벌점을 더해 순위를 매긴다(처음 판의 가까운 곳 · 같은 시도 · 전국 탭은 사용자 지적으로 같은 날 합쳤다). **같은 날 오피스텔 · 연립다세대에도 붙였다**(사용자 요청) — 종류마다 색인을 따로 두고 같은 종류끼리만 견준다. 두 종류는 거래 표에 단지 키가 없어 (시군구, 읍면동, 지번, 이름)으로 단지 표와 잇고, 단독 · 다가구는 읍면동 대표 핀이라 견주지 않는다. 로컬 실측 아파트 27,827곳 · 오피스텔 5,421곳 · 연립다세대 25,363곳, 메모리 약 235MB. DB 접속은 sj-lab-estate 와 같은 Secret `openapi-db-credentials` 이고 연결마다 읽기 전용 트랜잭션을 건다. **가격을 예측하지 않는다.** 공개 API 에는 2026-12-24 에 열었다(`/open-api/v1/similar/{propertyType}/{seq}`). 자세한 규칙은 `fast-api-ai/CLAUDE.md`.

**비교 요약 문장(`fast-api-ai`, 2026-12-28)**: 임장 노트 나란히 비교 창 위에 두세 문장("가격은 은마가 낮지만 내 평가는 래미안대치팰리스가 더 높습니다")을 붙인다. 사실은 코드가 숫자로 정하고(가격 · 내 평가 · 엇갈림 · 항목별 1등 · 준공 · 호가 차이 · 거래 수, 평형이 다르면 평당 가격), 그 가운데 앞 세 개를 이은 표 문장이 늘 있다. 작은 언어 모델(Qwen3 1.7B Q8_0, llama.cpp `llama-server` 를 자식 프로세스로)은 사실 목록만 받아 다시 쓰고, 그 답은 숫자 · 이름 · 금지어 · 조각마다 숫자와 항목의 주인 · "가장 높다 / 더 싸다" 의 뒷받침까지 사실과 맞아야 쓴다. 하나라도 어긋나면 표 문장을 낸다(로컬 시험에서 학군 1등을 바꿔 적은 답 · 한 곳만 매긴 평가를 "가장 높다" 로 옮긴 답을 걸러 냈다). 화면은 표 문장을 먼저(0초) 그리고 모델 문장(로컬 10 ~ 22초)이 오면 바꿔 끼운다. 메모 · 한 줄평 · 중개사는 보내지 않는다. 가격을 예측하지 않는다. 모델과 서버를 이미지에 담아 fast-api-ai 파드 메모리를 요청 2560Mi · 한도 3Gi 로 올렸다. 자세한 규칙은 `fast-api-ai/CLAUDE.md` "비교 요약 문장".

**단지 기본 정보(K-apt)는 만들었다가 뺐다(2026-12-29)**: 국토교통부 공동주택관리정보(단지 목록 `AptListService4` · 기본 정보 `AptBasisInfoServiceV6`)를 scheduler 가 `estate.apt_kapt` 에 받아 실거래 단지 키에 맞추고, 임장 노트 단지 상세에 세대수 · 주차 · 난방을 붙이는 기능이었다. 2026-12-28 에 올려 강남구 · 전국 일부를 받았다가 사용자 요청("해당 기능 진행하지않을래 롤백하고 데이터 삭제해줘")으로 scheduler · sj-lab-estate · sj-lab-estate-web · sj-lab-admin · sj-lab-openapi 다섯 곳을 되돌렸다. 코드는 `trash/2026-12-29/`, 표를 지우는 스크립트는 `db/estate/estate_apt_kapt_drop.sql`(담당자 실행), 알게 된 것(포털 04 오류가 몇 분씩 이어져 기다림을 줄이면 나빠짐 · 이름 · 주소로 63% 맞춤)은 `history/history_v4.206.md` ~ `v4.208.md` 에 있다.

**단지 묻기는 만들었다가 뺐다(2026-12-24)**: 지도 "주변시설" 아래에서 "초등학교 가깝고 신축인 대단지" 처럼 말로 물으면 비슷한 단지 색인에서 고르는 기능(낱말 규칙 + 문장 임베딩 multilingual-e5-small + 작은 언어 모델 Qwen3 1.7B)을 만들었다가, 올리기 전에 사용자 요청("단지묻기 기능이 필요하지않을거같아 삭제해줘")으로 뺐다. 운영에는 한 번도 올라가지 않았다. 코드는 `trash/2026-12-24/fast-api-ai/`(`routes/ask` · `service/complex_ask.py` · `text_embedder.py` · `llm_reader.py` · `scripts/`) · `trash/2026-12-24/sj-lab-estate-web/src/components/ComplexAsk.js` 에, 시험 결과(규칙 42 · 규칙 + 모델 44 / 처음 보는 질문 50개, 모델은 메모리 약 2GB 더 씀)는 `history/history_v4.198.md` ~ `v4.203.md` 에 있다. 다시 만들 일이 생기면 그것부터 볼 것.

**fast-api-ai 라우트 추가**
- `routes/<도메인>/`에 `APIRouter`를 만들고 `main.py`에서 `include_router()`로 등록해야 노출됩니다(그 저장소 `add-route` 스킬). 게이트웨이 경로는 `/fast-api-ai/...`.

## 배포 경로 (운영)

```
git push → Jenkins(빌드 → 이미지 push: sj-lab-registry.kr.ncr.ntruss.com)
        → sj-lab-k8s-manifests 의 <서비스>/values.yaml 의 image.tag 를 자동 커밋
        → ArgoCD 가 동기화(selfHeal·prune) → 쿠버네티스 롤아웃
```

- **`image.tag`는 Jenkins가 관리하는 값**입니다. 요청 없이 임의로 낮추거나 되돌리지 마세요.
- **새 서비스는 차트·Jenkins 잡·ArgoCD Application 세 가지가 모두 있어야 배포됩니다.** 차트만 넣고 ArgoCD에 등록하지 않으면 `image.tag`만 올라가고 클러스터에는 아무 일도 일어나지 않습니다. 파이프라인 원본은 `docs/jenkins/<서비스>-pipeline.groovy`, ArgoCD Application 정의는 `docs/argocd/<서비스>-application.yaml`입니다.
- 매니페스트 단계는 clone → sed → push 구조라 **여러 저장소를 동시에 push하면 한 잡이 `cannot lock ref`로 실패**할 수 있습니다(2026-09-16 실제 발생). 실패하면 이미지는 레지스트리에 올라가 있고 태그 커밋만 빠진 상태이므로, 해당 잡을 재실행하면 됩니다.
- 롤아웃 중에는 게이트웨이가 잠시 **503**을 반환합니다(옛 파드 종료 ~ 새 파드의 Eureka 등록 사이). 배포 직후 503은 몇 초 뒤 다시 확인해 보세요.
- 차트를 고쳤다면 해당 차트 디렉터리에서 `helm lint`와 `helm template`을 돌려 렌더링을 확인합니다. 로컬 저장소가 Jenkins 자동 커밋보다 뒤처져 있을 수 있으니 **수정 전 `git pull`** 하세요.

**정적 프론트(허브·지도·API 활용 페이지·부동산)는 이 경로가 아닙니다** — 이미지·ArgoCD를 거치지 않고 Jenkins가 웹서버 노드의 디렉터리에 **파일을 그대로 복사**합니다. 허브는 `/home/kuber-volume/sj-lab-webserver/html`, 나머지는 그 **하위 폴더**(`html/map`·`html/openapi`·`html/estate`)라 **허브 배포가 상위 디렉터리를 비우면 하위 사이트가 함께 지워집니다**(반복 발생). 그래서 허브 잡의 동기화에서 그 폴더들을 **제외 목록에 넣어 둡니다 — 하위 사이트를 추가하면 그 목록도 함께 고칠 것**. nginx SPA 폴백 때문에 그때 `/map/`은 404가 아니라 **허브 화면을 200으로** 돌려주므로 증상이 헷갈립니다. 원인·안전한 배포 스테이지·확인/복구 방법은 `docs/deploy-static-sites.md`, 상태 확인은 `scripts/check-prod-sites.ps1`.

## 총괄 세션에서 다른 저장소를 다룰 때

- `.claude/settings.local.json`의 `permissions.additionalDirectories`에 이 저장소를 제외한 15개 저장소(백엔드·게이트웨이·디스커버리·scheduler·fast-api-ai·authserver·openapi·estate·프론트 등)가 등록되어 있어, 이 세션에서 바로 읽고 수정할 수 있습니다(로컬 전용 설정). 폴더 신뢰 등록 위치는 `docs/dev-environment.md` 참고.
- 다른 저장소의 `CLAUDE.md`는 이 세션에 자동으로 로드되지 않습니다. 그 저장소 파일을 **수정하기 전에 해당 저장소의 `CLAUDE.md`(프론트는 `docs/*.md`까지)를 Read로 먼저 읽을 것.**
- 저장소마다 git이 따로입니다. 상태 확인·커밋은 `git -C <경로> ...`로 저장소별로 하고, 한 작업이 여러 저장소에 걸치면 저장소마다 커밋합니다.
- 다른 저장소의 훅·에이전트는 이 세션에서 동작하지 않으므로 직접 지켜야 합니다.
  - `sj-lab-discoveryServer`: `target/`가 git에 추적되지만 편집 금지(그 저장소 훅이 막던 규칙). 설정은 `src/main/resources/`만 수정.
  - `sj-lab-scheduler`: 커밋 전 staged diff에 `password`/`secret`/`api_key`/`service_key` 등이 **새로 추가**됐는지 확인(그 저장소 `check-secrets.sh` 훅 규칙). 기존에 커밋된 키는 사용자와 상의 없이 로테이션·이전하지 않음. 로컬에서 띄우면 cron 배치가 실제 DB에 적재하므로 검증용 기동은 사용자 확인 후에.
  - `sj-lab-k8s-manifests`: 차트 수정 전 `git pull`(Jenkins 자동 커밋이 계속 쌓임), 수정 후 `helm lint <차트>`·`helm template <차트>` 확인. `image.tag`는 Jenkins 관리 값이므로 임의 변경 금지. 네임스페이스·리소스 제한 등은 같은 차트의 기존 패턴을 따를 것.
  - `sj-qfieldsync`: QFieldCloud 메타 DB(`QFC_DB`)는 읽기 위주, 적재 대상은 PostGIS `qfield` 스키마로 서로 다른 두 DB를 다룹니다. 문법 확인은 `python -m py_compile qfield_data_sync.py`. **로컬에서 워커를 돌리면 실제 DB에 적재되므로 사용자 확인 후에** 실행할 것.
  - `infra-manage-app`: 업스트림 QField 포크라 **커스텀 변경은 최소 지점에 집중**하고 업스트림 구조를 유지할 것. 기본 브랜치가 `master`(다른 저장소는 `main`)이고, CMake+vcpkg 전체 빌드는 수 시간이 걸리므로 빌드 전에 기존 빌드 디렉터리와 대상 플랫폼을 확인할 것.
  - `sj-lab-hub`: 기능 카드는 `src/App.js` 최상단 `features` 배열 하나가 단일 소스이고, 로컬에서 다른 포트로 띄우는 사이트는 같은 파일의 `LOCAL_FEATURE_PORTS` 에도 넣어야 카드가 이동한다. 스타일은 파일 하단의 인라인 `xxxStyle` 객체 컨벤션을 유지하고, 검증은 `npm start`(3000) 또는 `npm run build`로 할 것.
  - `sj-lab-estate`: 조회 전용이다 — 쓰기를 넣지 말 것(적재는 scheduler). 접속 정보는 환경변수로만 받고(`ESTATE_DB_*`), 응답 키·오류 형태를 바꾸면 화면이 깨진다. 기간을 식으로 비교하지 말 것(인덱스 미사용).
  - `sj-lab-estate-web`: 활용 페이지(`sj-lab-openapi-web`)와 같은 구성이므로 CSS 파일·차트 라이브러리를 새로 들이지 말 것(인라인 스타일 + SVG). 금액은 만원 단위, 전세는 `monthly_rent = 0` 으로 구분한다. 검증은 `npm start`(4200) 또는 `npm run build`.
  - `fast-api-ai`: `.py` 수정 후 `python -m py_compile <파일>`로 문법 확인(그 저장소 훅 규칙). `core/config.py`의 `INSTANCE_IP` 고정(127.0.0.1)은 의도된 것이므로 되돌리지 않음.
  - `sj-lab-authserver`: 2026-09-22 신설. `AUTH_JWT_SECRET`은 반드시 환경변수로만 주입(저장소 public). 지금은 로그인·토큰 발급만 구현돼 있고 다른 서비스 API에 토큰 검증을 강제하지 않는다 — 강제 적용 범위를 넓히기 전에 사용자에게 먼저 확인할 것(그 저장소 `CLAUDE.md`의 "현재 범위와 남은 작업" 참고).
  - 각 저장소의 리뷰 체크리스트는 `<저장소>/.claude/agents/reviewer.md`에 있습니다. 이 세션의 `reviewer` 에이전트는 `mapservice-rest` 전용이므로, 다른 저장소 변경은 그 체크리스트 파일을 읽고 확인합니다.
- `sj-lab-mapservice`와 `mapservice-rest`는 public 저장소입니다. DB 호스트·비밀번호·토큰을 문서나 코드에 적지 않습니다.

