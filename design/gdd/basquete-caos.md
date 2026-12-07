# Basquete — Modo Caos (especificação)

Complementa o basquete normal (`game/basketball/`, números em
`game/data/mecanicas_basquete.json`). Ideias do autor do Recanto (2026-12-07), em três
fases. **Fase 1 feita** (2026-12-07): `game/basketball/caos_basquete.gd` (regras),
`caos_basquete_jogo.gd` (partida), testes em `tests/unit/basquete_caos/`, verificação
`tools/verificar_basquete_caos.gd` e capturas `tools/captura_basquete_caos.gd`.

**Modo, não quadra.** Como no vôlei, no futebol e no golfe, o Caos é a escolha
**"Modo: Normal | Caos"** da partida e vale nas **três quadras** (Urbana, Selva,
Órbita). O basquete normal não muda.

## Visão geral

Basquete de rua de verdade, com três camadas de caos por cima:

1. **Especiais** (fase 1): uma barra de energia que enche jogando bem (cesta,
   assistência, rebote, roubo, toco) e solta um de quatro especiais, dois para quem
   tem a bola e dois para quem defende.
2. **Cartas do caos** (fase 1): uma regra maluca que vale para todos por um trecho da
   partida (Lua, Aro gigante, Bola quente…), trocada a cada poucas cestas.
3. **Eventos da quadra** (fase 2): cada quadra tem os seus (apagão e cachorro na
   Urbana, cipó e macaco na Selva, gravidade zero e portais na Órbita).

Ganha quem fizer mais pontos, como sempre. O caos serve para embaralhar a liderança,
nunca para apagar pontos já marcados.

## Fantasia do jogador

"Eu estava ganhando de 18 a 12, o Hian me deu um Roubo Relâmpago, a carta virou Lua e
ele enterrou do meio da quadra." Toda quadra parece viva, quem está atrás sempre tem
como reagir, e todo especial tem uma resposta: a Enterrada Meteoro pode levar um Toco
Ímã de volta.

## Regras (fase 1)

### Modo e menu
- Página de partida do basquete: nova escolha **Modo: Normal | Caos** ao lado de
  Quadra e Fim da partida. `basketball_settings.chaos: bool`, que só liga com um
  `true` de verdade (o padrão é `false`).
- A Olimpíada ganha a mesma escolha ("Modo") no painel do basquete.
- O título da apresentação e o placar mostram a quadra com "· Caos"
  ("Urbana · Caos").
- **Fim por pontos:** no Caos, "11 pts" vira **21 pts** (`caos.pontos_fim`), porque
  saem muito mais pontos. Os fins por tempo (3/5/10 min) não mudam.
- **Fase 1: só partida local** (com bots). Ao criar sala na LAN, a escolha fica escondida até a
  fase 3.

### Energia
- Cada atleta tem a sua, de 0 a 1. Usar um especial zera a barra.
- **Ganhos** (`caos.energia`):

  | Jogada | Energia |
  |---|---|
  | Cesta de 2 | +0,18 |
  | Cesta de 3 | +0,24 |
  | Assistência (passe seguido de cesta em até 3 s, sem drible de outro) | +0,12 |
  | Rebote (de ataque ou de defesa) | +0,08 |
  | Roubo comum (sem especial) | +0,15 |
  | Toco comum (sem especial) | +0,18 |

- Cestas e tocos feitos **com** especial não dão energia.
- **Bônus de virada:** ganho × (1 + min(desvantagem_em_pontos × 0,04; 0,60)).
- **Indicador:** o mesmo do vôlei. O seu é um medidor fixo no HUD, acima da barra de
  fôlego: "ESPECIAL NN%" em LAVENDER e "ESPECIAL · PRONTO Z / R" em YELLOW quando
  cheio. Sobre os outros atletas aparece só "PRONTO" (YELLOW), sem porcentagem
  flutuando.

### Especiais (Z = Especial 1, R = Especial 2; só na borda de apertar)
Teclas novas em `teclas_esportes.gd` "basquete": `especial1` (Z, D-pad cima) e
`especial2` (R, D-pad direita). O X já é "Cancelar arremesso". Todo especial exige
energia ≥ 1, bola em jogo (não na reposição) e o atleta livre (não caído, não preso,
não no cipó). Sem alvo válido, o especial **não sai**, a energia fica e aparece
"fora de alcance" (como no vôlei).

| Tecla | Com a bola | Sem a bola |
|---|---|---|
| **Z** | **Enterrada Meteoro** | **Toco Ímã** |
| **R** | **Arremesso Teleguiado** | **Roubo Relâmpago** |

#### Enterrada Meteoro (Z com a bola)
- Só a até **10 m** do aro de ataque (`caos.meteoro.alcance`), contando da projeção do
  aro no chão.
- **Preparação 0,25 s:** o atleta agacha, o chão trinca embaixo dele e a bola brilha
  coral. Ninguém rouba a bola nesse tempo.
- **Voo 0,9 s:** arco até 0,4 m acima do aro (o pico em 60 % do tempo), com rastro de
  fogo e linhas de velocidade.
- **Chegada:** a cesta é **garantida** e vale **3 pontos**, seja qual for a distância
  (`caos.meteoro.pontos`). Tabela e aro tremem. Atletas a até **2,2 m** do aro caem por
  **0,7 s** (`caos.meteoro.raio_queda`, `caos.meteoro.queda`), e a câmera treme 0,6.
- Texto "ENTERRADA METEORO" (CORAL).
- **Contra:** um Toco Ímã que chega à bola durante o voo cancela a enterrada (veja
  abaixo).

#### Arremesso Teleguiado (R com a bola)
- Um arremesso de qualquer ponto da quadra, com a mira do arremesso normal ignorada.
- A bola sai normal e, depois de **0,25 s** (`caos.teleguiado.janela_toco`), curva em
  volta de quem estiver no caminho e cai **certa** na cesta. Nesses 0,25 s ela pode
  levar um **toco comum** (E), e aí o especial se perde.
- Vale **2 ou 3** conforme de onde saiu, como um arremesso normal.
- Rastro em espiral LAVENDER. Texto "TELEGUIADO".

#### Toco Ímã (Z sem a bola)
- Contra uma bola em voo do adversário (arremesso, teleguiado na janela, ou Enterrada
  Meteoro) a até **4,5 m** do defensor (`caos.ima.alcance`).
- O defensor salta **1,6×** a altura do pulo normal na direção da bola, e a mão puxa a
  bola a até **1,2 m** (`caos.ima.puxa`). A bola fica com quem deu o toco.
- **Contra a Enterrada Meteoro:** vale durante o voo inteiro. A enterrada é cancelada,
  o enterrador cai por 0,7 s e aparece "TOCO NO METEORO!".
- Sem bola alcançável, o especial não sai.
- Texto "TOCO ÍMÃ" (MINT) e anel azul na mão.

#### Roubo Relâmpago (R sem a bola)
- O defensor arranca a **14 m/s** (`caos.relampago.velocidade`) até o portador da bola,
  que precisa estar a até **7 m** (`caos.relampago.alcance`), e tira a bola. Vale
  mesmo se o portador estiver protegendo (Q).
- Não sai se o portador já estiver no ar arremessando ou na preparação da Enterrada
  Meteoro.
- O portador gira e cambaleia por **0,5 s**. Texto "RELÂMPAGO" (YELLOW) e raio no
  rastro.

#### Bots
- **Enterrada Meteoro:** com a bola, a até 10 m do aro e sem defensor entre eles e o
  aro a menos de 1,5 m do caminho.
- **Teleguiado:** com a bola, marcado de perto (defensor a < 1,2 m) e fora do alcance
  do Meteoro.
- **Toco Ímã:** contra um arremesso ou Meteoro do adversário que o bot alcança.
- **Roubo Relâmpago:** quando o portador adversário está a até 7 m e a < 9 m do
  próprio aro.
- O basquete não tem nível de dificuldade: os bots esperam **0,35 s** com a barra cheia
  antes de usar um especial (`caos.bots.atraso.normal`; fácil e difícil já ficam no JSON
  para quando houver dificuldade).

### Cartas do caos
- O jogo sorteia uma carta no início da partida e outra a cada **4 cestas somadas**
  dos dois times (`caos.cartas.troca_cestas`). No fim por tempo, a carta também troca
  a cada **75 s** sem troca (`caos.cartas.troca_tempo`). Nunca sai a mesma carta duas
  vezes seguidas.
- A carta nova aparece em destaque ("CARTA: LUA") e fica escrita no HUD, abaixo do
  placar. Vale para todos, bots incluídos (eles jogam com ela).
- A troca espera a bola morta (a reposição depois da cesta ou do fim dos 24 s) ou a troca
  de posse entre os times: nunca muda no meio de uma jogada.

| Carta | Efeito | Números (`caos.cartas`) |
|---|---|---|
| **Lua** | gravidade menor: a bola e os pulos sobem bem mais e caem devagar | gravidade × 0,55 (bola e pulo); o arremesso de quem joga sai com a velocidade × √0,55, e assim a mesma mira faz o mesmo caminho, mais devagar |
| **Aro gigante** | os dois aros crescem, e quase tudo cai | raio do aro × 1,5; a rede acompanha |
| **Bola quente** | quem segura a bola por mais de 3 s queima a mão, e o adversário repõe a bola do fundo (como no fim dos 24 s) | `bola_quente.limite` 3,0 s; a bola fumega a partir de 2 s; passe, arremesso ou drible em movimento (> 1 m/s) zeram o tempo; protegendo, o tempo corre 1,5× |
| **Pula-pula** | a bola quica o dobro, e o rebote vira loteria | quique × 2 (máx. 0,92); o aro também devolve mais (× 1,4) |
| **Zona dourada** | um círculo dourado no chão; a cesta feita de dentro dele vale 5 | raio 1,4 m; muda de lugar a cada cesta, sorteado no meio campo de ataque do time com a bola, a 3–8 m do aro |

### HUD
- O medidor de energia (acima).
- A carta atual, abaixo do placar, com ícone e nome.
- Textos dos especiais e da carta no mesmo estilo do vôlei.
- Na tela de comandos (F1): aba "Caos" com Especial 1 e Especial 2, como no vôlei.

## Fórmulas

- **Ganho de energia:** `e = min(1, e + g × (1 + min(d × 0,04; 0,60)))`, onde `g` é o
  ganho da tabela e `d = max(0, pontos_adversário − pontos_do_time)`.
- **Voo do Meteoro (t de 0 a 1 em 0,9 s):** posição horizontal linear do início até o
  aro; altura `y(t) = início + (pico − início) · sin(π/2 · t / 0,6)` até `t = 0,6`,
  depois desce suave até a altura do aro; `pico = altura_do_aro + 0,4`.
- **Bola quente:** `tempo += dt × (1,5 se protegendo, senão 1)`; zera em passe,
  arremesso, ou velocidade > 1 m/s com drible. Perde a posse quando `tempo ≥ 3,0`.
- **Zona dourada:** o valor da cesta é `5` se o pé de apoio do arremesso estava dentro
  do círculo; senão o valor normal (2 ou 3).
- **Expectativa de energia (para ajustar):** num 2×2 a 21 pontos, cada atleta faz cerca
  de 4 cestas, 1 assistência, 5 rebotes e 1 roubo, ou seja, ≈ 0,8 + 0,12 + 0,4 + 0,15
  ≈ 1,5. Os ganhos começaram 1/3 menores, e na simulação com bots
  (`verificar_basquete_caos.gd`) saía cerca de um especial por partida inteira; por isso
  subiram. A meta é **1 a 2 especiais por atleta por partida**, e mais para quem está
  perdendo.

## Casos de borda

- **Dois especiais ao mesmo tempo:** vale a ordem de apertar. Um Toco Ímã contra um
  Teleguiado fora da janela de 0,25 s não sai e mantém a energia.
- **Meteoro × Toco Ímã × Roubo Relâmpago:** o Roubo não vale contra o Meteoro (o
  atacante já está no ar); só o Toco Ímã responde.
- **Carta troca durante um especial:** não troca; espera a bola morta.
- **Lua + Meteoro:** o voo do Meteoro é fixo (0,9 s) e não sente a gravidade da carta.
- **Aro gigante + Teleguiado:** o Teleguiado já é certo, e a carta não muda nada.
- **Bola quente + Roubo Relâmpago:** a posse roubada zera o tempo da bola.
- **Zona dourada + Meteoro:** o Meteoro vale 3 mesmo saindo da zona (não acumula).
- **Fim por tempo durante um voo de especial:** a cesta conta se a bola sair antes do
  apito, como um arremesso normal.
- **Cipó (Selva):** no cipó não se usa especial. Um Roubo Relâmpago contra quem está
  no cipó não sai.
- **1×1:** tudo vale. Não existe assistência, e a energia vem só de cestas, rebotes,
  roubos e tocos.

## Dependências

- `game/basketball/basketball.gd`: arremesso (`_shoot`), passe (`_pass`), roubo
  (`_steal_side`), toco (`_block_shot`), placar e reposição.
- `game/basketball/bot_tactics.gd` e `bot_roles.gd`: os bots usam especiais e cartas.
- `game/basketball/ball_dynamics.gd`: gravidade, quique e aro (Lua, Pula-pula, Aro
  gigante).
- `game/core/teclas_esportes.gd`: `especial1` e `especial2`.
- `game/ui/sports_launcher.gd`: escolha de Modo na página do basquete e na Olimpíada.
- Novo `game/basketball/caos_basquete.gd`, com as regras puras (energia, condições dos
  especiais, sorteio de cartas, bola quente, zona) e testes em
  `tests/unit/basquete_caos/`, no padrão de `game/soccer/caos_futebol.gd`.
- Novo `game/basketball/efeitos_caos_basquete.gd`, com o visual (textos, rastros,
  trincas, anéis, carta no HUD).
- Para a fase 2, os kits de efeitos do vôlei (`game/volleyball/venues/chaos_fx_kit.gd`,
  `chaos_weather.gd`) podem ser reaproveitados.

## Números ajustáveis (`mecanicas_basquete.json` → `caos`)

| Chave | Padrão | Faixa segura |
|---|---|---|
| `pontos_fim` | 21 | 15–31 |
| `energia.cesta2` / `cesta3` / `assistencia` / `rebote` / `roubo` / `toco` | 0,18 / 0,24 / 0,12 / 0,08 / 0,15 / 0,18 | ±50 % |
| `virada` | [0,04; 0,60] | 0,02–0,08; teto 0,3–1,0 |
| `meteoro.alcance` / `preparo` / `voo` / `pontos` / `raio_queda` / `queda` | 10 m / 0,25 s / 0,9 s / 3 / 2,2 m / 0,7 s | — |
| `teleguiado.janela_toco` | 0,25 s | 0,15–0,4 s |
| `ima.alcance` / `ima.puxa` / `ima.pulo` | 4,5 m / 1,2 m / 1,6× | — |
| `relampago.velocidade` / `alcance` / `cambaleia` | 14 m/s / 7 m / 0,5 s | — |
| `cartas.troca_cestas` / `troca_tempo` | 4 / 75 s | 3–6 / 45–120 s |
| `cartas.lua.gravidade` / `aro_gigante.raio` / `pula_pula.quique` / `pula_pula.aro` | 0,55 / 1,5 / 2,0 / 1,4 | — |
| `cartas.bola_quente.limite` / `protegendo` | 3,0 s / 1,5× | 2–5 s |
| `cartas.zona.raio` / `pontos` / `distancia` | 1,4 m / 5 / [3; 8] m | — |
| `bots.atraso` | fácil 0,6 / normal 0,35 / difícil 0,15 s | — |
| `bots.meteoro_corredor` / `teleguiado_marcado` / `relampago_perto_aro` | 1,5 m / 1,2 m / 9 m | o Relâmpago começou em 6 m, mas os atacantes soltam o Meteoro a 10 m e o bot quase nunca roubava |

## Critérios de aceite (fase 1)

1. Com **Modo: Normal**, o basquete joga exatamente como hoje: sem energia, sem cartas,
   sem teclas Z/R e com fim em 11 pontos.
2. Com **Modo: Caos**, nas **três quadras**, o medidor de energia aparece, enche com as
   jogadas da tabela e o bônus de virada funciona (teste unitário do ganho com
   desvantagem 0, 5 e 20).
3. Cada especial sai com energia ≥ 1 e zera a barra. Sem alvo, não sai e a energia
   fica (testes unitários das condições).
4. A Enterrada Meteoro sempre marca 3 pontos, a menos que seja cortada por um Toco
   Ímã. Atletas no raio caem.
5. O Teleguiado entra sempre que não leva toco na janela de 0,25 s.
6. As cartas trocam a cada 4 cestas (e 75 s no fim por tempo), nunca repetem a
   anterior e só trocam com a bola morta (teste do sorteio com semente fixa).
7. Bola quente: segurar parado por 3 s entrega a posse; passar ou driblar em movimento
   zera o tempo (teste unitário).
8. Zona dourada: uma cesta de dentro do círculo vale 5 (teste unitário).
9. Os bots usam os quatro especiais numa partida 2×2 (verificação headless
   `verificar_basquete_caos.gd -- <quadra> 400 --encher`, que enche a barra dos bots a
   cada 4 s e conta os especiais), e a partida sem `--encher` termina em 21 com a carta
   trocando.
10. Captura de tela retida em `production/qa/evidence/basquete-caos-<data>/`: os
    quatro especiais, as cinco cartas e o HUD, nas três quadras.

## Fase 2 (especificação): eventos da quadra

- Eventos sorteados de um baralho (como no vôlei): espera inicial 8 s, depois de 10 a
  16 s entre eventos (`caos.eventos.espera`). O basquete é mais rápido e mais curto
  que um rally, então os eventos são mais espaçados.
- **Um evento grande por vez.** Não começa durante um voo de especial nem na
  reposição.
- **Sempre avisado:** cada evento mostra um aviso de 1,0 s antes de atingir alguém
  (trinca, sombra, som).
- **Volta rápida:** quem cai ou é tirado de jogo volta em **até 1,2 s**. Ficar 3 s fora,
  como no vôlei, pesa demais num 1×1.
- Cada atleta ou bola é atingido no máximo uma vez por evento.

### Urbana (favela)
| Evento | Efeito |
|---|---|
| **Apagão** | 5 s de escuridão: a quadra fica escura e só a bola, os aros e as linhas brilham (neon). Ninguém é atingido; é um evento de leitura. |
| **Vira-lata** | Um cachorro entra pela calçada. Se a bola estiver solta, ele a pega e foge em zigue-zague por até 6 s. Quem encostar nele (E) fica com a bola. Ele nunca tira a bola da mão de ninguém. |
| **Pipa com cerol** | Uma linha atravessa a quadra na altura do peito, com aviso da pipa no céu. Quem cruzar a linha correndo tropeça por 0,6 s. Andando ou pulando, passa. |
| **Moto na rua** | Uma moto cruza a linha de fundo de um lado, com farol e buzina 1,0 s antes. Quem estiver na faixa (1,5 m) é empurrado para o lado e cai por 0,8 s. |

### Selva
| Evento | Efeito |
|---|---|
| **Cipó da sorte** | Um cipó extra desce perto do aro de um time (o cipó já existe, `vine_rope.gd`). Quem pega o cipó com a bola e solta perto do aro faz uma enterrada aérea que vale 3. |
| **Macaco ladrão** | Um macaco desce de uma árvore e pega a bola solta (ou um passe que passa a até 1,2 m dele), sobe na árvore e a joga de volta na quadra num ponto sorteado depois de 2 s. É o "avião" da Selva. |
| **Chuva tropical** | 8 s: o piso fica escorregadio, as paradas e os cortes deslizam (frenagem × 0,5) e a bola quica menos (× 0,8). |
| **Raiz brotando** | Raízes sobem do chão em 3 pontos marcados (aviso de terra tremendo, 1,0 s). Quem estiver em cima tropeça; as raízes ficam 5 s como obstáculo. |

### Órbita
| Evento | Efeito |
|---|---|
| **Gravidade zero** | 4 s: a bola e quem está no ar flutuam (gravidade × 0,1), e o chão segura quem está nele com gravidade × 0,4. Arremessos saem quase retos. |
| **Portais** | Dois portais (azul e laranja) aparecem por 8 s, um em cada meia quadra. A bola que entra num sai pelo outro com a mesma velocidade. Dá para arremessar através deles. |
| **Chuva de meteoros** | 3 crateras com aviso (sombra crescendo, 1,0 s). Quem estiver dentro cai por 1,0 s, e a cratera vira um buraco raso por 4 s (anda mais devagar dentro, × 0,6). |
| **Aro em órbita** | Por 6 s, o aro de um lado gira devagar em volta do poste (raio 0,6 m, uma volta a cada 3 s). |

### Critérios de aceite (fase 2)
1. Cada quadra só sorteia os próprios 4 eventos, todos com aviso de pelo menos 1,0 s.
2. Nunca há dois eventos ao mesmo tempo, e nenhum começa durante um especial ou na
   reposição.
3. Ninguém fica fora de jogo por mais de 1,2 s.
4. Ferramenta de captura `tools/captura_basquete_eventos.gd`, como a do vôlei, com
   imagens de cada evento retidas.

## Fase 3 (especificação): Caos na LAN e mais cartas

- **LAN:** o anfitrião decide tudo (energia, sorteio de cartas, eventos e o resultado
  dos especiais) e envia por evento, como o vôlei faz com `hazard` e `chaos_energy`. Os
  convidados pedem o especial ("chaos_power" com a tecla e a mira), e o anfitrião
  confirma. A escolha de Modo aparece na sala.
- **Cartas novas:**
  - **Cesta móvel:** o aro desliza na horizontal, de um lado para o outro (±1,2 m, 4 s
    por ida e volta).
  - **Bola pesada:** passe curto (alcance × 0,7), arremesso de longe fraco e enterrada
    vale +1.
- **Especiais extras (para trocar no perfil, futuramente):** Passe Bumerangue (a bola
  contorna a defesa até o colega) e Clone (um fantasma do atleta corre na direção
  contrária e engana os bots por 2 s).

### Critérios de aceite (fase 3)
1. Partida 2×2 no Caos pela LAN, com o anfitrião e um convidado, nas três quadras: a
   mesma carta, os mesmos eventos e o mesmo placar nas duas máquinas
   (`tools/verificar_basquete_lan.gd` com `--caos`).
2. O especial do convidado sai em até 150 ms na rede local.
