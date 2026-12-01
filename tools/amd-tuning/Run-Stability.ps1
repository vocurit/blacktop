param(
    [Parameter(Mandatory)][string]$Exe,
    [Parameter(Mandatory)][string]$StateDir,
    [string]$GameRoot = 'C:\Games\victory',
    [string]$Tag = 'baseline',
    # Zero monitors until the player exits. A timed run never closes a mission.
    [ValidateRange(0,14400)][int]$Seconds = 0,
    # -1 preserves the launcher's/default BAR setting; 0 explicitly disables it.
    [ValidateRange(-1,4096)][int]$BarMB = -1,
    [string]$Keys = '',
    # Skip the pipeline warm-up before the game starts (`victory warm --used`).
    [switch]$NoWarm,
    # The title's own upscaler's render scale (1.0: native; the console renders at 2/3).
    [ValidateRange(0.5,1.0)][double]$RenderScale = 1.0,
    # Extra settings, NAME=VALUE each, or several joined by ';' (override the launcher's).
    [string[]]$Setting = @()
)
$ErrorActionPreference = 'Stop'
$Exe = (Resolve-Path -LiteralPath $Exe).Path
$StateDir = (Resolve-Path -LiteralPath $StateDir).Path
if (Get-Process -Name victory -ErrorAction SilentlyContinue) { throw 'Close the existing VIctory session before starting a comparison.' }
$launcher = Join-Path $GameRoot 'Play-cool_fox-AMD.cmd'
$game = Join-Path $GameRoot 'game\game_scarlett_master.exe'
if (!(Test-Path -LiteralPath $game)) { throw "Game executable missing: $game" }
$runDir = Join-Path $StateDir ('runs\{0}-{1}' -f ($Tag -replace '[^a-zA-Z0-9_-]','_'), (Get-Date -Format 'yyyyMMdd-HHmmss-fff'))
New-Item -ItemType Directory -Path $runDir -Force | Out-Null
$saved = @{}
Get-ChildItem Env:VICTORY_* | ForEach-Object { $saved[$_.Name] = $_.Value; Remove-Item "Env:$($_.Name)" }
try {
    # Import only plain VICTORY settings, never execute the source launcher.
    foreach ($line in Get-Content -LiteralPath $launcher) {
        if ($line -match '^set (VICTORY_[A-Z0-9_]+)=(.*)$') { Set-Item "Env:$($Matches[1])" $Matches[2] }
    }
    $env:VICTORY_CONFIG = Join-Path $StateDir 'victory.toml'
    if (!(Test-Path -LiteralPath $env:VICTORY_CONFIG)) { Set-Content -LiteralPath $env:VICTORY_CONFIG -Value '' }
    $env:VICTORY_CACHE_DIR = Join-Path $StateDir 'cache'
    $env:VICTORY_DATA_DIR = Join-Path $StateDir 'data'
    $env:VICTORY_LOG = 'info'
    $env:VICTORY_FRAME_TRACE = Join-Path $runDir 'frames.csv'
    $env:VICTORY_OUTPUT = '2560x1440'
    $env:VICTORY_RENDER_SCALE = $RenderScale.ToString([Globalization.CultureInfo]::InvariantCulture)
    $env:VICTORY_JOIN_EXEC = '0'
    if ($BarMB -ge 0) {
        $env:VICTORY_CARD_WINDOWS_MB = [string]$BarMB
        $env:VICTORY_WINDOWS_BAR_MB = [string]$BarMB
    }
    if ($Keys) { $env:VICTORY_KEYS = $Keys }
    foreach ($pair in ($Setting | ForEach-Object { $_ -split ';' } | Where-Object { $_ })) {
        if ($pair -match '^(VICTORY_[A-Z0-9_]+)=(.*)$') { Set-Item "Env:$($Matches[1])" $Matches[2] } else { throw "Setting must be VICTORY_NAME=value: $pair" }
    }
    Get-ChildItem Env:VICTORY_* | Sort-Object Name | Select-Object Name,Value | ConvertTo-Json | Set-Content (Join-Path $runDir 'settings.json')
    Get-FileHash -LiteralPath $Exe -Algorithm SHA256 | ConvertTo-Json | Set-Content (Join-Path $runDir 'binary.json')
    # The driver's cache on disk gets every pipeline earlier runs drew with,
    # made with these very settings, before the game needs one: a pipeline met
    # first in play is compiled while a frame waits (city spot: 1% low 9.5 ->
    # 22.7 fps, worst frame 283 -> 51 ms after a warm-up). Only what is new
    # is made: seconds once done.
    if (-not $NoWarm) {
        Write-Host 'Warming pipelines (only new ones; a few seconds once done)...'
        $warm = Start-Process -FilePath $Exe -ArgumentList @('warm', '--used') -WorkingDirectory $StateDir -WindowStyle Hidden -Wait -PassThru `
            -RedirectStandardOutput (Join-Path $runDir 'warm.log') -RedirectStandardError (Join-Path $runDir 'warm-err.log')
        Get-Content (Join-Path $runDir 'warm.log') -Tail 2 -ErrorAction SilentlyContinue | ForEach-Object { Write-Host $_ }
        Write-Host ('Warm-up done (exit {0}).' -f $warm.ExitCode)
    }
    $run = Start-Process -FilePath $Exe -ArgumentList @('run', ('"{0}"' -f $game), '--console', 'series-x', '--execute') -WorkingDirectory $StateDir -WindowStyle Hidden -RedirectStandardOutput (Join-Path $runDir 'stdout.log') -RedirectStandardError (Join-Path $runDir 'stderr.log') -PassThru
    $run.Id | Set-Content (Join-Path $runDir 'pid.txt')
    Write-Output "Started PID $($run.Id); logs: $runDir"
    Write-Output 'Play normally, then exit the game to finish recording. This script will not close your mission.'
    $clock = [Diagnostics.Stopwatch]::StartNew()
    while (!$run.HasExited -and ($Seconds -eq 0 -or $clock.Elapsed.TotalSeconds -lt $Seconds)) {
        $run.Refresh()
        if ($run.HasExited) { break }
        [pscustomobject]@{Seconds=[math]::Round($clock.Elapsed.TotalSeconds,3);WorkingSetBytes=$run.WorkingSet64;PrivateBytes=$run.PrivateMemorySize64;CpuSeconds=$run.TotalProcessorTime.TotalSeconds;Title=$run.MainWindowTitle} | Export-Csv (Join-Path $runDir 'process.csv') -Append -NoTypeInformation
        Start-Sleep -Seconds 1
    }
    if (!$run.HasExited) { Write-Warning "Monitoring time ended; PID $($run.Id) is still running. Your game has been left open." }
    if ($run.HasExited) { Write-Output "Exited: $($run.ExitCode)" }
    [pscustomobject]@{
        SecondsMonitored = $clock.Elapsed.TotalSeconds
        ProcessExited = $run.HasExited
        ExitCode = $(if ($run.HasExited) { $run.ExitCode } else { $null })
        FramesFileExists = (Test-Path -LiteralPath (Join-Path $runDir 'frames.csv'))
        Exe = $Exe
        Note = 'Visual quality and actual gameplay time must be confirmed by the player. No FPS claim is implied.'
    } | ConvertTo-Json | Set-Content -LiteralPath (Join-Path $runDir 'session.json')
} finally {
    Get-ChildItem Env:VICTORY_* | ForEach-Object { Remove-Item "Env:$($_.Name)" }
    foreach ($key in $saved.Keys) { Set-Item "Env:$key" $saved[$key] }
}
