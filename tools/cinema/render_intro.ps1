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
& $Godot --path $repo --rendering-method gl_compatibility --resolution 1920x1080 --fixed-fps 30 --write-movie $master --quit-after 750 res://tools/cinema/recanto_film.tscn
if ($LASTEXITCODE -ne 0) { throw 'Cinematic render failed.' }
$voice = Join-Path $repo 'game/ui/boot/recanto_logo_intro.ogg'
$music = Join-Path $repo 'game/audio/musica/vestiario_beat.ogg'
$mix = '[1:a]atrim=0:2.85,asetpts=PTS-STARTPTS,volume=0.9,afade=t=out:st=2.65:d=0.2,adelay=18000|18000[voice];[2:a]atrim=0:23.2,asetpts=PTS-STARTPTS,volume=0.14,afade=t=in:st=0:d=0.7,afade=t=out:st=17.4:d=5.8[bed];[bed][voice]amix=inputs=2:duration=longest:normalize=0[audio]'
& $Ffmpeg -hide_banner -y -i $master -i $voice -i $music -filter_complex $mix -map 0:v:0 -map '[audio]' -t 23.2 -c:v libtheora -q:v 8 -pix_fmt yuv420p -c:a libvorbis -q:a 4 $encoded
if ($LASTEXITCODE -ne 0) { throw 'Game video encoding failed.' }
Move-Item -LiteralPath $encoded -Destination $film -Force
& $Ffmpeg -hide_banner -y -i $film -c:v libx264 -crf 18 -preset fast -c:a aac -b:a 160k -movflags +faststart $preview
if ($LASTEXITCODE -ne 0) { throw 'Preview encoding failed.' }
Write-Output "Game film: $film"
Write-Output "Preview: $preview"
