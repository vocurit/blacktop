# Unattended flicker / lighting A/B for the isolated candidate (diag build).
#
# Launches the candidate with the launcher's VICTORY_* settings plus -Set
# overrides, presses Enter through the menus (VICTORY_KEYS) and lets the
# emulator itself save -Count consecutive presented frames, -From frames after
# the world's first (VICTORY_CAPTURE_RUN; half size PNGs, independent of which
# window is in front). Then it closes the game (isolated test state only) and
# writes into the run folder:
#   sheet.png    every 4th captured frame
#   flicker.png  amplified mean difference between consecutive frames
#   flicker.json mean absolute luma change between consecutive frames in the
#                upper 45% of the picture (trees/poles/sky; the standing player
#                excluded), mean luma, and the title's fps/draws meanwhile.
#
#   .\Flicker-AB.ps1 -Tag new
#   .\Flicker-AB.ps1 -Tag old -Set @{ VICTORY_AMBIENT_STABLE = '0' }
#   .\Flicker-AB.ps1 -Tag noamb -Set @{ VICTORY_AMBIENT = '0' }
param(
    [string]$Exe = (Join-Path $PSScriptRoot '..\..\..\stability-build\diag\victory.exe'),
    [string]$StateDir = (Join-Path $PSScriptRoot '..\..\..\stability-state'),
    [string]$GameRoot = 'C:\Games\victory',
    [string]$Tag = 'ab',
    [hashtable]$Set = @{},
    [int]$From = 1800,
    [int]$Count = 48,
    [int]$TimeoutSeconds = 300,
    [string]$Keys = '25:Enter,29:Enter,33:Enter,37:Enter,41:Enter,45:Enter,49:Enter,53:Enter,57:Enter'
)
$ErrorActionPreference = 'Stop'
$Exe = (Resolve-Path -LiteralPath $Exe).Path
$StateDir = (Resolve-Path -LiteralPath $StateDir).Path
if (Get-Process -Name victory -ErrorAction SilentlyContinue) { throw 'Close the existing VIctory session first.' }
$ffmpeg = (Get-Command ffmpeg -ErrorAction SilentlyContinue).Source
if (-not $ffmpeg) {
    $ffmpeg = Get-ChildItem "$env:LOCALAPPDATA\Microsoft\WinGet\Packages" -Recurse -Filter ffmpeg.exe -ErrorAction SilentlyContinue |
        Select-Object -First 1 -ExpandProperty FullName
}
if (-not $ffmpeg) { throw 'ffmpeg not found' }

$launcher = Join-Path $GameRoot 'Play-cool_fox-AMD.cmd'
$game = Join-Path $GameRoot 'game\game_scarlett_master.exe'
$runDir = Join-Path $StateDir ('runs\flick-{0}-{1}' -f ($Tag -replace '[^a-zA-Z0-9_-]','_'), (Get-Date -Format 'yyyyMMdd-HHmmss'))
$shots = Join-Path $runDir 'shots'
New-Item -ItemType Directory -Path $shots -Force | Out-Null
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
    $env:VICTORY_FRAME_TRACE = Join-Path $runDir 'frames.csv'
    $env:VICTORY_OUTPUT = '2560x1440'
    $env:VICTORY_RENDER_SCALE = '1.0'
    $env:VICTORY_JOIN_EXEC = '0'
    $env:VICTORY_KEYS = $Keys
    $env:VICTORY_CAPTURE = $shots
    $env:VICTORY_CAPTURE_RUN = "$From,$Count"
    foreach ($k in $Set.Keys) {
        if ($null -eq $Set[$k] -or $Set[$k] -eq '') { Remove-Item "Env:$k" -ErrorAction SilentlyContinue } else { Set-Item "Env:$k" ([string]$Set[$k]) }
    }
    Get-ChildItem Env:VICTORY_* | Sort-Object Name | Select-Object Name,Value | ConvertTo-Json | Set-Content (Join-Path $runDir 'settings.json')
    $vp = Start-Process -FilePath $Exe -ArgumentList @('run', ('"{0}"' -f $game), '--console', 'series-x', '--execute') `
        -WorkingDirectory $StateDir -WindowStyle Normal -PassThru `
        -RedirectStandardOutput (Join-Path $runDir 'stdout.log') -RedirectStandardError (Join-Path $runDir 'stderr.log')
    Write-Output "PID $($vp.Id) -> $runDir"
    $clock = [Diagnostics.Stopwatch]::StartNew()
    $samples = @(); $first = $null; $done = $false
    while (-not $vp.HasExited -and $clock.Elapsed.TotalSeconds -lt $TimeoutSeconds) {
        Start-Sleep -Seconds 1
        $vp.Refresh()
        if ($vp.MainWindowTitle -match 'VIctory (\d+) fps ([\d.]+) ms/frame (\d+) draws') {
            $samples += [pscustomobject]@{ T = [int]$clock.Elapsed.TotalSeconds; Fps = [math]::Round(1000 / [double]$Matches[2], 1); Draws = [int]$Matches[3] }
        }
        if ($null -eq $first) {
            $line = Select-String -LiteralPath (Join-Path $runDir 'stderr.log') -Pattern 'the first frame of 500 draws or more: frames (\d+) and' -ErrorAction SilentlyContinue | Select-Object -First 1
            if ($line) { $first = [int64]$line.Matches[0].Groups[1].Value - 2 }
        }
        if ($null -ne $first) {
            $want = ($first + $From)..($first + $From + $Count - 1)
            $have = @($want | Where-Object { Test-Path (Join-Path $shots "frame-$_.png") })
            if ($have.Count -ge $Count) { Start-Sleep -Seconds 2; $done = $true; break }
        }
    }
    $result = [ordered]@{ Tag = $Tag; Set = $Set; WorldFirstFrame = $first; Captured = $done; Seconds = [int]$clock.Elapsed.TotalSeconds }
    $late = @($samples | Where-Object Draws -ge 1500)
    if ($late.Count) {
        $result.TitleFpsAvg = [math]::Round(($late | Measure-Object Fps -Average).Average, 2)
        $result.DrawsAvg = [math]::Round(($late | Measure-Object Draws -Average).Average)
    }
    if ($done) {
        $ErrorActionPreference = 'Continue'
        $list = Join-Path $runDir 'shots.txt'
        ($first + $From)..($first + $From + $Count - 1) | ForEach-Object { "file 'shots/frame-$_.png'" } | Set-Content -LiteralPath $list -Encoding ascii
        $in = @('-hide_banner', '-loglevel', 'error', '-y', '-f', 'concat', '-safe', '0', '-r', '30', '-i', $list)
        & $ffmpeg @in -vf "select='not(mod(n\,4))',scale=640:-2,tile=4x3" -frames:v 1 (Join-Path $runDir 'sheet.png')
        & $ffmpeg @in -vf "format=gbrp,tblend=all_mode=difference,tmix=frames=$($Count - 1),curves=all=0/0 0.04/1" -frames:v 1 -update 1 (Join-Path $runDir 'flicker.png')
        $in2 = @('-hide_banner', '-f', 'concat', '-safe', '0', '-r', '30', '-i', $list)
        $stats = & $ffmpeg @in2 -vf "crop=iw:ih*0.45:0:0,tblend=all_mode=difference,signalstats,metadata=print:key=lavfi.signalstats.YAVG" -f null - 2>&1 |
            Select-String 'YAVG=([\d.]+)' | ForEach-Object { [double]$_.Matches[0].Groups[1].Value }
        $luma = & $ffmpeg @in2 -vf "signalstats,metadata=print:key=lavfi.signalstats.YAVG" -f null - 2>&1 |
            Select-String 'YAVG=([\d.]+)' | ForEach-Object { [double]$_.Matches[0].Groups[1].Value }
        if ($stats) {
            $s = @($stats | Select-Object -Skip 1 | Sort-Object)
            $result.UpperDiffMean = [math]::Round(($s | Measure-Object -Average).Average, 3)
            $result.UpperDiffMedian = $s[[int]($s.Count / 2)]
            $result.UpperDiffMax = $s[-1]
        }
        if ($luma) { $result.LumaMean = [math]::Round(($luma | Measure-Object -Average).Average, 2); $result.LumaMin = ($luma | Measure-Object -Minimum).Minimum; $result.LumaMax = ($luma | Measure-Object -Maximum).Maximum }
    }
    $result | ConvertTo-Json -Depth 4 | Tee-Object -FilePath (Join-Path $runDir 'flicker.json')
} finally {
    if ($vp -and -not $vp.HasExited) { Stop-Process -Id $vp.Id -Force -ErrorAction SilentlyContinue; $vp.WaitForExit(15000) | Out-Null }
    Get-ChildItem Env:VICTORY_* | ForEach-Object { Remove-Item "Env:$($_.Name)" }
    foreach ($key in $saved.Keys) { Set-Item "Env:$key" $saved[$key] }
}
