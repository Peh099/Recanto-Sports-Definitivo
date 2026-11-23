# Composes the Recanto Sports electro-funk soundtrack and encodes it to OGG.
#
#   ./tools/musica/compor_trilha.ps1 -Godot 'caminho/Godot_console.exe' -Ffmpeg 'caminho/ffmpeg.exe' [-Faixas eletrofunk_menu,...]
#
# tools/musica/compor_eletrofunk.gd renders every track in code (float32 raw
# channels); this script joins the channels and writes game/audio/musica/*.ogg
# (Vorbis q6, 44.1 kHz stereo). Only replaces a track after it encoded.
param(
    [Parameter(Mandatory=$true)][string]$Godot,
    [Parameter(Mandatory=$true)][string]$Ffmpeg,
    [string[]]$Faixas = @()
)
$ErrorActionPreference = 'Stop'
$repo = (Resolve-Path (Join-Path $PSScriptRoot '../..')).Path
$work = Join-Path $env:TEMP 'recanto-trilha'
New-Item -ItemType Directory -Force $work | Out-Null
# Godot prints engine warnings on stderr (e.g. a track not composed yet); the
# run is judged by COMPOR_OK, not by those messages.
$ErrorActionPreference = 'Continue'
$log = & $Godot --headless --path $repo -s res://tools/musica/compor_eletrofunk.gd -- $work @Faixas 2>&1 | ForEach-Object { "$_" }
$ErrorActionPreference = 'Stop'
$log | Where-Object { $_ -match 'FAIXA|COMPOR|SCRIPT ERROR|Parse Error' } | Write-Output
if (-not ($log -match 'COMPOR_OK')) { throw 'A composição não terminou.' }
foreach ($left in Get-ChildItem $work -Filter '*_L.raw') {
    $name = $left.Name -replace '_L\.raw$', ''
    if ($Faixas.Count -gt 0 -and $name -notin $Faixas) { continue }
    $right = Join-Path $work "${name}_R.raw"
    $encoded = Join-Path $work "$name.ogg"
    & $Ffmpeg -hide_banner -loglevel error -y -f f32le -ar 44100 -ac 1 -i $left.FullName -f f32le -ar 44100 -ac 1 -i $right `
        -filter_complex 'join=inputs=2:channel_layout=stereo' -c:a libvorbis -q:a 6 $encoded
    if ($LASTEXITCODE -ne 0) { throw "Falha ao codificar $name." }
    Move-Item -LiteralPath $encoded -Destination (Join-Path $repo "game/audio/musica/$name.ogg") -Force
    Write-Output "game/audio/musica/$name.ogg"
}
