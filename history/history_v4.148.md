# 로그인 화면 QFieldCloud 회원가입 추가

- 날짜: 2026-12-18
- 발행 페이지: https://claude.ai/artifact/HhEYu2UmxSko5h8uef7hB9

## 1. 뭐 했는지

로그인 화면에서 QFieldCloud 계정을 바로 만들 수 있게 했습니다. 로그인 버튼 아래 "회원가입"을 누르면 같은 카드 안에 이메일, 아이디, 비밀번호, 비밀번호 확인 칸이 열립니다. sj-lab은 회원 DB가 없고 QFieldCloud 계정으로 로그인하므로, 여기서 만든 계정으로 sj-lab 사이트와 현장조사 앱(QField)에 함께 로그인합니다.

QFieldCloud에는 가입용 API가 없어서 로그인 서버가 QFieldCloud 웹 가입 양식에 대신 보냅니다. 아이디 중복이나 비밀번호 규칙에 걸리면 QFieldCloud가 영어로 돌려준 까닭을 한글로 바꿔 칸 아래에 보여 줍니다. 가입되면 곧바로 로그인까지 해서 원래 사이트로 돌아갑니다.

```
로그인화면에 qfieldcloud 회원가입 할 수 있는 기능 만들어줘
```

## 2. 본 파일 / 바뀐 파일

- `sj-lab-authserver` `controller/AuthController.java` · `service/QfieldSignupService.java` (새 파일) · `service/SignupRateLimiter.java` (새 파일) · `dto/SignupRequest.java` (새 파일) · `static/login.html` · `QfieldSignupServiceTest.java` (새 파일) · `CLAUDE.md` · `README.md`
- `sj-lab` `docs/system-architecture.md` · `README.md` · `history/history_v4.148.md` (새 파일) · `history/web/artifact.html` · `history/web/index.html`

## 3. 구현한 내용

- [x] 로그인 화면에 "회원가입" 링크와 가입 창을 넣었습니다. "로그인" 링크로 다시 돌아갈 수 있습니다.
- [x] 로그인 서버에 가입 주소(`POST /auth/signup`)를 만들었습니다. QFieldCloud 가입 양식을 받아 보안 값을 읽고 같은 연결로 다시 보냅니다.
- [x] QFieldCloud가 돌려준 오류를 칸마다 나눠 한글로 바꿨습니다. 이메일 형식, 이미 쓰는 아이디, 이미 가입된 이메일, 비밀번호 길이 · 흔한 비밀번호 · 숫자만 · 아이디와 비슷함, 두 비밀번호 다름이 해당합니다.
- [x] 가입되면 곧바로 로그인해 원래 사이트로 돌아가게 했습니다.
- [x] 같은 IP에서 계정을 마구 만들지 못하게 10분에 10번, 하루 계정 3개로 막았습니다.

## 4. 건드리지 않은 것

- 로그인, 체험용 계정, 로그아웃 동작은 그대로입니다.
- QFieldCloud 서버 설정(가입 허용, 메일 확인 여부)은 바꾸지 않았습니다.
- 다섯 사이트의 로그인 확인 코드는 바꾸지 않았습니다. 가입은 로그인 화면 안에서 끝납니다.

## 5. 예외 처리

- 가입은 됐는데 바로 로그인되지 않으면(메일 확인이 필요한 경우 등) 로그인 창으로 돌아가 아이디를 채우고 안내를 띄웁니다.
- QFieldCloud가 처음 보는 문구로 거절하면 숨기지 않고 영어 그대로 보여 줍니다.
- QFieldCloud에 닿지 못하거나 가입 양식이 바뀌어 읽지 못하면 "가입 양식을 읽지 못했습니다"처럼 알립니다.
- 사람 눈에 보이지 않는 칸을 하나 두어, 자동 입력기가 채우면 가입을 받지 않습니다.
- 가입 창이 길어 작은 폰(360×640)에서 화면보다 길어지므로, 카드 위가 잘리지 않고 아래로 스크롤되게 했습니다.

## 6. 확인한 것

- [x] 로그인 서버 테스트 8개가 모두 통과했습니다(가입 양식 읽기, 오류 한글화, 횟수 제한 4개 새로 추가).
- [x] 로컬 게이트웨이를 거쳐 빈 칸, 서로 다른 비밀번호, QFieldCloud가 거절하는 값(이미 있는 아이디 · 짧은 비밀번호 · 잘못된 이메일)을 보내 칸마다 한글 까닭이 오는 것을 확인했습니다.
- [x] 360 · 390 · 430 · 768 · 1500 폭에서 로그인 화면과 가입 창을 열어 가로 넘침과 화면 밖으로 숨은 것이 없는 것을 확인했습니다. 콘솔에는 일부러 거절된 가입(400)과 원래부터 나던 세션 확인(401) · 아이콘(404) 요청만 있었고 스크립트 오류는 0건입니다.
- [ ] 실제로 계정이 만들어지는 경우는 시험하지 않았습니다. QFieldCloud에 진짜 계정이 생기기 때문입니다.

## 접속 URL

| 이름 | 주소 |
|---|---|
| 작업 로그 발행 페이지 | https://claude.ai/artifact/HhEYu2UmxSko5h8uef7hB9 |
| 로그인 화면 | https://api.sj-lab.co.kr/auth/login.html |
