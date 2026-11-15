# Progressão do atleta — XP, nível e recompensa diária

Código: `game/core/progresso_atleta.gd` · Valores: `game/data/progressao.json` ·
Testes: `tests/unit/progressao/progressao_regras_test.gd` (roda com
`godot --headless --path . -s res://tests/unit/progressao/progressao_regras_test.gd`).

## Regras

- Toda partida de basquete ou tênis que termina (fora o treino de arremesso)
  dá XP e créditos ao perfil ativo. Vitória = o time do jogador local fez mais
  pontos (basquete) ou venceu os sets (tênis).
- Subir de nível dá um bônus de créditos.
- A recompensa diária pode ser resgatada uma vez por dia (data local). Dias
  seguidos aumentam a sequência até o teto; pular um dia volta ao dia 1.
- Os dados ficam na mesma seção do perfil em `user://atleta_inventario.cfg`
  (`xp`, `daily_last`, `daily_streak`, `credits`). Execuções headless (testes,
  smoke) nunca gravam no perfil.

## Fórmulas

| Fórmula | Definição | Valores atuais |
|---|---|---|
| XP para passar do nível *n* | `xp_nivel_base + xp_nivel_passo × (n − 1)` | 200, 300, 400… |
| Recompensa da partida | vitória: `xp_vitoria`, `creditos_vitoria`; derrota: `xp_derrota`, `creditos_derrota` | 120 XP + 60 ¢ / 50 XP + 20 ¢ |
| Bônus de nível | `creditos_por_nivel × níveis ganhos` | 100 ¢ por nível |
| Diária do dia *d* da sequência | `diaria_base + diaria_passo × (d − 1)`, *d* ≤ `diaria_dias_max` | 50, 75 … 200 ¢ |
| Nível máximo | `nivel_maximo` | 99 |

Justificativa: com 120 XP por vitória, os primeiros níveis saem em 2–3
partidas e o custo cresce devagar. 60 ¢ por vitória mais a diária (50–200 ¢)
deixam itens de 100–150 ¢ da loja a 1–2 dias de jogo.

## Onde aparece

- Cabeçalho do menu: selo de nível, nome, barra de XP e créditos.
- Menu principal: cartão "Recompensa diária" com a trilha de 7 dias.
- Fim da partida: linha "+XP · +créditos · NÍVEL N!" no placar final; ao
  voltar ao menu, faixa "VITÓRIA!/BOA PARTIDA!" e a barra de XP enchendo.

## Ajustes

Todos os números ficam em `game/data/progressao.json`; nada é fixo no código.
