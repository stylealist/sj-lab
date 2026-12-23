# 관리자 페이지 겹치는 탭 합침 (서비스 상태 · 수집 현황)

- 날짜: 2026-12-23

## 1. 뭐 했는지

관리자 페이지에서 같은 대상을 두 번 보여 주던 탭 두 쌍을 하나로 합쳤습니다. "서비스 상태판" 과 "배포 · 가동" 은 같은 서비스 여덟 개를 따로 카드로 그려, 한 서비스를 보려면 두 탭을 오가야 했습니다. 지금은 "서비스 상태" 탭 한 곳에서 서비스마다 카드 한 장에 응답 시간과 판 · 가동 시간 · 재시작 · 메모리가 함께 나옵니다. "배치 상태" 와 "수집 달력" 은 둘 다 수집이 제대로 들어왔는지 보는 화면이라 "수집 현황" 탭 하나로 합쳤습니다. 위에는 표별 적재가, 아래에는 수집 달력이 있습니다. 데이터 관리는 달마다 몇 건인지 세는 화면이 아니라 그 줄들을 읽는 화면이라 합치지 않았습니다. 대신 달력 칸을 고르면 그 달 거래를 데이터 관리로 바로 여는 버튼을 붙였습니다. 메뉴는 13개에서 11개가 됐습니다.

같은 턴 앞부분에서 로컬 관리자 서버가 꺼져 있어(앞 작업의 시험 뒤 제가 끈 것) 4300 화면이 HTTP 500 이던 것을 다시 띄웠습니다.

```
[Image #6] 어드민서버 접속이 안돼
```

```
1. 수집달력이랑 데이터관리랑 겹치는거 아니야 ? 2. 서비스상태탭이랑 배포, 가동이랑 내용이 겹치는거 아니야? 3. 1,2번처럼 내용 겹치는 부분이 있다면 한탭에서 나오도록 수정해줘
```

## 2. 본 파일 / 바뀐 파일

- 본 파일: `sj-lab-admin-web` `ServicesPanel.js` · `DeploysPanel.js` · `BatchesPanel.js` · `EstateCalendarPanel.js` · `DataPanel.js` · `SitesPanel.js` · `App.js`, `sj-lab-admin` `ServiceStatusService.java` · `DeployStatusService.java` · `DataBrowseCatalog.java` · `EstateCalendarService.java`
- `sj-lab-admin-web` `src/components/ServicesPanel.js`(다시 씀) · `src/components/BatchesPanel.js` · `src/components/EstateCalendarPanel.js` · `src/components/DataPanel.js` · `src/components/AdminShell.js` · `src/components/AboutPage.js` · `src/App.js` · `CLAUDE.md` · `README.md`
- `sj-lab-admin-web` `src/components/DeploysPanel.js` → `sj-lab/trash/2026-12-23/sj-lab-admin-web/src/components/DeploysPanel.js` 로 옮김(내용은 새 `ServicesPanel.js` 로 들어감)
- `sj-lab-k8s-manifests` `CLAUDE.md` · `README.md`(탭 이름만)
- `sj-lab` `docs/system-architecture.md` · `README.md` · `history/history_v4.185.md`(새 파일) · `history/web/artifact.html` · `history/web/index.html`
- 연관 API: 없음(새 API 없음, 주소 · 응답 그대로)

## 3. 구현한 내용

- ✓ "서비스 상태" 탭이 `/admin/services`(Eureka 응답 시간)와 `/admin/deploys`(쿠버네티스 판 · 가동 · 재시작 · 메모리)를 함께 불러, 두 응답을 서버가 붙인 한글 이름으로 이어 서비스마다 카드 한 장에 싣습니다.
- ✓ 카드 머리 상태는 두 쪽 중 나쁜 쪽이고 나쁜 카드가 앞에 섭니다. Eureka 에 없는 쿠버네티스 묶음(DB · Jenkins 등)은 뒤에 따로 카드로 섭니다.
- ✓ 맨 위 경고는 응답 없음 · 응답 주의와 쿠버네티스 경고(메모리 초과 · 배포 멈춤 등)를 한 목록으로 모읍니다. 숫자 네 개는 정상 응답 · 마지막으로 뜬 서비스 · 24시간 안 재시작 · 메모리 사용 합계입니다.
- ✓ "수집 현황" 탭(전 "배치 상태")은 위에 표별 적재, 아래에 실거래 수집 달력을 둡니다. 두 API 는 따로 불러 느린 쪽을 기다리지 않습니다.
- ✓ 달력 칸을 고르면 "이 달 거래 보기 →" 버튼이 나오고, 누르면 데이터 관리가 그 표 · 그 달 · 전국으로 열립니다.
- ✓ 소개 페이지의 기능 목록과 왼쪽 메뉴 아이콘도 합친 탭에 맞췄습니다.

## 4. 건드리지 않은 것

- 서버(`sj-lab-admin`)의 API 주소 · 응답은 바꾸지 않았습니다. 화면만 합쳤습니다.
- 데이터 관리 탭은 합치지 않고 그대로 두었습니다(하는 일이 다릅니다).
- 사이트 점검은 정적 사이트 다섯 곳, 서비스 상태는 서버 쪽 서비스라 대상이 달라 그대로 두었습니다. 대시보드 숫자는 다른 탭으로 가는 길이라 일부러 겹칩니다.
- 앞 작업(배포 · 가동, v4.184)과 함께 아직 저장 · 올리기는 하지 않았습니다.

## 5. 예외 처리

- 두 API 중 하나가 실패해도 다른 쪽은 그대로 그리고, 실패한 쪽만 오류 줄("배포 · 가동: …")을 보입니다.
- 쿠버네티스를 읽을 수 없는 곳(로컬 · 권한 없음)이면 판 · 재시작 · 메모리 칸 없이 Eureka 등록 시각만 보이고, 그 이유를 맨 위에 적습니다.
- 데이터 관리에 없는 표(연립다세대 · 단독다가구)는 "이 달 거래 보기" 버튼을 그리지 않습니다. 0건인 달도 그리지 않습니다.
- 두 서버의 한글 이름 규칙이 같아야 카드가 이어지므로, 한쪽 이름을 바꾸면 다른 쪽도 고치라고 `sj-lab-admin-web/CLAUDE.md` 에 적었습니다.

## 6. 확인한 것

- ✓ 로컬 관리자 서버를 다시 띄워 8130 이 열리고 게이트웨이(`/admin/status`)가 200 을 주는 것을 확인했습니다.
- ✓ 화면 빌드(`npm run build`)가 통과했습니다(경고 3개는 원래 있던 번들 크기 경고).
- ✓ 가짜 응답으로 여섯 가지 폭(360 · 390 · 430 · 768 · 1500 · 2316)에서 두 탭 모두 가로 넘침과 콘솔 오류가 0건이었습니다. 메뉴는 11개입니다.
- ✓ 달력의 2025-03 칸 → "이 달 거래 보기" 를 누르면 데이터 관리가 아파트 매매 · 2025 · 3 으로 열리고 그 조건으로 한 번 조회했습니다(1500 · 390).
- ✓ 쿠버네티스 없음(Eureka 만) · 배포 API 실패 두 경우도 1500 · 390 에서 확인했습니다. 실패 때 콘솔 오류는 일부러 낸 502 하나뿐입니다.

## 접속 URL

| 이름 | 주소 |
|---|---|
| 작업 로그 발행 페이지 | https://claude.ai/artifact/HhEYu2UmxSko5h8uef7hB9 |
| 관리자 페이지(운영) | https://sj-lab.co.kr/admin/ |
| 관리자 페이지(로컬) | http://localhost:4300 |
