# Plano — Atleta chibi harmonizado

**Data:** 2026-11-13
**Decisões:** manter proporções chibi · novo modelo base gerado por IA · plano antes do código.
**Objetivo:** um atleta chibi em que rosto, cabelo, roupa e acessórios combinam entre si — nada
flutua, nada fica esticado, sem primitivas soltas. Perfis salvos continuam funcionando.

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

## Etapa 1 — Especificação do modelo IA (Pedro gera)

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
