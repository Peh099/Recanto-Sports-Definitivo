# Vôlei Caos online — medição de fluidez (2026-12-09)

Ferramenta: `tools/medir_caos_volei_lan.tscn` (anfitrião + convidado headless em localhost).
O anfitrião dispara avião e onda 3 vezes; o convidado conta quadros em que a peça anda
para trás (puxada por uma posição de rede mais velha que a animação local).

| Convidado, 3 passagens | Antes (15 envios/s confiáveis, aplicados direto) | Depois (animação local + conferência 2/s) |
|---|---|---|
| Avião — quadros para trás | 39 de 577 (pior: 0,92 m) | 0 de 573 |
| Onda — quadros para trás | 0 de 720 | 0 de 720 |

Sem latência (localhost). Pela Steam o atraso real aumenta os puxões do código antigo.

Verificador LAN completo (`tools/verificar_volei_lan.tscn --volei-caos`): anfitrião e convidado OK
(chaos_sync, replay_sync, replay_end_sync, pause/resume, continuous_snapshots).
