# 운영 Secret 정리 (k8s · Jenkins)

운영 클러스터와 Jenkins에 등록된 비밀값의 **이름·용도·확인 방법**만 정리합니다. **값은 이 문서에 절대 적지 말 것** — 이 저장소는 public입니다. 차트가 참조하는 Secret이 바뀌면(`sj-lab-k8s-manifests`의 `secretKeyRef`/`pullSecret`) 이 문서도 같은 작업에서 고칩니다.

## k8s Secret (네임스페이스 `sj-lab`)

| Secret | 키 | 쓰는 곳 → 환경변수 | 필수 여부 | 없으면 |
|---|---|---|---|---|
| `ncp-registry-secret` | (docker-registry 타입) | 모든 사내 서비스 차트의 `imagePullSecrets` — apigateway, discoveryserver, mapservice-rest, sj-lab-scheduler, fast-api-ai, sj-qfieldsync, sj-lab-authserver, jenkins | 필수 | NCP 레지스트리(`sj-lab-registry.kr.ncr.ntruss.com`)에서 이미지를 못 받아 `ImagePullBackOff` |
| `qfield-credentials` | `username`, `password` | mapservice-rest → `QFIELD_USERNAME`, `QFIELD_PASSWORD` | 선택(`optional: true`) | 파드는 정상, 시설물 첨부(사진·음성·영상) 중계 API만 503 |
| `auth-jwt-secret` | `secret` | sj-lab-authserver → `AUTH_JWT_SECRET` | **필수**(optional 아님) | 파드가 `CreateContainerConfigError`로 뜨지 않음(의도된 동작 — 공개 기본값으로 서명하지 않기 위함) |
| `auth-demo-credentials` | `username`, `password` | sj-lab-authserver → `AUTH_DEMO_USERNAME`, `AUTH_DEMO_PASSWORD` | 선택(`optional: true`) | 파드는 정상, 로그인 페이지의 "체험용 계정으로 로그인" 버튼만 503 |
| `openapi-db-credentials` | `url`, `username`, `password` | sj-lab-openapi → `OPENAPI_DB_URL`…, **sj-lab-estate → `ESTATE_DB_URL`…**, **sj-lab-admin → `ADMIN_DB_URL`…(2026-12-17 공유)**, **fast-api-ai → `AI_DB_URL`…(2026-12-24 공유, 비슷한 단지 찾기 · 읽기 전용 연결, `optional: true` 라 없으면 그 기능만 꺼짐)** | **키 기능을 켠 경우 필수**(차트 `apiKey.enabled: true`, 2026-09-30 켜짐) | 파드가 뜨지 않음 — 접속 주소가 비면 `ApiKeyStoreConfig`가 기동을 막는다(의도된 동작). 차트를 `false`로 되돌리면 Secret 없이도 뜨고 키 API만 503 |
| `admin-credentials` | `usernames` | **지금은 쓰지 않음**(2026-12-18) — 관리자 판정이 QFieldCloud 조직 admin 역할로 바뀌어 차트가 읽지 않는다. 지워도 된다(`docs/k8s-runbook.md` 5-4) | 없음 | 영향 없음 |
| `estate-db-credentials` | `url`, `username`, `password` | **지금은 쓰지 않음** — sj-lab-estate 가 `openapi-db-credentials` 를 공유한다(2026-10-13). 계정을 분리할 때 쓰는 이름 | 선택(`optional: true`) | 파드는 정상, 부동산 조회 API만 503(`NOT_CONFIGURED`)이고 `GET /estate/status`가 `ready:false`로 답한다(의도된 동작 — 화면이 "준비되지 않았다"를 보여 줄 수 있게) |
| `kakao-credentials` | `restApiKey`, (선택) `clientSecret` | sj-lab-estate · **sj-lab-authserver**(2026-12-18) → `KAKAO_REST_API_KEY`, `KAKAO_CLIENT_SECRET` | 선택(`optional: true`) | 파드는 정상, **카카오톡 알림만** 꺼짐 — `GET /estate/member/kakao/status` 가 `configured:false` 로 답하고 화면이 연결 단추를 숨긴다. 목표가 화면 배지·관심 담기·지도는 영향 없음. 로그인 서버는 **회원가입만 닫힌다**(`GET /auth/signup/status` → `open:false`) |
| `transit-credentials` | `serviceKey` | sj-lab-estate → `SEOUL_TRANSIT_SERVICE_KEY` | 선택(`optional: true`) | 파드는 정상, **길찾기의 대중교통만** 우리 지도에 그리지 못함 — `GET /estate/member/route/status` 가 `transit_ready:false` 로 답하고 화면이 카카오맵 · 네이버지도로 넘기는 버튼만 보여 준다. 걷기 · 차는 그대로 |
| `tmap-credentials` | `appKey` | sj-lab-estate → `TMAP_APP_KEY` | 선택(`optional: true`) | 파드는 정상, **임장 동선의 실제 길(걷기 · 차)만** 꺼짐 — `GET /estate/member/route/status` 가 `ready:false` 로 답하고 화면이 직선거리만 보여 준다. 동선 번호 핀 · 순서 · 카드는 그대로 |

**`openapi-db-credentials`의 계정은 `openapi_svc`입니다**(2026-09-30 분리). `api` 스키마 두 표에만 권한이 있는 전용 계정이며, superuser가 아닙니다. 다른 서비스나 사람 계정으로 되돌리지 마세요 — 이 서비스가 필요한 건 아래가 전부이고, 실제로 이 권한만으로 발급·사용량 기록·폐기가 모두 동작하는 것을 확인했습니다.

| 대상 | 권한 | 쓰이는 곳 |
|---|---|---|
| 스키마 `api` | `USAGE` | 접속 |
| `api.openapi_api_key` | `SELECT`, `INSERT`, `UPDATE` | 목록 · 발급 · 폐기(`use_yn`) · `last_used_at` 갱신 |
| `api.openapi_api_usage` | `SELECT`, `INSERT`, `UPDATE` | 하루 사용량 집계 · 호출 기록 |
| 시퀀스 2개 | `USAGE`, `SELECT` | `key_id` · `usage_id` 생성 |

`DELETE`는 필요 없습니다(폐기는 행 삭제가 아니라 `use_yn='n'` 갱신). 로컬도 같은 계정을 `.claude\settings.local.json`의 `env`에 두고 `local-stack.ps1`이 읽어 넣습니다.

**`estate-db-credentials`에는 조회 전용 계정만 넣습니다**(2026-10-12 신설). `sj-lab-estate`는 `estate` 스키마를 읽기만 하고 커넥션도 `readOnly`로 엽니다 — 적재는 `sj-lab-scheduler`가 합니다. 필요한 권한은 아래가 전부입니다.

| 대상 | 권한 | 쓰이는 곳 |
|---|---|---|
| 스키마 `estate` | `USAGE` | 접속 |
| `estate.apt_trade`, `estate.apt_rent` | `SELECT` | 모든 조회 |
| 뷰 `estate.v_apt_trade_monthly`, `v_apt_rent_monthly` | `SELECT` | 지역 선택 시 월별 추세 |
| 스키마 `public` + `public.g_sgg` | `USAGE`, `SELECT` | 시군구 이름 표시 |
| `pg_class` | (기본 권한) | 건수 추정치(`reltuples`) |

`INSERT`/`UPDATE`/`DELETE`는 필요 없습니다. 운영 Secret 을 만들기 전에 `estate` 스키마 표가 있어야 하며(스크립트 `db/estate/estate_apt.sql`, DB 담당자 실행), 표가 없으면 조회가 502(`QUERY_FAILED`)로 떨어집니다.

**운영은 새 Secret 을 만들지 않고 `openapi-db-credentials` 를 공유합니다**(2026-10-13 결정).
같은 DB(`sjlab`)를 가리키고 키 이름(`url`·`username`·`password`)도 같아 차트가 그대로 참조할 수 있어,
클러스터에 손대지 않고 **차트 한 줄 + SQL 한 번**으로 끝납니다.

- 그 Secret 의 계정은 `openapi_svc` 이고 공개 API 용으로 만들어져 **estate 권한이 없었습니다**
  (확인: `has_schema_privilege('openapi_svc','estate','usage')` → false). 그래서 읽기 권한을 주는
  스크립트 `db/estate/estate_grant_openapi_svc.sql` 를 **DB 담당자가 한 번 실행**해야 합니다.
  실행 전에는 `GET /estate/status` 가 `reason: CONNECT_FAILED` 로 답하고 조회만 막힙니다.
- **알고 쓸 점**: 두 서비스가 DB 계정을 공유하므로 **비밀번호를 바꾸면 둘 다 영향**을 받습니다.
  또 `openapi_svc` 는 `api` 스키마에 쓰기 권한이 있지만, 부동산 서비스는 커넥션을 `readOnly` 로 열어
  쓰기 자체가 거부됩니다.
- **계정을 분리하려면**: 전용 계정(`db/estate/estate_read_role.sql` 의 `estate_read`)을 만들고
  차트의 `db.secretName` 을 `estate-db-credentials` 로 되돌린 뒤 그 Secret 을 만듭니다
  (`scripts/create-estate-db-secret.ps1`). **서비스 코드는 그대로**입니다.

**`kakao-credentials` 에는 카카오 개발자 앱의 REST API 키만 넣습니다**(2026-11-27 신설).
목표가에 닿으면 카카오톡 **"나와의 채팅"** 으로 알리는 데 씁니다 — 알림톡이 아니라
**"나에게 보내기"** 라서 사업자등록·비즈니스 채널·딜러사 계약·템플릿 심사가 필요 없고
발송 비용도 없습니다. 대신 **본인에게만** 갑니다.

| 키 | 넣는 값 | 비고 |
|---|---|---|
| `restApiKey` | 카카오 개발자 → 앱 키 → **REST API 키** | JavaScript 키·Admin 키가 아닙니다(길이는 같습니다) |
| `clientSecret` | 카카오 로그인 → **고급** → Client Secret 의 코드 | **켜 두었을 때만** 넣습니다. 꺼져 있으면 넣지 마세요 |

- **사용자 토큰은 Secret 이 아니라 DB(`member.estate_kakao`)에 있습니다** — 사람마다 다르고
  갱신되기 때문입니다. 그 토큰은 로그·화면 응답에 내보내지 않습니다.
- Redirect URI 가 **카카오 개발자 화면에 끝의 `/` 까지 똑같이** 등록돼 있어야 합니다
  (운영 `https://sj-lab.co.kr/estate/`). 빠지면 `KOE006` 입니다.
- 만드는 명령과 확인 방법은 `docs/k8s-runbook.md` 의 **"4-1. 카카오 알림 키"** 에 있습니다.
- **같은 키로 대중교통 길찾기(카카오맵 대중교통 경로 조회)도 부릅니다**(2026-12-17). 이 Secret 이 없으면
  대중교통은 `transit-credentials`(서울시, 수도권)만으로 돌고, 둘 다 없으면 카카오맵 · 네이버지도로 넘깁니다.
- **2026-12-17 에 키를 다른 앱("주소") 것으로 바꿨습니다.** 카카오맵 무료 한도가 그 앱에만 있어서입니다.
  앱을 바꾸면 연결한 사람이 모두 다시 연결해야 하고, 그 앱의 **호출 허용 IP** 에 운영 서버 IP 가
  있어야 합니다. 순서는 runbook 4-1 의 "카카오 앱을 바꿀 때".

**`tmap-credentials` 에는 SK open API 에서 받은 TMAP 앱 키만 넣습니다**(2026-12-16 신설).
임장 동선에서 단지 사이 **실제 길(걷기 · 차)과 걸리는 시간**을 묻는 데 씁니다.

| 키 | 넣는 값 | 비고 |
|---|---|---|
| `appKey` | SK open API → 내 프로젝트 → **App Key** | TMAP 상품(보행자 경로안내 · 자동차 경로안내)을 프로젝트에 추가해 두어야 합니다 |

- **무료 한도가 하루 단위입니다**(걷기 1,000건 · 2026-12-16 요금표 기준). 서버가 같은 구간을
  10분 동안 다시 묻지 않고, 한 사람이 하루 200구간을 넘기면 막습니다.

**`transit-credentials` 에는 공공데이터포털 인증키만 넣습니다**(2026-12-17 신설).
길찾기에서 **대중교통(버스 · 지하철) 경로**를 우리 지도에 그리는 데 씁니다. 같은 키로 **먼 거리의 기차 ·
고속버스 시각표**(국토교통부 TAGO 열차정보 · 고속버스정보)도 묻습니다(2026-12-17). 이 Secret 이 없으면
서울 → 부산 같은 먼 거리는 다시 "그리지 못합니다" 로 돌아갑니다.

| 키 | 넣는 값 | 비고 |
|---|---|---|
| `serviceKey` | 공공데이터포털 → 마이페이지 → **일반 인증키(Encoding 또는 Decoding 어느 쪽이든)** | **"서울특별시_대중교통환승경로 조회 서비스"(15000414)를 활용신청**해 두어야 통합니다. 기차 · 고속버스는 **"국토교통부_(TAGO)_열차정보" · "국토교통부_(TAGO)_고속버스정보"** 도 같은 계정으로 활용신청해야 합니다(2026-12-17 예비 키 계정으로 신청 완료). 수집(scheduler)에 쓰는 것과 같은 계정 키입니다 |

- 무료이고 개발계정이 하루 1,000건입니다. 서버가 하루 900건에서 멈추고(한 사람 50건),
  같은 두 점은 10분 동안 다시 묻지 않습니다. **서울시 서비스라 수도권만** 묻습니다.
- 키에 `%` 가 있으면 이미 인코딩된 것으로 보고 그대로 씁니다. 두 번 인코딩하지 않습니다.
- 만드는 명령은 `docs/k8s-runbook.md` 의 **"4-3. 대중교통 키"** 에 있습니다.
- 약관상 **받은 길을 24시간 넘게 저장할 수 없습니다** — 그래서 DB 에 넣지 않고 서버 메모리에만
  10분 둡니다.
- 만드는 명령과 확인 방법은 `docs/k8s-runbook.md` 의 **"4-2. TMAP 길찾기 키"** 에 있습니다.

**개발 DB 와 운영 DB 가 같은 인스턴스이므로 한 번만 실행하면 양쪽에 적용됩니다**(2026-10-12 확인).

Secret 은 클러스터 안에서 접속하므로 호스트를 **서비스 이름**으로 둡니다(공인 IP·NodePort 가 아니라).

**스크립트로 만듭니다** — 접속 문자열을 `.claude/settings.local.json` 에서 읽어 바로 `kubectl` 로 넘기므로
**비밀번호가 화면·명령 기록에 남지 않습니다.** Secret 생성 → 파드 재시작 → 상태 확인까지 한 번에 합니다
(이미 있으면 갱신합니다).

```powershell
# 무엇을 할지만 보기(아무것도 만들지 않음)
powershell -ExecutionPolicy Bypass -File scripts\create-estate-db-secret.ps1 -WhatIfOnly

# 실제 적용 — 클러스터에 접근 가능한 자리에서
powershell -ExecutionPolicy Bypass -File scripts\create-estate-db-secret.ps1

# 전용 계정으로 바꿀 때(그 계정 DSN 을 settings.local.json 에 넣은 뒤)
powershell -ExecutionPolicy Bypass -File scripts\create-estate-db-secret.ps1 -EnvKey ESTATE_DB_DSN
```

- 호스트는 설정 파일의 값(공인 IP) 대신 **클러스터 안 서비스 이름**(`postgresql-sjlab:5432`)을 씁니다.
  다른 네임스페이스면 `-DbHost postgresql-sjlab.<네임스페이스>.svc.cluster.local` 로 지정합니다.
- 손으로 할 때의 명령도 같은 모양입니다.

```bash
kubectl get svc -A | grep postgres        # postgresql-sjlab : 5432 (DB 이름 sjlab)
kubectl create secret generic estate-db-credentials -n sj-lab \
  --from-literal=url='jdbc:postgresql://postgresql-sjlab:5432/sjlab' \
  --from-literal=username='<계정>' --from-literal=password='<비밀번호>'
kubectl -n sj-lab rollout restart deploy/sj-lab-estate
curl -s https://api.sj-lab.co.kr/estate/status      # ready:true 가 되면 끝
```

postgres 가 다른 네임스페이스에 있으면 호스트를 `postgresql-sjlab.<그 네임스페이스>.svc.cluster.local` 로 적습니다.

그 밖에 `kubernetes-dashboard` 네임스페이스의 `kubernetes-dashboard-certs` 등은 dashboard 차트가 직접 만드는 Secret이라 따로 관리하지 않습니다. `sj-qfieldsync`는 k8s Secret을 쓰지 않습니다.

### 주의

- `auth-jwt-secret`: authserver가 발급하는 로그인 토큰의 서명 키입니다. **바꾸면 그때까지 발급된 모든 토큰이 무효**가 되어 사용자 전원이 다시 로그인해야 합니다. 32바이트 이상이어야 합니다(짧으면 기동 실패).
- `auth-demo-credentials`: 포트폴리오 방문자용 QFieldCloud 체험 계정입니다. 이 계정은 QFieldCloud **어떤 프로젝트에도 멤버로 넣지 말 것**(우리 로그인은 계정 존재만 확인). 비밀번호를 코드·문서에 적지 말 것(2026-09-22 처음엔 로그인 페이지 JS에 넣었다가 서버 처리로 바꾸고 비밀번호를 교체함).
- `qfield-credentials`: 첨부 중계용 운영 QFieldCloud 계정입니다. 체험 계정과 섞지 말 것.

## 로컬 개발에서는

k8s Secret이 없으므로 다음처럼 대신합니다(값은 git 제외 파일 `.claude/settings.local.json`의 `env`에만 둠).

| 운영 Secret | 로컬 |
|---|---|
| `auth-jwt-secret` | 필요 없음 — `local` 프로파일에서 로컬 전용 기본값 사용(운영 프로파일에선 이 기본값을 거부) |
| `auth-demo-credentials` | `AUTH_DEMO_USERNAME`/`AUTH_DEMO_PASSWORD` → `scripts\local-stack.ps1`이 authserver 기동 시 주입 |
| `qfield-credentials` | `QFIELD_USERNAME`/`QFIELD_PASSWORD` → `scripts\local-stack.ps1`이 mapservice-rest 기동 시 주입 |
| `ncp-registry-secret` | 필요 없음(로컬은 jar 직접 실행) |
| `openapi-db-credentials` | 기본은 필요 없음 — `OPENAPI_API_KEY_ENABLED`가 꺼져 있으면 키 API만 503이고 공개 조회는 정상. 로컬에서 키 기능을 써 보려면 `OPENAPI_DB_URL`/`OPENAPI_DB_USERNAME`/`OPENAPI_DB_PASSWORD`와 `OPENAPI_API_KEY_ENABLED=true`를 넣어 띄운다(`api` 스키마 두 표에 SELECT·INSERT·UPDATE 권한 필요) |
| `estate-db-credentials` | `ESTATE_DB_DSN`(또는 `ESTATE_DB_URL`/`ESTATE_DB_USERNAME`/`ESTATE_DB_PASSWORD`) → `scripts\local-stack.ps1`이 sj-lab-estate 기동 시 JDBC 형식으로 바꿔 주입. 없으면 조회만 503이고 `/estate/status`는 정상 |
| `admin-credentials` | **쓰지 않음**(2026-12-18) — 관리자는 QFieldCloud 조직 admin 역할로 정한다. DB 접속은 `ADMIN_DB_*` 가 없으면 `ESTATE_DB_*` 또는 `OPENAPI_DB_*` 를 자동 공유 |

## Jenkins Credentials

k8s Secret이 아니라 Jenkins(`Manage Jenkins` → `Credentials`)에 등록된 값입니다. 서비스별 파이프라인이 공통으로 씁니다.

| Credential ID | 종류 | 용도 |
|---|---|---|
| `github_login` | Username/Password | 서비스 저장소 checkout |
| `ncp-api-key` | Username/Password (Access Key / Secret Key) | NCP 레지스트리 `docker login` 후 이미지 push |
| `GitHub_token` | Secret text | `sj-lab-k8s-manifests`를 clone해 `values.yaml`의 `image.tag`를 커밋·push |

## 확인 명령어

### 목록·키 확인 (값은 안 보임)

```bash
kubectl get secrets -n sj-lab
kubectl describe secret <이름> -n sj-lab        # Data 아래 키 이름과 바이트 길이만 표시
```

### 값 확인 (필요할 때만 — 화면 공유·로그가 남는 터미널에서는 하지 말 것)

Git Bash / Linux:

```bash
kubectl get secret <이름> -n sj-lab -o jsonpath='{.data.<키>}' | base64 -d; echo
# 예: kubectl get secret auth-demo-credentials -n sj-lab -o jsonpath='{.data.username}' | base64 -d; echo
```

PowerShell:

```powershell
$v = kubectl get secret <이름> -n sj-lab -o jsonpath='{.data.<키>}'
[Text.Encoding]::UTF8.GetString([Convert]::FromBase64String($v))
```

### 파드에 실제로 주입됐는지

```bash
kubectl exec -n sj-lab deploy/<배포명> -- printenv <환경변수>
# 예: kubectl exec -n sj-lab deploy/sj-lab-authserver -- printenv AUTH_DEMO_USERNAME
```

값 대신 존재 여부만 보고 싶으면 `printenv | grep -c <환경변수>`를 씁니다.

### 파드가 Secret 때문에 못 뜰 때

```bash
kubectl get pods -n sj-lab -l app=<차트명>
kubectl describe pod -n sj-lab -l app=<차트명> | tail -20   # Events에 "secret ... not found" 확인
```

## 생성·변경 명령어

```bash
# 새로 만들기 (generic)
kubectl create secret generic <이름> -n sj-lab --from-literal=<키>=<값> [--from-literal=<키>=<값>]

# 이미 있는 Secret 값 바꾸기 (덮어쓰기)
kubectl create secret generic <이름> -n sj-lab --from-literal=<키>=<값> --dry-run=client -o yaml | kubectl apply -f -

# 값을 바꾼 뒤에는 파드를 재시작해야 반영됨 (환경변수는 기동 시에만 읽음)
kubectl rollout restart deploy/<배포명> -n sj-lab
```

`auth-jwt-secret`처럼 임의의 긴 값이 필요하면 `openssl rand -base64 32`로 만듭니다.
