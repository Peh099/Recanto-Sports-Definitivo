# Modo Olimpíada

Status: aprovado (2026-11-27) · Fases 1 e 2 implementadas · Lógica: `game/core/olimpiada.gd` ·
Valores: `game/data/olimpiada.json` · Testes: `tests/unit/olimpiada/`

Uma sequência de esportes escolhidos pelo host, com classificação geral somada
ao fim de cada partida.

## Fases
- **Fase 1 (local):** você + 1 a 3 bots amigos (`game/core/bots_amigos.gd`).
- **Fase 2 (LAN):** sala de olimpíada persistente numa porta própria; o host
  escolhe o próximo esporte, os convidados entram na sala LAN daquele esporte
  automaticamente e o resultado volta para a olimpíada.

## Fase 2 — LAN (os seis esportes)
- **Sala da olimpíada** (`game/net/olimpiada_lan.gd`, UDP 7831): fica sob a raiz,
  então sobrevive às trocas de cena. O anfitrião clica em "Hospedar sala", e os
  amigos entram pelo IP (até 4 pessoas). Os bots amigos completam o número de
  participantes escolhido.
- **Identidade:** cada pessoa entra com o nome do perfil, que fica único
  ("Pedro 2"). Nomes de bots amigos e "Você" são reservados. Em cada computador,
  a própria linha aparece com "· você".
- **Esportes na LAN** (`LAN_SPORTS`): os seis. Cada sala LAN tem um modo
  olimpíada: `lan_futebol.gd`, `lan_golfe.gd`, `volleyball/lan_session.gd`,
  `tennis/lan_session.gd` (dentro de `tennis.tscn`), `basketball_session.gd` e
  `billiards.gd` (a LAN da sinuca fica na própria partida).
- **Partida:** o anfitrião abre a sala LAN do esporte com as vagas fixas do
  sorteio. Com a sala aberta, a olimpíada manda os outros entrarem nela. Ninguém
  marca Pronto, e a partida começa quando todos entram, ou depois de 45 s.
- **Quem está fora** joga com um bot na vaga dele, e os pontos continuam sendo dele.
  Se voltar pela sala da olimpíada com o mesmo nome, ele retoma a vaga. Basquete
  e sinuca aceitam gente no meio da partida (`MIDGAME_JOIN`), então nesses ele
  entra direto na partida em andamento.
- **Sinuca na LAN:** o anfitrião fica na vaga 0 (o time 0 da mesa). A tacada
  inicial espera todos entrarem, ou 45 s. A vaga de uma pessoa leva o nome dela,
  e a CPU joga com esse nome até ela chegar.
- **Tênis e basquete na LAN:** a vaga de cada pessoa sai do sorteio, pelo nome
  (no basquete, a vaga é dada quando o nome chega). Os bots da olimpíada
  mantêm o nome, e o reinício da partida fica desativado.
- **Futebol na LAN:** o goleiro é sempre bot. Um time com h pessoas tem pelo
  menos h + 1 vagas, e o goleiro extra é enchimento, que não pontua
  (`soccer_lan_lineup`, `soccer_seats`).
- **Vôlei na LAN:** o time do anfitrião é a CASA, com ele na vaga 0. Os
  companheiros dele são os "aliados", e o outro time são os "rivais"
  (`match.gd _build_seats`). Não há restrição de posição.
- **Resultado:** só o anfitrião registra (`report_match`) e manda a tabela nova
  para todos. Os convidados veem o painel sem controles: as regras de cada
  esporte aparecem em texto. Uma olimpíada LAN não é salva em disco.
- **Verificação:** `tools/verificar_olimpiada_lan.gd` roda anfitrião e convidado
  no mesmo computador.

## Fluxo
1. **JOGAR** abre "Como você quer jogar?", com dois cartões: **Olimpíada** e
   **Esporte individual** (este leva aos cartões dos seis esportes, como antes).
2. **Olimpíada → Configurar**: participantes (você + 1 a 3 bots, escolhidos ou
   sorteados) e esportes (quais dos 6, na ordem em que forem marcados). Os bots
   jogam no nível normal: só tênis e vôlei têm nível de bot hoje, então a opção
   ficou de fora.
3. **Painel da olimpíada**: a tabela (com medalhas) ao lado dos cartões dos
   esportes (feito com seus pontos, próximo em destaque, a seguir apagado). Abaixo
   ficam o próximo esporte, os times e as regras dele.
4. **Antes de cada esporte**: a configuração dele, com formato e times
   travados pela olimpíada (times sorteados de novo a cada esporte) e o resto
   editável: basquete (quadra, 11 pontos ou tempo), futebol (tempo/gols,
   duração, meta), vôlei (quadra, 7/15/25), tênis (regras, duração), sinuca
   (regras de bar), golfe (campo, 3/9 buracos, Caos, Corrida).
5. Partida normal. No fim aparece a tela de fim de partida comum aos seis
   esportes (`game/ui/recanto/fim_de_partida.gd`). Na olimpíada, essa tela mostra
   a colocação, os pontos e a medalha do esporte e tem só **"Próximo esporte"**
   (ou "Resultado final" no último), que leva ao painel da olimpíada, nunca ao
   menu principal. Cada esporte entrega o resultado em
   `progresso_atleta.finish_match`; o golfe também manda o total de cada golfista.
6. Depois do último esporte: "CAMPEÃO: …", o pódio (2º, 1º e 3º sobre blocos
   de alturas diferentes, com a medalha de cada um) ao lado da tabela, e os
   cartões dos esportes com os seus pontos.

## Visual
- **Identidade** (`game/ui/recanto/olimpiada_widgets.gd`): emblema próprio (uma
  tocha sobre uma faixa nas cores dos seis esportes) e o título "OLIMPÍADA DO
  RECANTO" no cabeçalho de toda página da olimpíada, com a faixa de seis cores
  embaixo. Os anéis olímpicos ficam de fora de propósito: são símbolo protegido.
- **Medalhas:** em cada esporte, a colocação dá ouro (1º), prata (2º) ou bronze
  (3º). A colocação é a do desempate, ou seja, a melhor posição do grupo: num
  2v2 os vencedores levam ouro e os perdedores bronze. A tabela mostra a contagem
  das três medalhas, apagada quando é zero.
- Tudo cabe numa janela de 720p sem rolar.
- **Movimento:** a chama do emblema tremula. Depois de cada esporte, os pontos
  da tabela sobem contando a partir do total anterior, e a medalha recém-ganha
  dá um pulo. Isso acontece uma vez por resultado: GameConfig meta
  `olimpiada_visto` lembra o que já foi mostrado, mesmo trocando de cena. Na tela
  final, os blocos do pódio sobem em ordem (3º, 2º, 1º), as medalhas caem no
  lugar e sai confete para o campeão, também uma vez só (meta `olimpiada_podio`).
  O movimento geral dos menus (fundo, partículas, entrada das páginas, cartões)
  fica em `game/ui/recanto/menu_fx.gd`.

Uma olimpíada interrompida fica salva e pode ser retomada. XP e créditos
continuam por partida; campeão não ganha bônus na fase 1.

## Formato por número de participantes (N)
Tamanho do time = max(mínimo do esporte, ⌈N/2⌉); o que faltar é bot de
enchimento, que joga mas **não entra na classificação**.

| N | Tênis / Sinuca / Basquete | Futebol / Vôlei | Golfe |
|---|---|---|---|
| 4 | 2v2 | 2x2 | 4 golfistas |
| 3 | 2v2 + 1 enchimento | 2x2 + 1 enchimento | 3 golfistas |
| 2 | 1v1 | 2x2 + 2 enchimentos | 2 golfistas |

Sorteio dos times: embaralha os participantes com a semente da olimpíada e do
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
`game/data/olimpiada.json`: `pontos_colocacao`, `participantes_min`,
`participantes_max`.

## Critérios de aceite
- Com N=4, um 2v2 dá 8 a cada vencedor e 3 a cada perdedor.
- Golfe com N=3 dá 10/6/4 pelo total de tacadas; empate divide.
- Enchimento não aparece na classificação.
- A mesma olimpíada (semente) sorteia sempre os mesmos times.
- Fechar o jogo no meio e voltar retoma no mesmo esporte com a mesma tabela.
