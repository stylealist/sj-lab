# 다섯 사이트 공지 띠 추가 · OpenAPI 계정 한도 · 정지 추가

- 날짜: 2026-12-22

## 1. 뭐 했는지

관리자 페이지 기능 후보 열두 가지 중 11번(공지 띄우기)과 12번(OpenAPI 키 관리)을 만들었습니다. 관리자 페이지에 "공지" 화면을 새로 두어 공지를 올리고 고치고 내릴 수 있고, 올린 공지는 허브 · 시설물 관리 · 임장 노트 · API 센터 · 관리자 화면 아래쪽 가운데에 뜹니다. "API 사용량" 화면의 키 목록에는 "관리" 버튼을 붙여 계정마다 하루 한도를 바꾸거나 호출을 멈출 수 있게 했습니다. 공개 API 서버는 호출마다 그 설정을 읽어 멈춘 계정에는 403 과 사유를 돌려줍니다. 두 기능 모두 새 표가 필요하고 표 생성 스크립트는 사용자가 직접 실행했습니다.

```
어드민에 다른 기능들도 추가해줘
```

```
추가 바로하지말고 후보군들 알려줘
```

```
11,12번 먼저 진행해줘
```

## 2. 본 파일 / 바뀐 파일

- 본 파일: `sj-lab-openapi` `ApiKeyRepository.java` · `ApiKeyService.java`(키를 호출마다 DB 에서 읽는지, 폐기 뒤 새 키가 저절로 생기는지 보려고 봤습니다) · 다섯 사이트의 로그인 확인 코드(접속 기록을 보내는 자리 옆에 공지 코드를 넣으려고 봤습니다)
- `sj-lab-admin` `ManageStore.java`(새 파일) · `NoticeService.java`(새 파일) · `KeyPolicyService.java`(새 파일) · `AdminController.java` · `AdminExceptionHandler.java` · `TourMasker.java` · `ManageInputTest.java`(새 파일) · `CLAUDE.md` · `README.md`
- `sj-lab-openapi` `ApiKeyRepository.java` · `ApiKeyService.java` · `ApiKeyController.java` · `ApiKeyPolicyTests.java`(새 파일) · `CLAUDE.md` · `README.md`
- `sj-lab-admin-web` `src/components/NoticesPanel.js`(새 파일) · `src/components/OpenApiPanel.js` · `src/App.js` · `src/components/AdminShell.js` · `src/api.js` · `public/index.html` · `CLAUDE.md` · `README.md`
- `sj-lab-openapi-web` `src/components/KeyPanel.js` · `public/index.html` · `webpack.config.js` · `CLAUDE.md` · `README.md`
- `sj-lab-hub` `public/index.html` · `CLAUDE.md` · `README.md`
- `sj-lab-mapservice` `js/auth-gate.js` · `index.html` · `CLAUDE.md` · `README.md`
- `sj-lab-estate-web` `public/index.html` · `webpack.config.js` · `CLAUDE.md` · `README.md`
- `sj-lab` `db/admin/admin_site_notice.sql`(새 파일) · `db/api/openapi_account_policy.sql`(새 파일) · `db/README.md` · `docs/system-architecture.md` · `README.md` · `history/history_v4.167.md`(새 파일) · `history/web/artifact.html` · `history/web/index.html`
- 연관 API: `PUT /admin/openapi/policy` · `GET`·`POST /admin/notices` · `PUT`·`DELETE /admin/notices/{noticeId}` · `GET /admin/notices/active?site=` (새로 생김), `GET /admin/openapi` · `GET /open-api/keys` (응답 항목이 늘어남)

## 3. 구현한 내용

- ✓ 관리자 페이지 왼쪽 메뉴에 "운영 작업" 묶음과 "공지" 화면을 더했습니다. 내용(300자), 종류(안내 · 점검 · 긴급), 보일 사이트, 시작 · 끝 시각, 자세히 링크를 적고 미리 보기로 사이트에 뜰 모양을 봅니다.
- ✓ 공지 목록은 게시 중 · 예약 · 기간 끝남 · 내림으로 나뉘고 고치기 · 내리기 버튼이 있습니다. 공지는 지우지 않고 내림으로 남습니다. 내린 공지도 고쳐서 다시 올릴 수 있습니다.
- ✓ 다섯 사이트의 로그인 확인 코드에 공지를 받아 화면 아래쪽 가운데에 띄우는 코드를 넣었습니다. × 로 닫으면 그 브라우저에서는 다시 뜨지 않고, 관리자가 글을 고치면 다시 뜹니다. 한 사이트에 공지는 세 개까지 뜹니다.
- ✓ API 사용량의 키 목록에 "관리" 버튼을 붙였습니다. 하루 한도를 비우면 기본값이고, 호출 정지를 켜면 사유를 적습니다. 한도를 직접 정한 계정은 "직접", 멈춘 계정은 "정지" 로 보입니다. "기본값으로 되돌리기" 로 설정을 지울 수 있습니다.
- ✓ 공개 API 서버가 호출마다 계정 설정을 읽어 멈춘 계정에는 403 과 사유를, 한도를 정한 계정에는 그 한도를 씁니다. 멈춘 계정은 키를 버리고 새로 받을 수도 없습니다.
- ✓ API 센터의 내 API 키 칸은 계정이 멈춰 있으면 빨간 안내와 사유를 보여 주고 새 키 받기 버튼을 숨깁니다.
- ✓ 관리자 서버는 새로 만든 표 두 개에만 쓰는 작은 연결을 따로 엽니다. 조회 연결은 그대로 읽기 전용입니다. 쓰기는 관리자만 할 수 있습니다.
- ✓ 표 생성 스크립트 두 개를 만들었습니다. `db/admin/admin_site_notice.sql` 은 공지 표와 `admin` 스키마를, `db/api/openapi_account_policy.sql` 은 계정 설정 표를 만들고 서비스 계정에 권한을 줍니다. 같은 날 사용자가 직접 실행했습니다.

## 4. 건드리지 않은 것

- 공개 API 의 키 표(`api.openapi_api_key`)는 고치지 않았습니다. 한도와 정지는 키가 아니라 계정에 따로 적습니다. 키는 버리면 새로 생기기 때문에 키에 건 정지는 한 번에 풀립니다.
- 표 생성 스크립트는 에이전트가 실행하지 않았습니다. 사용자가 직접 실행했습니다.
- 나머지 열 가지 후보(운영 사이트 점검 · 수집 달력 · 시설물 보수 현황 등)는 만들지 않았습니다.
- 저장, 올리기, 운영 배포는 하지 않았습니다.

## 5. 예외 처리

- 표가 없으면 공지 화면은 실행할 스크립트 이름을 안내하고 쓰기는 503 입니다. 키 목록의 "관리" 버튼은 그리지 않습니다. 스크립트를 실행하면 60초 안에 재기동 없이 켜집니다.
- 공지를 못 받아도(서버가 꺼졌거나 오류가 나도) 사이트 화면은 그대로입니다. 서버는 오류 때도 빈 목록을 줍니다.
- 공개 API 가 계정 설정을 못 읽으면 설정이 없는 것으로 보고 기본 한도로 계속 답합니다. 설정 표 하나 때문에 공개 API 가 멈추지 않습니다.
- 둘러보기 계정은 공지 목록과 키 목록을 보지만 쓰기 버튼이 없고 서버도 403 으로 막습니다. 작성자 이름과 정지 사유는 가립니다.
- 표 권한은 하나씩 따로 확인합니다. 여러 권한을 한 번에 물으면 하나만 있어도 "있음" 으로 나와 쓰기가 막혀 있어도 켜질 수 있습니다.
- 공지 글은 HTML 이 아니라 글자로만 넣고, 링크는 http · https 일 때만 답니다. 시각을 시간대 없이 적으면 한국 시간으로 읽습니다.
- 공지 띠는 화면의 창보다 아래에 깔려 창의 버튼을 가리지 않습니다.

## 6. 확인한 것

- ✓ 관리자 서버 시험 28개와 공개 API 시험 14개가 모두 통과했습니다.
- ✓ 로컬 관리자 서버와 공개 API 서버를 새 코드로 다시 띄워, 표가 없을 때 공지 목록이 "표 없음" 안내를 주고 공지 쓰기와 한도 바꾸기가 503 인 것을 확인했습니다. 기존 키로 부르는 공개 API 는 그대로 200 이었습니다.
- ✓ 게이트웨이를 거친 공개 공지 주소가 출입증 없이 빈 목록을 주고 허브 주소(3000)를 허용하는 것을 확인했습니다.
- ✓ 공지 응답을 브라우저 안에서 채워 다섯 사이트를 1500 · 768 · 430 · 390 · 360 폭으로 열었습니다. 모든 폭에서 공지 띠가 화면 안에 있고 가로 넘침 0, 콘솔 오류 0건이었습니다.
- ✓ 공지를 닫으면 다시 열어도 그 공지가 뜨지 않는 것을 확인했습니다.
- ✓ 관리자 공지 화면과 키 관리 창을 2316 · 1500 · 768 · 430 · 390 · 360 폭에서 열어 넘침 0, 콘솔 오류 0건을 확인하고 화면을 캡처해 봤습니다.
- ✓ 화면 운영 빌드(관리자 · API 센터 · 임장 노트 · 허브)가 모두 통과했습니다.
- ✓ 사용자가 두 스크립트를 실행한 뒤 DB 에서 두 표와 권한(공지 표는 지우기 권한 없음)을 확인했고, 관리자 서버와 공개 API 서버가 재기동 없이 켜진 것(공지 목록 · 키 관리 준비됨)을 확인했습니다.
- ☐ 실제로 공지를 저장하거나 계정을 멈춰 보지는 않았습니다. 운영 DB 에 줄이 생기는 일이라 사용자 확인 뒤에 합니다.

## 접속 URL

| 이름 | 주소 |
|---|---|
| 작업 로그 발행 페이지 | https://claude.ai/artifact/HhEYu2UmxSko5h8uef7hB9 |
| 관리자 페이지(운영) | https://sj-lab.co.kr/admin/ |
| 관리자 페이지(로컬) | http://localhost:4300 |
