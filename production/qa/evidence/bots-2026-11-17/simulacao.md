# Bots do basquete — simulação antes e depois (2026-11-17)

Ferramenta: `tools/simular_bots.gd` (partida só de bots; o jogador fica parado
fora do jogo, em x = 6, z = 0). Comando:

    godot4 --headless --fixed-fps 60 --path . -s res://tools/simular_bots.gd -- <tamanho> <segundos>

| Medida | 2×2 antes (120 s) | 2×2 depois (180 s) | 3×3 antes (120 s) | 3×3 depois (180 s) |
|---|---|---|---|---|
| Bola solta mais longa | 23,6 s | 4,0 s | 20,3 s | 3,3 s |
| Bola solta acima de 3 s | 2 | 3 | 2 | 1 |
| Bot ao lado da bola no chão sem pegar | 39,6 s | 0,5 s | 19,2 s | 0,4 s |
| Cestas / arremessos | 0 / 4 | 5 / 11 | 0 / 6 | 3 / 9 |
| Placar | 0 × 0 | 4 × 8 | 0 × 0 | 0 × 6 |
| Passes ao jogador | 1 | 6 | 4 | 4 |

As rodadas variam (arremessos e passes têm sorteio). Em 4 rodadas de 3×3 e
3 de 2×2 depois das mudanças, a bola solta mais longa ficou entre 2,5 e 4,0 s.

Medições "antes" com `travado` contando também a bola parada depois de cesta;
"depois" conta só a bola solta em jogo (`flight_kind == "loose"`).

Causas corrigidas:
- bola no chão medida até a altura do peito (0,88 m): o bot tinha de ficar a
  menos de 35 cm e freava ao chegar; agora pega abaixando e corre sem frear;
- bola parada junto à grade fora do alcance do alvo dos bots (z 10,9 contra
  11,65 alcançáveis);
- papéis (quem vai na bola, quem marca, quem cobre) recalculados a cada
  quadro sem margem: dois bots trocavam o papel e ficavam indo e voltando;
- erro de arremesso de 0,5–1,65 m (aro de 0,23 m): ~5–16% de acerto;
- arremesso só "limpo" com marcador a mais de 1,35 m, mas o marcador fica a 1,22 m.

## Corpo e cabeça na direção do arremesso e do passe

Ângulo entre o corpo desenhado do atleta (quadril incluído; a cabeça segue o
corpo) e a direção da bola quando ela sai da mão. "Antes" emulado com os
limites desligados no JSON (`arremesso_alinhamento_max`/`passe_alinhamento_max`
= 10, `cabeca_olhar_jogo_max` = 0,9), 180 s:

| | 3×3 antes | 3×3 depois | 2×2 antes | 2×2 depois |
|---|---|---|---|---|
| Arremessos: mediana / máx | 61° / 144° | 16° / 17° | 64° / 141° | 16° / 18° |
| Arremessos de costas (> 90°) | 5 | 0 | 4 | 0 |
| Passes: máx | 124° | 51° | 115° | 37° |
| Passes de costas (> 90°) | 10 | 0 | 4 | 0 |

Imagens: `arremesso-de-frente-01.png`, `-03.png`, `-05.png`.
