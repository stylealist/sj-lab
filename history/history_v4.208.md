# 단지 기본 정보(K-apt) 작업 취소 · 광주 전남 새 코드 확인

- 날짜: 2026-12-29

## 1. 뭐 했는지

K-apt 를 올리고 전국 수집을 내 PC 에서 이어 받다가, 사용자가 이 기능을 진행하지 않기로 해 다섯 저장소의 코드를 되돌렸습니다. 수집을 바로 멈췄고, 새로 생긴 파일은 `trash/2026-12-29/` 에 옮겼습니다. DB 에 남은 표는 지우는 스크립트만 만들고 실행은 담당자에게 맡깁니다. 수집 중에 광주 · 전남 실거래가 0건이던 진짜 까닭(원천이 새 코드 `12xxx` 를 씀)을 찾아 문서를 바로잡았습니다.

```
진행해줘
```

```
5분마다 진행상황 알려줘
```

```
너가 말한대로 해줘
```

```
광주 전남 실거래 추천 목록에 넣어줘
```

```
해당 기능 진행하지않을래 롤백하고 데이터 삭제해줘
```

## 2. 본 파일 / 바뀐 파일

- 본 파일: `estate.apt_kapt` 표(MCP 조회) · 공공데이터포털 K-apt 와 실거래 응답 · 수집기 로그 · `sj-lab-scheduler` `CustomizedResponseEntityExceptionHandler.java` · `ApisDataSchedulerController.java`
- `sj-lab-scheduler` K-apt 파일 7개 삭제(되돌림) · `CLAUDE.md` · `README.md` · `application.yml`
- `sj-lab-estate` `EstateService.java` · `EstateMapper.java` · `EstateMapper.xml` · `CLAUDE.md` · `README.md`
- `sj-lab-estate-web` `KaptInfo.js` 삭제(되돌림) · `ComplexDetail.js` · `ComplexCompare.js` · `CLAUDE.md` · `README.md`
- `sj-lab-admin` `AdminService.java` · `AdminMapper.java` · `AdminMapper.xml` · `DataBrowseCatalog.java` · `TourMasker.java` · `DataBrowseCatalogTest.java` · `CLAUDE.md` · `README.md`
- `sj-lab-openapi` `api-catalog.json`
- `sj-lab` `db/estate/estate_apt_kapt_drop.sql`(새 파일) · `db/estate/estate_apt_kapt.sql`(trash 로 옮김) · `db/README.md` · `docs/system-architecture.md` · `docs/estate-map-plan.md` · `README.md` · `trash/2026-12-29/`(새 폴더) · `history/history_v4.208.md`(새 파일) · `history/web/artifact.html` · `history/web/index.html`
- 연관 API: `GET /estate/apt/complexes/{aptSeq}` 응답에서 `kapt` · `kapt_ready` 가 빠집니다. scheduler `/scheduler/estate/kapt/*` 가 없어집니다.

## 3. 구현한 내용

- ✓ 여섯 저장소의 K-apt 저장분을 원격에 올렸습니다(오전). 이미지가 있는 저장소는 90초씩 간격을 두고 올렸습니다.
- ✓ 전국 수집을 내 PC 에서 "기본 500곳 → 맞추기 → 상세 500곳" 바퀴로 돌렸습니다. 멈출 때까지 기본 정보 1,728곳 · 상세 정보 801곳을 받았고 목록 22,442곳 가운데 14,318곳(63%)을 실거래 단지에 맞췄습니다.
- ✓ 포털 04 오류 때 기다리는 시간을 1 · 2 · 4초로 줄여 봤다가 12분 만에 되돌렸습니다. 1분에 실패가 2곳에서 8곳으로 늘고 받은 곳이 10곳에서 4곳으로 줄었습니다.
- ✓ 기본 정보 묶음이 한 번 500 오류로 끊겼습니다. 공통 오류 처리기가 예외를 로그 없이 500 으로 바꿔 원인은 남지 않았고, 다시 일어나지 않았습니다.
- ✓ 사용자 결정으로 scheduler · 임장 노트 서버 · 임장 노트 화면 · 관리자 서버 · 공개 API 다섯 곳을 `git revert` 로 되돌렸습니다. 다섯 곳 모두 K-apt 이전 판과 차이가 0 입니다.
- ✓ K-apt 로 새로 생긴 파일 9개를 `trash/2026-12-29/` 아래 원래 경로 그대로 옮겼습니다. scheduler 의 마지막 판(저장 실패를 단지 하나만 실패로 적고 넘어가는 수정 포함)도 그 안에 있습니다.
- ✓ 표를 지우는 `db/estate/estate_apt_kapt_drop.sql` 을 만들었습니다. 지우기 전 건수 확인, 지우기, 지운 뒤 확인 순서입니다.
- ✓ 광주 · 전남 실거래가 0건인 까닭을 찾았습니다. 원천이 지난 거래까지 새 코드 `12xxx`("전남광주통합특별시")로 바꿨고, 우리 수집기는 옛 코드 `29` · `46` 으로 묻습니다. 문서의 "포털에 문의할 사안" 을 바로잡았고 추천 목록에 B5 로 넣었습니다.

## 4. 건드리지 않은 것

- 표 `estate.apt_kapt` 는 지우지 않았습니다. 에이전트는 DB 를 바꾸지 않는 규칙이라 스크립트만 만들었습니다.
- 광주 · 전남 실거래를 새 코드로 받는 일은 하지 않았습니다. 수집기 · 지난 거래 · 화면 지역 선택 · 지도 경계를 함께 고쳐야 하는 따로 할 일입니다.
- 작업 기록 v4.206 · v4.207 과 발행 페이지의 그 두 칸은 그대로 두었습니다. 지난 일의 기록입니다.
- 내 PC 에 띄워 둔 임장 노트 서버는 아직 K-apt 판입니다. 표가 있는 동안은 그대로 돌고, 다시 띄우면 되돌린 판이 됩니다.
- 되돌린 저장분은 아직 올리지 않았습니다.

## 5. 예외 처리

- 되돌린 판이 배포되기 전에 표를 먼저 지워도 됩니다. K-apt 판의 서버들은 표가 없으면 그 칸만 끄도록 만들어져 있습니다.
- 표를 지우기 전에 되돌린 판이 먼저 배포돼도 됩니다. 이제 어느 서비스도 그 표를 읽지 않습니다.
- 운영 scheduler 는 주 키가 K-apt 에서 코드 30이라 한 번도 수집하지 못했습니다. 운영 DB 의 그 표는 모두 내 PC 수집기가 넣은 것입니다.

## 6. 확인한 것

- ✓ 내 PC 수집기(8140)가 멈춘 것을 확인했습니다. 드라이버와 감시도 모두 멈췄습니다.
- ✓ scheduler 빌드와 시험, 임장 노트 서버 · 관리자 서버 · 공개 API 시험, 임장 노트 화면 빌드가 모두 통과했습니다. 세 서버의 jar 묶기는 내 PC 에서 그 jar 가 떠 있어 잠겨 실패했고, 컴파일과 시험은 따로 통과했습니다.
- ✓ 공개 API 카탈로그가 정상으로 읽히고, `check-feature-sync.py` · `check-layer-sync.py` 가 통과했습니다.
- ✓ 실거래 API 에 광주 북구 · 목포시를 새 코드와 옛 코드로 물어 새 코드에서만 자료가 나오는 것을 2020-01 ~ 2026-12 여섯 달에서 확인했습니다.

## 접속 URL

| 이름 | 주소 |
|---|---|
| 작업 로그 발행 페이지 | https://claude.ai/artifact/HhEYu2UmxSko5h8uef7hB9 |
| 임장 노트(로컬) | http://localhost:4200 |
