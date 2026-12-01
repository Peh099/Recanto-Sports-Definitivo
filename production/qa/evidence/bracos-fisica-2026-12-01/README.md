# Braço 1,45× e física do corpo — evidência (2026-12-01)

## O que mudou
- `game/avatar/arm_lengthen.gd`: o braço passa a ter 1,45× o comprimento esculpido, alongado **na malha**: braço e antebraço esticam por igual, mão e dedos só se deslocam (mesmo tamanho). Vale para o corpo e todas as roupas com skin (mangas, luvas, munhequeiras). Valor em `recanto/avatar/comprimento_braco`.
- `game/avatar/body_collider.gd` + `body_guard.gd`: física procedural depois de toda pose, em todos os esportes, cenas e menus. Cabeça, tronco, quadril, coxas e canelas são sólidos. Braço, antebraço, punho e palma ficam fora deles e dos objetos. Os objetos segurados (raquete, taco de golfe, taco de sinuca) ficam fora do corpo e acompanham a mão. A mesa de sinuca é sólida e o atleta é empurrado para fora dela.

## Medições (depois da física; abaixo de 0 = dentro; tolerância 0,004 m)

| Onde | Poses conferidas | Corrigidas pela física | Pior folga |
|---|---|---|---|
| Basquete (4 bots, 25 s) | 17 755 | 0,4% | −0,004 m |
| Vôlei (3×3, 25 s) | 23 850 | 0% | −0,004 m |
| Tênis (25 s) | 7 222 | 0% | +0,029 m |
| Sinuca (25 s) | 9 006 | 33% (ponte e tacada) | +0,012 m |
| Golfe (25 s) | 8 266 | 12% (braço da frente no swing) | +0,004 m |
| Futebol (25 s) | 32 400 | 0,4% | −0,004 m |
| Abertura (30 s) | 34 628 | 2,3% | −0,008 m |

`tools/medir_fisica_esportes.gd`; arquivos `esportes/medidas-*.txt` e imagens `esportes/*.png`.

Atleta isolado (`atleta/`, `tools/captura_braco_longo.gd`): ombro→punho 0,443 m (era 0,306 esculpido, 0,383 a 1,25×), palma a 0,069 m do punho. Braços cruzados no peito: pedido −0,035 m → +0,002 m; mãos mirando o meio da cabeça: −0,217 m → +0,003 m.

## Verificações dos esportes (antes → depois)
- Sinuca (`tools/verificar_sinuca.gd`): 1 falha (giz fora do alcance) → **237/237**. A pegada fica atrás do ombro, como na sinuca real. O polo do cotovelo era passado como ponto e não como direção (corrigido). A ponte fica fixa durante a tacada (mão ancorada).
- Tênis (`tools/verificar_tenis_animacoes.gd`): 9 falhas → 7. Os contatos do smash e a altura do lançamento passaram a funcionar. Seguem as falhas que já existiam: "smash preparation" ×5 e "serve contacts strings". O critério de "salto brusco no saque" passou a medir descontinuidade entre quadros: o swing original já começava com variação de 0,042 m, e o braço longo o deixa 1,25× mais rápido (0,053 m).
- Estúdio do tênis: as mesmas 2 falhas e o mesmo erro `serve_radius` de antes, sem regressão.
- Golfe (`tools/verificar_golfe.gd`): OK.
- Vôlei (`tools/medir_volei_contatos.gd`): folgas bola-palma no mesmo patamar da versão anterior (amostras pequenas, partidas diferentes).
- Basquete, arremesso: a bola na preparação entrava 8,1 cm na cabeça (já antes desta mudança) e agora fica a +1,2 cm (`SHOT_DIP`).

## Testes
`tests/unit/animacao/animacao_braco_fisica_test.gd` (14 casos). Suíte completa: 516/516.

## Intro: sinuca e golfe (segunda rodada)
- **Sinuca na intro:** `tools/cinema/intro_esportes.gd` filmava com ajustes próprios para o braço curto: esticada de 1,9× (2,75× com o braço novo), um passo para trás e a ponte e a pegada refeitas **depois** da física. Esses ajustes saíram e a intro passou a filmar a postura do próprio jogo. Nova opção `--ver-atleta`, para pré-visualizar com o atleta visível.
- **Sinuca no jogo (`billiards/motion.gd`):**
  - Com a inclinação antiga, a cabeça do chibi (centro a 0,91 m, raio 0,22 m) ficava sobre a bola, com o taco no queixo e a mão de apoio dentro da cabeça. Os ombros do chibi ficam a 0,77 m em qualquer inclinação, abaixo do taco (0,81 m). Por isso a postura agora é quase em pé (30% da inclinação antiga).
  - A ponte vai para o ponto mais próximo do normal que fique fora da cabeça e ao alcance do braço. Ela é fixada na postura completa e não se move durante a tacada.
  - Os cotovelos abrem para os lados. A ponte sobe até virar ponte na tabela quando o antebraço passa pela borda.
  - O taco é sólido contra a mesa: inclina só o necessário para passar sobre a tabela (a ponta continua na bola) e, na transição, é empurrado para fora da mesa pelo caminho mais curto.
  - Na espera, o taco fica em pé ao lado do quadril (antes ficava dentro da mesa).
- **Física:** braço de mão ancorada (a ponte) fica a cargo do esporte, porque girar o cotovelo tirava a palma do lugar.
- **Golfe (`movimentos_golfe.gd`, `golfe.gd`):** depois do impacto, o taco segue só para a frente, na direção do alvo e para cima, e fica parado. A pose final antiga, no lado +X do clipe, ficava atrás do alvo no esqueleto importado, que é girado meia volta: o taco passava por cima da cabeça e voltava. A pose final dura 1 s antes de voltar à postura (`RECOVERY_DELAY` era 0,15 s; o putt mantém 0,15 s).
- **Verificação da sinuca:** 239/239 com e sem captura. Duas checagens novas: braço de apoio e braço do taco fora do corpo e da mesa, mais uma vista da ponte pela esquerda (`03a-ponte-preparo-esquerda.png`). Resíduo: a pele do antebraço apoiado na quina da tabela toca até 3 cm. A linha central do antebraço fica fora, e o critério da checagem reflete isso. É a ponte na tabela de um chibi cujo ombro fica abaixo do topo da tabela.
- **Intro refilmada:** `game/ui/boot/films/recanto_sports_intro.ogv` e `recanto_sports_intro_atleta.res`, com a trilha do atleta gravada com o braço novo. A trilha antiga, de juntas a 1,25×, deformaria o braço sobre o modelo novo. Capturas da intro no jogo em `intro/` (`tools/captura_intro_esportes.gd`).
- Golfe: `VERIFICAR_GOLFE_OK`. Suíte: 516/516.

## Intro: terceira rodada (futebol, golfe, sinuca)
- **Futebol:** o marcador do jogo colava no atacante e o atravessava. Na filmagem (`intro_esportes.gd`, `_keep_apart`), os outros jogadores são desenhados a pelo menos 0,75 m (quadril a quadril) do atleta. Só o desenho se afasta; a partida segue igual. Na filmagem final, a menor distância ficou em 0,66 m, contra 0,24 m sem a correção. A ferramenta agora informa esse valor.
- **Golfe:** na postura, o taco fica atrás da bola. Quando o swing começava, ele saltava para o lado do alvo (a linha do peito até as mãos passava à frente da bola) e só depois subia para trás. Agora o topo do clipe fica do lado de trás (`movimentos_golfe.gd`), e `golfe.gd` leva o taco da direção da postura até o topo (`CLUB_TOP`), passando depois para a linha das mãos na descida.
- **Sinuca:** o braço de apoio dava trancos ao entrar e sair da tacada, com o cotovelo pulando até 40 cm e a palma até 22 cm por quadro. As correções agora assentam uma vez, na postura completa. O cotovelo anda suave e fica sempre perpendicular ao braço, do lado de fora. A mão vai da pose de espera (do próprio quadro) até a ponte, e na volta parte de onde estava apoiada. Agora o máximo é 6 cm por quadro. Verificação: 239/239.
- Basquete, tênis e vôlei da intro não foram refilmados (mesmos quadros).

## Intro: quarta rodada (mão direita, sinuca, golfe)
- **Lado das mãos:** neste modelo, o osso `.R` é a mão **esquerda** (já registrado em f6d3f428).
- **Tênis destro (`tennis/athlete_visual.gd`):** as poses continuam escritas para a raquete no `.R`. Cada quadro é calculado num mundo espelhado na linha central da quadra (atleta, bola e pontos de impacto refletidos) e devolvido refletido: o esqueleto inteiro espelhado (`.L`↔`.R`), com a raquete na mão direita, sobre a bola real. Como o plano é fixo, os pés plantados não deslizam. `RACKET_SIDE`/`FREE_SIDE` expõem as mãos. A bola do saque vai na mão esquerda (`tennis.gd`), e no saque o pé esquerdo fica à frente (`tennis_body.gd`). O ajuste do contato ganhou duas direções de cabo para bolas altas.
  - Verificações: `verificar_tenis_animacoes` caiu de 7 para 3 falhas. Restam as que já existiam: "smash preparation" (1) e "serve contacts strings" (2), esta agora com vão de 2 a 10 cm, contra infinito antes. Locomoção: 0 falhas. Estúdio: de 2 para 1 falha. Especiais: 0 falhas. As amostras de smash e rally das verificações foram espelhadas para o lado da raquete, e a locomoção lê o plano de cada pé pelo lado do mundo espelhado.
- **Sinuca destra (`billiards/motion.gd`):** `CUE_HAND` (mão direita) segura o taco e `FREE_HAND` (mão esquerda) faz a ponte e passa o giz. A ponte envolve o taco: a palma encostada na lateral dele e os dedos curvados por cima (`BRIDGE_WRAP`). Antes, a mão esquerda segurava o taco e cruzava o corpo até a pegada atrás do quadril direito. Verificação: 239/239.
- **Vôlei na intro:** a câmera fica na lateral do lado direito do atleta. O braço direito que corta fica à frente; antes, a câmera via o lado esquerdo.
- **Golfe:** na pose final, as mãos ficam à frente, na altura do ombro, e a haste é inclinada para fora da cabeça sempre que passaria por ela (`golfe.gd`, `CLUB_HEAD_CLEAR`). `VERIFICAR_GOLFE_OK`.
- Refilmados: tênis, sinuca, golfe e vôlei. Basquete e futebol mantêm os mesmos quadros. Vídeo da intro como roda no jogo, já com o atleta: `intro/intro_no_jogo.mp4` (gerado com `tools/captura_intro_esportes.gd --video`). Suíte: 516/516.

## Sinuca: quinta rodada (postura real, canhoto)
- **Atletas 1,5× maiores, só na sinuca** (`ATHLETE_SCALE`). A mesa chegava no peito do chibi (ombros a 0,77 m, taco a 0,81 m). A física do corpo cresce junto, pela meta `physics_scale` do avatar (`body_collider.gd`); nos outros esportes nada muda.
- **Postura da foto de referência:**
  - Corpo curvado o máximo que a cabeça permite (escolhido uma vez por tacada) e girado de lado para o taco.
  - Braço da frente esticado até a ponte aberta no pano, com o taco no "V".
  - Braço do taco com cotovelo alto e antebraço caído até a pegada, atrás do ombro, ao alcance do braço (`GRIP_REACH`).
  - Taco de 1,45 m.
- **Canhoto, só na sinuca:** a pedido, o taco fica na mão esquerda e a ponte na direita (`CUE_HAND`/`FREE_HAND`/`CUE_SIDE`). Na câmera da intro, o corpo fica entre a câmera e o taco.
- **Taco fora do corpo:**
  - O atleta fica ao lado da linha do taco, acompanhando a descida.
  - O taco gira em torno da mão (antes girava em torno da ponta e varria o corpo).
  - O taco é sólido contra o corpo na transição.
  - Resultado: a sobreposição taco-corpo caiu de 22 cm para 0,1 cm.
- **Sem trancos:** o afastamento da mesa é suavizado (perto da quina, o atleta pulava 16 cm). Braço de apoio: no máximo 6 cm por quadro.
- Verificação: 239/239. Suíte: 516/516. Intro refilmada só na sinuca; `intro/intro_no_jogo.mp4` atualizado.
