# Golfe — Modo Caos (especificação)

Complementa o golfe normal (`game/golf/`, regras em `game/data/golfe.json`).
Escolhido no menu do golfe ("Modo: Normal | Caos"); o golfe normal não muda.
Ideias do autor do Recanto (2026-11-25), em três fases. **Este documento detalha a
fase 1**; as fases 2 e 3 estão listadas no fim, para serem especificadas depois.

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
| **Bola-bomba** | a bola tem pavio: quem não acertar o buraco até a tacada do pavio explode e volta para o tee | pavio = par + 1 (`bomba_pavio_extra` = 1; com 0 nem os bots acertavam a tempo); ao parar fora do buraco na tacada do pavio: explosão, +1, bola no tee; explode **uma vez por buraco** (com o pavio reiniciando, quem explodia chegava às 8 tacadas antes de terminar); nunca passa do limite de tacadas |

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
- Carta do buraco: rótulo abaixo do placar ("LUA · gravidade baixa").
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
7. Bola-bomba: na tacada do pavio fora do buraco, +1 e a bola vai para o tee. *(teste)*
8. Uma partida inteira de Caos com bots termina sem travar (`tools/verificar_golfe.gd
   --caos`), com capturas da carta, do Terremoto e do choque entre bolas em
   `production/qa/evidence/`.

## Fases seguintes (a especificar)

- **Fase 2:** power-ups em caixas no fairway (foguete, ímã, fantasma), capivara
  ladra, trânsito do Centro rebatendo a bola, e o Caos na LAN.
- **Fase 3:** buraco no telhado (Centro) e o formato Corrida (todos jogam ao mesmo
  tempo).
