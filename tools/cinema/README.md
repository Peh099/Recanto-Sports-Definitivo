# Da quadra à praia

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
