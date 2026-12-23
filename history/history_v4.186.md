# 관리자 페이지 사이트 점검 탭을 서비스 상태로 합침

- 날짜: 2026-12-23

## 1. 뭐 했는지

"사이트 점검" 탭을 "서비스 상태" 탭 아래쪽 칸으로 옮겼습니다. 두 탭은 둘 다 지금 살아 있는지, 응답이 몇 ms 인지, 언제 배포됐는지를 보는 화면이었습니다. 서비스 상태에 나오는 웹서버(nginx) 카드는 사이트 다섯 곳을 내보내는 바로 그 서버입니다. 그래서 "지금 다 정상인가" 를 보려면 두 탭을 오가야 했습니다. 지금은 서비스 상태 한 탭에서 위에는 서버 쪽 서비스가, 아래에는 사이트 다섯 곳이 나오고, 사이트 경고도 맨 위 경고 목록에 함께 올라옵니다. 메뉴는 11개에서 10개가 됐습니다.

```
서비스상태랑 사이트점검도 겹치는거 아니야?
```

## 2. 본 파일 / 바뀐 파일

- 본 파일: `sj-lab-admin-web` `SitesPanel.js` · `ServicesPanel.js` · `App.js` · `AdminShell.js` · `OverviewPanel.js`
- `sj-lab-admin-web` `src/components/ServicesPanel.js` · `src/components/SitesPanel.js` · `src/components/AdminShell.js` · `src/components/AboutPage.js` · `src/App.js` · `CLAUDE.md` · `README.md`
- `sj-lab` `docs/system-architecture.md` · `README.md` · `history/history_v4.186.md`(새 파일) · `history/web/artifact.html` · `history/web/index.html`
- 연관 API: 없음(새 API 없음, `GET /admin/sites` 그대로)

## 3. 구현한 내용

- ✓ 서비스 상태 탭을 열면 `/admin/services` · `/admin/deploys` 와 함께 `/admin/sites` 도 부르고, 서비스 카드 아래에 "운영 사이트(화면)" 칸을 그립니다.
- ✓ 사이트 경고(허브 화면이 대신 나옴 · 응답 없음 · 느림 · 인증서)는 칸 안에 따로 그리지 않고 맨 위 경고 목록에 "사이트 · " 를 붙여 함께 모읍니다. 서비스 카드가 길어 아래 칸의 경고는 스크롤해야 보이기 때문입니다.
- ✓ 맨 위 "지금 다시 점검" 버튼 하나가 세 API 를 함께 다시 부릅니다.
- ✓ 왼쪽 메뉴에서 사이트 점검을 빼고, 소개 페이지 기능 목록도 합쳤습니다.

## 4. 건드리지 않은 것

- 서버의 사이트 점검(`GET /admin/sites`)과 판단 방법은 그대로입니다.
- DB 상태 · 접속 현황은 대상(DB · 방문 기록)이 달라 그대로 두었습니다.
- 앞 두 작업(v4.184, v4.185)과 함께 아직 저장 · 올리기는 하지 않았습니다.

## 5. 예외 처리

- 사이트 점검이 실패해도 서비스 카드는 그대로 보이고, 위에 "사이트 점검: …" 오류 줄만 뜹니다.
- 사이트가 모두 정상이면 맨 위 정상 안내에 "사이트 다섯 곳도 제 화면으로 뜹니다" 를 붙입니다.

## 6. 확인한 것

- ✓ 화면 빌드가 통과했습니다.
- ✓ 가짜 응답으로 여섯 가지 폭(360 · 390 · 430 · 768 · 1500 · 2316)에서 가로 넘침과 콘솔 오류가 0건이었습니다. 메뉴는 10개입니다.
- ✓ 사이트 경고 4건이 맨 위 목록에 함께 올라오고, 사이트 카드 다섯 장이 서비스 카드 아래에 나오는 것을 캡처로 확인했습니다.

## 접속 URL

| 이름 | 주소 |
|---|---|
| 작업 로그 발행 페이지 | https://claude.ai/artifact/HhEYu2UmxSko5h8uef7hB9 |
| 관리자 페이지(운영) | https://sj-lab.co.kr/admin/ |
| 관리자 페이지(로컬) | http://localhost:4300 |
