No menu, abra **Futebol → Hospedar LAN**. Escolha equipes, fim da partida e bots e
clique em **Criar sala**. Nos outros computadores, use **Futebol → Entrar na LAN**
com o IP do anfitrião na rede local ou VPN.

Cada jogador escolhe uma vaga na linha (Casa ou Visitante) e marca **Pronto**; o
anfitrião inicia a partida. Goleiros e vagas livres ficam com bots (Luis, Hian,
Anderson, Edinho, Gilvam, Marcos, Samuel e Pedro). Um bot assume quando um
convidado sai. O anfitrião pode iniciar outra partida na tela de resultado.

Cada pessoa controla um atleta por vez: o passe e o Q só passam o controle para
colegas que não estão com outra pessoa. A pausa não para o jogo na rede.

A porta é **UDP 7829**. Todos precisam da mesma versão do jogo.
O anfitrião calcula a partida (game/soccer/soccer.gd) e envia o estado cerca de
30 vezes por segundo (game/soccer/estado_lan_futebol.gd); convidados enviam os
botões. Sons, mensagens e gols chegam como eventos.

Verificação automatizada: dois processos do Godot com
`--headless --path . -s res://tools/verificar_futebol_lan.gd -- --papel=anfitriao`
e `-- --papel=convidado`.
