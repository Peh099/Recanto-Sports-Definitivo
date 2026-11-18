No menu, abra **Vôlei → Hospedar LAN**. Escolha quadra, formato e bots e clique em
**Criar sala**. Nos outros computadores, use **Vôlei → Entrar na LAN** com o IP
do anfitrião na rede local ou VPN.

Cada jogador escolhe uma vaga e marca **Pronto**; o anfitrião inicia a partida.
As vagas restantes ficam com bots. Um bot assume quando um convidado sai.
O anfitrião pode iniciar outra partida na tela de resultado. Se ele sair,
os convidados recebem um aviso e podem voltar ao menu.

A porta é **UDP 7828**. Todos precisam da mesma versão do jogo.
O anfitrião calcula física, contatos, poderes, pontuação e rotação; convidados
enviam comandos. Replays, efeitos e placar acompanham o estado do anfitrião.

Verificação automatizada: execute dois processos do Godot com
`--headless --path . res://tools/verificar_volei_lan.tscn --`, usando
`--volei-role=host` em um e `--volei-role=client` no outro.
Use `--volei-map=0 --volei-size=3` nos dois para testar Caos em 3 × 3,
ou `--volei-rematch` nos dois para testar resultado e reinício.
Os testes unitários de comandos estão em `tests/unit/volei/volei_lan_test.gd`.
