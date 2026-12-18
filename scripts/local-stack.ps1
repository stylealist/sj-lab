<#
  sj-lab 로컬 스택을 IntelliJ 없이 띄우고 끄는 스크립트 (Windows PowerShell 5.1)

  사용법 (mapservice-rest 루트에서):
    powershell -ExecutionPolicy Bypass -File scripts\local-stack.ps1 start            # 빌드 후 전체 기동
    powershell -ExecutionPolicy Bypass -File scripts\local-stack.ps1 start -NoBuild   # 기존 jar로 기동
    powershell -ExecutionPolicy Bypass -File scripts\local-stack.ps1 status
    powershell -ExecutionPolicy Bypass -File scripts\local-stack.ps1 stop

  기동 순서: Eureka(8761) → mapservice-rest(랜덤 포트) → sj-lab-authserver(랜덤 포트, 로그인) → sj-lab-openapi(8110) → sj-lab-estate(8120, 부동산) → sj-lab-admin(8130, 관리자) → API Gateway(8100) → 프론트 정적 서버(4000)
  - hub·mapservice 는 로그인 게이트가 있어 authserver 없이는 접속 자체가 안 된다(로그인 페이지 503).
  - 체험용 계정(AUTH_DEMO_*)·첨부 중계 계정(QFIELD_*)·공개 API DB 계정(OPENAPI_DB_*)은
    .claude\settings.local.json 의 env 에서 읽는다.
  - sj-lab-openapi 는 8110 에 띄운다. API 활용 페이지(4100)의 webpack dev server 가
    OPENAPI_PROXY_TARGET=http://localhost:8110 으로 여기에 직접 넘기면 게이트웨이를 거치지 않는다.
    OPENAPI_DB_* 가 있으면 API 키·사용량 기능까지 켜서 띄운다(없으면 키 API 만 503, 공개 조회는 정상).
  - 이 스크립트가 띄운 프로세스만 .local-stack\pids.json 에 기록하고, stop 은 그 프로세스만 종료한다.
  - 포트가 이미 사용 중이면(예: IntelliJ로 실행 중) 그 구성요소는 건너뛴다.
  - sj-lab-discoveryServer 는 target/ 이 git에 추적되므로 원본이 아닌 .local-stack\build 복사본에서 빌드한다.
  - sj-lab-scheduler 는 기동 시 cron 배치가 실제 DB에 적재하므로 이 스크립트에 넣지 않는다.
#>
param(
  [Parameter(Position = 0)][ValidateSet('start', 'stop', 'status')][string]$action = 'status',
  [switch]$NoBuild,
  [string]$workspaceRoot = 'C:\developer\workspace',
  [string]$frontendRoot = 'C:\vscode_develop\sj-lab-mapservice'
)

$ErrorActionPreference = 'Stop'
# 이 저장소(sj-lab)는 총괄 기준 저장소라 소스가 없다. 상태 파일·비밀값만 여기에 두고,
# 백엔드(mapservice-rest) 빌드는 workspaceRoot 아래의 그 저장소에서 한다.
$hubRoot = Split-Path -Parent $PSScriptRoot
$backendRoot = Join-Path $workspaceRoot 'mapservice-rest'
$stateDir = Join-Path $hubRoot '.local-stack'
$pidFile = Join-Path $stateDir 'pids.json'
New-Item -ItemType Directory -Force $stateDir | Out-Null

function findJdk17 {
  $candidates = @($env:JDK17_HOME, 'C:\Program Files\Java\jdk-17') + @(Get-ChildItem "$env:USERPROFILE\.jdks" -Directory -Filter '*17*' -ErrorAction SilentlyContinue | ForEach-Object FullName)
  foreach ($c in $candidates) { if ($c -and (Test-Path (Join-Path $c 'bin\java.exe'))) { return $c } }
  throw 'JDK 17을 찾지 못했습니다. JDK17_HOME 환경변수를 지정하세요.'
}

function testPort([int]$port) {
  [bool](Get-NetTCPConnection -State Listen -LocalPort $port -ErrorAction SilentlyContinue)
}

function waitUntil([scriptblock]$condition, [int]$timeoutSec, [string]$label) {
  $deadline = (Get-Date).AddSeconds($timeoutSec)
  while ((Get-Date) -lt $deadline) {
    if (& $condition) { return }
    Start-Sleep -Seconds 2
  }
  throw "$label 대기 시간($timeoutSec 초) 초과. .local-stack 로그를 확인하세요."
}

function readPids {
  if (Test-Path $pidFile) { return (Get-Content $pidFile -Raw | ConvertFrom-Json) }
  return $null
}

function savePid([string]$name, [int]$processId) {
  $pids = @{}
  $existing = readPids
  if ($existing) { $existing.PSObject.Properties | ForEach-Object { $pids[$_.Name] = $_.Value } }
  $pids[$name] = $processId
  $pids | ConvertTo-Json | Set-Content $pidFile -Encoding ascii
}

function invokeMavenPackage([string]$projectDir, [string]$jdkHome) {
  Write-Host "  빌드: $projectDir"
  $env:JAVA_HOME = $jdkHome
  Push-Location $projectDir
  $previousPreference = $ErrorActionPreference
  $ErrorActionPreference = 'Continue'   # 5.1에서 네이티브 stderr 출력이 종료 오류로 바뀌지 않게
  try {
    & .\mvnw.cmd -q clean package -DskipTests
    if ($LASTEXITCODE -ne 0) { throw "빌드 실패: $projectDir" }
  } finally {
    $ErrorActionPreference = $previousPreference
    Pop-Location
  }
}

function loadLocalSecrets([string[]]$keys) {
  <#
    로컬 비밀값을 자식 프로세스(백엔드·authserver)가 물려받도록 현재 프로세스 환경변수에 채운다.

    읽는 순서:
      1. 이미 설정된 환경변수 (셸에서 직접 넣은 경우 그대로 존중)
      2. .claude\settings.local.json 의 env  ← 이 저장소의 로컬 비밀값 보관처(.gitignore 대상)

    저장소 파일(application.yml 등)에는 절대 적지 않는다 — 이 저장소는 public 이다.
  #>
  if (-not ($keys | Where-Object { -not [Environment]::GetEnvironmentVariable($_) })) { return }

  $settingsPath = Join-Path $hubRoot '.claude\settings.local.json'
  if (Test-Path $settingsPath) {
    try {
      $localEnv = (Get-Content $settingsPath -Raw -Encoding UTF8 | ConvertFrom-Json).env
      foreach ($key in $keys) {
        if (-not [Environment]::GetEnvironmentVariable($key) -and $localEnv -and $localEnv.$key) {
          Set-Item -Path "env:$key" -Value $localEnv.$key
        }
      }
    } catch {
      Write-Host "  주의: settings.local.json 을 읽지 못했습니다($($_.Exception.Message))"
    }
  }
}

function loadQfieldCredentials {
  # 시설물 첨부(사진·음성·영상) 중계용 QFieldCloud 계정. 없으면 미디어 엔드포인트만 503.
  loadLocalSecrets @('QFIELD_USERNAME', 'QFIELD_PASSWORD', 'QFIELD_BASE_URL')
  if ($env:QFIELD_USERNAME -and $env:QFIELD_PASSWORD) {
    Write-Host "  QField 계정 적용: $($env:QFIELD_USERNAME) (첨부 재생 가능)"
  } else {
    Write-Host '  주의: QField 계정이 없어 첨부(사진·음성·영상) 재생은 503 입니다.'
    Write-Host '        .claude\settings.local.json 의 env 에 QFIELD_USERNAME/QFIELD_PASSWORD 를 넣으세요.'
  }
}

function loadDemoCredentials {
  # 로그인 페이지 "체험용 계정으로 로그인"용. 없으면 그 버튼만 503, 일반 로그인은 정상.
  # (JWT 서명 키는 local 프로파일에서 로컬 전용 기본값을 쓰므로 따로 넣을 필요 없음)
  loadLocalSecrets @('AUTH_DEMO_USERNAME', 'AUTH_DEMO_PASSWORD')
  # 회원가입 카카오 본인 확인(2026-12-18) — 임장 노트 알림과 같은 키. 없으면 가입만 닫힌다(503).
  loadLocalSecrets @('KAKAO_REST_API_KEY', 'KAKAO_CLIENT_SECRET')
  if ($env:KAKAO_REST_API_KEY) { Write-Host '  회원가입 카카오 본인 확인 켜짐' }
  if ($env:AUTH_DEMO_USERNAME -and $env:AUTH_DEMO_PASSWORD) {
    Write-Host "  체험용 계정 적용: $($env:AUTH_DEMO_USERNAME)"
  } else {
    Write-Host '  주의: 체험용 계정이 없어 로그인 페이지의 체험용 버튼은 503 입니다.'
    Write-Host '        .claude\settings.local.json 의 env 에 AUTH_DEMO_USERNAME/AUTH_DEMO_PASSWORD 를 넣으세요.'
  }
}

function loadEstateDbCredentials {
  # 부동산 조회 서비스(sj-lab-estate)용 DB 접속. 로컬 비밀값에는 파이썬 시절 쓰던
  # ESTATE_DB_DSN(postgresql://계정:비밀번호@호스트:포트/DB)이 들어 있어, JDBC 형식으로 바꿔 넣는다.
  # 값이 없으면 조회 API 만 503 이고 /estate/status 는 정상이므로 기동은 그대로 한다.
  loadLocalSecrets @('ESTATE_DB_URL', 'ESTATE_DB_USERNAME', 'ESTATE_DB_PASSWORD', 'ESTATE_DB_DSN')
  if (-not $env:ESTATE_DB_URL -and $env:ESTATE_DB_DSN) {
    if ($env:ESTATE_DB_DSN -match '^postgres(ql)?://([^:]+):([^@]+)@([^:/]+):(\d+)/([^?]+)') {
      $env:ESTATE_DB_USERNAME = [System.Uri]::UnescapeDataString($Matches[2])
      $env:ESTATE_DB_PASSWORD = [System.Uri]::UnescapeDataString($Matches[3])
      $env:ESTATE_DB_URL = "jdbc:postgresql://$($Matches[4]):$($Matches[5])/$($Matches[6])"
    } else {
      Write-Host '  주의: ESTATE_DB_DSN 형식을 알 수 없어 부동산 DB 접속을 건너뜁니다.'
    }
  }
  if ($env:ESTATE_DB_URL) {
    Write-Host '  부동산 DB 접속 적용 (조회 가능)'
  } else {
    Write-Host '  주의: 부동산 DB 접속 정보가 없어 조회 API 는 503 입니다(/estate/status 는 정상).'
    Write-Host '        .claude\settings.local.json 의 env 에 ESTATE_DB_DSN 또는 ESTATE_DB_URL 등을 넣으세요.'
  }

  # 목표가 도달을 카카오톡으로 알리는 기능(2026-11-26). 키가 없으면 그 기능만 꺼지고
  # 화면이 연결 단추를 숨긴다 — 기동과 다른 기능에는 영향이 없다.
  # **로컬에서 시험하려면 메시지 단추가 열 주소도 로컬로 바꿔야** 한다(기본값은 운영 주소).
  loadLocalSecrets @('KAKAO_REST_API_KEY', 'KAKAO_CLIENT_SECRET', 'KAKAO_SITE_URL')
  if ($env:KAKAO_REST_API_KEY) {
    if (-not $env:KAKAO_SITE_URL) { $env:KAKAO_SITE_URL = 'http://localhost:4200/' }
    Write-Host '  카카오 알림 켜짐 (목표가 도달 시 나에게 보내기)'
  }

  # 임장 동선의 실제 길(걷기 · 차)을 TMAP 에 묻는 기능(2026-12-16). 키가 없으면 그 기능만
  # 꺼지고 화면이 직선거리로 보여 준다. 키 값은 화면에 찍지 않는다.
  loadLocalSecrets @('TMAP_APP_KEY')
  if ($env:TMAP_APP_KEY) {
    Write-Host '  TMAP 길찾기 켜짐 (임장 동선 걷기 · 차)'
  }

  # 대중교통 길찾기(2026-12-17). 공공데이터포털 "서울특별시_대중교통환승경로 조회 서비스" 키다.
  # 포털 키는 계정 하나에 하나라 SEOUL_TRANSIT_SERVICE_KEY 를 따로 적지 않았으면 수집용 키를
  # 그대로 쓴다. 활용신청은 예비 키(APIS_SERVICE_KEY_2) 계정으로 했으므로(2026-12-17 확인,
  # 첫 키는 401) 그것을 먼저 쓰고, 없으면 APIS_SERVICE_KEY 를 쓴다. 키 값은 화면에 찍지 않는다.
  loadLocalSecrets @('SEOUL_TRANSIT_SERVICE_KEY', 'APIS_SERVICE_KEY_2', 'APIS_SERVICE_KEY')
  if (-not $env:SEOUL_TRANSIT_SERVICE_KEY -and $env:APIS_SERVICE_KEY_2) {
    $env:SEOUL_TRANSIT_SERVICE_KEY = $env:APIS_SERVICE_KEY_2
  }
  if (-not $env:SEOUL_TRANSIT_SERVICE_KEY -and $env:APIS_SERVICE_KEY) {
    $env:SEOUL_TRANSIT_SERVICE_KEY = $env:APIS_SERVICE_KEY
  }
  if ($env:SEOUL_TRANSIT_SERVICE_KEY) {
    Write-Host '  대중교통 길찾기 키 있음 (서울 환승경로, 수도권)'
  }
}

function loadOpenapiDbCredentials {
  # 공개 API 의 키·사용량 기능용 DB 계정. api 스키마 두 표에 SELECT·INSERT·UPDATE 권한만 있는
  # 전용 계정(openapi_svc)을 쓴다 — 개인/superuser 계정을 넣지 말 것.
  # 셋이 다 있을 때만 기능을 켠다. 하나라도 비면 키 API 만 503 이고 공개 조회는 정상이다.
  loadLocalSecrets @('OPENAPI_DB_URL', 'OPENAPI_DB_USERNAME', 'OPENAPI_DB_PASSWORD')
  if ($env:OPENAPI_DB_URL -and $env:OPENAPI_DB_USERNAME -and $env:OPENAPI_DB_PASSWORD) {
    $env:OPENAPI_API_KEY_ENABLED = 'true'
    Write-Host "  공개 API 키 기능 켜짐 (DB 계정: $($env:OPENAPI_DB_USERNAME))"
  } else {
    # 켜진 상태로 남아 있으면 접속 주소가 비어 기동이 실패하므로 명시적으로 끈다.
    $env:OPENAPI_API_KEY_ENABLED = 'false'
    Write-Host '  주의: 공개 API 키 기능은 꺼집니다(키 API 만 503, 공개 조회는 정상).'
    Write-Host '        .claude\settings.local.json 의 env 에 OPENAPI_DB_URL/USERNAME/PASSWORD 를 넣으세요.'
  }
}

function loadAdminCredentials {
  # 관리자 조회 서비스(sj-lab-admin)용 DB 접속(읽기 전용).
  # 관리자 판정은 QFieldCloud 조직 admin 역할(로그인 서버가 확인)이라 계정 목록을 넣지 않는다(2026-12-18).
  # DB 정보가 따로 없으면 운영과 같게 ESTATE_DB_* 또는 OPENAPI_DB_* 를 그대로 공유한다.
  loadLocalSecrets @('ADMIN_DB_URL', 'ADMIN_DB_USERNAME', 'ADMIN_DB_PASSWORD',
                     'ESTATE_DB_URL', 'ESTATE_DB_USERNAME', 'ESTATE_DB_PASSWORD',
                     'OPENAPI_DB_URL', 'OPENAPI_DB_USERNAME', 'OPENAPI_DB_PASSWORD')
  if (-not $env:ADMIN_DB_URL -and $env:ESTATE_DB_URL) {
    $env:ADMIN_DB_URL = $env:ESTATE_DB_URL
    $env:ADMIN_DB_USERNAME = $env:ESTATE_DB_USERNAME
    $env:ADMIN_DB_PASSWORD = $env:ESTATE_DB_PASSWORD
  } elseif (-not $env:ADMIN_DB_URL -and $env:OPENAPI_DB_URL) {
    $env:ADMIN_DB_URL = $env:OPENAPI_DB_URL
    $env:ADMIN_DB_USERNAME = $env:OPENAPI_DB_USERNAME
    $env:ADMIN_DB_PASSWORD = $env:OPENAPI_DB_PASSWORD
  }
  if ($env:ADMIN_DB_URL) {
    Write-Host "  관리자 DB 접속 적용 (읽기 전용, 계정: $($env:ADMIN_DB_USERNAME))"
  } else {
    Write-Host '  주의: 관리자 DB 접속 정보가 없어 서비스 상태판만 동작합니다.'
  }
  Write-Host '  관리자 판정: QFieldCloud 조직에서 admin 역할인 계정 (로그인할 때 확인)'
}

function startJava([string]$name, [string]$jar, [string]$jdkHome, [string[]]$extraArgs) {
  if (-not (Test-Path $jar)) { throw "jar 없음: $jar (-NoBuild 없이 다시 실행하세요)" }
  $log = Join-Path $stateDir "$name.log"
  $argList = @('-jar', $jar, '--spring.profiles.active=local') + $extraArgs
  $proc = Start-Process -FilePath (Join-Path $jdkHome 'bin\java.exe') -ArgumentList $argList -WorkingDirectory $stateDir `
    -RedirectStandardOutput $log -RedirectStandardError (Join-Path $stateDir "$name.err.log") -WindowStyle Hidden -PassThru
  savePid $name $proc.Id
  Write-Host "  기동: $name (pid $($proc.Id), 로그 .local-stack\$name.log)"
  return $proc
}

function startStack {
  $jdkHome = findJdk17
  $gatewayDir = Join-Path $workspaceRoot 'sj-lab-apigateway'
  $authserverDir = Join-Path $workspaceRoot 'sj-lab-authserver'
  $openapiDir = Join-Path $workspaceRoot 'sj-lab-openapi'
  $estateDir = Join-Path $workspaceRoot 'sj-lab-estate'
  $adminDir = Join-Path $workspaceRoot 'sj-lab-admin'
  $discoverySrc = Join-Path $workspaceRoot 'sj-lab-discoveryServer'
  $discoveryBuild = Join-Path $stateDir 'build\sj-lab-discoveryServer'

  $needEureka = -not (testPort 8761)
  $needGateway = -not (testPort 8100)
  $needFrontend = -not (testPort 4000)
  $needOpenapi = -not (testPort 8110)
  $needEstate = -not (testPort 8120)
  $needAdmin = -not (testPort 8130)
  $running = readPids
  $backendAlive = $running -and $running.'mapservice-rest' -and (Get-Process -Id $running.'mapservice-rest' -ErrorAction SilentlyContinue)
  $needBackend = -not $backendAlive
  # authserver 는 랜덤 포트라 포트로 판단할 수 없다 — 이 스크립트가 띄운 것이 살아 있거나,
  # 다른 방법(IntelliJ, java -jar)으로 이미 떠 있으면 건너뛴다.
  $authAlive = $running -and $running.'authserver' -and (Get-Process -Id $running.'authserver' -ErrorAction SilentlyContinue)
  $authExternal = [bool](Get-CimInstance Win32_Process -Filter "Name = 'java.exe'" -ErrorAction SilentlyContinue |
    Where-Object { $_.CommandLine -like '*sj-lab-authserver*' -or $_.CommandLine -like '*AuthServerApplication*' })
  $needAuthserver = -not $authAlive -and -not $authExternal

  if (-not $NoBuild) {
    Write-Host '[1/2] 빌드 (JDK 17)'
    if ($needEureka) {
      if (Test-Path $discoveryBuild) { Remove-Item -Recurse -Force $discoveryBuild }
      robocopy $discoverySrc $discoveryBuild /E /XD target .git .idea .claude /NFL /NDL /NJH /NJS /NP | Out-Null
      invokeMavenPackage $discoveryBuild $jdkHome
    }
    if ($needBackend) { invokeMavenPackage $backendRoot $jdkHome }
    if ($needAuthserver) { invokeMavenPackage $authserverDir $jdkHome }
    if ($needOpenapi) { invokeMavenPackage $openapiDir $jdkHome }
    if ($needEstate) { invokeMavenPackage $estateDir $jdkHome }
    if ($needAdmin -and (Test-Path $adminDir)) { invokeMavenPackage $adminDir $jdkHome }
    if ($needGateway) { invokeMavenPackage $gatewayDir $jdkHome }
  }

  Write-Host '[2/2] 기동'
  if ($needEureka) {
    startJava 'eureka' (Join-Path $discoveryBuild 'target\sj-lab-discoveryservice.jar') $jdkHome @() | Out-Null
    waitUntil { testPort 8761 } 120 'Eureka(8761)'
  } else { Write-Host '  건너뜀: 8761 이미 사용 중' }

  if ($needBackend) {
    loadQfieldCredentials   # 자식 프로세스가 환경변수를 물려받으므로 기동 직전에 채운다
    startJava 'mapservice-rest' (Join-Path $backendRoot 'target\sj-lab-mapservice-rest.jar') $jdkHome @() | Out-Null
    waitUntil { Select-String -Path (Join-Path $stateDir 'mapservice-rest.log') -Pattern 'Started MapServiceRestApplication' -Quiet } 180 'mapservice-rest'
  } else { Write-Host '  건너뜀: mapservice-rest 이미 실행 중' }

  if ($needAuthserver) {
    loadDemoCredentials
    startJava 'authserver' (Join-Path $authserverDir 'target\sj-lab-authserver.jar') $jdkHome @() | Out-Null
    waitUntil { Select-String -Path (Join-Path $stateDir 'authserver.log') -Pattern 'Started AuthServerApplication' -Quiet } 180 'sj-lab-authserver'
  } else { Write-Host '  건너뜀: sj-lab-authserver 이미 실행 중' }

  if ($needOpenapi) {
    loadOpenapiDbCredentials
    startJava 'openapi' (Join-Path $openapiDir 'target\sj-lab-openapi.jar') $jdkHome @('--server.port=8110') | Out-Null
    waitUntil { Select-String -Path (Join-Path $stateDir 'openapi.log') -Pattern 'Started SjLabOpenApiApplication' -Quiet } 180 'sj-lab-openapi(8110)'
  } else { Write-Host '  건너뜀: 8110 이미 사용 중' }

  if ($needEstate) {
    loadEstateDbCredentials
    startJava 'estate' (Join-Path $estateDir 'target\sj-lab-estate.jar') $jdkHome @('--server.port=8120') | Out-Null
    waitUntil { Select-String -Path (Join-Path $stateDir 'estate.log') -Pattern 'Started EstateApplication' -Quiet } 180 'sj-lab-estate(8120)'
  } else { Write-Host '  건너뜀: 8120 이미 사용 중' }

  if ($needAdmin -and (Test-Path $adminDir)) {
    loadAdminCredentials
    startJava 'admin' (Join-Path $adminDir 'target\sj-lab-admin.jar') $jdkHome @('--server.port=8130') | Out-Null
    waitUntil { Select-String -Path (Join-Path $stateDir 'admin.log') -Pattern 'Started AdminApplication' -Quiet } 180 'sj-lab-admin(8130)'
  } else { Write-Host '  건너뜀: 8130 이미 사용 중(또는 sj-lab-admin 없음)' }

  if ($needGateway) {
    startJava 'apigateway' (Join-Path $gatewayDir 'target\sj-lab-apigateway.jar') $jdkHome @() | Out-Null
    waitUntil { testPort 8100 } 180 'API Gateway(8100)'
  } else { Write-Host '  건너뜀: 8100 이미 사용 중' }

  if ($needFrontend) {
    # Node 로 띄운다 — python -m http.server 는 Range 요청을 지원하지 않아 동영상 위치 이동(seek)이 안 된다.
    $node = Get-Command node -ErrorAction SilentlyContinue
    if ($node) {
      $staticServer = Join-Path $PSScriptRoot 'static-server.js'
      $proc = Start-Process -FilePath $node.Source -ArgumentList $staticServer, $frontendRoot, '4000', '127.0.0.1' `
        -RedirectStandardOutput (Join-Path $stateDir 'frontend.log') -RedirectStandardError (Join-Path $stateDir 'frontend.err.log') -WindowStyle Hidden -PassThru
    } else {
      Write-Host '  주의: node 가 없어 python -m http.server 로 띄웁니다 — 동영상 위치 이동(seek)이 되지 않습니다.'
      $python = (Get-Command python -ErrorAction Stop).Source
      $proc = Start-Process -FilePath $python -ArgumentList '-m', 'http.server', '4000', '--bind', '127.0.0.1' -WorkingDirectory $frontendRoot `
        -RedirectStandardOutput (Join-Path $stateDir 'frontend.log') -RedirectStandardError (Join-Path $stateDir 'frontend.err.log') -WindowStyle Hidden -PassThru
    }
    savePid 'frontend' $proc.Id
    Write-Host "  기동: frontend (pid $($proc.Id))"
  } else { Write-Host '  건너뜀: 4000 이미 사용 중' }

  Write-Host '게이트웨이 라우팅 대기 (Eureka 레지스트리 갱신)...'
  try {
    waitUntil {
      try { (Invoke-WebRequest -UseBasicParsing -Uri 'http://localhost:8100/map/admin-area/sido' -TimeoutSec 10).StatusCode -eq 200 } catch { $false }
    } 120 '게이트웨이 → mapservice-rest 라우팅'
    waitUntil {
      try { (Invoke-WebRequest -UseBasicParsing -Uri 'http://localhost:8100/auth/login.html' -TimeoutSec 10).StatusCode -eq 200 } catch { $false }
    } 120 '게이트웨이 → sj-lab-authserver 라우팅(로그인 페이지)'
    Write-Host '준비 완료: http://localhost:4000 (로그인 페이지 http://localhost:8100/auth/login.html)'
  } catch { Write-Warning $_.Exception.Message }
  showStatus
}

function stopStack {
  $pids = readPids
  if (-not $pids) { Write-Host '이 스크립트가 띄운 프로세스가 없습니다.'; return }
  foreach ($p in $pids.PSObject.Properties) {
    $proc = Get-Process -Id $p.Value -ErrorAction SilentlyContinue
    if ($proc -and $proc.ProcessName -in @('java', 'python')) {
      Stop-Process -Id $p.Value -Force -Confirm:$false
      Write-Host "  종료: $($p.Name) (pid $($p.Value))"
    } else { Write-Host "  이미 종료됨: $($p.Name)" }
  }
  Remove-Item $pidFile -Force
}

function showStatus {
  $pids = readPids
  foreach ($name in 'eureka', 'mapservice-rest', 'authserver', 'openapi', 'estate', 'admin', 'apigateway', 'frontend') {
    $processId = if ($pids) { $pids.$name } else { $null }
    $alive = $processId -and (Get-Process -Id $processId -ErrorAction SilentlyContinue)
    $state = if ($alive) { "실행 중 (pid $processId)" } elseif ($processId) { '종료됨' } else { '이 스크립트로 띄우지 않음' }
    Write-Host ("  {0,-16} {1}" -f $name, $state)
  }
  Write-Host ("  포트 리슨: 8761={0} 8100={1} 8110={2} 8120={3} 8130={4} 4000={5}" -f (testPort 8761), (testPort 8100), (testPort 8110), (testPort 8120), (testPort 8130), (testPort 4000))
  if (testPort 8110) {
    try {
      $ks = Invoke-RestMethod -Uri 'http://localhost:8110/open-api/keys/status' -TimeoutSec 5
      Write-Host ("  공개 API 키 기능: {0}" -f $(if ($ks.ready) { '켜짐(발급·사용량 가능)' } else { '꺼짐(키 API 만 503)' }))
    } catch { Write-Host '  공개 API 키 기능: 조회 불가' }
  }
  try {
    $apps = Invoke-RestMethod -Uri 'http://localhost:8761/eureka/apps' -Headers @{ Accept = 'application/json' } -TimeoutSec 5
    $names = @($apps.applications.application) | ForEach-Object { "$($_.name)($(@($_.instance).Count))" }
    Write-Host "  Eureka 등록: $($names -join ', ')"
  } catch { Write-Host '  Eureka 조회 불가' }
}

switch ($action) {
  'start' { startStack }
  'stop' { stopStack }
  'status' { showStatus }
}
