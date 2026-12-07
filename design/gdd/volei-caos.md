# Vôlei — Modo Caos e cenários (especificação)

Complementa `volei-mecanicas.md`. Mapas, eventos e efeitos foram criados pelo autor do
Recanto; os arquivos visuais são trazidos para `game/volleyball/venues/`.

## Modo (Normal | Caos)

O Modo Caos **não é um cenário**: é uma escolha da partida, **"Modo: Normal | Caos"**,
ao lado de Equipes e Pontos, que vale em **qualquer um dos quatro cenários** (como no
futebol e no golfe). Decisão do autor (2026-12-07).

- Configuração: `recanto_volleyball.chaos: bool` (padrão `false`; só um `true` de verdade
  liga, `venue_table.gd chaos()`). A LAN leva a escolha junto com o resto das
  configurações da sala, e a Olimpíada tem a mesma escolha ("Modo") no painel do vôlei.
- O título mostra o cenário com "· Caos" (apresentação, placar de sets e sala da LAN).
- Energia, poderes e eventos abaixo são os mesmos em todos os cenários. Na Praia, o vento
  da praia e o evento de vento se somam.
- Antes era o cenário "Modo Caos" (cópia do Terraço Neon, índice 0). Ao sair, os índices
  dos cenários caíram uma posição (Terraço 0, Jardim 1, Terminal 2, Praia 3).

## Cenários

| Cenário | Visual | Ambiente | Jogo |
|---|---|---|---|
| Terraço Neon | deck escuro 29×39, muretas com neon ciano (laterais) e magenta (fundos), 4 luzes azul/rosa, 52 prédios com janelas acesas e balizas vermelhas | sempre **noite** por padrão: céu noturno, sol 0,3, neblina (0,1; 0,14; 0,27) de 30 a 95, piso (0,22; 0,22; 0,35), linhas (0,58; 0,96; 1,0) | bola fora cai do prédio |
| Jardim Murado | gramado, muros bege 1,8 m, 22 árvores, 2300 folhas de grama fora da quadra | dia, sol 1,2, neblina (0,6; 0,75; 0,9) de 30 a 95, piso (0,41; 0,57; 0,31), linhas (0,98; 0,84; 0,16) | — |
| Terminal Neon | asfalto, plataformas com cobertura e bancos, 8 ônibus, placas "PLATAFORMA 01–04" e "TERMINAL NEON", 4 luzes | fundo (0,085; 0,13; 0,24) sem céu, brilho ligado, neblina (0,13; 0,20; 0,31) de 25 a 78, sol 0,62, piso (0,15; 0,31; 0,43), linhas (0,84; 0,95; 1,0) | — |
| Praia do Pôr do Sol | ilha de areia elíptica 13,8×22 no mar, 4 coqueiros, 2 guarda-sóis | céu de pôr do sol, sol 0,95, neblina (0,84; 0,59; 0,51) de 48 a 130, tom (1,06; 0,97; 0,88), piso (0,89; 0,71; 0,49), linhas (0,14; 0,29; 0,42) | vento: bola tocada ganha vx += 0,9 + 0,48·sin(0,34·z) por s; atletas mais lentos (perto da lateral acel. ×0,93, vel. ×0,98; resto acel. ×0,83, vel. ×0,94); bola fora rola até a borda e afunda com respingo |

Todos têm a cúpula de borda (24 × 14 × 32) e colisão em anel.

## Energia (só Modo Caos, rally em jogo, depois do saque)
- Toque limpo do último a tocar (sem erro, não causado por poder): recepção vinda do outro lado **+0,07**; levantamento **+0,045**; ataque/largada fica "pendente" e vale **+0,10** se o adversário tocar depois ou o time ganhar o ponto sem falta.
- **Bônus de virada:** ×(1 + min(desvantagem × 0,06; 0,60)). Teto 1,0. Usar um poder zera.
- **Indicador** (match_view._show_special, cores de recanto_theme): o seu é um medidor fixo no HUD, acima da barra de fôlego, "ESPECIAL NN%" em LAVENDER e "ESPECIAL · PRONTO Z / X" em YELLOW quando cheio. Sobre os outros atletas, só "PRONTO" (YELLOW, fonte DISPLAY), e só com a bola em jogo (lançada ou viva). Nada de porcentagem flutuando: some no replay, entre os pontos e no início da partida; no replay o fôlego também some.

## Poderes (Z = 1, X = 2; só na borda de apertar)
Exigem rally em jogo, energia ≥ 1, atleta livre e bola não congelada (exceto contra).

### Superataque (Z)
- No ar (y > 0,08) com a bola a até 2,0 do peito + 0,45. Pedido feito no chão espera até **220 ms** pelo pulo.
- A bola congela do lado de quem atacou; alvo no lado adversário: x = mira limitada à largura − 0,55; profundidade 0,9 a meia_profundidade − 0,55 (padrão 0,66 · meia_profundidade).
- **Voo 1,25 s:** horizontal linear; altura sobe em seno até max(início; rede + 1,75) em t = 0,68 e cai com expoente 1,35; rastro em anel (0,52, #ffaf52, 0,2 s) a cada 0,11 de t. Marcadores no alvo: anéis 1,35 (#ff8c55) e 1,04 (#fff3ad).
- **Defesa no alvo:** nos últimos 0,22 s, humano a até 0,52 na horizontal e 0,65 na vertical **segurando Shift** recebe: cancela o voo, "DEFESA NO ALVO", anel 1,0 #57e7ff.
- **Impacto:** a bola some até o próximo saque; trincas 6,2 × 6,2 (seguram 0,48 s, somem em 0,82 s); 24 estilhaços em 4 cores voando 1,25–2,75 por 0,68 s; anéis 3,6 (#ff9b40) e 2,65 (#fff1ca); explosão; tremor 0,95; som forte em tom 0,61. Ponto do lado que atacou.
- **Preparação (caos.preparo 0,2 s):** ao apertar, a bola e o atacante ficam suspensos no ar enquanto o braço arma atrás da cabeça e o tronco arqueia; então o golpe e o voo acima (tremor 0,35 e som forte no golpe).
- Ao lançar: texto "SUPERATAQUE" (CORAL) e anéis.

### Superdefesa (X)
- Bloqueada se o avião leva a bola, ou se o próprio time já tocou e (esse atleta tocou por último ou já são 3 toques).
- Com companheiro disponível (time com < 2 toques, bola do lado, manchete não passaria): levantamento forçado de potência 0,38 para o companheiro mais perto da rede. Senão: manchete de potência 0,22 por cima da rede, a 0,56 · meia_profundidade do outro lado (bola junto da rede e baixa sobe primeiro).
- Ignora trava de ataque, escorregões, efeito flutuante e o erro do Gilvam; sempre passa a rede.
- **Contra:** apertar X durante um superataque inimigo: o atleta arranca até um ponto do voo e, quando a bola chega, a manchete cancela o voo.
- **Arrancada (superdefesa e contra, caos.arrancada):** o atleta corre a 14 m/s até o ponto mais cedo do caminho da bola que alcança (mãos 0,55 à frente; até 0,6 s na superdefesa, até o fim do voo no contra; bola entre 0,3 e 2,55 de altura; acima de 1,45 o pulo leva até 0,4 s); mergulha se a bola estiver abaixo de 0,8 (o mergulho começa 0,22 s antes), salta se acima de 1,45, e toca quando a bola chega. Até 0,08 s de atraso ainda vale. Sem ponto alcançável o poder não sai, a energia fica e aparece "fora de alcance". Durante a arrancada ninguém mais toca a bola; se ela for tocada ou a jogada acabar, a arrancada cancela. Bola acima de 1,25 do pé: o toque é desenhado com as mãos no alto.
- Texto "SUPERDEFESA" (LAVENDER), anéis e linhas de velocidade.

### Bots
- Z: no ar, bola ≥ 2 m do próprio lado e a até 2,1 do peito. X: adversário tocou por último, bola caindo do próprio lado abaixo de 1,35, e só se a arrancada alcança a bola.

## Eventos (anfitrião, rally em jogo)
- Espera inicial 3 s; só corre quando não há avião/buraco/gelo ativo e ninguém fora ou preso. Depois, 2–4 s aleatórios.
- Baralho embaralhado dos 8: **avião, buraco, gelo, onda, chuva, vento, tornado, espinhos** (reembaralha ao esvaziar). Lado aleatório ±1; centro x = aleatório(−0,35; 0,35) · meia_largura, z = lado · 0,52 · meia_profundidade. Cada atleta/bola é atingido no máximo uma vez por evento.
- **Avião:** atravessa x de −25 a +25 a y = 2,6 em 3,2 s (escala 1,18; fuselagem 5,8; asas 8,2; logo nas laterais). Pega a bola a até 2,7 em x e 0,65 em y quando |z| < 1,1 (ou |z| < 4,8 a até 0,95 em x); leva a bola 0,67 acima; solta com vel. (0; −2; 0).
- **Buraco:** raio 1,65; aviso laranja 1,1 s, depois 4,4 s aberto; atleta no chão dentro fica **fora por 3 s** ("Fora por 3 s"), afunda a 10 m/s até −2,5 e volta no fundo da quadra.
- **Gelo:** disco 2,35 por 5 s; aceleração ×0,32.
- **Onda:** 3 cristas atravessam z de −(meia_profundidade + 3) a + em 4 s; acerta (y −0,5 a 1,9, a 0,85 da frente): atletas derrubados (0; 2,1; ±8) por 0,75 s; bola vel. (0; 3,9; ±8).
- **Clima 6 s:** **chuva** (120 gotas a 14 m/s, raio 0,14 s a cada 1,9 s; só visual); **vento** (16 rajadas; bola vx += direção × 5,5/s); **tornado** (27 blocos em espiral girando 8 rad/s, atravessa a quadra em 6 s com ±1,25 em x; atletas a 2,2 derrubados (4; 4; dir × 6) por 0,65 s; bola a 2,6 do centro ganha (5; 10; dir × 7)/s); **espinhos** (32 cones por borda, 0,6 fora da quadra; atleta no chão na faixa de 1,1 fica **preso 3 s**).

## Animação dos eventos e poderes
Áreas, tempos e efeitos nos atletas e na bola são os acima; o desenho é de verdade (venues/chaos_hazards.gd, chaos_weather.gd, chaos_fx_kit.gd e os shaders chaos_*.gdshader):
- **Onda:** parede de água que se quebra (crista com espuma, lábio curvado, face côncava), ondulando, com respingos na crista e espuma deixada no deck atrás.
- **Chuva:** gotas em riscos caindo, respingos no chão, deck molhado escurecido com anéis onde as gotas caem, céu escurecendo e raios ramificados sobre a cidade com clarão.
- **Espinhos:** espinhos de aço com ponta coral brotam do deck em sequência ao longo de cada borda (0,16 s cada, com leve passada), soltam poeira, deixam o encaixe escuro no chão e afundam no fim (0,45 s).
- **Buraco:** o aviso é o chão trincando do centro para fora com brilho nas pontas e borda pulsando (1,1 s); ao abrir, placas do deck caem girando no poço, sobe poeira, a borda fica quebrada e o fundo escuro; fecha nos últimos 0,4 s. O atleta que cai some no poço com os braços para cima e volta pela linha de fundo caindo de 0,6 m.
- **Gelo:** congela do centro para fora (0,4 s), brilhante com trincas e geada na borda, cristais em volta e névoa baixa; derrete nos últimos 0,8 s. Quem está nele abre os braços e balança.
- **Vento:** riscos de rajada, folhas rodopiando e poeira leve no sentido do vento; os atletas no chão inclinam contra ele (0,13 rad).
- **Tornado:** funil de nuvem em duas camadas girando, mais rápido embaixo, com detritos orbitando e poeira na base; joga o atleta girando no ar (16 rad/s) e deitado.
- **Avião:** jato com fuselagem, bico, janelas, motores e cauda coral, balançando as asas e deixando rastro de condensação.
- **Superataque:** braço armado atrás da cabeça com o cotovelo alto, tronco arqueado (−0,24 rad); chicotada até a bola no fim da preparação; o braço segue cruzando até o quadril oposto e o tronco fecha para a frente (0,32 rad) em 0,32 s; o outro braço aponta a bola e depois desce à cintura.
- **Superdefesa, contra-ataque e defesa no alvo:** o atleta chega à bola (arrancada) e as mãos encostam nela; a superdefesa usa o levantamento quando há companheiro, senão a manchete.

Conferência: tools/captura_volei_eventos.gd (cada evento, câmera da transmissão e de perto) e tools/captura_volei_especiais.gd (especiais quadro a quadro e distância mãos-bola no toque).
