# 오피스텔 단지 좌표 · 필지 경계 수집 추가

- 날짜: 2026-12-18

## 1. 뭐 했는지

오피스텔 매매 · 전월세 실거래 표에서 고유 오피스텔 단지를 모아 `estate.offi_complex` 마스터 표에 동기화하고, 좌표(EPSG:3857)와 19자리 PNU, 연속지적도 필지 경계 폴리곤을 수집하는 스케줄러 기능을 추가하고 전국 20,054건 적재를 완료했습니다.

```
estate.offi_complex 적재 이어서 진행해줘
```

## 2. 본 파일 / 바뀐 파일

- `sj-lab-scheduler` `src/main/resources/application.yml` · `src/main/java/com/example/scheduler/mapper/ApisDataMapper.java` · `src/main/resources/mapper/ApisDataApi.xml` · `src/main/java/com/example/scheduler/service/EstateGeocodeService.java` · `src/main/java/com/example/scheduler/controller/EstateGeocodeController.java`
- `sj-lab` `db/README.md` · `db/estate/estate_offi_complex.sql` · `scripts/estate-offi-geocode.ps1` · `history/history_v4.157.md` (새 파일) · `history/web/artifact.html` · `history/web/index.html`
- 연관 API: `GET /scheduler/estate/offi/complex/sync` · `GET /scheduler/estate/offi/complex/geocode` · `GET /scheduler/estate/offi/complex/boundary` · `GET /scheduler/estate/offi/complex/stats`
- 연관 표: `estate.offi_complex` · `estate.offi_trade` · `estate.offi_rent` · `public.g_sgg` · `public.g_sido`

## 3. 구현한 내용

- ✓ `estate.offi_complex` 동기화 쿼리를 추가해 매매 · 전월세 표의 고유 오피스텔 20,054건을 `{sgg_cd}-O{md5_13}` 20자리 키로 적재하고 재동기화 시 기존 좌표를 유지하도록 했습니다.
- ✓ 3단계 좌표 해석을 구현했습니다. 1순위로 VWorld 지번 지오코더에서 좌표와 19자리 PNU를 함께 받고, 누락 건은 2순위 Kakao 지번 주소 검색과 3순위 Kakao 키워드 검색(시군구 · 법정동 일치 검증)으로 보완합니다.
- ✓ 확보한 19자리 PNU로 VWorld 연속지적도(`LP_PA_CBND_BUBUN`) 필지 경계 폴리곤을 EPSG:3857 MultiPolygon으로 저장하는 배치 엔드포인트를 추가했습니다.
- ✓ `scripts/estate-offi-geocode.ps1` 드라이버로 전국 20,054건 동기화, 좌표 19,997건(99.72%), 필지 경계 19,947건(99.47%) 적재를 완료했습니다.
- ✓ `db/README.md`에 `estate_offi_complex.sql` 실행 및 적재 완료 수치를 기록했습니다.

## 4. 건드리지 않은 것

- 기존 아파트 단지 마스터(`estate.apt_complex`)와 아파트 지오코딩 · 경계 로직은 그대로 두었습니다.
- `sj-lab-estate` 조회 API와 부동산 지도 화면 연동은 다음 단계로 남겨 두었습니다.
- 작업용 임시 폴더(`trash/2026-12-17/`)와 다른 작업의 이력 파일은 건드리지 않았습니다.

## 5. 예외 처리

- API 키(`VWORLD_API_KEY`, `KAKAO_REST_API_KEY`)가 없으면 외부 호출 없이 `configured: false` 안내만 돌려줍니다.
- HTTP 429나 일일 한도 초과 응답이 오면 해당 단지를 건너뛰지 않고 즉시 중단 신호(`quotaExceeded: true`)를 보내며, 드라이버가 대기 후 같은 위치에서 재개합니다.
- 좌표 조회가 실패하면 `FAILED` 상태로 남기고 최대 3회까지 재시도하며, PNU가 없는 50건은 `NO_PNU`로 표시해 무한 재시도를 막습니다.
- 일시적 DB 응답 지연으로 배치가 중단되어도 상태가 DB에 남아 있어 재실행 시 미처리 건부터 이어집니다.

## 6. 확인한 것

- `sj-lab-scheduler` JDK 17 빌드(`mvnw.cmd clean package -DskipTests`)가 오류 없이 통과했습니다.
- 전국 20,054건 동기화 후 좌표 19,997건(99.72%, VWorld 19,947건 · Kakao 키워드 45건 · Kakao 주소 5건), 대기 0건, 실패 57건(0.28%, 재개발 · 폐지 지번)을 DB에서 확인했습니다.
- 좌표 범위는 경도 126.24767 ~ 129.51844, 위도 33.21456 ~ 38.25333이며 국내 영역 이탈 이상치는 0건입니다.
- 필지 경계는 PNU 보유 19,947건 전량(100.00%, 전체 대비 99.47%) 확보했습니다. `ST_IsValid` 19,947/19,947, `EPSG:3857` 19,947/19,947, 좌표 핀과 필지 100m 이내 일치 19,947/19,947입니다.
- 필지 면적 중앙값은 452.6㎡, 평균은 1,218.1㎡이며 `estate.offi_complex` 표와 인덱스 전체 용량은 18 MB입니다.
