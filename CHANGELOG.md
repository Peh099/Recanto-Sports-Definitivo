# Histórico de versões

## 0.2.1

- Corrige a ordem das camadas que bloqueava cliques após entrar no jogo.
- Centraliza as opções em texto: Jogar, Configurações de sistema, Configurações de controle e Sair.
- Mantém Inventário, Loja e Perfil nas caixas do topo. Cada opção abre sua própria tela. A escolha de esporte aparece só após **Jogar**.
- Carrega o Atleta V2 pelo recurso importado do Godot, inclusive no executável Windows.
- Versão Windows x86-64. Extraia o pacote inteiro antes de abrir `Recanto-Sports.exe`.


## 0.2.0

- Menu principal com Inventário, Loja e Perfil no topo e Jogar, Sistema e Controles na lateral. O seletor de esportes abre pelo botão **Jogar**.
- Ajustes de áudio e vídeo em Sistema, com sensibilidade do mouse do basquete e opções de controle do tênis na seção Controles.
- Passada do Atleta V2 revisada no estúdio e integrada aos dois esportes. Ombros articulados, braços mais próximos da anatomia humana, mangas cobrindo as articulações e joelhos com folga em relação ao short.
- HUD de partida com a identidade Recanto Sports. No basquete, medidores circulares de estamina e carga no canto inferior direito. No tênis, barras de saque e força, energia, estado da raquete e mira do golpe especial.
- Capturas do [menu Jogar](docs/menus/jogar.png) e das [configurações do sistema](docs/menus/sistema.png).

Validação local no Godot 4.7.2. Foram conferidos os caminhos do menu e a aplicação do visual do atleta e dos indicadores em partidas locais.

## 0.1.0

Primeira versão numerada do projeto independente Recanto Sports para Godot 4.7.2.

- Nova marca, abertura ilustrada e seletor de esportes. O tema também foi aplicado à configuração das partidas, à personalização, às pausas, aos placares e aos painéis LAN.
- Quadra Urbana, Selva e Órbita do basquete e Quadra Recanto do tênis atualizadas com materiais foscos, paleta por ambiente e novas prévias de mapa.
- Atleta Base v2 com novas proporções e 54 clipes retargetados do modelo original. As animações podem ser vistas em **Personalizar atleta → Animação**. A passada procedural do basquete foi adaptada, e os braços articulados acompanham dribles, arremessos, saques e batidas.
- Perfis, inventário, loja e saldo continuam no diretório de dados existente.
- A documentação inclui o guia visual, os tokens de interface, os prompts das duas ilustrações e as licenças OFL das fontes.

Validação local no Godot com renderização das quatro quadras em Compatibility, navegação pelos menus e checagem das articulações e da empunhadura da raquete. A verificação da LAN cobriu a abertura e a configuração das salas. Para rodar a versão, abra o projeto no editor e pressione **F5**.
