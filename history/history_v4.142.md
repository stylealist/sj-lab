# 관리자 페이지 접속 현황 추가 (사이트 열람 · 방문자 집계)

- 날짜: 2026-12-18
- 발행 페이지: https://claude.ai/artifact/HhEYu2UmxSko5h8uef7hB9

## 1. 뭐 했는지

사이트 전체에 몇 번 접속했는지 관리자 페이지에서 볼 수 있게 했습니다. 허브, 지도, 임장 노트, API 센터, 관리자 페이지 다섯 곳은 사이트를 열 때 한 번 관리자 서버에 알리고, 로그인 화면은 폼이 실제로 보일 때 한 번 알립니다. 관리자 서버가 이 기록을 DB 표 하나에 쌓고, 관리자 페이지의 새 탭 "접속 현황"에서 열람 수, 하루 방문자 수, 사이트별 비율, 폰 비율, 로그인 화면을 본 수를 보여 줍니다.

계정 이름과 IP는 저장하지 않습니다. 그날만 쓰는 무작위 값과 섞어 바꾼 값으로 방문자를 가르고, 날이 바뀌면 그 값을 버립니다. DB 표는 아직 만들지 않았습니다. 표 생성 스크립트는 담당자가 실행해야 하고, 실행 전에는 기록이 조용히 버려집니다.

```
이제 다 끝났어 admin에 기능추가하려고하는데 사이트 전체적으로 접속한 횟수를 확인해서 접속량을 확인하는 기능을 넣고 싶어
```

질문에 고른 답은 "관리자 서버에 접속 기록만 쓰기 허용", "페이지 열람 수 · 방문자 수 · 폰 / 데스크톱 비율 · 로그인 화면까지 온 수", "가린 값으로만 저장"입니다.

## 2. 본 파일 / 바뀐 파일

- `sj-lab-admin` `service/VisitRecorder.java` (새 파일) · `service/AdminService.java` · `controller/AdminController.java` · `mapper/AdminMapper.java` · `mapper/AdminMapper.xml` · `src/test/.../service/VisitRecorderTest.java` (새 파일) · `CLAUDE.md` · `README.md`
- `sj-lab-admin-web` `src/components/VisitsPanel.js` (새 파일) · `src/App.js` · `src/api.js` · `src/components/OverviewPanel.js` · `src/components/AboutPage.js` · `public/index.html` · `CLAUDE.md` · `README.md`
- `sj-lab-hub` `public/index.html` · `CLAUDE.md` · `README.md`
- `sj-lab-mapservice` `js/auth-gate.js` · `index.html` · `CLAUDE.md` · `README.md`
- `sj-lab-openapi-web` `public/index.html` · `webpack.config.js` · `CLAUDE.md` · `README.md`
- `sj-lab-estate-web` `public/index.html` · `webpack.config.js` · `CLAUDE.md` · `README.md`
- `sj-lab-authserver` `src/main/resources/static/login.html` · `CLAUDE.md` · `README.md`
- `sj-lab` `db/stats/stats_site_visit.sql` (새 파일) · `db/README.md` · `docs/system-architecture.md` · `README.md` · `history/history_v4.142.md` (새 파일) · `history/web/artifact.html` · `history/web/index.html`

## 3. 구현한 내용

- [x] 관리자 서버에 `POST /admin/visits`(기록)와 `GET /admin/visits`(집계)를 만들었습니다.
- [x] 관리자 서버의 조회 연결은 그대로 읽기 전용이고, 접속 기록 표 하나에 INSERT만 하는 작은 연결을 따로 두었습니다.
- [x] 다섯 사이트의 로그인 확인 코드가 사이트를 열 때 한 번 사이트 이름, 주소 경로, 폰 여부를 보냅니다.
- [x] 로그인 화면은 폼이 실제로 보일 때만 셉니다. 이미 로그인해 있어 바로 넘어간 경우는 세지 않습니다.
- [x] 관리자 페이지에 "접속 현황" 탭을 더했습니다. 숫자 카드 4개, 일별 차트, 사이트별 막대, 폰과 데스크톱 비율, 표로 보기가 있습니다.
- [x] 종합 화면에 접속 현황 카드를 다섯 번째로 더했습니다.
- [x] DB 표 생성 스크립트(`db/stats/stats_site_visit.sql`)를 만들었습니다. 권한도 함께 줍니다.

## 4. 건드리지 않은 것

- DB 표는 만들지 않았습니다. 담당자가 스크립트를 실행해야 기록이 쌓이기 시작합니다.
- 게이트웨이 설정은 바꾸지 않았습니다. 운영 주소에서 보내는 요청은 이미 허용되어 있습니다.
- 사이트 안에서 탭을 옮기는 것은 세지 않습니다. 사이트를 새로 열 때만 셉니다.
- 오래된 기록을 지우는 기능은 넣지 않았습니다.

## 5. 예외 처리

- 표가 없거나 DB가 멈춰도 기록 요청은 늘 204로 끝나고 화면에는 아무 영향이 없습니다.
- 로그인 화면 말고는 출입증이 맞을 때만 셉니다. 같은 방문자가 1분에 30번을 넘게 보내면 버립니다.
- 주소의 쿼리와 해시는 저장하지 않습니다. 해시에 출입증이 실려 오는 순간이 있어 화면과 서버 양쪽에서 잘라 냅니다.
- 로그인 확인 코드는 화면 폭 설정 줄보다 먼저 실행돼 폰도 980px로 보였습니다. 그래서 페이지를 다 읽은 뒤에 보내도록 했습니다.
- 관리자 서버가 하루 중간에 다시 시작하면 그날 방문자가 조금 늘 수 있습니다. 무작위 값을 저장하지 않기 때문에 생기는 한계입니다.

## 6. 확인한 것

- [x] 관리자 서버 테스트 10개가 모두 통과했습니다(새 테스트 4개는 경로 자르기, 익명 값, 받지 않을 기록, 횟수 제한).
- [x] 로컬 게이트웨이에서 기록 요청은 출입증이 있든 없든 204였고, 운영 주소에서 오는 예비 요청도 통과했습니다.
- [x] 표가 없는 지금은 집계가 "표 없음"(TABLE_MISSING)으로 나오고, 로그인 없이 부르면 401이었습니다.
- [x] 집계 SQL을 조회 전용 DB 연결에서 가짜 행 5개로 돌려 손으로 센 값과 같은 것을 확인했습니다.
- [x] 접속 현황 탭을 가짜 응답으로 360 · 390 · 430 · 768 · 1500 폭에서 보았습니다. 가로 넘침, 화면 밖 요소, 콘솔 오류가 없었습니다.
- [x] 360 · 390 · 430 폭에서는 폰으로, 768 · 1500 폭에서는 데스크톱으로 기록이 나가는 것을 확인했습니다.
- [x] 허브, API 센터, 임장 노트, 관리자 화면 빌드가 성공했고 지도와 로그인 화면 스크립트 문법도 확인했습니다.

## 접속 URL

| 이름 | 주소 |
|---|---|
| 작업 로그 발행 페이지 | https://claude.ai/artifact/HhEYu2UmxSko5h8uef7hB9 |
| 관리자 페이지 | https://sj-lab.co.kr/admin/ |
