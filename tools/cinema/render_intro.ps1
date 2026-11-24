param(
    [Parameter(Mandatory=$true)][string]$Godot,
    [Parameter(Mandatory=$true)][string]$Ffmpeg
)
$ErrorActionPreference = 'Stop'
$repo = (Resolve-Path (Join-Path $PSScriptRoot '../..')).Path
$master = Join-Path $env:TEMP 'recanto-film-master.avi'
$film = Join-Path $repo 'game/ui/boot/films/recanto_sports_intro.ogv'
$encoded = Join-Path $env:TEMP 'recanto-film-encoded.ogv'
$preview = Join-Path $env:TEMP 'recanto-sports-intro.mp4'
& $Godot --path $repo --rendering-method gl_compatibility --resolution 1920x1080 --fixed-fps 30 --write-movie $master --quit-after 540 res://tools/cinema/recanto_film.tscn
if ($LASTEXITCODE -ne 0) { throw 'Cinematic render failed.' }
$voice = Join-Path $repo 'game/ui/boot/recanto_logo_intro.ogg'
$music = Join-Path $repo 'game/audio/musica/vestiario_beat.ogg'
$mix = '[1:a]atrim=0:2.85,asetpts=PTS-STARTPTS,volume=0.9,afade=t=out:st=2.65:d=0.2,adelay=11600|11600[voice];[2:a]atrim=0:16.8,asetpts=PTS-STARTPTS,volume=0.14,afade=t=in:st=0:d=0.7,afade=t=out:st=11.0:d=5.8[bed];[bed][voice]amix=inputs=2:duration=longest:normalize=0[audio]'
$mix = $mix.Replace('[1:a]','[0:a]').Replace('[2:a]','[1:a]').Replace('[audio]',',aresample=48000:async=1:first_pts=0,asetpts=N/SR/TB[audio]')
$audioMaster = Join-Path $env:TEMP 'recanto-film-sports-audio.wav'
& $Ffmpeg -hide_banner -y -i $voice -i $music -filter_complex $mix -map '[audio]' -t 16.8 -c:a pcm_s16le $audioMaster
if ($LASTEXITCODE -ne 0) { throw 'Soundtrack render failed.' }
& $Ffmpeg -hide_banner -y -i $master -i $audioMaster -map 0:v:0 -map 1:a:0 -t 16.8 -c:v libtheora -q:v 8 -pix_fmt yuv420p -c:a libvorbis -q:a 4 $encoded
if ($LASTEXITCODE -ne 0) { throw 'Game video encoding failed.' }
Move-Item -LiteralPath $encoded -Destination $film -Force
& $Ffmpeg -hide_banner -y -i $film -c:v libx264 -crf 18 -preset fast -c:a aac -b:a 160k -movflags +faststart $preview
if ($LASTEXITCODE -ne 0) { throw 'Preview encoding failed.' }
Write-Output "Game film: $film"
Write-Output "Preview: $preview"
