<#
.SYNOPSIS
  연립·다세대(빌라) 단지 좌표 · 필지 테두리(지오코딩 · 연속지적도)를 병렬로 나눠 받는 드라이버.

.DESCRIPTION
  연립·다세대 실거래 표(estate.rh_trade · estate.rh_rent)에서 고유 단지 약 266,854개를
  estate.rh_complex 로 동기화한 뒤,
  1) VWorld 지번 지오코더(좌표 + 19자리 PNU) → Kakao 로컬 폴백으로 좌표 채우기 (동일 지번 자동 공유)
  2) VWorld 연속지적도(LP_PA_CBND_BUBUN)로 필지 테두리 채우기 (동일 PNU 자동 공유)
  상태가 DB(estate.rh_complex)에 저장되어 끊겨도 다시 실행하면 미처리 건부터 이어집니다.

.EXAMPLE
  powershell -ExecutionPolicy Bypass -File scripts\estate-rh-geocode.ps1 -Sync -All -BatchSize 500 -Concurrency 6
  powershell -ExecutionPolicy Bypass -File scripts\estate-rh-geocode.ps1 -BatchSize 500 -Concurrency 6
  powershell -ExecutionPolicy Bypass -File scripts\estate-rh-geocode.ps1 -Boundary -BatchSize 500 -Concurrency 6
  powershell -ExecutionPolicy Bypass -File scripts\estate-rh-geocode.ps1 -StatsOnly
#>
[CmdletBinding()]
param(
  [string]$BaseUrl = "http://localhost:8140",
  [int]$BatchSize = 500,
  [int]$Concurrency = 6,
  [int]$BoundaryBatchSize = 200,
  [int]$BoundaryConcurrency = 1,
  [string]$Provider = "kakao",
  [int]$Rounds = 0,
  [string]$SggCd,
  [int]$QuotaWaitSec = 600,
  [switch]$Sync,
  [switch]$SyncOnly,
  [switch]$StatsOnly,
  [switch]$Boundary,
  [switch]$All
)

$ErrorActionPreference = "Stop"
$logPath = Join-Path $PSScriptRoot "..\.local-stack\estate-rh-geocode.log"

function Write-Log([string]$message) {
  $line = "{0}  {1}" -f (Get-Date -Format "yyyy-MM-dd HH:mm:ss"), $message
  Write-Host $line
  for ($i = 0; $i -lt 5; $i++) {
    try { Add-Content -Path $logPath -Value $line -Encoding utf8 -ErrorAction Stop; break } catch { Start-Sleep -Milliseconds 200 }
  }
}

function Call-Scheduler([string]$path, [int]$timeoutSec = 600) {
  $url = $BaseUrl.TrimEnd("/") + $path
  if ($SggCd) {
    if ($url -like "*?*") { $url += "&sggCd=$SggCd" } else { $url += "?sggCd=$SggCd" }
  }
  return Invoke-RestMethod -Uri $url -TimeoutSec $timeoutSec
}

function Show-Stats($stats) {
  if (-not $stats) { return }
  $line = "  전체 {0:N0} · 좌표 {1:N0} · 대기 {2:N0} · 실패 {3:N0} · 건너뜀 {4:N0}" -f `
    [long]$stats.total, [long]$stats.with_geom, [long]$stats.pending, [long]$stats.failed, [long]$stats.skipped
  if ($null -ne $stats.with_pnu) { $line += " · PNU {0:N0}" -f [long]$stats.with_pnu }
  if ($null -ne $stats.with_boundary) { $line += " · 테두리 {0:N0}" -f [long]$stats.with_boundary }
  Write-Log $line
}

function Run-Geocode {
  $round = 0
  $okTotal = 0
  $failTotal = 0
  $quotaWaits = 0
  $sw = [System.Diagnostics.Stopwatch]::StartNew()

  while ($true) {
    if ($Rounds -gt 0 -and $round -ge $Rounds) {
      Write-Log "지정한 횟수($Rounds)를 마쳤습니다."
      break
    }
    $round++
    $res = Call-Scheduler "/scheduler/estate/rh/complex/geocode?limit=$BatchSize&concurrency=$Concurrency&provider=$Provider"
    if (-not $res.configured) {
      Write-Log "중단: $($res.message)"
      exit 1
    }
    $okTotal += [int]$res.ok
    $failTotal += [int]$res.failed
    $rate = if ($sw.Elapsed.TotalSeconds -gt 0) { [math]::Round(($okTotal + $failTotal) / $sw.Elapsed.TotalSeconds, 1) } else { 0 }
    Write-Log ("[{0}회] 좌표 +{1} (VWorld {2} / Kakao {3} / 공유 {4}) · 실패 {5} · 건너뜀 {6} (대상 {7}, 평균 {8}/s)" -f `
      $round, $res.ok, $res.vworldOk, $res.kakaoOk, $res.sharedOk, $res.failed, $res.skipped, $res.picked, $rate)
    Show-Stats $res.stats

    if ($res.quotaExceeded) {
      $quotaWaits++
      Write-Log ("  한도에 걸렸습니다. {0}초 기다렸다가 다시 받습니다(대기 {1}회째)." -f $QuotaWaitSec, $quotaWaits)
      Start-Sleep -Seconds $QuotaWaitSec
      $round--
      continue
    }
    if ([int]$res.picked -eq 0) {
      Write-Log "더 받을 좌표 대상이 없습니다 — 좌표 수집 완료!"
      break
    }
  }
  Write-Log ("=== 좌표 단계 마침: 이번 실행에서 {0:N0}건 확보 (실패 {1:N0}) ===" -f $okTotal, $failTotal)
}

function Run-Boundary {
  $round = 0
  $okTotal = 0
  $missTotal = 0
  $quotaWaits = 0
  $sw = [System.Diagnostics.Stopwatch]::StartNew()

  # 1) 법정동 10자리 대량 수집 (size=1000, PNU 5개 이상 법정동 — HTTP 호출 30~100배 절감)
  Write-Log "필지 테두리 1차(법정동 대량 수집, pnu:like, size=1000) 시작…"
  while ($true) {
    if ($Rounds -gt 0 -and $round -ge $Rounds) {
      Write-Log "지정한 횟수($Rounds)를 마쳤습니다."
      return
    }
    $round++
    $res = Call-Scheduler "/scheduler/estate/rh/complex/boundary/bulk?limit=10&minPnus=5" 900
    if (-not $res.configured) {
      Write-Log "중단: $($res.message)"
      exit 1
    }
    $okTotal += [int]$res.ok
    $missTotal += [int]$res.missed
    $rate = if ($sw.Elapsed.TotalSeconds -gt 0) { [math]::Round(($okTotal + $missTotal) / $sw.Elapsed.TotalSeconds, 1) } else { 0 }
    Write-Log ("[벌크 {0}회] 동 {1}개 · API {2}회 · 테두리 +{3} · 미확보 {4} (평균 {5}/s)" -f `
      $round, $res.dongsProcessed, $res.apiCalls, $res.ok, $res.missed, $rate)
    Show-Stats $res.stats

    if ($res.quotaExceeded) {
      $quotaWaits++
      Write-Log ("  한도/통신 차단에 걸렸습니다. {0}초 기다렸다가 다시 받습니다(대기 {1}회째)." -f $QuotaWaitSec, $quotaWaits)
      Start-Sleep -Seconds $QuotaWaitSec
      $round--
      continue
    }
    if ([int]$res.picked -eq 0) {
      Write-Log "법정동 대량 수집 대상 완료 → 소규모 동 단건 수집으로 전환합니다."
      break
    }
  }

  # 2) 소규모 동(PNU 1~4개) 및 PNU 미확보 건 단건 마무리
  $round2 = 0
  while ($true) {
    if ($Rounds -gt 0 -and ($round + $round2) -ge $Rounds) {
      Write-Log "지정한 횟수($Rounds)를 마쳤습니다."
      break
    }
    $round2++
    $res = Call-Scheduler "/scheduler/estate/rh/complex/boundary?limit=$BoundaryBatchSize&concurrency=$BoundaryConcurrency"
    if (-not $res.configured) {
      Write-Log "중단: $($res.message)"
      exit 1
    }
    $okTotal += [int]$res.ok
    $missTotal += [int]$res.missed
    $rate = if ($sw.Elapsed.TotalSeconds -gt 0) { [math]::Round(($okTotal + $missTotal) / $sw.Elapsed.TotalSeconds, 1) } else { 0 }
    Write-Log ("[단건 {0}회] 테두리 +{1} (직접 {2} / PNU공유 {3}) · 못 받음 {4} (대상 {5}, 평균 {6}/s)" -f `
      $round2, $res.ok, $res.apiOk, $res.sharedOk, $res.missed, $res.picked, $rate)
    Show-Stats $res.stats

    if ($res.quotaExceeded) {
      $quotaWaits++
      Write-Log ("  한도에 걸렸습니다. {0}초 기다렸다가 다시 받습니다(대기 {1}회째)." -f $QuotaWaitSec, $quotaWaits)
      Start-Sleep -Seconds $QuotaWaitSec
      $round2--
      continue
    }
    if ([int]$res.picked -eq 0) {
      Write-Log "더 받을 테두리 대상이 없습니다 — 테두리 수집 완료!"
      break
    }
  }
  Write-Log ("=== 테두리 단계 마침: 이번 실행에서 {0:N0}건 확보 (미확보 {1:N0}) ===" -f $okTotal, $missTotal)
}

$logDir = Split-Path -Parent $logPath
if (-not (Test-Path $logDir)) { New-Item -ItemType Directory -Path $logDir -Force | Out-Null }

Write-Log "=== 연립·다세대(빌라) 단지 좌표·테두리 수집 시작 ==="
Write-Log ("  대상: {0}{1} · batch={2} · concurrency={3}" -f `
  $BaseUrl, $(if ($SggCd) { " (시군구 $SggCd)" } else { " (전국)" }), $BatchSize, $Concurrency)

if ($StatsOnly) {
  $res = Call-Scheduler "/scheduler/estate/rh/complex/stats"
  Write-Log ("  키 설정됨: {0}" -f $res.configured)
  Show-Stats $res.stats
  exit 0
}

if ($Sync -or $SyncOnly) {
  Write-Log "연립·다세대 거래 표(569만 건)에서 고유 단지를 동기화합니다(기존 좌표 유지)…"
  $stats = Call-Scheduler "/scheduler/estate/rh/complex/sync" 1200
  Show-Stats $stats
  Write-Log "동기화 완료"
  if ($SyncOnly) { exit 0 }
}

if ($All) {
  Run-Geocode
  Run-Boundary
  Write-Log "=== 전체 완료 (좌표 + 테두리) ==="
  exit 0
}

if ($Boundary) {
  Run-Boundary
  exit 0
}

Run-Geocode
