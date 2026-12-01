# Unattended benchmark: runs Test-VIctory.ps1 on the release build into the save (A pressed through the
# menus), lets it stand ~2.5 minutes, closes it, and appends one line to logs\bench.txt from the window
# title's once-a-second samples (gameplay only, frames slower than 29 fps).
#
#   .\Bench-VIctory.ps1 -Profile amd-final -Tag base
#   .\Bench-VIctory.ps1 -Profile amd-final -Set 'VICTORY_HEAP_SYNC_ASIDE=0' -Tag syncon
param(
    [Parameter(Mandatory)][string]$Profile,
    [string]$Set,
    [string]$Tag = 'base',
    [int]$Seconds = 200,
    [switch]$Diag,
    [string]$AsConsole = ''
)
$root = $PSScriptRoot
$keys = (25..85 | Where-Object { ($_ - 25) % 4 -eq 0 } | ForEach-Object { "${_}:Enter" }) -join ','
$before = Get-Date
$runArgs = @{ Profile = $Profile; Keys = $keys; Seconds = $Seconds; Set = $Set; Tag = $Tag }
if (-not $Diag) { $runArgs.Release = $true }
if ($AsConsole) { $runArgs.AsConsole = $AsConsole }
& (Join-Path $root 'Test-VIctory.ps1') @runArgs | Out-Null

$log = Get-ChildItem (Join-Path $root 'logs') -Filter '*.log' | Where-Object { $_.LastWriteTime -gt $before -and $_.Name -notlike 'warm*' } |
    Sort-Object LastWriteTime -Descending | Select-Object -First 1
$titles = [IO.Path]::ChangeExtension($log.FullName, '.titles.csv')
$fps = @()
$draws = @()
if (Test-Path $titles) {
    foreach ($line in Get-Content $titles) {
        if ($line -match 'VIctory \d+ fps ([\d.]+) ms/frame (\d+) draws') {
            $f = 1000 / [double]$Matches[1]
            if ($f -lt 29) { $fps += $f; $draws += [double]$Matches[2] }
        }
    }
} else {
    # Diag build: the log's frame-rate lines.
    foreach ($m in (Select-String -Path $log.FullName -Pattern ' ([\d.]+) fps, [\d.]+ ms/frame .*?, (\d+) draws/frame')) {
        $f = [double]$m.Matches[0].Groups[1].Value
        if ($f -lt 29) { $fps += $f; $draws += [double]$m.Matches[0].Groups[2].Value }
    }
}
if ($fps.Count -eq 0) {
    $line = "{0:HH:mm} {1,-34} no gameplay samples ({2})" -f (Get-Date), "$Profile $Tag", $log.Name
} else {
    $sorted = $fps | Sort-Object
    $line = "{0:HH:mm} {1,-34} {2,4} s | avg {3,5:N1} | low10 {4,5:N1} | median {5,5:N1} | draws {6,6:N0} | {7}" -f (Get-Date), "$Profile $Tag",
        $fps.Count, ($fps | Measure-Object -Average).Average, $sorted[[math]::Floor($sorted.Count * 0.1)],
        $sorted[[math]::Floor($sorted.Count / 2)], ($draws | Measure-Object -Average).Average, $Set
}
$line
$line | Out-File -FilePath (Join-Path $root 'logs\bench.txt') -Append -Encoding utf8
