# Basquete — Modo Caos (especificação)

Complementa o basquete normal (`game/basketball/`, números em
`game/data/mecanicas_basquete.json`). Ideias do autor do Recanto (2026-12-07), em três
fases. **Fase 1 feita** (2026-12-07): `game/basketball/caos_basquete.gd` (regras),
`caos_basquete_jogo.gd` (partida), testes em `tests/unit/basquete_caos/`, verificação
`tools/verificar_basquete_caos.gd` e capturas `tools/captura_basquete_caos.gd`.
**Fase 2 feita** (2026-12-07): `game/basketball/eventos_basquete.gd` (regras),
`eventos_basquete_jogo.gd` (partida e visual), testes em
`tests/unit/basquete_caos/eventos_basquete_test.gd`, verificação
`verificar_basquete_caos.gd -- <quadra> 150 --eventos` e capturas
`tools/captura_basquete_eventos.gd`.
**Fase 3 feita** (2026-12-07): Caos na LAN (`caos_basquete_jogo.gd` e
`eventos_basquete_jogo.gd` em modo espelho no convidado) e as cartas Cesta móvel e
Bola pesada. Verificação: `tools/verificar_basquete_lan.gd -- anfitriao|convidado --caos
--quadra=<quadra>`.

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
- Desde a fase 3, também na LAN: a escolha aparece ao criar a sala e no próprio lobby
  da sala ("Modo: Normal | Caos"), e na Olimpíada em rede.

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
- Fase 2: `game/basketball/eventos_basquete.gd` (regras) e `eventos_basquete_jogo.gd`
  (partida e visual), que usa o kit de efeitos do vôlei
  (`game/volleyball/venues/chaos_fx_kit.gd`). Em `basketball.gd`, os ganchos ficam em
  `_hoop` (aro em órbita), `_move` (cratera, raiz, piso molhado), `_jump_gravity`,
  `_ball_lodged` (o macaco segura a bola no alto), a enterrada (cipó) e `add_vine`.
  Em `locomotion.gd`, `velocity` ganhou a escala de frenagem (chuva).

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

## Fase 2: eventos da quadra (feita)

- Eventos sorteados de um baralho (como no vôlei): espera inicial 8 s, depois de 10 a
  16 s entre eventos (`caos.eventos.espera`). O basquete é mais rápido e mais curto
  que um rally, então os eventos são mais espaçados. O baralho é embaralhado e
  distribuído inteiro antes de repetir, e nunca sai o mesmo evento duas vezes seguidas.
- **Um evento grande por vez.** Não começa durante um voo de especial nem na
  reposição (cesta sendo mostrada, bola ao alto, ou até 1,5 s depois de uma bola
  morta, `caos.eventos.reposicao`).
- Quem cai com a bola na mão (moto, raiz, meteoro, pipa) a solta: ela quica solta.
- **Sempre avisado:** cada evento mostra um aviso de 1,0 s antes de atingir alguém
  (trinca, sombra, som).
- **Volta rápida:** quem cai ou é tirado de jogo volta em **até 1,2 s**. Ficar 3 s fora,
  como no vôlei, pesa demais num 1×1.
- Cada atleta ou bola é atingido no máximo uma vez por evento.

### Urbana (favela)
| Evento | Efeito |
|---|---|
| **Apagão** | 5 s de escuridão: a quadra fica escura e só a bola e os aros ficam iluminados, com um anel neon. As luzes piscam durante o aviso. Ninguém é atingido; é um evento de leitura. As linhas da quadra não brilham: o escuro é uma camada sobre a tela, com furos de luz na bola e nos aros. |
| **Vira-lata** | Um cachorro caramelo entra pela lateral. Se a bola estiver solta no chão, ele a pega e foge em zigue-zague (para longe de quem está mais perto) por até 6 s. Quem encostar nele fica com a bola: o jogador aperta E; os bots só precisam encostar. Ele nunca tira a bola da mão de ninguém. Correndo atrás da bola vai a 5,2 m/s, mas com a bola na boca trota a 3,6 m/s, abaixo dos 4,2 m/s dos bots que perseguem bola solta; mais rápido, nenhum bot o alcançava. Num teste, o bot recuperou a bola em 4,5–5 s. |
| **Pipa com cerol** | Por 5 s, uma linha atravessa a quadra de lado a lado a 1,3 m de altura, presa a uma pipa no céu. Durante o aviso, a linha pisca. Quem cruzar a linha correndo (acima de 4,3 m/s) tropeça por 0,6 s. Andando ou pulando (pés acima de 0,35 m), passa. |
| **Moto na rua** | Uma moto cruza a quadra em 1,4 s, numa faixa de 1,5 m a 1,2 m da linha de fundo de um lado. Durante o aviso, o farol pisca a faixa no chão. Não há buzina, porque o jogo ainda não tem esse som. Quem estiver na faixa quando a moto passa é empurrado 1,4 m para o meio da quadra e cai por 0,8 s. |

### Selva
| Evento | Efeito |
|---|---|
| **Cipó da sorte** | Por 10 s, um cipó extra desce da copa no meio da quadra, a 4,6 m de um dos aros. Ele usa o mesmo cipó da Selva (`add_vine` em `basketball.gd`). A enterrada aérea feita depois de soltar esse cipó vale 3 se o atleta estiver a até 2,4 m do aro. O cipó só sobe de volta quando ninguém está pendurado nele. Os bots não usam cipós, então o cipó é do jogador. |
| **Macaco ladrão** | Por 7 s, um macaco fica pendurado num cipó, a 5,2 m do meio da quadra pela lateral. Ele pega a bola solta ou o passe que passa a até 1,2 m da mão dele. Se a bola estiver no chão a até 4 m, ele desce até ela. Depois sobe e, 2 s depois de pegar, a joga num ponto sorteado da quadra (voo de 1,1 s). Se ainda estiver com a bola quando o tempo acaba, a joga antes de ir embora. |
| **Chuva tropical** | 8 s de chuva, com o céu acinzentado e o piso molhado e brilhando. O piso fica escorregadio: as paradas e os cortes deslizam (frenagem × 0,5) e a bola quica menos (× 0,8). Durante o aviso, a chuva começa fraca. |
| **Raiz brotando** | Raízes sobem do chão em 3 pontos, a pelo menos 1,8 m um do outro. Durante o aviso, a terra treme e solta poeira. Quem estiver em cima (0,7 m) tropeça por 0,6 s e é empurrado para fora. As raízes ficam 5 s como obstáculo, e ninguém passa por elas a pé. |

### Órbita
| Evento | Efeito |
|---|---|
| **Gravidade zero** | 4 s: a bola flutua (gravidade × 0,2) e os pulos sobem mais e caem devagar (gravidade do pulo × 0,7). Pontinhos de poeira sobem pela quadra. A especificação pedia × 0,1, mas um arremesso que sobe a 6 m/s chegaria a 18 m e ficaria no ar mais que o próprio evento. O "chão × 0,4" virou só a gravidade do pulo, porque com × 0,4 um pulo passaria de 6 m. |
| **Portais** | Dois portais (azul e laranja) aparecem por 8 s, um em cada meia quadra, a 4–6,5 m do meio e 1,9 m do chão. Durante o aviso, crescem. A bola solta que entra num (raio 0,9 m) sai pelo outro, no mesmo ponto do anel e com a mesma velocidade. Dá para arremessar através deles. |
| **Chuva de meteoros** | 3 meteoros caem do céu em 1,0 s, cada um sobre uma sombra que cresce no chão, a pelo menos 2,4 m uma da outra. Quem estiver dentro (1,3 m) quando caem fica 1,0 s no chão, e cada ponto vira uma cratera rasa por 4 s (anda mais devagar dentro, × 0,6). |
| **Aro em órbita** | Por 6 s, o aro de um lado gira (uma volta a cada 3 s) num círculo de raio 0,6 m que passa pelo lugar normal do aro e fica do lado da quadra, porque a tabela está atrás. Ele começa e para suave (0,5 s). Durante o aviso, o aro pisca. Tabela e suporte ficam parados. |

### Números ajustáveis (`mecanicas_basquete.json` → `caos.eventos`)

| Chave | Padrão | Faixa segura |
|---|---|---|
| `espera_inicial` / `espera` | 8 s / [10; 16] s | 5–15 / [8; 25] s |
| `aviso` | 1,0 s | ≥ 1,0 s (critério 1) |
| `volta_max` | 1,2 s | ≤ 1,2 s (critério 3) |
| `reposicao` | 1,5 s | 1–3 s |
| `vira_lata.velocidade` / `com_bola` | 5,2 / 3,6 m/s | `com_bola` abaixo de 4,2 (a perseguição dos bots, `bots_basquete.json`) |
| `pipa.corrida` / `pulo` / `tropeco` | 4,3 m/s / 0,35 m / 0,6 s | `corrida` acima da caminhada (3,8) |
| `moto.faixa` / `travessia` / `empurra` / `queda` | 1,5 m / 1,4 s / 1,4 m / 0,8 s | — |
| `cipo.perto_aro` / `pontos` / `do_aro` | 2,4 m / 3 / 4,6 m | — |
| `macaco.pega` / `alcance_chao` / `segura` | 1,2 m / 4 m / 2 s | — |
| `chuva.frenagem` / `quique` | 0,5 / 0,8 | 0,3–0,8 |
| `raiz.raio` / `tropeco` / `duracao` | 0,7 m / 0,6 s / 5 s | — |
| `gravidade_zero.bola` / `pulo` | 0,2 / 0,7 | 0,15–0,4 / 0,6–0,9 |
| `portais.raio` / `altura` | 0,9 / 1,9 m | — |
| `meteoros.raio` / `queda` / `buraco` / `lento` | 1,3 m / 1,0 s / 4 s / 0,6 | — |
| `aro_orbita.raio` / `volta` | 0,6 m / 3 s | 0,3–0,8 m |

### Critérios de aceite (fase 2)
1. Cada quadra só sorteia os próprios 4 eventos, todos com aviso de pelo menos 1,0 s.
   (testes do baralho; `verificar_basquete_caos.gd -- <quadra> 150 --eventos` nas três
   quadras: só os 4 da quadra, todos saíram.)
2. Nunca há dois eventos ao mesmo tempo, e nenhum começa durante um especial ou na
   reposição. (teste de `may_start`; a verificação conta 0 sobrepostos.)
3. Ninguém fica fora de jogo por mais de 1,2 s. (teste de `knock`; a captura põe o
   jogador no caminho e registra 0,8 s na moto, 0,6 s na raiz e 1,0 s no meteoro.)
4. Ferramenta de captura `tools/captura_basquete_eventos.gd`, como a do vôlei, com
   imagens de cada evento retidas em
   `production/qa/evidence/basquete-caos-eventos-2026-12-07/{basketball,jungle,space}/`.

**Ainda não visto em jogo de verdade:** a enterrada de 3 do Cipó da sorte. O valor é
coberto pelo teste, mas o voo do cipó até o aro não foi jogado. Os bots também não
desviam dos avisos de propósito; eles só se mexem com o jogo.

## Fase 3: Caos na LAN e mais cartas (feita)

- **LAN:** o anfitrião decide tudo (energia, sorteio de cartas, eventos e o resultado
  dos especiais). O estado do Caos vai junto do estado da partida que o anfitrião já
  manda ~30 vezes por segundo (`lan_state`, campo `caos`). Para caber no pacote, ele vai
  compactado num array (188 bytes).
  - O convidado roda o Caos em **modo espelho**: não sorteia nem decide nada, só
    desenha o medidor, a carta, a zona, os rastros, os textos grandes e os eventos.
  - Cada evento leva a semente do sorteio do anfitrião, então sombras, raízes,
    portais, faixa da moto e linha da pipa caem no mesmo lugar nas duas máquinas. O
    cachorro e o macaco vão com a posição a cada estado.
  - O convidado pede o especial com Z/R (mensagem confiável `chaos_power` com a
    tecla). O anfitrião decide como para qualquer atleta, sem mira: Meteoro e
    Teleguiado vão no aro, Ímã e Relâmpago no alvo mais próximo. Recusado ("fora de
    alcance"), o convidado vê o aviso.
  - Enquanto um especial move o convidado, o anfitrião ignora o controle dele.
  - Os anéis de impacto (efeito puro) só aparecem no anfitrião.
  - A escolha de Modo aparece na tela de criar sala, no lobby da sala e na Olimpíada
    em rede.
- **Cartas novas** (`caos.cartas`):
  - **Cesta móvel:** os dois aros deslizam na horizontal, em sentidos opostos (±1,2 m,
    4 s por ida e volta). A tabela fica parada.
  - **Bola pesada:**
    - passe de no máximo 8 m: mais longe, a bola cai antes, na mesma linha. O passe
      normal não tem alcance máximo, então o "× 0,7" virou essa distância
      (`passe_max`);
    - o arremesso de 3 vale 2 (`de_longe`). Enfraquecer a física faria toda bola de
      longe cair curta com a mira em primeira pessoa;
    - a enterrada vale +1 (`enterrada_bonus`).
- **Especiais extras (para trocar no perfil, futuramente):** Passe Bumerangue (a bola
  contorna a defesa até o colega) e Clone (um fantasma do atleta corre na direção
  contrária e engana os bots por 2 s). **Não feitos:** ficam para quando o perfil
  tiver a troca de especiais.

### Números ajustáveis (fase 3)

| Chave | Padrão | Faixa segura |
|---|---|---|
| `cartas.cesta_movel.amplitude` / `periodo` | 1,2 m / 4 s | 0,6–1,5 m / 3–8 s |
| `cartas.bola_pesada.passe_max` / `de_longe` / `enterrada_bonus` | 8 m / 2 / 1 | 6–11 m / 2 / 1–2 |

### Critérios de aceite (fase 3)
1. Partida 2×2 no Caos pela LAN, com o anfitrião e um convidado, nas três quadras: a
   mesma carta, os mesmos eventos e o mesmo placar nas duas máquinas
   (`tools/verificar_basquete_lan.gd` com `--caos`). Resultado de 2026-12-07: iguais
   nas três quadras (por exemplo, Urbana com cartas Bola pesada → Bola quente → Aro
   gigante, eventos Moto → Apagão → Vira-lata, placar 0 × 3).
2. O especial do convidado sai em até 150 ms na rede local: 19–20 ms sem tela e 47 ms
   com tela (xvfb), do pedido até o Meteoro aparecer na tela do próprio convidado.
   O Meteoro fez a cesta de 3 nas três quadras.

**Ponto de atenção da rede (já existia antes do Caos):** o estado de uma partida 2×2
normal já tem 1.420 bytes, acima do MTU (1.392) para pacotes não confiáveis. O Godot
avisa e a perda de pacotes sobe um pouco. O Caos soma 188 bytes.
