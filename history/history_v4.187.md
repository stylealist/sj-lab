# 관리자 페이지 외부 연동 탭 추가

- 날짜: 2026-12-23

## 1. 뭐 했는지

관리자 페이지 "모니터링" 묶음에 "외부 연동" 탭을 새로 만들었습니다. 우리 서버가 키를 들고 부르는 바깥 서비스(TMAP · 카카오 · 공공데이터포털 · QFieldCloud) 열 곳마다 오늘 몇 번 불렀는지, 몇 번 실패했는지, 마지막 성공과 실패 이유, 우리 쪽 하루 한도를 얼마나 썼는지 한 화면에 보입니다. 키는 각 서버에만 있어 관리자 서버가 직접 시험할 수 없습니다. 그래서 임장 노트 · 로그인 · 시설물 서버가 실제로 부른 결과를 메모리에 세고, 관리자 서버가 그 기록을 모읍니다. 서비스 상태 탭은 우리 서버와 우리 사이트를 보고 이 탭은 바깥 서비스를 보므로, 대상이 달라 탭을 따로 두었습니다.

```
3번 진행해줘
```

## 2. 본 파일 / 바뀐 파일

- 본 파일: 각 저장소 `CLAUDE.md` · `RouteService.java` · `TmapClient.java` · `KakaoClient.java` · `QfieldCloudAuthService.java` · `QfieldMediaServiceImpl.java` · `ServiceStatusService.java` · `SiteCheckService.java` · `SitesPanel.js` · 게이트웨이 `application.yml`
- `sj-lab-estate` `integration/IntegrationMeter.java`(새 파일) · `integration/IntegrationController.java`(새 파일) · `route/TmapClient.java` · `route/KakaoTransitClient.java` · `route/SeoulTransitClient.java` · `route/BikeRouteClient.java` · `route/TagoTimetableClient.java` · `route/RouteService.java` · `kakao/KakaoClient.java` · `IntegrationMeterTest.java`(새 파일) · `TagoTimetableParseTest.java` · `CLAUDE.md`
- `sj-lab-authserver` `integration/IntegrationMeter.java`(새 파일) · `integration/IntegrationController.java`(새 파일) · `QfieldCloudAuthService.java` · `QfieldSignupService.java` · `QfieldAccountRecoveryService.java` · `KakaoVerifyService.java` · `CLAUDE.md`
- `mapservice-rest` `integration/IntegrationMeter.java`(새 파일) · `integration/IntegrationController.java`(새 파일) · `service/impl/QfieldMediaServiceImpl.java` · `CLAUDE.md`
- `sj-lab-apigateway` `src/main/resources/application.yml` · `CLAUDE.md` · `README.md`
- `sj-lab-admin` `service/IntegrationStatusService.java`(새 파일) · `controller/AdminController.java` · `IntegrationStatusServiceTest.java`(새 파일) · `CLAUDE.md` · `README.md`
- `sj-lab-admin-web` `src/components/IntegrationsPanel.js`(새 파일) · `src/components/AdminShell.js` · `src/components/AboutPage.js` · `src/App.js` · `src/api.js` · `CLAUDE.md` · `README.md`
- `sj-lab` `docs/system-architecture.md` · `README.md` · `history/history_v4.187.md`(새 파일) · `history/web/artifact.html` · `history/web/index.html`
- 연관 API: `GET /admin/integrations?refresh=`(새 API), `GET /estate|auth|map/internal/integrations`(서비스끼리만, 밖에서는 404)

## 3. 구현한 내용

- ✓ 세 서버에 같은 호출 기록기를 두고, 바깥을 부르는 곳마다 결과를 셉니다. 실패로 세는 것은 키 거절 · 앱 설정 · 한도 초과 · 상대 서버 오류 · 시간 초과 · 연결 실패뿐입니다. 결과 없음이나 틀린 비밀번호는 상대가 정상으로 답한 것이라 성공으로 셉니다.
- ✓ 기차 · 고속버스 시각표는 키 오류도 HTTP 200 으로 와서, 응답 안의 결과 코드를 읽어 키 오류와 한도 초과를 가립니다.
- ✓ 카카오 대중교통이 키 거절로 10분 쉬거나 한도로 자정까지 쉬는 것처럼, 서버가 스스로 멈춘 것도 "잠시 멈춤" 으로 보입니다.
- ✓ 관리자 서버가 Eureka 로 세 서버를 하나하나 찾아 기록을 받고, 서버가 여럿이면 숫자를 더합니다. 하루 한도는 가장 많이 쓴 서버의 수로 견줍니다.
- ✓ 상태는 정상 · 아직 안 부름 · 꺼짐 · 잠시 멈춤 · 키 오류 · 상대 한도 초과 · 일부 서버만 키 · 하루 한도 다 씀 · 한도 가까움 · 실패 잦음 열 가지이고, 키 오류는 위험, 한도 · 실패는 주의로 맨 위에 경고합니다.
- ✓ 게이트웨이가 서비스끼리만 부르는 주소(`/서비스/internal/...`)를 맨 앞에서 404 로 막고, 모든 요청에 표식 헤더를 붙여 서버도 한 번 더 막습니다.

## 4. 건드리지 않은 것

- 수집 배치(scheduler)의 공공데이터 키는 기록기를 달지 않았습니다. 수집이 도는지는 수집 현황 탭의 마지막 적재 시각으로 봅니다. 화면 아래 안내 글에도 적었습니다.
- 시험 호출을 따로 보내지 않습니다. 아무도 길찾기를 안 쓴 날은 "아직 안 부름" 으로 남습니다.
- 서비스 상태 탭은 그대로 두었습니다(우리 서버를 보는 화면이라 대상이 다릅니다).
- DB 는 읽지도 쓰지도 않습니다. 쿠버네티스 설정과 Secret 도 바꾸지 않았습니다.
- 아직 저장 · 올리기는 하지 않았습니다.

## 5. 예외 처리

- 기록은 서버 메모리라 서버를 다시 띄우면 0 부터 셉니다. 그래서 "아직 안 부름" 은 문제로 보지 않습니다.
- 서버 하나가 아직 이 기능이 없는 판이면 "배포 전 판" 으로, 일부만 받았으면 "일부만" 으로 적고 나머지 서버 값으로 그립니다.
- 키가 없는 연동은 "꺼짐" 으로 보이고 경고하지 않습니다.
- 관리자 응답이 실패하면 오류 줄만 뜨고 다시 묻기를 반복하지 않습니다.
- 응답에는 키 · 주소 · 응답 본문 · 사람 정보가 없어 둘러보기 계정도 같은 값을 봅니다.

## 6. 확인한 것

- ✓ 다섯 저장소의 단위 시험이 모두 통과했습니다(임장 노트 55 · 로그인 15 · 시설물 1 · 관리자 63, 새 시험 9개 포함).
- ✓ 로컬에서 세 서버를 새 판으로 띄우고 실제로 불렀습니다. TMAP 1번, QFieldCloud 3번(로그인 · 조직 조회 · 틀린 비밀번호 로그인)이 관리자 응답에 그대로 잡혔습니다.
- ✓ 시험용 게이트웨이(8101)에서 `/estate|auth|map/internal/integrations` 는 404, 우회 주소(`/./` · `%2e` · `;a=1` · 대문자)도 400 · 404 였고, 다른 경로는 그대로 200 이었습니다.
- ✓ 표식 헤더를 붙여 서버를 직접 부르면 404, 없으면 200 이었습니다.
- ✓ 가짜 응답으로 여섯 가지 폭(360 · 390 · 430 · 768 · 1500 · 2316)에서 가로 넘침과 콘솔 오류가 0건이었고, 캡처로 카드와 한도 막대를 확인했습니다.

## 접속 URL

| 이름 | 주소 |
|---|---|
| 작업 로그 발행 페이지 | https://claude.ai/artifact/HhEYu2UmxSko5h8uef7hB9 |
| 관리자 페이지(운영) | https://sj-lab.co.kr/admin/ |
| 관리자 페이지(로컬) | http://localhost:4300 |
