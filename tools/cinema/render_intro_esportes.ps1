# "SEIS ESPORTES": renders the opening film from the games themselves.
#
#   ./tools/cinema/render_intro_esportes.ps1 -Godot 'caminho/Godot_console.exe' -Ffmpeg 'caminho/ffmpeg.exe'
#
# 1. tools/cinema/intro_esportes.gd shoots each sport's highlight inside its
#    real arena (1920x1080, 30 fps of game time) into -Frames, with
#    manifesto.json: per sport the first frame of its cut and its sound cues.
#    -SkipRender reuses frames already there.
# 2. FFmpeg cuts 58 frames per sport (four beats of eletrofunk_menu.ogg at
#    124 BPM), a short white flash on every cut, holds the last frame for two
#    bars under the title card, and lays the track (from bar 4, the full
#    groove) with the voice "Recanto Sports... to the game" on the title.
# 3. Only after a successful encode the game's film is replaced:
#    game/ui/boot/films/recanto_sports_intro.ogv (Theora 1080p, 16 Mbps:
#    about 30 MB, kept in git without LFS). An MP4
#    preview goes to %TEMP%/recanto-seis-esportes.mp4.
param(
    [Parameter(Mandatory=$true)][string]$Godot,
    [Parameter(Mandatory=$true)][string]$Ffmpeg,
    [string]$Frames = (Join-Path $env:TEMP 'recanto_intro_esportes'),
    [switch]$SkipRender
)
$ErrorActionPreference = 'Stop'
$repo = (Resolve-Path (Join-Path $PSScriptRoot '../..')).Path
# The volleyball spike closes the film (the title card is the beach spike).
$order = @('basquete', 'tenis', 'futebol', 'sinuca', 'golfe', 'volei')
$fps = 30
$cut = 58                      # frames per sport (must match CUT_FRAMES)
$bar = 4 * 60.0 / 124.0        # one bar of the track, in seconds
$musicStart = 4 * $bar         # bar 4: the intro is over, the groove is full
$tail = 2 * $bar               # the title card lands on the next downbeat
$body = $order.Count * $cut / $fps
$length = $body + $tail

if (-not $SkipRender) {
    New-Item -ItemType Directory -Force -Path $Frames | Out-Null
    $log = & $Godot --path $repo --windowed --resolution 1920x1080 --fixed-fps $fps -s res://tools/cinema/intro_esportes.gd -- $Frames 2>&1
    $log | Where-Object { $_ -match 'INTRO_ESPORTES' } | Write-Output
    foreach ($sport in $order) {
        if (-not ($log -match "INTRO_ESPORTES $sport OK")) { throw "O plano de $sport não foi filmado." }
    }
}
$manifest = Get-Content -Raw -Encoding UTF8 (Join-Path $Frames 'manifesto.json') | ConvertFrom-Json


$inputs = New-Object System.Collections.Generic.List[string]
$video = New-Object System.Collections.Generic.List[string]
for ($i = 0; $i -lt $order.Count; $i++) {
    $sport = $order[$i]
    $start = [int]$manifest.$sport.corte
    $inputs.AddRange([string[]]@('-framerate', "$fps", '-start_number', "$start", '-i', (Join-Path (Join-Path $Frames $sport) '%04d.png')))
    $look = if ($i -eq 0) { 'fade=t=in:st=0:d=0.25:color=black' } else { 'fade=t=in:st=0:d=0.13:color=white' }
    $hold = if ($i -eq $order.Count - 1) { ",tpad=stop_mode=clone:stop_duration=$([math]::Round($tail, 3))" } else { '' }
    $video.Add("[$($i):v]trim=end_frame=$cut,setpts=PTS-STARTPTS,format=yuv420p,$look$hold[v$i]")
}
$labels = ($order | ForEach-Object -Begin { $n = 0 } -Process { "[v$n]"; $n++ }) -join ''
$video.Add("$($labels)concat=n=$($order.Count):v=1:a=0[video]")

# The voice "Recanto Sports... to the game" (game/ui/boot/recanto_logo_intro.ogg,
# measured in game/ui/recanto/abertura.gd): "Recanto Sports" hits at
# $voiceHit and "to the game" is over by $voiceStop. The hit lands on the
# title card ($body); the music dips under the voice. No game sounds.
$voiceHit = 0.66
$voiceStop = 2.85
$voiceAt = $body - $voiceHit
$dipFrom = [math]::Round($voiceAt, 3)
$dipTo = [math]::Round($voiceAt + $voiceStop, 3)
$music = $order.Count
$inputs.AddRange([string[]]@('-ss', "$([math]::Round($musicStart, 4))", '-i', (Join-Path $repo 'game/audio/musica/eletrofunk_menu.ogg')))
$voice = $music + 1
$inputs.AddRange([string[]]@('-i', (Join-Path $repo 'game/ui/boot/recanto_logo_intro.ogg')))
$audio = New-Object System.Collections.Generic.List[string]
$audio.Add("[$($music):a]atrim=0:$([math]::Round($length, 3)),asetpts=PTS-STARTPTS,volume=0.78,volume='if(between(t,$dipFrom,$dipTo),0.45,1)':eval=frame,afade=t=out:st=$([math]::Round($length - 1.6, 3)):d=1.6[m]")
$audio.Add("[$($voice):a]aformat=sample_rates=44100:channel_layouts=stereo,atrim=0:$voiceStop,afade=t=out:st=$($voiceStop - 0.2):d=0.2,volume=1.0,adelay=$([int][math]::Round($voiceAt * 1000)):all=1[v]")
$audio.Add("[m][v]amix=inputs=2:duration=first:normalize=0,alimiter=limit=0.94[audio]")
$graph = (($video + $audio) -join ';')

$encoded = Join-Path $env:TEMP 'recanto-seis-esportes.ogv'
$preview = Join-Path $env:TEMP 'recanto-seis-esportes.mp4'
$film = Join-Path $repo 'game/ui/boot/films/recanto_sports_intro.ogv'
& $Ffmpeg -hide_banner -v error -y @inputs -filter_complex $graph -map '[video]' -map '[audio]' -t $length -c:v libtheora -b:v 16M -c:a libvorbis -q:a 6 $encoded
if ($LASTEXITCODE -ne 0) { throw 'A codificação do filme falhou.' }
& $Ffmpeg -hide_banner -v error -y @inputs -filter_complex $graph -map '[video]' -map '[audio]' -t $length -c:v libx264 -crf 16 -preset slow -c:a aac -b:a 192k -movflags +faststart $preview
if ($LASTEXITCODE -ne 0) { throw 'A codificação da prévia falhou.' }
Move-Item -LiteralPath $encoded -Destination $film -Force
Write-Output ("Filme do jogo: {0} ({1:N1} s, título em {2:N2} s)" -f $film, $length, $body)
Write-Output "Prévia: $preview"
