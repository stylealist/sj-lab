# 빌라 · 다가구 실거래 조회 · 지도 통합 탭 · 전용 핀 연동

- 날짜: 2026-12-22

## 1. 뭐 했는지

연립·다세대(빌라, `rh`)와 단독·다가구(`sh`) 실거래 데이터를 부동산 조회 서버(`sj-lab-estate`)와 지도 화면(`sj-lab-estate-web`)의 **`빌라 · 다가구`** 단일 통합 탭(`villa`)으로 연동했습니다. 지도에는 빌라 개별 핀(에메랄드 박공지붕)과 단독·다가구 법정동 대표 핀(앰버 굴뚝 주택)을 함께 띄우고, 법정동 행정구역 바운더리(논현동·삼성동 등)는 노출되지 않도록 처리했습니다.

```
진행해줘
1. 빌라, 단독 다가구가 한탭에 나오게해줘 2. 단독 다가구에서는 핀이 안나와 나오게 해줘 3. 단독 다가구에서 논현동, 삼성동 바운더리는 나오지않도록 해줘
커밋푸시해줘
```

## 2. 본 파일 / 바뀐 파일

- `sj-lab-estate` `src/main/java/com/sjlab/estate/controller/EstateController.java` · `src/main/java/com/sjlab/estate/mapper/EstateMapper.java` · `src/main/java/com/sjlab/estate/service/EstateService.java` · `src/main/java/com/sjlab/estate/service/MemberService.java` · `src/main/resources/mapper/EstateMapper.xml`
- `sj-lab-estate-web` `src/api.js` · `src/App.js` · `src/components/EstateMap.js` · `src/components/MapSidePanel.js` · `src/components/ComplexSearch.js` · `src/components/TradeTable.js` · `src/components/About.js`
- `sj-lab` `history/history_v4.166.md` (새 파일) · `history/web/index.html` · `history/web/artifact.html`
- 연관 API: `GET /estate/status` · `GET /estate/{villa|rh|sh}/meta` · `GET /estate/{villa|rh|sh}/regions` · `GET /estate/{villa|rh|sh}/map/complexes` · `GET /estate/{villa|rh|sh}/complexes/search` · `GET /estate/{villa|rh|sh}/complexes/{aptSeq}` · `GET /estate/{villa|rh|sh}/complexes/{aptSeq}/boundary` · `GET /estate/{villa|rh|sh}/complexes/{aptSeq}/nearby`
- 연관 표: `estate.rh_trade` · `estate.rh_rent` · `estate.rh_complex` · `estate.sh_trade` · `estate.sh_rent` · `estate.v_rh_trade_monthly` · `estate.v_rh_rent_monthly` · `estate.v_sh_trade_monthly` · `estate.v_sh_rent_monthly` · `public.g_emd` · `public.g_sgg`

## 3. 구현한 내용

- ✓ `EstateMapper`의 `boolean offi` 분기를 `String type` (`apt` · `offi` · `villa` · `rh` · `sh`) 기반으로 일반화하고 공용 SQL 조각(`tradeTable` · `rentTable` · `tradeMonthlyView` · `rentMonthlyView` · `areaCol` · `rhTradeFrom` · `rhRentFrom` · `shTradeFrom` · `shRentFrom`)을 정리했습니다.
- ✓ 상단 매물 종류를 **`아파트` · `오피스텔` · `빌라 · 다가구`** 3개 탭으로 통합하고, `빌라 · 다가구` 좌측 패널 상단에 **`[ 전체 | 빌라 · 연립 | 단독 · 다가구 ]`** 세부 필터 칩을 추가했습니다.
- ✓ 연립·다세대(빌라)는 `estate.rh_complex` 기반 256,628건 좌표 핀과 필지 경계, 전국 266,852건 메모리 검색 색인, 단지 상세·평형별 시세·주변시설·회원 관심/메모/임장 기능을 모두 연동했습니다.
- ✓ 원천 공공 API에 건물명과 세부 지번이 마스킹된 단독·다가구(`sh`)는 `public.g_emd` 중심점(`ST_PointOnSurface`) 기반 법정동 대표 핀(`{sgg_cd}-S{emd_cd}`)을 제공해 클릭 시 해당 동의 10평대별 시세·월별 추세·실거래 목록·주변시설을 볼 수 있게 했습니다.
- ✓ `EstateMap.js`에 빌라 전용 에메랄드 박공지붕 핀(`villaGlyph`, `#059669`)과 단독·다가구 전용 앰버 굴뚝 주택 핀(`houseGlyph`, `#d97706`, `declutterMode: "none"`)을 추가해 아파트(파랑)·오피스텔(보라)과 한눈에 구분되도록 했습니다.
- ✓ 모든 매물 종류에서 시도·시군구·읍면동 행정구역 경계 폴리곤 레이어를 숨김(`setVisible(false)`)으로 유지하고, 단독·다가구 핀(`-S...`) 클릭 시 `/boundary`가 `available: false`를 반환하도록 해 논현동·삼성동 같은 법정동 바운더리가 지도에 노출되지 않도록 했습니다.

## 4. 건드리지 않은 것

- 기존 아파트(`apt`)와 오피스텔(`offi`)의 API 응답 계약, 핀 아이콘, 필지 경계 동작은 그대로 유지했습니다.
- `sj-lab-estate-web`에 다른 작업으로 수정 중이던 `public/index.html` · `webpack.config.js`와 `sj-lab`의 미추적 파일(`db/admin/`, `db/api/openapi_account_policy.sql`, `trash/2026-12-17/`)은 커밋 대상에서 제외했습니다.

## 5. 예외 처리

- 통합 `villa` 탭에서 빌라 핀(`-R`)과 단독·다가구 핀(`-S`)을 동시에 조회할 때 단독·다가구 핀이 빌라 300개 상한에 밀려 누락되지 않도록 각각 조회해 `FeatureCollection`을 합쳤습니다.
- 단독·다가구(`sh_trade`)에는 층(`floor`) 정보가 없으므로 `TradeTable.js`에서 빈 값 대신 `-`로 표기하고, 연면적(`total_floor_ar`)을 `exclu_use_ar` 별칭으로 맞춰 기존 차트·표 계약을 유지했습니다.

## 6. 확인한 것

- `sj-lab-estate` JDK 17 빌드 및 단위 테스트(`mvnw.cmd clean test package`): 50/50 통과, 실패 0건.
- `sj-lab-estate-web` 프로덕션 번들 빌드(`npm run build`): 오류 0건 (`bundle.js` 967 KiB).
- 로컬 `sj-lab-estate`(`localhost:8120/estate`) 실측 검증:
  - `/estate/status`: `apt` · `offi` · `villa` 3종 `available: true` (`29ms`)
  - `/estate/villa/meta`: 매매 3,861,310건 · 전월세 8,984,310건 (`200601~202612`)
  - `/estate/villa/map/complexes` (강남권 14×10km): 총 111개 핀(단독·다가구 28개 + 빌라 83개) 합산 반환
  - `/estate/sh/map/complexes`: 단독·다가구 28개 핀 반환 (`940ms`)
  - `/estate/villa/complexes/11680-S11680101` (`역삼동 단독·다가구`): 758건 / 42개 평형대 (`264ms`), `/boundary` → `available: false` (`4ms`)
  - `/estate/villa/complexes/search?q=논현동`: 10건(단독·다가구 2건 + 빌라 8건, `124ms`)
