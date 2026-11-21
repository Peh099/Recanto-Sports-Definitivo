# Abertura cinematográfica

O jogo reproduz `game/ui/boot/films/recanto_sports_intro.ogv`: vídeo Theora/Vorbis em 1920 × 1080, 30 FPS, com aproximadamente 23 segundos. A reprodução fica em `game/ui/recanto/film_intro.gd`, sem instanciar partidas ou os nove personagens.

O master editável é `recanto_film.tscn` / `recanto_film.gd`. Ele reutiliza os modelos, roupas, acessórios, materiais, gestos e marca do jogo, com uma montagem própria: chegada dos nove atletas pelo acesso da Quadra do Recanto, drible, saque de tênis, ataque de vôlei, arremesso e apresentação do elenco. Os métodos de palco da abertura antiga permanecem como recursos de produção; não são carregados pela nova intro.

Para regenerar, informe os executáveis locais:

```powershell
./tools/cinema/render_intro.ps1 -Godot 'caminho/Godot_console.exe' -Ffmpeg 'caminho/ffmpeg.exe'
```

O script grava um AVI temporário, monta a trilha com os áudios existentes e exporta o OGV utilizado pelo jogo. Uma prévia MP4 é salva em `%TEMP%/recanto-sports-intro.mp4`. FFmpeg precisa dos encoders `libtheora`, `libvorbis` e `libx264`.

Para capturas de revisão, acrescente `-- --intro-stills <pasta-existente>` à execução do master. Para verificar o fluxo completo de reprodução e entrada no menu, execute `tools/captura_abertura.gd` com uma pasta de saída como argumento.
