# 관리자 페이지 서버 · 화면 추가 · 허브 어드민 이름 변경

- 날짜: 2026-12-17
- 발행 페이지: https://claude.ai/artifact/HhEYu2UmxSko5h8uef7hB9

## 1. 뭐 했는지

허브의 관리 탭에 비활성 상태로 자리만 잡아 둔 어드민의 이름을 관리자 페이지로 바꾸고, 부동산과 같은 구성으로 서버와 화면을 새로 만들었습니다.

서버는 sj-lab-admin(포트 8130, 경로 /admin)으로 만들었습니다. 부동산 서버(sj-lab-estate)와 같은 Spring Boot 3.3.2, Java 17, MyBatis, Eureka 구성입니다. 서비스 상태판, 회원 현황, OpenAPI 사용량, 배치 적재 현황을 모두 읽기 전용으로 조회합니다. 접근은 환경변수 ADMIN_USERNAMES 에 적힌 관리자 계정만 허용하고 나머지 계정은 403으로 막습니다.

화면은 sj-lab-admin-web(포트 4300, 운영 경로 sj-lab.co.kr/admin/)으로 만들었습니다. 부동산 화면(sj-lab-estate-web)과 같은 React 18, Webpack 5, 인라인 스타일 구성입니다. 시설물 관리, API 센터, SJ 임장 노트의 공통 딥 네이비 톤을 바탕으로 하고 관리 그룹의 딥 인디고 색을 포인트로 맞췄습니다. 일별 호출량 차트는 외부 라이브러리 없이 화면 폭에 맞춰 직접 그립니다.

게이트웨이(/admin/** 라우트), 중앙 인증 서버(localhost:4300 리다이렉트 허용), 허브(관리자 페이지 카드 활성화)를 연결했습니다. 운영 배포에 쓰는 Helm 차트, Nginx /admin/ 경로, Jenkins 파이프라인과 XML, ArgoCD 정의, 로컬 스택 기동 스크립트, 운영 확인 스크립트도 함께 넣었습니다.

```
현재 관리탭에 활성화되어있지않은 어드민 서버와 프론트 페이지를 만드려고해 부동산과 같은 서버, 프론트 스펙으로 만들어줘 그리고 어드민을 관리자 페이지로 바꿔주고
```

## 2. 본 파일 / 바뀐 파일

- `sj-lab-admin` (새 저장소) `pom.xml` · `Dockerfile` · `CLAUDE.md` · `README.md` · `src/main/resources/application.yml` · `src/main/resources/application-local.yml` · `src/main/resources/mapper/AdminMapper.xml` · `src/main/java/com/sjlab/admin/**` (10개 파일) · `src/test/java/com/sjlab/admin/**` (2개 파일)
- `sj-lab-admin-web` (새 저장소) `package.json` · `webpack.config.js` · `.babelrc` · `CLAUDE.md` · `README.md` · `public/index.html` · `public/favicon.svg` · `src/index.js` · `src/App.js` · `src/api.js` · `src/theme.js` · `src/useIsPhone.js` · `src/components/Header.js` · `AccessDenied.js` · `OverviewPanel.js` · `ServicesPanel.js` · `MembersPanel.js` · `OpenApiPanel.js` · `BatchesPanel.js` · `AboutPage.js` · `ContactPage.js`
- `sj-lab-hub` `src/App.js` · `CLAUDE.md` · `README.md`
- `sj-lab-apigateway` `src/main/resources/application.yml` · `README.md`
- `sj-lab-authserver` `src/main/resources/static/login.html` · `CLAUDE.md` · `README.md`
- `sj-lab-k8s-manifests` `sj-lab-admin/**` (새 차트 7개 파일) · `sj-lab-webserver/files/nginx-set.conf` · `CLAUDE.md` · `README.md`
- `sj-lab` `scripts/local-stack.ps1` · `scripts/check-prod-sites.ps1` · `docs/jenkins/sj-lab-admin-pipeline.groovy` (새 파일) · `docs/jenkins/sj-lab-admin-job-config.xml` (새 파일) · `docs/jenkins/sj-lab-admin-web-pipeline.groovy` (새 파일) · `docs/jenkins/sj-lab-admin-web-job-config.xml` (새 파일) · `docs/jenkins/sj-lab-hub-pipeline.groovy` · `docs/jenkins/README.md` · `docs/argocd/sj-lab-admin-application.yaml` (새 파일) · `docs/k8s-secrets.md` · `docs/k8s-runbook.md` · `docs/dev-environment.md` · `docs/system-architecture.md` · `README.md` · `history/history_v4.132.md` (새 파일) · `history/web/artifact.html` · `history/web/index.html`

## 3. 구현한 내용

- [x] sj-lab-admin 조회 서버를 만들었습니다. 서비스 상태판(/admin/services), 회원 현황(/admin/members), OpenAPI 사용량(/admin/openapi), 배치 적재 현황(/admin/batches), 종합 요약(/admin/overview), 권한 확인(/admin/me), 상태 확인(/admin/status)을 제공합니다.
- [x] 환경변수 ADMIN_USERNAMES 에 등록된 계정만 접근하도록 권한 검사를 넣었습니다. DB 연결은 읽기 전용으로만 열고 카카오 토큰과 API 키 해시는 조회하지 않습니다.
- [x] sj-lab-admin-web 관리자 화면을 만들었습니다. 종합, 서비스 상태, 회원 현황, API 사용량(일별 호출량 인라인 SVG 차트), 배치 상태, 소개, 저장소 · 문의 탭을 제공합니다.
- [x] 허브의 어드민 카드를 관리자 페이지로 이름 바꾸고 활성화했습니다. 로컬에서는 localhost:4300, 운영에서는 /admin 으로 이동합니다.
- [x] 게이트웨이에 /admin/** 라우트를 넣고 인증 서버의 리다이렉트 허용 목록에 localhost:4300 을 더했습니다.
- [x] Helm 차트(sj-lab-admin), Nginx /admin/ 경로, Jenkins 파이프라인과 XML, 허브 잡의 admin 폴더 보호, ArgoCD Application, 로컬 스택과 운영 확인 스크립트를 추가했습니다.

## 4. 건드리지 않은 것

- 회원 차단, API 키 폐기, 배치 수동 실행 같은 쓰기 기능은 넣지 않았습니다. 첫 버전은 조회 전용으로 두었습니다.
- 관리자 API는 운영 내부 정보라 공개 API(sj-lab-openapi) 카탈로그에는 열지 않았습니다.
- 운영 클러스터 Secret 생성, ArgoCD 등록, Jenkins 잡 등록, git 저장과 올리기는 실행하지 않았습니다. 실행 명령은 docs/k8s-runbook.md 에 적어 두었습니다.
- 기존에 실행 중이던 로컬 스택 프로세스는 건드리지 않고 별도 포트(8131, 4301)에서만 시험한 뒤 종료했습니다.

## 5. 예외 처리

- 로그인하지 않은 요청은 401로 막고, ADMIN_USERNAMES 가 비어 있거나 허용 목록에 없는 계정은 403으로 차단합니다. 화면에는 허브로 돌아가기와 다른 계정으로 로그인 버튼이 있는 접근 제한 안내를 띄웁니다.
- DB 접속 정보가 없어도 서버는 정상 기동하며 /admin/status 와 서비스 상태판은 동작합니다. DB 가 필요한 칸만 준비되지 않음으로 안내합니다.
- 표가 아직 없거나 현재 계정에 조회 권한이 없는 표(예: qfield.facility_total_view)는 표 존재와 권한을 먼저 확인해 오류 대신 미연동 상태로 표시합니다.
- 대용량 실거래 표(2,100만 건)는 전체 행을 세지 않고 통계 추정치와 최신 거래월 범위만 읽어 빠르게 응답합니다.

## 6. 확인한 것

- [x] sj-lab-admin Maven 빌드와 테스트 3건(컨텍스트 로딩 1건, 권한 판정 2건)이 모두 통과했습니다.
- [x] sj-lab-admin-web, sj-lab-hub 프로덕션 웹팩 빌드가 모두 오류 없이 통과했습니다.
- [x] sj-lab-apigateway(JDK 17), sj-lab-authserver 테스트가 모두 통과했습니다.
- [x] Helm 차트 검사(helm lint sj-lab-admin, sj-lab-webserver)에서 실패 0건이 나왔습니다.
- [x] 실제 DB와 로컬 Eureka 에 연결해 7개 API를 시험했습니다. 서비스 8개 중 6개 정상, 활동 회원 2명, OpenAPI 키 3개(14일 호출 22건), 배치 표 15개 중 13개 정상(약 2,224만 행) · 1개 빈 표 · 1개 권한 없음으로 오류 없이 응답했고 비인증 요청은 401이 나왔습니다.
- [x] 화면 폭 360 · 390 · 430 · 768 · 1500 다섯 폭에서 7개 탭 전체를 확인해 가로 넘침 0건, 콘솔 오류 0건, 페이지 오류 0건을 확인했습니다. 데스크톱과 휴대폰 캡처 화면을 보고 네 번째 요약 카드 줄바꿈 어긋남을 바로 보정했습니다.
- [x] 허브 화면에서 어드민 글자가 0건이고 관리자 페이지 카드가 활성화된 것을 확인했습니다.
- [ ] 운영에 올리기 전에 docs/k8s-runbook.md 5-3절 순서대로 admin-credentials Secret 생성, ArgoCD 등록, Jenkins 잡 생성과 허브 잡 갱신을 진행해야 합니다.

## 접속 URL

| 이름 | 주소 |
|---|---|
| 작업 로그 발행 페이지 | https://claude.ai/artifact/HhEYu2UmxSko5h8uef7hB9 |
| 관리자 페이지 (로컬) | http://localhost:4300/ |
| 관리자 페이지 (운영) | https://sj-lab.co.kr/admin/ |
| 관리자 API 상태 (로컬) | http://localhost:8130/admin/status |
| 허브 (로컬) | http://localhost:3000/ |
