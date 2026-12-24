# 새 지도 · 주변시설 레이어(`map.*`) 추가 체크리스트

**새 `map.*` 레이어를 추가할 때는 임장노트(`sj-lab-estate` / `sj-lab-estate-web`)만 고치고 끝내지 않는다.**
같은 작업에서 **공개 API(`mapservice-rest` + `sj-lab-openapi`)**와 **관리자 페이지(`sj-lab-admin`)**까지 한 번에 연결하고, 마지막에 `python scripts/check-layer-sync.py`로 누락이 없는지 반드시 확인한다.

> **왜 필요한가 (2026-12-24)**: 학교 · 도시공원 · 도서관 · 전통시장 · 대형마트 레이어를 임장노트에 차례로 추가하는 동안, `mapservice-rest` WFS와 `sj-lab-openapi` 카탈로그에는 초기 6종만 남고 `sj-lab-admin` 배치·데이터 관리에서 새 표가 빠지는 누락이 반복됐다.

---

## 1. 작업 체크리스트 (7단계)

### ① DB 스크립트 (`sj-lab`)
- `db/map/map_<kind>.sql` 작성 (`geom geometry(Point, 3857)`, GiST 인덱스, `GRANT SELECT ON map.<kind> TO openapi_svc;`).
- DDL 실행은 에이전트가 직접 하지 않고 사용자(DB 담당자)에게 요청한다.

### ② 데이터 수집 (`sj-lab-scheduler`)
- DTO · Controller(`GET /scheduler/apis/<kind>/list` + `@Scheduled` cron 비중복 확인) · Service · Mapper · `ApisDataApi.xml` UPSERT 추가.
- DDL 실행 후 수집 API로 초기 데이터 적재 및 `geom` 확보율 확인.

### ③ 지도 WFS GeoJSON API (`mapservice-rest`)
- `WfsController.java`: `GET /<kind>-info?bbox=&limit=` 엔드포인트 추가.
- `WfsService.java` / `WfsServiceImpl.java`: `bbox` 없을 때 `KOREA_BBOX` 기본 범위로 안전 조회.
- `WfsMapper.java` / `src/main/resources/mapper/wfs-geojson.xml`: `*ByBbox` 격자 샘플링(`row_number`) + `GeoJSON FeatureCollection` 쿼리 추가.

### ④ 공개 API 카탈로그 (`sj-lab-openapi`)
- **데이터가 실제로 적재된 레이어**라면 `src/main/resources/catalog/api-catalog.json`의 `public-data` 그룹에 항목 추가:
  - `path`: `/v1/<kind-kebab>`, `upstream`: `/map/<kind>-info`, `method`: `GET`
  - `bbox`(required: `true`), `limit`(required: `false`)
  - `version` · `updatedAt` 갱신, `estate-complex-nearby` 설명 문구도 필요 시 갱신.
- 데이터가 아직 0건(예: API 미승인)인 표는 카탈로그에 먼저 열지 말고, `scripts/check-layer-sync.py`의 `UNPOPULATED_PUBLIC_API_ALLOWLIST`에 사유와 함께 남겨 둔다.
- 활용 페이지(`sj-lab-openapi-web`)는 `/open-api/catalog`를 읽어 자동 반영되므로 별도 수정 불필요.
- 상세 기준: `docs/openapi-expose-checklist.md`.

### ⑤ 임장노트 백엔드 · 프론트 (`sj-lab-estate`, `sj-lab-estate-web`)
- `sj-lab-estate`:
  - `EstateService.java`: `NEARBY_LABELS`, `FACILITY_KINDS`, `OPTIONAL_KIND_TABLES` 추가.
  - `EstateMapper.xml`: `existsKindRow`, `selectFacilityPins`, `selectNearbyFacilities`, `selectNearestFacilities` 분기 추가.
- `sj-lab-estate-web`:
  - `src/assets/facility-icons/<kind>.png` (32×32 RGBA) 추가.
  - `src/components/FacilityLayers.js`: `FACILITY_KINDS`에 `{ id, label, img, group, needsServer: true }` 추가.

### ⑥ 관리자 페이지 (`sj-lab-admin`)
- `AdminService.java`: `MAP_TABLES`에 `new MapTableSpec("<kind>", "map.<kind>", "<한글명>", "<출처>")` 추가 → **수집 현황(`/admin/batches`)** 자동 노출.
- `AdminMapper.xml`: `selectMapTableStats`에 `<when test="kind == '<kind>'">` 분기 추가.
- `DataBrowseCatalog.java`: `build()`에 `map("map.<kind>", ...)` 항목 추가 → **데이터 관리(`/admin/data/tables`, `/rows`)** 자동 노출.
- `TourMasker.java`: `HIDE_IN_DATA` 배열에 새 표의 이름·주소·전화·좌표 컬럼명이 빠져 있지 않은지 확인하고 추가(누락 시 둘러보기 모드에 원본 노출).
- `DataBrowseCatalogTest.java` · `TourMaskerTest.java` 단위 테스트 추가.
- 관리자 프론트(`sj-lab-admin-web`)는 `/admin/batches` · `/admin/data/tables`를 읽어 자동 반영되므로 별도 수정 불필요.

### ⑦ 검증 · 문서 갱신 (`sj-lab`)
1. 자동 동기화 점검 실행:
   ```powershell
   python C:\developer\workspace\sj-lab\scripts\check-layer-sync.py
   ```
   모든 저장소에서 `OK`가 나와야 작업 완료로 본다.
   이어서 `python C:\developer\workspace\sj-lab\scripts\check-feature-sync.py` 도 통과해야 한다
   (원천 GET 주소 · 표 생성 스크립트의 표가 공개 API · 관리자에 들어갔거나 제외 까닭이 있는지, `docs/feature-sync-checklist.md`).
2. 각 서비스 테스트 실행:
   - `mapservice-rest`: `mvnw.cmd test`
   - `sj-lab-openapi`: `mvnw.cmd test`
   - `sj-lab-admin`: `mvnw.cmd test`
   - `sj-lab-estate`: `mvnw.cmd test`
   - `sj-lab-estate-web`: `npm run build`
3. `docs/system-architecture.md` API 계약 표 및 레이어 개수 갱신.
4. `history/history_v*.md` 작성.
