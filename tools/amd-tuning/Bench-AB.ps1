# Unattended performance A/B (release or diag build) in the isolated state.
#
# Launches with the launcher's VICTORY_* settings plus -Set overrides, presses
# Enter through the menus, waits -SettleSeconds after the world's first frame,
# then measures -MeasureSeconds from the frame trace (VICTORY_FRAME_TRACE) and
# closes the game. The player stands still: a light, repeatable scene, not the
# city. Writes bench.json into the run folder:
#   AvgFps (frames / time), OnePctLowFps (mean of the slowest 1% of frames),
#   P99Ms, WorstMs, Over50ms, LocalVramGB/NonlocalGB/FreeRamGB at the end.
#
#   .\Bench-AB.ps1 -Tag native
#   .\Bench-AB.ps1 -Tag rs075 -Set @{ VICTORY_RENDER_SCALE = '0.75' }
param(
    [string]$Exe = (Join-Path $PSScriptRoot '..\..\..\stability-build\release\victory.exe'),
    [string]$StateDir = (Join-Path $PSScriptRoot '..\..\..\stability-state'),
    [string]$GameRoot = 'C:\Games\victory',
    [string]$Tag = 'bench',
    [hashtable]$Set = @{},
    [int]$SettleSeconds = 45,
    [int]$MeasureSeconds = 60,
    [int]$TimeoutSeconds = 400,
    [string]$Keys = '25:Enter,29:Enter,33:Enter,37:Enter,41:Enter,45:Enter,49:Enter,53:Enter,57:Enter'
)
$ErrorActionPreference = 'Stop'
$Exe = (Resolve-Path -LiteralPath $Exe).Path
$StateDir = (Resolve-Path -LiteralPath $StateDir).Path
if (Get-Process -Name victory -ErrorAction SilentlyContinue) { throw 'Close the existing VIctory session first.' }
$launcher = Join-Path $GameRoot 'Play-cool_fox-AMD.cmd'
$game = Join-Path $GameRoot 'game\game_scarlett_master.exe'
$runDir = Join-Path $StateDir ('runs\bench-{0}-{1}' -f ($Tag -replace '[^a-zA-Z0-9_.-]','_'), (Get-Date -Format 'yyyyMMdd-HHmmss'))
New-Item -ItemType Directory -Path $runDir -Force | Out-Null
$trace = Join-Path $runDir 'frames.csv'
$saved = @{}
Get-ChildItem Env:VICTORY_* | ForEach-Object { $saved[$_.Name] = $_.Value; Remove-Item "Env:$($_.Name)" }
$vp = $null
try {
    foreach ($line in Get-Content -LiteralPath $launcher) {
        if ($line -match '^set (VICTORY_[A-Z0-9_]+)=(.*)$') { Set-Item "Env:$($Matches[1])" $Matches[2] }
    }
    $env:VICTORY_CONFIG = Join-Path $StateDir 'victory.toml'
    $env:VICTORY_CACHE_DIR = Join-Path $StateDir 'cache'
    $env:VICTORY_DATA_DIR = Join-Path $StateDir 'data'
    $env:VICTORY_LOG = 'info'
    $env:VICTORY_FRAME_TRACE = $trace
    $env:VICTORY_OUTPUT = '2560x1440'
    $env:VICTORY_RENDER_SCALE = '1.0'
    $env:VICTORY_JOIN_EXEC = '0'
    $env:VICTORY_KEYS = $Keys
    foreach ($k in $Set.Keys) {
        if ($null -eq $Set[$k] -or $Set[$k] -eq '') { Remove-Item "Env:$k" -ErrorAction SilentlyContinue } else { Set-Item "Env:$k" ([string]$Set[$k]) }
    }
    Get-ChildItem Env:VICTORY_* | Sort-Object Name | Select-Object Name,Value | ConvertTo-Json | Set-Content (Join-Path $runDir 'settings.json')
    $vp = Start-Process -FilePath $Exe -ArgumentList @('run', ('"{0}"' -f $game), '--console', 'series-x', '--execute') `
        -WorkingDirectory $StateDir -WindowStyle Normal -PassThru `
        -RedirectStandardOutput (Join-Path $runDir 'stdout.log') -RedirectStandardError (Join-Path $runDir 'stderr.log')
    Write-Output "PID $($vp.Id) -> $runDir"
    $clock = [Diagnostics.Stopwatch]::StartNew()
    $worldAt = $null
    while (-not $vp.HasExited -and $clock.Elapsed.TotalSeconds -lt $TimeoutSeconds) {
        Start-Sleep -Seconds 1
        if ($null -eq $worldAt) {
            # The first second with 1500+ draws a frame in the trace.
            if (Test-Path $trace) {
                $rows = Import-Csv $trace -ErrorAction SilentlyContinue | Where-Object { [int]$_.draws -ge 1500 } | Select-Object -First 1
                if ($rows) { $worldAt = [double]$rows.elapsed_us / 1e6 }
            }
        } else {
            $last = Get-Content $trace -Tail 1
            $now = [double]($last.Split(',')[0]) / 1e6
            if ($now -ge $worldAt + $SettleSeconds + $MeasureSeconds) { break }
        }
    }
    $result = [ordered]@{ Tag = $Tag; Set = $Set; WorldAtS = $worldAt }
    if ($null -ne $worldAt) {
        $from = ($worldAt + $SettleSeconds) * 1e6; $to = $from + $MeasureSeconds * 1e6
        $rows = @(Import-Csv $trace | Where-Object { $e = [double]$_.elapsed_us; $e -ge $from -and $e -lt $to })
        if ($rows.Count -gt 10) {
            $ms = @($rows | ForEach-Object { [double]$_.frame_us / 1000 } | Sort-Object)
            $sum = ($ms | Measure-Object -Sum).Sum
            $n1 = [math]::Max(1, [int][math]::Ceiling($ms.Count * 0.01))
            $slow = $ms[($ms.Count - $n1)..($ms.Count - 1)]
            $result.Frames = $ms.Count
            $result.AvgFps = [math]::Round($ms.Count * 1000 / $sum, 2)
            $result.OnePctLowFps = [math]::Round(1000 / (($slow | Measure-Object -Average).Average), 2)
            $result.P99Ms = [math]::Round($ms[[int]($ms.Count * 0.99) - 1], 1)
            $result.WorstMs = [math]::Round($ms[-1], 1)
            $result.Over50ms = @($ms | Where-Object { $_ -gt 50 }).Count
            $result.DrawsAvg = [math]::Round(($rows | ForEach-Object { [double]$_.draws } | Measure-Object -Average).Average)
            $end = $rows[-1]
            $result.LocalVramGB = [math]::Round([double]$end.local_used_bytes / 1GB, 2)
            $result.NonlocalGB = [math]::Round([double]$end.nonlocal_used_bytes / 1GB, 2)
            $result.FreeRamGB = [math]::Round([double]$end.physical_free_bytes / 1GB, 2)
        }
    }
    $result | ConvertTo-Json -Depth 4 | Tee-Object -FilePath (Join-Path $runDir 'bench.json')
} finally {
    if ($vp -and -not $vp.HasExited) { Stop-Process -Id $vp.Id -Force -ErrorAction SilentlyContinue; $vp.WaitForExit(15000) | Out-Null }
    Get-ChildItem Env:VICTORY_* | ForEach-Object { Remove-Item "Env:$($_.Name)" }
    foreach ($key in $saved.Keys) { Set-Item "Env:$key" $saved[$key] }
}
