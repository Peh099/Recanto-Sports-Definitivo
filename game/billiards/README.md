# Sinuca — bola 8

O modo atual segue o pedido de bolas no triângulo: **bola 8**, com 15 numeradas
(lisas 1–7, listradas 9–15 e preta 8) e uma branca. A implementação anterior das
sete cores brasileiras continua em `rules.gd` e nos seus testes de regressão,
mas a partida usa `pool_rules.gd`. Entre por **Jogar → Sinuca**.

## Jogar

Escolha 1x1 ou 2x2, contra os bots dos amigos ou revezando o controle local.
Em duplas, os parceiros alternam a cada tacada. Na LAN/VPN, crie a mesa ou entre
pelo IP do anfitrião, porta UDP 27648. Vagas vazias ficam com CPU.

A câmera padrão é em primeira pessoa. Arraste o botão direito para mirar;
segure e solte o esquerdo para carregar/tacar. A força também pode ser escolhida
na barra, com WASD ou com a roda do mouse. Shift dá precisão. C alterna para a
vista superior ortográfica e volta; nela, botão direito seleciona bola/caçapa.
**Tacada** abre cantada e efeito. E aplica giz. Espaço confirma a branca quando
estiver na mão. Esc/Start abre a pausa comum, incluindo controles remapeáveis.

Controle: analógico esquerdo ajusta mira/força, direito escolhe efeito, X carrega
e solta a tacada, Y aplica giz, A confirma a branca, B centraliza o efeito, LT dá precisão e Select
alterna as duas câmeras. O ponto vermelho no controle de efeito indica risco de
escorregada da ponteira com a quantidade de giz disponível.

## Triângulo e regras

O triângulo tem cinco fileiras, com contatos separados por apenas 0,02 mm. A 8
fica no centro e os dois cantos traseiros pertencem a grupos opostos. A saída
deve converter uma bola ou levar quatro numeradas à tabela. A CPU executa uma
abertura forte no vértice. Não se escolhe o grupo na saída: uma conversão cantada
posterior define lisas e listradas. Cada equipe limpa o próprio grupo antes da
8; converter a preta cedo, na caçapa errada ou com falta perde a partida.

Primeiro contato incorreto, branca encaçapada/fora, bola fora e ausência de
tabela após contato sem conversão são faltas. Após falta comum, branca pode
ser colocada na mesa inteira. Na saída/repetição, fica atrás da linha de saída.
A preta que cai na saída é recolocada. Nesta versão casual, saída insuficiente
refaz automaticamente o triângulo para o adversário, e a opção de recolocar a
8 é aplicada automaticamente, sem menu de arbitragem de torneio.

Referência: [regras de bola 8 da WPA](https://www.wpapool.com/wp-content/uploads/2026/01/2026.01.02-WPA-Rules.pdf).
Não se aplicam ao modo atual a contagem brasileira de sete pontos por falta,
bola da vez, continuação livre ou repetição por encaçapar a vermelha.

## Personagens e tacos

Os personagens usam os modelos e aparências do restante do projeto. Todos
mantêm o próprio taco visível na mão, em uma pose de espera com respiração
discreta. Eles **não circulam seguindo a mira** e os adversários não caminham
durante a preparação alheia. Só quem confirmou uma tacada vai até a posição de
golpe. Depois, permanece onde parou aguardando sua próxima vez.

`motion.gd` tem postura de espera, transporte do taco, aproximação, preparação,
golpe, acompanhamento e aplicação de giz. A caminhada curta usa uma camada
própria de pernas, sem o trote dos esportes de quadra. IK usa os comprimentos
originais e a palma medida do modelo; o taco fica ao lado da cabeça, com os
dedos fechados e helpers de pele atualizados. A câmera de primeira pessoa oculta
o próprio corpo para não atravessar a lente; os demais atletas continuam visíveis.

## Física e giz

A simulação usa metros, segundos e radianos, passo fixo de 240 Hz e subdivisão
por velocidade. Inclui deslizamento, transição para rolamento, rotação, colisões
com dissipação e atrito tangencial, tabelas e bocas/bicos. Puxada, seguida,
efeito lateral, deflexão e escorregada são simulados. Mantém a calibração atual
da mesa de 2,84 x 1,42 m, bolas de 52,5 mm e 142 g; não representa uma mesa
específica medida. Saltos e massé com elevação do taco ficam fora deste modelo.

O giz é individual: aplicar leva 1,2 s; cobertura diminui por tacada, força e
efeito. Ele aumenta aderência da ponteira, sem aumentar a força de um golpe
central. As caçapas têm abertura e poço; materiais e modelos são próprios do
projeto. [Real Pool 3D](https://eivaagames.com/games/real-pool-3d/) foi usado como
referência de enquadramento e apresentação.

## Rede e verificação

O anfitrião valida turnos, fases, parâmetros e posições e simula regras/física.
Snapshots comprimidos saem a 20 Hz; aparências/nomes usam atualização confiável
separada, evitando repetir esses dados em cada pacote. O convidado interpola
o estado; desconexão do anfitrião bloqueia comandos e vaga de convidado que sai
volta à CPU. A pausa pessoal na LAN não paralisa a partida.

- `tests/unit/sinuca/`: física, triângulo, grupos, branca livre, faltas, bola 8 e
  preservação da implementação anterior.
- `godot --headless --path . -s res://tools/verificar_sinuca.gd -- --drive-role sinuca-partida`
  verifica a cena real, espera sem deslocamento, contato com tacos, primeira
  pessoa, câmeras, giz, abertura, reinício e snapshots.
- Sem `--headless`, adicione `--capture` para evidências em
  `production/qa/evidence/sinuca/`, incluindo a pose de espera com taco.
- LAN: execute `tools/verificar_sinuca_lan.gd` em um processo `--host` e três
  `--join`, cada um com `--drive-role` diferente e `--report caminho.json`.

As verificações matemáticas não certificam qualidade artística ou anatomia
perfeita; as animações e aparências devem continuar sendo avaliadas em jogo.
