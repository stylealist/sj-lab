# 관리자 페이지 수집 달력 탭 되돌림

- 날짜: 2026-12-23

## 1. 뭐 했는지

v4.180 에서 없앤 수집 달력 기능을 다시 넣었습니다. 서버가 멈춘 원인이 수집 달력이 아니라 노드 메모리 부족이었던 것으로 보여서입니다(자바 서비스에 메모리 상한이 없었고, v4.182 에서 넣었습니다). 없앤 커밋 두 개를 그대로 되돌리고, 문서도 없애기 전으로 돌렸습니다.

```
메모리 문제였던거같아서 아까 없앤 기능 다시 추가해줘
```

## 2. 본 파일 / 바뀐 파일

- 본 파일: 세 저장소의 최근 커밋(없앤 뒤 같은 파일이 바뀌었는지)
- `sj-lab-admin` `service/EstateCalendarService.java` · `test/.../EstateCalendarServiceTest.java`(휴지통에서 되돌림) · `controller/AdminController.java` · `service/AdminWarmup.java` · `resources/application-local.yml` · `CLAUDE.md` · `README.md`
- `sj-lab-admin-web` `src/components/EstateCalendarPanel.js`(휴지통에서 되돌림) · `src/App.js` · `src/api.js` · `src/components/AdminShell.js` · `src/components/AboutPage.js` · `CLAUDE.md` · `README.md`
- `sj-lab` `README.md` · `docs/system-architecture.md` · `db/README.md` · `db/estate/estate_vacuum_trade.sql` · `trash/2026-12-23/`(원래 자리로 옮겨 비움) · `history/history_v4.183.md`(새 파일) · `history/web/artifact.html` · `history/web/index.html`
- 연관 API: `GET /admin/estate-calendar`(다시 생김)

## 3. 구현한 내용

- ✓ 관리자 서버의 수집 달력 주소, 세는 일꾼, 3시간마다 도는 일정, 로컬에서 저절로 세지 않는 설정을 되돌렸습니다. 세는 주기는 v4.178 그대로입니다(최근 두 해 3시간마다 · 전 기간 일주일에 한 번).
- ✓ 관리자 화면의 수집 달력 탭, 메뉴, 미리 받기, 소개 문구를 되돌렸습니다. 실패한 탭이 끝없이 다시 묻지 않게 한 수정(v4.179)은 수집 달력 탭에도 그대로 걸려 있습니다.
- ✓ 시스템 구조 문서의 API 표, README, 정리 스크립트 설명을 없애기 전으로 돌렸습니다.
- ✓ 휴지통으로 옮겼던 파일 세 개는 원래 자리로 되돌아가 휴지통 폴더에서 빠졌습니다.

## 4. 건드리지 않은 것

- 세는 방식과 주기는 바꾸지 않았습니다.
- 메모리 상한(v4.182)과 실행 명령 모음은 그대로입니다. 관리자 서버의 최대 힙 256m 안에서 수집 달력이 쓰는 메모리는 아주 작습니다(달마다 숫자 하나).
- 저장, 올리기는 하지 않았습니다.

## 5. 예외 처리

- v4.177 과 같습니다. 표마다 따로 세고, 다시 세기가 실패해도 전에 센 값을 지우지 않습니다.

## 6. 확인한 것

- ✓ 관리자 서버 시험 51개가 모두 통과했습니다.
- ✓ 관리자 화면 운영 빌드가 통과했고, 여섯 가지 폭에서 가로 넘침과 콘솔 오류가 0건이었습니다.
- ✓ 수집 달력 주소가 502 일 때 요청이 한 번만 가고 오류가 보이는 것을 다시 확인했습니다.
- ☐ 배포하면 관리자 서버가 뜨고 1분 뒤 전 기간 세기가 시작돼 40분쯤 DB 를 읽습니다. 그동안 `free -h` 와 사이트 응답을 지켜봐야 합니다.

## 접속 URL

| 이름 | 주소 |
|---|---|
| 작업 로그 발행 페이지 | https://claude.ai/artifact/HhEYu2UmxSko5h8uef7hB9 |
| 관리자 페이지(운영) | https://sj-lab.co.kr/admin/ |
| 관리자 페이지(로컬) | http://localhost:4300 |
