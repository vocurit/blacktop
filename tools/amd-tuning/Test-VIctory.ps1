# Side-by-side test of VIctory-7900XTX and cool_fox on the same dump, with the
# F3 frame-rate panel on in both (diag builds). Each run keeps its own saves.
#
#   .\Test-VIctory.ps1 -Profile 7900xtx       baseline: VIctory-7900XTX exactly as scripts\play.ps1 runs it
#   .\Test-VIctory.ps1 -Profile amd           cool_fox code, 7900XTX's settings, Series X   (start here)
#   .\Test-VIctory.ps1 -Profile amd-fast      as amd, 8 copy-back threads instead of 4, unchanged pieces not copied back again
#   .\Test-VIctory.ps1 -Profile amd-card      as amd-fast, buffers of 1 MiB+ kept on the card (less CPU work and RAM)
#   .\Test-VIctory.ps1 -Profile amd-ram       as amd-card, textures held to 4 GB (less spills into the PC's RAM)
#   .\Test-VIctory.ps1 -Profile amd-mem     as amd-fast, plus texture levels on demand (less memory)
#   .\Test-VIctory.ps1 -Profile amd-smooth  as amd, new pipelines never hold a frame up (24 ms, not 500), pipelines written down for warm
#   .\Test-VIctory.ps1 -Profile amd-plus     as amd, plus cool_fox's three extra settings
#   .\Test-VIctory.ps1 -Profile amd-seriess   as amd, but as a Series S
#   .\Test-VIctory.ps1 -Profile original      cool_fox exactly as Play-VIctory.cmd runs it (Series S)
#
# In game, press F3 to show or hide the panel. Run from a normal window, not as administrator.
param(
    [Parameter(Mandatory)]
    [ValidateSet('7900xtx', 'amd', 'amd-fast', 'amd-card', 'amd-scratch', 'amd-cores', 'amd-why', 'amd-light', 'amd-pipes', 'amd-best', 'amd-final', 'amd-final8', 'amd-prof', 'amd-idle', 'amd-ram', 'amd-mem', 'amd-ab', 'amd-smooth', 'amd-plus', 'amd-seriess', 'original')]
    [string]$Profile,
    # Run cool_fox as it was at one commit (builds\<commit>.exe), e.g. -Commit 8cc31ab
    [ValidateSet('e05d463', '1ad6e67', '8cc31ab', '18bdf79', 'ab75ac3', 'f4b48ad')]
    [string]$Commit,
    # Also record Windows' memory counters once a second (page-file reads, free RAM, the emulator's memory) next to the log.
    [switch]$Perf,
    # Use the release build (no diagnostics counters, no F3 panel) instead of the diag build.
    [switch]$Release,
    # Unattended check: VICTORY_KEYS (e.g. '20-80:Enter' or '20:Enter,24:Enter'), frames saved as PNG
    # (diag build only, VICTORY_CAPTURE into logs\capture-<time>), and the game closed after -Seconds.
    [string]$Keys,
    [string]$CaptureFrames,
    [int]$Seconds = 0,
    # Extra settings on top of the profile, 'VICTORY_X=1;VICTORY_Y=2' (VICTORY_X= alone removes one), and a
    # label for the log and summary (e.g. -Tag syncon).
    [string]$Set,
    [string]$Tag,
    # Override the console the title runs as (series-x / series-s).
    [ValidateSet('', 'series-x', 'series-s')][string]$AsConsole = ''
)
$ErrorActionPreference = 'Stop'
$root = $PSScriptRoot
$game = Join-Path $root 'game\game_scarlett_master.exe'

# VIctory-7900XTX's own settings (scripts\play.ps1 without -Safe).
$base = [ordered]@{
    VICTORY_TEXTURE_NO_WAIT = '1'; VICTORY_RELAY = '2'; VICTORY_WIDE_BACK = '1'; VICTORY_CARD_REHASH_RUNS = '1'
    VICTORY_JOIN_COPIES = '1'; VICTORY_INDIRECT_WINDOW = '1'; VICTORY_RELAY_COPY = '1'; VICTORY_CARD_STEPS = '2'
    VICTORY_INDIRECT_BATCH = '2'; VICTORY_MAP_THREADS = '1'; VICTORY_TITLE_PRIORITIES = '0'; VICTORY_CARD_AWAKE = '1'
    VICTORY_SHOW_AFTER = '1'; VICTORY_AMBIENT = '0.8'; VICTORY_D3D12_DRED = 'light'; VICTORY_SKIP_PIPELINES = 'none'
    VICTORY_THIN = '1'; VICTORY_JOIN_PARTS = '8'; VICTORY_UPLOAD_AHEAD = '1'
}
# What cool_fox's Play-VIctory.cmd sets instead (it leaves out TITLE_PRIORITIES, D3D12_DRED, SKIP_PIPELINES).
$coolFox = [ordered]@{
    VICTORY_AMBIENT_AIR = '1.5'; VICTORY_TEXTURE_NO_WAIT = '1'; VICTORY_RELAY = '2'; VICTORY_WIDE_BACK = '1'
    VICTORY_CARD_REHASH_RUNS = '1'; VICTORY_JOIN_COPIES = '1'; VICTORY_INDIRECT_WINDOW = '1'; VICTORY_RELAY_COPY = '1'
    VICTORY_CARD_STEPS = '2'; VICTORY_INDIRECT_BATCH = '2'; VICTORY_MAP_THREADS = '1'; VICTORY_CARD_AWAKE = '1'
    VICTORY_SHOW_AFTER = '1'; VICTORY_AMBIENT = '0.8'; VICTORY_THIN = '1'; VICTORY_JOIN_PARTS = '8'
    VICTORY_UPLOAD_AHEAD = '1'; VICTORY_LEVELS_ON_DEMAND = '1'; VICTORY_CARD_BUFFERS_MIN_KB = '64'; VICTORY_LOG = 'warn'
}
$extras = [ordered]@{ VICTORY_LEVELS_ON_DEMAND = '1'; VICTORY_CARD_BUFFERS_MIN_KB = '64'; VICTORY_AMBIENT_AIR = '1.5' }

$console = 'series-x'
switch ($Profile) {
    '7900xtx' {
        $exe = Join-Path $root 'VIctory-7900XTX\target\diag\victory.exe'
        $settings = $base
        $paths = @{ VICTORY_CONFIG = (Join-Path $root 'VIctory-7900XTX\victory.toml') }   # its own config and default folders
    }
    default {
        $exe = if ($Commit) { Join-Path $root "builds\$Commit.exe" }
               elseif ($Release) { Join-Path $root 'cool_fox-build\release\victory.exe' }
               else { Join-Path $root 'cool_fox-build\diag\victory.exe' }
        $config = Join-Path $root 'cool_fox-victory.toml'
        if (-not (Test-Path $config)) { New-Item -ItemType File $config | Out-Null }
        $paths = @{
            VICTORY_CONFIG    = $config
            VICTORY_CACHE_DIR = Join-Path $env:LOCALAPPDATA 'VIctory\cache-pareto'
            VICTORY_DATA_DIR  = Join-Path $env:LOCALAPPDATA 'VIctory\data-cool_fox'
        }
        $settings = [ordered]@{}
        switch ($Profile) {
            'amd'         { $base.GetEnumerator() | ForEach-Object { $settings[$_.Key] = $_.Value } }
            'amd-fast'    {
                $base.GetEnumerator() | ForEach-Object { $settings[$_.Key] = $_.Value }
                $settings['VICTORY_LAND_THREADS'] = '8'   # copy-back threads: 8 instead of the default 4 (of 28 here)
                $settings['VICTORY_LAND_SKIP'] = '1'      # skip copy-back pieces an earlier fetch already holds unchanged (experimental)
            }
            'amd-card'    {
                # amd-fast, plus title buffers of 1 MiB or more copied into the card's memory (default on a 16 GB card:
                # 4 MiB or more). The CPU compared 92.5 MB a frame of copies in the PC's memory, 71 MB of it in copies
                # of 1 to 4 MiB; the card looks there itself instead, and the PC's RAM gets that back.
                $base.GetEnumerator() | ForEach-Object { $settings[$_.Key] = $_.Value }
                $settings['VICTORY_LAND_THREADS'] = '8'
                $settings['VICTORY_LAND_SKIP'] = '1'
                $settings['VICTORY_CARD_BUFFERS_MIN_MB'] = '1'
            }
            'amd-scratch' {
                # amd-card, with the spare scratch chunks kept up to 1 GiB (branch build): on a 32 GB PC the
                # emulator kept 128 MiB, and made and freed 20,000 chunks (21 GB) in a minute and a half of
                # driving, each an allocation plus a wait for the card to map it.
                $base.GetEnumerator() | ForEach-Object { $settings[$_.Key] = $_.Value }
                $settings['VICTORY_LAND_THREADS'] = '8'
                $settings['VICTORY_LAND_SKIP'] = '1'
                $settings['VICTORY_CARD_BUFFERS_MIN_MB'] = '1'
                $settings['VICTORY_SCRATCH_KEEP'] = '1'
            }
            'amd-cores'   {
                # amd-scratch, with only the threads a frame waits for one by one kept on the P-cores
                # (VICTORY_FAST_CORES=1). By default (2) 18 threads of ours were kept on the 16 P-core threads
                # (7 copy-back, 6 refresh helpers ...), and the submit thread waited ~6 ms a frame for the
                # heap-sync thread whose round takes 0.3 ms.
                $base.GetEnumerator() | ForEach-Object { $settings[$_.Key] = $_.Value }
                $settings['VICTORY_LAND_THREADS'] = '8'
                $settings['VICTORY_LAND_SKIP'] = '1'
                $settings['VICTORY_CARD_BUFFERS_MIN_MB'] = '1'
                $settings['VICTORY_SCRATCH_KEEP'] = '1'
                $settings['VICTORY_FAST_CORES'] = '1'
            }
            { $_ -in 'amd-why', 'amd-light' } {
                # amd-scratch with a constant indirect light instead of the estimate taken from the screen's colours
                # (VICTORY_AMBIENT=0.8 tints everything with the sky: purple trees at sunset). amd-why is meant for the
                # diag build, whose drop counter now names why each draw was refused (branch build).
                $base.GetEnumerator() | ForEach-Object { $settings[$_.Key] = $_.Value }
                $settings['VICTORY_LAND_THREADS'] = '8'
                $settings['VICTORY_LAND_SKIP'] = '1'
                $settings['VICTORY_CARD_BUFFERS_MIN_MB'] = '1'
                $settings['VICTORY_SCRATCH_KEEP'] = '1'
                $settings['VICTORY_AMBIENT'] = 'constant:0.5'
            }
            'amd-final'   {
                # amd-best, with the scene's light estimate back (shading) and its colour mostly taken out
                # (VICTORY_AMBIENT_COLOR, branch build): no purple trees, shading kept. Pipelines pre-built by
                # `victory warm` into the driver's cache (2026-11-26), so the 12 workers mostly sit idle.
                $base.GetEnumerator() | ForEach-Object { $settings[$_.Key] = $_.Value }
                $settings['VICTORY_LAND_THREADS'] = '8'
                $settings['VICTORY_LAND_SKIP'] = '1'
                $settings['VICTORY_CARD_BUFFERS_MIN_MB'] = '1'
                $settings['VICTORY_SCRATCH_KEEP'] = '1'
                $settings['VICTORY_AMBIENT'] = '0.8'
                $settings['VICTORY_AMBIENT_COLOR'] = '0.35'
                $settings['VICTORY_PIPELINE_WORKERS'] = '12'
                $settings['VICTORY_PIPELINE_LOWEST'] = '0'
            }
            'amd-final8'  {
                # amd-final with the emulator's own pipeline workers (8 at the lowest priority on a 32 GB PC): does
                # the pre-built driver cache alone keep the drops "being made" away?
                $base.GetEnumerator() | ForEach-Object { $settings[$_.Key] = $_.Value }
                $settings['VICTORY_LAND_THREADS'] = '8'
                $settings['VICTORY_LAND_SKIP'] = '1'
                $settings['VICTORY_CARD_BUFFERS_MIN_MB'] = '1'
                $settings['VICTORY_SCRATCH_KEEP'] = '1'
                $settings['VICTORY_AMBIENT'] = '0.8'
                $settings['VICTORY_AMBIENT_COLOR'] = '0.35'
            }
            'amd-best'    {
                # Everything that helped so far (run with -Release): amd-scratch + 12 pipeline workers at below-normal
                # priority (tree flicker gone: 619 -> 4 drops/frame) + constant indirect light (no purple foliage).
                $base.GetEnumerator() | ForEach-Object { $settings[$_.Key] = $_.Value }
                $settings['VICTORY_LAND_THREADS'] = '8'
                $settings['VICTORY_LAND_SKIP'] = '1'
                $settings['VICTORY_CARD_BUFFERS_MIN_MB'] = '1'
                $settings['VICTORY_SCRATCH_KEEP'] = '1'
                $settings['VICTORY_AMBIENT'] = 'constant:0.5'
                $settings['VICTORY_PIPELINE_WORKERS'] = '12'
                $settings['VICTORY_PIPELINE_LOWEST'] = '0'
            }
            'amd-pipes'   {
                # amd-why, with 12 pipeline workers at below-normal priority instead of 8 at the lowest (a <= 32 GB PC
                # gets 8): ~600 draws a frame were dropped while their pipelines were still being made.
                $base.GetEnumerator() | ForEach-Object { $settings[$_.Key] = $_.Value }
                $settings['VICTORY_LAND_THREADS'] = '8'
                $settings['VICTORY_LAND_SKIP'] = '1'
                $settings['VICTORY_CARD_BUFFERS_MIN_MB'] = '1'
                $settings['VICTORY_SCRATCH_KEEP'] = '1'
                $settings['VICTORY_AMBIENT'] = 'constant:0.5'
                $settings['VICTORY_PIPELINE_WORKERS'] = '12'
                $settings['VICTORY_PIPELINE_LOWEST'] = '0'
            }
            'amd-prof'    {
                # amd-scratch on the diag build, with the busiest threads' stacks sampled every 5 ms from 60 s to
                # 150 s after start (keep playing past 2.5 minutes: the file is written at the end of that window).
                # Read it with tools\amd-tuning\symbolize_profile.py.
                $base.GetEnumerator() | ForEach-Object { $settings[$_.Key] = $_.Value }
                $settings['VICTORY_LAND_THREADS'] = '8'
                $settings['VICTORY_LAND_SKIP'] = '1'
                $settings['VICTORY_CARD_BUFFERS_MIN_MB'] = '1'
                $settings['VICTORY_SCRATCH_KEEP'] = '1'
                $settings['VICTORY_PROFILE'] = "60,150,5,$(Join-Path $root 'logs\profile.txt')"
            }
            'amd-idle'    {
                # amd-scratch, with host copies of title memory (and texture staging, the pipeline library) kept at
                # least 15 s after their last use (branch build): with 1.4-3 GB free they went after 2-5 s and were
                # made again seconds later, 4,600 in 1.5 minutes of driving.
                $base.GetEnumerator() | ForEach-Object { $settings[$_.Key] = $_.Value }
                $settings['VICTORY_LAND_THREADS'] = '8'
                $settings['VICTORY_LAND_SKIP'] = '1'
                $settings['VICTORY_CARD_BUFFERS_MIN_MB'] = '1'
                $settings['VICTORY_SCRATCH_KEEP'] = '1'
                $settings['VICTORY_RAM_IDLE_LONG'] = '1'
            }
            'amd-ram'     {
                # amd-card, with the textures the title fills held to 4 GB (default: until the card is 90 % full,
                # 8.7 GB of them by the end of a drive; past the card's budget Windows moves its memory into the PC's).
                $base.GetEnumerator() | ForEach-Object { $settings[$_.Key] = $_.Value }
                $settings['VICTORY_LAND_THREADS'] = '8'
                $settings['VICTORY_LAND_SKIP'] = '1'
                $settings['VICTORY_CARD_BUFFERS_MIN_MB'] = '1'
                $settings['VICTORY_TEXTURE_BUDGET_MB'] = '4096'
            }
            'amd-mem'     {
                # amd-fast, plus texture levels on demand: card memory only for the levels the title holds
                # (2.2 to 3.0 GB less in the upstream runs), to ease the 32 GB of RAM (3 GB free while driving).
                $base.GetEnumerator() | ForEach-Object { $settings[$_.Key] = $_.Value }
                $settings['VICTORY_LAND_THREADS'] = '8'
                $settings['VICTORY_LAND_SKIP'] = '1'
                $settings['VICTORY_LEVELS_ON_DEMAND'] = '1'
            }
            'amd-ab'      {
                # amd-fast, with two switches turned on and off every 8 seconds in all four combinations,
                # so one drive measures each (the build from the amd/rx7800xt-tuning branch has the second).
                $base.GetEnumerator() | ForEach-Object { $settings[$_.Key] = $_.Value }
                $settings['VICTORY_LAND_THREADS'] = '8'
                $settings['VICTORY_LAND_SKIP'] = '1'
                $settings['VICTORY_AB'] = '8,VICTORY_PLACED_ORDER,VICTORY_MANY_CARD_STEPS'
            }
            'amd-smooth'  {
                $base.GetEnumerator() | ForEach-Object { $settings[$_.Key] = $_.Value }
                $settings['VICTORY_PIPELINE_WAIT_MS'] = '24'   # do not hold a frame up to 500 ms for a new pipeline
                $settings['VICTORY_PIPELINE_BOOK'] = '1'       # write down every pipeline, for `victory warm`
            }
            'amd-plus'    { $base.GetEnumerator(), $extras.GetEnumerator() | ForEach-Object { $_ } | ForEach-Object { $settings[$_.Key] = $_.Value } }
            'amd-seriess' { $base.GetEnumerator() | ForEach-Object { $settings[$_.Key] = $_.Value }; $console = 'series-s' }
            'original'    { $coolFox.GetEnumerator() | ForEach-Object { $settings[$_.Key] = $_.Value }; $console = 'series-s' }
        }
    }
}
if (-not (Test-Path $exe)) { throw "Not built: $exe" }
if (-not (Test-Path $game)) { throw "No game at $game" }
$settings['VICTORY_PANEL'] = '1'
if ($AsConsole) { $console = $AsConsole }
foreach ($pair in ($Set -split ';' | Where-Object { $_ -match '=' })) {
    $k, $v = $pair -split '=', 2
    if ($v -eq '') { $settings.Remove($k.Trim()) } else { $settings[$k.Trim()] = $v.Trim() }
}
# The diag build reads VICTORY_MAP_THREADS=1 as a switch (on: 8 threads mapping title memory); the
# release build reads it as a number (1 thread). Give the release build the 8 the diag runs had.
if ($Release -and $settings.Contains('VICTORY_MAP_THREADS')) { $settings['VICTORY_MAP_THREADS'] = '8' }

# Set the variables for this run only, then put the window back as it was.
$saved = @{}
Get-ChildItem Env:VICTORY_* | ForEach-Object { $saved[$_.Name] = $_.Value; Remove-Item "Env:$($_.Name)" }
try {
    foreach ($k in $paths.Keys) { Set-Item "Env:$k" $paths[$k] }
    foreach ($k in $settings.Keys) { Set-Item "Env:$k" $settings[$k] }
    $logDir = Join-Path $root 'logs'
    New-Item -ItemType Directory -Force $logDir | Out-Null
    $label = if ($Commit) { "$Profile@$Commit" } elseif ($Release -and $Profile -ne '7900xtx') { "$Profile-release" } else { $Profile }
    if ($Tag) { $label = "$label-$Tag" }
    $log = Join-Path $logDir ("{0}-{1:yyyyMMdd-HHmmss}.log" -f ($label -replace '@', '_'), (Get-Date))
    Write-Host "Profile $label | $console | $exe" -ForegroundColor Cyan
    Write-Host "Press F3 in game to show the frame-rate panel. Log: $log" -ForegroundColor Cyan
    Write-Host "Close the game window when done; a frame-rate summary follows." -ForegroundColor Cyan
    Push-Location $root
    $perfProc = $null
    if ($Perf) {
        $perfCsv = [IO.Path]::ChangeExtension($log, '.perf.csv')
        $counters = '\Memory\Pages Input/sec', '\Memory\Page Reads/sec', '\Memory\Available MBytes', '\Memory\Cache Faults/sec',
            '\Process(victory)\Page Faults/sec', '\Process(victory)\Working Set', '\Process(victory)\Private Bytes',
            '\PhysicalDisk(_Total)\Disk Read Bytes/sec'
        $perfArgs = @($counters | ForEach-Object { "`"$_`"" }) + @('-si', '1', '-f', 'CSV', '-o', "`"$perfCsv`"", '-y')
        $perfProc = Start-Process -FilePath typeperf -ArgumentList $perfArgs -WindowStyle Hidden -PassThru
        Write-Host "Recording memory counters to $perfCsv" -ForegroundColor Cyan
    }
    # The release build has no frame-rate log line; its window title says "| VIctory 21 fps 48.6 ms/frame ...".
    $titleProc = $null
    $titleCsv = [IO.Path]::ChangeExtension($log, '.titles.csv')
    if ($Release) {
        $watch = "while (`$true) { `$p = Get-Process victory -ErrorAction SilentlyContinue | Where-Object MainWindowTitle | Select-Object -First 1; " +
                 "if (`$p) { '{0:HH:mm:ss},{1}' -f (Get-Date), `$p.MainWindowTitle | Out-File -Append -Encoding utf8 '$titleCsv' }; Start-Sleep -Seconds 1 }"
        $titleProc = Start-Process -FilePath powershell -ArgumentList '-NoProfile', '-Command', $watch -WindowStyle Hidden -PassThru
    }
    if ($Keys) { $env:VICTORY_KEYS = $Keys }
    if ($CaptureFrames) {
        $env:VICTORY_CAPTURE = Join-Path $logDir ("capture-{0:yyyyMMdd-HHmmss}" -f (Get-Date))
        New-Item -ItemType Directory -Force $env:VICTORY_CAPTURE | Out-Null   # the game does not make it
        $env:VICTORY_CAPTURE_FRAMES = $CaptureFrames
        Write-Host "Frames saved to $env:VICTORY_CAPTURE" -ForegroundColor Cyan
    }
    if ($Seconds -gt 0) {
        # Unattended: close the game after $Seconds.
        $run = Start-Process -FilePath cmd -ArgumentList '/c', "`"`"$exe`" run `"$game`" --console $console --execute > `"$log`" 2>&1`"" -WindowStyle Hidden -PassThru
        if (-not $run.WaitForExit($Seconds * 1000)) {
            Get-Process victory -ErrorAction SilentlyContinue | Stop-Process -Force
            $run.WaitForExit(10000) | Out-Null
            Write-Host "Closed the game after $Seconds s." -ForegroundColor Cyan
        }
    } else {
        cmd /c "`"$exe`" run `"$game`" --console $console --execute > `"$log`" 2>&1"
    }
} finally {
    if ($titleProc -and -not $titleProc.HasExited) { Stop-Process -Id $titleProc.Id -Force -ErrorAction SilentlyContinue }
    if ($perfProc -and -not $perfProc.HasExited) { Stop-Process -Id $perfProc.Id -Force -ErrorAction SilentlyContinue }
    Pop-Location
    Get-ChildItem Env:VICTORY_* | ForEach-Object { Remove-Item "Env:$($_.Name)" }
    foreach ($k in $saved.Keys) { Set-Item "Env:$k" $saved[$k] }
}

# Summary of the once-a-second frame-rate lines ("14.3 fps, 70.0 ms/frame (47.7 preparing: copies 16.8 ms ...").
$rows = Select-String -Path $log -Pattern '(\d+(?:\.\d+)?) fps, (\d+(?:\.\d+)?) ms/frame \((\d+(?:\.\d+)?) preparing: copies (\d+(?:\.\d+)?) ms (\d+(?:\.\d+)?) MB' |
    ForEach-Object { $g = $_.Matches[0].Groups; [pscustomobject]@{ Fps = [double]$g[1].Value; Ms = [double]$g[2].Value; Prep = [double]$g[3].Value; CopyMs = [double]$g[4].Value; CopyMB = [double]$g[5].Value } }
if (-not $rows -and (Test-Path $titleCsv)) {
    # Release build: one window-title sample a second instead of the log's frame-rate lines.
    $rows = Get-Content $titleCsv | ForEach-Object {
        if ($_ -match 'VIctory (\d+) fps ([\d.]+) ms/frame') { [pscustomobject]@{ Fps = 1000 / [double]$Matches[2]; Ms = [double]$Matches[2]; Prep = 0; CopyMs = 0; CopyMB = 0 } }
    }
}
$play = @($rows | Where-Object { $_.Fps -lt 29 })   # leave out menus and loading screens (capped at 30)
if ($play.Count -gt 0) {
    $sorted = $play | Sort-Object Fps
    $low = $sorted[[math]::Floor($sorted.Count * 0.1)]
    "{0}: {1} seconds of play | average {2:N1} fps | low 10% {3:N1} fps | worst {4:N1} fps | preparing {5:N1} ms, copies {6:N1} ms / {7:N0} MB a frame" -f $label, $play.Count,
        ($play | Measure-Object Fps -Average).Average, $low.Fps, $sorted[0].Fps,
        ($play | Measure-Object Prep -Average).Average, ($play | Measure-Object CopyMs -Average).Average, ($play | Measure-Object CopyMB -Average).Average |
        ForEach-Object { $_; ("{0:yyyy-MM-dd HH:mm}  {1}" -f (Get-Date), $_) | Out-File -FilePath (Join-Path $logDir 'summary.txt') -Append -Encoding utf8 }
} else {
    "No gameplay frame-rate lines in $log"
}

# Memory: the least RAM the PC had free, and the most of the PC's memory the card used ("shared").
$free = Select-String -Path $log -Pattern 'the PC has (\d+) MB free' | ForEach-Object { [int]$_.Matches[0].Groups[1].Value }
$shared = Select-String -Path $log -Pattern "the PC's shared with the card: budget \d+ MB, in use (\d+) MB" | ForEach-Object { [int]$_.Matches[0].Groups[1].Value }
if ($free) {
    $mem = "{0}: memory | least free RAM {1:N1} GB | most shared with the card {2:N1} GB" -f $label, (($free | Measure-Object -Minimum).Minimum / 1024), (($shared | Measure-Object -Maximum).Maximum / 1024)
    $mem
    $mem | Out-File -FilePath (Join-Path $logDir 'summary.txt') -Append -Encoding utf8
}

# With VICTORY_AB: each combination's phases ("A/B phase 3 bits 3 on [VICTORY_X VICTORY_Y]: 120 frames, mean 80.1 ms, median 70.2, p90 140.3").
$ab = Select-String -Path $log -Pattern 'A/B phase \d+ bits \d+ on \[([^\]]*)\]: (\d+) frames, mean ([\d.]+) ms, median ([\d.]+), p90 ([\d.]+)' |
    ForEach-Object { $g = $_.Matches[0].Groups; [pscustomobject]@{ On = $(if ($g[1].Value) { $g[1].Value -replace 'VICTORY_', '' } else { '(both off)' }); Frames = [int]$g[2].Value; Mean = [double]$g[3].Value; P90 = [double]$g[5].Value } } |
    Where-Object { $_.Frames -gt 0 -and $_.Mean -gt 34 }   # gameplay only (menus run at 33.3 ms)
if ($ab) {
    $ab | Group-Object On | ForEach-Object {
        $frames = ($_.Group | Measure-Object Frames -Sum).Sum
        $ms = ($_.Group | ForEach-Object { $_.Mean * $_.Frames } | Measure-Object -Sum).Sum / $frames
        $p90 = ($_.Group | ForEach-Object { $_.P90 * $_.Frames } | Measure-Object -Sum).Sum / $frames
        [pscustomobject]@{ 'Switches on' = $_.Name; Phases = $_.Count; Frames = $frames; 'Avg fps' = [math]::Round(1000 / $ms, 1); 'Slow 10% fps' = [math]::Round(1000 / $p90, 1) }
    } | Sort-Object 'Avg fps' -Descending | Format-Table -AutoSize | Out-String | Tee-Object -Variable abTable
    $abTable | Out-File -FilePath (Join-Path $logDir 'summary.txt') -Append -Encoding utf8
}
