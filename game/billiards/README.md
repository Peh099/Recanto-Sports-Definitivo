# Sinuca brasileira

Branch `feat/sinuca`, a partir da main `4fb1a60b`. Entre por **Jogar → Sinuca**.
Escolha 1x1 ou 2x2. No modo local, jogue com os bots dos amigos ou reveze o
controle com pessoas. Na LAN/VPN, o anfitrião abre a mesa; os convidados entram
pelo IP, UDP 27648. Vagas vazias são controladas pela CPU. Em duplas, os parceiros
alternam a cada tacada, inclusive nas continuações da equipe.

## Comandos

Em primeira pessoa, arraste o botão direito para mirar. Segure e solte o esquerdo
para carregar/tacar, ou ajuste a força e use **Dar tacada**. WASD ajusta mira/força;
Shift reduz a velocidade da mira. E aplica giz, C alterna primeira pessoa e vista
superior ortográfica. Na vista superior, o mouse aponta sobre a mesa e o botão
direito seleciona bola/caçapa. **Tacada** abre a cantada e o controle de efeito.
Com branca
na mão, posicione-a no D e confirme com Espaço ou pelo painel. Bola, caçapa e
uso de tabela antes do primeiro contato são declarados no painel. Q recusa a
jogada quando a regra permitir. O painel lateral tem rolagem em telas menores.

No controle: esquerdo mira/força, direito efeito, X carrega/solta, Y aplica giz,
A confirma branca, B recusa, LT dá precisão e Select troca câmera. Esc/Start
abre a pausa comum dos esportes, com remapeamento independente dos comandos.
O desenho da branca permite escolher o ponto de contato; vermelho indica
efeito que excede a aderência disponível da ponteira.

## Regras e decisões de jogo

São sete coloridas com valores de 1 a 7. A menor disponível é a da vez. Uma
numerada convertida volta à marca; a da vez sai definitivamente. O controlador
distingue escolha inicial, obrigação de jogar a da vez, continuação livre e
numerada opcional com castigo. Faltas creditam sete pontos ao adversário, sem
somar punições múltiplas na mesma tacada. Há recusa, reposição no D, repetição
de saída irregular ou com a vermelha convertida, escolha após saída encoberta,
limites de vantagem e desempate na preta.

A base consultada foi o [regulamento publicado pela AMB](https://www.amb.com.br/wp-content/uploads/2023/07/REGULAMENTO-DA-SINUCA.pdf),
que adota a regra brasileira da CBBS. A [Federação Paranaense](https://www.fprsinuca.com.br/regras/)
também distingue sinuca brasileira das modalidades de pool. A alternância a
cada tacada é a convenção deste modo de duplas. Todas as jogadas de ataque
usam declaração explícita; não há arbitragem humana de intenção ou penalidade
disciplinar. Defesa simples na bola da vez pode terminar sem encaçapar.

## Física

`physics.gd` é uma simulação própria em metros, segundos e radianos, independente
dos corpos rígidos do Godot. Superfície de 2,84 x 1,42 m; bolas iguais de 52,5 mm
e massa calibrada em 142 g. O passo fixo de 240 Hz se subdivide conforme a velocidade para impedir
que tacadas fortes atravessem outras bolas. O pano usa atrito de deslizamento
0,20, resistência de rolamento 0,012 e transição analítica para rolamento puro.
O impulso considera massa e inércia de esfera maciça. Colisões têm restituição
e atrito tangencial; tabelas também transferem efeito lateral. As seis aberturas
e os bicos têm geometria de colisão, sem reflexões nas bocas das caçapas.

Os valores são uma calibração inicial de mesa, pano e borracha, não medições
de uma mesa específica. Referências de modelagem: [dinâmica de impactos na tabela](https://doi.org/10.1243/09544062JMES1964)
e [colisão entre bolas com rotação](https://arxiv.org/abs/2402.13258).
O modelo atual usa taco nivelado: puxada, seguida, efeito lateral, deflexão da
branca e escorregada são simulados; saltos e massé com taco elevado ficam fora
desta versão. Não é uma reprodução exata de todas as condições de uma mesa real.

O giz restaura a cobertura da ponteira após 1,2 s de ação. Cada jogador conserva
sua própria cobertura; cada tacada a reduz, conforme força e efeito. O giz
amplia o cone de atrito da ponta e reduz escorregadas em contatos excêntricos.
Não aumenta a força de uma tacada central. A perda e o contato são determinísticos.

## Apresentação e rede

Usa os mesmos modelos, roupas e aparências dos outros esportes. Os personagens
circulam pelo perímetro externo e o autor da tacada se posiciona antes do golpe.
A camada própria de sinuca controla inclinação, mãos, ponte, taco, giz e
acompanhamento; não alonga os braços. Helpers de joelho/pescoço são atualizados
depois das poses. A pegada é calculada a partir da palma medida do modelo.

A câmera padrão é alinhada ao taco, com o corpo do autor da tacada oculto para
não atravessar a lente. Os demais personagens continuam no salão. C ou o botão
de câmera mostra a mesa inteira de cima e retorna à primeira pessoa, sem
alterar a física. O HUD foi reduzido; a mesa usa pano verde, trilhos com seção
de borracha, madeira escura, caçapas abertas e poços abaixo da ardósia.

Dimensões e marcas seguem o [regulamento e anexos da CBBS](https://www.pdias.com.br/wp-content/uploads/2023/10/09-Regulamento-Esp-Bilhar-Anexos.pdf),
Anexo B: vermelha 35,5 cm à direita da rosa; rosa 71 cm abaixo da tabela superior;
preta a 26 cm dessa tabela; linha do D a 57 cm da inferior, com raio de 23 cm.
As bolas lisas usam o [diâmetro de snooker do fabricante](https://aramith.com/regular-range-snooker-billiards/).
A referência de enquadramento e controles foi a [apresentação do Real Pool 3D](https://eivaagames.com/games/real-pool-3d/);
as regras continuam brasileiras e os modelos e materiais são próprios do projeto.

A física e as regras pertencem ao anfitrião. Clientes enviam intenções, que são
validadas por vaga, turno, fase, domínio numérico, parada das bolas e posição
permitida. Snapshots comprimidos e ordenados saem a 20 Hz. Avatares, giz,
animações, pontos, bola da vez e reposições são sincronizados. Não há previsão
local da física de tacadas. Desconexão do anfitrião interrompe o controle;
saída de convidado devolve a vaga à CPU. A pausa pessoal na LAN não paralisa
a simulação do anfitrião.

## Validação

- `tests/unit/sinuca/`: física analítica, conservação/dissipação, alta velocidade,
  efeito após colisão, giz, marcas, faltas, fases brasileiras, duplas e desempate.
- `godot --headless --path . -s res://tools/verificar_sinuca.gd -- --drive-role sinuca-partida`
  percorre uma partida real, posicionamento, giz, impacto, regras e reinício.
- Sem `--headless`, acrescente `--capture` para salvar evidências em
  `production/qa/evidence/sinuca/`. O teste não concede recompensas.
- Para LAN, execute `tools/verificar_sinuca_lan.gd` em quatro processos: um
  `--host` e três `--join`. Acrescente `--drive-role sinuca-0` etc., diferente
  em cada processo, para usar os sandboxes separados do projeto. O parâmetro
  `--report caminho.json` salva o resultado. Não abra um jogo normal na mesma
  porta durante a verificação.

Os testes não certificam qualidade artística: personagens de proporções
estilizadas e efeitos de contato ainda devem ser avaliados jogando. Capturas
incluem mesa, giz, tacada e vista superior.

Resultado desta revisão: 281 testes unitários/de integração sem falhas,
203 checagens da partida real também em renderização nativa e LAN exercitada
entre um anfitrião e três convidados. A captura de impacto mediu erro da
pegada inferior a 0,01 mm; essa medida não substitui avaliação de toda a pele
e dos movimentos. O snapshot observado ocupou cerca de 989 bytes antes do cabeçalho RPC.
