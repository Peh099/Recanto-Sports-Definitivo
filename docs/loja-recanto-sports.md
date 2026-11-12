# Curadoria da loja — Recanto Sports

A vitrine foi separada em **Sports Gear** (18 itens de tênis, basquete, treino, torcida e celebrações) e **Arcade Finds** (7 itens com referências genéricas a aventuras e jogos retrô). A interface utiliza os componentes UiStyle existentes e as cores coral, menta, amarelo e lavanda.

**Jump Cap:** boné vermelho original feito com malhas primitivas do Godot, aba curva e distintivo esportivo amarelo/menta. Não usa nomes, letras, símbolos ou personagens de franquias.

IDs de compra, saldo e salvamento continuam em `AccessoryItem`, `Progression` e `ProfileStore`. O nome de vitrine, coleção e tag ficam em `game/shop/shop_catalog.gd`. Não remova recursos antigos: eles podem estar equipados nos perfis existentes.

Os acessórios selecionados usam modelos `.glb` em `game/character/accessories/shop_models/`, copiados dos modelos presentes no repositório, para substituir referências antigas a `.blend` ausentes.

## Validação estática

Use `python tools/check_shop_catalog.py` na raiz do repositório para verificar IDs, preços, categorias e referências a modelos de todos os itens listados. Isso não substitui os testes visuais dentro do Godot.

## Verificação manual antes do merge
1. Godot 4.7.2: abrir Loja e testar abas Head, Face, Extras, Titles.
2. Testar filtros All Gear / Sports Gear / Arcade Finds e busca por nomes/tags.
3. Visualizar o Jump Cap na prévia 3D; testar zoom e giro.
4. Comprar um acessório com moedas, verificar saldo, propriedade e persistência ao reabrir.
5. Verificar tela compacta, modo de loja via vestiário, compra de título e efeito.

A execução no editor Godot não está disponível neste ambiente; esses testes precisam ser rodados no projeto.
