# Golfe — Modo Caos (especificação)

Complementa o golfe normal (`game/golf/`, regras em `game/data/golfe.json`).
Escolhido no menu do golfe ("Modo: Normal | Caos"); o golfe normal não muda.
Ideias do autor do Recanto (2026-11-25), em três fases. Fase 1 feita (commit
8797d5b), fase 2 feita (commit 27ab58a); a fase 3 está especificada no fim.

## Visão geral

Golfe de verdade, mas com uma regra maluca diferente a cada buraco (as **cartas
do caos**), bolas que se empurram como na sinuca e uma tacada especial, o
**Terremoto**: a bola cai, gruda no chão e uma onda de choque arremessa as bolas
de quem estiver por perto, às vezes para dentro do lago. Ganha quem fizer menos
tacadas, como sempre; o caos serve para embaralhar a liderança.

## Fantasia do jogador

"Eu estava ganhando e o Luis me jogou no lago com um terremoto." Cada buraco tem
cara própria (lua, gelo, furacão), e quem está atrás sempre tem uma carta na
manga: a energia enche mais rápido para quem está perdendo.

## Regras (fase 1)

### Modo e menu
- Página de partida local do golfe: nova escolha **Modo: Normal | Caos**.
  `golfe_settings.chaos: bool` (o `normalize()` mantém; o padrão é `false`).
- O título da apresentação e o HUD mostram "GOLFE CAOS".
- **Fase 1: só partida local** (com bots). Na LAN a escolha fica escondida até a
  sincronização das cartas, da energia e das várias bolas ser feita.

### Cartas do caos (uma por buraco)
No início de cada buraco o anfitrião sorteia uma carta. Não se repete a do buraco
anterior, e uma carta só entra no sorteio se fizer sentido no buraco ("Maré alta"
exige bunker). Ela aparece em destaque com o nome do buraco ("CARTA: LUA") e fica
escrita no HUD, abaixo do placar, durante todo o buraco. Vale para todos, bots
incluídos (eles planejam com ela).

| Carta | Efeito | Números (tuning `caos.cartas`) |
|---|---|---|
| **Lua** | gravidade menor: a bola sobe e voa muito mais | gravidade × 0,55 |
| **Furacão** | vento forte que muda a cada tacada | vento máx. × 3 (18 m/s); novo vento sorteado antes de cada tacada |
| **Green de gelo** | a bola corre muito mais no green e mais no fairway | atrito ao rolar: green × 0,35; fairway e tee × 0,6; o peso da inclinação também × 0,35 (só com o atrito menor, a bola acelerava em qualquer descida, saía do green e todos recolhiam a bola) |
| **Pula-pula** | a bola quica alto e não perde embalo ao cair | quique × 2,5 (no máx. 0,8); retenção = 1 em todo terreno |
| **Maré alta** | os bunkers ficam alagados: cair neles é água | lie `bunker` vira `agua` (+1, volta para onde bateu); os bunkers aparecem com água por cima |
| **Bola-bomba** | a bola tem pavio: quem não acertar o buraco até a tacada do pavio explode e volta para onde bateu | pavio = par + 1 (`bomba_pavio_extra` = 1; com 0 nem os bots acertavam a tempo); ao parar fora do buraco na tacada do pavio: explosão, +1, a bola volta para onde foi a última tacada (no tee, num par 5 ninguém terminava o buraco); explode **uma vez por buraco** (com o pavio reiniciando, quem explodia chegava às 8 tacadas antes de terminar); nunca passa do limite de tacadas |

- "Recolhe a bola" (máx. 8 tacadas, `regras.max_tacadas`) continua valendo em todas
  as cartas, e por isso a bomba nunca prende ninguém no buraco.

### Bola bate na bola (sempre ligado no Caos)
- A bola em movimento bate numa bola parada de outro jogador (que ainda não acertou o buraco)
  quando os centros chegam a menos de **0,35 m** (raio arcade generoso,
  `caos.colisao_raio`) e a bola em movimento está a menos de **0,5 m** do chão.
  Bolas no ar, acima disso, passam por cima.
- Choque frontal simples: a parada sai com a velocidade da que bateu projetada na
  linha entre os centros × **0,9** (`caos.colisao_transfere`). A que bateu fica com
  o resto (componente perpendicular) × 0,9.
- A bola empurrada é simulada com a física normal até parar, junto com a da tacada.
  O turno só passa quando **todas** pararam.
- A bola empurrada segue as regras normais e conta para o **dono**: água ou fora
  dá +1 e ela volta para onde estava antes do choque; se cair no buraco, ele
  acertou (com as tacadas que já tinha).
- Mensagem "BATEU NA BOLA DE <nome>!" e um som de choque.

### Terremoto (tacada especial)
**Energia** (0 a 1 por jogador, só no Caos):
- tacada perfeita (marca na zona perfeita): **+0,20**;
- bola que para no fairway ou no green: **+0,15**;
- sua bola empurrada por outra ou arremessada por terremoto: **+0,20** (consolo);
- **bônus de virada:** cada ganho × (1 + min(tacadas atrás do líder × 0,15; 0,75));
- teto 1,0. Usar o Terremoto zera. A energia continua de um buraco para o outro.

**Usar:** com a energia cheia, na mira, a tecla **Especial** (R / botão B do
controle, nova ação `especial` em `teclas_esportes.gd`) arma o Terremoto ("TERREMOTO
ARMADO", e o marcador de queda fica vermelho e mostra o anel da onda). Apertar de novo
desarma. A energia só é gasta quando a bola sai.

**Efeito:**
1. A tacada voa normalmente (com a carta do buraco).
2. No **primeiro toque no chão** a bola gruda: velocidade zero, fica ali. Se o
   toque for água ou fora, vale a regra normal (+1, volta), não há onda, e a energia
   já foi gasta.
   Se tocar dentro do raio de captura do buraco, cai no buraco.
3. **Onda de choque** no ponto do toque, raio **R = 14 m** (`caos.terremoto_raio`):
   toda bola parada de outro jogador (que ainda não acertou o buraco) a uma
   distância d < R é arremessada para longe do centro com velocidade horizontal
   lerp(**20**, **7**, d/R) m/s e vertical **7** m/s (`caos.terremoto_forca`), depois
   segue a física normal. Pode ir para a água, para fora ou para o buraco, com as
   mesmas regras da bola empurrada (conta para o dono).
4. Visual: anel que se expande até R em 0,5 s, poeira/estilhaços, tremor de câmera
   e som forte (reaproveitar `chaos_fx_kit.gd` do vôlei quando servir).

**Bots:** armam o Terremoto quando têm energia cheia e o ponto onde a bola planejada
cai fica a menos de R de alguma bola rival. Fora isso, guardam a energia.

### HUD
- Carta do buraco: uma **carta de verdade** (`game/golf/carta_caos_golfe.gd`): moldura na
  cor da carta (só a paleta de `docs/identidade-visual`), desenho próprio (lua, furacão,
  cristal de gelo, bola quicando, ondas, bomba), nome e regra. Ela vira no centro da tela
  quando o buraco começa (depois da apresentação), fica 2,4 s e encolhe para baixo do
  placar, onde continua durante o buraco. O texto do placar só mostra o pavio da bomba.
- Energia: medidor fino acima da barra de força, "ESPECIAL NN%" (LAVENDER) e
  "TERREMOTO · PRONTO (R)" (YELLOW) quando cheio. No minimapa, a onda aparece como um anel.
- Bola-bomba: o pavio fica junto ao placar ("pavio 2/4").

## Fórmulas

- Ganho de energia: `ganho = base × (1 + min(atrás × 0,15; 0,75))`, onde `atrás` =
  total de tacadas do jogador − menor total entre os jogadores (≥ 0).
- Choque: `n = (p_parada − p_movel).normalized()` (no plano); `v_parada = n ×
  max(0; v_movel·n) × 0,9`; `v_movel' = (v_movel − n × (v_movel·n)) × 0,9`.
- Onda: `s = lerp(20; 7; d/R)`; `v = (dir_horizontal × s) + (0; 7; 0)`.
- Cartas mexem só em multiplicadores da física da bola (por bola, não no tuning
  global), para que a simulação dos bots use a mesma física.

## Casos de borda

- Duas bolas paradas no mesmo ponto (tee): a bola empurrada também pode empurrar
  outras (cadeia), até 3 níveis; depois disso, as bolas passam umas pelas outras.
- Bola empurrada para dentro do buraco de quem ainda não jogou: conta como acerto do dono.
- Terremoto quando todos os rivais já acertaram o buraco: a bola gruda e a onda sai, sem efeito.
- Pavio da bomba na mesma tacada que a água: primeiro a água (+1, volta), depois o pavio.
- Furacão com o putter: vale (no green o vento já não pesa na bola rolando).
- Maré alta não altera a lama.

## Dependências

- `game/golf/bola_golfe.gd` (multiplicadores por bola; aderência no primeiro toque).
- `game/golf/golfe.gd` (cartas, várias bolas em movimento, energia, HUD, bots).
- `game/golf/campo_golfe.gd` (lie de bunker na maré; água sobre os bunkers).
- `game/ui/sports_launcher.gd` (escolha do modo), `game/core/teclas_esportes.gd`
  (ação `especial`).
- `game/data/golfe.json`, nova seção `caos` com todos os números acima.

## Números ajustáveis (`golfe.json` → `caos`)

`cartas.{lua.gravidade, furacao.vento, gelo.green, gelo.fairway, pulapula.quique,
pulapula.quique_max}`, `bomba_pavio_extra` (0 = par), `colisao_raio`,
`colisao_altura`, `colisao_transfere`, `energia.{perfeita, bom_lugar, consolo,
virada_por_tacada, virada_max}`, `terremoto_raio`, `terremoto_forca.{perto, longe,
altura}`, `bot_terremoto` (liga ou desliga o uso pelos bots).

## Critérios de aceite (fase 1)

1. Com Modo Normal, o golfe é idêntico ao de hoje (os testes atuais passam sem mudança).
2. No Caos, cada buraco mostra uma carta; duas seguidas nunca são iguais; "Maré
   alta" só aparece em buraco com bunker. *(teste unitário do sorteio)*
3. Lua: o mesmo driver voa mais longe que com a gravidade normal (simulação).
   Gelo: um putt igual rola mais longe. Pula-pula: mais quiques. *(testes da física)*
4. Uma bola rolando que passa a < 0,35 m de uma parada a empurra; a empurrada
   que entra na água dá +1 ao dono e volta para onde estava. *(teste)*
5. O Terremoto gruda a bola no primeiro toque (sem rolagem) e arremessa as bolas a
   menos de R; as bolas a mais de R não se mexem. *(teste)*
6. A energia sobe com os ganhos acima, com bônus de virada, e zera ao usar. *(teste)*
7. Bola-bomba: na tacada do pavio fora do buraco, +1 e a bola volta para onde foi a última tacada. *(teste)*
8. Uma partida inteira de Caos com bots termina sem travar (`tools/verificar_golfe.gd
   --caos`), com capturas da carta, do Terremoto e do choque entre bolas em
   `production/qa/evidence/`.

## Fase 2 (especificação)

### Power-ups (caixas no fairway)
- **Caixas:** até 3 por buraco (`caos.caixas.por_buraco`), no fairway, a 30 %, 50 % e
  70 % do caminho do buraco, deslocadas para o lado até 60 % da meia-largura do fairway.
  Não ficam a menos de 30 m do tee ou do green nem na água. As posições são sorteadas
  a partir do nome do buraco, e por isso são as mesmas em todas as telas da LAN.
  Visual: um cubo colorido com "?" que gira e flutua a 0,8 m do chão.
- **Pegar:** uma bola (de tacada ou empurrada) que passa (rolando, ou voando a até
  2,5 m acima da caixa) ou para a menos de **6 m** de uma caixa (`caos.caixas.raio`,
  `caos.caixas.altura`; com 3 m e só rolando, quase ninguém pegava) pega a caixa para o **dono** da bola, que
  recebe um item sorteado com peso igual entre os três. Cada jogador guarda **um**
  item: com a vaga ocupada, a bola passa e a caixa fica. Cada caixa sai uma vez por buraco.
- **Usar:** na mira, a tecla **Item** (F / botão A, nova ação `item`) arma e desarma o
  item ("FOGUETE PRONTO"). Ele é gasto quando a bola sai e pode ser usado junto com o Terremoto.
  O item não usado continua para o buraco seguinte.

| Item | Efeito na próxima tacada | Números (`caos.itens`) |
|---|---|---|
| **Foguete** | a bola sai muito mais rápida, com rastro de fogo | velocidade de saída × 1,35 (cerca de +60 % de distância) |
| **Ímã** | rolando a menos de 12 m do buraco, a bola vira para ele e ganha um empurrão leve | direção vira 3/s para o buraco; empurrão 0,8 m/s² (pouco acima do atrito do green; um puxão de 3 m/s² fazia a bola passar rápido demais para cair); velocidade de captura × 1,6 |
| **Fantasma** | a bola atravessa árvores, pedras, prédios, veículos e bichos, e não empurra outras bolas | — |

- Bots: o **ímã** quando estão no green a mais de 3 m; o **foguete** quando o buraco
  está além do alcance do taco × 1,1 (fora do green); o **fantasma** quando o plano
  sem ele bate num obstáculo. Planejam com o item armado.

### Capivara ladra
- Nos buracos com capivara (`movers` do tipo `capivara`): uma bola que para a menos
  de **4 m** de uma capivara (`caos.capivara.raio`) é levada por ela: anda nas costas da
  capivara por **5 s** (`caos.capivara.tempo`) e é largada onde ela estiver. Mensagem
  "A CAPIVARA LEVOU A BOLA DE <nome>!".
- Sem penalidade. Se o ponto de largar for água ou fora, a bola volta para onde foi pega
  ("a capivara desistiu"). Uma bola no buraco não é levada. O próximo turno espera a capivara largar a bola.

### Trânsito turbinado
- No Caos, a bola atingida por um **veículo** (carro, carrinho ou bicicleta; não a
  capivara) é arremessada: soma à bola a velocidade do veículo × **2,2**
  (`caos.transito.multiplica`) e, para cima, pelo menos **6 m/s** (`caos.transito.sobe`).
  Mensagem "ATROPELOU A BOLA!". No golfe normal, o veículo continua só passando a
  própria velocidade para a bola, como hoje.

### Caos na LAN
- "Criar sala" mostra o Modo, e a escolha vai na configuração da rodada para todos.
- O anfitrião sorteia a carta. O snapshot leva a carta e, por jogador, energia, Terremoto
  armado, item, item armado, pavio e se a bomba já explodiu, além das caixas já pegas.
  O convidado não sorteia nada: monta o buraco com a carta do anfitrião (a maré
  inclusive) e esconde as caixas pegas.
- As teclas Especial e Item do convidado vão para o anfitrião, como a tacada.
- Eventos: "terremoto" (anel e tremor na posição); mensagens e sons já vão.

### Critérios de aceite (fase 2)
1. As caixas do mesmo buraco caem no mesmo lugar sempre, e nunca na água nem perto do tee ou do green. *(teste)*
2. A bola que para a menos de 6 m de uma caixa dá um item ao dono; com a vaga
   cheia, a caixa fica. *(teste)*
3. Foguete: o mesmo driver vai mais longe. Ímã: um putt que pararia a 1,5 m do buraco
   entra. Fantasma: a bola atravessa uma árvore que a faria voltar. *(testes da física)*
4. A bola parada a menos de 4 m de uma capivara é levada e largada em outro ponto
   sem penalidade; se cairia na água, volta para onde foi pega. *(teste)*
5. No Caos, a bola atingida por um carro sai mais rápida e mais alta do que no golfe
   normal. *(teste)*
6. Na LAN, o convidado vê a mesma carta, as mesmas caixas e os itens do anfitrião
   (teste do pacote: o que o anfitrião empacota volta igual depois de aplicado).
7. Partidas inteiras de Caos com bots no Centro, no Morro e na Orla terminam sem
   travar; capturas da caixa, do item em uso, da capivara e do atropelamento em
   `production/qa/evidence/`.

## Fase 3 (especificação)

Decisões do autor (2026-11-25): Corrida com pontos por chegada; Corrida local **e**
na LAN; Corrida como formato dos dois modos (Normal e Caos); os bots às vezes
tentam o telhado.

### Buraco no telhado (Centro, só no Caos)
- Em cada buraco de cidade (`"city": true`), um prédio é o **prédio do telhado**: entre
  os prédios de 16 a 34 m de altura, o mais perto da linha reta do tee ao green
  (o atalho). A escolha é a partir do buraco, e por isso é a mesma em todas as telas.
- O prédio ganha um telhado plano com grama, um **buraco com bandeira** no meio e
  mureta baixa. No minimapa ele aparece como uma bandeirinha a mais.
- **Física:** as paredes continuam batendo a bola de volta (os "postes" de hoje). Uma
  bola que chega **por cima** (a até 0,6 m abaixo do topo) pousa no telhado, que
  é o terreno `telhado` (quica e rola como o fairway). Da beirada, a bola cai
  (passa a voar) até o chão.
- **Buraco do telhado:** vale como acertar o buraco, com as tacadas que a pessoa tem
  ("BURACO NO TELHADO!"). Mesmo raio e mesma velocidade de captura do buraco normal.
- Dá para jogar **a partir do telhado** (terreno `telhado`: os tacos do fairway, sem driver nem putter).
- **Bots:** quando o buraco do telhado está ao alcance do taco e mais perto que o
  buraco de verdade, tentam o telhado com chance de **35 %** (`caos.telhado.bot`),
  se a simulação da tacada termina no telhado; senão, jogam como sempre.

### Corrida (formato: "Tacadas | Corrida", Normal ou Caos, local e LAN)
- **Todos jogam ao mesmo tempo:** não há vez. Cada jogador, com a bola parada,
  mira, escolhe taco e bate quando quiser (as mesmas 3 batidas do medidor). As bolas
  voam juntas e se empurram, no Caos.
- **Pontos por chegada:** em cada buraco, quem acerta primeiro ganha **3** pontos, o segundo **2**,
  o terceiro **1** e o quarto **0** (`corrida.pontos`). Quem recolhe a bola (8 tacadas) ou
  não termina a tempo ganha 0.
- **Prazo:** quando o primeiro acerta, os outros têm **45 s** (`corrida.prazo`) para
  terminar; o que sobrar acaba com 0 pontos. O buraco também acaba quando todos acertam.
- **Vencedor:** mais pontos; empate desempata por menos tacadas no total.
- **Placar:** o cartão mostra os pontos de cada buraco e o total de pontos; as tacadas
  ficam como desempate.
- **Bots:** pensam como hoje, mas com um tempo de reação de **0,8 a 2,0 s**
  (`corrida.reacao`) depois que a bola deles para, para que a pessoa possa disputar.
  Um planejamento por vez (os planos não rodam juntos).
- **Câmera e HUD:** sempre a sua bola e a sua mira; o medidor é o seu. Um aviso no
  topo mostra o prazo ("TEMPO: 32 s") depois do primeiro acerto.
- **Esperando:** quem já acertou fica olhando o campo (câmera aberta) até o buraco acabar.
- **LAN:** cada pessoa tem a própria mira e o próprio medidor. O anfitrião guarda o estado de
  cada jogador (fase da tacada, mira, marca, força). O snapshot leva isso por jogador,
  mais pontos e ordem de chegada. O convidado segue a própria bola e roda o próprio
  medidor na tela, como hoje; as batidas vão com a marca que ele viu.

### Critérios de aceite (fase 3)
1. O prédio do telhado é sempre o mesmo num buraco de cidade e fica entre 16 e 34 m. *(teste)*
2. Uma bola que cai por cima no telhado fica nele (terreno `telhado`); uma que bate
   na parede volta; uma que rola para fora da beirada cai na rua. *(testes da física)*
3. A bola que cai no buraco do telhado conta como acerto do buraco. *(teste)*
4. Corrida: os pontos seguem a ordem de chegada (3, 2, 1, 0); quem recolhe a bola
   fica com 0; vence quem tem mais pontos e, empatado, menos tacadas. *(teste)*
5. Corrida: duas bolas de jogadores diferentes podem estar no ar ao mesmo tempo, e o
   buraco acaba no prazo depois do primeiro acerto. *(teste)*
6. Partida de Corrida com bots (Normal e Caos) termina sem travar
   (`verificar_golfe --corrida`); na LAN com dois processos, o convidado bate enquanto
   o anfitrião também joga (`verificar_golfe_lan --corrida`). Capturas do telhado e da
   Corrida em `production/qa/evidence/`.

## Fase 4 — atravessar o terreno (2026-12-08)

Pedido depois de jogar: o golfe ainda estava injogável. Vale para o Golfe Normal e para o Caos.

### Terreno: montanhas e rios (todos os 33 buracos, os 5 campos)
- **Saída no alto de uma montanha, green no alto de outra.** No meio há 1 a 3 vales
  (um a cada ~240 m de buraco, `campo_golfe.gd` `VALLEY_EVERY`). Montanhas no meio
  têm um platô de pouso (`PLATEAU`). Os picos ficam entre 26 e 46 m (na cidade são morros de 9 a 16 m). Cada
  pico fica limitado ao espaço que a encosta tem.
- **Encostas onde a bola para:** inclinação máxima **0,5** (`MAX_FACE`). Uma aproximação curta
  fica na encosta e não rola de volta para o rio. Margens de água sobem a 0,45 e depois
  a 0,5 (`BANK_SLOPE`, `BANK_CLIMB`). Fora do caminho, a altura mistura as pernas do
  buraco (`_soft_path_y`, `PATH_BLEND` 10 m), então curvas não viram penhascos.
- **Um rio em cada vale**, de lado a lado do buraco (fica longe da saída, do green
  e da rua). Para a bola ele é **água** (regra de água de sempre). A pé, **atravessa
  nadando, mais devagar** (`WADE_SPEED` 0,45), sem morrer e sem penalidade.
- **Ponte de madeira** onde o caminho cruza o rio. Ela cobre toda a água no caminho; se o rio
  cruza um lago, a ponte é longa. Na ponte se anda no deck (`BRIDGE_DECK` 1,3 m acima da água).

### Andar até a bola (Normal e Caos, tacadas; a Corrida segue teleportando)
- Depois da tacada **ninguém é teletransportado.** A pessoa fica onde bateu e anda
  até a bola. Os bots andam (7 m/s, correndo 12 m/s na vez ou de longe), contornam lava e
  abismo, atravessam a água devagar e passam pelas pontes.
- O bot só bate quando chega à bola. Se foi arremessado ou morreu no caminho, sai de novo.
  Se em 30 s (`BOT_WALK_GIVEUP`) ainda não chegou, é posto na bola, para a rodada nunca travar.

### Golfe Normal é só golfe
- Sem caixas, sem itens, sem especial, sem animais ladrões, sem carta, sem bombas,
  sem obstáculos do Caos (rebatedores, máquinas, aros, lama, impulsos). Fica o campo:
  rios, lagos, areia, árvores e o vento.

### Tacos e inclinação
- Alcance (`golfe.json` "tacos"): Driver **300 m**, Madeira 3 262, Ferro 5 215,
  Ferro 7 175, Wedge 125.
- **W / S na mira** inclinam a tacada de **−10° a +25°** sobre o ângulo do taco, com teto de
  62° (`inclinacao`). Não vale no putter. A inclinação volta a 0 a cada vez.
  O HUD mostra "inclinação +N° (W/S)". Os bots tentam a tacada normal e, se ela não
  acaba em jogo, a alta (+18°, `inclinacao.bot`).
- Os bots descartam uma tacada que volta encosta abaixo (que fica a menos de um terço
  do caminho ao alvo). A correção de mira deles é de no máximo ~30° por tentativa,
  e só quando a bola foi para a frente.

### HUD: onde está a sua bola
- Com a bola parada longe de você, aparece uma etiqueta na sua cor sobre a bola,
  "SUA BOLA · N m". Se a bola está fora da tela, vira uma seta na borda. O mapa desenha a sua bola por cima,
  maior, com um anel pulsando e uma linha tracejada de você até ela.

### Caos: menos caixas, armas em primeira pessoa, bombardeio avisado
- **Caixas:** 4 por buraco (`caixas.por_buraco`, nenhuma extra nas laterais). Uma caixa pega volta
  em outro lugar só depois de **25 s** (`caixas.respawn`).
- **Armas (canhão, raio, guerra):** mirar é em **primeira pessoa**. A câmera fica nos olhos, há uma
  mira no centro, e a arma aparece em primeiro plano com as mãos. O tiro sai do olho.
  Em terceira pessoa a arma fica no ombro: a mão do gatilho segura o cabo e a outra, a frente.
- **Zona de Guerra (carta):** a cada 12 s (`eventos_carta.guerra_intervalo`) cai **uma**
  bomba ao lado de uma bola parada. Nunca cai na de quem está jogando nem perto de quem está batendo.
  Um **círculo vermelho no chão** avisa **2,2 s** antes (`guerra_aviso`). A bomba só
  **empurra um pouco** a bola (`guerra_empurrao` [8, 3,5] m/s, `guerra_sobe` 4 m/s):
  não arremessa atletas, e o escudo protege. O item Guerra (3 salvas) também avisa, 1,2 s antes.

### Critérios de aceite (fase 4)
1. Todo buraco de todo campo cruza ao menos um rio. A saída e o green ficam ≥ 10 m acima
   do ponto mais baixo do caminho (cidade ≥ 6 m). *(teste `golfe_montanhas_test`)*
2. Sob a ponte é água para a bola; na ponte se anda no deck; ao lado se atravessa
   com água pela cintura. *(teste)*
3. Uma bola lenta num platô de montanha para lá. *(teste)*
4. No Normal não há caixas, itens, animais ladrões nem obstáculos do Caos. *(testes)*
5. Inclinação: +25° lança mais alto que 0°, e mais que o teto não passa do teto. W/S não
   inclinam o putter. *(testes)*
6. Depois da tacada a pessoa fica onde estava e o bot anda até a bola. Um bot tirado do
   caminho sai de novo e nunca trava a vez. *(testes)*
7. Zona de Guerra: a bomba é marcada ao lado da bola parada de outro, avisa antes e
   só empurra a bola. *(teste)*
8. Um bot de frente para uma encosta que não alcança continua mirando para a frente e não
   chama a tacada de segura. *(teste de regressão, visto falhando sem a correção)*
9. Partidas com bots, Normal e Caos, terminam (`verificar_golfe`, `--caos`). Capturas em
   `production/qa/evidence/golfe-montanhas-2026-12-08/` (`captura_golfe_montanhas.gd`).
