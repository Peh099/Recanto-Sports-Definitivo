# Vôlei — especificação de comportamento

Fonte única da implementação em `game/volleyball/sim/`. Descreve **o que** acontece em
jogo (regras, tempos e números), não como o código é escrito. Os valores de ajuste
vivem em `game/data/volei.json`; os nomes de chave aparecem entre parênteses.

Unidades: metros e segundos. A rede fica em z = 0; o time da casa ocupa z > 0.

## 1. Quadra e rede
- Meia-largura 4,5 e meia-profundidade 9,0 (quadra 9 × 18) (`quadra.meia_largura`, `quadra.meia_profundidade`).
- Rede com 2,2 m (`rede.altura`), cobrindo |x| < 4,7; antenas em |x| = 4,5, com raio de choque 0,42, subindo 1,0 acima da rede.
- Faixa das linhas: meia-largura 0,025.
- **Dentro/fora:** a bola é DENTRO quando |x| ≤ meia_largura + faixa + raio da bola e |z| ≤ meia_profundidade + faixa + raio. Encostar na linha conta como dentro.
- **Fim imediato do rally:** a bola passa de meia_largura + 7 para o lado, de meia_profundidade + 9 para o fundo, ou cai abaixo de y = −2. Bater em parede do cenário = bola fora.
- **Invasão:** jogador no chão, de pé, mais de 0,3 dentro da quadra adversária (e dentro da largura) comete falta de linha central.
- **Formação:** rede z = 1,8, fundo z = 0,65 · meia_profundidade, x espalhado em ±(meia_largura − 1,6); jogador sozinho a 0,45 · meia_profundidade.

## 2. Física da bola
- Raio 0,26; gravidade 11; sem arrasto (integração simples por quadro).
- **Chão:** restituição 0,5; atrito horizontal ×0,75 por quique; se o quique vertical ficar abaixo de 1,2, a bola para de quicar e rola, freando 4 m/s².
- **Curva:** o direcional horizontal no ar gera aceleração lateral −x · 12, escalada pela velocidade horizontal / 13, decaindo com constante de 0,5 s.
- **Tempo de voo pelo direcional:** puxar para trás alonga o voo ×1,25 ("flutuar"); empurrar à frente encurta ×0,85 ("acelerar").
- **Lançamento por alvo:** cada toque escolhe um tempo de voo T e a velocidade balística exata para cair no alvo (y = 0):

| Toque | Regra do voo |
|---|---|
| Manchete | T = lerp(1,05; 1,85; potência); velocidade horizontal ≤ 12 |
| Levantamento | chega à altura lerp(3,0; 4,0; potência) no alvo; T = 1 / lerp(1/1,45; 1/0,36; potência²). Toque leve: T = 1,65. Rápido: T = 0,36, chega a 4,0, velocidade ≤ 34. Torre (para si): T = lerp(1,45; 2,5) |
| Ataque | velocidade lerp(8; 30; potência), até ×1,45 com potência > 1; voo mínimo lerp(0,85; 0,28); velocidade mínima 4. Ataque leve vira **largada**: sobe 1,3 e cai com até 2,8× a gravidade |
| Largada de segunda | T = lerp(0,7; 0,5); velocidade mínima 7; a subida cresce em passos de 0,15 até passar a faixa com folga de 0,15 |

- **Folga da rede** (manchetes, levantamentos, toques de bots e saques): se o alvo está do outro lado, T aumenta até o arco passar rede + margem + raio. Margens: passes 0,35; ataques lerp(0,8; 0,04) pela potência; saques lerp(1,6; 0,14). Alvos do outro lado ficam no mínimo 0,85 além da rede.
- **Bola na rede:** se passa até 0,1 abaixo da faixa, **pula** por cima: sobe clamp(2,6 + 0,14 · velocidade; 3,4; 5,6), avança 0,35 e mantém 15% da velocidade lateral. Mais baixa, a rede **segura**: mantém 25% de x/y e z volta com 7%. Nos dois casos a curva e o efeito flutuante são cancelados.
- **Antena:** cruzar a até 0,42 de uma antena (de −0,15 a +1,0 da altura da rede) rebate a bola. Cruzar por fora das antenas é falta "fora da antena".
- **Trava pós-ataque:** dura max(0,5; clamp((velocidade − 15) · 0,09; 0; 0,7)). Durante ela ninguém no ar toca; quem está no chão só consegue manchete com a potência = qualidade da recepção.
- **Bola espirrada** (erro): sai em direção aleatória com 5–9 de velocidade horizontal e 2–4,5 para cima.

## 3. Saque
- **Preparação:** o lado que ganha o saque roda uma posição (exceto o primeiro saque). Saca quem está na última posição do rodízio, colocado em x = 0,35 · meia_largura · lado, z = lado · (meia_profundidade + 0,8), com a bola presa nas mãos.
- **Relógio:** 15 s (configurável 5–60). Zerou = falta de saque.
- **Bots:** lançam após 1,0–2,2 s aleatórios depois de prontos; 2 s de tolerância se nunca ficam prontos.
- **Zona:** atrás da linha de fundo, até 9 de profundidade e até meia_largura + 2,5 para o lado (tolerância 0,6).
- **Lançamento humano:**
  - rápido (botão de saque): sobe a 7,5;
  - carregado (segurar e soltar o botão de toque): sobe lerp(6,5; 12,8; carga), carga = tempo / 0,8 s;
  - deriva na direção da mira até 3,5 m/s (o limite cresce com a carga acima de 0,2), nunca a menos de 1,2 da rede.
- **Tipos de saque:**
  - **No ar = saque viagem:** resolve como ataque "dirigido": T = lerp(1,3; 0,55) para potência mapeada em [0,35 … 1,35]; folga da rede 0,14; a gravidade sobe até ×2,6 para a bola cair logo depois da rede. Potência = carga (máx. 0,9) × fator de corrida × 1,2. O fator de corrida vai de 0,35 a 1,25 quando a velocidade de aproximação vai de 2,4 a 4,4 m/s (curva quadrática).
  - **Flutuante:** no ar puxando o direcional para trás (y < −0,45). Potência máx. 0,75; T = lerp(1,6; 1,3); oscila ±0,34 para os lados e 0,16 na vertical. Com pouca carga, paira e depois cai. Quem recebe correndo acima de 12% da velocidade máxima dá um passe tremido; acima de 60%, espirra.
  - **No chão = saque por baixo:** manchete com folga de passe.
- **Faltas:** relógio zerado; bola quica antes do toque do sacador; pé na linha (último |z| no chão < meia_profundidade − 0,05 no contato); companheiro toca o saque antes de cruzar; primeiro toque do time que recebe é ataque/largada ou bloqueio acima da rede; saque por fora das antenas.

## 4. Toques
- **Tipo automático:** bola do outro lado → BLOQUEIO se no ar, senão nada. No ar → ATAQUE se a bola está a ≥ 1,8, senão LARGADA. No chão → MANCHETE. O botão de levantar força LEVANTAMENTO. Ataque com a bola a menos de 0,7 acima dos pés vira "chute" (manchete com potência 0,2).
- **Alcance:** esfera no peito (1,0 de altura) com raio 1,15 × escala do atleta; +0,85 no ar atacando; antebraço no chão +0,4 de alcance e 0,35 à frente, para bolas até 1,9; levantamento no ar alcança 1,35 para baixo. O trajeto da bola no quadro é varrido até 1,0 (bolas rápidas não atravessam). Tolerância de 0,1 s.
- **Botão de toque (carga/fila):** apertar cedo enfileira a intenção (1,05 s no chão, 0,35 s no ar). Segurar carrega até 0,8 s (2,2× mais rápido no ar). Soltar em menos de 0,2 s = toque leve. Soltar fora do alcance = "cedo" ou furada (recuperação 0,55 s). Depois de qualquer toque, o mesmo atleta fica 0,12 s sem tocar.
- **Qualidade da recepção (= potência da manchete):** começa em 1,0; −0,45 × (velocidade do atleta / 5,9); −até 0,35 conforme a bola vem de 6 a 18 m/s (andar de lado reduz essa perda para 45%); máximo 0,35 mergulhando ou caído. Recepção forte "planta" o atleta (corta até 72% da velocidade).
- **Levantamento:** disponível com a bola no próprio lado, acima de 0,2, ao alcance ou prevista a até 5,5 do peito em 1,5 s. Carga cheia = levantamento rápido (se a mira estiver a menos de 1,0 do levantador = torre). Fora do alcance, fica na fila por 0,9 s. Mira limitada ao próprio lado (profundidade 0,35 a meia_profundidade + 1; margem 1,0).
- **Largada de segunda:** no ar, no terço da frente (≤ meia_profundidade/3 + 0,3), empurrando para a rede (> 0,6) → largada por cima da rede.
- **"Rápido!":** ataque ou largada de outro companheiro até 0,95 s depois de um levantamento.
- **Potência do ataque:** min(carga; 0,9) × fator de corrida (0,85 → 1,2 com aproximação de 0 a 4,6 m/s). **Ataque perfeito:** contato com |vy| < 0,7 (no ápice) → potência 1,0, "perfeito" e anel. Empurrar à frente (> 0,45): +0,15. **Bônus de combo:** ataque no 3º toque ou qualquer saque ×1,2. Congelamento do impacto 0,05–0,12 s (0,11 no perfeito). Ataque "leve" (largada, potência < 0,25 ou alvo a menos de 4,0) muda só a animação.
- **Mergulho** (botão de mergulho no chão): na direção da mira ou do ponto previsto da bola a 0,35 de altura, nunca a menos de 0,9 da rede. Lateral se > 70° fora da frente (exige ≥ 30% de estamina depois do custo). 15,5 m/s por 0,5 s, caindo a 30%. Custa 45 de estamina; abaixo disso é fraco (velocidade ×0,55–1, duração ×0,78–1). Alcance: cápsula de 1,45 com raio 1,1; recebe sozinho como manchete de qualidade ≤ 0,35. Levantar 0,55 s (0,75 caído de costas). Bater em objeto ou na rede derruba.
- **Bola que bate no pé (carom):** bola caindo abaixo de 0,55, a até 0,6 dos pés de um atleta parado no chão: mantém 45% da velocidade (máx. 6,5), sobe 3 + 0,25 · velocidade (máx. 7), espalha ±0,6 rad. Conta como toque; a ≥ 11 de velocidade derruba o atleta.
- **Bola no corpo do adversário:** cápsula de raio 0,3 e altura 1,3; reflete mantendo 15–35% da velocidade e sobe 1,5 + 0,12 · velocidade.

## 5. Bloqueio
- **Entrada:** botão de bloqueio no ar, se ainda não tocou nesse pulo e está livre. No chão o mesmo botão mergulha.
- **Tempo e faixa:** fica ativo 0,08 s depois de começar. A faixa vem do direcional x (±0,8); uma troca de faixa é permitida e leva 0,22 s. Centro = pés + (faixa; 1,7 para cima; 0,35 para a rede). Raio 0,85 + raio da bola.
- **Contato:** bola indo para o lado de quem bloqueia; bola do lado dele ou disputada a ±0,26 da rede acima da faixa; base da bola a pelo menos altura da rede − 0,05; intervalo entre bloqueios 0,25 s.
- **Bloqueio quebrado** (só contra ataque):
  - sempre quebra se o ataque vem contra a frente de quem bloqueia (alinhamento < −0,1);
  - nunca quebra dentro da **janela perfeita** de 0,26 s depois de ativar;
  - senão quebra se potência ≥ 0,82 e (atraso + 1,6 · desvio) × corrida ≥ 0,7, com atraso = (tempo ativo − 0,26) / 0,35, desvio = 1 − alinhamento, corrida = lerp(0,3; 1; impulso do atacante), impulso = aproximação de 1 a 4,6 m/s.
  - Resultado: a bola mantém 82% da velocidade horizontal e é jogada para baixo (−1,2); quem bloqueou é empurrado; texto "bloqueio quebrado!", efeito de escudo trincando e susto da torcida.
- **Desvio normal:**
  - **Toco:** vai para a mira de quem bloqueia a max(0,75 · velocidade de entrada; 5) em 0,25–1,1 s; bloqueio atrasado espalha até 3,0 na mira.
  - **Explorado:** contato fora do centro (|x| > 0,7 ou mais de 0,55 acima do centro) desvia: mantém 60% (mín. 28%), escorrega para o lado, sobe 2,2+.
  - **Bola fraca:** ataques de potência 0,4–0,7 e largadas tendem a cair mortos (vy −1 → 3,5 se atrasado, velocidade máx. 4,5).
- **Bloqueio de corpo:** atleta no ar a até 1,5 da rede com a bola acima da rede também bloqueia.
- **Efeitos de jogo:** toco conta estatística e mostra "toco"; "Um toque!" é chamado 0,3 s depois se a bola volta para o lado de quem bloqueou; janela de 0,3 s em que o bloqueio de um companheiro não conta; bots ficam distraídos 0,25–0,5 s.

## 6. Regras, faltas e pontuação
- **3 toques por lado** (4º = falta "quatro toques"); **sem dois toques seguidos** do mesmo atleta (exceto jogando sozinho); companheiros ficam 0,25 s travados depois de um toque; bloqueios zeram a contagem; a contagem zera quando a bola muda de lado.
- **Contador de combo** 1/2/3; som de falha se o 3º toque for manchete ou levantamento.
- **Sem falta de toque na rede** para atletas (só balança a rede).
- **Faltas:** saque (relógio, quique, companheiro), pé na linha, invasão, fora da antena, ataque no saque, quatro toques, bola fora (perde quem tocou por último), bola na parede.
- **Quique:** dentro → perde o lado onde caiu; fora → perde quem tocou por último.
- **Pontuação por rally**; quem ganha o rally saca. Padrão: 7 pontos, 2 de vantagem, melhor de 3. Os times trocam de lado entre sets; quem perdeu o set saca primeiro. Pausa depois do ponto 2,3 s; entre sets 4,8 s.
- **Opção "rodar a cada ponto":** o time que saca também roda quando ganha o ponto.
- **Rodízio:** posições divididas em frente (n/2) e fundo; saca sempre a última posição.
- **MVP:** pontos ×3; aces/tocos/assistências/defesas ×2; levantamentos/recepções ×1.

## 7. Movimento e controles
- **Corrida:** velocidade 5,9; aceleração 46 parado, 25 virando, 24 parando. Inverter direção (produto < −0,2) acima de 3,4 m/s "planta" por 0,17 s com 55% de aderência (recarga 0,32 s). Giro 9,4 rad/s. Andar de lado: ×0,88 (×0,8 para trás), olhando para a mira. Em posição de recepção ×0,5; recuperando ×0,4.
- **Pulo:** segurar até 0,75 s; velocidade = lerp(7,5; 11,2; carga). Gravidade 22, ×0,45 perto do ápice (|vy| < 3,5), ×1,3 caindo. Segurar 1,0 s além da carga cheia faz a carga cair 1,2/s. **Pulo "BAM":** carga cheia solta entre 0,7 e 0,9 s depois de encher → 11,2 × 1,28 e zera a estamina (só humanos). Mantém 62% da corrida (até 115% em disparada). Apertar pular 3 vezes no ar derruba.
- **Estamina:** máximo 100; disparada gasta 36/s; mergulho 45; recupera 13/s depois de 1,2 s parado. Zerou = esgotado: espera 0,5 s, recupera 13/s (×0,6 andando) e libera em 35. Disparada: ×1,25 cheio, ×1,06 vazio (sobe 5/s, desce 3/s).
- **Corpos:** companheiros se empurram no ar (alcance 0,85; 1,05 mergulhando); cair sobre um companheiro no chão a até 0,68 é pisão.

| Ação | Teclado/mouse | Controle |
|---|---|---|
| Mover | WASD | analógico esq. |
| Mirar | ponto do mouse no chão | analógico dir. (Q recentra) |
| Pular | Espaço | A |
| Tocar (segurar carrega) | botão esq. | RT |
| Levantar | E | X |
| Mergulhar (chão) / bloquear (ar) | botão dir. | B |
| Saque rápido | R | Y |
| Andar de lado | Shift | LT |
| Disparar | Ctrl | LB |
| Chamadas | 1–7 | direcional |

## 8. Bots
- **Decisão** a cada 0,18 s × multiplicador de dificuldade, e na hora quando a contagem de toques muda. Modos: parado, receber, apoiar, defender, bloquear.
- **Bola vindo:** prevê a queda e escolhe quem recebe pela distância, descartando quem não chega ou está travado; humano no ar disputando tem prioridade. 1º toque mira o companheiro mais próximo em z = 1,4; 2º levanta para o atacante (±0,8; profundidade 1,4 + 0–0,4) ou para quem já está no ar; 3º ataca o "espaço vazio": o melhor de 8 pontos aleatórios mais longe dos adversários.
- **Bola do outro lado:** escolhe bloqueadores para os atacantes perigosos; ficam em z = 1,1 na faixa projetada do atacante, a 1,0 de um humano bloqueando; pulam por 0,62 s quando o atacante se compromete ou o contato se aproxima.
- **Erro de mira:** ±0,9 × (1 − 0,6 · agressividade) × multiplicador; a agressividade sobe de 0 a 1 entre 8 e 23 s de rally.
- **Tempo do ataque:** carga = tempo até a bola chegar a 2,45 m − 0,32 (0,55 em levantamentos altos), limitada a 0,2–0,72. Corrida forte com chance 0,3/0,55/0,8 conforme a dificuldade; também atacam em tempo rápido.
- **Saque:** chance de viagem 0,7, flutuante 0,3, corrida 0,8 (variam pela persona). Alvo: espaço vazio com |x| ≤ meia_largura − 0,8, profundidade 2,5 a meia_profundidade − 1,2. Lançamento parado 7,0; viagem 11,5.
- **Personas:** equilibrado, agressivo (mais rápidas, largadas, viagem e contra-ataque de segunda) e muralha (mais mergulhos, menos erro).
- **Dificuldades:**

| | Fácil | Normal | Difícil |
|---|---|---|---|
| Erro de mira | ×1,7 | ×1,0 | ×0,55 |
| Pensar | ×1,5 | ×1,0 | ×0,7 |
| Carga do pulo | ×0,82 | ×1,0 | ×1,04 |
| Erro no mergulho | 2,1 | 1,3 | 0,7 |
| Chance de não mergulhar | 0,5 | 0,12 | 0 |
| Distância para disparar | 4,5 | 3,4 | 2,6 |

- **Mergulho:** quando correndo não chega, a distância está entre 1,25 e o limite de alcance (+1,5 se a bola é "nossa") e há estamina.
- **Bots nomeados:**

| Bot | Corpo (movimento / alcance) | Traço |
|---|---|---|
| Luis | alto, 0,80 / 0,91 | saque seguro: sempre por baixo, no centro a 0,52 · meia_profundidade, potência 0,5 |
| Gilvam | pesado, 0,82 / 1,07 | saque seguro; erra 55% dos levantamentos e manchetes de 2º toque; fala uma chamada aleatória a cada 1,8–3 s |
| Hian | 0,88 / 1,0 | estamina infinita; mergulha já a 0,85 mesmo se chegaria correndo, nunca deixa de mergulhar, dispara sempre |
| Edinho | 0,93 / 0,96 | receptor: conta 50% da distância para ser escolhido nos toques 0–1 |
| Marcos | 0,53 / 1,08 | segura posição: só se move para receber; escolhido com 1,6× a distância |
| Samuel | 1,02 / 1,04 | sempre saque viagem (lança a 14, pulo ×1,35); 45% das vezes mira 5 m longe demais, senão centro a 0,55 · meia_profundidade |
| Pedro | 1,0 / 1,04 | corrida de ataque ×1,55; 70% dos ataques vão na rede a 28 m/s |
| Anderson | baixo, 1,16 / 1,02 | rápido, sem traço especial |

## 9. Retorno visual e sonoro
- **Rede:** força = clamp(velocidade do impacto / 13; 0,35; 1,9); som abafado, a rede balança no ponto do toque, antenas balançam; acima de 1,1 solta poeira; o balanço decai em exp(−1,1 t); atletas correndo perto somam 0,45. Bola que pula a faixa e faz o ponto = "na fita".
- **Apito:** início do saque, toda falta, todo ponto, antena (com chamada "antena").
- **Marcador de queda:** no ponto onde caiu: "dentro", "fora" ou "bloqueio para fora".
- **Bola fora:** animação por cenário (ver `volei-caos.md` e os cenários).
- **Momentos:** ace, linha, fora, pé na linha, falta, set point, set, jogo. Ataque decisivo com potência > 0,65 → câmera lenta e torcida.
- **Destaques de toque:** "rápido!", "perfeito" (som forte + anel), "mergulho", "toco", carom (tremor de câmera), "bloqueio quebrado!".
- **Pulo:** carga cheia → anel e poeira no chão; BAM → redemoinho.
- **Textos:** "tremido", "espirrou!", "escorregou!", "cedo".
- **Chamadas:** "Um toque!" automático depois de bloqueio; 7 chamadas rápidas, no máximo 4 a cada 8 s com recarga de 5 s.
