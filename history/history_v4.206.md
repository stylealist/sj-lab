# 아파트 단지 기본 정보(K-apt) 추가

- 날짜: 2026-12-28

## 1. 뭐 했는지

국토교통부 공동주택관리정보(K-apt)에서 아파트 단지의 세대수 · 동수 · 주차 · 난방 · 시공사를 받아 오는 수집기를 만들고, 받은 값을 임장 노트 단지 상세에 붙였습니다. 실거래 자료에는 몇 세대짜리 단지인지가 없어서 단지 규모를 볼 수 없었습니다. 표 생성과 공공데이터포털 활용신청이 남아 있어 아직 실제 값은 들어오지 않았고, 화면은 값이 없으면 그 칸을 숨깁니다.

```
B1 진행해줘
```

## 2. 본 파일 / 바뀐 파일

- 본 파일: `sj-lab-scheduler` `EstateComplexService.java` · `DataTypeUtil.java` · `application.yml` · `sj-lab-estate` `EstateService.java` · `EstateMapper.xml` · `sj-lab-estate-web` `ComplexDetail.js` · `ComplexCompare.js` · `sj-lab-admin` `AdminService.java` · `DataBrowseCatalog.java` · `TourMasker.java` · 공공데이터포털 서비스 15057332 · 15058453 안내 페이지
- `sj-lab` `db/estate/estate_apt_kapt.sql`(새 파일) · `db/README.md` · `docs/system-architecture.md` · `docs/estate-map-plan.md` · `README.md` · `history/history_v4.206.md`(새 파일) · `history/web/artifact.html` · `history/web/index.html`
- `sj-lab-scheduler` `util/KaptMatcher.java`(새 파일) · `mapper/EstateKaptMapper.java`(새 파일) · `resources/mapper/EstateKaptApi.xml`(새 파일) · `service/EstateKaptService.java`(새 파일) · `controller/EstateKaptController.java`(새 파일) · `test/.../KaptMatcherTest.java`(새 파일) · `test/.../EstateKaptServiceParseTest.java`(새 파일) · `application.yml` · `CLAUDE.md` · `README.md`
- `sj-lab-estate` `EstateService.java` · `EstateMapper.java` · `EstateMapper.xml` · `CLAUDE.md` · `README.md`
- `sj-lab-estate-web` `src/components/KaptInfo.js`(새 파일) · `ComplexDetail.js` · `ComplexCompare.js` · `CLAUDE.md` · `README.md`
- `sj-lab-admin` `AdminService.java` · `AdminMapper.java` · `AdminMapper.xml` · `DataBrowseCatalog.java` · `TourMasker.java` · `DataBrowseCatalogTest.java` · `CLAUDE.md` · `README.md`
- `sj-lab-openapi` `api-catalog.json`(단지 상세 설명)
- 연관 API: 새 수집 API `GET /scheduler/estate/kapt/list` · `/basis` · `/detail` · `/match` · `/stats`, 단지 상세 `GET /estate/{종류}/complexes/{aptSeq}` 에 `kapt` · `kapt_ready` 를 더함

## 3. 구현한 내용

- ✓ 새 표 `estate.apt_kapt` 의 생성 스크립트를 만들었습니다. 단지 코드 · 이름 · 주소, 기본 정보(세대수 · 동수 · 최고층 · 사용승인 · 난방 · 시공사 · 면적별 세대), 상세 정보(주차 · 승강기 · CCTV · 전기차 충전 · 지하철), 원천 응답, 받은 상태, 실거래 단지 키를 담습니다.
- ✓ 수집기는 단지 목록 → 기본 정보 → 상세 정보 → 실거래 단지와 맞추기 순서로 돕니다. 매주 일요일 02:30 에 한 번 돌고, 한 번에 기본 · 상세 3,000건씩 받습니다.
- ✓ 실거래 단지와 맞추는 순서는 지번 → 같은 지번에 여러 단지면 이름 → 도로명과 건물번호 → 같은 동 안의 이름입니다. 어떤 방법으로 맞췄는지 표에 남깁니다.
- ✓ 임장 노트 단지 상세 응답에 `kapt` 가 붙습니다. 실거래 단지 하나에 관리 단지가 둘 이상 붙으면 세대수 · 동수 · 주차를 더하고, 세대당 주차는 서버가 계산합니다.
- ✓ 단지 상세 머리말 주소 줄 끝에 세대수가 나오고, "주변" 탭 맨 위에 "단지 정보" 칸이 생겼습니다. 그 단지는 탭 이름이 "단지 · 주변" 으로 바뀝니다.
- ✓ 나란히 비교 창에 "세대수" 와 "세대당 주차" 줄을 더했습니다. 세대당 주차가 가장 많은 단지를 표시합니다.
- ✓ 관리자 수집 현황에 K-apt 줄을 더해 전체 · 기본 정보 받은 수 · 맞춘 수를 보여 줍니다. 데이터 관리에서도 이 표를 열 수 있고, 둘러보기에서는 단지 이름 · 주소를 가립니다.
- ✓ 공개 API 단지 상세 설명에 `kapt` 가 함께 온다는 것을 적었습니다. 단지 상세는 이미 열려 있어 값은 그대로 실립니다.
- ✓ 단지 상세 탭을 처음 바꿀 때 콘솔에 찍히던 React 경고(밑줄 스타일)를 함께 고쳤습니다.

## 4. 건드리지 않은 것

- 표 생성 스크립트는 실행하지 않았습니다. DB 담당자가 실행합니다.
- 수집기는 로컬에서 돌리지 않았습니다. 로컬에서 돌리면 운영 DB 에 바로 들어갑니다.
- 공공데이터포털 활용신청은 하지 않았습니다. 키 주인만 할 수 있습니다.
- 지도 핀 크기나 세대수 거르개, 비슷한 단지 찾기의 단지 규모 계산은 바꾸지 않았습니다. 값이 들어온 뒤 다음 작업으로 합니다.
- 오피스텔 · 빌라는 K-apt 대상이 아니라 붙이지 않았습니다.

## 5. 예외 처리

- 표가 없거나 권한이 없거나 맞춘 단지가 하나도 없으면 단지 상세는 오류 없이 `kapt_ready:false` · `kapt:null` 로 답하고 화면은 그 칸을 숨깁니다. 60초마다 다시 확인해 수집이 끝나면 재기동 없이 켜집니다.
- 수집기는 표가 없으면 `NO_TABLE`, 이미 돌고 있으면 `BUSY` 로 답합니다.
- 활용신청 전 키(코드 30)나 기한이 지난 키(코드 31)면 예비 키로 넘기고, 둘 다 막히면 멈추고 까닭을 남깁니다. 429 · 서버 오류는 2초 · 8초 · 18초 뒤 다시 묻습니다.
- 첫 응답의 항목 이름을 한 번 로그에 남기고, 한 칸도 못 읽으면 ERROR 로 알립니다. 포털이 영문 항목 이름을 공개하지 않아서입니다.
- 세대당 주차는 주차 대수를 적은 단지의 세대로만 나눕니다. 한 곳만 적었는데 전체 세대로 나누면 낮게 나옵니다.

## 6. 확인한 것

- ✓ 새 주소(`AptListService4` · `AptBasisInfoServiceV6`)와 기능 이름 4개가 맞는 것을 확인했습니다. 두 키 모두 "등록되지 않은 서비스키"(코드 30)로 답해 활용신청만 남았습니다.
- ✓ 예비 키는 실거래 서비스의 활용 기간이 끝났습니다(코드 31). 연장이 필요합니다.
- ✓ 수집기 단위 시험 12개(맞추기 8 · 응답 읽기 4)가 통과했습니다.
- ✓ 단지 정보 SQL 을 임시 값으로 돌려 두 단지 합치기 · 세대당 주차 계산이 맞게 나오는 것을 봤습니다.
- ✓ 로컬 임장 노트 서버에서 단지 상세에 `kapt_ready:false` · `kapt:null` 이 붙어 나오고 다른 값은 그대로입니다.
- ✓ 가짜 단지 정보를 끼워 넣어 360 · 390 · 430 · 768 · 1500 폭에서 단지 정보 칸과 비교 줄을 봤습니다. 가로 넘침 0, 칸 안 글 넘침 0, 콘솔 오류 0 입니다.
- ✓ 관리자 시험 66개가 통과했고, 수집 현황 · 데이터 관리에 K-apt 줄이 "표 없음" 으로 섭니다.
- ✓ `check-feature-sync.py` · `check-layer-sync.py` 둘 다 통과했습니다.

## 접속 URL

| 이름 | 주소 |
|---|---|
| 작업 로그 발행 페이지 | https://claude.ai/artifact/HhEYu2UmxSko5h8uef7hB9 |
| 임장 노트(로컬) | http://localhost:4200 |
| 관리자 페이지(로컬) | http://localhost:4300 |
| 공공데이터포털 단지 목록 서비스 | https://www.data.go.kr/data/15057332/openapi.do |
| 공공데이터포털 기본 정보 서비스 | https://www.data.go.kr/data/15058453/openapi.do |
