# Build the 1920x1080 social video from demoGif frames: a caption column on the
# left (the meme caption that follows the tree, three lines of the tree's MATLAB
# code, and "Made with MATLAB"), the app on the right, the cycle repeated so it
# loops in players that do not loop.
#
# Capture the frames first (Windows desktop session):
#   pwsh dev/grabWindow.ps1 -Folder <frames> -Count 288 -TimeoutSeconds 900
#   demoGif("", "<frames>", FPS=30, Hold=2.2, FigureSize=[1296 1000], CodePane=false, Gif=false)
# Then:
#   pwsh dev/linkedinVideo.ps1 -Frames <frames> -Out zmas-tree-linkedin.mp4
param(
    [Parameter(Mandatory)] [string] $Frames,
    [Parameter(Mandatory)] [string] $Out,
    [double] $Hold = 2.2,          # must match demoGif
    [double] $Move = 1.0,          # must match demoGif
    [int] $Fps = 30,
    [int] $Loops = 3
)
$ErrorActionPreference = "Stop"

$work = Join-Path ([System.IO.Path]::GetTempPath()) ("zmas-li-" + [guid]::NewGuid())
New-Item -ItemType Directory $work | Out-Null
try {
    # drawtext reads text from files, so commas and colons need no escaping.
    $texts = [ordered]@{
        capX   = "Xmas Tree"
        capY   = "Ymas Tree"
        capZ   = "Zmas Tree"
        sub1   = "A Christmas tree made of"
        sub2   = "equations, pointed along x, y, z."
        label  = "The tree is MATLAB code"
        code1  = "s = mod(N*h, 1);"
        code2  = "r = R*(1 - h).*(1 - 0.38*s).*tips;"
        code3  = "golden = pi*(3 - sqrt(5));"
        made   = "Made with MATLAB"
        url1   = "github.com/nothans/"
        url2   = "Xmas-Ymas-Zmas-for-MATLAB"
    }
    foreach ($k in $texts.Keys) {
        [System.IO.File]::WriteAllText((Join-Path $work "$k.txt"), $texts[$k])
    }
    # ffmpeg runs inside $work, so every path in the filter graph is relative
    # and free of the drive-letter colon the filter parser would split on.
    foreach ($font in "segoeuib.ttf", "segoeui.ttf", "consola.ttf") {
        Copy-Item (Join-Path $env:WINDIR "Fonts\$font") $work
    }
    $f = { param($name) "$name.txt" }
    $bold = "segoeuib.ttf"
    $reg = "segoeui.ttf"
    $mono = "consola.ttf"

    # Caption switches halfway through each move, with a 0.3 s crossfade.
    $s1 = $Hold + 0.35
    $s2 = 2 * $Hold + $Move + 0.35
    $s3 = 3 * $Hold + 2 * $Move + 0.35
    $h = 0.15
    $inv = { param($x) [string]::Format([cultureinfo]::InvariantCulture, "{0:0.###}", $x) }
    $aX = "clip(($(& $inv ($s1 + $h))-t)/0.3\,0\,1)+clip((t-$(& $inv ($s3 - $h)))/0.3\,0\,1)"
    $aY = "min(clip((t-$(& $inv ($s1 - $h)))/0.3\,0\,1)\,clip(($(& $inv ($s2 + $h))-t)/0.3\,0\,1))"
    $aZ = "min(clip((t-$(& $inv ($s2 - $h)))/0.3\,0\,1)\,clip(($(& $inv ($s3 + $h))-t)/0.3\,0\,1))"

    $x0 = 56
    $dt = {
        param($name, $font, $size, $y, $color, $alpha = "1")
        "drawtext=fontfile=${font}:textfile='$(& $f $name)':fontsize=${size}:fontcolor=${color}:x=${x0}:y=${y}:alpha='$alpha'"
    }
    $filters = @(
        "[0:v]crop=1296:1000:1:31,scale=1400:1080:flags=lanczos[app]",
        "color=c=white:s=1920x1080:r=${Fps}[bg]",
        ("[bg][app]overlay=520:0:shortest=1," +
         "drawbox=x=519:y=0:w=1:h=1080:color=0xDCDCDC:t=fill," +
         "drawbox=x=44:y=650:w=436:h=128:color=0xF3F3F3:t=fill")
    ) -join ";"
    $text = @(
        (& $dt "capX" $bold 92 300 "0x111111" $aX),
        (& $dt "capY" $bold 92 300 "0x111111" $aY),
        (& $dt "capZ" $bold 92 300 "0x111111" $aZ),
        (& $dt "sub1" $reg 32 440 "0x4A4A4A"),
        (& $dt "sub2" $reg 32 482 "0x4A4A4A"),
        (& $dt "label" $bold 26 606 "0x111111"),
        (& $dt "code1" $mono 22 668 "0x111111"),
        (& $dt "code2" $mono 22 706 "0x111111"),
        (& $dt "code3" $mono 22 744 "0x111111"),
        (& $dt "made" $bold 40 900 "0xB0151F"),
        (& $dt "url1" $reg 26 962 "0x4A4A4A"),
        (& $dt "url2" $reg 26 996 "0x4A4A4A")
    ) -join ","
    $graph = "$filters,$text,format=yuv420p[v]"

    $cycle = Join-Path $work "cycle.mp4"
    $Frames = (Resolve-Path $Frames).Path
    $Out = [System.IO.Path]::GetFullPath($Out)
    Push-Location $work
    & ffmpeg -hide_banner -loglevel error -y -framerate $Fps -start_number 1 -i (Join-Path $Frames "shot-%d.png") `
        -filter_complex $graph -map "[v]" -r $Fps -c:v libx264 -preset slow -crf 17 -movflags +faststart $cycle
    if ($LASTEXITCODE -ne 0) { throw "ffmpeg failed composing the cycle" }
    & ffmpeg -hide_banner -loglevel error -y -stream_loop ($Loops - 1) -i $cycle -c copy -movflags +faststart $Out
    if ($LASTEXITCODE -ne 0) { throw "ffmpeg failed repeating the cycle" }
    & ffprobe -v error -show_entries stream=width,height,r_frame_rate,nb_frames -show_entries format=duration,size -of default=nw=1 $Out
}
finally {
    Pop-Location -ErrorAction SilentlyContinue
    Remove-Item -Recurse -Force $work -Confirm:$false
}
