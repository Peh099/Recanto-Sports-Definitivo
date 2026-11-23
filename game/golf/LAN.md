No menu, abra **Golfe → Hospedar LAN**. Escolha 3 ou 9 buracos e quantos
adversários (1 a 3), com os amigos bots de cada vaga, e clique em **Criar sala**.
Nos outros computadores, use **Golfe → Entrar na LAN** com o IP do anfitrião na
rede local ou VPN.

Cada jogador escolhe uma vaga de golfista e marca **Pronto**; o anfitrião inicia
a rodada. As vagas sem gente ficam com os amigos bots escolhidos (ou sorteados).
Um bot assume a bola de quem sair. O anfitrião pode iniciar outra rodada na tela
de resultado.

Cada um joga a própria bola na sua vez, com as mesmas teclas e o controle
(mirar, trocar de taco, tacada em 3 toques, efeito). "Ver o campo" é só da sua
tela. A pausa não para a rodada na rede.

A porta é **UDP 7830**. Todos precisam da mesma versão do jogo.
O anfitrião calcula a rodada (game/golf/golfe.gd) e envia o estado cerca de
20 vezes por segundo (game/golf/estado_lan_golfe.gd); os convidados enviam o
analógico e os toques. Sons e mensagens chegam como eventos.

Verificação automatizada: dois processos do Godot com
`--headless --path . -s res://tools/verificar_golfe_lan.gd -- --papel=anfitriao`
e `-- --papel=convidado`.
