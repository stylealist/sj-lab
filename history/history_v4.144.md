# 접속 기록 지우기 삭제 · 헤더 관리자 / 일반계정 표시 추가

- 날짜: 2026-12-18
- 발행 페이지: https://claude.ai/artifact/HhEYu2UmxSko5h8uef7hB9

## 1. 뭐 했는지

관리자 페이지 "접속 현황" 탭에 있던 기록 지우기 칸을 없앴습니다. 서버의 지우기 주소도 없앴고, DB 스크립트에서 지우기 권한을 빼 관리자 서버는 접속 기록을 추가만 합니다. 지울 일이 있으면 DB 담당자가 스크립트 맨 아래 예시 SQL로 지웁니다.

아이디 옆 표시를 "관리자 / 둘러보기"에서 "관리자 / 일반계정"으로 바꾸고, 관리자 페이지뿐 아니라 허브, 지도, API 센터, 임장 노트 헤더에도 같은 표시를 붙였습니다. 다섯 사이트가 같은 모양이고, 관리자는 남색, 일반계정은 회청색입니다.

```
1. 기록 지우기 기능 없애줘 2. 아이디 옆에 관리자, 둘러보기로 되어있는데 관리자, 일반계정으로 변경해줘 3. 그리고 관리자 페이지 뿐만 아니라 다른 화면에서도 나오도록해줘
```

## 2. 본 파일 / 바뀐 파일

- `sj-lab-admin` `controller/AdminController.java` · `controller/AdminExceptionHandler.java` · `service/VisitRecorder.java` · `CLAUDE.md` · `README.md`
- `sj-lab-admin-web` `src/components/VisitsPanel.js` · `src/components/Header.js` · `src/api.js` · `src/components/AboutPage.js` · `src/components/OverviewPanel.js` · `public/index.html` · `CLAUDE.md` · `README.md`
- `sj-lab-hub` `src/App.js` · `public/index.html` · `CLAUDE.md` · `README.md`
- `sj-lab-mapservice` `index.html` · `js/auth-gate.js` · `css/components/header.css` · `CLAUDE.md` · `README.md`
- `sj-lab-openapi-web` `src/App.js` · `public/index.html` · `CLAUDE.md` · `README.md`
- `sj-lab-estate-web` `src/components/Header.js` · `public/index.html` · `CLAUDE.md` · `README.md`
- `sj-lab-authserver` `CLAUDE.md`
- `sj-lab` `db/stats/stats_site_visit_identity.sql` · `db/README.md` · `docs/system-architecture.md` · `README.md` · `history/history_v4.144.md` (새 파일) · `history/web/artifact.html` · `history/web/index.html`

## 3. 구현한 내용

- [x] 관리자 페이지의 기록 지우기 칸과 서버의 지우기 주소를 없앴습니다.
- [x] DB 스크립트에서 지우기 권한을 빼고, 담당자가 쓸 지우기 예시 SQL을 맨 아래에 적어 두었습니다.
- [x] 관리자 페이지 아이디 옆 "둘러보기"를 "일반계정"으로 바꾸고 노란색을 회청색으로 바꿨습니다.
- [x] 허브, 지도, API 센터, 임장 노트 헤더의 아이디 옆에도 "관리자" 또는 "일반계정"을 붙였습니다.
- [x] 다섯 사이트의 로그인 확인 코드에 출입증 안의 관리자 여부를 읽는 함수를 더했습니다.

## 4. 건드리지 않은 것

- 관리자 페이지 위의 "둘러보기 모드" 안내 띠는 그대로 두었습니다. 아이디 옆 표시만 바꿨습니다.
- 접속 기록을 쌓는 방식, 아이디와 IP를 남기는 방식은 그대로입니다.
- 지도 화면은 좁은 폭에서 원래 아이디를 숨기므로 표시도 함께 숨습니다.
- 로그인 서버 코드는 바꾸지 않았습니다. 출입증에 관리자 여부를 담는 일은 이미 하고 있습니다.

## 5. 예외 처리

- 다른 사이트의 관리자 표시는 출입증을 읽기만 하고 서명은 확인하지 않습니다. 화면 표시에만 쓰고 권한 판단에는 쓰지 않습니다.
- 로그인 서버 배포 전에 받은 출입증에는 관리자 여부가 없어 "일반계정"으로 보입니다. 다시 로그인하면 맞춰집니다.
- 출입증을 읽지 못하면 "일반계정"으로 둡니다.
- 없앤 지우기 주소를 부르면 405로 답합니다. 전에는 "조회 실패" 502로 보였습니다.
- API 센터 헤더가 768px 폭에서 38px 넘쳐, 로고 옆 부제가 말줄임으로 줄어들게 했습니다.

## 6. 확인한 것

- [x] 관리자 서버 테스트 12개가 모두 통과했고, 없앤 지우기 주소는 405였습니다.
- [x] 다섯 사이트를 360 · 390 · 430 · 768 · 1500 폭에서 열어 가로 넘침과 콘솔 오류가 없는 것을 확인했습니다.
- [x] 체험용 계정으로 다섯 사이트 모두 "일반계정"이 보였습니다. 폰 폭에서는 아이디와 같은 자리(헤더 가로 줄, 지도는 숨김)에 있습니다.
- [x] 관리자 여부를 넣은 가짜 출입증으로 허브, 지도, API 센터, 임장 노트에 "관리자"가 뜨는 것을 확인했습니다.
- [x] 관리자 페이지 접속 현황 탭에서 지우기 칸이 사라지고 나머지는 그대로인 것을 확인했습니다.
- [x] 허브, API 센터, 임장 노트, 관리자 화면 빌드가 성공했고 지도 스크립트 문법도 확인했습니다.

## 접속 URL

| 이름 | 주소 |
|---|---|
| 작업 로그 발행 페이지 | https://claude.ai/artifact/HhEYu2UmxSko5h8uef7hB9 |
| 관리자 페이지 | https://sj-lab.co.kr/admin/ |
| 허브 | https://sj-lab.co.kr/ |
