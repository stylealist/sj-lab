# 쿠버네티스 실행 명령 모음 (사용자 실행용)

**쿠버네티스 작업은 에이전트가 실행하지 않습니다. 명령만 만들어 드리고, 실행은 사용자가 합니다**
(2026-11-16 정해진 방식). 그래서 이 문서는 "설명"이 아니라 **그대로 복사해 쓰는 명령 모음**입니다.
새 작업이 생기면 에이전트가 이 문서에 그 작업의 명령 블록을 추가합니다.

관련 문서: Secret 의 이름·용도는 `k8s-secrets.md`, 배포 경로(Jenkins → ArgoCD)는
`system-architecture.md` 의 "배포 경로", 로컬 포트·기동은 `dev-environment.md`.

## 0. 준비 — 클러스터에 붙기

에이전트 작업 PC(`C:\developer\workspace`)에는 `kubectl` 프로그램만 있고 **접속 설정이 없습니다**
(2026-11-16 확인: `kubectl config current-context` → `current-context is not set`).
명령을 실행하는 곳에서 아래가 되는지 먼저 확인하세요.

```powershell
kubectl config current-context
kubectl get nodes
kubectl get pods -n sj-lab
```

붙지 않으면 kubeconfig 를 가져옵니다.

```bash
# 마스터 노드에서 내용을 복사
cat ~/.kube/config
```

```powershell
# 작업 PC 에 저장(붙여넣기)
New-Item -ItemType Directory -Force "$env:USERPROFILE\.kube"
notepad "$env:USERPROFILE\.kube\config"
```

- `server:` 주소가 `127.0.0.1`·내부 IP 면 외부에서 안 닿습니다 — 마스터의 **공인 주소**로 바꾸세요.
- 이 파일은 **클러스터 전체 권한**입니다. 저장소에 올리지 마세요(`~/.kube/config` 는 git 밖).
- NKS 콘솔을 쓰면 **클러스터 상세 → kubeconfig 다운로드**가 더 간단합니다.

## 1. 상태 보기

```powershell
kubectl get pods -n sj-lab
kubectl get deploy -n sj-lab
kubectl get svc -n sj-lab
kubectl get secret -n sj-lab
```

```powershell
# 로그(마지막 50줄)
kubectl logs -n sj-lab deploy/mapservice-rest   --tail=50
kubectl logs -n sj-lab deploy/sj-lab-scheduler  --tail=50
kubectl logs -n sj-lab deploy/sj-lab-estate     --tail=50
kubectl logs -n sj-lab deploy/sj-qfieldsync     --tail=50
```

운영 동작 확인:

```powershell
curl.exe -s https://api.sj-lab.co.kr/estate/status
curl.exe -s -o NUL -w "%{http_code}`n" https://sj-lab.co.kr/map/
curl.exe -s -o NUL -w "%{http_code}`n" https://sj-lab.co.kr/estate/
```

## 2. 파드가 안 뜰 때

```powershell
kubectl get pods -n sj-lab
kubectl describe pod -n sj-lab <파드이름> | findstr /i "error reason message secret image"
kubectl logs -n sj-lab <파드이름> --previous --tail=50
```

자주 보는 증상:

| 증상 | 뜻 |
|---|---|
| `ImagePullBackOff` | 레지스트리에서 이미지를 못 받음 — `ncp-registry-secret` 확인 |
| `CreateContainerConfigError` | 참조하는 Secret·키가 없음(`optional` 아닌 항목) |
| `CrashLoopBackOff` | 떴다가 죽음 — 위 `logs --previous` 로 원인 확인 |
| 게이트웨이가 503 | 롤아웃 중(옛 파드 종료 ~ 새 파드 Eureka 등록 사이). 몇 초 뒤 재확인 |

## 3. 재시작 · 되돌리기

```powershell
kubectl rollout restart deployment/<이름> -n sj-lab
kubectl rollout status  deployment/<이름> -n sj-lab

kubectl rollout history deployment/<이름> -n sj-lab
kubectl rollout undo    deployment/<이름> -n sj-lab
```

**DB 파드는 함부로 재시작하지 마세요** — 모든 서비스가 함께 끊깁니다.

## 4. Secret 보기 · 만들기

```powershell
# 목록과 키 이름만(값은 안 보임)
kubectl get secret -n sj-lab
kubectl get secret <이름> -n sj-lab -o jsonpath="{.data}"

# 파드에 주입됐는지 이름만 확인(값은 찍지 말 것)
kubectl exec -n sj-lab deploy/<이름> -- printenv | findstr /i "<환경변수이름>"
```

새로 만들거나 갱신할 때는 **셸 히스토리에 값이 남지 않게** `read -s` 로 입력받습니다.

```bash
read -rsp '비밀번호: ' PW; echo

kubectl create secret generic <이름> -n sj-lab \
  --from-literal=username='<계정>' \
  --from-literal=password="$PW" \
  --dry-run=client -o yaml | kubectl apply -f -

unset PW
```

- 이미 있으면 위 `--dry-run | apply` 가 덮어씁니다.
- **Secret 은 기동할 때 읽힙니다** — 바꾼 뒤 `rollout restart` 를 해야 반영됩니다.
- DB 접속 주소는 클러스터 안 서비스 이름(`postgresql-sjlab:5432`)으로 넣습니다. 파드가
  공인 IP·NodePort 로 돌아 나갈 필요가 없고, 그 주소는 바뀔 수 있습니다.

## 4-1. 카카오 알림 키 (2026-11-27)

목표가에 닿으면 **카카오톡 "나와의 채팅"** 으로 알리는 기능입니다. 운영에서는 **앱 키가 없어
꺼져 있습니다** — 아래 Secret 을 만들면 켜집니다. 키가 없어도 파드는 정상이고 그 기능만
꺼지므로, 급하지 않으면 아무 때나 해도 됩니다.

### 지금 꺼져 있는지 확인 (로그인 불필요)

```powershell
curl.exe https://api.sj-lab.co.kr/estate/member/kakao/status
# configured:false  → 키 없음(지금 상태)
# ready:true        → 켜짐
```

### ① Secret 만들기

값이 셸 히스토리에 남지 않게 `read -s` 로 입력받습니다. **키 값을 명령에 직접 적지 마세요.**

```bash
read -rsp '카카오 REST API 키: ' KAKAO; echo

kubectl create secret generic kakao-credentials -n sj-lab   --from-literal=restApiKey="$KAKAO"   --dry-run=client -o yaml | kubectl apply -f -

unset KAKAO
```

카카오 개발자 화면에서 **Client Secret 을 켜 두었다면** 그 값도 함께 넣습니다(꺼 두었으면 넣지 않습니다).

```bash
read -rsp '카카오 REST API 키: ' KAKAO; echo
read -rsp '카카오 Client Secret: ' KSEC; echo

kubectl create secret generic kakao-credentials -n sj-lab   --from-literal=restApiKey="$KAKAO"   --from-literal=clientSecret="$KSEC"   --dry-run=client -o yaml | kubectl apply -f -

unset KAKAO KSEC
```

### ② 파드 다시 띄우기

**Secret 은 기동할 때 읽힙니다.** 만들기만 하면 반영되지 않습니다.

```powershell
kubectl rollout restart deploy/sj-lab-estate -n sj-lab
kubectl rollout status  deploy/sj-lab-estate -n sj-lab --timeout=180s
```

### ③ 켜졌는지 확인

```powershell
# 값이 아니라 "이름이 들어갔는지" 만 본다
kubectl exec -n sj-lab deploy/sj-lab-estate -- printenv | findstr /i "KAKAO_"

curl.exe https://api.sj-lab.co.kr/estate/member/kakao/status
# {"ready":true,"configured":true,...} 가 나오면 끝
```

### ④ 카카오 개발자 화면에도 운영 주소를 등록 (이게 빠지면 KOE006)

**앱 → 플랫폼 키 → REST API 키 [상세 설정] → 카카오 로그인 리다이렉트 URI**

```
https://sj-lab.co.kr/estate/
```

**끝의 `/` 까지 정확히** 같아야 합니다. `https://sj-lab.co.kr/` 만 등록돼 있으면 **다른 주소로
취급**돼 운영에서 `KOE006` 이 납니다(로컬에서 이미 한 번 겪었습니다).

### 설정이 맞는지 미리 검사하기

사용자가 카카오 로그인을 하지 않아도 **가짜 코드로 자격증명만** 확인할 수 있습니다.

```powershell
curl.exe -s -X POST https://kauth.kakao.com/oauth/token `
  -d "grant_type=authorization_code&client_id=<REST API 키>&redirect_uri=https%3A%2F%2Fsj-lab.co.kr%2Festate%2F&code=NOT_A_REAL_CODE"
```

| 응답 | 뜻 |
|---|---|
| `KOE320` (invalid_grant) | **키 · Client Secret 통과.** Redirect URI 는 따로 봐야 합니다(아래) |
| `KOE010` (invalid_client) | Client Secret 이 켜져 있는데 안 보낸 것 |
| `KOE006` | Redirect URI 가 등록돼 있지 않음 |

**Redirect URI 는 이 검사로 가려지지 않습니다**(2026-12-17 실측). 등록하지 않은 주소를 넣어도
카카오가 코드를 먼저 보고 `KOE320` 으로 답했습니다. 동의 화면 주소도 로그인 화면으로 먼저
넘어가 그 자리에서는 따지지 않습니다. **실제로 한 번 연결해 봐야** 압니다.

### 카카오 앱을 바꿀 때 (2026-12-17)

카카오맵 무료 한도는 **개발자 계정에서 처음 카카오맵을 켠 앱 하나에만** 줍니다. 그래서 알림용
앱("부동산 알림")을 무료 한도가 있는 앱("주소")으로 바꿨습니다. 같은 일을 다시 할 때 순서입니다.

1. 새 앱에 설정을 다시 합니다(카카오 개발자 화면).
   - **[카카오 로그인] > [사용 설정]** 을 ON.
   - **[앱] > [플랫폼 키] > [REST API 키]** 의 **카카오 로그인 리다이렉트 URI** 에
     `https://sj-lab.co.kr/estate/` · `http://localhost:4200/`.
   - 같은 화면의 **호출 허용 IP** 가 정해져 있으면 **운영 서버가 밖으로 나가는 IP** 와 작업 PC IP 를
     넣습니다. 빠지면 `401 ip mismatched! callerIp=…` 입니다. 운영 IP 는 아래로 봅니다.
     ```powershell
     kubectl exec -n sj-lab deploy/sj-lab-estate -- wget -qO- https://ifconfig.me
     kubectl exec -n sj-lab deploy/sj-lab-estate -- curl -s https://ifconfig.me
     ```
   - **[카카오 로그인] > [동의항목] > [접근권한]** 탭의 **카카오톡 메시지 전송** 을 **선택 동의** 로.
     첫 탭(개인정보)에는 없습니다. 빠지면 연결할 때 `KOE205` 입니다.
   - 같은 화면의 **클라이언트 시크릿** 이 켜져 있으면 그 값도 Secret 에 넣습니다(위 ① 두 번째 명령).
2. 위 **① Secret 만들기** 명령으로 새 키를 덮어쓰고 **② 파드 다시 띄우기**.
3. **이미 연결한 사람은 모두 다시 연결해야 합니다.** 연결(갱신 토큰)이 옛 앱에 묶여 있어 새 키로는
   보내지지 않습니다. 마이페이지 카카오 칸에서 **연결 해제 → 다시 연결 → 시험 발송**.
4. 시험 발송이 `HTTP 403, -402` 로 실패하면(마이페이지에는 "잠시 뒤 다시 시도" 로 보입니다)
   **메시지 전송 동의가 빠진 채 연결된 것**입니다. 다시 연결하면서 동의 화면의
   "카카오톡 메시지 전송" 에 체크합니다. 로컬에서 이렇게 다시 연결해 해결했습니다.
5. **대중교통도 같은 키로 부릅니다**(카카오맵 대중교통 경로 조회). 운영에서 길찾기가 `KEY_REJECTED`
   ("지금은 대중교통 길을 그리지 못합니다") 로 나오면 서버 기록에서 까닭을 봅니다.
   ```powershell
   kubectl logs deploy/sj-lab-estate -n sj-lab --since=30m | findstr "카카오 대중교통"
   ```
   | 기록 | 뜻 · 고칠 곳 |
   |---|---|
   | `HTTP 401 AccessDeniedError` | 호출 허용 IP 에 운영 서버 IP 가 없습니다(위 1번의 IP 확인 명령) |
   | `HTTP 403 NotAuthorizedError` | Secret 이 아직 카카오맵을 켜지 않은 옛 앱 키입니다(① Secret 다시 덮어쓰기) |

   키가 한 번 막히면 서버가 **10분 동안 카카오에 묻지 않습니다**. 고친 뒤 바로 보려면 서버를 다시 띄웁니다.

### 끄고 싶을 때

```powershell
kubectl delete secret kakao-credentials -n sj-lab
kubectl rollout restart deploy/sj-lab-estate -n sj-lab
```

Secret 이 없으면 **오류가 아니라 그 기능만** 꺼지고 화면이 연결 단추를 숨깁니다. 목표가 화면
배지·관심 담기·지도는 그대로 돕니다.

## 4-2. TMAP 길찾기 키 (2026-12-16)

임장 동선에서 단지 사이 **실제 길(걷기 · 차)** 을 그리는 기능입니다. 키가 없으면 화면이
지금처럼 **직선거리**로 보여 주고 파드는 정상이므로, 급하지 않으면 아무 때나 해도 됩니다.

키는 **SK open API(openapi.sk.com)** 에서 사용자가 직접 받습니다 — 가입 → 프로젝트 만들기 →
**TMAP 의 "보행자 경로안내" · "자동차 경로안내" 를 프로젝트에 추가** → App Key 복사.

### 지금 꺼져 있는지 확인 (로그인 불필요)

```powershell
curl.exe https://api.sj-lab.co.kr/estate/member/route/status
# "ready":false → 키 없음(지금 상태)
# "ready":true  → 켜짐
```

### ① Secret 만들기

값이 셸 히스토리에 남지 않게 `read -s` 로 입력받습니다. **키 값을 명령에 직접 적지 마세요.**

```bash
read -rsp 'TMAP App Key: ' TMAP; echo

kubectl create secret generic tmap-credentials -n sj-lab   --from-literal=appKey="$TMAP"   --dry-run=client -o yaml | kubectl apply -f -

unset TMAP
```

### ② 파드 다시 띄우기

**Secret 은 기동할 때 읽힙니다.** 만들기만 하면 반영되지 않습니다.
(차트에 `TMAP_APP_KEY` 가 들어간 버전이 배포된 뒤여야 합니다 — ArgoCD 가 동기화를 마쳤는지 먼저 볼 것.)

먼저 차트가 반영됐는지 봅니다. **배포 설정만 보므로 키 값은 찍히지 않습니다**
(`printenv` 는 값까지 찍으니 쓰지 말 것). 두 줄이 나오면 반영된 것입니다.

```bash
# 마스터 서버(리눅스) — findstr 이 없다(2026-12-16 실제로 겪음)
kubectl get deploy sj-lab-estate -n sj-lab -o yaml | grep -E "TMAP_APP_KEY|tmap-credentials"
```

```powershell
# 작업 PC(PowerShell)
kubectl get deploy sj-lab-estate -n sj-lab -o yaml | findstr "TMAP_APP_KEY tmap-credentials"
```

아무것도 안 나오면 ArgoCD 가 아직 동기화하지 않은 것입니다. 동기화하면 새 파드가 뜨며 키를
읽으니 아래 재시작은 건너뛰어도 됩니다.

```bash
kubectl rollout restart deploy/sj-lab-estate -n sj-lab
kubectl rollout status  deploy/sj-lab-estate -n sj-lab --timeout=180s
```

### ③ 켜졌는지 확인

```bash
curl -s https://api.sj-lab.co.kr/estate/member/route/status      # 마스터 서버
curl.exe https://api.sj-lab.co.kr/estate/member/route/status     # 작업 PC
# {"ready":true,...} 가 나오면 끝
```

화면에서는 **내 단지 → 일정 → 동선 보기** 를 누르면 카드에 **걷기 · 차 · 직선** 버튼이 생깁니다.

### 키가 맞는지 미리 검사하기 (서버를 거치지 않고)

```powershell
$k = Read-Host 'TMAP App Key' -AsSecureString
$plain = [Runtime.InteropServices.Marshal]::PtrToStringAuto([Runtime.InteropServices.Marshal]::SecureStringToBSTR($k))
curl.exe -s -X POST "https://apis.openapi.sk.com/tmap/routes/pedestrian?version=1&format=json" `
  -H "appKey: $plain" -H "Content-Type: application/json" `
  -d '{\"startX\":\"127.05066\",\"startY\":\"37.49375\",\"endX\":\"127.06551\",\"endY\":\"37.49744\",\"startName\":\"start\",\"endName\":\"end\",\"reqCoordType\":\"WGS84GEO\",\"resCoordType\":\"WGS84GEO\"}' | Select-String totalDistance
Remove-Variable plain, k
```

`totalDistance` 가 보이면 키가 맞습니다(도곡렉슬 → 은마 걷기). 401 · 403 이면 키가 틀렸거나
그 상품을 프로젝트에 추가하지 않은 것입니다.

### 끄고 싶을 때

```powershell
kubectl delete secret tmap-credentials -n sj-lab
kubectl rollout restart deploy/sj-lab-estate -n sj-lab
```

Secret 이 없으면 **오류가 아니라 그 기능만** 꺼지고 화면이 직선거리로 돌아갑니다.

## 4-3. 대중교통 키 (2026-12-17)

길찾기의 **대중교통(버스 · 지하철)** 경로를 우리 지도에 그리는 기능입니다. 키가 없어도 파드는
정상이고, 화면이 **카카오맵 · 네이버지도에서 보기** 버튼으로 넘겨 줍니다. 급하지 않습니다.

키는 **공공데이터포털(data.go.kr)** 계정 키입니다. 사용자가 직접
**"서울특별시_대중교통환승경로 조회 서비스"(15000414)를 활용신청**합니다(자동 승인).
수집(scheduler)에 쓰는 포털 키와 같은 값이어도 됩니다. **활용신청한 계정의 키**여야 합니다 —
2026-12-17 에는 예비 키(`APIS_SERVICE_KEY_2`) 계정으로 신청해 그 키만 통했습니다(첫 키는 401).
버스 길을 실제 노선대로 그리려면 같은 계정에서 **"서울특별시_노선정보조회 서비스"(15000193)** 도
활용신청합니다. Secret 은 따로 만들지 않습니다(같은 키). 신청 전에는 버스 길을 차 길로 어림합니다.

### 키가 통하는지 먼저 검사하기 (서버를 거치지 않고)

```powershell
$k = Read-Host '공공데이터포털 인증키' -AsSecureString
$plain = [Runtime.InteropServices.Marshal]::PtrToStringAuto([Runtime.InteropServices.Marshal]::SecureStringToBSTR($k))
$enc = if ($plain -match '%') { $plain } else { [uri]::EscapeDataString($plain) }
curl.exe -s "http://ws.bus.go.kr/api/rest/pathinfo/getPathInfoByBusNSub?serviceKey=$enc&startX=127.0276&startY=37.4979&endX=127.0655&endY=37.4974&resultType=json" | Select-Object -First 1
Remove-Variable plain, enc, k
```

`itemList` · `pathList` 가 보이면 통합니다(강남역 → 은마). 401 이거나
`SERVICE_KEY_IS_NOT_REGISTERED` 가 보이면 아직 활용신청이 반영되지 않은 것입니다(신청 뒤 1~2시간
걸릴 수 있습니다).

### ① Secret 만들기

```bash
read -rsp '공공데이터포털 인증키: ' TKEY; echo

kubectl create secret generic transit-credentials -n sj-lab   --from-literal=serviceKey="$TKEY"   --dry-run=client -o yaml | kubectl apply -f -

unset TKEY
```

### ② 파드 다시 띄우기

차트에 `SEOUL_TRANSIT_SERVICE_KEY` 가 들어간 버전이 배포된 뒤여야 합니다. 두 줄이 나오면 반영된 것입니다.

```bash
kubectl get deploy sj-lab-estate -n sj-lab -o yaml | grep -E "SEOUL_TRANSIT_SERVICE_KEY|transit-credentials"
kubectl rollout restart deploy/sj-lab-estate -n sj-lab
kubectl rollout status  deploy/sj-lab-estate -n sj-lab --timeout=180s
```

### ③ 켜졌는지 확인

```bash
curl -s https://api.sj-lab.co.kr/estate/member/route/status
# "transit_ready":true 가 나오면 끝
```

화면에서는 길찾기 카드의 **대중교통** 을 누르면 경로 목록과 지도 위 버스 · 지하철 선이 나옵니다.
**첫 경로를 받은 뒤 서버 로그의 `서울 환승경로 첫 응답` 한 줄을 볼 것.** 시간(분) · 거리(m)
단위를 확정하는 줄입니다.

```bash
kubectl logs deploy/sj-lab-estate -n sj-lab | grep "서울 환승경로"
```

### 끄고 싶을 때

```bash
kubectl delete secret transit-credentials -n sj-lab
kubectl rollout restart deploy/sj-lab-estate -n sj-lab
```

## 5. ArgoCD

`sj-lab-k8s-manifests` 에 push 하면 ArgoCD 가 차트를 반영합니다.

```powershell
kubectl get applications -n argocd
kubectl describe application <이름> -n argocd | findstr /i "sync health message"
```

세 서비스(`mapservice-rest`·`sj-lab-scheduler`·`sj-qfieldsync`)의 Application 정의는 저장소에 없고
화면에서 손으로 만든 것입니다 — 자동 동기화 여부는 위 명령으로 확인하세요.
저장소에 있는 정의는 `argocd/`(ArgoCD 자신)와 `docs/argocd/sj-lab-estate-application.yaml` 뿐입니다.

## 5-1. DB 에 SQL 한 줄 돌리기 (psql 이 없을 때)

작업 PC 에 `psql` 이 없고 DB 툴(DBeaver 등)은 문장을 트랜잭션으로 감싸 **`CREATE INDEX
CONCURRENTLY` 같은 명령이 거부될 때**(`SQL Error [25001] ... cannot run inside a transaction
block`) 쓰는 길입니다. DB 파드 안의 `psql` 은 기본이 auto-commit 입니다.

```powershell
# 1) DB 파드 이름 찾기(네임스페이스는 환경에 맞게)
kubectl get pods -A | findstr /i postgres

# 2) 그 파드 안에서 한 줄 실행 — 비밀번호는 파드 안 환경변수를 그대로 쓴다(셸에 적지 않는다)
kubectl exec -n <네임스페이스> <파드이름> -- sh -lc "psql -U $POSTGRES_USER -d sjlab -c \"<SQL 한 줄>\""
```

- **비밀값을 명령에 적지 말 것** — 파드 안의 `$POSTGRES_USER`·`$PGPASSWORD` 를 쓰거나,
  대화형(`-it` + `psql`)으로 들어가 실행합니다.
- `CONCURRENTLY` 는 **한 명령에 하나씩**. 여러 문장을 묶어 보내면 같은 오류가 납니다.
- 오래 걸리는 작업(인덱스 만들기 수 분)은 연결이 끊기면 중단되므로, 끊겼을 때 **못 쓰는
  인덱스가 남았는지**(`indisvalid`) 확인하는 쿼리까지 스크립트에 함께 적어 둡니다.

## 5-2. JVM 보안 완화 옵션 확인 (CVE-2026-114938 · Java4Shell)

OpenJDK **17.0.6 이상 x86-64(AVX-512 VBMI)** 의 Base64 디코드 인트린식 결함입니다(ARM64 해당 없음,
패치 2026-11-17 공개). 2026-11-18 에 **Java 서비스 7개 + geoserver 차트의 `JAVA_TOOL_OPTIONS` 에
`-XX:-UseBASE64Intrinsics` 를 덧붙여** 임시로 막아 두었습니다.

```powershell
# 1) 이 파드가 애초에 영향받는지 / 완화가 먹었는지 — false 면 인트린식이 꺼진 것(정상)
kubectl exec -n sj-lab <파드이름> -- java -XX:+PrintFlagsFinal -version | findstr UseBASE64Intrinsics

# 2) 환경변수가 제대로 들어갔는지(타임존이 함께 남아 있어야 한다)
kubectl exec -n sj-lab <파드이름> -- printenv JAVA_TOOL_OPTIONS

# 3) 롤아웃이 끝났는지
kubectl get pods -n sj-lab -o wide
kubectl rollout status deploy/<이름> -n sj-lab
```

- **CPU 가 AVX-512 VBMI 를 지원하지 않으면 이 플래그는 원래 `false`** 입니다 — 그때는 넣어도
  바뀌는 것이 없습니다(영향 없음).
- **임시 완화입니다.** 해결은 **패치된 JDK 베이스 이미지로 재빌드**(Jenkins 잡 재실행)이고,
  Dockerfile 이 `eclipse-temurin:17-jdk-alpine`(떠다니는 태그)이라 **코드 변경 없이 잡만 다시**
  돌리면 됩니다. 재빌드 뒤에는 이 옵션을 **빼는 것이 맞습니다**(Base64 성능).
- 같은 이름의 환경변수를 따로 또 선언하면 **뒤엣것만 남아 `-Duser.timezone=Asia/Seoul` 이
  사라집니다.** 반드시 한 값에 이어 붙일 것.

## 5-3. 관리자 페이지 배포 (2026-12-17)

관리자 페이지(`sj-lab-admin` · `sj-lab-admin-web`)를 운영에 처음 올릴 때 사용자가 직접 실행하는 순서입니다.
DB 접속은 이미 있는 `openapi-db-credentials` Secret 을 공유하므로 별도 DB Secret 을 만들지 않습니다.

관리자 계정은 **QFieldCloud 조직에서 admin 역할**로 정합니다(2026-12-18 바뀜). 예전 1단계였던
`admin-credentials` Secret 은 더 이상 만들지 않습니다 — 지우는 명령은 아래 5-4.

```bash
# 1) (없어짐) 관리자 계정은 QFieldCloud 조직 화면에서 admin 역할로 정한다 — 5-4 참고

# 2) ArgoCD Application 등록 (sj-lab-admin 차트 자동 동기화)
kubectl apply -f docs/argocd/sj-lab-admin-application.yaml

# 3) 웹서버 노드에 관리자 화면 스테이징 폴더 생성
mkdir -p /respal/deploy-admin

# 4) Jenkins 잡 생성 (또는 UI 에서 docs/jenkins/sj-lab-admin*.groovy 붙여 넣기)
#    PROD-SJ-LAB-ADMIN      ← docs/jenkins/sj-lab-admin-job-config.xml
#    PROD-SJ-LAB-ADMIN-WEB  ← docs/jenkins/sj-lab-admin-web-job-config.xml
#    ※ 기존 허브 잡(PROD_SJ-LAB-HUB-FRONT(REACT))도 docs/jenkins/sj-lab-hub-pipeline.groovy 로 갱신해
#      --exclude 'admin/' 이 반영되도록 해야 허브 배포 시 관리자 화면이 지워지지 않습니다.

# 5) 확인
kubectl -n sj-lab get deploy,pod | grep sj-lab-admin
curl -s https://api.sj-lab.co.kr/admin/status
```

## 5-4. 관리자 권한을 QFieldCloud 조직 역할로 바꾼 뒤 (2026-12-18)

관리자 페이지에 들어갈 수 있는 계정을 쿠버네티스 Secret(`ADMIN_USERNAMES`)이 아니라
**QFieldCloud 조직(Organizations)에서 admin 역할인 계정**(조직 소유자 포함)으로 바꿨습니다.

1. **배포 순서: 로그인 서버 → 관리자 서버.** 관리자 서버만 먼저 올라가면 로그인 서버가 역할을 알려 주지 않아
   그동안 모두 403 입니다(문이 열리는 쪽이 아니라 닫히는 쪽으로 어긋납니다).
   - 로그인 서버(`sj-lab-authserver`) Jenkins 잡 실행 → 끝나면 `PROD-SJ-LAB-ADMIN` → `PROD-SJ-LAB-ADMIN-WEB`
2. **관리자로 쓸 계정을 QFieldCloud 에서 정합니다.** `https://qfield.sj-lab.co.kr` → 조직(Organizations) →
   구성원(Members)에서 역할을 `admin` 으로 둡니다. 조직 소유자는 따로 하지 않아도 admin 입니다.
3. **배포가 끝나면 로그아웃 후 다시 로그인합니다.** 역할은 로그인할 때 확인해 출입증에 담기 때문에, 전에 받은 출입증에는 값이 없어 403 이 뜹니다.
4. 더 쓰지 않는 Secret 을 지웁니다(지워도 차트가 읽지 않아 영향 없음).

```bash
kubectl -n sj-lab get secret admin-credentials      # 있는지 확인
kubectl -n sj-lab delete secret admin-credentials   # 지우기

# 확인: 관리자 판정 기준이 qfieldcloud_organization_admin 으로 나와야 한다
curl -s https://api.sj-lab.co.kr/admin/status
```

## 5-5. 회원가입 카카오 본인 확인 (2026-12-18)

로그인 화면의 회원가입은 **카카오로 본인 확인을 해야** 받습니다. 키는 임장 노트 알림과 같은
`kakao-credentials` Secret 을 로그인 서버도 읽으므로 **새 Secret 은 없습니다**(4-1 에서 이미 만들었습니다).
키가 없으면 파드는 뜨고 **가입만 닫힙니다**(화면에 "지금은 가입을 받지 않습니다").

1. **카카오 개발자 화면에 로그인 화면 주소를 등록합니다**(이게 빠지면 카카오 화면에서 `KOE006`).
   앱 → 플랫폼 키 → REST API 키 [상세 설정] → 카카오 로그인 리다이렉트 URI 에 **두 줄을 더합니다**.
   기존 `https://sj-lab.co.kr/estate/` 는 그대로 둡니다.

   ```
   https://api.sj-lab.co.kr/auth/login.html
   http://localhost:8100/auth/login.html
   ```

2. 로그인 서버 Jenkins 잡을 실행합니다(차트에 `KAKAO_*` 환경변수가 더해져 ArgoCD 가 함께 반영합니다).
3. 확인합니다(로그인 불필요).

```powershell
curl.exe https://api.sj-lab.co.kr/auth/signup/status
# {"open":true,"kakaoReady":true,"kakaoRequired":true}  → 켜짐
# "kakaoReady":false, "open":false                     → Secret 을 못 읽음(가입만 닫힘)
```

카카오 확인 없이 가입을 받게 되돌리려면(권하지 않음) 차트 env 에 `AUTH_SIGNUP_REQUIRE_KAKAO=false` 를 넣습니다.

## 5-6. 운영 전체가 느리거나 멈출 때 원인 보기 (2026-12-23)

2026-12-23 낮에 게이트웨이 확인(`/check`, DB 를 안 쓴다)이 3초, 부동산 상태가 37초, 지도 확인이 503 으로
운영 전체가 느렸고, 로컬 관리자 서버 기록에는 12:57 부터 DB 포트(30017)가 **접속 거부**(`Connection refused`)였다.
DB 가 다시 시작됐는지, 노드 메모리 · 디스크가 모자랐는지를 아래 순서로 본다. 모두 **보기만** 하는 명령이다.

```powershell
# 1) 노드 · 파드 사용량 (metrics-server 가 있어야 나온다)
kubectl top nodes
kubectl top pods -A --sort-by=memory | Select-Object -First 15

# 2) 다시 시작한 파드 — RESTARTS 가 0 이 아닌 것과 마지막으로 죽은 까닭(OOMKilled 이면 메모리 한도)
kubectl get pods -A -o custom-columns="NS:.metadata.namespace,POD:.metadata.name,RESTARTS:.status.containerStatuses[*].restartCount,LAST:.status.containerStatuses[*].lastState.terminated.reason,AT:.status.containerStatuses[*].lastState.terminated.finishedAt"

# 3) DB 파드만 자세히 — Last State / Reason / Limits / Events 를 본다
kubectl get pods -A | findstr /i postgres
kubectl describe pod -n <네임스페이스> <DB 파드이름>
kubectl logs -n <네임스페이스> <DB 파드이름> --previous --tail=80   # 죽기 직전 기록(다시 시작했을 때만)

# 4) 노드가 메모리 · 디스크 압박을 받았는지 (Conditions 의 MemoryPressure · DiskPressure, Allocated resources)
kubectl describe nodes | Select-String -Pattern "Name:|MemoryPressure|DiskPressure|PIDPressure|Allocated|cpu |memory "

# 5) 최근 경고 이벤트 (OOM · 쫓겨남 Evicted · 확인 실패 Unhealthy)
kubectl get events -A --sort-by=.lastTimestamp | Select-String -Pattern "Warning" | Select-Object -Last 30
```

```bash
# 6) (노드에 ssh 로 들어갔을 때) 커널이 메모리가 모자라 프로세스를 죽였는지 · 디스크가 바빴는지
dmesg -T | grep -i -E "out of memory|oom-kill|killed process" | tail -20
iostat -x 2 5          # %util 이 100 가까우면 디스크가 꽉 찬 것(sysstat 패키지)
free -h; df -h
```

```sql
-- 7) DB 안에서 — 언제 다시 시작했는지 · 지금 무엇이 도는지 (에이전트도 조회 계정으로 볼 수 있다)
select pg_postmaster_start_time();
select pid, usename, application_name, state, now() - query_start as running, left(query, 100)
  from pg_stat_activity where state <> 'idle' order by query_start;
```

- **Jenkins 빌드가 같은 노드에서 돌면** 메이븐 빌드가 메모리를 크게 쓴다. 여러 저장소를 한꺼번에 올리면
  빌드가 동시에 돈다(같은 날 sj-lab-admin 잡이 10:34 · 13:05 두 번 태그까지 가지 못했다).
- 표 활동 숫자(`pg_stat_all_tables`)가 모두 0 이면 DB 가 **비정상 종료 뒤 복구**하며 숫자를 버린 것이다
  (정상 종료면 남는다). 그 상태에서는 autovacuum 도 할 일이 없다고 여긴다 — `sj-lab/db/estate/estate_vacuum_trade.sql`.

### 자바 서비스 메모리 상한을 올린 뒤 확인 (2026-12-23)

2026-12-23 마스터 노드 메모리가 7.8Gi 중 140Mi 만 남고 스왑이 0 이었다. 자바 서비스 8개 차트에 최대 힙(`-Xmx`)과
메모리 요청 · 한도를 넣었다(`sj-lab-k8s-manifests` 의 각 `values.yaml` `jvm` · `resources`). ArgoCD 가 동기화하면
서비스들이 차례로 다시 뜬다(게이트웨이가 잠시 503).

```bash
# 1) 모두 다시 떴는지 — Pending 이면 노드에 요청만큼 자리가 없는 것, OOMKilled 면 그 서비스 한도가 작은 것
kubectl get pods -n sj-lab -o wide
kubectl get pods -n sj-lab -o custom-columns="POD:.metadata.name,STATUS:.status.phase,RESTARTS:.status.containerStatuses[*].restartCount,LAST:.status.containerStatuses[*].lastState.terminated.reason"

# 2) 옵션이 들어갔는지 (값에 -Xmx 가 보이면 된다)
kubectl exec -n sj-lab deploy/sj-lab-estate -- sh -c 'echo $JAVA_TOOL_OPTIONS'

# 3) 실제 사용량 — 한도에 바짝 붙은 서비스가 있으면 그 차트의 jvm.maxHeap 과 limits 를 함께 올린다
kubectl top pods -n sj-lab --sort-by=memory
free -h
```

- `Pending` 이 나오면 `kubectl describe pod -n sj-lab <파드>` 의 Events 에 `Insufficient memory` 가 있는지 본다.
  요청(`requests.memory`) 합계는 약 3.4Gi 다.
- 서비스 하나가 `OOMKilled` 를 되풀이하면 그 차트의 `jvm.maxHeap` 과 `resources.limits.memory` 를 **함께** 올린다.

## 5-7. 관리자 페이지 "배포 · 가동" 탭 권한 확인 (2026-12-23)

`sj-lab-admin` 차트가 서비스 계정 `sj-lab-admin` 과 읽기 전용 Role `sj-lab-admin-read-workloads` 를 만든다.
ArgoCD 가 동기화하면 관리자 서버가 그 계정으로 다시 뜬다. 탭 맨 위에 "Eureka 만" 이 보이면 아래를 본다.

```bash
# 1) 계정 · Role · 연결이 생겼는지
kubectl get serviceaccount,role,rolebinding -n sj-lab | grep sj-lab-admin

# 2) 그 계정으로 읽을 수 있는지 — 모두 yes 여야 한다(secrets 는 no 가 맞다)
kubectl auth can-i list pods -n sj-lab --as=system:serviceaccount:sj-lab:sj-lab-admin
kubectl auth can-i list deployments.apps -n sj-lab --as=system:serviceaccount:sj-lab:sj-lab-admin
kubectl auth can-i list pods.metrics.k8s.io -n sj-lab --as=system:serviceaccount:sj-lab:sj-lab-admin
kubectl auth can-i list secrets -n sj-lab --as=system:serviceaccount:sj-lab:sj-lab-admin

# 3) 관리자 서버가 새 계정으로 떴는지 (sj-lab-admin 이 나와야 한다. default 면 옛 파드)
kubectl get pod -n sj-lab -l app=sj-lab-admin -o jsonpath='{.items[*].spec.serviceAccountName}{"\n"}'

# 4) 메모리 사용량 칸이 비면 metrics-server 가 있는지
kubectl get apiservice v1beta1.metrics.k8s.io
```

- 화면 맨 위 문구로 이유를 가른다: "권한이 없습니다" 는 2) 가 no, "API 에 묻지 못했습니다" 는 API 서버 연결 문제다.
- 메모리 사용량만 "사용량 모름" 이면 4) 가 없거나 `False` 다. 판 · 재시작 · 한도는 그래도 보인다.

## 5-8. 비교 요약 언어 모델 배포 뒤 확인 (2026-12-28)

`fast-api-ai` 이미지에 작은 언어 모델(Qwen3 1.7B, 1.8GB)과 `llama-server` 가 들어가 이미지가 약 1.9GB 커졌고,
차트 메모리가 요청 2560Mi · 한도 3Gi 로 올랐다(전에는 384Mi · 768Mi). Jenkins 가 이미지를 만들 때 모델을 내려받으므로
그 잡은 전보다 몇 분 더 걸린다. ArgoCD 동기화 뒤 아래를 본다.

```bash
# 1) 파드가 떴는지 — Pending 이면 노드에 2560Mi 자리가 없는 것, OOMKilled 면 한도가 작은 것
kubectl get pods -n sj-lab -l app=fast-api-ai -o wide
kubectl get pods -n sj-lab -l app=fast-api-ai -o custom-columns="POD:.metadata.name,STATUS:.status.phase,RESTARTS:.status.containerStatuses[*].restartCount,LAST:.status.containerStatuses[*].lastState.terminated.reason"

# 2) 언어 모델 서버가 떴는지 — 로그에 llama-server 준비 줄이 있고, 기동 1분 안팎 뒤 상태가 READY
kubectl logs -n sj-lab deploy/fast-api-ai --tail=80 | grep -i -E "llm|llama"
curl -s https://api.sj-lab.co.kr/fast-api-ai/compare/status

# 3) 메모리 실제 사용량 — 3Gi 에 바짝 붙으면 values.yaml 의 requests · limits 를 함께 올린다
kubectl top pods -n sj-lab -l app=fast-api-ai
```

- 2) 의 `llm.reason` 으로 가른다: `READY` 정상 · `STARTING` / `WARMING_UP` 뜨는 중 · `BINARY_MISSING` / `MODEL_MISSING` 이미지에 파일이 없음(Jenkins 빌드 로그의 `fetch_llm` 단계를 본다) · `START_FAILED` / `EXITED` 서버가 죽음(1) 의 로그). 어느 경우든 요약은 표 문장으로 나간다.
- `Pending` 이면 `kubectl describe pod -n sj-lab -l app=fast-api-ai` 의 Events 에 `Insufficient memory` 가 있는지 본다.
- 모델을 끄고 싶으면 차트 `env` 에 `LLM_ENABLED: "0"` 을 넣는다(요약은 표 문장만, 메모리 한도는 그대로 둬도 된다).

## 6. 참고 — 누가 무엇을 하는가

| 작업 | 누가 |
|---|---|
| `kubectl` 전반(Secret 생성, 재시작, 롤백, 조회) | **사용자** |
| Jenkins 잡 실행 | **사용자** |
| 외부 포털 키 재발급(공공데이터·ITS·생활안전지도·QFieldCloud) | **사용자** |
| 명령·스크립트 만들기, 문서화, 코드·차트 수정 | 에이전트 |
| DB 조회(SELECT) | 에이전트 |
| DB 변경(DDL·DML·DCL) | 스크립트로 남기고 **사용자 승인 후** |
