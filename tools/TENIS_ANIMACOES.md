No jogo, abra **Tênis → Laboratório de movimentos**. No Godot, também é possível
abrir `tools/tennis_animation_viewer.tscn` e pressionar **F6**.

- Escolha o movimento na lista.
- Pause e use os botões de um quadro para inspecionar o contato das mãos e dos pés.
- Arraste a linha do tempo para rever qualquer instante; cada ciclo dura 4 segundos.
- Reduza a velocidade para conferir as transições.
- Arraste a cena para girar a câmera e use a roda para aproximar.
- Os botões Frente, Lado e Costas facilitam comparar a postura.
- Selecione a câmera das mãos, dos braços ou dos pés para conferir os detalhes.
- Ative **Mostrar ossos e contatos** para ver o esqueleto e o ponto de pegada.
- Os ajustes de passada, elevação dos pés e cadência afetam somente a prévia
  até clicar em **Salvar no jogo**. **Recarregar** recupera os valores do arquivo.

O painel mede a distância da pegada, contato da mão de apoio, ângulos de punho,
cotovelo e joelho, altura da sola e variação dos comprimentos dos ossos.
Essa variação considera as proporções configuradas do personagem, que também
são preservadas ao voltar na linha do tempo.

A mão usa como posição neutra o alinhamento entre os dedos medidos do modelo
e o antebraço. A inclinação da mão esculpida na pose de origem não conta como
flexão anatômica do punho. Essa correção é ativada somente pelo tênis.

O ciclo de pernas distingue apoio, transferência calcanhar/ponta e recuperação
no ar. A duração do apoio depende da velocidade e do alcance real das pernas.
O antebraço não tem o atraso de duas suavizações sobrepostas, e os golpes têm
preparação, contato, acompanhamento e recuperação separados.

Referência visual de ritmo e postura: os clipes oficiais de
[Mario Tennis Aces](https://www.nintendo.com/jp/switch/alera/technique/index.html).
Os movimentos foram recriados para este esqueleto; não são clipes originais
extraídos do jogo da Nintendo nem uma reprodução certificada quadro a quadro.

Há 15 ações, incluindo arrancada, frenagem, reversão, diagonal e saque com salto.
Os limites articulares e comprimentos são verificados automaticamente; isso
não certifica realismo humano completo. A corrida rápida ainda pode deslizar
no chão: o aviso laranja evidencia esse ponto para o próximo ajuste de apoio.

O laboratório usa o modelo escolhido no jogo e o controlador real do tênis,
`game/tennis/athlete_visual.gd`, com a locomoção em `tennis_body.gd` e os ajustes
em `motion_tuning.json`. Alterações nesses arquivos também afetam a partida.
Os movimentos de basquete não são usados para reproduzir as ações do tênis.
O chão tem marcações de 1 metro e a câmera acompanha o deslocamento real do jogador.

Para verificar o laboratório:
`godot --headless --path . res://tools/verificar_estudio_tenis.tscn`

Revisão aplicada em 23/11/2026: o tênis usa os comprimentos originais dos braços,
sem o alongamento global de 25%. `hand_skin.gd` duplica as malhas desta modalidade,
remove influência dos dedos em mangas/pulseiras, solta os dedos do antebraço e
recompõe a mistura Hand/Fingers1/Fingers2 numa faixa de 36 mm por articulação.
O polegar conserva sua máscara. As outras modalidades mantêm os recursos originais.
O cabo da raquete e a bifurcação têm espaço separado para a mão de apoio.

A caminhada do laboratório usa 0,85 m/s, apoio de 64% por perna, elevação de
25 mm e altura da pelve derivada da perna de apoio. Nos dois segundos capturados
a 30 fps, não houve quadro com ambos os pés no ar; 21/60 tiveram duplo apoio.
A continuidade da rotação do antebraço evita trocar a pronação de lado em ±PI.
O painel conta os pés efetivamente próximos do chão. A distância da âncora do
cabo mede sua fixação ao esqueleto; não certifica contato da superfície dos dedos.

Verificações desta revisão: 154 testes unitários, 933 verificações do laboratório,
34.174 dos personagens na quadra e 226.656 de locomoção sem falhas. A pele foi
conferida em 37.792 vértices, incluindo roupas. Capturas e vídeo estão em
`production/qa/evidence/tenis-correcao-2026-11-23/`.

A revisão visual ainda identifica uma dobra localizada junto ao indicador,
oposição fraca do polegar e a raquete sobrepondo o rosto em algumas vistas da
postura pronta. A corrida tem deslize nas transições. O contato visual com a
bola ainda usa tempos de golpe independentes do lançamento físico: essa revisão
não resolve essa sincronização nem certifica anatomia perfeita.

Após a segunda revisão visual de 23/11, a locomoção passou a guardar pontos
de apoio em coordenadas da quadra e prever a aterrissagem de cada pé. A pelve
acompanha a perna de apoio também na corrida, com menos agachamento e elevação
menor do pé. O ator de controle e suas colisões conservam as movimentações
originais. A lateral foi posteriormente substituída pelo passo de recuperação
frontal da referência enviada, descrito abaixo.

A espera mantém a raquete abaixo do rosto. Forehand/backhand têm acompanhamento
em lados distintos; o backhand passa à frente do tronco sem atravessar a cabeça.
O saque ganhou orientação própria do cotovelo e rotação do tronco; o desvio para
evitar a cabeça conduz a raquete para cima durante o saque, em vez de abaixá-la.
As capturas desta base estão em `production/qa/evidence/tenis-base-movimentos-2026-11-23/`.
Ainda exigem avaliação visual a propulsão da corrida, as mudanças bruscas de direção,
a preparação do saque e o contato com a bola. Limites geométricos aprovados não
significam que esses movimentos já tenham qualidade final.

O guia visual enviado passou a orientar a base pronta, a caminhada e o passo
lateral. A base está mais aberta, com joelhos semiflexos e raquete à frente;
na caminhada lenta a mão de apoio também acompanha o cabo. O lateral mantém
o peito voltado para a quadra e alterna abertura e recuperação dos pés, com
largura mínima para evitar que eles se juntem. A prévia lateral usa 1,6 m/s;
a velocidade e as colisões da partida não foram alteradas.

**Pronto / aquecimento** inclui pequenos saltos de 18 mm, a 1,5 ciclos/s,
com carga, impulso, voo e amortecimento. O salto move somente o modelo visual.
Ele para ao caminhar, carregar ou executar um golpe. O controle **Saltinhos na
espera** ajusta a altura; o período padrão fecha seis ciclos nos quatro segundos
do laboratório. As capturas estão em `production/qa/evidence/tenis-guia-movimentos-2026-11-23/`.

Foi corrigida a atualização de `KneeSupport` e `NeckSupport` depois da pose do
tênis: os ossos auxiliares da pele conservavam a dobra da animação genérica
anterior. A verificação agora compara o suporte do joelho com a articulação
atual em todas as ações. Os testes do laboratório somam 1.480 verificações,
incluindo voo/apoio dos saltinhos, repetição sem corte no ciclo, base lateral
e deformação dos joelhos. Ainda há deslizamento nos deslocamentos laterais
e nas transições rápidas, e a pegada/polegar e o sincronismo com a bola
continuam exigindo refinamento; a referência não está reproduzida integralmente.

A defesa do **analógico direito** agora usa um **rolamento no chão**. No
laboratório, selecione **Rolamento defensivo**. O corpo comprime, recolhe as
pernas e a cabeça, completa uma rotação na direção acionada e se levanta. A
raquete permanece vinculada à mão. Volumes de proteção do corpo e amostras do
equipamento mantêm a apresentação acima do piso. A rotação modifica somente
o modelo visual; comando, custo, alcance, movimento e tempo da defesa continuam
sob as regras existentes. Uma devolução antecipada deixa a animação completar
a rotação, evitando o salto instantâneo de uma pose invertida para a posição
em pé. A direção vem do mesmo estado usado na partida e na LAN.

As verificações do laboratório somam agora 2.282 checagens: incluem as quatro
direções do rolamento, recolhimento das pernas, afastamento do piso, ausência de
desvio acumulado do modelo e recuperação após devolução antecipada. Capturas
e vídeo estão em `production/qa/evidence/tenis-rolamento-2026-11-23/`.

Na simulação geral `game/tennis/verify.tscn`, as verificações de comando do
analógico, energia, alcance e devolução passaram; de 266 checagens, duas de
interface falharam na execução headless (foco do painel de controles e indicação
NICE da barra de saque). Não foram modificadas nesta alteração.

A integração na partida foi conferida acionando `_stick_trick` diretamente,
avançando o temporizador real da defesa e chamando `_update_racket`: quatro
direções para os dois lados da quadra. As 35.390 verificações do teste de
personagens passaram, incluindo essa cadeia de comando até o rolamento completo,
recuperação e preservação das posições físicas do jogador e da bola.

Antes do saque, a bola agora fica apoiada na palma real da mão livre, com os
dedos em pose de sustentação, em vez de usar uma posição fixa ao lado da cabeça.
O início do lançamento parte desse ponto e converge para o mesmo ápice/instante
ideal já usados no jogo. Durante a espera, a interpolação da LAN também respeita
a mão local. As 35.586 verificações de personagens/partida passaram, incluindo
contato na mão nos dois lados, desprendimento ao lançar, continuidade do primeiro
quadro, ápice preservado e origem de lançamento na LAN. Capturas em
`production/qa/evidence/tenis-bola-na-mao-2026-11-23/`.

Correções dos especiais: o Zone/R1 exige o jogador dentro do círculo dourado
visível (raio de 0,8 m). Pode ser ativado antes de a bola chegar, inclusive
enquanto ela ainda atravessa a quadra; bloqueia quando ela já passou pelo
jogador. Nos dois especiais, adversários
ficam imóveis durante introdução e mira; movimento/inércia anteriores são
zerados, golpes dos adversários ficam bloqueados até a confirmação e o cliente LAN não mantém
deslocamento previsto. A defesa volta a mover-se no aviso de preparação
(`windup`), após confirmação do alvo. O limite de tempo permanece: ao expirar,
confirma e dispara no alvo atual, conforme solicitado. O teste
`tools/verificar_especiais_tenis.tscn` passou em 236 checagens, cobrindo círculo,
bola que ainda vem/que passou, CPU/humano, um contra um/duplas, cliente LAN,
disparo por tempo e defesa assistida.

A defesa do mini especial tem alcance de 2,2 m e janela de acerto perfeito de
160 ms. Um acerto no tempo conserva as barras. Se houver erro de contato ou
nenhuma batida, a bola é devolvida automaticamente quando passa dos defensores
ou antes de perder o ponto no segundo quique: custa exatamente uma barra e
não concede energia nem acrescenta empurrão. Em duplas, o defensor mais próximo
recebe o dano uma única vez. A devolução baixa parte da posição real da bola,
sem elevá-la por teleporte. A regra de quebra ao zerar as barras foi preservada;
a defesa do especial normal, incluindo seu dano de três barras, não mudou.

O especial completo (L) pode ser ativado com energia cheia em qualquer posição
do personagem quando a bola adversária estiver no seu lado da quadra. Distância,
altura e proximidade da rede não limitam a ativação, inclusive na recepção do
saque antes do quique e em duplas. Uma bola sobre a rede, no lado adversário ou
devolvida pela própria equipe não habilita o especial. O teste de especiais
passou em 262 checagens após essa alteração.

Validação após integrar a main `45e5c878`: 240 testes unitários, 282 checagens
da partida (46 devoluções e seis pontos), 262 dos especiais, 2.282 do laboratório
e 35.586 de personagens passaram sem falhas. As duas falhas de interface citadas
acima pertencem à execução anterior à integração e não ocorreram nesta rodada.
Foram preservados os atributos dos atletas, os controles configuráveis, a
apresentação da partida e os campos de sincronização de rolamento da main.
