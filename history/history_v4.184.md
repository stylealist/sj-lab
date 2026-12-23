# 관리자 페이지 배포 · 가동 탭 추가

- 날짜: 2026-12-23

## 1. 뭐 했는지

관리자 페이지에 "배포 · 가동" 탭을 만들었습니다(관리자 후보 4번). 서비스마다 지금 떠 있는 판(이미지 태그), 언제 떴는지, 몇 번 다시 시작했는지, 마지막으로 왜 꺼졌는지(메모리 초과 등), 메모리를 한도의 몇 % 쓰는지를 한 화면에서 봅니다. 오늘 운영 노드가 메모리 부족으로 멈췄고 관리자 서버 배포도 몇 번 멈췄는데, 관리자 페이지에서는 그것을 알 길이 없었습니다.

```
4번 진행해줘
```

## 2. 본 파일 / 바뀐 파일

- 본 파일: `sj-lab-admin` `ServiceStatusService.java` · `SiteCheckService.java` · `StaleCache.java` · `TourMasker.java`, `sj-lab-admin-web` `SitesPanel.js` · `App.js` · `AdminShell.js`, `sj-lab-k8s-manifests` `sj-lab-admin` 차트, `docs/argocd/sj-lab-admin-application.yaml`
- `sj-lab-admin` `service/KubeClient.java`(새 파일) · `service/DeployStatusService.java`(새 파일) · `test/.../DeployStatusServiceTest.java`(새 파일) · `service/TourMasker.java` · `controller/AdminController.java` · `CLAUDE.md` · `README.md`
- `sj-lab-admin-web` `src/components/DeploysPanel.js`(새 파일) · `src/App.js` · `src/api.js` · `src/components/AdminShell.js` · `src/components/AboutPage.js` · `CLAUDE.md` · `README.md`
- `sj-lab-k8s-manifests` `sj-lab-admin/templates/rbac.yaml`(새 파일) · `sj-lab-admin/templates/deployment.yaml` · `sj-lab-admin/values.yaml` · `CLAUDE.md` · `README.md`
- `sj-lab` `docs/system-architecture.md` · `docs/k8s-runbook.md` · `README.md` · `history/history_v4.184.md`(새 파일) · `history/web/artifact.html` · `history/web/index.html`
- 연관 API: `GET /admin/deploys`(새로 생김)

## 3. 구현한 내용

- ✓ 관리자 서버가 쿠버네티스 API 에서 파드 · Deployment · StatefulSet · 파드 메모리 사용량을 읽어 서비스마다 판 · 바꾸는 중인 판 · 가동 시간 · 재시작 횟수 · 마지막 종료 이유와 시각 · 메모리 사용량과 한도를 정리합니다.
- ✓ 배포가 시간 안에 안 끝남, 서버가 뜨지 못함(CrashLoopBackOff 등), 24시간 안 메모리 초과(OOMKilled), 한도의 95% 이상은 위험으로, 바꾸는 중, 다른 재시작, 85% 이상, Pending, 쫓겨난 서버(Evicted)는 주의로 알립니다.
- ✓ 관리자 서버 차트에 전용 서비스 계정과 읽기 전용 권한을 넣었습니다. 같은 네임스페이스의 파드 · Deployment · StatefulSet · 메모리 사용량을 읽기만 하고 Secret 은 읽지 못합니다.
- ✓ 화면은 경고 → 숫자 네 개(준비된 서버 · 마지막으로 뜬 서비스 · 24시간 안 재시작 · 메모리 사용 합계) → 서비스 카드 → 한도 없는 서비스 안내 순서입니다. 메뉴는 모니터링 묶음의 서비스 상태 다음입니다.
- ✓ 둘러보기 계정에는 노드 이름과 Eureka 인스턴스 이름을 가려서 보냅니다.

## 4. 건드리지 않은 것

- 다른 서비스 차트와 `image.tag` 는 바꾸지 않았습니다.
- 노드 정보(노드 메모리 압박 등)는 클러스터 전체 권한이 필요해 넣지 않았습니다.
- DB 는 읽지도 쓰지도 않습니다.
- 저장, 올리기는 하지 않았습니다.

## 5. 예외 처리

- 클러스터 밖(로컬)이거나 권한이 없거나 API 가 실패하면 Eureka 에 등록된 시각만으로 가동 시간을 보여 주고, 그 이유를 화면 맨 위에 적습니다.
- metrics-server 가 없으면 메모리 사용량만 비고 판 · 재시작 · 한도는 그대로 보입니다.
- 파드 목록에는 환경변수 값도 함께 오지만, 정해 둔 칸만 골라 담아 응답에 옮기지 않습니다. 이미지 주소도 레지스트리 주소를 빼고 이름과 태그만 보냅니다.
- 메모리 합계 비율은 한도가 있는 서비스끼리만 견줍니다. 한도 없는 DB · Jenkins 까지 더하면 100% 를 넘어 엉뚱한 숫자가 나왔습니다.

## 6. 확인한 것

- ✓ 관리자 서버 시험 59개가 모두 통과했습니다(새 시험 8개: 메모리 단위, 이미지 태그, 배포 중 · 멈춤, 메모리 초과, Evicted, 환경변수가 응답에 없음, 둘러보기 가림).
- ✓ 차트 검사(helm lint)가 통과했고, 렌더링 결과에 서비스 계정 · Role · 연결과 `serviceAccountName` 이 들어갔습니다. `rbac.create: false` 면 셋 다 빠집니다.
- ✓ 로컬 관리자 서버로 실제 호출해 Eureka 대비 동작(6개 서비스 가동 시간, 0.3초)과 둘러보기 가림을 확인했습니다.
- ✓ 가짜 응답으로 여섯 가지 폭(360 · 390 · 430 · 768 · 1500 · 2316)에서 가로 넘침과 콘솔 오류가 0건이었습니다. 실패 응답(502)일 때 한 번만 묻고 오류를 보이는 것도 확인했습니다.
- ☐ 배포 뒤 운영에서 쿠버네티스 정보가 실제로 읽히는지 봐야 합니다(`docs/k8s-runbook.md` 5-7).

## 접속 URL

| 이름 | 주소 |
|---|---|
| 작업 로그 발행 페이지 | https://claude.ai/artifact/HhEYu2UmxSko5h8uef7hB9 |
| 관리자 페이지(운영) | https://sj-lab.co.kr/admin/ |
| 관리자 페이지(로컬) | http://localhost:4300 |
