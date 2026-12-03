# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.

## sj-lab 통합 허브 (총괄 기준 저장소)

이 저장소는 **sj-lab 플랫폼 전체를 총괄하는 기준 저장소**입니다(2026-09-30 `mapservice-rest`에서 이전).
저장소를 넘나드는 작업(DB → 백엔드 → 디스커버리 → 게이트웨이 → 프론트엔드 → 배포)은 여기서 세션을 띄워 진행하고,
공통 설정과 문서를 여기서 관리합니다.

- MCP 설정(`.mcp.json`), 로컬 비밀값(`.claude/settings.local.json`), Bash 가드 훅(`.claude/hooks/guard.sh`)
- 시스템 구조·API 계약·배포 경로 문서(`docs/`)
- 로컬 기동 스크립트(`scripts/`), 작업 로그(`history/`), 옮긴 파일 보관(`trash/`)
- DB 스크립트(`db/<스키마>/*.sql`) — 표 생성(DDL). **실행은 에이전트가 하지 않고 담당자가** 합니다(`db/README.md`)
- 저장소 자체의 `README.md`는 **플랫폼 소개 페이지**(면접관·처음 보는 사람이 읽는 문서)입니다. 서비스 주소 표가 있으니
  운영 주소가 바뀌면 지도 프론트의 "저장소 · 문의" 탭과 함께 갱신할 것.

각 저장소의 코드 규칙은 그 저장소의 `CLAUDE.md`를 따릅니다(백엔드 규칙은 `mapservice-rest/CLAUDE.md`).

- @docs/system-architecture.md — DB → 백엔드 → Eureka → 게이트웨이 → 프론트 전체 구조, API 계약 표, 저장소를 넘나드는 변경 체크리스트
- @docs/dev-environment.md — 로컬 저장소 경로, 포트·라우팅(8100=게이트웨이, 4000=지도, 4100=API 활용 페이지, 8761=Eureka), CORS
- @docs/mcp.md — GitHub/DB MCP 설정과 비밀값 관리 규칙
- `docs/k8s-runbook.md` — **쿠버네티스 실행 명령 모음(사용자 실행용)**. 상태 보기·파드가 안 뜰 때·재시작/롤백·Secret 보기/만들기·ArgoCD 확인. 에이전트는 실행하지 않고 이 문서에 명령을 누적한다
- `docs/k8s-secrets.md` — 운영 k8s Secret·Jenkins Credential 이름·용도·없을 때 증상. 차트의 `secretKeyRef`/`pullSecret`을 바꾸면 이 문서도 같이 고칠 것
- `docs/openapi-expose-checklist.md` — **백엔드에 새 조회 기능을 만들면 공개 API(`sj-lab-openapi`)에도 같은 작업에서 함께 열기**. 열 수 있는지 판단하는 4가지 기준, 카탈로그 항목 형식, 함께 고칠 문서, 확인 방법
- `docs/backfill-workflow.md` — **공공데이터 과거 기간을 대량으로 받는 작업(backfill)의 절차와 함정**. 띄우는 순서(스케줄러 → 드라이버 → 완료 감시기), 중단·재개, 실제로 부딪힌 함정 7가지(적재 코드의 기간 필터·키 이중 인코딩·타임아웃 없음·429를 빈 결과로 넘기기·키×엔드포인트별 한도·로그 오류로 사망·클라이언트 타임아웃 시 커서 전진), 속도 측정 결과. **새 백필을 시작하기 전에 읽을 것**
- `docs/deploy-static-sites.md` — 허브·지도·API 활용 페이지 정적 배포(웹서버 노드에 파일 복사). **세 사이트가 한 디렉터리를 공유해 허브 배포가 하위 사이트를 지울 수 있음** — 안전한 배포 스테이지, 확인(`scripts/check-prod-sites.ps1`)·복구 방법
- `docs/jenkins/` — 서비스별 Jenkins 파이프라인 원본(`*-pipeline.groovy`)과 잡 생성용 설정(`*-job-config.xml`).
  잡을 고치면 groovy 를 같은 작업에서 갱신할 것(**groovy 가 단일 소스**, XML 은 `scripts/make-jenkins-job-config.py` 로 다시 만든다).
  잡 이름 규칙·새 잡 만드는 두 가지 방법(UI·API)·만들기 전 준비물은 `docs/jenkins/README.md`
- `docs/argocd/*.yaml` — ArgoCD Application 정의(화면에서 손으로 만들던 설정을 글로 남긴 것).
  **이미지로 배포하는 새 서비스는 이것을 등록하지 않으면 태그만 올라가고 배포되지 않는다**
- `docs/estate-geocode-workflow.md` — **아파트 단지 좌표 받기(지오코딩) 절차**. 준비물(표·키), 단지 긁어오기 → 좌표 채우기 명령, 두 가지 API 와 좌표계 차이, **미리 막아 둔 함정 6가지**, 확인 쿼리
- `docs/estate-map-plan.md` — **부동산을 지도 기반(호갱노노 형태)으로 가는 길**. 원천에 좌표가 없다는 사실, 두 표의 키로 좌표를 얻는 API 2가지와 파라미터 조립식, 좌표가 필요한 단지 수(44,581), 좌표 없이 지금 가능한 읍면동 색칠 지도, 단계별 순서와 미리 조심할 것
- `docs/analysis/*.md` — 개발 DB 연결·권한·스키마 점검 및 인덱스·뷰·데이터 품질 분석
- `db/README.md` — 표 생성 스크립트 목록, 실행 순서, 실행 전에는 어떤 기능이 막히는지

공통 규칙:
- 답변은 한글로 할 것.
- 코드 추가·수정 중 CLAUDE.md 또는 docs에 반영해야 할 내용이면 코드 변경 직후 바로 추가할 것.
- 함수·변수 이름은 카멜 형식으로 지을 것.
- 바로 commit, push하지말고 한번 물어본후에 진행할것
- 다른 저장소(백엔드·게이트웨이·디스커버리·scheduler·fast-api-ai·authserver·openapi·프론트엔드·hub·k8s-manifests·qfieldsync·infra-manage-app) 파일을 수정하기 전에 그 저장소의 `CLAUDE.md`를 먼저 Read할 것(이 세션에 자동 로드되지 않음). git 작업은 `git -C <경로>`로 저장소별로 할 것.
- API 경로·응답 형식을 바꾸면 백엔드와 프론트를 같은 작업에서 함께 수정하고 `docs/system-architecture.md`의 API 계약 표를 갱신할 것.
- **백엔드에 새 조회(GET) 기능을 추가하면 공개 API(`sj-lab-openapi`)에 열 수 있는지 판단하고, 열 수 있으면 같은 작업에서 카탈로그(`api-catalog.json`)에 함께 추가할 것** — 기준·절차는 `docs/openapi-expose-checklist.md`. 애매하면 열지 말고 사용자에게 먼저 물어볼 것.
- `.claude/hooks/guard.sh`가 `git reset --hard`, `git push --force`, 그리고 `claude` 문자열이 들어간 Bash 명령을 차단합니다. 차단되면 우회하지 말고 다른 도구(Read/Grep/PowerShell)로 해결할 것.
- 현재는 개발DB와 운영DB를 동일하게 사용 중
- **쿠버네티스 작업은 에이전트가 실행하지 않는다(2026-11-16 사용자 지정).** `kubectl` 로 하는 모든 것(Secret 생성·갱신, 파드 재시작, 롤백, 조회)과 Jenkins 잡 실행은 **사용자가 직접** 한다. 에이전트는 **그대로 복사해 쓸 수 있는 명령을 만들어 주고** 그 명령을 `docs/k8s-runbook.md` 에 **누적해 적는다**(새 작업이 생기면 그 문서에 블록을 추가할 것).
  - 작업 PC 에는 kubeconfig 가 없다(`kubectl config current-context` → `current-context is not set`). 그래서 에이전트가 돌려도 실패한다 — 추측하지 말고 명령만 전달할 것.
  - 비밀값이 들어가는 명령은 **값을 적지 말 것.** 서버에서 직접 할 때는 `read -s` 로 입력받는 형태로 만든다(셸 히스토리에 남지 않게).
  - 외부 포털 키 재발급(공공데이터포털·ITS·생활안전지도·QFieldCloud)도 사용자만 할 수 있다.

작업 규칙:
- **작업 범위**: `docs/dev-environment.md`의 "로컬 저장소 경로" 표에 명시된 저장소 안에서만 작업할 것. 표에 없는 경로를 읽거나 고쳐야 하면 먼저 사용자에게 확인하고, 승인되면 그 표와 `additionalDirectories`에 추가할 것.
- **DB**: 기본은 조회(SELECT)만 할 것. **개발 DB 와 운영 DB 는 같은 인스턴스다**(2026-10-12 확인) — MCP 로 보는 숫자가 운영 숫자이고, 로컬 scheduler 기동도 운영 적재다. 사용자가 특정 스크립트를 콕 집어 "실행해줘"라고 지시한 경우에만 예외로 실행하되, ① 실행할 SQL을 먼저 저장소에 스크립트 파일로 남기고 ② 대상 DB·계정을 밝힌 뒤 ③ 실행 결과와 함께 history에 기록할 것. 그 외에는 `CREATE`/`ALTER`/`DROP`(DDL), `GRANT`/`REVOKE`(DCL), `INSERT`/`UPDATE`/`DELETE`(DML)를 임의로 실행하지 말 것 — 필요한 SQL은 실행하지 말고 사용자에게 제안만 할 것. scheduler를 로컬에서 띄우면 cron 배치가 DB에 적재하므로 이것도 사용자 확인 후에.
- **파일 삭제**: 파일을 지우지 말고 `trash/<YYYY-MM-DD>/` 아래에 원래 경로 구조를 유지한 채 옮길 것(예: `trash/2026-09-16/docs/old.md`). 옮긴 파일은 그 버전의 history 문서에 기록할 것.
- **git push**: 자동으로 push하지 말 것. 사용자가 명시적으로 요청할 때만 push하며, 커밋은 저장소별로 `git -C <경로>`로 할 것.
- **변경 기록(history)**: 파일을 실제로 변경한 작업마다 `history/history_v<major>.<minor>.md`를 새로 만들 것(조회·질문만 한 턴은 기록하지 않음). 내용은 사용자가 입력한 프롬프트 원문, 변경된 결과물(파일별 요약), 접속 URL 링크를 포함할 것. 직전 버전에서 minor를 1 올리고, 구조가 바뀌는 큰 작업이면 major를 올릴 것.
- 작업 로그의 내용은 비개발자들도 공유가 쉽게되도록 최대한 일상적인 언어를 사용해서 작성할것.
  - **제목(h1·h2)은 명사로 끊지 말고 "합니다/입니다" 로 끝맺을 것**(2026-12-04 사용자 지정).
    "범례가 왼쪽 패널 뒤로 숨던 것" 처럼 끊으면 **무슨 일이 있었는지 알려면 본문까지 읽어야 한다** —
    "범례가 왼쪽 패널 뒤로 숨었습니다" 로 쓴다. 단 **"요청 · 검증 · 결과 · 바뀐 파일" 같은 짧은
    꼬리표는 그대로 둔다**(문장으로 늘이면 읽기만 번거롭다).
  - **전문 용어 대신 일상 말을 쓸 것**: 파드 → 서버 한 대 · 테이블 → 표 · 컬럼 → 칸 ·
    백엔드 → 서버 쪽 · 프론트 → 화면 쪽 · 커밋 → 저장 · 푸시 → 올리기 · 토큰 → 출입증 ·
    캐시 → 미리 담아 둔 값 · 폴백 → 대비 동작. **화면에 그 이름으로 뜨는 말**(API · 게이트웨이 ·
    레이어)은 그대로 둔다 — 바꾸면 무엇을 가리키는지 알 수 없어진다.
  - **명령 · 코드 · 사용자가 입력한 프롬프트 원문 · 파일 이름은 바꾸지 말 것.**
- 최대한 한눈에 들어오도록 핵심위주로 심플하게 작성할것
- **공유 웹사이트**: history 문서를 추가·수정하면 같은 작업에서 두 곳을 함께 갱신할 것.
  1. `history/web/artifact.html` — 팀에 링크로 공유하는 발행 페이지의 원본.
     **`<meta name="viewport">` 를 지우지 말 것**(2026-12-03) — 없으면 브라우저가 980px 짜리
     화면으로 그린 뒤 통째로 축소해 휴대폰에서 글자가 읽히지 않는다(실측). 발행 페이지는
     claude.ai 가 같은 줄을 넣어 주지만 이 파일을 그대로 열 때를 위해 여기에도 둔다.
     폰 보정(`@media (max-width: 760px)`)도 파일 안에 있다 — 기준 760px 은 프론트 전체와 같다. 버전 패널을 추가한 뒤 **같은 URL로 다시 발행**해야 링크가 유지됨(발행 주소: `https://claude.ai/artifact/HhEYu2UmxSko5h8uef7hB9`). 발행은 외부 서비스에 내용을 올리는 행위이므로 민감 정보를 싣지 말 것.
  - 작업로그는 탭으로 관리되며 한 탭에 15개의 로그가 포함되도록 한다(예: v1.0 ~ v1.14, v1.15 ~ v1.29).
    - 페이지 스크립트(`chipsPerGroup = 15`)가 로드 시 버전 칩을 순서대로 15개씩 다시 묶고 탭 이름(`v첫 – v끝`)도 만든다. 새 버전은 마지막 묶음 끝에 칩만 추가하면 되며, 마크업의 묶음도 가능하면 15개 단위로 맞춰 둘 것(스크립트가 꺼진 환경 대비).
    - **다시 묶은 것은 접기 영역(`.vchip-area`) 안에 넣을 것**(2026-12-04). `.vswitch-inner` 에
      바로 붙이면 접기 영역 **밖**으로 나가 폰에서 접어도 머리말 높이가 줄지 않는다
      (실측: 657px 그대로 → 고친 뒤 50px). 버전이 160개를 넘어 폰에서는 **접은 채로 열고**
      버전을 고르면 **저절로 접는다**. 큰 화면에서는 접기 단추를 숨기고 늘 펼쳐 둔다.
  2. `history/web/index.html` — 오프라인용 요약 페이지. 외부 CDN·빌드 도구 없이 단일 HTML로 유지할 것.
     - **긴 주소·파일 이름이 줄바꿈되게 둘 것**(2026-12-04). `word-break: keep-all` 만 주면
       긴 영문 한 덩어리가 통째로 버텨 폰에서 문서가 543px 로 넓어진다(화면 390px) —
       `overflow-wrap: anywhere` 를 함께 준다. 표를 가로로 미는 상자(`white-space: nowrap`)로
       만들면 그 줄바꿈을 되레 막으니 쓰지 말 것.
  - 새 history 문서의 접속 URL 표 맨 위에 발행 페이지 주소를 넣을 것
- **AI에이전트 오케스트레이션**: 오케스트레이션을 진행할 때 최종 검증은 반드시 Claude로 진행할 것.
  1. Claude를 메인으로 하되 일일 남은 토큰에 따라 antigravity도 활용할 것
  2. 프론트엔드 개발은 antigravity를 적극적으로 활용할 것

## 반드시 지킬것

- **모든 프론트 화면은 휴대폰과 데스크톱 양쪽에서 쓸 수 있어야 한다**(2026-12-03 사용자 지정).
  새 화면을 만들 때 "나중에 반응형을 입힌다" 로 미루지 말 것 — 뒤에 붙이면 이미 자리를 잡은
  요소들이 서로 밀어내 고칠 곳이 훨씬 많아진다.
  - **좁은 화면의 경계는 760px**, 프론트 네 곳이 같은 값을 쓴다.
    허브 · 부동산 · API 센터는 `src/useIsPhone.js`, 지도는 `css/layouts/mobile.css`(+ `ui.js`·`map-legend.js`).
  - 받아들일 수 있는 상태: ① 가로로 넘치지 않을 것(`scrollWidth > clientWidth` 면 화면 전체가
    축소돼 글자가 안 읽힌다) ② 무엇도 화면 밖에 숨지 않을 것 ③ 옆칸(패널·목록)은 폰에서
    화면을 덮는 창이거나 위아래로 세울 것 ④ **데스크톱이 그대로일 것**.
  - **머리말의 가로 스크롤 막대는 보이지 않게 한다**(2026-12-03, 프론트 네 곳 공통). 막대는
    스크롤 상자의 **아래 끝**에 그려지는데 머리말이 얕아 어디에 두든 아래 선과 겹쳐 보인다
    (세 번 고치고 결국 지우는 쪽으로 정했다). 대신 오른쪽 끝을 흐리게 해 "더 있다" 를 알린다.
  - 확인은 **360 · 390 · 430 · 768 · 1500** 다섯 폭에서 재고 폰·데스크톱 화면을 캡처해 본다.
    **768px(태블릿)을 빠뜨리지 말 것** — 그 폭은 폰도 데스크톱도 아니어서, 폰만 고치면
    거기서 넘친다(2026-12-03 부동산에서 실제 발생).
    콘솔 오류 0건도 함께.
  - 각 저장소의 `CLAUDE.md` 에 같은 규칙이 적혀 있다 — 세부는 그쪽을 따른다.

- 프롬프트에 /orchestration 를 쓰지 않아도 기본값으로 /orchestration로 실행되도록 할 것

## 이 저장소에서 자주 쓰는 명령

이 저장소에는 빌드할 코드가 없습니다. 로컬 전체 기동과 운영 확인만 합니다.

```
powershell -ExecutionPolicy Bypass -File scripts\local-stack.ps1 start     # 빌드 후 전체 기동
powershell -ExecutionPolicy Bypass -File scripts\local-stack.ps1 start -NoBuild
powershell -ExecutionPolicy Bypass -File scripts\local-stack.ps1 status
powershell -ExecutionPolicy Bypass -File scripts\local-stack.ps1 stop      # 이 스크립트가 띄운 프로세스만 종료
powershell -ExecutionPolicy Bypass -File scripts\check-prod-sites.ps1      # 운영 정적 사이트 상태 확인
```

- `local-stack.ps1`은 **백엔드 소스를 `C:\developer\workspace\mapservice-rest`에서 빌드**합니다(이 저장소에는 소스가 없음).
  경로를 옮겼다면 `-workspaceRoot` 인자를 주거나 스크립트 상단 기본값을 고칠 것.
- 상태 파일(`.local-stack/`)과 로컬 비밀값(`.claude/settings.local.json`)은 이 저장소에 생기며 git에서 제외됩니다.

## README 유지 규칙

- **플랫폼에 서비스·주소·기능이 추가되거나 바뀌면 같은 작업에서 `README.md`도 함께 갱신할 것.**
- **README는 면접관·처음 보는 사람이 읽는 문서**입니다. 사용자·리뷰어 관점의 설명(무엇을·왜·어떻게 확인하는지)은 README에,
  에이전트/내부 작업 규칙은 이 문서(CLAUDE.md)에 둡니다.
- 문구가 실제와 어긋나지 않는지 확인하고, 구현되지 않은 기능을 적지 말 것. 한계·미구현 항목은 숨기지 말고 적습니다.
