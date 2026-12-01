param(
    [Parameter(Mandatory)][string]$Path,
    [double]$StartSeconds = 0,
    [double]$EndSeconds = [double]::PositiveInfinity
)
$ErrorActionPreference = 'Stop'
$rows = @(Import-Csv -LiteralPath $Path | Where-Object {
    [double]$_.elapsed_us / 1e6 -ge $StartSeconds -and [double]$_.elapsed_us / 1e6 -lt $EndSeconds -and [double]$_.frame_us -gt 0
})
if (!$rows.Count) { throw 'No frame intervals in the selected time range.' }
$lost = @($rows | ForEach-Object { [long]$_.trace_records_lost } | Sort-Object -Unique)
if ($lost.Count -ne 1 -or $lost[0] -ne 0) { throw 'Trace records were lost; this is not a complete frame-time measurement.' }
$times = @($rows | ForEach-Object { [double]$_.frame_us / 1000 } | Sort-Object)
$slowCount = [math]::Max(1, [math]::Ceiling($times.Count * 0.01))
$slow = @($times | Select-Object -Last $slowCount)
$totalMs = ($times | Measure-Object -Sum).Sum
[pscustomobject]@{
    Frames = $times.Count
    FirstIntervalEndsAtSeconds = [math]::Round([double]$rows[0].elapsed_us / 1e6,3)
    LastIntervalEndsAtSeconds = [math]::Round([double]$rows[-1].elapsed_us / 1e6,3)
    SecondsMeasured = [math]::Round($totalMs / 1000,3)
    AverageFps = [math]::Round(1000 * $times.Count / $totalMs,3)
    OnePercentLowFps = [math]::Round(1000 / ($slow | Measure-Object -Average).Average,3)
    P99FrameMs = $times[[math]::Max(0, [math]::Ceiling($times.Count * 0.99)-1)]
    WorstFrameMs = $times[-1]
    FramesOver33_334ms = @($times | Where-Object { $_ -gt 33.334 }).Count
    FramesOver50ms = @($times | Where-Object { $_ -gt 50 }).Count
    FramesOver100ms = @($times | Where-Object { $_ -gt 100 }).Count
    PeakLocalVramGiB = [math]::Round(($rows | ForEach-Object { [double]$_.local_used_bytes } | Measure-Object -Maximum).Maximum / 1GB,3)
    PeakNonlocalMemoryGiB = [math]::Round(($rows | ForEach-Object { [double]$_.nonlocal_used_bytes } | Measure-Object -Maximum).Maximum / 1GB,3)
    MinFreeRamGiB = [math]::Round(($rows | ForEach-Object { [double]$_.physical_free_bytes } | Measure-Object -Minimum).Minimum / 1GB,3)
    Note = 'Application present intervals. Select actual gameplay times; menus/loading are not automatically filtered. 1% low = 1000 / mean(slowest ceil(1% of frames) in ms).'
} | ConvertTo-Json
