# Recanto Sports

Repositório: [Recanto-Sports-Definitivo](https://github.com/Peh099/Recanto-Sports-Definitivo).

Jogo esportivo cartunesco com seis jogos: basquete, tênis, vôlei, futebol, sinuca e golfe. Este repositório contém o projeto independente para **Godot 4.7.2**.

## Como testar

1. Abra `project.godot` no editor do Godot.
2. Pressione **F5** e selecione **Entrar no jogo** para abrir o menu principal.
3. Use **Jogar** para escolher um esporte. No topo do menu principal, **Perfil** abre a personalização e a prévia de animações, e **Inventário** e **Loja** abrem suas respectivas telas. Use **Voltar** ou **Esc** para retornar.

O projeto mantém o diretório de dados existente para carregar perfis, compras e personalizações.

## Identidade visual

Abra o [guia visual](docs/identidade-visual/index.html) localmente no navegador. Ele reúne a paleta, a tipografia, os cards, os padrões de quadra e as duas ilustrações de abertura. Os [tokens](docs/identidade-visual/tokens.json) registram os valores para reutilização. As fontes e suas licenças OFL estão em [game/ui/recanto](game/ui/recanto/).

## Manutenção

- Para reconstruir a biblioteca com os 54 clipes originais, execute `godot --headless --path . --script tools/bake_athlete_motion.gd -- "CAMINHO/player_char.glb"` com o GLB do projeto original.
- Se precisar restaurar modelos de cenário em uma cópia nova, use o PCK da V19.7 com `python tools/restore_model_imports.py "CAMINHO/Recanto-Sports.pck"` antes de importar o projeto. O cache do Godot é local.

Consulte o [histórico de versões](CHANGELOG.md) para ver as mudanças e os testes.
