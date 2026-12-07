# Vôlei — IA: posição, defesa e bloqueio (2026-12-06)

Medido com `tools/medir_volei_ia.gd` (3×3, bots dos dois lados, dificuldade
normal, Jardim Murado), 3 partidas de 900 s simulados cada (sementes 1, 2, 3).
"Ataque" = cortada no 3º toque de um rali (não conta saque).

| Métrica (média das 3) | Antes | Depois |
|---|---|---|
| Defesa toca no ataque | ~34% | ~44% |
| Defesa que segue o rali (volta para o outro lado) | ~30% | ~40% |
| Bloqueio | 0% | ~9% (8 / 7 / 13%) |
| Ponto direto do ataque | ~60% | ~42% |
| Companheiros a menos de 0,9 m (tempo de bola viva) | ~5,4% | ~5,7% |

## O que mudou

- **Bloqueio**: antes nenhum bot chegava a bloquear (o modo bloqueio
  desligava quando a bola levantada perto da rede "vinha" para o nosso lado, e
  o plano sumia no ar assim que saía a cortada, baixando os braços). Agora, a
  cada levantamento rival, o bot da frente sorteia se tenta bloquear
  (`bots.dificuldades.*.bloqueio`: 30 / 55 / 75%), se põe na linha do
  atacante e sobe pouco depois dele (`bots.bloqueio_vy`, com variação), e
  mantém o bloqueio até cair.
- **Defesa**: com o ataque rival se armando, os bots que não bloqueiam se
  espalham para cobrir a zona de ataque (`bots.defesa_zona`), contando o
  jogador e o bloqueador como cobertura fixa.
- **Jogador humano**: bola que o jogador alcança quase tão cedo quanto um bot
  é do jogador (`bots.humano_margem`, 0,9 m), na recepção e no ataque; e um bot
  fora da jogada nunca para a menos de `bots.humano_espaco` (1,6 m) dele.

Testes: `tests/unit/volei/volei_ia_posicao_test.gd` (7).
