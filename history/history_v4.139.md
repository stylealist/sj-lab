# 관리자 페이지 권한 기준 변경 (QFieldCloud 조직 admin)

- 날짜: 2026-12-18
- 발행 페이지: https://claude.ai/artifact/HhEYu2UmxSko5h8uef7hB9

## 1. 뭐 했는지

관리자 페이지에 들어갈 수 있는 계정을 쿠버네티스 Secret(`admin-credentials`)의 `ADMIN_USERNAMES` 목록으로 정하던 것을, QFieldCloud 조직(Organizations)에서 admin 역할인 계정으로 바꿨습니다. 조직 소유자도 QFieldCloud가 admin으로 알려 주므로 함께 들어갑니다.

QFieldCloud DB에 직접 붙는 방법도 검토했지만, 로그인한 사람 자신의 QFieldCloud 토큰으로 `GET /api/v1/users/{아이디}/organizations/`를 부르면 조직별 역할(`membership_role`)이 온다는 것을 확인했습니다. 그래서 새 DB 계정이나 Secret 없이 로그인 서버가 로그인할 때 한 번 묻고, 그 결과를 서명된 출입증에 담도록 했습니다. 서비스 계정으로는 남의 조직 구성원 목록을 볼 수 없어(403) 이 방법을 골랐습니다.

```
배포 성공했어 그리고 관리자페이지 접속 권한을 쿠버에서 설정하는게 아니라 qfieldcloud에 계정 권한을 확인해서 admin 권한을 가진것만 admin이 되도록 수정해줘
```

(관리자 기준을 묻는 질문에 사용자가 "Organizations 에서 admin으로 role을 설정한 계정"이라고 답했습니다.)

## 2. 본 파일 / 바뀐 파일

- `sj-lab-authserver` `QfieldCloudAuthService.java` · `QfieldAccount.java`(새 파일) · `JwtService.java` · `AuthController.java` · `QfieldCloudAuthServiceTest.java`(새 파일) · `CLAUDE.md` · `README.md`
- `sj-lab-admin` `AdminAccessGuard.java` · `AuthUser.java`(새 파일) · `AuthClient.java` · `AdminController.java` · `AdminService.java` · `application.yml` · `AdminAccessGuardTest.java` · `AdminApplicationTests.java` · `CLAUDE.md` · `README.md`
- `sj-lab-admin-web` `App.js` · `AccessDenied.js` · `AboutPage.js` · `README.md`
- `sj-lab-k8s-manifests` `sj-lab-admin/templates/deployment.yaml` · `sj-lab-admin/values.yaml` · `CLAUDE.md` · `README.md`
- `sj-lab` `docs/system-architecture.md` · `docs/k8s-runbook.md` · `docs/k8s-secrets.md` · `docs/dev-environment.md` · `docs/jenkins/sj-lab-admin-web-pipeline.groovy` · `docs/jenkins/sj-lab-admin-web-job-config.xml` · `scripts/local-stack.ps1` · `README.md` · `history/history_v4.139.md`(새 파일) · `history/web/artifact.html` · `history/web/index.html`

## 3. 구현한 내용

- [x] 로그인 서버가 로그인할 때 QFieldCloud에 조직 역할을 묻고, admin인 조직이 있으면 출입증에 `qfc_org_admin: true`를 담습니다. `GET /auth/me`가 이 값을 함께 돌려줍니다.
- [x] 세션 쿠키로 출입증을 다시 받을 때(`/auth/session`)는 로그인 때 값을 이어받습니다.
- [x] 관리자 서버는 계정 목록 설정을 없애고 `qfc_org_admin` 값만 봅니다. `/admin/me`와 `/admin/status`에 판정 기준(`admin_source`)이 나옵니다.
- [x] 관리자 화면의 403 안내 문구를 새 기준으로 바꾸고, 폰에서 제목이 낱말 중간에서 끊기지 않게 했습니다.
- [x] 차트에서 `ADMIN_USERNAMES` 환경변수를 뺐습니다. 운영 확인 절차 문서에 배포 순서와 옛 Secret 지우는 명령(5-4)을 적었습니다.

## 4. 건드리지 않은 것

- QFieldCloud DB에는 붙지 않습니다. 새 DB 계정과 Secret도 만들지 않았습니다.
- 공개 API와 부동산 서버는 바꾸지 않았습니다. 둘 다 `/auth/me`의 `username`만 읽어 새 값이 붙어도 그대로 동작합니다.
- 쿠버네티스의 옛 `admin-credentials` Secret은 지우지 않았습니다. 지우는 명령만 적어 두었습니다.

## 5. 예외 처리

- QFieldCloud 역할 조회가 실패해도 로그인은 막지 않고 관리자 아님으로 처리합니다. 관리자 페이지 하나 때문에 다른 사이트 로그인이 막히지 않게 하려는 것입니다.
- 로그인 서버가 옛 판이거나 바뀌기 전에 받은 출입증이면 값이 없어 관리자 아님(403)입니다. 그래서 배포는 로그인 서버가 먼저입니다.
- QFieldCloud에서 역할을 주거나 빼면 다시 로그인해야 반영됩니다. 안내 문구에 그 내용을 적었습니다.

## 6. 확인한 것

- [x] 로그인 서버 테스트 4개, 관리자 서버 테스트 3개가 모두 통과했습니다.
- [x] 로컬 게이트웨이에서 조직 소유자 계정은 `/admin/overview` 200, 체험용 계정은 403, 세션으로 다시 받은 출입증도 200, 잘못된 출입증은 401이었습니다.
- [x] 부동산 내 정보와 공개 API 키 조회가 새 출입증으로 그대로 200이었습니다.
- [x] 관리자 화면을 360 · 390 · 430 · 768 · 1500 폭에서 열어 체험용 계정은 403 안내, 조직 소유자는 대시보드가 나왔고 가로 넘침과 콘솔 오류는 0건이었습니다.
- [x] `helm lint`와 `helm template`이 통과했습니다.

## 접속 URL

| 이름 | 주소 |
|---|---|
| 작업 로그 발행 페이지 | https://claude.ai/artifact/HhEYu2UmxSko5h8uef7hB9 |
| 관리자 페이지 (운영) | https://sj-lab.co.kr/admin/ |
| QFieldCloud (조직 역할 설정) | https://qfield.sj-lab.co.kr |
