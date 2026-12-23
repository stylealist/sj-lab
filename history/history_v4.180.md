# 관리자 페이지 수집 달력 탭 삭제

- 날짜: 2026-12-23

## 1. 뭐 했는지

관리자 페이지의 수집 달력 기능을 없앴습니다. 실거래 표 여덟 개를 거래 연월마다 세는 일이 운영 DB 에 부담이 너무 크다는 판단입니다. 관리자 서버의 주소와 세는 일꾼, 관리자 화면의 탭과 메뉴, 문서를 모두 걷어 냈고 지운 파일은 휴지통 폴더로 옮겼습니다.

```
수집 달력을 실행하면 서버가 멈추는거같아
```

```
수집 달력 기능은 서버에 부하가 너무 심한거같아 기능 제거 해줘
```

## 2. 본 파일 / 바뀐 파일

- 본 파일: 운영 `/admin/status` · `/estate/status` · `/map/check` · `/check` 응답 시간, DB 에서 도는 질의, 로컬 관리자 서버 기록
- `sj-lab-admin` `controller/AdminController.java` · `service/AdminWarmup.java` · `resources/application-local.yml` · `CLAUDE.md` · `README.md`, `service/EstateCalendarService.java` · `test/.../EstateCalendarServiceTest.java`(휴지통으로 옮김)
- `sj-lab-admin-web` `src/App.js` · `src/api.js` · `src/components/AdminShell.js` · `src/components/AboutPage.js` · `CLAUDE.md` · `README.md`, `src/components/EstateCalendarPanel.js`(휴지통으로 옮김)
- `sj-lab` `README.md` · `docs/system-architecture.md` · `db/README.md` · `db/estate/estate_vacuum_trade.sql` · `history/history_v4.180.md`(새 파일) · `history/web/artifact.html` · `history/web/index.html`
- 옮긴 파일: `trash/2026-12-23/sj-lab-admin/src/main/java/com/sjlab/admin/service/EstateCalendarService.java` · `trash/2026-12-23/sj-lab-admin/src/test/java/com/sjlab/admin/service/EstateCalendarServiceTest.java` · `trash/2026-12-23/sj-lab-admin-web/src/components/EstateCalendarPanel.js`
- 연관 API: `GET /admin/estate-calendar`(없앰)

## 3. 구현한 내용

- ✓ 관리자 서버에서 수집 달력 주소, 세는 일꾼, 3시간마다 도는 일정, 로컬 설정을 걷어 냈습니다. 수집 달력을 넣은 저장 한 건을 그대로 되돌린 것이라 다른 기능은 그대로입니다.
- ✓ 관리자 화면에서 수집 달력 탭, 메뉴, 미리 받기, 소개 문구를 걷어 냈습니다. 실패한 탭이 끝없이 다시 묻던 문제를 고친 것(v4.179)은 남겼습니다.
- ✓ 시스템 구조 문서의 API 표와 README 에서 수집 달력을 뺐습니다.
- ✓ 실거래 표 정리 스크립트는 남겼습니다. 수집 달력이 없어도 임장 노트 화면과 공개 API 의 지역 · 기간 조회가 디스크를 덜 읽게 해 줍니다. 설명에서 수집 달력 이야기는 빼고 측정값만 남겼습니다.

## 4. 건드리지 않은 것

- 운영 서버와 DB 는 조회만 했습니다. 정리 스크립트도 실행하지 않았습니다.
- 운영 관리자 서버는 아직 수집 달력이 들어가기 전 판입니다(이미지 태그 8). 운영에서 세기가 돈 적은 없습니다.
- 다른 관리자 탭과 배치 상태 탭은 바꾸지 않았습니다.
- 저장, 올리기는 하지 않았습니다.

## 5. 예외 처리

- 옛 화면이 남아 수집 달력 주소를 불러도 서버가 "없는 주소" 로 답하고, 화면은 v4.179 수정 덕에 오류를 한 번 보이고 멈춥니다.

## 6. 확인한 것

- ✓ 물어보신 시점에 DB 에서 도는 질의는 없었습니다. 운영 관리자 서버도 수집 달력이 없는 옛 판이었습니다. 그런데 게이트웨이 확인이 3초, 부동산 상태가 37초, 지도 확인이 503 으로 전체가 느렸습니다. 로컬 관리자 서버 기록에는 12시 57분부터 DB 접속이 거부되거나 시간을 넘긴 흔적이 있었습니다.
- ✓ 관리자 서버 시험 45개가 모두 통과했습니다(수집 달력 시험 6개가 빠졌습니다).
- ✓ 관리자 화면 운영 빌드가 통과했습니다. 메뉴에 수집 달력이 없고 그 주소를 부르지 않으며, 시설물 보수 탭이 여섯 가지 폭에서 가로 넘침과 콘솔 오류 0건인 것을 확인했습니다.
- ✓ 로컬 관리자 서버를 새 빌드로 다시 띄웠고 수집 달력 주소가 없는 것을 확인했습니다.
- ☐ 운영 관리자 서버 배포(시설물 보수 포함)는 Jenkins 잡이 끝까지 가는지 확인해야 합니다.

## 접속 URL

| 이름 | 주소 |
|---|---|
| 작업 로그 발행 페이지 | https://claude.ai/artifact/HhEYu2UmxSko5h8uef7hB9 |
| 관리자 페이지(운영) | https://sj-lab.co.kr/admin/ |
| 관리자 페이지(로컬) | http://localhost:4300 |
