# 접속 기록 아이디 · IP 저장 추가 (관리자가 직접 지움)

- 날짜: 2026-12-18
- 발행 페이지: https://claude.ai/artifact/HhEYu2UmxSko5h8uef7hB9

## 1. 뭐 했는지

누가 사이트에 들어왔는지 관리자 페이지에서 볼 수 있게 했습니다. 로그인한 사람은 아이디와 IP를, 로그인 화면만 본 사람은 IP를 접속 기록에 함께 남깁니다. 관리자 페이지 "접속 현황" 탭에 "누가 들어왔나" 표와 "최근 접속" 표가 생겼고, 지금 보고 있는 사람의 IP와 같은 줄에는 "내 IP"가 붙어 외부 접속만 골라 볼 수 있습니다.

기록은 저절로 지워지지 않습니다. 관리자가 같은 탭의 "기록 지우기" 칸에서 날짜를 골라 아이디와 IP만 비우거나 기록을 통째로 지웁니다. 둘러보기 화면에서는 아이디가 "회원 01" 꼴로, IP는 앞 두 자리만 보입니다. 아이디와 IP를 담을 칸은 DB 스크립트를 실행해야 생기고, 그 전에는 예전처럼 숫자만 쌓입니다.

```
누가 들어왔는지(회원이라면 아이디, 아니면 ip) 이런식으로 뭔가 외부 접속도 확인 할 수 있어?
```

```
ip와 아이디 모두 남겨줘 90일뒤 지우지말고 지우는건 관리자가 직접 할수 있도록 해줘 90일뒤 삭제안하면 뭔가 문제가 되는거야?
```

```
이어서 진행해줘
```

## 2. 본 파일 / 바뀐 파일

- `sj-lab-admin` `service/VisitRecorder.java` · `service/AdminService.java` · `service/TourMasker.java` · `controller/AdminController.java` · `controller/AdminExceptionHandler.java` · `mapper/AdminMapper.java` · `mapper/AdminMapper.xml` · `VisitRecorderTest.java` · `TourMaskerTest.java` · `CLAUDE.md` · `README.md`
- `sj-lab-admin-web` `src/components/VisitsPanel.js` · `src/api.js` · `src/App.js` · `src/components/OverviewPanel.js` · `src/components/AboutPage.js` · `public/index.html` · `CLAUDE.md` · `README.md`
- `sj-lab-authserver` `src/main/resources/static/login.html` · `CLAUDE.md` · `README.md`
- `sj-lab-hub` `public/index.html` · `README.md`
- `sj-lab-mapservice` `js/auth-gate.js` · `README.md`
- `sj-lab-openapi-web` `public/index.html` · `README.md`
- `sj-lab-estate-web` `public/index.html` · `README.md`
- `sj-lab` `db/stats/stats_site_visit_identity.sql` (새 파일) · `db/stats/stats_site_visit.sql` · `db/README.md` · `docs/system-architecture.md` · `README.md` · `history/history_v4.143.md` (새 파일) · `history/web/artifact.html` · `history/web/index.html`

## 3. 구현한 내용

- [x] 접속 기록에 아이디(로그인한 사람)와 IP를 함께 남기게 했습니다. 칸이 없는 DB에서는 예전처럼 숫자만 남깁니다.
- [x] 관리자 페이지에 "누가 들어왔나" 표를 더했습니다. 아이디와 IP를 묶어 열람 수, 들어온 날 수, 연 곳, 마지막 시각을 보여 줍니다.
- [x] 체험용 계정 demo는 여러 사람이 같이 쓰므로 IP가 다르면 다른 줄로 나눕니다.
- [x] "최근 접속" 100건 표를 더했습니다. 길어서 접어 두고 펼치기로 엽니다.
- [x] 지금 보고 있는 사람의 IP와 같은 줄에 "내 IP"를 붙이고, "내 IP 빼고" 버튼으로 외부 접속만 볼 수 있게 했습니다.
- [x] 관리자에게만 "기록 지우기" 칸을 보여 줍니다. 날짜를 고르고 "아이디 · IP만" 또는 "기록 통째로"를 고른 뒤 확인을 거쳐 지웁니다.
- [x] 로그인 화면 아래에 접속 기록(아이디 · IP)을 남긴다는 안내 한 줄을 넣었습니다.
- [x] DB 스크립트(`db/stats/stats_site_visit_identity.sql`)를 만들었습니다. 칸 두 개, 시각 순서 인덱스, 지우기 권한을 함께 줍니다.

## 4. 건드리지 않은 것

- 기록을 저절로 지우는 기능은 넣지 않았습니다. 지우기는 관리자가 직접 합니다.
- 방문자 수를 세는 방식은 그대로 두었습니다. 아이디와 IP를 지워도 하루 방문자 숫자는 남습니다.
- 운영 서버로 들어오는 길(인그레스) 설정은 바꾸지 않았습니다. 진짜 접속자 IP가 들어오는지는 배포 뒤 첫 기록으로 확인해야 합니다.
- 공개 API에는 이 기록을 열지 않았습니다.

## 5. 예외 처리

- 둘러보기 계정이 지우기를 부르면 403, 로그인 없이 부르면 401로 막습니다.
- 오늘보다 뒤 날짜, 형식이 틀린 날짜, 모르는 지우기 범위는 400으로 막습니다.
- 칸이나 지우기 권한이 없으면 503과 함께 실행해야 할 스크립트 이름을 알려 줍니다.
- IP 값은 숫자와 점, 콜론만 받고 포트는 떼어 냅니다. 모양이 이상하면 비워 둡니다.
- 폰에서는 표를 옆으로 밀면 IP가 화면 밖에 숨어서, 줄마다 세워 보여 주도록 바꿨습니다.

## 6. 확인한 것

- [x] 관리자 서버 테스트 12개가 모두 통과했습니다(새로 IP 다듬기, 둘러보기 가림 테스트를 더했습니다).
- [x] 로컬 게이트웨이에서 둘러보기 계정의 지우기는 403, 로그인 없이는 401이었고, 운영 주소에서 오는 지우기 예비 요청도 통과했습니다.
- [x] 칸을 아직 만들지 않은 지금 DB에서 접속 현황이 정상으로 나오고 `identity_ready`가 false인 것을 확인했습니다.
- [x] "누가 들어왔나" 질의를 조회 전용 DB 연결에서 가짜 행으로 돌려, demo가 IP별로 나뉘고 로그인 화면은 IP로 묶이는 것을 확인했습니다.
- [x] 접속 현황 탭을 가짜 응답으로 360 · 390 · 430 · 768 · 1500 폭에서 보았습니다. 가로 넘침, 화면 밖 요소, 콘솔 오류가 없었습니다.
- [ ] 실제 DB에 아이디와 IP가 쌓이는 것과 지우기는 스크립트 실행 뒤에 확인해야 합니다.
- [ ] 로그인 화면의 안내 줄은 브라우저로 보지 않았고 스크립트 문법만 확인했습니다.

## 접속 URL

| 이름 | 주소 |
|---|---|
| 작업 로그 발행 페이지 | https://claude.ai/artifact/HhEYu2UmxSko5h8uef7hB9 |
| 관리자 페이지 | https://sj-lab.co.kr/admin/ |
