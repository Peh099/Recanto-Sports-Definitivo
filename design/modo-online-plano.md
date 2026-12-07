# Plano de evolução do modo online

## Auditoria inicial

O projeto já tem duas bases de rede diferentes:

- `game/net/net.gd` e `game/net/quick_play.gd` implementam o multiplayer online legado: lobbies Steam, convites, busca de salas, código de sala, termos online e transporte `SteamMultiplayerPeer` quando a extensão está disponível.
- As sessões das seis modalidades são sistemas separados. Basquete usa `basketball_session.gd`; tênis, vôlei, futebol, golfe e sinuca criam suas próprias instâncias de `SceneMultiplayer` e usam `ENetMultiplayerPeer` para LAN/IP. A Olimpíada também tem sua sala LAN em `olimpiada_lan.gd`.
- O menu `sports_launcher.gd` apresenta “Partida local”, “Hospedar LAN” e “Entrar na LAN”. A busca de salas Steam existente serve ao fluxo legado de `game/main`, não às cenas de partida das seis modalidades.

Conclusão: já existem lobby, convites e transporte online no projeto, mas eles ainda não formam um serviço compartilhado pelas seis sessões esportivas. Exibir salas Steam sem adaptar a conexão de cada sessão criaria uma lista que não consegue iniciar a partida corretamente.

## Arquitetura proposta

Manter a descoberta de salas separada da simulação. O lobby Steam anuncia modalidade, versão de protocolo, modo, mapa, vagas, visibilidade e estado da sala. Ao entrar, o cliente se conecta ao anfitrião pelo transporte Steam; durante a partida, a sessão da modalidade mantém autoridade do anfitrião sobre regras, placar e estado físico. LAN continua usando ENet e não depende do Steam.

Criar uma camada compartilhada de sessão que forneça transporte, identidade, ciclo de vida da sala e eventos de conexão. Cada modalidade conserva seu protocolo de entrada, simulação e apresentação, mas não precisa reinventar criação/entrada da sala, desconexão e estado de prontidão.

## Sequência incremental

1. **Piloto de tênis:** adaptar a sessão existente para aceitar transporte Steam além de ENet, reutilizando a sala de espera atual. Validar host, convite/entrada e início da partida; manter LAN funcionando.
2. **Navegador de salas:** oferecer “Jogar rápido”, “Encontrar salas”, “Criar sala” e convite/código. Filtrar por esporte, modo, vagas e compatibilidade de protocolo.
3. **Acomodar os outros esportes:** integrar vôlei, futebol, golfe, sinuca e basquete ao contrato comum, testando cada modalidade antes de expor a opção online no menu.
4. **Olimpíada e robustez:** suportar salas multiesporte, saída/reconexão, anfitrião encerrando a sala, latência, perda de pacotes, incompatibilidade de versão e limites de moderação.

## Fluxos de menu desejados

- Na entrada do jogo: escolher **Online**, **Rede local** ou **Local**.
- No online: **Jogar rápido**, **Encontrar salas**, **Criar sala** e **Entrar por convite/código**.
- Na criação: selecionar esporte, modo, mapa/regras, limite de jogadores e sala pública/privada.
- Na espera: exibir participantes e vagas, lado/time, estado pronto, convite/código, início pelo anfitrião e saída da sala.
- Na busca: filtrar por modalidade e mostrar latência, ocupação, modo e estado; permitir atualizar, entrar ou voltar à fila.

## Critérios do piloto

- Um anfitrião e um convidado em duas instalações Steam distintas conseguem criar/encontrar/entrar na sala de tênis e começar uma partida.
- O anfitrião encerra a sessão corretamente; falha de conexão e incompatibilidade de versão têm mensagens legíveis.
- A sala LAN por IP continua funcionando sem Steam.
- O menu não mostra funcionalidades online de uma modalidade antes de o fluxo dessa modalidade passar pela validação em duas máquinas.

## Dependências e riscos

- O transporte Steam depende da extensão nativa `SteamMultiplayerPeer` e de inicialização válida do Steam. O projeto deve manter LAN e local como caminhos disponíveis quando a extensão ou Steam não estiverem ativos.
- A validação completa do piloto exige duas contas/dispositivos Steam; testes locais/headless podem validar estados e regressões, mas não comprovam conectividade pública, NAT ou relay.
- O transporte atual é baseado em anfitrião. Migração de anfitrião não deve ser presumida; a primeira versão deve comunicar quando a sala termina por saída do anfitrião.
- A validação de regras e resultados deve permanecer no anfitrião; dados anunciados pelo lobby são metadados, nunca autoridade de gameplay.
