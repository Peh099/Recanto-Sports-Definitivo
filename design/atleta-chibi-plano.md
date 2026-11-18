# Plano — Atleta chibi harmonizado

**Data:** 2026-11-13
**Decisões:** manter proporções chibi · plano antes do código.
**Objetivo:** um atleta chibi em que rosto, cabelo, roupa e acessórios combinam entre si — nada
flutua, nada fica esticado, sem primitivas soltas. Perfis salvos continuam funcionando.

## Rumo atual (2026-11-14): corpo-base careca e sem roupa

Pedro criou `D:imagensmodelo-sem-roupa.glb` (careca, rosto liso, sem roupa). Ele é a base:

- `tools/blender/rig_atleta_corpo.py -- modelo-sem-roupa.glb game/avatar/atleta_corpo.glb game/avatar/atleta_referencia.glb`
  reduz para 40 mil triângulos, mede as juntas no próprio corpo e monta os mesmos 20 ossos do
  jogo (pesos automáticos), corta regata (gola em U, cavas) e short do corpo com planos,
  traz tênis e afro esculpidos do modelo de referência reduzido e grava a posição de repouso
  nas UVs. Depois: `tools/normalize_atleta_chibi.gd -- res://game/avatar/atleta_corpo.glb res://game/avatar/atleta_corpo.scn`.
- Os 19 cortes (1–19) foram refeitos do zero para essa cabeça: `tools/blender/build_cabelos_corpo.py`
  modela cada corte com formas apoiadas na superfície real da cabeça (raio a partir do centro do
  crânio, linha do cabelo igual à do shader de pele) e `tools/importar_cabelos_corpo.gd` gera
  `game/avatar/cabelos/<corte>.res`, presos ao osso Head. O corte 0 é o afro esculpido.
  Evidência: `production/qa/evidence/cabelos-novos/`.
- No jogo (`avatar_look.gd`, chave `recanto/avatar/corpo`): pele com rosto e touca de cabelo
  (`spatial_athlete_face.gdshader`), regata/short/meias com cor do time, faixas e número
  (`chibi/spatial_chibi_cloth.gdshader`), tênis e afro recoloridos
  (`spatial_athlete_reference.gdshader`). Evidência: `production/qa/evidence/corpo-base/`.
- `atleta_referencia.glb` passa a ser só insumo do script (tênis e afro); o jogo não o carrega.
- Loja refeita (2026-11-14): `tools/blender/itens_atleta.py` constrói todos os itens no corpo
  (roupas cortadas do próprio corpo com os pesos dele; acessórios presos a um osso), exportados
  como `Item__<peça>` em `atleta_corpo.glb`. Catálogo em `avatar_look.gd` (47 itens, 14 categorias,
  ids antigos mantidos; novos tipos: camiseta, compressão, moletom, short curto, calça, meias
  soquete/meião, tênis cano baixo, boné para trás, bandana, fone, corrente, apito, manguito,
  relógio). Chapéus escondem o corte de cabelo. Ícones: `tools/render_icones_loja.gd` →
  `game/avatar/loja/icones/`. Tela: `game/avatar/loja_ui.gd`. Evidência:
  `production/qa/evidence/loja-nova/`.
- Rosto e itens (2026-11-14, tarde): formas de deformação no corpo (Rosto_Largo/Fino, Orelha_Grande/Pequena,
  Nariz) ligadas aos controles; cabelos refeitos em mechas (`build_cabelos_corpo.py`), afro alto em
  bloco de cachos com degradê; chapéus em calota lisa (`itens_atleta.py`, `dome`) que cortam o cabelo
  acima da aba (`spatial_athlete_hair.gdshader`, campo `hair_clip` do catálogo); meias não
  desenhadas dentro do tênis; 10 itens novos (57 no total); rosto com 10 estilos de olho, 13 de
  boca, 6 de sobrancelha e 8 de barba pintada (com cor própria). Evidência:
  `production/qa/evidence/rosto-barba-loja2/`.
- Pendente: número escolhido pelo jogador (fixo em 23),
  sliders de nariz/orelha/formato do rosto, empunhadura da bola verificada em imagem.

## Rumo anterior (2026-11-13): partir do modelo de referência

Pedro pediu que o atleta fique muito próximo de `D:\imagens\personagem-basquete.glb`. Esse é o
mesmo modelo que já estava no jogo (`game/avatar/atleta_experimental.glb`); o visual ruim vinha
da camada de personalização (primitivas e shader de atlas), não do modelo.

- **Redução (feita):** `tools/blender/reduce_atleta_referencia.py` solda as costuras da malha
  de IA, reduz de 1,5 mi para 60 mil triângulos, faz um atlas novo e bake de cor, normal e
  rugosidade 2K; `tools/normalize_atleta_chibi.gd -- <glb> <scn>` reconstrói o esqueleto.
  Resultado: `game/avatar/atleta_referencia.scn` (~11 MB com texturas, antes 92 MB).
- **No jogo (feita):** `avatar_look.gd` usa o modelo reduzido (chave de projeto
  `recanto/avatar/referencia`, padrão ligada; desligada volta o antigo), sem as primitivas de
  rosto, cabelo e corpo. `spatial_athlete_reference.gdshader` recolore uniforme (cor do time),
  tênis, pele e cabelo pela cor da textura, preservando o detalhe. `athlete_motion.gd`: a
  direção de repouso dos dedos passou a ser convertida do espaço do avatar, servindo aos dois
  esqueletos. Evidência: `production/qa/evidence/etapa-2/`.
- **Rosto e cabelo (feito):** o script de redução separa o afro esculpido (inclusive os pedaços
  escuros que estavam em outro material), fecha a cabeça com uma calota de elipsoide e alisa
  olhos, sobrancelhas e boca numa peça `Recanto_Rosto`, com a posição de repouso na UV2.
  `spatial_athlete_face.gdshader` desenha olhos (4 estilos), sobrancelhas e boca (7 estilos)
  com cor da íris, cor da sobrancelha e tamanhos dos sliders. Os 20 cortes: 0 é o afro esculpido;
  os outros 19 vêm de `game/character/hair/`, encaixados por `tools/fit_cabelos_referencia.gd`
  (uma transformação medida pelo corte "buzz" + empurrão para fora do crânio) e salvos em
  `game/avatar/cabelos/`. A cor do cabelo cobre o cabelo inteiro, inclusive o que estava pintado
  na textura da linha do cabelo. Evidência: `production/qa/evidence/etapa-3-rosto-cabelo/`.
- **Pendente:** número e padrões dos uniformes, nariz/orelha/formato do rosto (sliders sem efeito
  no modelo novo), acessórios encaixados (o chapéu ainda flutua), empunhadura da bola não
  verificada em imagem, cortes da biblioteca são lisos (menos detalhe que o afro esculpido).

O caminho procedural (Etapa 1 abaixo, `build_atleta_chibi.py` e os shaders em
`game/avatar/chibi/`) fica como alternativa; pode ser removido se não for usado.

## Diagnóstico do modelo atual

- `game/avatar/atleta_experimental.glb` é uma escultura única (~870 mil vértices, 9 materiais,
  92 MB) com pele, uniforme, cabelo, olhos, boca e tênis fundidos na mesma malha.
- Esqueleto de 20 ossos, sem ossos de rosto ou dedos e sem blend shapes: os sliders de rosto
  não têm o que deformar.
- Rosto, cabelo, boca e acessórios da loja são esferas e caixas primitivas em
  `game/avatar/avatar_look.gd`, posicionadas com números fixos.
- Manchas brancas da textura no short e nas meias; a pele perde a textura ao ser recolorida.

## Etapa 0 — Proteger o que já existe

As malhas de cabelo (`game/character/hair/`, 40), barba (`game/character/facial_hair/`, 4) e
acessórios (`game/character/accessories/`, ~40) só existem como importação de arquivos `.blend`
que **não estão no repositório**; o conteúdo vive apenas no cache local `.godot/imported`.

- Ferramenta Godot que salva cada uma como `.res` versionável.
- **Critério:** o projeto abre sem `.godot/` e todas as peças carregam.
- **Concluída** (commit `b56f560`): 88 peças em `.scn`, incluindo bolas e ginásio.

## Etapa 1 — Modelo base gerado por script (concluída)

O modelo é construído por código, sem escultura manual nem IA:

1. `tools/blender/build_atleta_chibi.py` (Blender 5.3, em segundo plano) monta o corpo com
   formas suaves fundidas, refaz e reduz a malha, cria camiseta, short e tênis como malhas
   próprias (bainhas cortadas por plano) e exporta `game/avatar/atleta_chibi.glb`.
   Todas as proporções ficam no bloco `tuning` do topo do script.
2. `tools/normalize_atleta_chibi.gd` reconstrói o esqueleto no Godot e salva
   `game/avatar/atleta_chibi.scn`.

**Por que reaproveitar o esqueleto antigo:** `athlete_motion.gd` gira os ossos por nome, em
tempo real, e foi calibrado para as posições das juntas do rig atual (20 ossos, repouso com
rotação neutra). O modelo novo usa as mesmas juntas, os mesmos nomes e a mesma ordem; o corpo
é construído em volta delas.

**Resultado (v4):** 26,2 mil triângulos (corpo 16,3 mil · camiseta 3,5 mil · short 3 mil ·
tênis 3,4 mil), GLB de 0,77 MB, altura 0,95 m antes da escala do jogo, cabeça 37% da altura
(sem cabelo). Materiais: `Recanto_Skin`, `Recanto_Socks`, `Recanto_Uniform`, `Recanto_Shoes`,
`Recanto_Sole`. As roupas seguem só o tronco (camiseta) e quadril/coxas (short).

**Limites conhecidos:** visual de boneco liso, sem dobras nem costuras. A deformação só foi
vista em poses de teste; animações reais são verificadas na Etapa 2.

**Evidência:** `production/qa/evidence/etapa-1/`.

### Especificação original para IA (substituída, mantida como referência)

**Prompt sugerido:**

> Chibi sports athlete, cute stylized proportions, head about 1/3 of total height, BALD smooth
> head, BLANK face (no painted eyes, no eyebrows, no mouth, only a small nose bump), wearing plain
> WHITE basketball tank top and plain WHITE shorts, plain white sneakers, white socks, A-pose arms
> at 45°, fingers separated, neutral standing, symmetrical, clean topology, no baked lighting.

**Requisitos técnicos** (verificados na importação, Etapa 2):

| Item | Requisito |
|---|---|
| Arquivo | GLB, até ~10 MB |
| Malha | 15–30 mil triângulos |
| Cabeça | careca e lisa — cabelo vem das peças da Etapa 0 |
| Rosto | liso, sem olhos/boca/sobrancelhas pintados — vêm por decalque |
| Roupa | branca/neutra, para o shader recolorir e aplicar padrões |
| Pele | textura clara e neutra, sem sombra embutida |
| Rig | humanoide (auto-rig do gerador ou Mixamo), com dedos, pescoço e cabeça |
| Pose | A-pose, simétrica |

Se o gerador separar partes, preferir corpo, roupa e tênis como malhas distintas.

## Etapa 2 — Integrar o corpo novo

- Ferramenta de inspeção que verifica a tabela acima e gera um relatório.
- Mapear o esqueleto para os nomes atuais (Hips, Chest, Head, UpperArm.L…) e reaproveitar as
  54 animações e `game/avatar/athlete_motion.gd`.
- O modelo novo entra por uma chave de projeto; o antigo continua como reserva até a aprovação.
- **Evidência:** frente, costas e perfil, 3 tons de pele, parado e no meio de um arremesso.

## Etapa 3 — Rosto por decalques

- Olhos, sobrancelhas, boca e nariz viram decalques presos ao osso da cabeça, usando
  `game/character/faces/` (100 olhos em camadas, 15 bocas, 7 sobrancelhas, 5 narizes).
- Íris tingida pela cor dos olhos; sobrancelhas pela cor delas.
- Os 4 estilos de olho e 7 bocas atuais são mapeados para os PNGs mais próximos; os sliders de
  olhos, nariz e sobrancelhas escalam os decalques.
- "Formato do rosto" vira escala da cabeça. "Tamanho da orelha": sem efeito (valor salvo mantido)
  ou removido — decisão pendente.

## Etapa 4 — Cabelos

- Os 20 cortes do menu (`HAIR_STYLES`) são mapeados para malhas reais de cabelo.
- Cada corte tem uma linha de ajuste (posição, escala, rotação) em **arquivo de dados**.
- **Evidência:** folha de contato com os 20 cortes, frente e costas.

## Etapa 5 — Loja e acessórios

- Pontos de encaixe em arquivo de dados: topo da cabeça, testa, linha dos olhos, orelhas,
  costas, pulsos, joelhos.
- Com malha real equivalente: gorro, viseira, faixa, óculos redondos/quadrados, mochila, asas,
  asas de morcego.
- Sem equivalente (boné, chapéu pescador, óculos esportivos, skate, bolsa, joelheiras,
  munhequeiras): malhas simples, encaixadas e presas aos ossos.
- IDs dos itens não mudam: compras e equipamentos salvos continuam valendo.
- **Evidência:** um print por item equipado, com e sem cabelo volumoso.

## Etapa 6 — Limpeza

- Remover primitivas e números fixos de `avatar_look.gd`.
- Decidir se o modelo antigo (92 MB) sai do repositório.

## Compatibilidade

As chaves do visual salvo (`hair_style`, `eye_style`, `mouth`, `equipped`, sliders) não mudam
de significado; índices antigos são mapeados para as peças novas.

## Riscos

- A IA pode não entregar cabeça careca/lisa ou malha leve → a Etapa 2 rejeita cedo, com o motivo.
- Auto-rig de chibi às vezes deforma ombros → alternativa: Mixamo.

## Evidências

Capturas em `production/qa/evidence/`, uma pasta por etapa.

## Cabeça reduzida (2026-11-15, 50% em 2026-11-17, 65% em 2026-11-18)

A cabeça do atleta-base é exibida a **65%** do tamanho esculpido (75% até 2026-11-17; 50% em
2026-11-17, que deixou a cabeça pequena demais),
escalando o osso `Head` (`athlete_motion.gd`, configuração de projeto
`recanto/avatar/escala_cabeca`). Rosto, cortes de cabelo, chapéus, óculos e brincos acompanham,
pois estão presos a esse osso. Como a cabeça escala em torno da base do pescoço, quanto menor,
mais ela sobe pelo pescoço (`athlete_motion.neck_lift()`: 0,014 a 75% mais 0,08 por unidade de
escala abaixo disso), para o queixo não afundar na gola; o pescoço, com pesos, estica junto. As
folgas das mãos em volta da cabeça (`ATHLETE_ARM.head_rise()/head_clear()`) seguem a escala e a
subida. A área de colisão de passe na cabeça do basquete (`HEAD_CONTACT_RADIUS`, a 1,73 m) é de
jogabilidade, nas medidas maiores da física do jogo, e não foi alterada.

O que acompanha a escala da cabeça (medido a 75% e escalado): a esfera da cabeça das cenas e do
vôlei (`volley_touch.head_radius()/head_rise()`, usada para pôr as mãos acima da cabeça e manter os
braços fora dela) e o caminho da bola no arremesso do basquete (`SHOT_HEAD_SHIFT`: a bola vai mais à
frente e mais alto por unidade de escala acima de 50%). Os ícones da loja são refeitos com
`tools/render_icones_loja.gd` a cada mudança de escala.

Braços: o braço do modelo é 25% maior que o esculpido (`recanto/avatar/comprimento_braco`,
`athlete_motion.arm_length_scale()`), e o alongamento de desenho animado fica por cima disso, com
tetos menores (vôlei, cenas, drible; o arremesso não estica).

Conferência visual: `tools/captura_cabeca.gd <pasta> [escala]` (cabelos, itens, rostos, perfil);
evidência em `production/qa/evidence/cabeca-50-2026-11-17/` e `cabeca-65-2026-11-18/`.

## Itens de cabeça e rosto refeitos (2026-11-17)

Os itens de cabeça, rosto e orelhas foram remodelados em estilo streetwear, sem logos de marca, e
saíram do modelo do corpo para malhas próprias (como os cortes de cabelo):

- `tools/blender/build_itens_cabeca.py` (Blender 5.3 Linux em `~/Aplicativos/blender`) constrói sobre
  o corpo pronto (`atleta_corpo.glb`, sem refazê-lo): bonés de seis gomos com costuras, ilhoses, botão,
  aba curva pespontada e regulagem (aba curva, para trás, aba reta/snapback), gorro canelado com barra e
  etiqueta, bucket de nylon pespontado, viseira, faixa atoalhada, durag de cetim, coroa fina com veludo,
  óculos de aro de metal, acetato, esportivo envolvente e aviador, brilhantes, argolas e fone no pescoço.
  Geometria nítida (tubos, grades com espessura e chanfro), não metaballs; costuras nas cores de vértice.
- `tools/importar_itens_cabeca.gd` gera `game/avatar/itens/<parte>.res` e `itens.json` (parte → osso).
- `avatar_look._install_head_items()` troca a malha dos nós `Item__<parte>` do corpo (ou cria o nó);
  materiais `Item_A`..`Item_E` (cor 1, cor 2, metal, cetim, lente).
- Cabelo: chapéus cortam o cabelo acima da aba (`hair_clip`); faixa e viseira abrem o cabelo na altura da
  faixa (`hair_band`, `spatial_athlete_hair.gdshader`), e sob faixa o afro esculpido dá lugar ao corte
  "Afro arredondado". Nenhum item de cabeça some no cabelo (`tests/unit/loja/loja_itens_cabeca_test.gd`).
- Ícones da loja: `tools/render_icones_loja.gd` enquadra pela pose do osso (cabeça na escala atual, 65%).
- Copas regulares: chapéus, bonés, gorros, faixas e durag são moldados numa cabeça lisa e simétrica
  (`SmoothHead`: o elipsoide do crânio ampliado 7,4% para envolver a escultura acima da linha de aba mais
  baixa), não colados na pele esculpida, que varia até 16 mm em volta da cabeça.

## Roupas e tênis streetwear (2026-11-17)

`tools/blender/build_roupas.py` (sobre o corpo pronto, mantendo o esqueleto) cria 6 camisas (bomber,
college, puffer acolchoada, corta-vento, moletom gola careca, camiseta oversized), 5 calças/bermudas
(cargo com bolsos, jogger com punho, jeans larga, calça listrada, bermuda de malha) e 3 tênis (retrô cano
alto, de quadra cano baixo, chunky). Roupas: a superfície do corpo cortada por planos e inflada com
caimento variável (punhos e barras justos, gomos da puffer, perna larga, tornozelo afunilado), pesos de
pele copiados do corpo. Tênis: modelados do zero numa grade limpa (`Last`, `sneaker()`), medidos nos tênis do corpo e no pé:
sola extrudada com bico levantado, abertura recortada na seção da perna, colarinho, língua, cadarço
cruzado, ilhoses, pespontos junto às bordas dos painéis e puxador no calcanhar.
`tools/importar_roupas.gd` → `game/avatar/roupas/<parte>.res` + `roupas.json` (ossos de cada peça).
Pintura em painéis por vértice (rampa contínua na borda) e `spatial_item_panels.gdshader`, que corta a
borda no meio da rampa: linhas limpas em qualquer triângulo. 28 itens novos no catálogo, em combinações
de cor. O fone passou a ficar no pescoço (medido: 0,65–0,69 m; antes ficava nos ombros).

Costas (`tools/blender/build_costas.py`, importado por `tools/importar_itens_cabeca.gd`): mochila
estruturada (bolso, zíperes, alça de mão, alças que seguem o contorno medido do ombro), bolsa
transversal (pochete nas costas, alça cruzando o peito, fivela), asas de penas em camadas (primárias,
secundárias, coberteiras) e asas de morcego (dedos, membrana recortada, garra). Ícone da meia: a ferramenta
mostra a meia inteira (no jogo a parte dentro do tênis é cortada).
