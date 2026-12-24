# sj-lab 통합 개발 환경

`sj-lab`은 여러 저장소를 넘나드는 작업(프론트엔드 + 백엔드 + 게이트웨이 + 디스커버리 + 배포)을 총괄하는 기준 저장소입니다(2026-09-30 `mapservice-rest`에서 이전). 총괄 Claude 세션은 이 저장소에서 띄우고, 저장소를 넘나드는 설정·문서(MCP, DB 분석, 로컬 개발 구성, 시스템 전체 구조, Jenkins 파이프라인), 표 생성 스크립트(`db/<스키마>/*.sql`), 작업 로그(history)는 여기에 둡니다. 각 저장소의 코드 규칙은 그 저장소의 `CLAUDE.md`를 따릅니다. 계층별 역할과 API 계약은 `docs/system-architecture.md`를 봅니다.

## 로컬 저장소 경로

| 저장소 | 로컬 경로 | 역할 |
|---|---|---|
| `sj-lab` | `C:\developer\workspace\sj-lab` | **총괄 기준 저장소(이 저장소)** — 공통 문서·설정·스크립트·history, 플랫폼 소개 README |
| `mapservice-rest` | `C:\developer\workspace\mapservice-rest` | 지도/GIS GeoJSON API (백엔드) |
| `sj-lab-apigateway` | `C:\developer\workspace\sj-lab-apigateway` | Spring Cloud Gateway (라우팅·CORS) |
| `sj-lab-discoveryServer` | `C:\developer\workspace\sj-lab-discoveryServer` | Eureka 서비스 레지스트리(네이밍 서버) |
| `sj-lab-scheduler` | `C:\developer\workspace\sj-lab-scheduler` | 공공 API 수집 배치 → DB 적재 + 지도용 `map.v_*_geojson` 뷰 생성 |
| `fast-api-ai` | `C:\developer\workspace\fast-api-ai` | FastAPI 서비스(AI/RAG 예정, 현재 골격) |
| `sj-lab-authserver` | `C:\developer\workspace\sj-lab-authserver` | 로그인 서버 — QFieldCloud 계정 위임 검증 후 sj-lab 전용 JWT 발급(2026-09-22 신설, 발급만 구현·강제 적용 전) |
| `sj-lab-mapservice` | `C:\vscode_develop\sj-lab-mapservice` | 지도 프론트엔드(정적 SPA, OpenLayers) |
| `sj-lab-hub` | `C:\vscode_develop\sj-lab-hub` | sj-lab 사이트 첫 화면(React + Webpack 랜딩 허브, `npm start` 포트 3000) |
| `sj-lab-k8s-manifests` | `C:\developer\workspace\sj-lab-k8s-manifests` | 쿠버네티스 배포 매니페스트(서비스별 Helm 차트). ArgoCD의 GitOps 소스 |
| `infra-manage-app` | `C:\vscode_develop\infra-manage-app` | 현장조사 앱(QField 포크, C++/QML). 기본 브랜치 `master` |
| `sj-lab-openapi` | `C:\developer\workspace\sj-lab-openapi` | 공개 API 서비스 — API 목록(카탈로그) 제공 + mapservice-rest 중계(2026-09-29 신설, 키 발급 전) |
| `sj-lab-estate` | `C:\developer\workspace\sj-lab-estate` | 부동산 실거래 조회 API — estate 스키마 읽기 전용(2026-10-12 신설, fast-api-ai 에서 분리) |
| `sj-lab-openapi-web` | `C:\vscode_develop\sj-lab-openapi-web` | API 활용 페이지(React + Webpack, 허브 4번째 카드 OpenAPI) |
| `sj-lab-estate-web` | `C:\vscode_develop\sj-lab-estate-web` | 부동산 실거래 분석 페이지(React + Webpack, openapi-web 과 같은 구성. 2026-10-12 신설) |
| `sj-lab-admin` | `C:\developer\workspace\sj-lab-admin` | 관리자 페이지 조회 API — 서비스 상태·회원·OpenAPI·배치 읽기 전용(2026-12-17 신설, estate 와 같은 구성) |
| `sj-lab-admin-web` | `C:\vscode_develop\sj-lab-admin-web` | 관리자 페이지(React + Webpack, estate-web 과 같은 구성. 2026-12-17 신설) |
| `sj-qfieldsync` | `C:\vscode_develop\sj-qfieldsync` | QFieldCloud → PostGIS `qfield` 스키마 동기화 배치(파이썬, 30초 주기) |

이 저장소를 제외한 15개 저장소는 `.claude/settings.local.json`의 `permissions.additionalDirectories`에 등록되어 총괄 세션에서 바로 읽고 수정할 수 있습니다. 경로가 바뀌면 그 목록도 함께 고칩니다.

**플랫폼 소개 README 는 이 저장소의 `README.md` 입니다.** `stylealist/sj-lab` 은 **이 총괄
저장소 그 자체**이고(origin 이 같습니다), 그 README 가 깃허브에서 보이는 플랫폼 소개 페이지입니다.
한때 "로컬 clone 이 없는 별도 저장소" 로 적혀 있었는데 **사실이 아닙니다** — 2026-12-03 에 그
설명을 믿고 임시 디렉터리에 clone 했다가 푸시가 거부되어 알았습니다(원격 커밋 해시가 이 저장소와
같았습니다). 소개 문구를 고칠 일이 생기면 **여기서 바로** 고치면 됩니다.
이 README 의 "1. 서비스 접속 및 실서비스 체험 안내" 표는 운영 주소 목록이므로, 주소가 늘거나
바뀌면 지도 프론트의 "저장소 · 문의" 탭과 함께 확인할 것.
**폴더 신뢰(2026-09-15 등록, 2026-09-16 2곳 추가)**: 위 저장소 전부를 도구별 신뢰 목록에 미리 등록해 두었습니다. 새 저장소를 추가하면 세 곳 모두에 넣어야 워커가 신뢰 확인 창에서 멈추지 않습니다.
- Claude Code: `~/.claude.json`의 `projects["C:/..."].hasTrustDialogAccepted: true` (Orca 등에서 `c:/...` 소문자 드라이브 키로도 따로 생기므로 둘 다 확인)
- Antigravity CLI(agy): `~/.gemini/antigravity-cli/settings.json`의 `trustedWorkspaces` (`C:\\...` 형식)
- Gemini CLI: `~/.gemini/trustedFolders.json` (`"c:/...": "TRUST_FOLDER"`)

**Orca 프로젝트 목록**: 위 15개 저장소는 Orca에 `orca repo add --path <경로>`로 등록되어 사이드바에 표시됩니다(`orca repo list --json`으로 확인). 새 저장소도 같은 방식으로 추가합니다. `sj-lab-authserver`·`sj-lab-estate-web` 는 나중에 신설되어 아직 Orca에 등록되지 않았을 수 있으니, 사용하기 전에 `orca repo list --json`으로 확인할 것.

그 밖의 저장소(nginx 등)는 GitHub `stylealist/*`에 있으며, 로컬 경로는 확인되는 대로 이 표와 `additionalDirectories`에 추가합니다.

## 로컬 실행 구성 (포트·라우팅)

| 포트 | 프로세스 | 비고 |
|---|---|---|
| `8100` | API Gateway (`ApigatewayServiceApplication`, IntelliJ 실행) | `/map/**` → `lb://MAPSERVICE-REST` |
| `8761` | Eureka Discovery (`DiscoveryserviceApplication`) | `local` 프로파일은 자기 자신을 등록하지 않음. 대시보드 `http://localhost:8761` |
| 랜덤(`server.port: 0`) | `mapservice-rest` (IntelliJ 실행, 여러 인스턴스 가능) | Eureka 등록 후 게이트웨이로만 접근 |
| 랜덤(`server.port: 0`) | `sj-lab-scheduler` (context-path `/scheduler`) | 게이트웨이 `/scheduler/**`. 기동만 해도 cron 배치가 실제 DB에 적재하므로 검증용으로 함부로 띄우지 말 것. **CCTV는 기동 시 1회 즉시 수집됨**(스트리밍 URL이 주기적으로 갱신돼야 재생됨, 다음 06:00 cron까지 기다리지 않음) |
| `8000` | `fast-api-ai` (`python main.py`, `root_path=/fast-api-ai`) | 게이트웨이 `/fast-api-ai/**`. 로컬은 Eureka에 `127.0.0.1`로 등록. **`local-stack.ps1` 이 띄우지 않는다** — 직접 띄운다. 비슷한 단지 찾기(2026-12-24)를 켜려면 `.claude\settings.local.json` 의 `ESTATE_DB_URL`·`ESTATE_DB_USERNAME`·`ESTATE_DB_PASSWORD` 를 `AI_DB_URL`·`AI_DB_USERNAME`·`AI_DB_PASSWORD` 로 넣어 띄운다(JDBC 꼴 그대로 된다. 없으면 그 기능만 `NOT_CONFIGURED`). 색인을 만드는 데 2분쯤 걸린다. 단지 묻기(2026-12-24)를 켜려면 한 번 `python scripts/fetch_model.py` 로 모델 파일(약 118MB, `models/e5`, git 제외)을 받고 onnxruntime · sentencepiece 도 설치한다(`requirements.txt`). 규칙이 못 읽은 말을 맡기는 언어 모델(같은 날)까지 켜려면 `python scripts/fetch_llm.py` 로 모델(약 1.8GB, `models/llm`)을 받고, llama.cpp `b13673` 의 `win-cpu-x64` 판을 받아 그 안의 `llama-server.exe` 경로를 `LLM_SERVER_BIN` 에 넣어 띄운다(없으면 규칙만 쓴다. 127.0.0.1:8191 을 쓰고 메모리를 약 2GB 더 쓴다). 파이썬에서 `localhost` 로 부르면 Windows 에서 한 번에 2초씩 늦어지니 시험할 때는 `127.0.0.1:8000` 을 쓴다. numpy · scikit-learn · psycopg 가 필요해 전역 파이썬 대신 가상환경(`python -m venv`)에 `requirements.txt` 를 설치해 쓰는 것이 낫다. **띄워 둔 게이트웨이가 jar 를 다시 빌드한 뒤라면 처음 부르는 서비스에 500**(`FileNotFoundException ... LoadBalancerClientConfiguration`)이 날 수 있다(2026-12-24 실제 발생) — 게이트웨이를 다시 띄우거나 화면 쪽은 `AI_PROXY_TARGET=http://127.0.0.1:8000` 으로 바로 붙인다 |
| 랜덤(`server.port: 0`) | `sj-lab-authserver` (context-path `/auth`) | 게이트웨이 `/auth/**`. **hub·mapservice는 로그인 게이트가 있어 이게 없으면 접속 자체가 안 됨**(로그인 페이지 503). 로그인 페이지 `http://localhost:8100/auth/login.html` |
| `8110` | `sj-lab-openapi` (context-path `/open-api`) | 게이트웨이 `/open-api/**`. 데이터는 mapservice-rest 를 불러 중계하므로 **mapservice-rest 가 떠 있어야** 동작합니다. **`local-stack.ps1`이 8110에 띄웁니다**(2026-09-30). `.claude\settings.local.json`의 `OPENAPI_DB_URL`/`OPENAPI_DB_USERNAME`/`OPENAPI_DB_PASSWORD`가 셋 다 있으면 **API 키·사용량 기능까지 켜서** 띄우고, 없으면 키 API만 503이고 공개 조회는 정상입니다 |
| `8120` | `sj-lab-estate` (context-path `/estate`) | 게이트웨이 `/estate/**`. 부동산 실거래 조회. **접속 정보가 없어도 뜨고** 그때는 조회만 503(`NOT_CONFIGURED`)·`/estate/status` 는 `ready: false`. `local-stack.ps1` 이 `.claude\settings.local.json` 의 `ESTATE_DB_DSN` 을 JDBC 형식으로 바꿔 넣어 띄웁니다(2026-10-12). **회원 기능(관심 단지·메모)을 로컬에서 쓰려면 쓰기 가능한 계정이어야 합니다** — 종전에는 `mcp_readonly` 로 붙어 있어 담기가 `25006 cannot execute INSERT in a read-only transaction` 으로 실패했습니다(2026-11-24). 지금은 운영과 같은 `openapi_svc` 를 쓰도록 `ESTATE_DB_URL`/`USERNAME`/`PASSWORD` 를 넣어 두었고(그 세 값이 있으면 `ESTATE_DB_DSN` 보다 먼저 쓰입니다), 되돌리려면 그 세 키만 지우면 됩니다. **카카오톡 알림**(2026-11-26)을 로컬에서 쓰려면 `KAKAO_REST_API_KEY`(필요하면 `KAKAO_CLIENT_SECRET`)를 같은 파일에 넣으세요 — 없으면 그 기능만 꺼집니다. 스크립트가 넣어 주고, `KAKAO_SITE_URL` 을 적지 않으면 로컬에서는 `http://localhost:4200/` 로 맞춰 줍니다. **임장 동선의 실제 길**(2026-12-16)을 로컬에서 쓰려면 `TMAP_APP_KEY`(SK open API 앱 키)를 같은 파일에 넣으세요. 없으면 화면이 직선거리로 보여 줍니다. **대중교통 길찾기**(2026-12-17)는 **카카오톡 알림 키(`KAKAO_REST_API_KEY`)로 카카오 대중교통(전국)을 먼저** 묻습니다 — 그 앱에서 카카오맵이 켜져 있고 호출 허용 IP 에 이 PC 가 있어야 합니다. 그것을 쓸 수 없을 때 넘어가는 서울시 쪽은 `SEOUL_TRANSIT_SERVICE_KEY`(공공데이터포털 키)를 읽고, 없으면 수집용 키를 그대로 씁니다(**예비 키 `APIS_SERVICE_KEY_2` 먼저** — 2026-12-17 그 계정으로 활용신청해 그 키만 통합니다. 없으면 `APIS_SERVICE_KEY`). 활용신청 전 키면 401 이고 화면이 카카오맵 · 네이버지도로 넘겨 줍니다 |
| `3000` | `sj-lab-hub` (`npm start`) | 허브 첫 화면. 카드를 누르면 로컬에서는 지도 4000 · 부동산 4200 · OpenAPI 4100 · 관리자 4300 으로 간다(`App.js` 의 `LOCAL_FEATURE_PORTS`) |
| `4100` | `sj-lab-openapi-web` (`npm start`, webpack dev server) | API 활용 페이지. **API 호출은 dev server 프록시**(`/open-api` → `localhost:8100`)로 넘기므로 게이트웨이 CORS 목록에 4100을 넣지 않습니다. **떠 있는 게이트웨이가 `/open-api` 라우트 추가 이전 빌드면 8100이 404를 냅니다** — 그때는 `OPENAPI_PROXY_TARGET=http://localhost:8110`으로 띄워 백엔드를 직접 가리키세요(2026-09-30 실제 발생). 이 경우 화면의 "기본 주소"에 표시되는 `localhost:8100/open-api`는 안내용이라 로컬에서 그대로 부르면 404입니다 |
| `4200` | `sj-lab-estate-web` (`npm start`, webpack dev server) | 부동산 실거래 페이지. **API 호출은 dev server 프록시**(`/estate` → `localhost:8100`)라 게이트웨이 CORS 목록에 4200을 넣지 않습니다. 대신 **authserver `login.html` 의 `ALLOWED_REDIRECT_ORIGINS` 에 `http://localhost:4200` 이 있어야** 로그인 후 이 페이지로 되돌아옵니다(2026-10-12 추가 — 빠뜨리면 허브 카드를 눌러도 로그인 화면에서 멈춥니다) |
| `8130` | `sj-lab-admin` (context-path `/admin`) | 게이트웨이 `/admin/**`. 관리자 페이지 조회 전용 API. QFieldCloud 조직에서 admin 역할인 계정만 허용(로그인 서버가 로그인할 때 확인, 아니면 403. 2026-12-18 전에는 `ADMIN_USERNAMES` 목록). `local-stack.ps1` 이 8130 으로 띄우며 DB 설정이 따로 없으면 `ESTATE_DB_*`/`OPENAPI_DB_*` 를 공유한다 |
| `4300` | `sj-lab-admin-web` (`npm start`, webpack dev server) | 관리자 페이지. **API 호출은 dev server 프록시**(`/admin` → `localhost:8100`). authserver `login.html` 의 `ALLOWED_REDIRECT_ORIGINS` 에 `http://localhost:4300` 등록(2026-12-17) |
| `4000` | 프론트엔드 정적 서버(`node scripts/static-server.js <프론트경로> 4000`) | 게이트웨이 CORS 허용 origin. **`python -m http.server`로 띄우지 말 것** — Range 요청을 지원하지 않아 소개 영상의 재생 위치를 옮길 수 없습니다(2026-09-28 확인) |

**기동 순서**: Eureka(8761) → mapservice-rest → authserver → sj-lab-openapi(8110) → sj-lab-estate(8120) → 게이트웨이(8100) → 프론트(4000). 게이트웨이·백엔드는 반드시 `local` 프로파일로 띄워야 Eureka 주소(`localhost:8761`)가 잡힙니다(게이트웨이는 프로파일이 없으면 Eureka 주소가 비어 있음). 백엔드가 막 뜬 직후에는 게이트웨이의 레지스트리 캐시가 갱신될 때까지 잠시 503이 날 수 있으니, Eureka 대시보드에서 `MAPSERVICE-REST`가 UP인지 먼저 확인합니다.

**IntelliJ 없이 한 번에 기동**: `scripts\local-stack.ps1`이 Eureka → mapservice-rest → sj-lab-authserver → 게이트웨이 → 프론트 순서로 띄웁니다(JDK 17 자동 탐색, `local` 프로파일 고정).

```
powershell -ExecutionPolicy Bypass -File scripts\local-stack.ps1 start     # 빌드 후 전체 기동
powershell -ExecutionPolicy Bypass -File scripts\local-stack.ps1 start -NoBuild
powershell -ExecutionPolicy Bypass -File scripts\local-stack.ps1 status
powershell -ExecutionPolicy Bypass -File scripts\local-stack.ps1 stop      # 이 스크립트가 띄운 프로세스만 종료
```

- 이미 포트가 사용 중이면(예: IntelliJ로 실행 중) 그 구성요소는 건너뜁니다. `stop`은 `.local-stack\pids.json`에 기록된 프로세스만 종료하므로 IntelliJ 프로세스는 건드리지 않습니다.
- 로그·pid는 `.local-stack\`(git 제외)에 쌓입니다. `sj-lab-discoveryServer`는 `target/`이 git에 추적되므로 `.local-stack\build\` 복사본에서 빌드합니다.
- scheduler는 DB 적재 때문에 이 스크립트에 넣지 않았습니다.
- **`sj-lab-authserver`도 함께 띄웁니다**(2026-09-22 추가, mapservice-rest 다음·게이트웨이 전). 로컬 로그인은 비밀값 없이 됩니다 — JWT 서명 키는 `local` 프로파일의 로컬 전용 기본값, 일반 로그인은 입력한 QFieldCloud 계정으로 검증합니다. **체험용 계정 버튼**만 `AUTH_DEMO_USERNAME`/`AUTH_DEMO_PASSWORD`가 필요하며, 스크립트가 `.claude\settings.local.json`의 `env`에서 읽어 넣습니다(없으면 그 버튼만 503). IntelliJ로 authserver를 띄울 때는 Run Configuration의 환경변수에 같은 두 값을 넣으세요. 이미 다른 방법으로 떠 있으면(프로세스 명령줄에 `sj-lab-authserver`가 있으면) 건너뜁니다.
- **프론트 정적 서버는 Node로 띄웁니다**(`scripts/static-server.js`, 의존성 없음). `python -m http.server`는 `Range` 헤더를 무시하고 항상 200 + 전체 파일을 돌려주기 때문에, 브라우저가 동영상의 특정 지점을 요청할 수 없어 **재생 위치 이동(seek)이 동작하지 않습니다**(소개 영상에서 00:03 → 00:10으로 못 넘어가던 원인). 이 서버는 206 Partial Content로 응답하고 `Accept-Ranges: bytes`를 붙여 운영의 nginx와 같게 동작합니다. `node`가 없으면 스크립트가 경고를 찍고 예전처럼 python으로 띄웁니다(그 경우 seek 불가).
- **백엔드만 재기동하면 Eureka에 죽은 인스턴스가 남아** 게이트웨이 요청의 절반이 500이 됩니다(리스 만료까지 1~3분). 기다리거나, 죽은 인스턴스를 직접 해제하세요: `Invoke-WebRequest -Method Delete "http://localhost:8761/eureka/apps/MAPSERVICE-REST/<instanceId>"` (인스턴스 목록은 `http://localhost:8761/eureka/apps/MAPSERVICE-REST`, Accept: application/json).

**개발 DB = 운영 DB (2026-10-12 확인)**: `sjlab` 데이터베이스는 **개발과 운영이 같은 인스턴스**입니다.
클러스터 안에서는 서비스 이름 `postgresql-sjlab:5432`, 밖에서는 NodePort `30017` 로 같은 DB 에 붙습니다.
그래서 다음을 특히 조심합니다.

- **로컬에서 `sj-lab-scheduler` 를 띄우면 운영 데이터에 적재됩니다**(cron 이 바로 돌기 때문). 반드시 사용자 확인 후에.
- MCP(`sjlabDevDb`)로 보는 숫자는 **운영 숫자**입니다. 조회(SELECT)만 하고, DDL·DML 은 담당자에게 요청합니다.
- 표를 만드는 스크립트(`db/**.sql`)는 **한 번 실행하면 양쪽에 적용**됩니다(따로 운영용으로 또 돌릴 필요 없음).
- 운영 서비스용 계정은 조회 전용으로 따로 둡니다(`db/estate/estate_read_role.sql` 의 `estate_read` 처럼).

**외부 서비스**: QFieldCloud `https://qfield.sj-lab.co.kr` — 현장조사 앱이 조사 데이터와 첨부 파일(사진·음성·영상)을 올리는 곳이고, `sj-qfieldsync`가 여기서 내려받아 DB에 적재합니다. **API는 인증이 필요**하므로(`/api/v1/` → 401) 브라우저가 첨부 파일을 직접 받을 수 없어, 백엔드 중계 엔드포인트(`/map/qfield/facilities/{totalId}/media`)를 통해 재생합니다. GeoServer는 `https://geoserver.sj-lab.co.kr`.

**첨부 재생용 환경변수**: 미디어 중계는 QFieldCloud 계정이 있어야 동작합니다. 없으면 그 엔드포인트만 503(`NOT_CONFIGURED`)이고 나머지는 정상입니다.

```
QFIELD_USERNAME  QFieldCloud 계정
QFIELD_PASSWORD  비밀번호
QFIELD_BASE_URL  기본값 https://qfield.sj-lab.co.kr
```

- **로컬**: `scripts\local-stack.ps1`의 `loadQfieldCredentials`가 백엔드 기동 직전에 ① 이미 설정된 환경변수 ② `.claude\settings.local.json`의 `env` 순으로 읽어 넣습니다. 그래서 값이 한 번 들어가 있으면 그냥 `start`만 해도 첨부가 재생됩니다. 기동 로그의 `QField 계정 적용:` / `주의: QField 계정이 없어...` 줄로 어느 쪽인지 확인할 수 있습니다.
- **저장소 파일(`application.yml`, 스크립트 등)에 값을 적지 말 것** — 이 저장소는 public입니다. 로컬 값은 `.gitignore` 대상인 `.claude\settings.local.json`에만 둡니다.
- **운영**: `sj-lab-k8s-manifests`의 `mapservice-rest` 차트가 `qfield-credentials` Secret을 `optional: true`로 참조합니다(v1.25). Secret이 생성되어 현재 정상 동작합니다.
- 양쪽 확인은 같은 URL 형태로 합니다 — 200과 올바른 `Content-Type`(`image/jpeg`·`audio/mp4`·`video/mp4`)이 나오면 정상입니다.

```
http://localhost:8100/map/qfield/facilities/{totalId}/media?path=...
https://api.sj-lab.co.kr/map/qfield/facilities/{totalId}/media?path=...
```

**운영 대응**: 프론트 `https://sj-lab.co.kr` → `https://api.sj-lab.co.kr/map/...`(게이트웨이) → Eureka `https://eureka.sj-lab.co.kr`. 운영 프로파일은 저장소 밖(Helm/ConfigMap)에서 주입됩니다.

- 프론트엔드의 `getApiUrl()`은 로컬에서 `http://localhost:8100` + `/map/...`을 호출하므로, **8100은 백엔드가 아니라 게이트웨이**입니다.
- 게이트웨이 CORS 허용 origin은 `http://localhost:4000`, `https://sj-lab.co.kr`, `https://www.sj-lab.co.kr`뿐입니다. 프론트엔드를 다른 포트(예: `python -m http.server 8000`)로 띄우면 API 호출이 403으로 막힙니다.
- 새 API 동작 검증은 게이트웨이를 통해 `Origin: http://localhost:4000` 헤더로 호출해 확인합니다.

## 반드시 지킬 것

- 총괄 세션은 `C:\developer\workspace\sj-lab`에서 띄울 것. 백엔드 작업은 반드시 `C:\developer\workspace\mapservice-rest`에서 할 것 — 다른 경로에 clone한 복사본에서 작업하지 말 것.
- `scripts\local-stack.ps1`은 백엔드 소스를 `workspaceRoot\mapservice-rest`에서 빌드합니다(이 저장소에는 소스가 없음). 경로가 다르면 `-workspaceRoot` 인자를 줄 것.
- 에이전트가 검증용 서버를 따로 띄울 때 `8100`(게이트웨이)·`8761`(Eureka)을 쓰거나 IntelliJ로 띄운 프로세스를 종료하지 말 것. 별도 포트(예: `--server.port=8101`)로 띄우고 검증 후 그 프로세스만 종료할 것.
- Orca로 Antigravity 워커를 신뢰 목록에 없는 폴더에 띄우면 "Do you trust the contents of this project?" 확인에서 멈춥니다. 위 여섯 저장소는 미리 등록되어 있으니, 다른 폴더(새 worktree 포함)에서 멈추면 위 신뢰 목록에 추가하거나 사용자가 해당 탭에서 승인하고, 실패한 Dispatch는 `worker-start --retry-of`로 교체합니다.
- 저장소를 넘나드는 설정·문서가 바뀌면 이 문서와 `docs/mcp.md`를 코드 변경 직후 갱신할 것.
