# ============================================================================
# 오피스텔 실거래(매매·전월세) 과거 데이터 백필
#
# 이번 달(또는 -startYm)부터 -chunkMonths 개월씩 과거로 내려가며 받고,
# 한 데이터셋이 -stopAfterEmptyMonths 개월 연속 0건이면 그 데이터셋은 멈춘다.
#
# 먼저 되어 있어야 하는 것
#   1) db/estate/estate_offi.sql 실행 (표·유니크 인덱스·조회 권한)
#   2) sj-lab-scheduler 기동 (예: 포트 8140, --apis.request-delay-ms=50)
#
# 사용 예
#   powershell -ExecutionPolicy Bypass -File scripts\estate-offi-backfill.ps1 -chunkMonths 1 -baseUrl http://localhost:8140/scheduler
#   powershell -ExecutionPolicy Bypass -File scripts\estate-offi-backfill.ps1 -maxChunks 3 -dryRun
#   powershell -ExecutionPolicy Bypass -File scripts\estate-offi-backfill.ps1 -reset
# ============================================================================

param(
    [string] $baseUrl = "http://localhost:8140/scheduler",
    [int] $chunkMonths = 1,
    [int] $stopAfterEmptyMonths = 12,
    [int] $maxChunks = 0,
    [int] $sleepBetweenChunks = 3,
    [int] $timeoutSec = 7200,
    [int] $throttleWaitSec = 1200,
    [int] $throttleMaxWaits = 72,
    [string] $startYm = "",
    [switch] $dryRun,
    [switch] $reset
)

$ErrorActionPreference = "Stop"

$repoRoot  = Split-Path -Parent $PSScriptRoot
$stateDir  = Join-Path $repoRoot ".local-stack"
$statePath = Join-Path $stateDir "estate-offi-backfill.json"
$logPath   = Join-Path $stateDir "estate-offi-backfill.log"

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
    Write-Log "오피스텔 백필 진행 상황을 지웠습니다. 처음부터 다시 시작합니다."
}

if (Test-Path $statePath) {
    $state = Get-Content $statePath -Raw | ConvertFrom-Json
    Write-Log ("이어서 진행합니다. 다음 구간 끝 = {0}" -f $state.cursor)
} else {
    $initialCursor = if ($startYm -match '^\d{6}$') { $startYm } else { Get-Date -Format "yyyyMM" }
    $state = [pscustomobject]@{
        cursor          = $initialCursor
        emptyTrades     = 0
        emptyRents      = 0
        doneTrades      = $false
        doneRents       = $false
        insertedTrades  = 0
        insertedRents   = 0
        chunks          = @()
    }
    Write-Log ("처음부터 진행합니다. 시작 구간 끝 = {0}" -f $state.cursor)
}

function Save-State {
    $state | ConvertTo-Json -Depth 5 | Out-File -FilePath $statePath -Encoding utf8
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
    if ($state.doneTrades -and $state.doneRents) {
        Write-Log "오피스텔 매매·전월세 모두 멈춤 조건에 도달했습니다. 종료합니다."
        break
    }
    if ($maxChunks -gt 0 -and $chunkIndex -ge $maxChunks) {
        Write-Log ("이번 실행 상한({0}구간)에 도달했습니다. 다시 실행하면 이어서 갑니다." -f $maxChunks)
        break
    }

    $to   = [string] $state.cursor
    $from = Add-Months $to (-1 * ($chunkMonths - 1))

    if ([int] $from -lt 200601) {
        Write-Log "2006-01 이전까지 내려왔습니다. 안전장치로 종료합니다."
        break
    }

    $chunkIndex++
    Write-Log ("구간 {0}: {1} ~ {2}" -f $chunkIndex, $from, $to)

    if ($dryRun) {
        $state.cursor = Add-Months $from -1
        continue
    }

    $tradeResult = if (-not $state.doneTrades) { Invoke-Chunk "offiTrades" $from $to } else { $null }
    $rentResult  = if (-not $state.doneRents)  { Invoke-Chunk "offiRents"  $from $to } else { $null }

    $skipped = 0
    if ($tradeResult) { $skipped += $tradeResult.skipped }
    if ($rentResult)  { $skipped += $rentResult.skipped }

    if ($skipped -gt 0) {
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
    }
    $throttleWaits = 0

    $anyFailed = ($tradeResult -and $tradeResult.failed) -or ($rentResult -and $rentResult.failed)
    if ($anyFailed) {
        Write-Log "  호출 실패가 발생해 커서를 전진시키지 않고 종료합니다(표 미생성 또는 연결 오류 확인 필요)."
        break
    }

    if ($tradeResult) {
        $n = $tradeResult.inserted
        Write-Log ("  오피스텔 매매: 새로 {0}건" -f $n)
        $state.insertedTrades += $n
        if ($n -eq 0) {
            $state.emptyTrades += $chunkMonths
            if ($state.emptyTrades -ge $stopAfterEmptyMonths) {
                $state.doneTrades = $true
                Write-Log ("  오피스텔 매매: {0}개월 연속 0건 — 멈춤" -f $state.emptyTrades)
            }
        } else {
            $state.emptyTrades = 0
        }
    }

    if ($rentResult) {
        $n = $rentResult.inserted
        Write-Log ("  오피스텔 전월세: 새로 {0}건" -f $n)
        $state.insertedRents += $n
        if ($n -eq 0) {
            $state.emptyRents += $chunkMonths
            if ($state.emptyRents -ge $stopAfterEmptyMonths) {
                $state.doneRents = $true
                Write-Log ("  오피스텔 전월세: {0}개월 연속 0건 — 멈춤" -f $state.emptyRents)
            }
        } else {
            $state.emptyRents = 0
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
Write-Log ("누적 — 오피스텔 매매 {0}건, 전월세 {1}건 / 처리 구간 {2}개" -f `
    $state.insertedTrades, $state.insertedRents, $state.chunks.Count)
Write-Log ("진행 상황: {0}" -f $statePath)
