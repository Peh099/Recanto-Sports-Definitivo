# Modo Campeonato

Status: aprovado (2026-11-27) · Fases 1 e 2 implementadas · Lógica: `game/core/campeonato.gd` ·
Valores: `game/data/campeonato.json` · Testes: `tests/unit/campeonato/`

Uma sequência de esportes escolhidos pelo host, com classificação geral somada
ao fim de cada partida.

## Fases
- **Fase 1 (local):** você + 1 a 3 bots amigos (`game/core/bots_amigos.gd`).
- **Fase 2 (LAN):** sala de campeonato persistente numa porta própria; o host
  escolhe o próximo esporte, os convidados entram na sala LAN daquele esporte
  automaticamente e o resultado volta para o campeonato.

## Fase 2 — LAN (os seis esportes)
- **Sala do campeonato** (`game/net/campeonato_lan.gd`, UDP 7831): fica sob a raiz,
  então sobrevive às trocas de cena. O anfitrião clica em "Hospedar sala", e os
  amigos entram pelo IP (até 4 pessoas). Os bots amigos completam o número de
  participantes escolhido.
- **Identidade:** cada pessoa entra com o nome do perfil, que fica único
  ("Pedro 2"). Nomes de bots amigos e "Você" são reservados. Em cada computador,
  a própria linha aparece com "· você".
- **Esportes na LAN** (`LAN_SPORTS`): os seis. Cada sala LAN tem um modo
  campeonato: `lan_futebol.gd`, `lan_golfe.gd`, `volleyball/lan_session.gd`,
  `tennis/lan_session.gd` (dentro de `tennis.tscn`), `basketball_session.gd` e
  `billiards.gd` (a LAN da sinuca fica na própria partida).
- **Partida:** o anfitrião abre a sala LAN do esporte com as vagas fixas do
  sorteio. Com a sala aberta, o campeonato manda os outros entrarem nela. Ninguém
  marca Pronto, e a partida começa quando todos entram, ou depois de 45 s.
- **Quem está fora** joga com um bot na vaga dele, e os pontos continuam sendo dele.
  Se voltar pela sala do campeonato com o mesmo nome, ele retoma a vaga. Basquete
  e sinuca aceitam gente no meio da partida (`MIDGAME_JOIN`), então nesses ele
  entra direto na partida em andamento.
- **Sinuca na LAN:** o anfitrião fica na vaga 0 (o time 0 da mesa). A tacada
  inicial espera todos entrarem, ou 45 s. A vaga de uma pessoa leva o nome dela,
  e a CPU joga com esse nome até ela chegar.
- **Tênis e basquete na LAN:** a vaga de cada pessoa sai do sorteio, pelo nome
  (no basquete, a vaga é dada quando o nome chega). Os bots do campeonato
  mantêm o nome, e o reinício da partida fica desativado.
- **Futebol na LAN:** o goleiro é sempre bot. Um time com h pessoas tem pelo
  menos h + 1 vagas, e o goleiro extra é enchimento, que não pontua
  (`soccer_lan_lineup`, `soccer_seats`).
- **Vôlei na LAN:** o time do anfitrião é a CASA, com ele na vaga 0. Os
  companheiros dele são os "aliados", e o outro time são os "rivais"
  (`match.gd _build_seats`). Não há restrição de posição.
- **Resultado:** só o anfitrião registra (`report_match`) e manda a tabela nova
  para todos. Os convidados veem o painel sem controles: as regras de cada
  esporte aparecem em texto. Um campeonato LAN não é salvo em disco.
- **Verificação:** `tools/verificar_campeonato_lan.gd` roda anfitrião e convidado
  no mesmo computador.

## Fluxo
1. Escolha o esporte → botão **Campeonato** → **Configurar**: participantes (você +
   1 a 3 bots, escolhidos ou sorteados) e esportes (quais dos 6, na ordem em que
   forem marcados). Os bots jogam no nível normal: só tênis e vôlei têm nível de
   bot hoje, então a opção ficou de fora da fase 1.
2. **Painel do campeonato**: classificação geral, lista de esportes (feito /
   próximo) e "Próximo esporte".
3. **Antes de cada esporte**: a tela de configuração dele, com formato e times
   travados pelo campeonato (times sorteados de novo a cada esporte) e o resto
   editável: basquete (quadra, 11 pontos ou tempo), futebol (tempo/gols,
   duração, meta), vôlei (quadra, 7/15/25), tênis (regras, duração), sinuca
   (regras de bar), golfe (campo, 3/9 buracos, Caos, Corrida).
4. Partida normal (sem "Jogar de novo" no fim). "Voltar" leva ao painel, que
   mostra quem pontuou. Cada esporte entrega o resultado em
   `progresso_atleta.finish_match`; o golfe também manda o total de cada golfista.
5. Depois do último esporte: tela final com pódio.

Um campeonato interrompido fica salvo e pode ser retomado. XP e créditos
continuam por partida; campeão não ganha bônus na fase 1.

## Formato por número de participantes (N)
Tamanho do time = max(mínimo do esporte, ⌈N/2⌉); o que faltar é bot de
enchimento, que joga mas **não entra na classificação**.

| N | Tênis / Sinuca / Basquete | Futebol / Vôlei | Golfe |
|---|---|---|---|
| 4 | 2v2 | 2x2 | 4 golfistas |
| 3 | 2v2 + 1 enchimento | 2x2 + 1 enchimento | 3 golfistas |
| 2 | 1v1 | 2x2 + 2 enchimentos | 2 golfistas |

Sorteio dos times: embaralha os participantes com a semente do campeonato e do
esporte e distribui alternando entre os times; o enchimento completa no fim.

## Fórmulas
- Tabela `pontos_colocacao` = [10, 6, 4, 2] (posição p recebe `tabela[p-1]`, 0
  além dela).
- Em cada esporte os participantes são ordenados pelo resultado: no esporte de
  time, o placar do seu time (maior é melhor); no golfe, o total de tacadas
  (menor é melhor) ou de pontos no formato Corrida (maior é melhor).
- Quem empata (incluindo companheiros de time) ocupa as posições p..q juntos e
  cada um recebe a média `(tabela[p-1] + … + tabela[q-1]) / (q - p + 1)`.
  Ex.: 2v2 com N=4 → vencedores (10+6)/2 = 8, perdedores (4+2)/2 = 3.
  Assim todo esporte distribui o mesmo total de pontos.
- Colocação do esporte para desempate = a melhor posição do grupo (p).
- Classificação geral: pontos (maior primeiro); empate → mais 1º lugares, depois
  mais 2º, e assim por diante; persistindo, a colocação é compartilhada.

## Casos-limite
- Empate no placar de um esporte de time: os dois times dividem as posições 1..N.
- Bot de enchimento nunca recebe pontos nem aparece na tabela.
- Esporte abandonado no meio: não conta; o painel oferece jogar de novo.
- N fora de 2..4 ou nenhum esporte marcado: "Iniciar" fica desativado.

## Valores ajustáveis
`game/data/campeonato.json`: `pontos_colocacao`, `participantes_min`,
`participantes_max`.

## Critérios de aceite
- Com N=4, um 2v2 dá 8 a cada vencedor e 3 a cada perdedor.
- Golfe com N=3 dá 10/6/4 pelo total de tacadas; empate divide.
- Enchimento não aparece na classificação.
- O mesmo campeonato (semente) sorteia sempre os mesmos times.
- Fechar o jogo no meio e voltar retoma no mesmo esporte com a mesma tabela.
