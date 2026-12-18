# 아이디 · 비밀번호 찾기 추가

- 날짜: 2026-12-18
- 발행 페이지: https://claude.ai/artifact/HhEYu2UmxSko5h8uef7hB9

## 1. 뭐 했는지

로그인 화면에 아이디 · 비밀번호 찾기를 넣었습니다. 가입할 때 쓴 이메일을 받으면, 그 주소로 계정이 있을 때 QFieldCloud 가 아이디와 비밀번호를 바꾸는 링크를 보냅니다. 계정이 없어도 화면에는 같은 안내만 나옵니다.

```
아이디 / 비밀번호 찾기 기능도 만들어 줄 수 있어?
```

## 2. 본 파일 / 바뀐 파일

- `sj-lab-authserver` `src/main/resources/static/login.html` · `src/main/java/com/example/authserver/controller/AuthController.java` · `src/main/java/com/example/authserver/dto/RecoverRequest.java` (새 파일) · `src/main/java/com/example/authserver/service/QfieldAccountRecoveryService.java` (새 파일) · `src/main/java/com/example/authserver/service/AccountRecoveryRateLimiter.java` (새 파일) · `src/test/java/com/example/authserver/service/QfieldAccountRecoveryServiceTest.java` (새 파일) · `CLAUDE.md`
- `sj-lab` `docs/system-architecture.md` · `history/history_v4.156.md` (새 파일) · `history/web/artifact.html` · `history/web/index.html`

## 3. 구현한 내용

- ✓ 로그인에서 체험용 계정, 회원가입 다음에 "찾기"가 있습니다.
- ✓ 이메일을 QFieldCloud 비밀번호 재설정 양식에 대신 보냅니다. 비밀번호는 메일 링크의 QFieldCloud 화면에서 바꿉니다.
- ✓ 없는 이메일도 같은 안내를 줍니다. 같은 IP 는 10분에 5번까지입니다.

## 4. 건드리지 않은 것

- 회원가입, 카카오 본인 확인, 로그인 카드 너비는 그대로입니다.
- 공개 API 목록에는 넣지 않았습니다. 계정 기능입니다.
- 운영 로그인 화면은 아직 이전 파일입니다. 배포는 하지 않았습니다.
- 깃에는 남기지 않았습니다.

## 5. 예외 처리

- 이메일 형식이 아니면 메일을 보내지 않고 형식 오류를 보여 줍니다.
- 요청이 너무 잦으면 잠시 뒤에 다시 하라고 합니다.
- QFieldCloud 에 닿지 못하면 메일을 보내지 못했다고 합니다.

## 6. 확인한 것

- 단위 테스트 3개가 통과했습니다. 로컬 로그인 서버를 다시 띄운 뒤 http://localhost:8100/auth/login.html 에서 확인했습니다.
- 없는 주소 nobody-sjlab-check@example.invalid 로 찾기를 한 번 보냈고, 응답은 메일을 보낸 것과 같은 안내였습니다. 실재 계정 이메일로는 보내지 않았습니다.
- 1500에서 찾기 카드는 360이고 제목 중심은 카드 중심 750과 같습니다.
- 360에서 카드는 320(왼쪽 20, 오른쪽 340)이고 부제는 두 줄(높이 36)입니다. 390은 350, 430과 768은 360입니다.
- 다섯 폭 모두 문서 가로 넘침 0, 세로 넘침 0입니다. 뒤로 가면 로그인 화면으로 돌아옵니다.
