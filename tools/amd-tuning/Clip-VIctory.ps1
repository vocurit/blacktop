# Records a short clip of the game window and turns it into images a person (or Claude) can check:
#   <name>.mp4         the clip (30 fps)
#   <name>-sheet.png   every 3rd frame, 5 x 6 tiles, to see what is on screen over time
#   <name>-flicker.png the mean difference between consecutive frames, amplified: what changes from one
#                      frame to the next lights up (flickering hair or grass glows; a still scene stays dark)
#
#   .\Clip-VIctory.ps1                  3 s, now
#   .\Clip-VIctory.ps1 -Seconds 3 -Name dock-seriesx
param(
    [double]$Seconds = 3,
    [string]$Name = ("clip-{0:yyyyMMdd-HHmmss}" -f (Get-Date))
)
$ErrorActionPreference = 'Stop'
$ffmpeg = (Get-Command ffmpeg -ErrorAction SilentlyContinue).Source
if (-not $ffmpeg) {
    $ffmpeg = Get-ChildItem "$env:LOCALAPPDATA\Microsoft\WinGet\Packages" -Recurse -Filter ffmpeg.exe -ErrorAction SilentlyContinue |
        Select-Object -First 1 -ExpandProperty FullName
}
if (-not $ffmpeg) { throw 'ffmpeg not found' }
$dir = Join-Path $PSScriptRoot 'logs\clips'
New-Item -ItemType Directory -Force $dir | Out-Null
$out = Join-Path $dir $Name

# The game's window, by its title ("Americas | VIctory ..."); its client area on screen.
Add-Type @'
using System; using System.Runtime.InteropServices;
public static class Win {
    [StructLayout(LayoutKind.Sequential)] public struct RECT { public int L, T, R, B; }
    [StructLayout(LayoutKind.Sequential)] public struct POINT { public int X, Y; }
    [DllImport("user32.dll")] public static extern bool GetClientRect(IntPtr h, out RECT r);
    [DllImport("user32.dll")] public static extern bool ClientToScreen(IntPtr h, ref POINT p);
    [DllImport("user32.dll")] public static extern bool SetProcessDPIAware();
}
'@
[void][Win]::SetProcessDPIAware()
$p = Get-Process victory -ErrorAction SilentlyContinue | Where-Object MainWindowHandle -ne 0 | Select-Object -First 1
if (-not $p) { throw 'The game window is not open' }
$r = New-Object Win+RECT
[void][Win]::GetClientRect($p.MainWindowHandle, [ref]$r)
$o = New-Object Win+POINT
[void][Win]::ClientToScreen($p.MainWindowHandle, [ref]$o)
$w = ($r.R - $r.L) - (($r.R - $r.L) % 2); $h = ($r.B - $r.T) - (($r.B - $r.T) % 2)

& $ffmpeg -hide_banner -loglevel error -y -f gdigrab -framerate 30 -offset_x $o.X -offset_y $o.Y -video_size "${w}x${h}" -t $Seconds -i desktop `
    -c:v libx264 -preset ultrafast -crf 18 -pix_fmt yuv420p "$out.mp4"
# Every 3rd frame, 640 wide, 5 across.
& $ffmpeg -hide_banner -loglevel error -y -i "$out.mp4" -vf "select='not(mod(n\,3))',scale=640:-2,tile=5x6" -frames:v 1 "$out-sheet.png"
# Consecutive-frame differences, averaged over the clip and amplified 6x.
& $ffmpeg -hide_banner -loglevel error -y -i "$out.mp4" -vf "tblend=all_mode=difference,tmix=frames=$([int]($Seconds * 30) - 1),eq=contrast=6:brightness=0.0,scale=960:-2" -frames:v 1 -update 1 "$out-flicker.png"
Write-Host "Clip: $out.mp4"
Write-Host "Sheet: $out-sheet.png"
Write-Host "Flicker map: $out-flicker.png"
