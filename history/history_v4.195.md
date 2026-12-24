# 공개 API · 관리자 페이지 누락 레이어 추가 및 레이어 동기화 자동 검증 규칙 도입

- 날짜: 2026-12-24

## 1. 뭐 했는지

새 지도·주변시설 레이어(`map.*`)를 추가할 때 공개 API(`mapservice-rest` + `sj-lab-openapi`)와 관리자 페이지(`sj-lab-admin`)에 반영이 누락되던 문제를 해결했습니다. 미반영 상태였던 공공데이터 5종(`school` · `park` · `library` · `market` · `mart`)을 공개 API에, 대규모점포(`map.mart`)를 관리자 페이지에 추가하고, 이후 새 레이어 추가 시 누락을 막기 위한 7단계 체크리스트 문서·저장소별 규칙·자동 동기화 검증 스크립트(`scripts/check-layer-sync.py`)를 도입했습니다.

```
레이어가 추가될떄 api, 어드민에는 추가가 되지않는 부분이 있어 추가해주고 이후에도 작업후에 추가가 되도록 해줘
커밋푸시해줘
```

## 2. 본 파일 / 바뀐 파일

- `mapservice-rest` `WfsController.java` · `WfsService.java` · `WfsServiceImpl.java` · `WfsMapper.java` · `wfs-geojson.xml` · `CLAUDE.md` (`5c36368`)
- `sj-lab-openapi` `src/main/resources/catalog/api-catalog.json` · `CLAUDE.md` (`4649b06`)
- `sj-lab-admin` `AdminService.java` · `AdminMapper.xml` · `DataBrowseCatalog.java` · `TourMasker.java` · `DataBrowseCatalogTest.java` · `TourMaskerTest.java` · `CLAUDE.md` (`ccf990d`)
- `sj-lab-estate` `CLAUDE.md` (`9140c68`)
- `sj-lab` `docs/layer-add-checklist.md` (새 파일) · `scripts/check-layer-sync.py` (새 파일) · `CLAUDE.md` · `docs/openapi-expose-checklist.md` · `docs/system-architecture.md` · `history/history_v4.195.md` (새 파일)

## 3. 구현한 내용

- ✓ **공개 API 5종 추가 (`mapservice-rest` + `sj-lab-openapi`)**:
  - `mapservice-rest`에 `/map/school-info`, `/map/park-info`, `/map/library-info`, `/map/market-info`, `/map/mart-info` (`bbox` + `limit` 격자 샘플링 GeoJSON FeatureCollection) 추가.
  - `sj-lab-openapi` `api-catalog.json`을 v1.3(총 29개, 공공데이터 11종)으로 갱신해 `/v1/school`, `/v1/park`, `/v1/library`, `/v1/market`, `/v1/mart` 등록 및 `estate-complex-nearby` 설명 최신화 (`sj-lab-openapi-web` 자동 반영).
- ✓ **관리자 페이지 `map.mart` 추가 (`sj-lab-admin`)**:
  - `AdminService.MAP_TABLES` 및 `AdminMapper.xml`(`selectMapTableStats`)에 `map.mart` 등록 → 수집 현황(`/admin/batches`) 자동 노출.
  - `DataBrowseCatalog.java`에 `map.mart` 등록 → 데이터 관리(`/admin/data/tables`, `/rows`) 조회·검색 지원.
  - `TourMasker.HIDE_IN_DATA`에 `bplc_nm` 추가해 둘러보기 모드에서 점포명 마스킹 보장 및 단위 테스트 추가.
- ✓ **이후 누락 방지 장치 구축 (`sj-lab` + 4개 서비스 저장소)**:
  - 7단계 레이어 추가 체크리스트 `docs/layer-add-checklist.md` 신설.
  - 5개 저장소(`sj-lab-estate`, `sj-lab-estate-web`, `mapservice-rest`, `sj-lab-openapi`, `sj-lab-admin`)의 등록 일치를 교차 검사하는 자동 스크립트 `scripts/check-layer-sync.py` 신설.
  - `sj-lab` · `mapservice-rest` · `sj-lab-openapi` · `sj-lab-admin` · `sj-lab-estate`의 `CLAUDE.md` 및 `docs/system-architecture.md` · `docs/openapi-expose-checklist.md`에 의무 규칙 반영.

## 4. 건드리지 않은 것

- 데이터가 0건인 `map.daycare`(어린이집)는 공개 API 카탈로그에 미리 열지 않고 `check-layer-sync.py` 허용 목록으로만 명시해, 수집 완료 후 공개하도록 두었습니다.
- `sj-lab-openapi-web` · `sj-lab-admin-web` 프론트는 서버 카탈로그/표 목록을 동적으로 렌더링하므로 코드 수정이 필요 없어 건드리지 않았습니다.
- 동시 작업 중인 타 세션 변경분(`sj-lab`의 `README.md` · `history_v4.194.md` · `history/web/*` · `trash/`, `sj-lab-estate`의 `EstateService.java` · `README.md`)은 커밋에 포함하지 않았습니다.

## 5. 예외 처리

- 전국 뷰(`v_*_geojson`)가 없는 신규 WFS 5종을 `bbox` 없이 직접 호출하더라도 `KOREA_BBOX` 기본 범위와 `limit` 상한을 적용해 오류나 과대 응답 없이 동작하도록 처리했습니다.
- 학교(`/map/school-info`)는 폐교 제외, 대규모점포(`/map/mart-info`)는 영업 중(`sals_stts_cd='01'`)만 조회해 임장노트와 조회 기준을 일치시켰습니다.

## 6. 확인한 것

- ✓ `python scripts/check-layer-sync.py` 실행 결과 12개 레이어 5개 저장소 동기화 `PASS` (`daycare`만 미수집 0건 `SKIP*`).
- ✓ 신규 WFS GeoJSON 쿼리 5종 및 관리자 `map.mart` 통계(`2,982건`)·목록 쿼리 실 DB 읽기 전용 조회 통과.
- ✓ `sj-lab-openapi` 테스트(29개 엔드포인트 검증) 통과, `sj-lab-admin` 전체 테스트 통과, `mapservice-rest` 컴파일 통과.
