# Capture the app window each time memeScreens.m or demoGif.m asks for a shot.
# The MATLAB side writes ready-<i>.txt into the folder; this script answers with
# shot-<i>.png, a PrintWindow capture of the app window cropped to its visible
# frame. The window is the visible top-level window titled $Title that belongs
# to a MATLAB process (a browser tab with the same title is ignored).
# Usage: pwsh grabWindow.ps1 -Folder <dir> [-Count 3]
param(
    [Parameter(Mandatory)] [string] $Folder,
    [int] $Count = 3,
    [string] $Title = "Xmas, Ymas, Zmas",
    [int] $TimeoutSeconds = 240
)

Add-Type -AssemblyName System.Drawing
Add-Type @"
using System;
using System.Text;
using System.Collections.Generic;
using System.Runtime.InteropServices;
public static class Win {
    [StructLayout(LayoutKind.Sequential)] public struct RECT { public int Left, Top, Right, Bottom; }
    public delegate bool EnumProc(IntPtr h, IntPtr l);
    [DllImport("user32.dll")] static extern bool EnumWindows(EnumProc f, IntPtr l);
    [DllImport("user32.dll", CharSet = CharSet.Unicode)] static extern int GetWindowText(IntPtr h, StringBuilder s, int n);
    [DllImport("user32.dll")] static extern bool IsWindowVisible(IntPtr h);
    [DllImport("user32.dll")] public static extern uint GetWindowThreadProcessId(IntPtr h, out uint pid);
    [DllImport("user32.dll")] public static extern bool GetWindowRect(IntPtr h, out RECT r);
    [DllImport("user32.dll")] public static extern bool PrintWindow(IntPtr h, IntPtr hdc, uint flags);
    [DllImport("dwmapi.dll")] public static extern int DwmGetWindowAttribute(IntPtr h, int attr, out RECT r, int size);
    [DllImport("user32.dll")] public static extern bool SetProcessDPIAware();
    public static List<IntPtr> ByTitle(string title) {
        var found = new List<IntPtr>();
        EnumWindows((h, l) => {
            var sb = new StringBuilder(512);
            GetWindowText(h, sb, 512);
            if (IsWindowVisible(h) && sb.ToString() == title) found.Add(h);
            return true;
        }, IntPtr.Zero);
        return found;
    }
}
"@
[Win]::SetProcessDPIAware() | Out-Null

function Find-AppWindow {
    foreach ($h in [Win]::ByTitle($Title)) {
        $procId = 0
        [Win]::GetWindowThreadProcessId($h, [ref] $procId) | Out-Null
        $p = Get-Process -Id $procId -ErrorAction SilentlyContinue
        if ($p -and $p.ProcessName -match 'MATLAB') { return $h }
    }
    return [IntPtr]::Zero
}

$started = Get-Date
$deadline = $started.AddSeconds($TimeoutSeconds)
$h = [IntPtr]::Zero
for ($i = 1; $i -le $Count; $i++) {
    # Only a ready file written after this script started counts; one left
    # from an earlier run must not trigger a capture.
    $ready = Join-Path $Folder "ready-$i.txt"
    while (-not ((Test-Path $ready) -and (Get-Item $ready).LastWriteTime -ge $started)) {
        if ((Get-Date) -gt $deadline) { throw "timed out waiting for $ready" }
        Start-Sleep -Milliseconds 20
    }
    if ($h -eq [IntPtr]::Zero) {
        $look = (Get-Date).AddSeconds(15)
        while (($h = Find-AppWindow) -eq [IntPtr]::Zero -and (Get-Date) -lt $look) {
            Start-Sleep -Milliseconds 200
        }
        if ($h -eq [IntPtr]::Zero) { throw "no MATLAB window titled '$Title'" }
    }
    $outer = New-Object Win+RECT
    $frame = New-Object Win+RECT
    [Win]::GetWindowRect($h, [ref] $outer) | Out-Null
    [Win]::DwmGetWindowAttribute($h, 9, [ref] $frame, 16) | Out-Null   # DWMWA_EXTENDED_FRAME_BOUNDS
    $bmp = New-Object System.Drawing.Bitmap ($outer.Right - $outer.Left), ($outer.Bottom - $outer.Top)
    $g = [System.Drawing.Graphics]::FromImage($bmp)
    $hdc = $g.GetHdc()
    [Win]::PrintWindow($h, $hdc, 2) | Out-Null                         # PW_RENDERFULLCONTENT
    $g.ReleaseHdc($hdc)
    $g.Dispose()
    $crop = New-Object System.Drawing.Rectangle ($frame.Left - $outer.Left), ($frame.Top - $outer.Top), ($frame.Right - $frame.Left), ($frame.Bottom - $frame.Top)
    $shot = $bmp.Clone($crop, $bmp.PixelFormat)
    $tmp = Join-Path $Folder "shot-$i.tmp.png"
    $shot.Save($tmp, [System.Drawing.Imaging.ImageFormat]::Png)
    $shot.Dispose()
    $bmp.Dispose()
    Move-Item -Force $tmp (Join-Path $Folder "shot-$i.png")
    if ($i -eq 1 -or $i -eq $Count) { "captured $i ($($crop.Width) x $($crop.Height))" }
}
