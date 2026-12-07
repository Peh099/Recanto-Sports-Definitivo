# Ficha do Atleta (atributos e especialidades)

> Código: `game/core/atributos_atleta.gd` · Valores: `game/data/atributos.json` ·
> Perfil: `game/avatar/perfil_ui.gd` (aba FICHA) · Testes: `tests/unit/atributos/`

## 1. Visão geral

Cada atleta tem uma **ficha** com cinco atributos de 1 a 10 (Velocidade, Força,
Técnica, Alcance, Fôlego). Ela nasce do **corpo** (altura e porte, os sliders do
perfil), de um **estilo de jogo** e de até **duas especialidades**. Em cada
esporte os atributos viram multiplicadores pequenos (±15%) sobre o que o
esporte já calcula, e as especialidades **ativam durante a partida** (EM CHAMAS,
VIRADA, DECISIVO), junto com a fadiga. Referência de gênero: fichas de
personagem dos jogos esportivos de arcade (velocidade × força × técnica).

## 2. Fantasia do jogador

"Meu atleta é diferente do seu." O alto domina a rede e o garrafão; o baixo é
rápido, técnico e não cansa. Escolher o estilo e as especialidades é montar um
personagem, e ver a especialidade acender no meio da partida é o momento de
virada.

## 3. Regras

1. **Atributos-base** = `base` (5) + corpo + pontos do estilo, presos entre
   `minimo` (1) e `maximo` (10).
2. **Corpo** (sliders de −1 a 1): altura soma Alcance e tira Velocidade e
   Técnica; porte soma Força e tira Velocidade e Fôlego. Mais baixo e mais
   esguio fazem o contrário.
3. **Estilo de jogo** (um entre seis: Equilibrado, Velocista, Potência,
   Técnico, Defensor, Saltador): desloca pontos entre atributos.
4. **Especialidades** (até `especialidades_max` = 2, sem repetir): bônus de
   contexto ou estados temporários (tabela em `atributos.json`).
5. **Na partida**, para cada atleta:
   - EM CHAMAS (Mão quente): dois pontos seus seguidos, sem o time perder um
     ponto no meio → +2 Força e Técnica por 12 s.
   - VIRADA (Resiliente): o time perdeu 2 pontos seguidos → +1,5 em tudo por 10 s.
   - DECISIVO: vôlei com um time a 1 ponto do set (basquete: último minuto) →
     +1,5 Força e Técnica enquanto durar.
   - Fadiga: com a estamina abaixo de 35%, Velocidade e Força caem até −1,5
     (Pulmão de aço ignora).
   - Os atributos em jogo podem passar de 10 por bônus (até 12).
6. **Ponto "seu"**: o último toque do time que fez o ponto (ataque, saque,
   bloqueio). Erro do adversário não conta como ponto de ninguém.
7. **Bots amigos** (Luis, Hian, Anderson, Edinho, Gilvam, Marcos, Samuel,
   Pedro) têm a mesma ficha em todos os esportes (`game/core/bots_amigos.gd`):
   o corpo do catálogo do vôlei (altura e porte) + um estilo fixo — Luis
   Saltador, Hian e Anderson Velocista, Edinho Técnico, Gilvam e Pedro
   Potência, Marcos Defensor, Samuel Equilibrado. Sem especialidades. No vôlei
   eles mantêm os multiplicadores de velocidade e alcance do catálogo (já
   ajustados) e o estilo define força, técnica e estamina; no basquete
   (escolhidos pelo nome) e no futebol a ficha inteira vem de corpo + estilo.
   Os outros bots (basquete "Automático", CPUs do tênis) têm o corpo + um
   estilo por vaga.
8. A ficha vive no visual (`look.ficha`), então vai para o save e para a LAN
   junto com a aparência. Na LAN a simulação (e os estados) roda no anfitrião.

## 4. Fórmulas

- Atributo: `A = clamp(base + Σ corpo[s]·slider + estilo[s], minimo, maximo)`
- Corpo e estilos somam **zero** pontos: toda vantagem tem um custo.
  Ex.: altura +1 → Alcance +2,5, Velocidade −1,25, Técnica −1,25.
- Multiplicador em jogo: `m(A) = 1 + (A − base) / (maximo − base) · efeito_maximo`
  → A = 10: ×1,15 · A = 5: ×1,00 · A = 1: ×0,88.
- Gasto de estamina: `custo = (2 − m(Fôlego)) · (0,7 com Pulmão de aço)`.
- Fadiga: `f = clamp((inicio − estamina%) / inicio, 0, 1)`; Velocidade e Força
  perdem `f · fadiga_maxima`.

Variáveis: `slider` ∈ [−1, 1]; `A` ∈ [1, 10] (base) ou [1, 12] (em jogo);
`m` ∈ [0,88, 1,21]; `estamina%` ∈ [0, 1].

Exemplos (valores atuais):
- Alto (altura 0,9), porte 0,2, Saltador: Alcance = 5 + 2,5·0,9 + 2,5 = 9,75 →
  m = 1,143; Velocidade = 5 − 1,25·0,9 − 1,25·0,2 = 3,63 → m = 0,959;
  Técnica = 5 − 1,125 − 1,5 = 2,38. Com Muralha no bloqueio: 11,75 → m = 1,203.
- Baixo (−0,9), esguio (−0,4), Velocista + Arranque: Velocidade = 5 + 1,125 +
  0,5 + 2 = 8,63 (+1,5 em jogo = 10,13 → m = 1,154); Alcance = 5 − 2,25 − 1,5 = 1,25.
- Estamina a 0% sem Pulmão de aço: Velocidade 5 → 3,5 (m = 0,955).

**Vôlei (fase 1):**

| Atributo | Onde entra |
|---|---|
| Velocidade | `move_scale` do corpo (deslocamento) |
| Força | potência do ataque × m(Força); saque × m(Força, "saque") |
| Técnica | qualidade da recepção × m(Técnica, "recepcao") (máx. 1) |
| Alcance | `reach_scale` (toque e ataque) e raio do bloqueio × m(Alcance, "bloqueio") |
| Fôlego | `stamina_scale` (corrida e mergulho) |

**Basquete (fase 2):** `m` é `_attr(slot, atributo, contexto)` em
`game/basketball/basketball.gd`.

| Atributo | Onde entra |
|---|---|
| Velocidade | corrida, caminhada e marcação × m(Velocidade) (`_run_speed`) |
| Alcance | impulso do pulo × √m(Alcance), ou seja, a altura do pulo × m; braço do toco + 0,8·(m(Alcance, "bloqueio") − 1) m |
| Técnica | faixa verde e folga do medidor × `precision_window(m)`; dispersão angular e de força no arremesso humano (`shot_dispersion`) e nos bots (`spread_scale(m)`); puxada para o arco ideal; precisão do passe; roubo: alcance da mão + 0,5·(m(Técnica, "recepcao") − 1) m |
| Força | velocidade de saída e distância máxima do arremesso × `power_scale(m(Força), 1,35)` (Canhão nos 3 pontos; o medidor mostra `LONGE DEMAIS` fora do alcance); velocidade do passe × m(Força); janela da enterrada × m(Força); proteção de posse |
| Fôlego | gasto da corrida e das ações × custo de estamina |

Ex.: Saltador alto (Alcance 9,75): impulso 7,1·√1,143 = 7,59 (pulo 14% mais
alto); corrida 6,1·0,959 = 5,85. Velocista baixo com Arranque: corrida
6,1·1,154 = 7,04.

Estados: "ponto seu" = cesta de quem arremessou ou enterrou (rebote/tapinha
sem arremessador não conta para ninguém); DECISIVO no último minuto da partida
com tempo, ou com um time a 2 pontos do alvo na partida sem tempo. O nome do
atleta fica amarelo EM CHAMAS e creme na VIRADA. Bots do basquete têm ficha do
corpo + um estilo por vaga (sem especialidades).

**Tênis (fase 3):** `m` é `_attr(slot, atributo, contexto)` em
`game/tennis/tennis.gd`.

| Atributo | Onde entra |
|---|---|
| Velocidade | deslocamento correndo e carregando o golpe × m(Velocidade) |
| Alcance | alcance da raquete (1,65 m, 2,3 m no trick) × m; altura máxima jogável 2,75 m × m; voleio na rede e bloqueio de Zone/Especial usam `"bloqueio"` (Muralha) |
| Força | velocidade da bola × `power_scale(m(Força), 1,30)` (Canhão no saque) e profundidade dos golpes |
| Técnica | margem da mira até a linha lateral e dispersão de mira/saque via `spread_scale(m)` e `skill_deficit(m)` (Defensor nato na devolução de saque e bloqueio); janela do saque `NICE!/GOOD!` e do bloqueio perfeito × `precision_window(m)` |
| Fôlego | o tênis não tem estamina: a energia do especial ganha por golpe × `endurance_gain()` (Fôlego + Pulmão de aço). Sem fadiga. |

Ex.: Saltador alto: raquete 1,65·1,143 = 1,89 m; deslocamento 6,3·0,959 =
6,04. Técnico baixo: margem 0,45·0,891 = 0,40 m (mira mais perto da linha).

Estados: "ponto seu" = o último a bater do time que fez o ponto (dupla falta
do adversário conta para quem recebeu, se foi o último a bater; senão para
ninguém). DECISIVO em ponto de game com 5+ games ou no tie-break. Nome do
atleta amarelo EM CHAMAS e menta na VIRADA. CPUs têm ficha do corpo + um estilo
por vaga. Na LAN a ficha é recalculada quando os visuais LAN chegam.

**Futebol (fase 4):** `m` é `attr.mult(atributo, contexto)` em
`game/soccer/soccer.gd`; a disputa do carrinho e a bola forte em
`game/soccer/regras_futebol.gd` (`tackle_odds`, `stop_pace`), com os pesos
em `game/data/futebol.json` (`disputa`).

| Atributo | Onde entra |
|---|---|
| Velocidade | corrida e arrancada × m (`_top_pace`: 6,0 / 8,4 m/s); velocidade do carrinho 10 × m |
| Força | velocidade do chute 14–27 m/s × `power_scale(m(Força), 1,25)` (Canhão fora da área); velocidade do passe × m(Força); **proteção da bola**: a chance do carrinho cai `peso_forca · (m(Força do dono) − 1)` |
| Técnica | erro do passe e da mira × `spread_scale(m)`; carrinho: `chance_base + peso_tecnica · (m(Técnica, "recepcao") de quem dá − m(Técnica) do dono)` (Defensor nato) |
| Alcance | domínio da bola 0,8 m × m; contra a bola do outro time (corte de passe, bloqueio de chute) × m(Alcance, "bloqueio") (Muralha); bola mais forte que se segura `bola_forte · m(Alcance, "bloqueio")`; alcance do carrinho 0,95 m × m(Alcance, "bloqueio"); goleiro: defesa 1,15 m × m(Alcance, "bloqueio") |
| Fôlego | gasto da arrancada e do carrinho × custo de estamina |

**Golfe (fase 5):** `game/golf/golfe.gd` + `game/golf/regras_golfe.gd`.

| Atributo | Onde entra |
|---|---|
| Velocidade | intensidade do efeito (topspin/backspin e draw/fade) × m(Velocidade) |
| Força | alcance dos tacos (exceto putter) × `power_scale(m(Força), 1,25)` (Canhão no tee), refletido no HUD (`club_reach`) e na trajetória |
| Técnica | zona perfeita do medidor × `precision_window(m)` (Defensor nato no putter); desvio angular de erro × `spread_scale(m)` e dispersão natural para técnica baixa (`skill_deficit(m)`) |
| Alcance | reduz a penalidade de rough e banca de areia (Muralha) |
| Fôlego | reduz o efeito do vento sentido pela bola via `endurance_gain()` (Fôlego + Pulmão de aço em `felt_wind`) |

**Sinuca (fase 6):** `game/billiards/billiards.gd` + `game/billiards/physics.gd` + `game/billiards/motion.gd`.

| Atributo | Onde entra |
|---|---|
| Velocidade | agilidade do giro de mira, carga da barra e deslocamento do avatar ao redor da mesa × m(Velocidade) |
| Força | velocidade de saída da bola branca × `power_scale(m(Força), 1,25)` (Canhão na saída / tacadas fortes) |
| Técnica | precisão angular na tacada humana (`aim_scatter`) e CPU (`spread_scale`), limite de efeito máximo (`max_spin_offset`), redução de deflexão lateral e resistência a escorregada da ponteira (Defensor nato em efeito/tabela) |
| Alcance | comprimento da linha guia de mira e vetor de direção da bola alvo (`aim_guide_reach`, Muralha) |
| Fôlego | desgaste do giz por tacada × `stamina_cost()` (Pulmão de aço conserva o giz e evita fadiga quando o giz cai abaixo de 35%) |

Estados na sinuca: encaçapar bola legal e manter a vez aciona `scored()` (EM CHAMAS após sequência com Mão quente); falta ou perda de vez em encaçapamento adversário conta `team_lost_point()` (VIRADA com Resiliente); quando qualquer equipe chega na bola 8, DECISIVO ativa. Bots amigos usam `bots_amigos.gd` e a apresentação `versus_intro.gd` exibe a ficha completa.

Chance do carrinho: `c = clamp(0,8 + 2,5·(mT_quem_dá − mT_dono) − 1,5·(mF_dono − 1), 0,45, 0,97)`.
Variáveis: `mT`, `mF` ∈ [0,88, 1,21]. Ex.: iguais e médios → 0,80; dono forte
(Força 7, m = 1,06) → 0,71 antes do limite. A técnica pesa mais que a força:
um Saltador alto e forte (Técnica 2,4) ainda perde a bola em 91% dos
carrinhos médios, contra 97% com força média.
Bola forte: `v_max = 17 · m(Alcance, "bloqueio")` → Saltador alto com
Muralha segura até 20,4 m/s (padrão 17).

Estados: "ponto seu" = o gol de quem chutou por último (gol contra não conta
para ninguém). DECISIVO no último minuto e no gol de ouro. O nome fica
amarelo EM CHAMAS e menta na VIRADA. Goleiros são sempre bots (estilo do
amigo); a pessoa joga na linha. Na LAN a ficha de cada pessoa vem do visual
dela e a partida roda no anfitrião.

## 5. Casos de borda

- Ficha ausente ou inválida (save antigo, outro cliente LAN): estilo
  Equilibrado, sem especialidades (`clean_ficha`).
- Especialidade repetida, desconhecida ou além de duas: descartada.
- Tentar marcar uma terceira especialidade no perfil: o cartão treme e nada
  muda (não troca uma escolhida em silêncio).
- Atributos que estouram a escala pelo corpo + estilo: presos em 1 e 10 (a
  soma deixa de ser 25 só nesses casos).
- EM CHAMAS ativo não reinicia ao marcar de novo; acaba pelo tempo.
- Replays e pausas não contam o tempo dos estados (o passo fixo não roda).

## 6. Dependências

- `game/avatar/avatar_look.gd` (`clean()` guarda e valida a ficha).
- `game/core/atributos_atleta.gd` (regras), `game/data/atributos.json` (valores).
- Vôlei: `game/volleyball/match.gd`, `sim/athlete_body.gd` (`stamina_scale`).
- Basquete: `game/basketball/basketball.gd`; tênis: `game/tennis/tennis.gd`.
- Futebol: `game/soccer/soccer.gd`, `regras_futebol.gd`, `game/data/futebol.json`.
- Bots amigos: `game/core/bots_amigos.gd` (estilo) e `game/volleyball/catalog.gd` (corpo).
- Apresentação antes da partida (`game/ui/recanto/versus_intro.gd`) mostra a ficha.

## 7. Ajustes (atributos.json)

| Ajuste | Valor | Faixa segura | O que muda no jogo |
|---|---|---|---|
| `efeito_maximo` | 0,15 | 0,08–0,25 | Peso geral da ficha. Acima de 0,25 a montagem decide mais que a habilidade. |
| `base` / `minimo` / `maximo` | 5 / 1 / 10 | fixos | Escala exibida; mudar exige revisar estilos e corpo. |
| `corpo.altura.alcance` | 2,5 | 1,5–3,5 | Quanto a altura vale em bloqueio/toco; as perdas devem somar o mesmo valor. |
| `corpo.porte.forca` | 2,5 | 1,5–3,5 | Quanto o porte vale em potência; idem. |
| `estilos.*.pontos` | ±0,5 a ±2,5 | soma 0, cada um ≤ 2,5 | Identidade de cada estilo; soma diferente de zero cria estilo dominante. |
| `especialidades_max` | 2 | 1–3 | Variedade de montagens; 3 começa a empilhar bônus demais. |
| `chamas_bonus` / `chamas_duracao` | 2 / 12 s | 1–3 / 6–20 s | Recompensa da sequência; longo demais vira bola de neve. |
| `chamas_acertos` | 2 | 2–4 | Frequência do EM CHAMAS. |
| `virada_bonus` / `virada_duracao` | 1,5 / 10 s | 1–2,5 / 6–15 s | Ajuda de quem está perdendo (anti-bola de neve). |
| `virada_derrotas` | 2 | 2–4 | Frequência da VIRADA. |
| `decisivo_bonus` | 1,5 | 1–2,5 | Peso do fim de set/jogo. |
| `muralha_bonus` / `defensor_bonus` / `canhao_bonus` | 2 | 1–3 | Força das especialidades de contexto. |
| `arranque_bonus` | 1,5 | 1–2 | Velocidade fixa extra (sempre ativa, por isso menor). |
| `pulmao_gasto` | 0,7 | 0,5–0,9 | Economia de estamina do Pulmão de aço. |
| `fadiga_inicio` / `fadiga_maxima` | 0,35 / 1,5 | 0,2–0,5 / 0,5–2,5 | Quando e quanto o cansaço pesa. |

## 8. Critérios de aceite

- [x] Corpo médio + Equilibrado = todos os atributos 5 (teste unitário).
- [x] Mais alto: mais Alcance, menos Velocidade e Técnica; a soma se mantém (testes).
- [x] Ficha inválida é limpa para o padrão (teste).
- [x] Mão quente, Resiliente, Muralha e fadiga/Pulmão de aço se comportam como
      descrito (testes de `Live`).
- [x] No vôlei, atleta alto Saltador tem alcance > 1,05 e bloqueio maior que o
      alcance com Muralha; baixo Velocista tem velocidade > 1,1 e gasta menos
      estamina; dois pontos acendem EM CHAMAS (`tools/verificar_atributos_volei.gd`).
- [x] Aba FICHA mostra radar, barras, estilo, especialidades e efeito no vôlei
      (captura em `production/qa/evidence/`).
- [x] No basquete, Saltador alto pula mais alto (impulso > 7,1·1,03) e corre
      menos; Muralha aumenta o braço do toco; bots têm estilo próprio; duas
      cestas acendem EM CHAMAS; Velocista baixo corre > 6,1·1,1, pula menos e
      gasta menos estamina (`tools/verificar_atributos_basquete.gd`).
- [x] No tênis, Saltador alto tem raquete > ×1,05 e anda menos; Canhão
      aumenta o saque mais que o golpe; CPU tem estilo próprio; dois pontos
      acendem EM CHAMAS e a partida segue; Técnico baixo anda mais, tem raquete
      menor, mira mais perto da linha e Defensor nato aumenta a janela do
      bloqueio perfeito (`tools/verificar_atributos_tenis.gd`).
- [x] No futebol, Saltador alto arranca menos (< 8,4 m/s); Muralha aumenta o
      alcance no bloqueio e segura chutes acima de 17·1,15 m/s; porte forte
      baixa a chance do carrinho e porte esguio aumenta; dois gols acendem EM
      CHAMAS; Velocista baixo arranca > 8,4·1,1 e gasta menos estamina
      (`tools/verificar_atributos_futebol.gd`).
- [x] Bots amigos têm o mesmo estilo em todos os esportes; no vôlei mantêm a
      velocidade do catálogo (testes `bots_amigos_test.gd`, verificações de
      basquete, vôlei e futebol).
- [ ] Partida LAN com duas máquinas conferindo fichas e estados.
