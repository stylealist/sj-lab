# ============================================================================
# 연립·다세대(빌라: rh) · 단독·다가구(sh) 실거래 과거 데이터 백필
#
# -target 으로 대상을 고를 수 있다: all(기본), rh, sh, rhTrades, rhRents, shTrades, shRents
# 이번 달(또는 -startYm)부터 -chunkMonths 개월씩 과거로 내려가며 받고,
# 한 데이터셋이 -stopAfterEmptyMonths 개월 연속 0건이면 그 데이터셋은 멈춘다.
#
# 먼저 되어 있어야 하는 것
#   1) db/estate/estate_rh.sql, db/estate/estate_sh.sql 실행
#   2) sj-lab-scheduler 기동 (예: 포트 8140, --apis.request-delay-ms=50)
#
# 사용 예
#   powershell -ExecutionPolicy Bypass -File scripts\estate-villa-backfill.ps1 -target rh -chunkMonths 1
#   powershell -ExecutionPolicy Bypass -File scripts\estate-villa-backfill.ps1 -target sh -chunkMonths 1
#   powershell -ExecutionPolicy Bypass -File scripts\estate-villa-backfill.ps1 -target all -chunkMonths 1
# ============================================================================

param(
    [ValidateSet("all", "rh", "sh", "rhTrades", "rhRents", "shTrades", "shRents")]
    [string] $target = "all",
    [string] $baseUrl = "http://localhost:8140/scheduler",
    [int] $chunkMonths = 1,
    [int] $stopAfterEmptyMonths = 12,
    [int] $maxChunks = 0,
    [int] $sleepBetweenChunks = 2,
    [int] $timeoutSec = 7200,
    [int] $throttleWaitSec = 1200,
    [int] $throttleMaxWaits = 72,
    [string] $startYm = "",
    [switch] $dryRun,
    [switch] $reset
)

$ErrorActionPreference = "Stop"

$datasets = switch ($target) {
    "all"      { @("rhTrades", "rhRents", "shTrades", "shRents") }
    "rh"       { @("rhTrades", "rhRents") }
    "sh"       { @("shTrades", "shRents") }
    default    { @($target) }
}

$labels = @{
    rhTrades = "연립·다세대 매매"
    rhRents  = "연립·다세대 전월세"
    shTrades = "단독·다가구 매매"
    shRents  = "단독·다가구 전월세"
}

$repoRoot  = Split-Path -Parent $PSScriptRoot
$stateDir  = Join-Path $repoRoot ".local-stack"
$statePath = Join-Path $stateDir ("estate-villa-backfill-{0}.json" -f $target)
$logPath   = Join-Path $stateDir ("estate-villa-backfill-{0}.log" -f $target)

if (-not (Test-Path $stateDir)) { New-Item -ItemType Directory -Force $stateDir | Out-Null }

function Write-Log([string] $message) {
    $line = "{0}  {1}" -f (Get-Date -Format "yyyy-MM-dd HH:mm:ss"), $message
    Write-Host $line
    for ($attempt = 1; $attempt -le 5; $attempt++) {
        try {
            Add-Content -Path $logPath -Value $line -Encoding utf8 -ErrorAction Stop
            return
        } catch {
            Start-Sleep -Milliseconds (100 * $attempt)
        }
    }
}

if ($reset -and (Test-Path $statePath)) {
    Remove-Item $statePath -Force
    Write-Log ("[{0}] 백필 진행 상황을 지웠습니다. 처음부터 다시 시작합니다." -f $target)
}

if (Test-Path $statePath) {
    $state = Get-Content $statePath -Raw | ConvertFrom-Json
    Write-Log ("[{0}] 이어서 진행합니다. 다음 구간 끝 = {1}" -f $target, $state.cursor)
} else {
    $initialCursor = if ($startYm -match '^\d{6}$') { $startYm } else { Get-Date -Format "yyyyMM" }
    $dsState = [ordered]@{}
    foreach ($ds in $datasets) {
        $dsState[$ds] = [pscustomobject]@{
            empty    = 0
            done     = $false
            inserted = 0
        }
    }
    $state = [pscustomobject]@{
        target   = $target
        cursor   = $initialCursor
        datasets = [pscustomobject]$dsState
        chunks   = @()
    }
    Write-Log ("[{0}] 처음부터 진행합니다. 시작 구간 끝 = {1}" -f $target, $state.cursor)
}

function Save-State {
    $state | ConvertTo-Json -Depth 6 | Out-File -FilePath $statePath -Encoding utf8
}

function Add-Months([string] $yyyyMM, [int] $delta) {
    $y = [int] $yyyyMM.Substring(0, 4)
    $m = [int] $yyyyMM.Substring(4, 2)
    $d = (Get-Date -Year $y -Month $m -Day 1).AddMonths($delta)
    return $d.ToString("yyyyMM")
}

if (-not $dryRun) {
    try {
        Invoke-WebRequest -Uri "$baseUrl/hello-world" -UseBasicParsing -TimeoutSec 10 | Out-Null
        Write-Log "scheduler 응답 확인: $baseUrl"
    } catch {
        Write-Log "scheduler 에 닿지 못했습니다: $baseUrl"
        exit 1
    }
}

function Invoke-Chunk([string] $dataset, [string] $from, [string] $to) {
    $url = "{0}/apis/housing/{1}?from={2}&to={3}" -f $baseUrl, $dataset, $from, $to
    try {
        $r = Invoke-RestMethod -Uri $url -Method Get -TimeoutSec $timeoutSec
        $inserted = if ($null -ne $r.inserted) { [int] $r.inserted } else { 0 }
        $skipped  = if ($null -ne $r.skipped)  { [int] $r.skipped }  else { 0 }
        return [pscustomobject]@{ inserted = $inserted; skipped = $skipped; failed = $false }
    } catch {
        Write-Log ("  [{0}] 호출 실패: {1}" -f $dataset, $_.Exception.Message)
        return [pscustomobject]@{ inserted = 0; skipped = 0; failed = $true }
    }
}

$throttleWaits = 0
$chunkIndex = 0
while ($true) {
    $allDone = $true
    foreach ($ds in $datasets) {
        if (-not $state.datasets.$ds.done) { $allDone = $false; break }
    }
    if ($allDone) {
        Write-Log ("[{0}] 모든 대상이 멈춤 조건에 도달했습니다. 종료합니다." -f $target)
        break
    }
    if ($maxChunks -gt 0 -and $chunkIndex -ge $maxChunks) {
        Write-Log ("이번 실행 상한({0}구간)에 도달했습니다. 다시 실행하면 이어서 갑니다." -f $maxChunks)
        break
    }

    $to   = [string] $state.cursor
    if ([int] $to -lt 200601) {
        Write-Log "2006-01 이전까지 내려왔습니다. 안전장치로 종료합니다."
        break
    }
    $from = Add-Months $to (-1 * ($chunkMonths - 1))
    if ([int] $from -lt 200601) {
        $from = "200601"
    }

    $chunkIndex++
    Write-Log ("구간 {0}: {1} ~ {2}" -f $chunkIndex, $from, $to)

    if ($dryRun) {
        $state.cursor = Add-Months $from -1
        continue
    }

    $results = @{}
    $skipped = 0
    $anyFailed = $false

    foreach ($ds in $datasets) {
        if (-not $state.datasets.$ds.done) {
            $res = Invoke-Chunk $ds $from $to
            $results[$ds] = $res
            $skipped += $res.skipped
            if ($res.failed) { $anyFailed = $true }
        }
    }

    if ($skipped -ge 20) {
        $throttleWaits++
        Write-Log ("  호출 한도로 {0}건을 받지 못했습니다. 이 구간({1}~{2})은 {3}초 뒤 다시 받습니다. (대기 {4}/{5})" -f `
            $skipped, $from, $to, $throttleWaitSec, $throttleWaits, $throttleMaxWaits)
        if ($throttleWaits -ge $throttleMaxWaits) {
            Write-Log "한도 대기 횟수를 넘겼습니다. 여기서 멈춥니다."
            break
        }
        $chunkIndex--
        Start-Sleep -Seconds $throttleWaitSec
        continue
    } elseif ($skipped -gt 0) {
        Write-Log ("  일시 오류로 소수({0}건) 건너뜀 — 구간 전체 재시도 대신 커서를 진행합니다." -f $skipped)
    }
    $throttleWaits = 0

    if ($anyFailed) {
        Write-Log "  호출 실패가 발생해 커서를 전진시키지 않고 종료합니다(표 미생성 또는 연결 오류 확인 필요)."
        break
    }

    foreach ($ds in $datasets) {
        if ($results.ContainsKey($ds)) {
            $n = $results[$ds].inserted
            $st = $state.datasets.$ds
            Write-Log ("  {0}: 새로 {1}건" -f $labels[$ds], $n)
            $st.inserted += $n
            if ($n -eq 0) {
                $st.empty += $chunkMonths
                if ($st.empty -ge $stopAfterEmptyMonths) {
                    $st.done = $true
                    Write-Log ("  {0}: {1}개월 연속 0건 — 멈춤" -f $labels[$ds], $st.empty)
                }
            } else {
                $st.empty = 0
            }
        }
    }

    $state.chunks += ("{0}~{1}" -f $from, $to)
    $state.cursor = Add-Months $from -1
    Save-State

    if ($sleepBetweenChunks -gt 0) { Start-Sleep -Seconds $sleepBetweenChunks }
}

if ($dryRun) {
    Write-Log "dry-run 이므로 진행 상황을 저장하지 않았습니다."
    return
}

Save-State
$summary = ($datasets | ForEach-Object { "{0} {1}건" -f $labels[$_], $state.datasets.$_.inserted }) -join ", "
Write-Log ("누적 — {0} / 처리 구간 {1}개" -f $summary, $state.chunks.Count)
Write-Log ("진행 상황: {0}" -f $statePath)
