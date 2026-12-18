<#
.SYNOPSIS
  오피스텔 단지 좌표 · 필지 테두리(지오코딩)를 나눠서 받는 드라이버.

.DESCRIPTION
  오피스텔 실거래 표(estate.offi_trade · estate.offi_rent)에서 고유 오피스텔 약 20,054개를
  estate.offi_complex 로 동기화한 뒤, VWorld 지오코더(좌표 + 19자리 PNU) → Kakao 로컬 폴백으로
  좌표를 채웁니다. 상태가 DB(estate.offi_complex.geocode_status)에 있어 끊겨도 다시 실행하면 이어집니다.

.EXAMPLE
  powershell -ExecutionPolicy Bypass -File scripts\estate-offi-geocode.ps1 -BaseUrl http://localhost:8140 -Sync
  powershell -ExecutionPolicy Bypass -File scripts\estate-offi-geocode.ps1 -BaseUrl http://localhost:8140 -BatchSize 200
  powershell -ExecutionPolicy Bypass -File scripts\estate-offi-geocode.ps1 -BaseUrl http://localhost:8140 -Boundary -BatchSize 200
  powershell -ExecutionPolicy Bypass -File scripts\estate-offi-geocode.ps1 -BaseUrl http://localhost:8140 -StatsOnly
#>
[CmdletBinding()]
param(
  [string]$BaseUrl = "http://localhost:8140",
  [int]$BatchSize = 200,
  [int]$Rounds = 0,
  [string]$SggCd,
  [int]$QuotaWaitSec = 1800,
  [switch]$Sync,
  [switch]$SyncOnly,
  [switch]$StatsOnly,
  [switch]$Boundary
)

$ErrorActionPreference = "Stop"
$logPath = Join-Path $PSScriptRoot "..\.local-stack\estate-offi-geocode.log"

function Write-Log([string]$message) {
  $line = "{0}  {1}" -f (Get-Date -Format "yyyy-MM-dd HH:mm:ss"), $message
  Write-Host $line
  for ($i = 0; $i -lt 5; $i++) {
    try { Add-Content -Path $logPath -Value $line -Encoding utf8 -ErrorAction Stop; break } catch { Start-Sleep -Milliseconds 200 }
  }
}

function Call-Scheduler([string]$path) {
  $url = $BaseUrl.TrimEnd("/") + $path
  if ($SggCd) {
    if ($url -like "*?*") { $url += "&sggCd=$SggCd" } else { $url += "?sggCd=$SggCd" }
  }
  return Invoke-RestMethod -Uri $url -TimeoutSec 600
}

function Show-Stats($stats) {
  if (-not $stats) { return }
  $line = "  전체 {0} · 좌표 있음 {1} · 대기 {2} · 실패 {3} · 건너뜀 {4}" -f `
    $stats.total, $stats.with_geom, $stats.pending, $stats.failed, $stats.skipped
  if ($null -ne $stats.with_pnu) { $line += " · PNU {0}" -f $stats.with_pnu }
  if ($null -ne $stats.with_boundary) { $line += " · 테두리 {0}" -f $stats.with_boundary }
  Write-Log $line
}

$logDir = Split-Path -Parent $logPath
if (-not (Test-Path $logDir)) { New-Item -ItemType Directory -Path $logDir -Force | Out-Null }

Write-Log "=== 오피스텔 단지 좌표 받기 시작 ==="
Write-Log ("  대상: {0}{1}" -f $BaseUrl, $(if ($SggCd) { " (시군구 $SggCd)" } else { " (전국)" }))

if ($StatsOnly) {
  $res = Call-Scheduler "/scheduler/estate/offi/complex/stats"
  Write-Log ("  키 설정됨: {0}" -f $res.configured)
  Show-Stats $res.stats
  exit 0
}

if ($Sync -or $SyncOnly) {
  Write-Log "오피스텔 거래 표에서 단지를 긁어 넣습니다(기존 좌표 유지)…"
  $stats = Call-Scheduler "/scheduler/estate/offi/complex/sync"
  Show-Stats $stats
  Write-Log "동기화 완료"
  if ($SyncOnly) { exit 0 }
}

if ($Boundary) {
  $round = 0
  $okTotal = 0
  $quotaWaits = 0
  while ($true) {
    if ($Rounds -gt 0 -and $round -ge $Rounds) { Write-Log "지정한 횟수($Rounds)를 마쳤습니다."; break }
    $round++
    $res = Call-Scheduler "/scheduler/estate/offi/complex/boundary?limit=$BatchSize"
    if (-not $res.configured) {
      Write-Log "중단: $($res.message)"
      exit 1
    }
    $okTotal += [int]$res.ok
    Write-Log ("[{0}회] 테두리 {1} · 못 받음 {2} (대상 {3})" -f $round, $res.ok, $res.missed, $res.picked)
    Show-Stats $res.stats
    if ($res.quotaExceeded) {
      $quotaWaits++
      Write-Log ("  한도에 걸렸습니다. {0}초 기다렸다가 다시 받습니다(대기 {1}회째)." -f $QuotaWaitSec, $quotaWaits)
      Start-Sleep -Seconds $QuotaWaitSec
      $round--
      continue
    }
    if ([int]$res.picked -eq 0) { Write-Log "더 받을 단지가 없습니다 — 끝났습니다."; break }
  }
  Write-Log ("=== 마침: 이번 실행에서 오피스텔 테두리 {0}개 확보 ===" -f $okTotal)
  exit 0
}

$round = 0
$okTotal = 0
$failTotal = 0
$quotaWaits = 0

while ($true) {
  if ($Rounds -gt 0 -and $round -ge $Rounds) {
    Write-Log "지정한 횟수($Rounds)를 마쳤습니다."
    break
  }
  $round++

  $res = Call-Scheduler "/scheduler/estate/offi/complex/geocode?limit=$BatchSize"
  if (-not $res.configured) {
    Write-Log "중단: $($res.message)"
    Write-Log "  scheduler 에 VWORLD_API_KEY / KAKAO_REST_API_KEY 를 넣고 다시 띄우세요."
    exit 1
  }

  $okTotal += [int]$res.ok
  $failTotal += [int]$res.failed
  Write-Log ("[{0}회] 받음 {1} (VWorld {2} · Kakao {3}) · 실패 {4} · 건너뜀 {5} (대상 {6})" -f `
    $round, $res.ok, $res.vworldOk, $res.kakaoOk, $res.failed, $res.skipped, $res.picked)
  Show-Stats $res.stats

  if ($res.quotaExceeded) {
    $quotaWaits++
    Write-Log ("  한도에 걸렸습니다. {0}초 기다렸다가 같은 자리에서 다시 받습니다(대기 {1}회째)." -f $QuotaWaitSec, $quotaWaits)
    Start-Sleep -Seconds $QuotaWaitSec
    $round--
    continue
  }

  if ([int]$res.picked -eq 0) {
    Write-Log "더 받을 단지가 없습니다 — 끝났습니다."
    break
  }
}

Write-Log ("=== 마침: 이번 실행에서 오피스텔 좌표 {0}개 확보 · 실패 {1} · 한도 대기 {2}회 ===" -f $okTotal, $failTotal, $quotaWaits)
$final = Call-Scheduler "/scheduler/estate/offi/complex/stats"
Show-Stats $final.stats
