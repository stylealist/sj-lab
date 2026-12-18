# 오피스텔 실거래 조회 · 지도 연동 · 전용 핀 아이콘 추가

- 날짜: 2026-12-18

## 1. 뭐 했는지

부동산 서비스(`sj-lab-estate`)의 모든 조회 · 통계 · 지도 · 검색 · 회원 기능에 오피스텔(`offi`) 매물 유형을 연동하고, 부동산 지도 화면(`sj-lab-estate-web`)에서 오피스텔 탭을 활성화했습니다. 지도에서 아파트와 오피스텔이 한눈에 구분되도록 오피스텔 전용 핀 아이콘(둥근 사각형 배지 · 고층 타워 아이콘 · 보라색 계열)도 추가했습니다.

```
진행해줘
오피스텔은 핀 아이콘이 다르게 나올수있어?
```

## 2. 본 파일 / 바뀐 파일

- `sj-lab-estate` `src/main/java/com/sjlab/estate/controller/EstateController.java` · `src/main/java/com/sjlab/estate/service/EstateService.java` · `src/main/java/com/sjlab/estate/service/MemberService.java` · `src/main/java/com/sjlab/estate/mapper/EstateMapper.java` · `src/main/resources/mapper/EstateMapper.xml`
- `sj-lab-estate-web` `src/api.js` · `src/App.js` · `src/components/ComplexSearch.js` · `src/components/EstateMap.js`
- `sj-lab` `history/history_v4.158.md` (새 파일) · `history/web/index.html` · `history/web/artifact.html`
- 연관 API: `GET /estate/offi/meta` · `GET /estate/offi/regions` · `GET /estate/offi/regions/emd` · `GET /estate/offi/trade/monthly` · `GET /estate/offi/rent/monthly` · `GET /estate/offi/trade` · `GET /estate/offi/trade/ranking` · `GET /estate/offi/map/regions` · `GET /estate/offi/map/complexes` · `GET /estate/offi/complexes/search` · `GET /estate/offi/complexes` · `GET /estate/offi/complexes/{aptSeq}` · `/boundary` · `/nearby` · `/monthly` · `/rent/monthly` · `/trades` · `/rent/trades`
- 연관 표: `estate.offi_complex` · `estate.offi_trade` · `estate.offi_rent` · `public.g_emd` · `public.g_sgg` · `public.g_sido`

## 3. 구현한 내용

- ✓ `EstateMapper.java`와 `EstateMapper.xml`의 24개 조회 · 집계 · 지도 · 검색 쿼리에 `offi` 분기를 추가했습니다. `offi_seq`를 `apt_seq`로, `offi_nm`을 `apt_nm`으로, `road_addr`을 `road_nm`으로 맞춰 기존 응답 구조를 그대로 유지했습니다.
- ✓ `EstateService.java`와 `EstateController.java`에서 `offi` 매물 유형을 활성화하고, 메타 · 지역 · 지도 · 핀 · 단지 검색 색인 캐시를 모두 매물 유형별로 분리했습니다. 기동 시 전국 오피스텔 20,054건 검색 색인도 함께 예열합니다.
- ✓ `MemberService.java`의 관심 단지 · 최근 본 단지 · 메모 · 임장 기록 · 임장 계획 · 알림 조회에 `estate.offi_complex` 조인을 추가해 오피스텔 단지도 이름 · 좌표 · 건축년도가 정상 표시되도록 했습니다.
- ✓ `sj-lab-estate-web`에서 오피스텔 유형을 열고(`src/api.js`), 매물 전환 시 선택 단지 · 검색어 상태를 초기화하며 내 목록에서 오피스텔 단지를 고르면 자동으로 매물 유형을 전환하도록 했습니다(`src/App.js`). 검색창 안내 문구와 예시도 오피스텔 기준으로 바꿨습니다(`src/components/ComplexSearch.js`).
- ✓ `src/components/EstateMap.js`에 오피스텔 전용 핀 아이콘(`officetelGlyph`, 둥근 사각형 배지, 보라색 `#7c3aed` / 선택 `#6d28d9`)을 추가해 아파트(원형 배지 · 2동 실루엣 · 파란색 `#2563eb`)와 시각적으로 구분되도록 했습니다.

## 4. 건드리지 않은 것

- 기존 아파트(`apt`) API 응답 구조와 아파트 핀 스타일, 관심 · 메모 · 전월세 · 목표가 알림 · 임장 점수 표시 규칙은 그대로 두었습니다.
- 연립다세대(`rh`)와 단독다가구(`sh`) 매물 유형은 자료 적재 전이므로 비활성 상태로 남겨 두었습니다.
- 작업용 임시 폴더(`trash/2026-12-17/`)와 다른 작업의 이력 파일은 건드리지 않았습니다.

## 5. 예외 처리

- 오피스텔 법정동 집계(`selectRegionStatsEmd`)는 `estate.offi_trade.umd_nm`과 `public.g_emd.emd_nm`이 공백 포함 동명으로 다를 때 `split_part(umd_nm, ' ', 1)`로 보조 매칭해 누락을 줄였습니다.
- 오피스텔 단지 상세 조회에서 매매나 전월세 한쪽만 있는 단지도 요약과 면적 목록이 비어 깨지지 않고 나머지 거래 유형을 정상 표시합니다.
- 오피스텔 필지 경계가 없는 50건은 경계 요청 시 빈 응답으로 처리되어 지도 렌더링 오류가 나지 않습니다.

## 6. 확인한 것

- `sj-lab-estate` JDK 17 빌드(`mvnw.cmd clean package -DskipTests`)가 오류 없이 통과했고, 단위 테스트(`mvnw.cmd test`) 50건 중 50건 모두 통과했습니다.
- 로컬 게이트웨이(`localhost:8100`) 경유로 오피스텔 실거래 · 지역 · 지도 · 핀 · 검색 · 상세 · 경계 · 주변시설 등 19개 API와 아파트 회귀 호출을 확인했고 모두 정상 응답했습니다.
- `sj-lab-estate-web` 프로덕션 빌드(`npm run build`)가 오류 0건으로 통과했습니다.
