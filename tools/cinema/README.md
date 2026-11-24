# Intro dos três esportes

Abertura restaurada para a montagem anterior à chegada na quadra: basquete, tênis, vôlei, cesta e apresentação final do elenco e da marca. Não há sequência de entrada dos personagens.

O jogo reproduz `game/ui/boot/films/recanto_sports_intro.ogv`, vídeo Theora/Vorbis em 1920 × 1080, 30 FPS, com 16,8 segundos. `game/ui/recanto/film_intro.gd` mantém o botão de pular, o ajuste de proporção e a entrada no menu, sem carregar a cena de produção durante a reprodução.

O master editável é `recanto_film.tscn` / `recanto_film.gd`. Ele reutiliza os recursos visuais da abertura e os modelos, roupas e gestos do projeto. A sequência de chegada foi removida do master.

```powershell
./tools/cinema/render_intro.ps1 -Godot 'caminho/Godot_console.exe' -Ffmpeg 'caminho/ffmpeg.exe'
```

O script renderiza um AVI temporário e uma trilha WAV contínua antes da codificação final. Só substitui o vídeo do jogo após concluir a exportação. A prévia é salva em `%TEMP%/recanto-sports-intro.mp4`. FFmpeg precisa dos encoders `libtheora`, `libvorbis` e `libx264`.

Para capturas de revisão, acrescente `-- --intro-stills <pasta-existente>` à execução do master. `tools/captura_abertura.gd` verifica os cinco planos, o cartão final e a entrada no menu; com `--skip`, verifica o botão de pular e a proporção da tela.
