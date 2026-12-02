# Intro definitiva (abertura atual)

O filme de abertura (`game/ui/boot/films/recanto_sports_intro.ogv`, tocado por `game/ui/recanto/film_intro.gd`) agora é o vídeo pronto `intro_definitiva.mp4` (10 s, 24 fps, com som próprio), convertido e mixado por `mixar_intro_definitiva.py`:

```bash
uv run --with numpy python -I tools/cinema/mixar_intro_definitiva.py caminho/intro_definitiva.mp4 --ffmpeg caminho/ffmpeg
```

O script mistura a voz "Recanto Sports... to the game... tã nam nam" (`game/ui/boot/recanto_logo_intro.ogg`) no som do vídeo: o fundo sobe para -21 LUFS e, depois do último quadro, repete o último compasso (117 BPM) sob o "tã nam nam" e some logo depois; a voz passa por passa-altas, corte de graves-médios, presença, compressão e uma sala curta; "Recanto Sports... to the game" toca durante o golfe e o vôlei, e o primeiro "tã" cai no tempo `HIT_AT` (10,55 s), o mesmo `VOICE_HIT_AT` em que o nome bate no cartão de "pressione para iniciar"; o fundo abaixa 6 dB sob a voz e a mixagem final fica em ~-19 LUFS com limitador em -1,5 dBFS. O filme é cortado no quadro 232 (`HOLD_FRAME`), com a bola de vôlei ainda no ar antes da rede (ela toca a fita no 234); o som do vídeo para no mesmo ponto, e a imagem segura esse quadro enquanto a voz termina sob o cartão. Na cesta do basquete, o vídeo desenha a bola na frente do aro (quadros 35–38); `cesta_intro_definitiva.py <quadros>` recompõe esses quadros com a borda da frente do aro e a rede do quadro 31 (mesma câmera, bola ainda acima) por cima da bola, para ela entrar na cesta. Rode-o nos quadros ampliados antes do `mixar_intro_definitiva.py --frames`. O vídeo original é 1280x720: os quadros são ampliados 2x pelo Real-ESRGAN (`realesrgan-ncnn-vulkan`, modelo `realesr-animevideov3`, roda na GPU via Vulkan) e passados com `--frames`; o script os reduz para 1920x1080 com Lanczos e codifica em Theora q9 (~16 MB). Os comandos estão no cabeçalho do script. O FFmpeg precisa ter libtheora e libvorbis (o binário do pacote `imageio-ffmpeg` tem os dois). Os sons de lance por cima (`CUES`) e o atleta do jogador desenhado sobre o filme ficaram só no filme antigo, abaixo: o vídeo novo já traz os sons e os atletas.

O fundo do cartão de "pressione para iniciar" é a cortada do próprio vídeo no alto do salto (quadro 225, que o vídeo repete no 226: mãos e pés sem borrão de movimento; rede à direita). Uma imagem parada mostra o que o movimento esconde, e o que a IA inventa ali tem cara de imagem gerada: o cartão mistura o modelo geral `realesrgan-x4plus` (x4, 55%) com Lanczos + nitidez CAS do quadro original (45%). Grave com `--card game/ui/boot/films/recanto_intro_cartao.png --card-from <quadro 0225 ampliado com realesrgan-x4plus>`; o título fica à direita, sobre a rede. A praia renderizada antiga (`recanto_intro_final.png` e o atleta do jogador desenhado por cima, `recanto_intro_final_atleta.res`) não é mais usada pela abertura.

# Seis esportes (abertura anterior)

O filme de abertura do jogo (`game/ui/boot/films/recanto_sports_intro.ogv`, tocado por `game/ui/recanto/film_intro.gd`) é filmado **dentro dos próprios jogos**: cada arena real é aberta, o HUD, os nomes e as ajudas de mira são escondidos, e um lance é encenado com o código do jogo, com o avatar do jogador em quadra.

| Esporte | Arena | Lance | Como acontece |
|---|---|---|---|
| Basquete | Quadra Urbana | corrida e enterrada | encenada passo a passo, como em `tools/verificar_basquete_enterrada.gd` |
| Tênis | Quadra Recanto | direita no rali | o computador joga pelos dois lados (`smoke`) |
| Vôlei | Praia do Pôr do Sol | cortada | todos os assentos como bots |
| Futebol | Estádio | chute e gol | `autoplay` nos dois times |
| Sinuca | Salão | quebra | a escolha da própria CPU do jogo |
| Golfe | Morro do Recanto | drive do primeiro tee | `autoplay` |

**O atleta do jogador é desenhado ao vivo.** No vídeo, o avatar do jogador só projeta a sombra (fica invisível). Para cada quadro, `intro_esportes.gd` grava a câmera, a posição do avatar e a pose de cada osso do rig. O resultado vai para `game/ui/boot/films/recanto_sports_intro_atleta.res`, junto com o sol de cada arena. Na abertura, `game/ui/recanto/intro_atleta.gd` cria o avatar com o visual atual do perfil ativo (`avatar_look.gd local_look`) numa view transparente sobre o vídeo e aplica essa pose e essa câmera. Quem troca o visual vê o novo já na próxima abertura, sem regravar nada. Os limites são dois: o atleta fica sempre na frente do cenário e, com proporções muito diferentes, a mão pode não tocar a bola exatamente.

O cartão de título usa a mesma técnica: `titulo_still.gd -- <pasta> atleta view=180,3.6,-0.35,-0.9` renderiza a praia ao pôr do sol sem o atacante (`game/ui/boot/films/recanto_intro_final.png`) e grava a pose da cortada (braço direito batendo a bola de cima para baixo, visto pelo lado direito) em `recanto_intro_final_atleta.res`. O jogo desenha o avatar do jogador por cima.

Tudo é gravado em 1920x1080 a 30 quadros por segundo de tempo de jogo. Cada esporte fica com 58 quadros, que são 4 tempos de `eletrofunk_menu.ogg` a 124 BPM, então os cortes caem no compasso. O título entra em 11,6 s, no tempo forte seguinte, enquanto os dois últimos compassos soam por baixo. O filme não tem HUD por cima.

```powershell
./tools/cinema/render_intro_esportes.ps1 -Godot 'caminho/Godot_console.exe' -Ffmpeg 'caminho/ffmpeg.exe'
```

`intro_esportes.gd` grava os quadros e `manifesto.json` em `-Frames` (padrão `%TEMP%/recanto_intro_esportes`). O manifesto traz, por esporte, o quadro onde o corte começa (`LEAD` quadros antes do lance). O áudio é só a trilha `eletrofunk_menu.ogg` e a voz "Recanto Sports... to the game" (`game/ui/boot/recanto_logo_intro.ogg`): "Recanto Sports" cai na entrada do título e a música baixa sob a voz. O filme não tem sons de jogo: eles tocam por cima no jogo, em `film_intro.gd` (`CUES`: cada lance no quadro em que acontece, um whoosh em cada corte branco e o impacto do título), com os sons de `game/audio/sfx/` (`tools/audio/gerar_sfx.py`) e os gravados do basquete. Refilmando um esporte, confira os quadros dos lances em `CUES`. `-SkipRender` reaproveita quadros já gravados. A janela do Godot precisa ter pelo menos 1920x1080. Com escala do Windows acima de 100%, a imagem renderizada é maior e é reduzida com Lanczos. O vídeo do jogo só é substituído depois de uma codificação bem-sucedida, e a prévia sai em `%TEMP%/recanto-seis-esportes.mp4`.

Para filmar um esporte só: `godot --path . --windowed --resolution 1920x1080 --fixed-fps 30 -s res://tools/cinema/intro_esportes.gd -- <pasta> golfe`.

`tools/captura_abertura.gd` confere a reprodução (um quadro por esporte, o título e a entrada no menu).

## O lance do futebol

O gol só entra no filme se o goleiro adversário ficar **dentro do gol durante o corte inteiro** (quadril entre as traves, perto da linha, de pé, sem mergulho), se o chute sair de **pelo menos 8 m** do gol e se **ninguém** estiver colado no atacante (2 m) ou na linha entre ele e o gol. Um gol que não passa é descartado e a partida segue até o próximo; o log diz o motivo (`goleiro: [...]`, `gol de perto demais`). As constantes `KEEPER_*`, `KICK_MIN_DISTANCE`, `LANE_*` e `STRIKER_ROOM` de `intro_esportes.gd` controlam isso.

## Refilmar um esporte só

Filmar um esporte só (`... intro_esportes.gd -- <pasta> futebol`) já troca apenas o trecho dele em `recanto_sports_intro_atleta.res`: os outros esportes mantêm a parte que está no jogo. Para o vídeo:

1. Extraia os quadros do filme atual **pelo Godot**: `godot --path . --windowed --resolution 1280x720 --fixed-fps 30 -s res://tools/cinema/quadros_do_filme.gd -- <quadros>`. Não use o FFmpeg para decodificar o `.ogv`: o decodificador Theora dele borra blocos de cor depois de cada flash branco, e recodificar grava essas manchas nos outros esportes. O quadro `N+1` da pasta é o quadro `N` do filme (o Godot entrega a textura um quadro depois).
2. Monte a sequência: quadros antigos até o início do corte (esporte `i` da ordem começa em `i × 58`), os 58 quadros novos a partir do `corte` do manifesto com `fade=t=in:st=0:d=0.13:color=white`, e o resto dos quadros antigos.
3. Codifique com o áudio do filme atual copiado: `ffmpeg -framerate 30 -i <seq>/%04d.png -i recanto_sports_intro.ogv -map 0:v -map 1:a -vf format=yuv420p -c:v libtheora -b:v 16M -c:a copy -shortest <novo>.ogv`, confira com `quadros_do_filme.gd` e `tools/captura_intro_esportes.gd` e só então substitua o arquivo do jogo.

# Da quadra à praia (master anterior)

Master de 30 segundos usando o modelo e o rig do próprio jogo. A direção foi refeita independentemente de `abertura.gd`: preparação e detalhes do atleta, drible, retrato, arremesso, cesta, pegada da raquete, saque, contato nas cordas, levantamento, ataque, bola em suspensão e marca. Sem chegada à quadra, apresentação em fila, legendas dos esportes, HUD ou simulação de uma partida.

## Direção e recursos

- Cenário noturno construído para os planos, luz principal neutra e contraluzes coral, menta e lavanda da identidade do jogo.
- Render offline com enquadramento panorâmico e iluminação ajustada para cada cenário.
- Modelo `atleta_corpo.scn` instanciado por `avatar_look.gd`, preservando roupas, textura, rosto, ossos e dedos. Poses e câmeras são dirigidas pelo tempo do filme.
- Materiais e geometrias próprios para os closes da bola, raquete e cesta; pegada alinhada à superfície da mão; bola projetada para fora do volume da cabeça e do tronco.
- Trilha instrumental original e determinística em `score.py`, misturada com efeitos já existentes no projeto. A voz e os chamados da abertura anterior não são usados.

## Arquivos

`recanto_film.gd` e `recanto_film.tscn` são o master. `film_art.gd` contém cenário, iluminação e equipamentos de produção. O jogo apenas decodifica `game/ui/boot/films/recanto_sports_intro.ogv` com `film_intro.gd`; o custo do render cinematográfico não é levado para o jogador.

```powershell
./tools/cinema/render_intro.ps1 -Godot 'caminho/Godot_console.exe' -Ffmpeg 'caminho/ffmpeg.exe' -Python 'caminho/python.exe'
```

Python precisa de NumPy. FFmpeg precisa de `libtheora`, `libvorbis` e `libx264`. O script grava um AVI Full HD a 30 FPS e uma trilha WAV contínua. Só substitui o vídeo do jogo depois da codificação bem-sucedida. A prévia MP4 de maior qualidade sai diretamente do master em `%TEMP%/recanto-sports-da-quadra-a-praia.mp4`.

## Revisão

Execute o master com `-- --storyboard-only <pasta-existente>` para revisar os 12 planos. `-- --intro-stills <pasta-existente>` captura os planos durante a gravação completa. O master registra a menor distância da bola aos volumes do corpo nos planos de contato.

`tools/captura_abertura.gd` verifica a reprodução da montagem distribuída, cartão final e entrada no menu. Com `--skip`, verifica o botão de pular e o ajuste da proporção em outra resolução.

A montagem usa os prédios da quadra Urbana, o cenário Jardim Murado com uma superfície de tênis e a Praia do Pôr do Sol. Todos os planos são renderizados em 3D com os recursos do projeto.
