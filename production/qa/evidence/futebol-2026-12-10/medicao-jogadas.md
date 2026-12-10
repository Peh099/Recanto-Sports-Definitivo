# Futebol — jogadas, reposição do goleiro, campos e Trave Maluca (2026-12-10)

Medição: `tools/medir_futebol_jogo.gd` (só bots, 4×4, 20 min simulados, sementes 7/11/23).

| Métrica | Antes | Depois |
|---|---|---|
| Reposições do goleiro perdidas para o adversário | 36–57 % | 0 %, 2 %, 0 % (1 de 58–66) |
| Passes por 20 min | — | 772–791 (8–11 % pelo alto) |
| Gols após 2+ passes | — | 60 de 93 (65 %) |
| Conversão por chute: 0 passes / 2+ passes | — | 20 % / 22 % |
| Chutes de jogada individual longa ("solo") | — | 2 de ~500 |

Verificações:
- gdUnit4: 735/735 (inclui `tests/unit/futebol/futebol_jogadas_test.gd`, 24 casos).
- LAN real (dois processos): `tools/verificar_futebol_jogadas_lan.tscn`. Verifica a Trave Maluca usada pelo convidado (tamanhos e desenho do gol do lado do convidado), o passe alto, o efeito no chute e o campo Praia chegando ao convidado. Resultado: OK.
- `tools/verificar_futebol_bola.gd`: falha "fut_chute chega à bola com o pé da batida", que já falhava antes destas mudanças (`git stash`).
- `tools/verificar_futebol_lan.gd` (antigo) não compila como `-s` (ProfileStore), também antes destas mudanças.

Capturas: campo_0…4, maos_normais/maos_gigantes, trave_gol_maior/menor, menu_campo_praia.

## Treino (mesmo dia)
- Botão "Treino" na Nova partida do futebol (só partida local): só o time da casa em campo, você nele,
  sem Caos, sem relógio e sem fim; cada gol volta com a bola para o seu time. Sem XP/moedas (nunca termina).
- Testes: tests/unit/futebol/futebol_treino_test.gd (6; 5 vistos falhando sem o treino). Suíte 747/747.
- Bots sozinhos no treino, 3 min: 26 chutes, 26 gols, 39 passes (tools/medir_futebol_jogo.gd ... treino).
- Capturas: treino_inicio.png, treino_jogando.png, menu_campo_praia.png (botão Treino ao lado de Jogar).

## Rodada 3 e lances cinematográficos (mesmo dia)
- Barra do passe (passe_barra_carregando/alto.png): enche até o passe alto, rótulo PASSE → PASSE ALTO.
- Passe vai a quem está na mira (cone 0,5, peso_direcao 8); o passador não corre atrás do próprio passe;
  chute de pessoa vai para onde mira. Testes vistos falhando no código anterior.
- Cinematográficos (game/soccer/cinema_futebol.gd, futebol.json cinema): Chute do Cometa (superchute com
  embaixadinhas), Voleio Relâmpago / Cabeçada Meteoro, Finta Fantasma, Muralha de Aço (goleiro), Bloqueio
  Titânico, Carrinho Trovão. Capturas cinema_1…5.
- Frequência (bots, 4×4, 20 min): 28–32 lances (≈1,5/min); defesas 7–13, carrinhos 8–12, superchutes 2–10.
- Testes: futebol_cinema_test.gd (13). LAN real: verificar_futebol_jogadas_lan OK nos dois lados (2 execuções).

## Rodada 5 — replays, bicicleta, combos de drible, menos roubadas, passe sempre a um companheiro

Bots 4 × 4, 10 min, `tools/medir_futebol_jogo.gd -- 600 <semente> 4`.
"Perdas" = interceptações (posse_trocas) + carrinhos que roubam.

| semente | antes: perdas/min | depois: perdas/min | carrinhos antes → depois | gols antes → depois |
|---|---|---|---|---|
| 1 | 13,6 (105 + 31) | 10,0 (95 + 5) | 31 → 5 | 16 → 25 |
| 2 | 21,4 (148 + 66) | 13,4 (122 + 12) | 66 → 12 | 16 → 18 |

Depois: fintas 47 / 65 (certas 14 / 19), bicicletas 5 / 4, cinemáticos 17 / 17.

Capturas: fintas_1_sainha_inicio, fintas_2_sainha_giro, fintas_3_chapeu, fintas_4_caneta,
fintas_5_bicicleta_no_ar, fintas_6_bicicleta_chute, replay_1, replay_2
(`tools/captura_futebol_fintas.gd`). Testes: futebol_fintas_test.gd (15), futebol_replay_test.gd (11);
suíte 790/790. LAN (verificar_futebol_jogadas_lan) ok nos dois lados; o replay do convidado
não é exercitado por esse verificador.
