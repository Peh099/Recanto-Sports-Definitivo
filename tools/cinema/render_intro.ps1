param(
    [Parameter(Mandatory=$true)][string]$Godot,
    [Parameter(Mandatory=$true)][string]$Ffmpeg,
    
    [string]$RenderedMaster
)
$ErrorActionPreference = 'Stop'
$repo = (Resolve-Path (Join-Path $PSScriptRoot '../..')).Path
$master = Join-Path $env:TEMP 'recanto-quadra-master.avi'
$score = Join-Path $env:TEMP 'recanto-contraluz-score.wav'
$audioMaster = Join-Path $env:TEMP 'recanto-contraluz-mix.wav'
$film = Join-Path $repo 'game/ui/boot/films/recanto_sports_intro.ogv'
$encoded = Join-Path $env:TEMP 'recanto-contraluz-encoded.ogv'
$preview = Join-Path $env:TEMP 'recanto-sports-em-jogo.mp4'
if ($RenderedMaster) {
    $master = (Resolve-Path -LiteralPath $RenderedMaster).Path
} else {
    $renderLog = & $Godot --path $repo --rendering-method gl_compatibility --resolution 1920x1080 --fixed-fps 30 --write-movie $master --quit-after 365 res://tools/cinema/quadra_intro.tscn
    $renderLog | Write-Output
    if ($LASTEXITCODE -ne 0 -or -not ($renderLog -match '360 frames at 30 FPS')) {
        throw 'O render precisa conter os 360 quadros antes da exportação.'
    }
}
$music = Join-Path $repo 'game/audio/musica/menu_house_groove.ogg'
$bounce = Join-Path $repo 'game/basketball/audio/bounce.ogg'
$swish = Join-Path $repo 'game/basketball/audio/score.ogg'
$swing = Join-Path $repo 'game/sfx/whoosh/swing_2.mp3'
$mix = '[0:a]volume=0.72,afade=t=in:d=0.10,afade=t=out:st=11:d=1[m];[1:a]volume=0.40,adelay=505:all=1[b];[1:a]volume=0.40,adelay=1099:all=1[c];[2:a]volume=0.36,adelay=2550:all=1[s];[3:a]volume=0.35,adelay=3210:all=1[r];[3:a]volume=0.40,adelay=7395:all=1[v];[m][b][c][s][r][v]amix=inputs=6:duration=first:normalize=0,alimiter=limit=0.94[audio]'
& $Ffmpeg -hide_banner -y -i $music -i $bounce -i $swish -i $swing -filter_complex $mix -map '[audio]' -t 12 -c:a pcm_s16le $audioMaster
if ($LASTEXITCODE -ne 0) { throw 'Soundtrack mix failed.' }
& $Ffmpeg -hide_banner -y -i $master -i $audioMaster -map 0:v:0 -map 1:a:0 -t 12 -c:v libtheora -q:v 7 -pix_fmt yuv420p -c:a libvorbis -q:a 5 $encoded
if ($LASTEXITCODE -ne 0) { throw 'Game video encoding failed.' }
Move-Item -LiteralPath $encoded -Destination $film -Force
& $Ffmpeg -hide_banner -y -i $master -i $audioMaster -map 0:v:0 -map 1:a:0 -t 12 -c:v libx264 -crf 17 -preset fast -pix_fmt yuv420p -c:a aac -b:a 192k -movflags +faststart $preview
if ($LASTEXITCODE -ne 0) { throw 'Preview encoding failed.' }
Write-Output "Game film: $film"
Write-Output "Preview: $preview"

