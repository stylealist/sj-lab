# 관리자 페이지 둘러보기 모드 추가 (포트폴리오 공개)

- 날짜: 2026-12-18
- 발행 페이지: https://claude.ai/artifact/HhEYu2UmxSko5h8uef7hB9

## 1. 뭐 했는지

관리자 페이지는 QFieldCloud 조직 admin만 들어갈 수 있었습니다. 포트폴리오로 보여 줄 수 없었기 때문에, 로그인한 사람이라면 누구나(체험용 계정 포함) 화면을 볼 수 있게 했습니다. 관리자가 아닌 계정에게는 서버가 개인정보와 내부 정보를 가린 값을 줍니다.

숫자, 차트, 상태는 실제 운영 값 그대로입니다. 회원 아이디는 "회원 01"처럼 바꾸고, 활동한 단지 이름, 관심 단지의 동 이름, API 키 앞자리와 이름, 서비스의 내부 주소는 가립니다. 화면 위쪽에는 둘러보기 모드라는 안내 띠가 붙습니다.

```
admin 페이지가 관리자 페이지라 보여주면안되긴하는데 포트폴리오라서 볼수있긴해야할거같아 어떻게 하는게 좋을까?
```

```
응 고쳐줘
```

## 2. 본 파일 / 바뀐 파일

- `sj-lab-admin` `controller/AdminController.java` · `service/TourMasker.java` (새 파일) · `src/test/.../service/TourMaskerTest.java` (새 파일) · `CLAUDE.md` · `README.md`
- `sj-lab-admin-web` `src/App.js` · `src/components/TourBanner.js` (새 파일) · `src/components/Header.js` · `src/components/ServicesPanel.js` · `src/components/OpenApiPanel.js` · `src/components/AboutPage.js` · `CLAUDE.md` · `README.md`
- `sj-lab` `docs/system-architecture.md` · `README.md` · `history/history_v4.141.md` (새 파일) · `history/web/artifact.html` · `history/web/index.html`

## 3. 구현한 내용

- [x] 관리자 서버의 데이터 API 다섯 개가 관리자가 아닌 로그인 계정에게 403 대신 가린 응답(`masked: true`)을 줍니다.
- [x] `GET /admin/me`가 `view_mode`(admin 또는 tour)로 어느 쪽인지 알립니다.
- [x] 가리는 일은 서버 한 곳(`TourMasker`)에서 합니다. 화면에서만 가리면 API를 직접 부를 때 원본이 나가기 때문입니다.
- [x] 같은 응답 안에서는 같은 사람이 같은 이름(회원 01, 회원 02)으로 보여 회원 목록과 활동 기록을 맞춰 볼 수 있습니다.
- [x] 새로 고침은 관리자만 할 수 있습니다. 둘러보는 사람이 누르면 서버가 미리 담아 둔 값을 줍니다.
- [x] 화면은 둘러보기일 때 위쪽에 안내 띠를, 헤더에 "둘러보기" 표시를 붙입니다.

## 4. 건드리지 않은 것

- 로그인 서버는 바꾸지 않았습니다. 체험용 계정은 이미 관리자 아님으로 나옵니다.
- 종합 화면과 배치 상태 화면은 가릴 값이 없어 그대로 보여 줍니다.
- 관리자에게 나가는 응답은 바뀌지 않았습니다.
- DB는 지금처럼 읽기만 합니다.

## 5. 예외 처리

- 로그인하지 않고 부르면 401입니다.
- 서비스 상태와 배치 상태는 미리 담아 둔 값을 돌려주므로, 원본을 고치지 않고 복사본을 가립니다. 원본을 고치면 관리자에게도 가린 값이 나갑니다.
- 아이디를 해시로 바꾸지 않았습니다. 아이디 후보를 넣어 보면 거꾸로 찾을 수 있기 때문입니다.
- 관리자 서버가 옛 판이라 `view_mode`가 없으면 화면은 전처럼 403 안내를 보여 줍니다.

## 6. 확인한 것

- [x] 관리자 서버 테스트 6개가 모두 통과했습니다. 가림 테스트 3개는 원본이 바뀌지 않는 것도 확인합니다.
- [x] 로컬 게이트웨이로 체험용 계정은 다섯 API 모두 200, `masked: true`, 실제 아이디 0건, 내부 주소 0건이었습니다.
- [x] 관리자 계정은 전과 같이 가리지 않은 값을 받았고, 로그인 없이 부르면 401이었습니다.
- [x] 화면을 360 · 390 · 430 · 768 · 1500 폭에서 서비스 상태, 회원 현황, API 사용량 탭까지 눌러 보았습니다. 가로 넘침과 콘솔 오류가 없었습니다.
- [x] 관리자 화면 빌드가 성공했습니다.

## 접속 URL

| 이름 | 주소 |
|---|---|
| 작업 로그 발행 페이지 | https://claude.ai/artifact/HhEYu2UmxSko5h8uef7hB9 |
| 관리자 페이지 | https://sj-lab.co.kr/admin/ |
