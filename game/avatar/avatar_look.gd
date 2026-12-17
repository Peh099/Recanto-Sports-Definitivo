extends RefCounted

const EXPERIMENTAL_MODEL := "res://game/avatar/atleta_experimental.glb"
## The bald, blank-faced base athlete with separate jersey, shorts, shoes and
## sculpted afro (tools/blender/rig_atleta_corpo.py, tools/normalize_atleta_chibi.gd).
## The face is drawn by spatial_athlete_face.gdshader; no primitive layers on top.
## Turn off with the project setting recanto/avatar/corpo to get the old model back.
const BODY_MODEL := "res://game/avatar/atleta_corpo.scn"
const MODEL := "res://game/avatar/atleta_base.glb"
const ARM_LENGTHEN := preload("res://game/avatar/arm_lengthen.gd")
const BUILD := preload("res://game/avatar/athlete_build.gd")
const WARDROBE_LAYERS := preload("res://game/avatar/wardrobe_layers.gd")
const BODY_GUARD := preload("res://game/avatar/body_guard.gd")
const HEAD_FIT := preload("res://game/avatar/head_item_fit.gd")
const EXPRESSION := preload("res://game/avatar/athlete_expression.gd")
const NO_SHADOW_PARTS := ["socks_low", "socks_high", "socks_knee", "earrings", "earrings_hoop",
	"glasses_round", "glasses_square", "glasses_sport", "glasses_aviator", "glasses_cyber",
	"watch", "watch_round", "wristbands", "gloves", "glove_golf", "glove_sinuca",
	"chain", "whistle", "armband_captain", "sleeve_arm", "leg_sleeve", "shin_guards", "kneepads"]
const SAVE := "user://atleta_inventario.cfg"
const START_CREDITS := 500
const EYE_STYLES := ["Clássico", "Redondo", "Amendoado", "Estreito", "Sonolento", "Arregalado", "Feliz", "Determinado", "Brilhante", "Cílios longos"]
const MOUTH_STYLES := ["Sorriso clássico", "Neutra", "Cara fechada", "Brava", "Sorriso de lado", "Surpresa", "Sorriso discreto", "Sorriso com dentes", "Gargalhada", "Língua de fora", "Gatinho", "Assobio", "Sério de lado"]
const BROW_STYLES := ["Natural", "Grossa e reta", "Fina e arqueada", "Preocupada", "Brava", "Curta"]
const BEARD_STYLES := ["Sem barba", "Barba por fazer", "Bigode", "Cavanhaque", "Bigode e cavanhaque", "Barba rente", "Barba cheia", "Costeletas", "Barba longa"]
const BEARD_MESHES := ["", "por_fazer", "bigode", "cavanhaque", "bigode_cavanhaque", "rente", "cheia", "costeletas", "longa"]
const HAIR_STYLES := ["Volumoso clássico","Curto clássico","Raspado","Afro arredondado","Afro alto","Moicano","Topete lateral","Franja reta","Chanel","Coque alto","Rabo de cavalo","Tranças duplas","Tranças rentes","Cachos curtos","Cachos compridos","Penteado espetado","Coque duplo","Franja diagonal","Undercut","Dreads curtos"]
const SPORTS_UNIFORMS := {
	"uniform_basket_street": {"name": "Basquete · Rua", "slot": "roupa", "price": 105, "base": Color("#252a3d"), "accent": Color("#ff913c"), "shorts": Color("#1d2132"), "pattern": 1, "sport": "basquete", "desc": "Regata urbana grafite com acabamento laranja e calção escuro."},
	"uniform_basket_sunset": {"name": "Basquete · Pôr do sol", "slot": "roupa", "price": 110, "base": Color("#79304f"), "accent": Color("#ffbf58"), "jersey_pattern": 2, "stripe": Color("#f58d46"), "shorts": Color("#542139"), "pattern": 2, "sport": "basquete", "desc": "Regata pôr do sol em vinho e dourado com faixas no peito."},
	"uniform_basket_neon": {"name": "Basquete · Quadra neon", "slot": "roupa", "price": 135, "base": Color("#181b26"), "accent": Color("#00e5a8"), "jersey_pattern": 1, "stripe": Color("#00e5a8"), "shorts": Color("#141720"), "pattern": 1, "sport": "basquete", "desc": "Regata preta moderna com listras verde-neon e acabamento técnico."},
	"uniform_tennis_club": {"name": "Tênis · Clube clássico", "slot": "roupa", "price": 105, "base": Color("#f3efe2"), "accent": Color("#268660"), "shorts": Color("#268660"), "pattern": 3, "sport": "tenis", "top": "top_polo", "desc": "Polo clássica creme de clube com gola verde-esmeralda e bermuda combinando."},
	"uniform_tennis_court": {"name": "Tênis · Quadra azul", "slot": "roupa", "price": 110, "base": Color("#2362a4"), "accent": Color("#b5e9d8"), "jersey_pattern": 2, "stripe": Color("#b5e9d8"), "shorts": Color("#173d6b"), "pattern": 4, "sport": "tenis", "top": "top_polo", "desc": "Polo azul-quadra com faixas menta e bermuda marinho."},
	"uniform_tennis_slam": {"name": "Tênis · Grand Slam", "slot": "roupa", "price": 145, "base": Color("#f5f5f2"), "accent": Color("#1d3c78"), "jersey_pattern": 2, "stripe": Color("#d94538"), "shorts": Color("#1d3c78"), "pattern": 4, "sport": "tenis", "top": "top_polo", "desc": "Polo branca de torneio com faixa vermelha e bermuda azul-marinho."},
	"uniform_volley_beach": {"name": "Vôlei · Praia", "slot": "roupa", "price": 105, "base": Color("#f08a4b"), "accent": Color("#2f3f6e"), "shorts": Color("#233056"), "pattern": 2, "sport": "volei", "desc": "Regata solar laranja-praia com detalhes marinho e bermuda escura."},
	"uniform_volley_night": {"name": "Vôlei · Ginásio neon", "slot": "roupa", "price": 110, "base": Color("#443f77"), "accent": Color("#78edfa"), "jersey_pattern": 1, "stripe": Color("#78edfa"), "shorts": Color("#272447"), "pattern": 1, "sport": "volei", "top": "top_tshirt", "desc": "Camisa roxa noturna com listras ciano neon e calção escuro."},
	"uniform_volley_ouro": {"name": "Vôlei · Seleção ouro", "slot": "roupa", "price": 140, "base": Color("#f4c425"), "accent": Color("#1b6f47"), "jersey_pattern": 2, "stripe": Color("#1d4f9c"), "shorts": Color("#1d4f9c"), "pattern": 3, "sport": "volei", "top": "top_tshirt", "desc": "Camisa amarela com faixa azul e detalhes verdes de quadra."},
	# Futebol kits: a jersey pattern of the cloth shader (1 stripes, 2 hoops,
	# game/avatar/chibi/spatial_chibi_cloth.gdshader), its color, and shorts of
	# their own color. Generic names, no club's colors and crest together.
	"uniform_fut_preto_branco": {"name": "Futebol · Listrado preto e branco", "slot": "roupa", "price": 130, "base": Color("#16171b"), "accent": Color("#f4f4f0"), "jersey_pattern": 1, "stripe": Color("#f4f4f0"), "shorts": Color("#16171b"), "pattern": 1, "sport": "futebol", "top": "top_tshirt", "desc": "Camisa de listras verticais pretas e brancas, calção preto."},
	"uniform_fut_rubro_negro": {"name": "Futebol · Listrado rubro-negro", "slot": "roupa", "price": 130, "base": Color("#c8202b"), "accent": Color("#16171b"), "jersey_pattern": 1, "stripe": Color("#16171b"), "shorts": Color("#f4f4f0"), "pattern": 1, "sport": "futebol", "top": "top_tshirt", "desc": "Listras vermelhas e pretas, calção branco."},
	"uniform_fut_faixa_azul": {"name": "Futebol · Faixas azuis", "slot": "roupa", "price": 120, "base": Color("#f4f4f0"), "accent": Color("#1f4fa0"), "jersey_pattern": 2, "stripe": Color("#1f4fa0"), "shorts": Color("#1f4fa0"), "pattern": 4, "sport": "futebol", "top": "top_tshirt", "desc": "Camisa branca com faixas horizontais azuis, calção azul."},
	"uniform_fut_canarinho": {"name": "Futebol · Canarinho", "slot": "roupa", "price": 115, "base": Color("#f7d21e"), "accent": Color("#1d8a4a"), "shorts": Color("#1f4fa0"), "pattern": 3, "sport": "futebol", "top": "top_tshirt", "desc": "Amarela com gola e punhos verdes, calção azul."},
	"uniform_fut_grena": {"name": "Futebol · Tricolor grená", "slot": "roupa", "price": 140, "base": Color("#7a1730"), "accent": Color("#f4f4f0"), "jersey_pattern": 1, "stripe": Color("#2a6d3f"), "shorts": Color("#f4f4f0"), "pattern": 1, "sport": "futebol", "top": "top_tshirt", "desc": "Listras grená e verde com acabamento branco, calção branco."},
	# Golfe kits: a polo (game/avatar: top_polo) and shorts of their own
	# color; stripes or hoops as the futebol kits.
	"uniform_golfe_verde_clube": {"name": "Golfe · Verde do clube", "slot": "roupa", "price": 120, "base": Color("#2f7a4b"), "accent": Color("#f4f1e6"), "shorts": Color("#f4f1e6"), "pattern": 3, "sport": "golfe", "top": "top_polo", "desc": "Polo verde-garrafa com gola e punhos creme, bermuda creme."},
	"uniform_golfe_ceu_listrado": {"name": "Golfe · Céu listrado", "slot": "roupa", "price": 130, "base": Color("#f4f6f8"), "accent": Color("#7fb6e0"), "jersey_pattern": 2, "stripe": Color("#7fb6e0"), "shorts": Color("#1f2a44"), "pattern": 4, "sport": "golfe", "top": "top_polo", "desc": "Polo branca com faixas azul-céu, bermuda marinho."},
	"uniform_golfe_rosa_caqui": {"name": "Golfe · Rosa e cáqui", "slot": "roupa", "price": 125, "base": Color("#f2a7b8"), "accent": Color("#f4f1e6"), "shorts": Color("#c9b48a"), "pattern": 2, "sport": "golfe", "top": "top_polo", "desc": "Polo rosa-claro, bermuda cáqui de domingo no campo."},
	"uniform_golfe_marinho": {"name": "Golfe · Marinho clássico", "slot": "roupa", "price": 135, "base": Color("#1f2a44"), "accent": Color("#f4f1e6"), "jersey_pattern": 1, "stripe": Color("#2c3b5e"), "shorts": Color("#c9b48a"), "pattern": 1, "sport": "golfe", "top": "top_polo", "desc": "Polo marinho de listras finas em tom sobre tom, bermuda cáqui."},
	"uniform_golfe_por_do_sol": {"name": "Golfe · Pôr do sol", "slot": "roupa", "price": 140, "base": Color("#f08a3c"), "accent": Color("#fff3da"), "jersey_pattern": 2, "stripe": Color("#f6c453"), "shorts": Color("#f4f1e6"), "pattern": 2, "sport": "golfe", "top": "top_polo", "desc": "Faixas laranja e amarelas como o fim de tarde na Orla, bermuda creme."},
	"uniform_fut_goleiro_neon": {"name": "Futebol · Goleiro neon", "slot": "roupa", "price": 110, "base": Color("#b6f23a"), "accent": Color("#16171b"), "shorts": Color("#16171b"), "pattern": 2, "sport": "futebol", "top": "top_tshirt", "desc": "Verde-limão de goleiro, para ser visto na área. Calção preto."},
}

## Shop catalog. Every item: display name, slot, price, the mesh part of the
## base body it shows ("Item__<part>" in atleta_corpo.scn; "" = color kit),
## colors for the part's materials Item_A / Item_B / Item_C, and a line of
## description. Ids of earlier versions are kept, so saved purchases stay valid.
## Parts are built by tools/blender/itens_atleta.py.
const LEGACY_CATALOG := {
	"sueter_natal_pinheiros": {"name": "Suéter de Natal · Pinheiros", "slot": "camisa", "price": 145, "part": "top_natal_sueter", "collection": "natal", "colors": [Color("#235743"), Color("#b8323e"), Color("#f5ecda")], "desc": "Malha verde com faixas de pinheiros, neve e punhos vermelhos."},
	"camiseta_natal_papai": {"name": "Camiseta · Papai Noel", "slot": "camisa", "price": 100, "part": "top_natal_papai", "collection": "natal", "colors": [Color("#1e5541"), Color("#fff1dc"), Color("#c92e3d")], "desc": "Camiseta verde com uma estampa original de Papai Noel."},
	"camiseta_natal_pinheiro": {"name": "Camiseta · Pinheiro de Natal", "slot": "camisa", "price": 100, "part": "top_natal_pinheiro", "collection": "natal", "colors": [Color("#8b3140"), Color("#ffd983"), Color("#61a979")], "desc": "Camiseta vinho com árvore e estrela dourada."},
	"bermuda_natal_vinho": {"name": "Bermuda de Natal vinho", "slot": "calça", "price": 90, "part": "shorts_sinuca", "collection": "natal", "colors": [Color("#692634"), Color("#943c47")], "desc": "Bermuda vinho de barra dobrada para combinar com as camisetas."},
	"gorro_natal_vermelho": {"name": "Gorro de Papai Noel", "slot": "cabeça", "price": 85, "part": "gorro_natal", "collection": "natal", "colors": [Color("#c33442"), Color("#fff2e1")], "hair_clip": [0.946, 0.915], "desc": "Gorro vermelho com barra clara e pompom."},
	"gorro_natal_verde": {"name": "Gorro Verde Pinheiro", "slot": "cabeça", "price": 85, "part": "gorro_natal", "collection": "natal", "colors": [Color("#23654f"), Color("#fff2e1")], "hair_clip": [0.946, 0.915], "desc": "Gorro verde com barra clara e pompom."},
	"mochila_natal_presente": {"name": "Mochila · Presente de Natal", "slot": "costas", "price": 140, "part": "mochila_natal_presente", "collection": "natal", "colors": [Color("#ac3142"), Color("#78303d"), Color("#f5c86e")], "desc": "Mochila em forma de presente com fita e laço dourados."},
	"mochila_natal_pinheiro": {"name": "Mochila · Árvore enfeitada", "slot": "costas", "price": 150, "part": "mochila_natal_pinheiro", "collection": "natal", "colors": [Color("#313b59"), Color("#398461"), Color("#ffd479")], "desc": "Mochila azul-marinho com pinheiro em relevo e enfeites dourados."},
	"mochila_natal_papai": {"name": "Mochila · Papai Noel", "slot": "costas", "price": 155, "part": "mochila_natal_papai", "collection": "natal", "colors": [Color("#b33243"), Color("#fff0de"), Color("#d79a77")], "desc": "Mochila vermelha com gorro, rosto e barba de Papai Noel em relevo."},
	"camisa_sinuca_torneio": {"name": "Camisa com colete de torneio", "slot": "camisa", "price": 155, "part": "top_sinuca_torneio", "sport": "sinuca", "colors": [Color("#f1eadc"), Color("#352e40"), Color("#cba572")], "desc": "Camisa clara com frente de colete escura e botões dourados."},
	"calca_sinuca_torneio": {"name": "Calça de torneio", "slot": "calça", "price": 130, "part": "pants_track", "sport": "sinuca", "colors": [Color("#292633"), Color("#292633")], "desc": "Calça escura de corte reto para combinar com o colete."},
	"sapato_sinuca_torneio": {"name": "Calçado preto de torneio", "slot": "calçados", "price": 140, "part": "shoes_court", "sport": "sinuca", "colors": [Color("#242228"), Color("#302b30"), Color("#29252a")], "desc": "Calçado preto discreto, com sola escura."},
	"camisa_sinuca_casual": {"name": "Camiseta casual areia", "slot": "camisa", "price": 85, "part": "top_sinuca_casual", "sport": "sinuca", "colors": [Color("#d8baa7")], "desc": "Camiseta lisa de manga curta, em tom areia."},
	"bermuda_sinuca_casual": {"name": "Bermuda casual preta", "slot": "calça", "price": 100, "part": "shorts_sinuca", "sport": "sinuca", "colors": [Color("#25252d"), Color("#33333c")], "desc": "Bermuda escura com barra discreta."},
	"tenis_sinuca_coral": {"name": "Tênis baixo coral", "slot": "calçados", "price": 130, "part": "shoes_court", "sport": "sinuca", "colors": [Color("#bc4039"), Color("#f0e6d8"), Color("#d35c53")], "desc": "Tênis baixo coral com cadarços claros."},
	"camisa_sinuca_street": {"name": "Oversized Bola Oito", "slot": "camisa", "price": 125, "part": "top_sinuca_street", "sport": "sinuca", "colors": [Color("#603fa0"), Color("#f3d776"), Color("#29203a")], "desc": "Camiseta roxa larga com estampa de bola oito."},
	"calca_sinuca_street": {"name": "Jeans largo marfim", "slot": "calça", "price": 135, "part": "pants_jeans", "sport": "sinuca", "colors": [Color("#e5d9ca"), Color("#f1e6d8")], "desc": "Jeans largo claro com barra dobrada."},
	"tenis_sinuca_street": {"name": "Tênis street azul e amarelo", "slot": "calçados", "price": 155, "part": "shoes_retro", "sport": "sinuca", "colors": [Color("#3676a7"), Color("#f2e5c9"), Color("#e2ab49")], "desc": "Tênis retrô azul com painéis amarelos e cadarços claros."},
	"luva_sinuca_petroleo": {"name": "Luva de ponte azul-petróleo", "slot": "pulsos", "price": 75, "part": "glove_sinuca", "sport": "sinuca", "colors": [Color("#17616a"), Color("#e8d6aa"), Color("#16424d")], "desc": "Luva justa na mão esquerda, com tira creme no punho."},
	"luva_sinuca_grafite": {"name": "Luva de ponte grafite", "slot": "pulsos", "price": 75, "part": "glove_sinuca", "sport": "sinuca", "colors": [Color("#292c3b"), Color("#eb795c"), Color("#1c1e28")], "desc": "Luva justa na mão esquerda, com acabamento coral."},
	"camisa_sinuca_petroleo": {"name": "Camisa de salão azul-petróleo", "slot": "camisa", "price": 115, "part": "top_sinuca", "sport": "sinuca", "colors": [Color("#14667a"), Color("#3b8996")], "desc": "Camisa leve de manga curta, peito aberto e bolso frontal."},
	"bermuda_sinuca_jeans": {"name": "Bermuda jeans índigo", "slot": "calça", "price": 105, "part": "shorts_sinuca", "sport": "sinuca", "colors": [Color("#243654"), Color("#425577")], "desc": "Bermuda jeans escura com barra dobrada."},
	"chinelo_sinuca": {"name": "Chinelo de tiras cruzadas", "slot": "calçados", "price": 90, "part": "sandal_sinuca", "sport": "sinuca", "colors": [Color("#261e1a"), Color("#45372d")], "desc": "Chinelo aberto, com sola baixa e tiras cruzadas."},
	"bone_sinuca_petroleo": {"name": "Boné azul-petróleo", "slot": "cabeça", "price": 70, "part": "cap", "sport": "sinuca", "colors": [Color("#14667a"), Color("#193a43")], "hair_clip": [0.975, 0.86], "desc": "Boné azul-petróleo com aba escura."},
	# Uniforms (color kits for the whole outfit).
	"uniform": {"name": "Uniforme coral", "slot": "roupa", "price": 90, "base": Color("#dc624e"), "accent": Color("#fff3da"), "desc": "Kit completo em coral com detalhes creme."},
	"uniform_ocean": {"name": "Uniforme oceano", "slot": "roupa", "price": 90, "base": Color("#2479ba"), "accent": Color("#e8f6ff"), "desc": "Azul profundo para quem joga com calma."},
	"uniform_plum": {"name": "Uniforme ameixa", "slot": "roupa", "price": 90, "base": Color("#913c8e"), "accent": Color("#ffd45d"), "desc": "Roxo com detalhes dourados."},
	"uniform_racer": {"name": "Uniforme velocista", "slot": "roupa", "price": 105, "base": Color("#e3a31d"), "accent": Color("#1d1f2b"), "desc": "Amarelo e preto, feito para correr."},
	# Tops.
	"top_tshirt": {"name": "Camiseta de aquecimento", "slot": "camisa", "price": 80, "part": "top_tshirt", "desc": "Manga curta e gola redonda para o aquecimento."},
	"top_long": {"name": "Camisa de compressão", "slot": "camisa", "price": 110, "part": "top_long", "desc": "Manga longa justa, do ombro ao punho."},
	"top_hoodie": {"name": "Moletom urbano clássico", "slot": "camisa", "price": 160, "part": "top_hoodie", "colors": [Color("#283148"), Color("#1b2133"), Color("#e8edf5")], "desc": "Moletom estruturado com capuz caído, bolso canguru e cordões com ponteiras."},
	"hoodie_menta": {"name": "Moletom urbano menta", "slot": "camisa", "price": 165, "part": "top_hoodie", "colors": [Color("#6ebfa5"), Color("#1f2736"), Color("#f4f6f8")], "desc": "Moletom com capuz verde-menta, bolso canguru escuro e cordões brancos."},
	"hoodie_coral": {"name": "Moletom urbano coral", "slot": "camisa", "price": 165, "part": "top_hoodie", "colors": [Color("#e05a4f"), Color("#262030"), Color("#ffe0a3")], "desc": "Moletom com capuz coral vibrante, acabamento escuro e cordões creme."},
	"colete_tech_preto": {"name": "Colete techwear preto", "slot": "camisa", "price": 175, "part": "top_colete_tech", "colors": [Color("#1d2029"), Color("#2e3342"), Color("#00e0b0")], "desc": "Colete tático urbano com gola alta, bolsos utilitários e zíper metálico."},
	"colete_tech_areia": {"name": "Colete techwear areia", "slot": "camisa", "price": 175, "part": "top_colete_tech", "colors": [Color("#c9bea8"), Color("#303440"), Color("#d68e3a")], "desc": "Colete utilitário cor areia com bolsos contrastantes e zíper bronze."},
	"jaqueta_track_brasil": {"name": "Jaqueta track seleção", "slot": "camisa", "price": 195, "part": "top_jaqueta_track", "colors": [Color("#1e5b44"), Color("#f6c72b"), Color("#e8edf5")], "desc": "Jaqueta esportiva retrô-moderna com listras duplas nas mangas e chevron no peito."},
	"jaqueta_track_neon": {"name": "Jaqueta track neon", "slot": "camisa", "price": 205, "part": "top_jaqueta_track", "colors": [Color("#181b26"), Color("#00e5a8"), Color("#dfe5ef")], "desc": "Jaqueta de treino preta com faixas verde-neon e zíper prateado."},
	"top_polo": {"name": "Camisa polo de tênis", "slot": "camisa", "price": 115, "part": "top_polo", "desc": "Manga curta com gola dobrada, clássico do tênis."},
	# Streetwear tops (game/avatar/roupas, tools/blender/build_roupas.py).
	"jacket_bomber": {"name": "Jaqueta bomber preta", "slot": "camisa", "price": 180, "part": "top_bomber", "colors": [Color("#1b1c1f"), Color("#2a2b2f"), Color("#c3c7cc")], "desc": "Nylon preto com gola, punhos e barra canelados. Zíper de metal."},
	"jacket_bomber_olive": {"name": "Jaqueta bomber oliva", "slot": "camisa", "price": 180, "part": "top_bomber", "colors": [Color("#4f5536"), Color("#2a2b2f"), Color("#c3c7cc")], "desc": "Verde-oliva militar com canelados escuros."},
	"jacket_varsity": {"name": "Jaqueta college vinho", "slot": "camisa", "price": 210, "part": "top_varsity", "colors": [Color("#5b1a26"), Color("#efe6d2"), Color("#c3c7cc")], "desc": "Corpo vinho, mangas creme e canelado listrado."},
	"jacket_varsity_navy": {"name": "Jaqueta college marinho", "slot": "camisa", "price": 210, "part": "top_varsity", "colors": [Color("#1f2a44"), Color("#f2f2ef"), Color("#c3c7cc")], "desc": "Corpo azul-marinho, mangas brancas."},
	"jacket_puffer": {"name": "Puffer preta", "slot": "camisa", "price": 230, "part": "top_puffer", "colors": [Color("#17181b"), Color("#c3c7cc")], "desc": "Acolchoada em gomos, gola alta e brilho acetinado."},
	"jacket_puffer_orange": {"name": "Puffer laranja", "slot": "camisa", "price": 230, "part": "top_puffer", "colors": [Color("#e2662b"), Color("#1b1c1f")], "desc": "Laranja de alta visibilidade, gomos e gola alta."},
	"jacket_windbreaker": {"name": "Corta-vento creme", "slot": "camisa", "price": 150, "part": "top_windbreaker", "colors": [Color("#ece6d8"), Color("#1f2a44"), Color("#c3c7cc")], "desc": "Leve, com faixa no peito em azul-marinho."},
	"jacket_windbreaker_green": {"name": "Corta-vento verde", "slot": "camisa", "price": 150, "part": "top_windbreaker", "colors": [Color("#2e5e4e"), Color("#ece6d8"), Color("#c3c7cc")], "desc": "Verde-floresta com faixa creme."},
	"sweat_crew": {"name": "Moletom gola careca cinza", "slot": "camisa", "price": 130, "part": "top_crewneck", "colors": [Color("#9a9ca1"), Color("#85878c")], "desc": "Cinza mescla com canelados na gola, punhos e barra."},
	"sweat_crew_cream": {"name": "Moletom gola careca creme", "slot": "camisa", "price": 130, "part": "top_crewneck", "colors": [Color("#e9e2d2"), Color("#d6cdb9")], "desc": "Creme de algodão pesado."},
	"tee_oversized": {"name": "Camiseta oversized branca", "slot": "camisa", "price": 90, "part": "top_oversized", "colors": [Color("#f2f2ef"), Color("#e3e3df")], "desc": "Caimento largo, mangas até o cotovelo."},
	"tee_oversized_black": {"name": "Camiseta oversized preta", "slot": "camisa", "price": 90, "part": "top_oversized", "colors": [Color("#18191c"), Color("#222327")], "desc": "Preta, larga e comprida."},
	# Bottoms.
	"bottom_short_short": {"name": "Short curto de tênis", "slot": "calça", "price": 70, "part": "bottom_short_short", "desc": "Mais curto e leve, acima do joelho."},
	"bottom_pants": {"name": "Calça de agasalho", "slot": "calça", "price": 120, "part": "bottom_pants", "desc": "Calça comprida até o tornozelo."},
	"bottom_baggy": {"name": "Bermuda larga", "slot": "calça", "price": 95, "part": "bottom_baggy", "desc": "Folgada e abaixo do joelho, estilo de quadra de rua."},
	# Streetwear pants and shorts.
	"pants_cargo": {"name": "Calça cargo oliva", "slot": "calça", "price": 150, "part": "pants_cargo", "colors": [Color("#4f5536")], "desc": "Perna larga e reta, bolsos com lapela nas coxas."},
	"pants_cargo_black": {"name": "Calça cargo preta", "slot": "calça", "price": 150, "part": "pants_cargo", "colors": [Color("#1b1c1f")], "desc": "Preta, larga, bolsos nas laterais."},
	"pants_jogger": {"name": "Calça jogger cinza", "slot": "calça", "price": 120, "part": "pants_jogger", "colors": [Color("#8f9196"), Color("#7c7e83")], "desc": "Afunilada, punhos canelados no tornozelo."},
	"pants_jogger_black": {"name": "Calça jogger preta", "slot": "calça", "price": 120, "part": "pants_jogger", "colors": [Color("#18191c"), Color("#26272b")], "desc": "Preta, ajustada no tornozelo."},
	"pants_jeans": {"name": "Calça jeans larga", "slot": "calça", "price": 160, "part": "pants_jeans", "colors": [Color("#3c5a7d"), Color("#4a6a8e")], "desc": "Jeans azul de perna larga e barra dobrada."},
	"pants_jeans_black": {"name": "Calça jeans preta", "slot": "calça", "price": 160, "part": "pants_jeans", "colors": [Color("#2b2c30"), Color("#38393e")], "desc": "Preta lavada, larga, barra dobrada."},
	"pants_track": {"name": "Calça listrada", "slot": "calça", "price": 130, "part": "pants_track", "colors": [Color("#17181b"), Color("#f2f2ef")], "desc": "Preta com duas listras brancas nas laterais."},
	"shorts_mesh": {"name": "Bermuda de malha", "slot": "calça", "price": 100, "part": "shorts_mesh", "colors": [Color("#1f2a44"), Color("#f2f2ef")], "desc": "Malha de basquete, abaixo do joelho, faixa lateral."},
	"shorts_mesh_wine": {"name": "Bermuda de malha vinho", "slot": "calça", "price": 100, "part": "shorts_mesh", "colors": [Color("#5b1a26"), Color("#efe6d2")], "desc": "Vinho com faixa creme."},
	"shorts_tech_grafite": {"name": "Shorts tech grafite", "slot": "calça", "price": 115, "part": "shorts_tech", "colors": [Color("#252936"), Color("#3c4357"), Color("#00e0b0")], "desc": "Shorts esportivo técnico com painéis laterais e bolsos com zíper."},
	"shorts_tech_creme": {"name": "Shorts tech creme", "slot": "calça", "price": 115, "part": "shorts_tech", "colors": [Color("#ebe4d5"), Color("#272b38"), Color("#e66b3a")], "desc": "Shorts técnico creme com faixas laterais escuras e zíperes laranja."},
	# Socks.
	"socks_low": {"name": "Meia soquete", "slot": "meias", "price": 40, "part": "socks_low", "desc": "Cano curto, quase escondida no tênis."},
	"socks_knee": {"name": "Meião", "slot": "meias", "price": 60, "part": "socks_knee", "desc": "Sobe até logo abaixo do joelho."},
	# Shoes.
	"shoes_gold": {"name": "Tênis dourados", "slot": "calçados", "price": 140, "part": "shoes_high", "colors": [Color("#e8a52e")], "desc": "Cano alto em ouro para brilhar na quadra."},
	"shoes_ice": {"name": "Tênis de gelo", "slot": "calçados", "price": 95, "part": "shoes_high", "colors": [Color("#a7deff")], "desc": "Cano alto azul gelo."},
	"shoes_low": {"name": "Tênis cano baixo", "slot": "calçados", "price": 110, "part": "shoes_low", "colors": [Color("#2a55b8")], "desc": "Cano baixo e leve, deixa a meia à mostra."},
	"shoes_low_black": {"name": "Tênis cano baixo noturno", "slot": "calçados", "price": 120, "part": "shoes_low", "colors": [Color("#26283a")], "desc": "Cano baixo todo escuro."},
	# Head.
	"cap": {"name": "Boné aba curva", "slot": "cabeça", "price": 75, "part": "cap", "colors": [Color("#1f2a44"), Color("#1f2a44"), Color("#c3c7cc")], "hair_clip": [0.975, 0.86], "desc": "Seis gomos com costura, ilhoses e aba curva pespontada. Regulagem atrás."},
	"cap_back": {"name": "Boné para trás", "slot": "cabeça", "price": 85, "part": "cap_back", "colors": [Color("#e6dfd0"), Color("#e6dfd0"), Color("#c3c7cc")], "hair_clip": [0.975, 0.86], "desc": "Aba curva virada para trás, regulagem na testa."},
	"beanie": {"name": "Gorro canelado", "slot": "cabeça", "price": 75, "part": "beanie", "colors": [Color("#8a8c90"), Color("#24262b")], "hair_clip": [0.965, 0.84], "desc": "Malha canelada com barra dobrada e etiqueta tecida."},
	"hat": {"name": "Bucket de nylon", "slot": "cabeça", "price": 85, "part": "bucket_hat", "colors": [Color("#55593f")], "hair_clip": [0.985, 0.885], "desc": "Nylon verde-oliva, aba caída com pespontos."},
	"visor": {"name": "Viseira esportiva", "slot": "cabeça", "price": 80, "part": "visor", "colors": [Color("#f1f1ef"), Color("#18191c")], "hair_band": [0.94, 0.85, 0.978, 0.89], "desc": "Faixa branca e aba preta pespontada, cabelo livre por cima."},
	"headband": {"name": "Faixa atoalhada", "slot": "cabeça", "price": 55, "part": "headband", "colors": [Color("#f3f3f1")], "hair_band": [0.93, 0.85, 0.975, 0.893], "desc": "Faixa felpuda de quadra, segura o suor."},
	"bandana": {"name": "Durag de cetim", "slot": "cabeça", "price": 65, "part": "bandana", "colors": [Color("#141416")], "hair_clip": [0.955, 0.8], "desc": "Cetim preto com costura central e caudas nas costas."},
	"crown_gold": {"name": "Coroa de campeão", "slot": "cabeça", "price": 260, "part": "crown_gold", "colors": [Color("#5a1420"), Color("#5a1420"), Color("#d4af37")], "hair_clip": [0.975, 0.875], "desc": "Aro fino de ouro com pedras e veludo por dentro. Para quem venceu o campeonato."},
	"cap_black": {"name": "Boné aba reta", "slot": "cabeça", "price": 90, "part": "snapback", "colors": [Color("#141518"), Color("#141518"), Color("#d4af37")], "hair_clip": [0.975, 0.86], "desc": "Snapback preto de copa alta e aba reta, fivela dourada."},
	"beanie_mint": {"name": "Gorro sálvia", "slot": "cabeça", "price": 80, "part": "beanie", "colors": [Color("#7f9479"), Color("#efe9dc")], "hair_clip": [0.965, 0.84], "desc": "Canelado verde-sálvia com etiqueta creme."},
	# Streetwear sneakers.
	"shoes_retro_panda": {"name": "Tênis retrô preto e branco", "slot": "calçados", "price": 190, "part": "shoes_retro", "colors": [Color("#f4f4f2"), Color("#f4f4f2"), Color("#18191c")], "desc": "Cano alto em couro branco com sobreposições pretas."},
	"shoes_retro_red": {"name": "Tênis retrô vermelho", "slot": "calçados", "price": 190, "part": "shoes_retro", "colors": [Color("#f4f4f2"), Color("#f4f4f2"), Color("#c1272d")], "desc": "Cano alto branco com sobreposições vermelhas."},
	"shoes_retro_royal": {"name": "Tênis retrô azul royal", "slot": "calçados", "price": 190, "part": "shoes_retro", "colors": [Color("#f4f4f2"), Color("#18191c"), Color("#1f4fa0")], "desc": "Branco e azul royal, sola preta."},
	"shoes_court": {"name": "Tênis de quadra branco", "slot": "calçados", "price": 150, "part": "shoes_court", "colors": [Color("#f4f4f2"), Color("#b07a45"), Color("#18191c")], "desc": "Cano baixo limpo, sola de borracha natural."},
	"shoes_court_black": {"name": "Tênis de quadra preto", "slot": "calçados", "price": 150, "part": "shoes_court", "colors": [Color("#18191c"), Color("#18191c"), Color("#f4f4f2")], "desc": "Todo preto com lingueta branca no calcanhar."},
	"shoes_runner": {"name": "Tênis chunky creme", "slot": "calçados", "price": 200, "part": "shoes_runner", "colors": [Color("#e9e2d2"), Color("#f4f4f2"), Color("#8f9196")], "desc": "Sola volumosa e camadas em cinza."},
	"shoes_runner_grey": {"name": "Tênis chunky cinza", "slot": "calçados", "price": 200, "part": "shoes_runner", "colors": [Color("#9a9ca1"), Color("#ece6d8"), Color("#3a3b40")], "desc": "Cinza com sola creme."},
	"tenis_runner_neon": {"name": "Tênis runner neon", "slot": "calçados", "price": 215, "part": "shoes_runner", "colors": [Color("#181b24"), Color("#f4f6f8"), Color("#00e5a8")], "desc": "Tênis chunky preto com sola branca alta e sobreposições verde-neon."},
	"tenis_retro_menta": {"name": "Tênis retrô menta", "slot": "calçados", "price": 195, "part": "shoes_retro", "colors": [Color("#f5f5f2"), Color("#1e2330"), Color("#4ec9a3")], "desc": "Cano alto branco clássico com sobreposições verde-menta e sola escura."},
	# Face.
	"glasses": {"name": "Óculos redondos", "slot": "rosto", "price": 65, "part": "glasses_round", "colors": [Color("#c3c7cc"), Color("#7a8f8c"), Color("#c3c7cc")], "desc": "Aro fino de metal e lentes esfumadas."},
	"glasses_square": {"name": "Óculos quadrados", "slot": "rosto", "price": 75, "part": "glasses_square", "colors": [Color("#3a271c"), Color("#5d5d60")], "desc": "Acetato grosso cor tartaruga."},
	"glasses_square_preto": {"name": "Óculos quadrados pretos", "slot": "rosto", "price": 75, "part": "glasses_square", "colors": [Color("#16171c"), Color(0.86, 0.92, 0.98, 0.16)], "bots_only": true, "desc": "Acetato grosso preto (visual dos bots Hian e Marcos)."},
	"glasses_metal_fino": {"name": "Óculos de aro fino", "slot": "rosto", "price": 65, "part": "glasses_round", "colors": [Color("#4a4f5a"), Color(0.80, 0.86, 1.0, 0.18), Color("#4a4f5a")], "bots_only": true, "desc": "Aro fino de metal grafite e lentes claras (visual do bot Samuel)."},
	"glasses_sport": {"name": "Óculos esportivos", "slot": "rosto", "price": 115, "part": "glasses_sport", "colors": [Color("#17181b"), Color("#ff7a2f")], "desc": "Lente única envolvente e espelhada."},
	"glasses_aviator": {"name": "Óculos aviador", "slot": "rosto", "price": 140, "part": "glasses_aviator", "colors": [Color("#d4af37"), Color("#4d5b3a"), Color("#d4af37")], "desc": "Ponte dupla de metal dourado e lentes verdes em gota."},
	"oculos_visor_neon": {"name": "Visor cyber neon", "slot": "rosto", "price": 155, "part": "glasses_cyber", "colors": [Color("#181b24"), Color("#00e8d0"), Color("#4fffe8")], "desc": "Viseira futurista envolvente com lente espelhada ciano e haste anatômica."},
	"oculos_visor_ouro": {"name": "Visor cyber dourado", "slot": "rosto", "price": 165, "part": "glasses_cyber", "colors": [Color("#1a1c24"), Color("#ffb52e"), Color("#f2c44d")], "desc": "Viseira esportiva futurista com lente âmbar espelhada e aros dourados."},
	# Ears.
	"earrings": {"name": "Brincos de brilhante", "slot": "orelhas", "price": 70, "part": "earrings", "colors": [Color("#e8ebef"), Color("#dfe8ff"), Color("#e8ebef")], "desc": "Ponto de luz em garra de prata."},
	"headphones": {"name": "Fone no pescoço", "slot": "orelhas", "price": 130, "part": "headphones", "colors": [Color("#1d1e22"), Color("#3a3b40"), Color("#b9bcc2")], "desc": "Fone fechado preto, apoiado no pescoço."},
	"earrings_hoop": {"name": "Brincos de argola", "slot": "orelhas", "price": 85, "part": "earrings_hoop", "colors": [Color("#d4af37")], "desc": "Argolas finas de ouro nas duas orelhas."},
	# Neck.
	"chain": {"name": "Corrente cubana dourada", "slot": "pescoço", "price": 150, "part": "chain", "colors": [Color("#e8a82e"), Color("#1f2332"), Color("#ffd463")], "desc": "Corrente cubana grossa dourada com medalhão octogonal facetado."},
	"corrente_prata_gelo": {"name": "Corrente prata gelo", "slot": "pescoço", "price": 160, "part": "chain", "colors": [Color("#d9e3f0"), Color("#22324d"), Color("#eef6ff")], "desc": "Corrente cubana prateada polida com medalhão azul-gelo."},
	"whistle": {"name": "Apito de treinador", "slot": "pescoço", "price": 60, "part": "whistle", "colors": [Color("#222533"), Color("#1b1e29"), Color("#dde3ee")], "desc": "Cordão esportivo preto com apito metálico cromado."},
	# Arms and wrists.
	"sleeve_arm": {"name": "Manguito de compressão", "slot": "braços", "price": 70, "part": "sleeve_arm", "colors": [Color("#222532"), Color("#363b4e"), Color("#00d8b6")], "desc": "Manguito de compressão ergonômico no braço direito com faixa reflexiva."},
	"manguito_branco_ouro": {"name": "Manguito branco e ouro", "slot": "braços", "price": 80, "part": "sleeve_arm", "colors": [Color("#f2f4f8"), Color("#cfd5e2"), Color("#eab538")], "desc": "Manguito de compressão branco no braço direito com faixa dourada."},
	"leg_sleeve": {"name": "Manguito de perna", "slot": "pernas", "price": 75, "part": "leg_sleeve", "colors": [Color("#222532"), Color("#363b4e"), Color("#00d8b6")], "desc": "Compressão na perna esquerda com painéis e faixa lateral."},
	"leg_sleeve_white": {"name": "Manguito de perna branco", "slot": "pernas", "price": 75, "part": "leg_sleeve", "colors": [Color("#eef1f8"), Color("#cfd6e6"), Color("#2962ff")], "desc": "Compressão branca na perna esquerda com faixa azul esportiva."},
	"wristbands": {"name": "Munhequeiras turquesa", "slot": "pulsos", "price": 55, "part": "wristbands", "colors": [Color("#18b7bc"), Color("#f2f6fa"), Color("#0f7a82")], "desc": "Munhequeiras atoalhadas turquesa com listra central contrastante."},
	"wristbands_coral": {"name": "Munhequeiras coral", "slot": "pulsos", "price": 55, "part": "wristbands", "colors": [Color("#f06552"), Color("#fff3e8"), Color("#b83a2d")], "desc": "Munhequeiras atoalhadas coral com listra central clara."},
	"gloves": {"name": "Luvas táticas sem dedos", "slot": "pulsos", "price": 90, "part": "gloves", "colors": [Color("#262a3b"), Color("#191b26"), Color("#56d6b8")], "desc": "Luvas sem dedos com proteção nos nós e faixa de velcro no punho."},
	"luvas_treino_neon": {"name": "Luvas táticas neon", "slot": "pulsos", "price": 105, "part": "gloves", "colors": [Color("#1b1e28"), Color("#00e5a8"), Color("#f2f4f8")], "desc": "Luvas sem dedos pretas com proteção verde-neon e faixa branca no punho."},
	"watch": {"name": "Relógio esportivo digital", "slot": "pulsos", "price": 100, "part": "watch", "colors": [Color("#252936"), Color("#242c37"), Color("#78ebc7")], "desc": "Caixa quadrada, pulseira fosca e marcadores menta."},
	"watch_digital_coral": {"name": "Relógio digital coral", "slot": "pulsos", "price": 115, "part": "watch", "colors": [Color("#b94843"), Color("#332b36"), Color("#ffc585")], "desc": "Visor escuro, marcadores âmbar e pulseira coral."},
	"watch_analog_steel": {"name": "Relógio analógico aço", "slot": "pulsos", "price": 145, "part": "watch_round", "colors": [Color("#333845"), Color("#a1aab9"), Color("#dceaf7")], "desc": "Caixa redonda em aço, mostrador escuro e ponteiros claros."},
	"watch_analog_gold": {"name": "Relógio analógico dourado", "slot": "pulsos", "price": 165, "part": "watch_round", "colors": [Color("#4a3027"), Color("#c8994c"), Color("#ffe2a0")], "desc": "Caixa redonda dourada e pulseira marrom."},
	# Knees.
	"pads": {"name": "Joelheiras anatômicas", "slot": "joelhos", "price": 65, "part": "kneepads", "colors": [Color("#29324d"), Color("#1b2133"), Color("#4fa3ff")], "desc": "Joelheiras anatômicas acolchoadas com borda reforçada e faixa azul."},
	"pads_red": {"name": "Joelheiras rubi", "slot": "joelhos", "price": 70, "part": "kneepads", "colors": [Color("#b22d4f"), Color("#221926"), Color("#ffd06b")], "desc": "Joelheiras anatômicas rubi com acabamento escuro e detalhe dourado."},
	"pads_white": {"name": "Joelheiras gelo", "slot": "joelhos", "price": 70, "part": "kneepads", "colors": [Color("#eaf2fa"), Color("#263047"), Color("#4fa3ff")], "desc": "Joelheiras anatômicas gelo com borda marinho e detalhe azul."},
	# Back.
	"pack": {"name": "Mochila estruturada", "slot": "costas", "price": 95, "part": "backpack", "colors": [Color("#1b1c1f"), Color("#3a3b40"), Color("#c3c7cc")], "desc": "Preta, com bolso frontal, zíperes de metal, alça de mão e alças acolchoadas."},
	"pack_court": {"name": "Bolsa transversal", "slot": "costas", "price": 85, "part": "duffel", "colors": [Color("#4f5536"), Color("#1b1c1f"), Color("#c3c7cc")], "desc": "Pochete grande nas costas, alça cruzando o peito e fivela."},
	"mochila_tech_preta": {"name": "Mochila hardshell preta", "slot": "costas", "price": 195, "part": "backpack_tech", "colors": [Color("#1a1d26"), Color("#2d3345"), Color("#00e5a8")], "desc": "Mochila rígida aerodinâmica com placa blindada, tira peitoral e detalhe neon."},
	"mochila_tech_branca": {"name": "Mochila hardshell branca", "slot": "costas", "price": 195, "part": "backpack_tech", "colors": [Color("#eef1f7"), Color("#252a38"), Color("#ff683b")], "desc": "Mochila rígida futurista branca com alças pretas e fivela coral."},
	"pack_board": {"name": "Skate street nas costas", "slot": "costas", "price": 120, "part": "skateboard", "colors": [Color("#eb5b55"), Color("#1c1e28"), Color("#c8ced8")], "desc": "Shape côncavo street com lixa preta, trucks metálicos e rodas esportivas."},
	# Futebol gear (game/avatar/futebol, tools/blender/build_futebol.py):
	# colors = main, second (sole and studs, cuff, rim, edges), third (stripe, band, "C").
	"chuteira_neon": {"name": "Chuteira neon", "slot": "calçados", "price": 170, "part": "shoes_cleats", "sport": "futebol", "colors": [Color("#c6f03a"), Color("#16171b"), Color("#ff5b2e")], "desc": "Cano baixo verde-limão, sola preta com travas e faixa laranja."},
	"chuteira_classica": {"name": "Chuteira clássica", "slot": "calçados", "price": 150, "part": "shoes_cleats", "sport": "futebol", "colors": [Color("#16171b"), Color("#f4f4f0"), Color("#f4f4f0")], "desc": "Preta de sola branca, travas e faixa branca."},
	"chuteira_fogo": {"name": "Chuteira fogo", "slot": "calçados", "price": 160, "part": "shoes_cleats", "sport": "futebol", "colors": [Color("#e0302a"), Color("#16171b"), Color("#ffb21e")], "desc": "Vermelha com faixa dourada e travas pretas."},
	"luvas_goleiro_verde": {"name": "Luvas de goleiro verdes", "slot": "pulsos", "price": 120, "part": "gloves_keeper", "sport": "futebol", "colors": [Color("#3ad06b"), Color("#16171b"), Color("#f4f4f0")], "desc": "Acolchoadas, punho largo preto e faixa branca no dorso."},
	"luvas_goleiro_laranja": {"name": "Luvas de goleiro laranja", "slot": "pulsos", "price": 120, "part": "gloves_keeper", "sport": "futebol", "colors": [Color("#ff7a1e"), Color("#1f2a44"), Color("#f4f4f0")], "desc": "Laranja de alta visibilidade com punho azul-marinho."},
	"caneleira_preta": {"name": "Caneleiras pretas", "slot": "pernas", "price": 70, "part": "shin_guards", "sport": "futebol", "colors": [Color("#1c1d22"), Color("#f4f4f0"), Color("#ff5b2e")], "desc": "Protetor curvo na frente das canelas, borda branca e faixa laranja."},
	"caneleira_azul": {"name": "Caneleiras azuis", "slot": "pernas", "price": 75, "part": "shin_guards", "sport": "futebol", "colors": [Color("#1f4fa0"), Color("#f4f4f0"), Color("#f7d21e")], "desc": "Azuis com borda branca e faixa amarela."},
	"bracadeira_capitao": {"name": "Braçadeira de capitão", "slot": "braços", "price": 60, "part": "armband_captain", "sport": "futebol", "colors": [Color("#f7d21e"), Color("#16171b"), Color("#16171b")], "desc": "Faixa amarela no braço esquerdo com o C de capitão."},
	# Golfe gear (game/avatar/golfe, tools/blender/build_golfe.py): colors =
	# main, second (saddle, wrist strap, collar and strap), third (sole and
	# spikes, club heads).
	"sapato_golfe_classico": {"name": "Sapato de golfe clássico", "slot": "calçados", "price": 150, "part": "shoes_golf", "sport": "golfe", "colors": [Color("#f4f1e6"), Color("#7a4a2c"), Color("#f4f1e6")], "desc": "Branco com sela marrom no peito do pé, sola clara e cravos baixos."},
	"sapato_golfe_preto": {"name": "Sapato de golfe preto", "slot": "calçados", "price": 140, "part": "shoes_golf", "sport": "golfe", "colors": [Color("#1c1d22"), Color("#f4f1e6"), Color("#f4f1e6")], "desc": "Preto com sela branca, sola branca e cravos."},
	"luva_golfe_branca": {"name": "Luva de golfe branca", "slot": "pulsos", "price": 70, "part": "glove_golf", "sport": "golfe", "colors": [Color("#f4f4f0"), Color("#2f7a4b"), Color("#f4f4f0")], "desc": "Só na mão esquerda, justa, com tira verde no punho."},
	"luva_golfe_preta": {"name": "Luva de golfe preta", "slot": "pulsos", "price": 75, "part": "glove_golf", "sport": "golfe", "colors": [Color("#1c1d22"), Color("#ffd45d"), Color("#1c1d22")], "desc": "Couro preto na mão esquerda, tira amarela no punho."},
	"bolsa_tacos_verde": {"name": "Bolsa de tacos verde", "slot": "costas", "price": 180, "part": "golf_bag", "sport": "golfe", "colors": [Color("#2f7a4b"), Color("#f4f1e6"), Color("#c9ccd3")], "desc": "Bolsa redonda na diagonal das costas, três tacos e capa de tricô creme."},
	"bolsa_tacos_vermelha": {"name": "Bolsa de tacos vermelha", "slot": "costas", "price": 190, "part": "golf_bag", "sport": "golfe", "colors": [Color("#c8202b"), Color("#1c1d22"), Color("#e6c46a")], "desc": "Vermelha com base e alça pretas, tacos de cabeça dourada."},
	"viseira_golfe": {"name": "Viseira de golfe", "slot": "cabeça", "price": 70, "part": "visor", "sport": "golfe", "colors": [Color("#f4f1e6"), Color("#2f7a4b")], "hair_band": [0.94, 0.85, 0.978, 0.89], "desc": "Faixa creme e aba verde, para o sol do Morro."},
	"bone_golfe": {"name": "Boné de golfe", "slot": "cabeça", "price": 80, "part": "cap", "sport": "golfe", "colors": [Color("#f4f4f0"), Color("#f4f4f0"), Color("#2f7a4b")], "hair_clip": [0.975, 0.86], "desc": "Branco, aba curva e costura verde."},
	"racket_back": {"name": "Raquete pro nas costas", "slot": "costas", "price": 135, "part": "racket_back", "sport": "tenis", "colors": [Color("#1f2334"), Color("#e0453a"), Color("#f2f2e8")], "desc": "Raquete de tênis grafite com malha de cordas, grip espiralado e capa diagonal."},
	# Wings.
	"wings": {"name": "Asas de nuvem", "slot": "asas", "price": 180, "part": "wings_feather", "colors": [Color("#eef2fa"), Color("#cfd8ea")], "desc": "Penas brancas em camadas: primárias, secundárias e coberteiras."},
	"wings_sun": {"name": "Asas douradas", "slot": "asas", "price": 220, "part": "wings_feather", "colors": [Color("#f2b33d"), Color("#d4911f")], "desc": "Penas douradas em camadas, para os campeões."},
	"wings_dusk": {"name": "Asas de morcego", "slot": "asas", "price": 190, "part": "wings_bat", "colors": [Color("#4a3670"), Color("#251a38")], "desc": "Membrana recortada entre os dedos, ossos escuros e garra no punho."},
}

## Shop slots in display order, with their labels.
const SHOP_SLOTS := [["roupa", "Uniformes"], ["camisa", "Camisas"], ["calça", "Shorts e calças"], ["meias", "Meias"],
	["calçados", "Calçados"], ["cabeça", "Cabeça"], ["rosto", "Óculos"], ["orelhas", "Orelhas"],
	["pescoço", "Pescoço"], ["braços", "Braços"], ["pernas", "Pernas"], ["pulsos", "Pulsos e mãos"], ["joelhos", "Joelheiras"],
	["costas", "Costas"], ["asas", "Asas"]]
## Parts worn when the slot is empty (free basics).
const DEFAULT_PARTS := {"camisa": "top_tank", "calça": "bottom_shorts", "meias": "socks_high", "calçados": "shoes_high"}
const SOCK_TOPS := {"socks_low": 0.105, "socks_high": 0.165, "socks_knee": 0.215}
## Height of each shoe's collar: socks are not drawn below it (rig_atleta_corpo.py: REF_SHOE_TOP, LOW_SHOE_TOP).
const SHOE_TOPS := {"shoes_high": 0.111, "shoes_low": 0.062, "shoes_retro": 0.118, "shoes_court": 0.062, "shoes_runner": 0.062, "shoes_cleats": 0.062, "shoes_golf": 0.062}
const DEFAULT_SHOE := Color("#d82e28")
## Rarity tiers by price: name and color.
const RARITIES := [[80, "Comum", Color("#9aa4c4")], [120, "Raro", Color("#4fa3ff")], [170, "Épico", Color("#b77bff")], [100000, "Lendário", Color("#ffc533")]]

static func rarity(id: String) -> Array:
	var price := int(CATALOG.get(id, {}).get("price", 0))
	for tier in RARITIES:
		if price <= tier[0]:
			return [tier[1], tier[2]]
	return [RARITIES[-1][1], RARITIES[-1][2]]

static var CATALOG: Dictionary = _build_catalog()

const MOTION := preload("res://game/avatar/athlete_motion.gd")
const HEAD_SCALE := Vector3(1.14, 1.08, 1.10)
const HEAD_CLEARANCE := 0.14
const HEAD_PIVOT := Vector3(0, 1.62, 0)
const IVORY := Color("#fff3da")
const NAVY := Color("#232943")

static var cached_model: PackedScene
static var experimental_model: PackedScene
static var clothing_meshes: Dictionary = {}

static func profile_key() -> String:
	var profile := ProfileStore.active()
	return profile.uid if profile != null and not profile.uid.is_empty() else "local"

static func read_profile() -> Dictionary:
	var file := ConfigFile.new()
	file.load(SAVE)
	var key := profile_key()
	var look := clean(file.get_value(key, "look", {}))
	look.shirt = Color("#d82e28")
	return {"credits": int(file.get_value(key, "credits", START_CREDITS)),
		"owned": file.get_value(key, "owned", []), "look": look}

static func save_profile(data: Dictionary) -> bool:
	var file := ConfigFile.new()
	file.load(SAVE)
	var key := profile_key()
	for field in ["credits", "owned", "look"]:
		var value: Variant = data[field]
		if field == "look":
			var profile_look := clean(value)
			profile_look.erase("shirt")
			value = profile_look
		file.set_value(key, field, value)
	return file.save(SAVE) == OK

static func local_look() -> Dictionary:
	return read_profile().look

static func clean(source: Variant) -> Dictionary:
	var raw: Dictionary = source if source is Dictionary else {}
	var look := {}
	for entry in [["skin", Color("#b97950")], ["eyes", Color("#593942")], ["hair", Color("#22253c")], ["shirt", Color("#16898e")]]:
		var value: Variant = raw.get(entry[0], entry[1])
		look[entry[0]] = Color(value.r, value.g, value.b) if value is Color else entry[1]
	for key in ["height", "weight", "face", "ears", "eye_size", "nose_size", "brow_size"]:
		var value: Variant = raw.get(key, 0.0)
		look[key] = clampf(float(value), -1.0, 1.0) if (value is float or value is int) and is_finite(float(value)) else 0.0
	var brow: Variant = raw.get("brow_color", look.hair)
	look["brow_color"] = Color(brow.r, brow.g, brow.b) if brow is Color else look.hair
	var hair_style: Variant = raw.get("hair_style", 0)
	look["hair_style"] = clampi(int(hair_style), 0, HAIR_STYLES.size() - 1) if hair_style is int else 0
	var eye_style: Variant = raw.get("eye_style", 0)
	look["eye_style"] = clampi(int(eye_style), 0, EYE_STYLES.size() - 1) if eye_style is int else 0
	var mouth: Variant = raw.get("mouth", 0)
	look["mouth"] = clampi(int(mouth), 0, MOUTH_STYLES.size() - 1) if mouth is int else 0
	var brow_style: Variant = raw.get("brow_style", 0)
	look["brow_style"] = clampi(int(brow_style), 0, BROW_STYLES.size() - 1) if brow_style is int else 0
	var beard: Variant = raw.get("beard", 0)
	look["beard"] = clampi(int(beard), 0, BEARD_STYLES.size() - 1) if beard is int else 0
	var beard_color: Variant = raw.get("beard_color", look.hair)
	look["beard_color"] = Color(beard_color.r, beard_color.g, beard_color.b) if beard_color is Color else look.hair
	look["number"] = clean_number(raw.get("number", DEFAULT_NUMBER))
	var equipped := {}
	var items: Variant = raw.get("equipped", {})
	if items is Dictionary:
		for id in CATALOG:
			var slot: String = CATALOG[id].slot
			if items.get(slot) == id:
				equipped[slot] = id
	look["equipped"] = equipped
	# Bots (dress_bot()): shirts and uniforms take the team colour as their main colour.
	look["team_items"] = raw.get("team_items") == true
	# Athlete card (style and specialties, game/core/atributos_atleta.gd).
	look["ficha"] = preload("res://game/core/atributos_atleta.gd").clean_ficha(raw.get("ficha", {}))
	return look

static func clean_number(value: Variant) -> int:
	if value is int:
		return clampi(value, MIN_NUMBER, MAX_NUMBER)
	if value is float and is_finite(value):
		return clampi(roundi(value), MIN_NUMBER, MAX_NUMBER)
	if value is String:
		var trimmed := (value as String).strip_edges()
		if trimmed.is_valid_int():
			return clampi(trimmed.to_int(), MIN_NUMBER, MAX_NUMBER)
	return DEFAULT_NUMBER

static func bot_look(index: int, color: Color) -> Dictionary:
	var skin := [Color("#a86846"), Color("#e9ac83"), Color("#85563e"), Color("#d08a60")]
	var look := {"skin": skin[index % skin.size()], "shirt": color, "hair_style": index % 3,
		"number": BOT_NUMBERS[posmod(index, BOT_NUMBERS.size())],
		"height": float(index % 3 - 1) * 0.28, "weight": float(index % 4 - 1) * 0.20}
	return dress_bot(look, "bot_%d" % index)

## Chance of a bot wearing a random shop item in each slot (dress_bot()), in
## draw order. A uniform ("roupa") replaces the shirt and shorts draws, so it
## shows. Shirts and uniforms take the team colour (team_items). "rosto" is left
## out so the friends' faces stay recognisable, "asas" to keep bots sporty.
const BOT_OUTFIT_CHANCE := {"roupa": 0.15, "camisa": 0.85, "calça": 0.8, "meias": 0.5,
	"calçados": 0.85, "cabeça": 0.4, "orelhas": 0.2, "pescoço": 0.3, "braços": 0.3,
	"pernas": 0.2, "pulsos": 0.5, "joelhos": 0.3, "costas": 0.25}

## Returns [param look] wearing random shop items in its empty slots: items
## already equipped (a friend's glasses or chain) and the body, face and hair
## are kept. Items only sold to bots or for one sport are never picked. Shirts
## and uniforms keep the team colour as their main colour. The draw depends
## only on [param key] and [param day] (default: today's local date), so every
## machine of an online match sees the same outfit, and it changes daily.
static func dress_bot(look: Dictionary, key: String, day := "") -> Dictionary:
	var dressed := look.duplicate(true)
	var equipped: Dictionary = (dressed.get("equipped", {}) as Dictionary).duplicate() if dressed.get("equipped") is Dictionary else {}
	if day.is_empty():
		day = Time.get_date_string_from_system()
	var rng := RandomNumberGenerator.new()
	rng.seed = ("%s|%s" % [key, day]).hash()
	for slot in BOT_OUTFIT_CHANCE:
		# Drawn for every slot, even a filled one, so one friend's fixed item
		# does not shift the rest of their outfit.
		var roll := rng.randf()
		var pick := rng.randi()
		if equipped.has(slot) or roll >= float(BOT_OUTFIT_CHANCE[slot]):
			continue
		if slot in ["camisa", "calça"] and equipped.has("roupa"):
			continue
		var choices := bot_outfit_items(slot)
		if not choices.is_empty():
			equipped[slot] = choices[pick % choices.size()]
	dressed["equipped"] = equipped
	dressed["team_items"] = true
	return dressed

## Shop items of [param slot] a bot may wear: sold to players and not tied to
## one sport, in catalog order.
static func bot_outfit_items(slot: String) -> Array[String]:
	var items: Array[String] = []
	for id in CATALOG:
		var item: Dictionary = CATALOG[id]
		if item.slot == slot and not item.get("bots_only", false) and not item.has("sport"):
			items.append(String(id))
	return items

static func preload_body_async() -> void:
	if experimental_model != null:
		return
	var use_reference: bool = ProjectSettings.get_setting("recanto/avatar/corpo", true) and ResourceLoader.exists(BODY_MODEL)
	var model_path := BODY_MODEL if use_reference else EXPERIMENTAL_MODEL
	if ResourceLoader.load_threaded_get_status(model_path) == ResourceLoader.THREAD_LOAD_INVALID_RESOURCE:
		ResourceLoader.load_threaded_request(model_path)

static func _load_body_model(model_path: String) -> PackedScene:
	var status := ResourceLoader.load_threaded_get_status(model_path)
	if status == ResourceLoader.THREAD_LOAD_LOADED or status == ResourceLoader.THREAD_LOAD_IN_PROGRESS:
		var loaded := ResourceLoader.load_threaded_get(model_path) as PackedScene
		if loaded != null:
			return loaded
	return load(model_path) as PackedScene

static func attach(parent: Node3D, source: Dictionary, match_hands := false) -> Node3D:
	if ProjectSettings.get_setting("recanto/avatar/experimental", true):
		var use_reference: bool = ProjectSettings.get_setting("recanto/avatar/corpo", true) and ResourceLoader.exists(BODY_MODEL)
		var model_path := BODY_MODEL if use_reference else EXPERIMENTAL_MODEL
		if experimental_model == null or experimental_model.resource_path != model_path:
			experimental_model = _load_body_model(model_path)
		if experimental_model != null:
			var candidate := experimental_model.instantiate() as Node3D
			var skeletons := candidate.find_children("*", "Skeleton3D", true, false)
			if not skeletons.is_empty():
				var avatar := Node3D.new()
				avatar.name = "SportsAvatar"
				avatar.scale = Vector3.ONE * 0.82
				parent.add_child(avatar)
				avatar.add_child(candidate)
				candidate.scale = Vector3.ONE * 1.72
				if use_reference:
					avatar.set_meta("reference_model", true)
				# Longer arms baked into the model (recanto/avatar/comprimento_braco).
				ARM_LENGTHEN.apply(avatar, skeletons[0] as Skeleton3D)
				var motion := MOTION.new(avatar)
				motion.experimental_skeleton = skeletons[0] as Skeleton3D
				motion.apply_head_proportions()
				avatar.set_meta("motion", motion)
				apply(avatar, source)
				# Procedural body physics after every pose (body_guard.gd) and
				# live cartoon facial expressions (athlete_expression.gd).
				BODY_GUARD.install(avatar, motion)
				EXPRESSION.install(avatar)
				return avatar
			candidate.free()
	return attach_classic(parent, source, match_hands)

static func attach_classic(parent: Node3D, source: Dictionary, match_hands := false) -> Node3D:
	if cached_model == null:
		cached_model = load(MODEL) as PackedScene
		if cached_model == null:
			return null
	var avatar := cached_model.instantiate() as Node3D
	avatar.name = "SportsAvatar"
	avatar.scale = Vector3.ONE * 0.82
	parent.add_child(avatar)
	for child in avatar.find_children("*", "Node3D", true, false):
		if String(child.name).to_lower() in ["cabeça", "cabeca", "cabe_a"]:
			child.scale *= HEAD_SCALE
			child.position.y += HEAD_CLEARANCE
			break
	var neck := avatar.find_child("Pescoço", true, false) as Node3D
	if neck != null:
		neck.scale.y *= 1.19
		neck.position.y += 0.0195
	if match_hands:
		avatar.set_meta("match_hands", true)
	avatar.set_meta("motion", MOTION.new(avatar))
	apply(avatar, source)
	if match_hands:
		for mesh in avatar.find_children("*", "MeshInstance3D", true, false):
			var part := String(mesh.name).to_lower()
			if part.begins_with("mão") or part.begins_with("m_o") or part.begins_with("polegar") or part.begins_with("manga") or part.begins_with("braço") or part.begins_with("bra_o"):
				mesh.hide()
	return avatar

static func replace(parent: Node3D, look: Dictionary) -> void:
	var current := parent.get_node_or_null("SportsAvatar") as Node3D
	if current != null:
		apply(current, look)
	else:
		attach(parent, look, true)

static func _build_catalog() -> Dictionary:
	var catalog := LEGACY_CATALOG.duplicate()
	catalog.merge(SPORTS_UNIFORMS)
	return catalog

static func shirt_color(look: Dictionary) -> Color:
	var equipped: Dictionary = look.equipped
	var kit: Dictionary = CATALOG.get(equipped.get("roupa", ""), {})
	if look.get("team_items", false):
		return look.shirt
	return kit.get("base", look.shirt)

static func apply(avatar: Node3D, source: Dictionary) -> void:
	var motion: MOTION = avatar.get_meta("motion")
	motion.reset_bind()
	var look := clean(source)
	if motion.experimental_skeleton != null:
		avatar.scale = Vector3(1.0 + look.weight * 0.12, 1.0 + look.height * 0.10, 1.0 + look.weight * 0.12) * 0.82
		_apply_experimental(avatar, motion.experimental_skeleton, look)
		ARM_LENGTHEN.bake_meshes(avatar, motion.experimental_skeleton)
		if avatar.has_meta("reference_model"):
			WARDROBE_LAYERS.apply(avatar, motion.experimental_skeleton, worn_parts(look))
		motion.bind(look.height)
		return
	var old := avatar.get_node_or_null("Acessorios")
	if old != null:
		old.free()
	var equipped: Dictionary = look.equipped
	var color := shirt_color(look)
	for mesh in avatar.find_children("*", "MeshInstance3D", true, false):
		var name := String(mesh.name).to_lower()
		_shape(mesh, &"Alto", maxf(0.0, look.height))
		_shape(mesh, &"Baixo", maxf(0.0, -look.height))
		_shape(mesh, &"Porte_robusto", maxf(0.0, look.weight))
		_shape(mesh, &"Porte_esguio", maxf(0.0, -look.weight))
		if name.begins_with("orelha"):
			mesh.scale = _base_scale(mesh) * (1.0 + float(look.ears) * 0.34)
		if name == "sorriso":
			mesh.visible = look.mouth == 0
		if name == "rosto":
			mesh.scale = _base_scale(mesh) * Vector3(1.0 + look.face * 0.10, 1.0 - look.face * 0.065, 1.0)
		if name.begins_with("nariz"):
			mesh.scale = _base_scale(mesh) * (1.0 + look.nose_size * 0.24)
		if name.begins_with("sobrancelha"):
			mesh.scale = _base_scale(mesh) * Vector3(1.0, 1.0 + look.brow_size * 0.35, 1.0)
		if name.begins_with("olho") or name.begins_with("íris") or name.begins_with("pupila") or name.begins_with("brilho"):
			var eye_scale := Vector3.ONE
			if name.begins_with("olho"):
				eye_scale = Vector3(0.94, 1.05, 1.0)
			elif name.begins_with("íris") or name.begins_with("pupila"):
				eye_scale = Vector3(1.12, 1.10, 1.0)
			mesh.scale = _base_scale(mesh) * eye_scale * (1.0 + look.eye_size * 0.16)
		var shoe: String = equipped.get("calçados", "")
		if name.begins_with("tênis") or name.begins_with("tenis"):
			mesh.scale = _base_scale(mesh) * Vector3(1.23, 1.09, 1.07)
			_tint(mesh, {"shoes_gold": Color("#e8a52e"), "shoes_ice": Color("#a7deff")}.get(shoe, color.darkened(0.24)))
		elif name.begins_with("sola"):
			mesh.scale = _base_scale(mesh) * Vector3(1.23, 1.12, 1.08)
			_tint(mesh, IVORY)
		elif name.begins_with("cadar") or name.begins_with("meia") or name in ["gola", "símbolo", "simbolo"]:
			_tint(mesh, IVORY)
		elif name == "cós" or name == "cos":
			_tint(mesh, color.lightened(0.13))
		if name.begins_with("cabelo") or name.begins_with("mecha") or name.begins_with("cacho"):
			mesh.visible = look.hair_style == 1 and name.begins_with("cabelo")
			_tint(mesh, look.hair)
		elif name.begins_with("íris") or name.begins_with("iris"):
			_tint(mesh, look.eyes)
		elif name.begins_with("camiseta"):
			_tint(mesh, color)
		elif name.begins_with("manga"):
			_tint(mesh, color.lightened(0.14))
		elif name.begins_with("perna_short"):
			_tint(mesh, NAVY.lerp(color, 0.18))
		elif name.begins_with("sobrancelha"):
			_tint(mesh, look.brow_color)
		elif name.begins_with("rosto") or name.begins_with("orelha") or name.begins_with("nariz") or name.begins_with("braço") or name.begins_with("bra_o") or name.begins_with("perna") or name.begins_with("mão") or name.begins_with("m_o") or name.begins_with("polegar") or name.begins_with("pesco") or name.begins_with("bochecha") or name == "gola_interna":
			_tint(mesh, look.skin.lightened(0.09) if "interna" in name or "bochecha" in name else look.skin)
	var accessories := Node3D.new()
	accessories.name = "Acessorios"
	avatar.add_child(accessories)
	var head_style := Node3D.new()
	head_style.name = "RostoECabelo"
	accessories.add_child(head_style)
	head_style.scale = HEAD_SCALE
	head_style.position = HEAD_PIVOT * (Vector3.ONE - HEAD_SCALE) + Vector3.UP * HEAD_CLEARANCE
	_add_accessories(accessories, head_style, look)
	_add_hair(head_style, look)
	_add_mouth(head_style, look)
	if not avatar.has_meta("match_hands"):
		_add_preview_wristwear(avatar, accessories, look)
	if avatar.has_meta("match_hands"):
		motion.set_gait_appearance(look.skin, NAVY.lerp(color, 0.18))
	motion.bind(look.height)

static func _apply_experimental(avatar: Node3D, rig: Skeleton3D, look: Dictionary) -> void:
	var old := avatar.get_node_or_null("Acessorios")
	if old != null:
		old.free()
	var gear := Node3D.new()
	gear.name = "Acessorios"
	avatar.add_child(gear)
	# The base body carries its own fitted items: no primitive pieces on top.
	if avatar.has_meta("reference_model"):
		_tint_reference(avatar, gear, look)
		return
	# Build in avatar coordinates, then bind each piece to the joint it follows.
	var head_gear := Node3D.new()
	gear.add_child(head_gear)
	var fitted := look.duplicate(true)
	fitted.height = 0.0
	fitted.weight = 0.0
	_add_accessories(gear, head_gear, fitted)
	# Fit each catalog group in the new athlete's rest coordinates before binding.
	var headwear: String = fitted.equipped.get("cabeça", "")
	for accessory in head_gear.get_children():
		if accessory.position.y >= 1.80:
			var low_band := headwear in ["headband", "visor"]
			var crown_drop := 0.42 if fitted.hair_style in [1, 2] else 0.30
			accessory.position.y -= 0.29 if low_band else crown_drop
			accessory.scale *= Vector3(1.06, 1.0, 1.08)
		else:
			accessory.position.y -= 0.20
			accessory.position.z *= 0.76
			accessory.position.x *= 0.88
	# The reduced reference model keeps its sculpted face and hair: no
	# primitive mouth, scalp, hair cuts, body fillers or atlas shader on top.
	var reference: bool = avatar.has_meta("reference_model")
	if look.mouth != 0 and not reference:
		var mouth := Node3D.new()
		head_gear.add_child(mouth)
		mouth.scale = Vector3(0.70, 0.80, 0.68)
		mouth.position = Vector3(0, 0.076, 0.062)
		_add_mouth(mouth, fitted)
	# The sculpted hair covers the original crown. Fill it with a closed scalp
	# that also serves as the fitting surface for every removable cut.
	var skin: Color = look.skin
	if not reference:
		_oval(head_gear, Vector3(0, 1.34, 0.006), Vector3(0.65, 0.52, 0.65), skin)
	var cut := Node3D.new()
	cut.name = "Penteado"
	head_gear.add_child(cut)
	cut.scale = Vector3(0.90, 0.70, 0.92)
	cut.position = Vector3(0, 0.075, -0.026)
	if fitted.hair_style != 2 and not reference:
		# Seat sparse cuts such as buns and braids on a continuous hair cap.
		var cap_height := 0.34 if fitted.hair_style in [1, 5, 12, 18] else 0.39
		_oval(head_gear, Vector3(0, 1.46, 0.002), Vector3(0.668, cap_height, 0.667), look.hair)
		if fitted.hair_style != 1:
			_add_hair(cut, fitted, false)
	var head := _equipment_bone(rig, gear, "Head")
	head_gear.reparent(head)
	var chest := _equipment_bone(rig, gear, "Chest")
	for piece in gear.get_children():
		if not piece is MeshInstance3D:
			continue
		if piece.position.y < 0.60:
			var knee := "Shin.R" if piece.position.x > 0.0 else "Shin.L"
			piece.position = Vector3(signf(piece.position.x) * 0.165, 0.37, 0.092)
			piece.scale *= Vector3(0.88, 0.85, 0.90)
			piece.reparent(_equipment_bone(rig, gear, knee))
		else:
			piece.position.y = 0.91 + (piece.position.y - 1.05) * 0.85
			piece.position.z *= 0.78
			piece.scale *= 0.88
			piece.reparent(chest)
	if look.equipped.has("pulsos"):
		for suffix in [".L", ".R"]:
			var wrist := Node3D.new()
			_equipment_bone(rig, gear, "Hand" + suffix).add_child(wrist)
			wrist.rotation.z = -0.98 if suffix == ".L" else 0.98
			wrist.position = wrist.basis.y * 0.078
			wrist.scale = Vector3.ONE * 0.52
			add_wristwear(wrist, look)
	var body := Node3D.new()
	body.name = "CorpoBase"
	var inspect_base: bool = avatar.get_meta("inspect_skin_base", false)
	gear.add_child(body)
	var torso := _oval(body, Vector3(0, 0.705, 0), Vector3(0.286, 0.43, 0.207), skin)
	torso.reparent(chest)
	torso.visible = inspect_base
	var hips := _equipment_bone(rig, body, "Hips")
	var pelvis := _oval(body, Vector3(0, 0.493, -0.009), Vector3(0.31, 0.25, 0.213), skin)
	pelvis.reparent(hips)
	pelvis.visible = inspect_base
	for side in [-1.0, 1.0]:
		var suffix := ".R" if side > 0.0 else ".L"
		var thigh := _oval(body, Vector3(side * 0.108, 0.397, -0.014), Vector3(0.137, 0.25, 0.148), skin)
		thigh.reparent(_equipment_bone(rig, body, "Thigh" + suffix))
		thigh.visible = inspect_base
	for part in avatar.find_children("*", "MeshInstance3D", true, false):
		if not is_instance_valid(part) or gear.is_ancestor_of(part) or part.name == "Uniforme" or part.mesh == null:
			continue
		var previous := part.get_node_or_null("Uniforme")
		if previous != null:
			previous.free()
		var uniform := MeshInstance3D.new()
		uniform.name = "Uniforme"
		var clothing := _sculpted_clothing(part.mesh)
		uniform.mesh = clothing.mesh
		uniform.skin = part.skin
		part.add_child(uniform)
		var skeleton := part.get_node_or_null(part.skeleton)
		if skeleton != null:
			uniform.skeleton = uniform.get_path_to(skeleton)
		uniform.visible = not inspect_base
		for surface in part.mesh.get_surface_count():
			var original := part.mesh.surface_get_material(surface) as StandardMaterial3D
			if original == null:
				continue
			var name := original.resource_name
			var tint := Color.WHITE
			if name.begins_with("Recanto_Skin"):
				tint = skin
			elif name.begins_with("Recanto_Hair"):
				tint = look.hair
			elif name.begins_with("Recanto_Eyes"):
				tint = look.eyes
			elif name.begins_with("Recanto_Uniform"):
				tint = _texture_tint(shirt_color(look), Color("#d82e28"))
			elif name.begins_with("Recanto_Shoes"):
				tint = _texture_tint(shoe_color(look), Color("#d82e28"))
			var material := original.duplicate() as StandardMaterial3D
			material.albedo_color *= tint
			if name.begins_with("Recanto_Skin"):
				material.albedo_texture = null
				material.albedo_color = skin
				material.normal_enabled = false
			if original.albedo_texture != null and (name.begins_with("Recanto_Skin") or name.begins_with("Recanto_Hair") or name.begins_with("Recanto_Eyes") or name.begins_with("Material.001") or name.begins_with("Recanto_Uniform") or name.begins_with("Recanto_Mouth")):
				var feature := ShaderMaterial.new()
				feature.shader = preload("res://game/avatar/athlete_face.gdshader")
				feature.set_shader_parameter("atlas", original.albedo_texture)
				feature.set_shader_parameter("skin_surface", name.begins_with("Recanto_Skin"))
				var hair_surface := name.begins_with("Recanto_Hair")
				feature.set_shader_parameter("hair_surface", hair_surface)
				feature.set_shader_parameter("cleanup_crown", name.begins_with("Material.001") or (name.begins_with("Recanto_Mouth") and look.mouth == 0))
				feature.set_shader_parameter("uniform_surface", name.begins_with("Recanto_Uniform"))
				feature.set_shader_parameter("uniform_tint", tint)
				feature.set_shader_parameter("shaved", int(look.hair_style) == 2)
				feature.set_shader_parameter("mouth_surface", name.begins_with("Recanto_Mouth"))
				feature.set_shader_parameter("skin_color", skin)
				feature.set_shader_parameter("eye_tone", look.eyes)
				feature.set_shader_parameter("brow_tone", look.brow_color)
				feature.set_shader_parameter("eye_scale", 1.0 + float(look.eye_size) * 0.16)
				feature.set_shader_parameter("brow_size", float(look.brow_size))
				feature.set_shader_parameter("eye_style", look.eye_style)
				feature.set_shader_parameter("feature_color", look.hair if hair_surface else look.eyes)

				if name.begins_with("Recanto_Uniform") or name.begins_with("Material.001"):
					feature.set_shader_parameter("split_uniform", true)
					feature.set_shader_parameter("inspect_body", inspect_base)
					feature.set_shader_parameter("uniform_tint", _texture_tint(shirt_color(look), Color("#d82e28")))
					var fabric := feature.duplicate() as ShaderMaterial
					fabric.set_shader_parameter("clothing_piece", true)
					var kit: Dictionary = SPORTS_UNIFORMS.get(look.equipped.get("roupa", ""), {})
					if not kit.is_empty():
						fabric.set_shader_parameter("kit_pattern", kit.pattern)
						fabric.set_shader_parameter("kit_base", shirt_color(look))
						fabric.set_shader_parameter("kit_accent", kit.accent)
					fabric.set_shader_parameter("inspect_body", false)
					if clothing.indices.has(surface):
						uniform.set_surface_override_material(clothing.indices[surface], fabric)
				part.set_surface_override_material(surface, feature)
				continue
			material.metallic = 0.0
			material.metallic_texture = null
			material.metallic_specular = 0.24
			part.set_surface_override_material(surface, material)

## HAIR_STYLES index -> cut in game/avatar/cabelos/, modelled on the base body
## (tools/blender/build_cabelos_corpo.py, tools/importar_cabelos_corpo.gd).
## "" is the sculpted afro that ships with the base body (part CabeloAfro).
const REFERENCE_HAIR := ["", "curto_classico", "raspado", "afro_arredondado", "afro_alto", "moicano",
	"topete_lateral", "franja_reta", "chanel", "coque_alto", "rabo_de_cavalo", "trancas_duplas",
	"trancas_rentes", "cachos_curtos", "cachos_compridos", "espetado", "coque_duplo", "franja_diagonal",
	"undercut", "dreads_curtos"]
static var reference_hair_meshes: Dictionary = {}
## Cut shown instead of the sculpted afro under a band (it can open for it).
const BAND_AFRO := "afro_arredondado"
const CLOTH_SHADER := preload("res://game/avatar/chibi/spatial_chibi_cloth.gdshader")
const SCULPT_SHADER := preload("res://game/avatar/spatial_athlete_reference.gdshader")
## Rest positions measured by tools/blender/rig_atleta_corpo.py (Blender axes:
## x, y = back, z = up), used by the cloth shader for the shorts stripe and number.
const BODY_HIP := Vector3(0.0554, -0.0418, 0.365)
const BODY_KNEE := Vector3(0.0826, -0.028, 0.225)
const BODY_SOCK_TOP := 0.165
const JERSEY_NUMBER := "23"
const DEFAULT_NUMBER := 23
const MIN_NUMBER := 0
const MAX_NUMBER := 99
const BOT_NUMBERS := [7, 10, 11, 9, 8, 14, 4, 21, 5, 17, 12, 30]
const JERSEY_INK := Color("#141416")
const JERSEY_TRIM := Color("#f4f2ec")
static var jersey_numbers: Dictionary = {}

## Dresses the base body: drawn face and skin, team jersey/shorts/socks, shoes,
## and the chosen hair cut. Every material reads the profile, so each control
## of the wardrobe changes what is shown.
static func _tint_reference(avatar: Node3D, gear: Node, look: Dictionary) -> void:
	var shown := worn_parts(look)
	_install_head_items(avatar, shown)
	_face_shapes(avatar, look)
	# Hats with a brim line cut the hair above it; bands (visor, headband) do not.
	var headwear: Dictionary = CATALOG.get(look.equipped.get("cabeça", ""), {})
	_reference_hair(avatar, look, headwear.get("hair_clip", []), headwear.get("hair_band", []))
	_reference_beard(avatar.get_meta("motion").experimental_skeleton, look)
	var team := shirt_color(look)
	var kit: Dictionary = CATALOG.get(look.equipped.get("roupa", ""), {})
	var trim: Color = kit.get("accent", JERSEY_TRIM)
	var item_colors := _item_colors(look)
	var outer_hem := _outer_top_hem(avatar, shown)
	var tucked := _waistband_top(avatar, shown)
	for node in avatar.find_children("*", "MeshInstance3D", true, false):
		var part := node as MeshInstance3D
		if gear.is_ancestor_of(part) or part.mesh == null or part.name in [&"CabeloCorte", &"BarbaFios"]:
			continue
		var part_name := String(part.name)
		var piece := ""
		if part_name.begins_with("Item__"):
			piece = part_name.substr(6)
			part.visible = shown.has(piece)
			if not part.visible:
				continue
			if piece in NO_SHADOW_PARTS:
				part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		for surface in part.mesh.get_surface_count():
			var source := part.mesh.surface_get_material(surface) as BaseMaterial3D
			var material: Material = null
			# Blender adds ".001" to repeated material names; only the base name matters.
			var kind := source.resource_name.get_slice(".", 0) if source != null else ""
			match kind:
				"Recanto_Skin":
					material = _reference_face(look)
					_cover_skin(material, avatar, shown)
					for top in YOKE_TOPS:
						if shown.has(top) and not (item_colors.get(top, []) as Array).is_empty():
							material.set_shader_parameter("yoke_on", 1.0)
							material.set_shader_parameter("yoke_color", item_colors[top][0])
					# Panel sneakers: the foot under them takes the lining's color.
					for shoe in PANEL_SHOES:
						if shown.has(shoe):
							material.set_shader_parameter("lining_below", SHOE_TOPS[shoe] + LINING_ABOVE_COLLAR)
					for shoe in FOOT_TUCKS:
						if shown.has(shoe):
							material.set_shader_parameter("foot_tuck_below", FOOT_TUCKS[shoe])
					# The sandal brings its own bare foot: the body's stops inside it.
					if shown.has("sandal_sinuca"):
						material.set_shader_parameter("foot_cut_below", SANDAL_FOOT_CUT)
					if shown.has("shoes_low") and not shown.has("shoes_high"):
						material.set_shader_parameter("lining_below", LOW_SHOE_SOCK_LINE)
						material.set_shader_parameter("lining_color", trim)
					if avatar.has_meta("expression"):
						var expr_ctrl: Node = avatar.get_meta("expression")
						if is_instance_valid(expr_ctrl):
							expr_ctrl.call("bind_face_material", material)
				"Recanto_Socks":
					material = _cloth(2, team, trim)
					material.set_shader_parameter("sock_top", SOCK_TOPS.get(piece, BODY_SOCK_TOP))
					# The sock shows from the top of the shoes worn (high by default).
					var worn_shoe := "shoes_high"
					for shoe in SHOE_TOPS:
						if shown.has(shoe) and SHOE_TOPS[shoe] < SHOE_TOPS[worn_shoe]:
							worn_shoe = shoe
					material.set_shader_parameter("sock_hidden_below", SHOE_TOPS[worn_shoe])
					# The low shoe's padded lip sits close round the ankle: the
					# sock stops just over it and the foot below takes its color.
					if worn_shoe == "shoes_low":
						material.set_shader_parameter("sock_hidden_below", LOW_SHOE_SOCK_LINE)
					var wearing_long_pants := false
					for lp in WARDROBE_LAYERS.LONG_PANTS:
						if shown.has(lp):
							wearing_long_pants = true
							break
					if wearing_long_pants:
						material.set_shader_parameter("sock_hidden_above", 0.112)
				"Recanto_Uniform":
					var top := piece.begins_with("top_")
					material = _cloth(0 if top else 1, team if top else kit.get("shorts", team), trim)
					# Futebol kits: stripes or hoops on the jersey.
					if top and int(kit.get("jersey_pattern", 0)) > 0:
						material.set_shader_parameter("jersey_pattern", int(kit.jersey_pattern))
						material.set_shader_parameter("pattern_color", kit.get("stripe", trim))
					material.set_shader_parameter("hip_joint", BODY_HIP)
					material.set_shader_parameter("knee_joint", BODY_KNEE)
					if not top and outer_hem < 10.0:
						# The outer top hangs lower on the athletic build (athlete_build.gd).
						material.set_shader_parameter("outer_hem", outer_hem)
						material.set_shader_parameter("outer_tuck", outer_hem + BUILD.hem_drop(outer_hem))
					if top and piece != "top_hoodie" and tucked > -10.0:
						material.set_shader_parameter("outer_waistband", tucked)
					if piece.begins_with("top_"):
						material.set_shader_parameter("folded_collar", piece == "top_polo")
						material.set_shader_parameter("strap_top", 1.0 if piece == "top_tank" else 0.0)
						material.set_shader_parameter("number_texture", _jersey_number(str(clean_number(look.get("number", DEFAULT_NUMBER)))))
						material.set_shader_parameter("number_ink", JERSEY_INK)
						material.set_shader_parameter("number_outline", JERSEY_TRIM)
					material.set_shader_parameter("number_center", Vector2(0.0, 0.49 if piece == "top_polo" else 0.515))
					material.set_shader_parameter("number_size", Vector2(0.128, 0.102))
					material.set_shader_parameter("number_front_y", -0.05)
				"Recanto_Shoes", "Recanto_Hair":
					material = ShaderMaterial.new()
					material.shader = SCULPT_SHADER
					material.set_shader_parameter("albedo_texture", source.albedo_texture)
					material.set_shader_parameter("normal_texture", source.normal_texture)
					material.set_shader_parameter("roughness_texture", source.roughness_texture)
					material.set_shader_parameter("part", 2 if kind == "Recanto_Shoes" else 1)
					material.set_shader_parameter("shoe_tone", shoe_color(look))
					material.set_shader_parameter("hair_tone", look.hair)
				"Item_A", "Item_B", "Item_C", "Item_D", "Item_E":
					material = _item_finish(kind.right(1), item_colors.get(piece, []))
					# Seams and stitching baked in the rebuilt items' vertex colors.
					material.vertex_color_use_as_albedo = (part.mesh.surface_get_format(surface) & Mesh.ARRAY_FORMAT_COLOR) != 0
				"Sinuca_Foot":
					# The foot in the sandal is drawn as the body's own skin
					# (same toon shader and tone), with no face, hair or blush.
					material = _reference_face(look)
					material.set_shader_parameter("hair_cap", 0.0)
					material.set_shader_parameter("blush_strength", 0.0)
					material.set_shader_parameter("face_min_height", 1000.0)
					material.set_shader_parameter("yoke_on", 0.0)
					_sink_foot_rim(part, surface)
				"Item_P":
					material = _panel_material(item_colors.get(piece, []), piece)
			if material != null:
				part.set_surface_override_material(surface, material)

## Tops whose neck hole reaches the shoulders: the skin left bare there is
## drawn as their cloth (spatial_athlete_face.gdshader, yoke_*).
const YOKE_TOPS := ["top_sinuca_torneio", "top_sinuca_casual", "top_sinuca_street",
	"top_natal_papai", "top_natal_pinheiro", "top_natal_sueter"]

## The sandal's foot (surface Sinuca_Foot) ends in an open rim round the
## ankle: its top band, from FOOT_RIM_FROM up (mesh height), sinks this deep
## into itself so the rim goes inside the leg and the leg's skin hides it
## (no jagged edge where the two meet).
const FOOT_RIM_FROM := 0.055
## Rest height (m) under which the body's own foot is not drawn in sandals.
const SANDAL_FOOT_CUT := 0.06
const FOOT_RIM_SINK := 0.007
static var _sunk_feet := {}

static func _sink_foot_rim(part: MeshInstance3D, foot_surface: int) -> void:
	var original := part.mesh as ArrayMesh
	if original == null:
		return
	if _sunk_feet.values().has(original):
		return
	var key := original.get_instance_id()
	if not _sunk_feet.has(key):
		var result := ArrayMesh.new()
		result.blend_shape_mode = original.blend_shape_mode
		for shape in original.get_blend_shape_count():
			result.add_blend_shape(original.get_blend_shape_name(shape))
		for surface in original.get_surface_count():
			var arrays := original.surface_get_arrays(surface)
			if surface == foot_surface and arrays[Mesh.ARRAY_NORMAL] != null:
				var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
				var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
				var top := -INF
				for vertex in vertices:
					top = maxf(top, vertex.y)
				for v in vertices.size():
					var sink := smoothstep(FOOT_RIM_FROM, top, vertices[v].y)
					vertices[v] -= normals[v] * FOOT_RIM_SINK * sink
				arrays[Mesh.ARRAY_VERTEX] = vertices
			var flags := original.surface_get_format(surface) & Mesh.ARRAY_FLAG_USE_8_BONE_WEIGHTS
			result.add_surface_from_arrays(original.surface_get_primitive_type(surface), arrays, original.surface_get_blend_shape_arrays(surface), {}, flags)
			result.surface_set_material(surface, original.surface_get_material(surface))
			result.surface_set_name(surface, original.surface_get_name(surface))
		result.custom_aabb = original.custom_aabb
		_sunk_feet[key] = result
	part.mesh = _sunk_feet[key]

## Sneakers built in panels (tools/blender/build_roupas.py and the sport
## sets): open shells round the foot, with gaps at the collar.
const PANEL_SHOES := ["shoes_court", "shoes_retro", "shoes_runner", "shoes_cleats", "shoes_golf"]
## How far over the shoe's collar (m) the foot is drawn as its lining (the
## sock covers it from there up).
const LINING_ABOVE_COLLAR := 0.02
## Sculpted sneakers whose leather sits close to the foot: up to this height (m)
## the foot is drawn slightly inside itself so it never pokes through
## (spatial_athlete_face.gdshader, foot_tuck_below).
const FOOT_TUCKS := {"shoes_high": 0.09, "shoes_low": 0.07}
## Under shoes_low the sock is drawn from this height (m), just over the padded
## lip, and the foot below it in the sock's color (no sock cloth crosses the lip).
const LOW_SHOE_SOCK_LINE := 0.073

## Rest height (m) up to which each kind of top hides the trunk's skin: under
## the neck hole with sleeves, under the armholes without.
const TRUNK_SLEEVED := 0.56
const TRUNK_SLEEVELESS := 0.47
## Shirts worn open over the chest hide it only up to here.
const TRUNK_OPEN := {"top_sinuca": 0.45}
## A top reaching at least this far down the arm (1 = elbow) has sleeves.
const SLEEVE_FROM := 0.25
## Distance (m) from the neck's axis where the sleeved tops start covering the
## shoulders: coats close round the neck, shirts have wider neck holes.
const NECK_COAT := 0.050
const NECK_SHIRT := 0.058
const NECK_OPEN := 0.11
## Cuffs end at the wrist: what hangs past it never counts the hand as covered.
const SLEEVE_FULL := 2.1

## Tells the skin which parts of it the worn clothes cover, so it stays inside
## them in any pose (spatial_athlete_face.gdshader, group "covered").
static func _cover_skin(material: ShaderMaterial, avatar: Node3D, shown: Dictionary) -> void:
	for piece: String in shown:
		var is_top := piece.begins_with("top_")
		if not is_top and not (piece.begins_with("bottom_") or piece.begins_with("pants_") or piece.begins_with("shorts_")):
			continue
		var part := avatar.find_child("Item__" + piece, true, false) as MeshInstance3D
		if part == null or part.mesh == null:
			continue
		var reach := _cloth_reach(ARM_LENGTHEN.sculpt_mesh(part))
		if not is_top:
			material.set_shader_parameter("cover_leg", reach.low)
			continue
		var sleeved: bool = reach.sleeve > SLEEVE_FROM
		material.set_shader_parameter("cover_arm", reach.sleeve if sleeved else -1.0)
		if sleeved:
			material.set_shader_parameter("cover_neck", NECK_COAT if piece in WARDROBE_LAYERS.COATS and not piece in YOKE_TOPS else (NECK_OPEN if TRUNK_OPEN.has(piece) or piece in YOKE_TOPS else NECK_SHIRT))
		material.set_shader_parameter("cover_trunk", Vector2(reach.low, TRUNK_OPEN.get(piece, TRUNK_SLEEVED if sleeved else TRUNK_SLEEVELESS)))

static var _reach_cache := {}

## How far the sculpted garment [param mesh] goes: {"low": rest height of its
## lowest edge on the trunk or legs, "sleeve": end of its sleeves along the arm
## (0 shoulder, 1 elbow, 2 wrist)}. Cached per mesh.
static func _cloth_reach(mesh: Mesh) -> Dictionary:
	var key := mesh.get_instance_id()
	if _reach_cache.has(key):
		return _reach_cache[key]
	var low := 10.0
	var sleeve := 0.0
	for surface in mesh.get_surface_count():
		for point: Vector3 in mesh.surface_get_arrays(surface)[Mesh.ARRAY_VERTEX]:
			var p := Vector3(absf(point.x), point.y, point.z)
			if p.x < 0.135 or p.y < 0.36:
				low = minf(low, p.y)
			else:
				sleeve = maxf(sleeve, minf(BUILD.along_arm(p), SLEEVE_FULL))
	var reach := {"low": low, "sleeve": sleeve}
	_reach_cache[key] = reach
	return reach

## Height of the torso hem of any worn outer top (excluding sleeves that hang below it).
static func _outer_top_hem(avatar: Node3D, shown: Dictionary) -> float:
	for node in avatar.find_children("Item__top_*", "MeshInstance3D", true, false):
		var top := node as MeshInstance3D
		var piece := String(top.name).substr(6)
		if not shown.has(piece) or top.mesh == null or top.mesh.get_surface_count() == 0:
			continue
		if not (piece in WARDROBE_LAYERS.OUTER_TOPS):
			var source := top.mesh.surface_get_material(0)
			if source == null or not source.resource_name.begins_with("Item_P"):
				continue
		if top.has_meta("torso_hem_rest"):
			return float(top.get_meta("torso_hem_rest"))
		var hem := 10.0
		for surface in top.mesh.get_surface_count():
			for point: Vector3 in ARM_LENGTHEN.sculpt_mesh(top).surface_get_arrays(surface)[Mesh.ARRAY_VERTEX]:
				if absf(point.x) < 0.09:
					hem = minf(hem, point.y)
		top.set_meta("torso_hem_rest", hem)
		return hem
	return 10.0

## The rest height (m) a little under the top of worn pants or long shorts,
## where a fitted jersey tucks in; -10 without them.
static func _waistband_top(avatar: Node3D, shown: Dictionary) -> float:
	for pattern in ["Item__pants_*", "Item__shorts_*"]:
		for node in avatar.find_children(pattern, "MeshInstance3D", true, false):
			var bottom := node as MeshInstance3D
			var piece := String(bottom.name).substr(6)
			if not shown.has(piece) or bottom.mesh == null or bottom.mesh.get_surface_count() == 0:
				continue
			var source := bottom.mesh.surface_get_material(0)
			if source == null:
				continue
			var rname := source.resource_name
			if not (rname.begins_with("Item_P") or rname.begins_with("Item_")):
				continue
			return ARM_LENGTHEN.sculpt_mesh(bottom).get_aabb().end.y - WAISTBAND_TUCK
	return -10.0

## Begin the tuck slightly below the top to account for a curved waistband.
const WAISTBAND_TUCK := 0.008

## Face shape, ear size and nose size sliders (-1..1) drive the base body's
## shape keys (tools/blender/rig_atleta_corpo.py, add_face_shapes) and the
## matching blend shapes baked on head/face/ear accessories (head_item_fit.gd).
static func _face_shapes(avatar: Node3D, look: Dictionary) -> void:
	for node in avatar.find_children("Corpo", "MeshInstance3D", true, false):
		var body := node as MeshInstance3D
		var face := float(look.face)
		var ears := float(look.ears)
		_shape(body, &"Rosto_Largo", maxf(0.0, face))
		_shape(body, &"Rosto_Fino", maxf(0.0, -face))
		_shape(body, &"Orelha_Grande", maxf(0.0, ears))
		_shape(body, &"Orelha_Pequena", maxf(0.0, -ears))
		# The nose is half out by default: the slider makes it smaller or bigger.
		_shape(body, &"Nariz", 0.5 + float(look.nose_size) * 0.5)
	for node in avatar.find_children("Item__*", "MeshInstance3D", true, false):
		var item_mesh := node as MeshInstance3D
		var piece := String(item_mesh.name).substr(6)
		if HEAD_FIT.supports(piece):
			HEAD_FIT.apply_shapes(item_mesh, look)

## Mesh parts worn for a look: each equipped item's part, plus the free basics
## for empty clothing slots.
static func worn_parts(look: Dictionary) -> Dictionary:
	var parts := {}
	for slot in DEFAULT_PARTS:
		parts[DEFAULT_PARTS[slot]] = true
	# A kit may bring its own top (futebol: short sleeves) when no shirt is worn.
	var kit: Dictionary = CATALOG.get(look.equipped.get("roupa", ""), {})
	if kit.has("top") and not look.equipped.has("camisa"):
		parts.erase(DEFAULT_PARTS.camisa)
		parts[kit.top] = true
	for slot in look.equipped:
		var item: Dictionary = CATALOG.get(look.equipped[slot], {})
		var part: String = item.get("part", "")
		if part.is_empty():
			continue
		if DEFAULT_PARTS.has(slot):
			parts.erase(DEFAULT_PARTS[slot])
		parts[part] = true
	if parts.has("sandal_sinuca"):
		for id in [DEFAULT_PARTS.meias, "socks_low", "socks_knee"]:
			parts.erase(id)
	# Compression arm/leg sleeves live underneath full sleeves or long pants:
	# hide them when completely covered so they never z-fight through outer cloth.
	for top_part in WARDROBE_LAYERS.LONG_SLEEVES:
		if parts.has(top_part):
			parts.erase("sleeve_arm")
			break
	for pant_part in WARDROBE_LAYERS.LONG_PANTS:
		if parts.has(pant_part):
			parts.erase("leg_sleeve")
			break
	return parts

## Look displayed while trying on [param preview_id] in the shop or inventory:
## temporarily clears or adjusts equipped slots that would cover or cancel the
## previewed item (for example an equipped shirt/shorts hiding a uniform, long
## sleeves hiding an arm sleeve, long pants hiding a leg sleeve or socks, or
## sandals/high shoes hiding socks).
static func preview_look(source: Dictionary, preview_id: String) -> Dictionary:
	var displayed: Dictionary = source.duplicate(true)
	if preview_id.is_empty() or not CATALOG.has(preview_id):
		return displayed
	var equipped: Dictionary = displayed.get("equipped", {}) if displayed.get("equipped") is Dictionary else {}
	displayed["equipped"] = equipped
	var item: Dictionary = CATALOG[preview_id]
	var slot := String(item.slot)
	var part := String(item.get("part", ""))
	equipped[slot] = preview_id
	_clear_hidden_conflicts(equipped, slot, part)
	if slot == "meias":
		var pants_part := String(CATALOG.get(equipped.get("calça", ""), {}).get("part", ""))
		if pants_part in WARDROBE_LAYERS.LONG_PANTS:
			equipped.erase("calça")
		var shoe_part := String(CATALOG.get(equipped.get("calçados", ""), {}).get("part", DEFAULT_PARTS.calçados))
		if SOCK_TOPS.has(part) and SHOE_TOPS.get(shoe_part, 0.0) >= float(SOCK_TOPS[part]):
			equipped["calçados"] = "shoes_low"
	return displayed

## Returns an updated equipped dictionary after toggling [param id]: equipping
## an item clears mutually exclusive slots that would otherwise leave it hidden.
static func equip_item(equipped: Dictionary, id: String) -> Dictionary:
	var updated := equipped.duplicate(true)
	if not CATALOG.has(id):
		return updated
	var item: Dictionary = CATALOG[id]
	var slot := String(item.slot)
	if updated.get(slot) == id:
		updated.erase(slot)
		return updated
	updated[slot] = id
	_clear_hidden_conflicts(updated, slot, String(item.get("part", "")))
	return updated

static func _clear_hidden_conflicts(equipped: Dictionary, slot: String, part: String) -> void:
	if slot == "roupa":
		equipped.erase("camisa")
		equipped.erase("calça")
	elif slot == "meias":
		if String(CATALOG.get(equipped.get("calçados", ""), {}).get("part", "")) == "sandal_sinuca":
			equipped.erase("calçados")
	elif part == "sandal_sinuca":
		equipped.erase("meias")
	elif part == "sleeve_arm":
		if String(CATALOG.get(equipped.get("camisa", ""), {}).get("part", "")) in WARDROBE_LAYERS.LONG_SLEEVES:
			equipped.erase("camisa")
	elif part == "leg_sleeve":
		if String(CATALOG.get(equipped.get("calça", ""), {}).get("part", "")) in WARDROBE_LAYERS.LONG_PANTS:
			equipped.erase("calça")

## Colors of each worn accessory part, from its catalog entry.
static func _item_colors(look: Dictionary) -> Dictionary:
	var out := {}
	for slot in look.equipped:
		var item: Dictionary = CATALOG.get(look.equipped[slot], {})
		if item.has("part") and item.has("colors"):
			var colors: Array = item.colors
			if slot == "camisa" and look.get("team_items", false):
				colors = colors.duplicate()
				colors[0] = look.shirt
			out[item.part] = colors
	return out

## Pieces rebuilt or added outside the base body, each a list of
## part -> bone(s) and a folder of meshes: the head and face items
## (tools/importar_itens_cabeca.gd: one bone each) and the streetwear
## clothing and sneakers (tools/importar_roupas.gd: the bones each vertex
## follows, in the order of its bone indices).
const PIECE_SETS := [["res://game/avatar/itens/itens.json", "res://game/avatar/itens"],
	["res://game/avatar/roupas/roupas.json", "res://game/avatar/roupas"],
	["res://game/avatar/futebol/futebol.json", "res://game/avatar/futebol"],
	["res://game/avatar/golfe/golfe.json", "res://game/avatar/golfe"],
	# The uniform's sleeved jerseys with a crew neck, in place of the body's.
	["res://game/avatar/golas/golas.json", "res://game/avatar/golas"],
	["res://game/avatar/sinuca/sinuca.json", "res://game/avatar/sinuca"],
	["res://game/avatar/natal/natal.json", "res://game/avatar/natal"],
	["res://game/avatar/relogios/relogios.json", "res://game/avatar/relogios"],
	["res://game/avatar/modernos/modernos.json", "res://game/avatar/modernos"]]
static var piece_bones: Dictionary = {}
static var piece_meshes: Dictionary = {}

## Puts only the worn pieces on the base body on demand (lazy-loaded per part):
## a part the body already has (Item__<part>) takes the new mesh once; a new one
## gets its own node. Meshes stay cached globally in piece_meshes.
static func _install_head_items(avatar: Node3D, parts: Dictionary = {}) -> void:
	if piece_bones.is_empty():
		for entry in PIECE_SETS:
			var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(entry[0])) if FileAccess.file_exists(entry[0]) else null
			if parsed is Dictionary:
				for part in parsed:
					piece_bones[part] = [parsed[part] if parsed[part] is Array else [parsed[part]], entry[1]]
		if piece_bones.is_empty():
			piece_bones[""] = [[], ""]
	var rig: Skeleton3D = avatar.get_meta("motion").experimental_skeleton
	if rig == null:
		return
	var targets: Array = parts.keys() if not parts.is_empty() else piece_bones.keys()
	var installed: Dictionary = rig.get_meta("installed_pieces", {})
	for part_raw in targets:
		var part := String(part_raw)
		if part.is_empty() or installed.has(part) or not piece_bones.has(part):
			continue
		var bones: Array = piece_bones[part][0]
		if bones.is_empty():
			continue
		if not piece_meshes.has(part):
			var raw_mesh := load("%s/%s.res" % [piece_bones[part][1], part]) as Mesh
			piece_meshes[part] = HEAD_FIT.fitted_mesh(part, raw_mesh)
		var mesh := piece_meshes[part] as Mesh
		if mesh == null:
			continue
		var skin := Skin.new()
		var missing := false
		for name in bones:
			var bone := rig.find_bone(String(name))
			if bone < 0:
				missing = true
				break
			skin.add_named_bind(String(name), ARM_LENGTHEN.sculpt_rest(rig, bone).affine_inverse())
		if missing:
			continue
		var node := avatar.find_child("Item__" + part, true, false) as MeshInstance3D
		if node == null:
			node = MeshInstance3D.new()
			node.name = "Item__" + part
			rig.add_child(node)
			node.skeleton = node.get_path_to(rig)
		node.mesh = mesh
		node.skin = skin
		if node.has_meta("arm_baked"):
			node.remove_meta("arm_baked")
			node.remove_meta("sculpt_mesh")
		node.visible = false
		installed[part] = true
	rig.set_meta("installed_pieces", installed)

const PANEL_SHADER := preload("res://game/avatar/spatial_item_panels.gdshader")
## Parts whose first color is a satin shell (lower roughness).
const SATIN_PARTS := ["top_puffer", "backpack_tech"]
## Parts whose third color is glossy (patent leather overlays, metal pulls).
const GLOSSY_THIRD := {"top_bomber": 1.0, "top_varsity": 1.0, "top_puffer": 1.0, "top_windbreaker": 1.0, "shoes_retro": 0.5,
	"top_colete_tech": 0.9, "top_jaqueta_track": 0.9, "shorts_tech": 0.85, "backpack_tech": 0.9,
	"chain": 1.0, "whistle": 1.0, "skateboard": 0.9, "racket_back": 0.6, "top_hoodie": 0.5}

## Material of the clothing and sneakers in color panels
## (spatial_item_panels.gdshader): the item's first, second and last colors.
static func _panel_material(colors: Array, part: String) -> ShaderMaterial:
	var pick := func(index: int) -> Color:
		return colors[clampi(index, 0, colors.size() - 1)] if not colors.is_empty() else Color("#8890aa")
	var material := ShaderMaterial.new()
	material.shader = PANEL_SHADER
	material.set_shader_parameter("color_a", pick.call(0))
	material.set_shader_parameter("color_b", pick.call(1))
	material.set_shader_parameter("color_c", pick.call(colors.size() - 1))
	material.set_shader_parameter("roughness_a", 0.3 if part in SATIN_PARTS else 0.62)
	material.set_shader_parameter("gloss_c", float(GLOSSY_THIRD.get(part, 0.0)))
	return material

## Material of an item surface: A first color, B second, C metal (last
## color), D satin (first color), E lens (dark tinted glass, second color).
## The meshes' vertex colors darken seams and stitching.
static func _item_finish(kind: String, colors: Array) -> StandardMaterial3D:
	var pick := func(index: int) -> Color:
		return colors[clampi(index, 0, colors.size() - 1)] if not colors.is_empty() else Color("#8890aa")
	var material: StandardMaterial3D
	match kind:
		"B":
			material = _item_material(pick.call(1))
		"C":
			material = _item_material(pick.call(colors.size() - 1), true)
		"D":
			material = _item_material(pick.call(0))
			material.roughness = 0.32
			material.metallic_specular = 0.75
		"E":
			# Mirrored / tinted glass: the lens color, a little darker, glossy.
			material = _item_material(pick.call(1).darkened(0.25), true)
			material.metallic = 0.55
			material.roughness = 0.06
			# A see-through lens colour (alpha < 1): clear prescription glass.
			if pick.call(1).a < 0.99:
				material.albedo_color = pick.call(1)
				material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
				material.metallic = 0.1
		_:
			material = _item_material(pick.call(0))
	return material

static func _item_material(color: Color, glossy := false) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.roughness = 0.18 if glossy else 0.6
	material.metallic = 0.35 if glossy else 0.0
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	return material

static func _cloth(piece: int, base: Color, trim: Color) -> ShaderMaterial:
	var material := ShaderMaterial.new()
	material.shader = CLOTH_SHADER
	material.set_shader_parameter("piece", piece)
	material.set_shader_parameter("base_color", base)
	material.set_shader_parameter("trim_color", trim)
	return material

## Bake two coverage channels (red: entire print, green: digit fill).
static func _jersey_number(text: String) -> Texture2D:
	if jersey_numbers.has(text):
		return jersey_numbers[text]
	if jersey_numbers.size() >= 32:
		jersey_numbers.erase(jersey_numbers.keys()[0])
	var blank := Image.create_empty(1, 1, false, Image.FORMAT_RGBA8)
	blank.fill(Color.BLACK)
	var texture := ImageTexture.create_from_image(blank)
	jersey_numbers[text] = texture
	if DisplayServer.get_name() != "headless":
		_bake_jersey_number.call_deferred(text, texture)
	return texture


static func _bake_jersey_number(text: String, texture: ImageTexture) -> void:
	var tree := Engine.get_main_loop() as SceneTree
	if tree == null:
		return
	var viewport := SubViewport.new()
	viewport.name = "NumeroCamiseta"
	viewport.size = Vector2i(512, 416)
	viewport.render_target_update_mode = SubViewport.UPDATE_ONCE
	var background := ColorRect.new()
	background.size = Vector2(viewport.size)
	background.color = Color.BLACK
	viewport.add_child(background)
	var label := Label.new()
	label.text = text
	label.size = Vector2(viewport.size)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.add_theme_font_override("font", preload("res://game/fonts/VarsityTeam-Bold.otf"))
	label.add_theme_font_size_override("font_size", 330)
	label.add_theme_color_override("font_color", Color.WHITE)
	label.add_theme_color_override("font_outline_color", Color.RED)
	label.add_theme_constant_override("outline_size", 27)
	viewport.add_child(label)
	tree.root.add_child(viewport)
	await RenderingServer.frame_post_draw
	var image := viewport.get_texture().get_image()
	if image != null and not image.is_empty():
		image.convert(Image.FORMAT_RGBA8)
		image.generate_mipmaps()
		texture.set_image(image)
	viewport.queue_free()

## Skin with the eyes, brows, mouth and hair cap drawn on it (spatial_athlete_face.gdshader).
static func _reference_face(look: Dictionary) -> ShaderMaterial:
	var material := ShaderMaterial.new()
	material.shader = preload("res://game/avatar/spatial_athlete_face.gdshader")
	material.set_shader_parameter("skin_tone", look.skin)
	material.set_shader_parameter("eye_color", look.eyes)
	material.set_shader_parameter("brow_color", look.brow_color)
	material.set_shader_parameter("eye_style", look.eye_style)
	material.set_shader_parameter("mouth_style", look.mouth)
	material.set_shader_parameter("brow_style", look.brow_style)
	material.set_shader_parameter("eye_size", 1.0 + float(look.eye_size) * 0.25)
	material.set_shader_parameter("brow_size", 1.0 + float(look.brow_size) * 0.35)
	material.set_shader_parameter("hair_cap", 1.0)
	material.set_shader_parameter("hair_color", look.hair)
	# Under a hat the forehead's hair-colored scalp would be a dark streak
	# between the (cut) fringe and the brim: the hairline goes up under it.
	var clip: Array = CATALOG.get(look.get("equipped", {}).get("cabeça", ""), {}).get("hair_clip", [])
	if not clip.is_empty():
		material.set_shader_parameter("hairline", Vector3(float(clip[0]) + 0.02, 0.925, 0.76))
	return material

static func _reference_beard(rig: Skeleton3D, look: Dictionary) -> void:
	var beard := rig.get_node_or_null("BarbaFios") as MeshInstance3D
	var cut: String = BEARD_MESHES[look.beard]
	if cut.is_empty():
		if beard != null:
			beard.hide()
		return
	if beard == null:
		var head := rig.find_bone("Head")
		if head < 0:
			return
		beard = MeshInstance3D.new()
		beard.name = "BarbaFios"
		beard.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		rig.add_child(beard)
		beard.skeleton = beard.get_path_to(rig)
		var hair_material := ShaderMaterial.new()
		hair_material.shader = preload("res://game/avatar/spatial_athlete_hair.gdshader")
		beard.material_override = hair_material
	if beard.get_meta("beard_cut", "") != cut:
		# A new cut comes sculpted: its own bind, to be baked like the first one
		# (arm_lengthen.gd), or it would keep the big chibi head's size.
		beard.mesh = load("res://game/avatar/barbas/%s.res" % cut)
		beard.skin = Skin.new()
		beard.skin.add_named_bind("Head", ARM_LENGTHEN.sculpt_rest(rig, rig.find_bone("Head")).affine_inverse())
		for baked: StringName in [&"arm_baked", &"sculpt_mesh"]:
			beard.remove_meta(baked)
		beard.set_meta("beard_cut", cut)
	if beard.mesh == null:
		return
	var material := beard.material_override as ShaderMaterial
	material.set_shader_parameter("hair_color", look.beard_color)
	material.set_shader_parameter("roughness_value", 0.62)
	_shape(beard, &"Rosto_Largo", maxf(0.0, look.face))
	_shape(beard, &"Rosto_Fino", maxf(0.0, -look.face))
	_shape(beard, &"Nariz", 0.5 + float(look.nose_size) * 0.5)
	beard.show()

## Shows the chosen cut: the sculpted afro, or a fitted cut skinned to the Head bone.
## Shows the chosen cut. Hats ([param clip]: brim line at the forehead and
## the nape) cut the hair above their brim; a band ([param band]: bottom
## line front/back, top line front/back) opens the hair where it goes round,
## so the band shows over any cut, the hair puffing above and below it.
static func _reference_hair(avatar: Node3D, look: Dictionary, clip: Array = [], band: Array = []) -> void:
	var rig: Skeleton3D = avatar.get_meta("motion").experimental_skeleton
	var previous := rig.get_node_or_null("CabeloCorte")
	if previous != null:
		# Detach now, free at frame end: the renderer may still reference it.
		rig.remove_child(previous)
		previous.queue_free()
	var cut: String = REFERENCE_HAIR[clampi(int(look.hair_style), 0, REFERENCE_HAIR.size() - 1)]
	# "Volumoso clássico" always uses the rounded afro cut, with or without a
	# head item, so it looks the same whatever is worn (the cut opens for bands
	# and is cut at a hat's brim like the others). The base body's sculpted
	# afro is never shown.
	if cut.is_empty():
		cut = BAND_AFRO
	for part in avatar.find_children("CabeloAfro", "MeshInstance3D", true, false):
		part.visible = false
	if cut.is_empty():
		return
	if not reference_hair_meshes.has(cut):
		reference_hair_meshes[cut] = load("res://game/avatar/cabelos/%s.res" % cut)
	var mesh := reference_hair_meshes[cut] as Mesh
	if mesh == null:
		return
	var hair := MeshInstance3D.new()
	hair.name = "CabeloCorte"
	hair.mesh = mesh
	rig.add_child(hair)
	hair.skeleton = hair.get_path_to(rig)
	# The fitted vertices are in skeleton space and weighted to bone 0 = Head.
	var skin := Skin.new()
	skin.add_named_bind("Head", ARM_LENGTHEN.sculpt_rest(rig, rig.find_bone("Head")).affine_inverse())
	hair.skin = skin
	var material := ShaderMaterial.new()
	material.shader = preload("res://game/avatar/spatial_athlete_hair.gdshader")
	material.set_shader_parameter("hair_color", look.hair)
	material.set_shader_parameter("clip_on", 0.0 if clip.is_empty() else 1.0)
	if not clip.is_empty():
		material.set_shader_parameter("clip_heights", Vector2(clip[0], clip[1]))
		# Optional third value: how steeply the line drops away from the head
		# (a wide drooping brim more than a beanie's cuff).
		if clip.size() > 2:
			material.set_shader_parameter("clip_drop", float(clip[2]))
	material.set_shader_parameter("band_on", 0.0 if band.is_empty() else 1.0)
	if not band.is_empty():
		material.set_shader_parameter("band_low", Vector2(band[0], band[1]))
		material.set_shader_parameter("band_high", Vector2(band[2], band[3]))
	for surface in mesh.get_surface_count():
		hair.set_surface_override_material(surface, material)

# Reuse the sculpt's original vertices, UVs and skin weights for the garment.
static func _sculpted_clothing(source: Mesh) -> Dictionary:
	if clothing_meshes.has(source):
		return clothing_meshes[source]
	var cloth := ArrayMesh.new()
	cloth.resource_name = "Uniforme do atleta esculpido"
	var indices := {}
	for surface in source.get_surface_count():
		var material := source.surface_get_material(surface)
		if material == null:
			continue
		var label := material.resource_name
		if not label.begins_with("Recanto_Uniform") and not label.begins_with("Material.001"):
			continue
		var arrays := source.surface_get_arrays(surface)
		indices[surface] = cloth.get_surface_count()
		cloth.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	var result := {"mesh": cloth, "indices": indices}
	clothing_meshes[source] = result
	return result

static func _texture_tint(selected: Color, reference: Color) -> Color:
	return Color(clampf(selected.r / reference.r, 0.35, 1.3),
		clampf(selected.g / reference.g, 0.35, 1.3),
		clampf(selected.b / reference.b, 0.35, 1.3))

static func _equipment_bone(rig: Skeleton3D, parent: Node3D, bone: String) -> BoneAttachment3D:
	var attachment := BoneAttachment3D.new()
	attachment.bone_name = bone
	attachment.use_external_skeleton = true
	parent.add_child(attachment)
	attachment.external_skeleton = attachment.get_path_to(rig)
	attachment.global_transform = rig.global_transform * rig.get_bone_global_pose(rig.find_bone(bone))
	return attachment

static func shoe_color(look: Dictionary) -> Color:
	var colors: Array = CATALOG.get(look.equipped.get("calçados", ""), {}).get("colors", [])
	return colors[0] if not colors.is_empty() else DEFAULT_SHOE
static func _base_scale(mesh: MeshInstance3D) -> Vector3:
	if not mesh.has_meta("base_scale"):
		mesh.set_meta("base_scale", mesh.scale)
	return mesh.get_meta("base_scale")

static func _shape(mesh: MeshInstance3D, name: StringName, weight: float) -> void:
	var index := mesh.find_blend_shape_by_name(name)
	if index >= 0:
		mesh.set_blend_shape_value(index, weight)

static func _tint(mesh: MeshInstance3D, color: Color) -> void:
	var material := mesh.material_override as StandardMaterial3D
	if material == null:
		material = StandardMaterial3D.new()
		mesh.material_override = material
	material.albedo_color = color
	material.roughness = 0.76
	material.metallic_specular = 0.32

static func _oval(parent: Node3D, at: Vector3, size: Vector3, color: Color) -> MeshInstance3D:
	var part := MeshInstance3D.new()
	var sphere := SphereMesh.new()
	sphere.radial_segments = 20
	sphere.rings = 12
	part.mesh = sphere
	part.position = at
	part.scale = size
	_tint(part, color)
	parent.add_child(part)
	return part

static func _add_accessories(parent: Node3D, head_style: Node3D, look: Dictionary) -> void:
	var items: Dictionary = look.equipped
	var head := _head_offset(look)
	var stretch: float = 1.0 + float(look.height) * 0.17
	var width: float = 1.0 + float(look.weight) * 0.22
	match items.get("asas", ""):
		"wings", "wings_sun", "wings_dusk":
			var wing: String = items.asas
			var tint: Color = {"wings": Color("#e6edf9"), "wings_sun": Color("#f9bb40"), "wings_dusk": Color("#60478f")}[wing]
			for side in [-1.0, 1.0]:
				for feather in range(5):
					var size := Vector3(0.34, 0.095, 0.055)
					if wing == "wings_dusk":
						size = Vector3(0.42 - feather * 0.037, 0.18, 0.055)
					var part := _oval(parent, Vector3(side * (0.35 + feather * 0.075) * width, 1.20 * stretch - feather * 0.073, -0.27 * width), size, tint.darkened(feather * 0.045))
					part.rotation.z = side * (0.70 - feather * 0.16)
	match items.get("costas", ""):
		"pack":
			_oval(parent, Vector3(0, 1.02 * stretch, -0.27 * width), Vector3(0.36, 0.42, 0.22), Color("#6549aa"))
			_oval(parent, Vector3(0, 0.96 * stretch, -0.37 * width), Vector3(0.23, 0.14, 0.045), Color("#ffbb66"))
		"pack_court":
			var bag := _oval(parent, Vector3(0, 0.99 * stretch, -0.29 * width), Vector3(0.62, 0.24, 0.22), Color("#23646b"))
			bag.rotation.z = 0.42
			_oval(parent, Vector3(0, 0.98 * stretch, -0.40 * width), Vector3(0.13, 0.13, 0.04), Color("#dfbb6e"))
		"pack_board":
			var board := _oval(parent, Vector3(0, 1.02 * stretch, -0.29 * width), Vector3(0.26, 0.77, 0.08), Color("#eb5b55"))
			board.rotation.z = -0.46
			for end in [-1.0, 1.0]:
				for side in [-1.0, 1.0]:
					_oval(board, Vector3(side * 0.36, end * 0.30, -0.7), Vector3(0.29, 0.115, 0.8), Color("#252742"))
	if items.has("joelhos"):
		var tint: Color = {"pads": Color("#35405f"), "pads_red": Color("#b53255"), "pads_white": Color("#d7eefa")}[items.joelhos]
		for side in [-1.0, 1.0]:
			_oval(parent, Vector3(side * 0.134 * width, 0.49 * stretch, 0.066 * width), Vector3(0.15, 0.17, 0.12), tint)
	match items.get("cabeça", ""):
		"hat":
			_oval(head_style, Vector3(0, 2.03 + head, 0), Vector3(1.10, 0.07, 0.86), Color("#f5ca73"))
			_oval(head_style, Vector3(0, 2.09 + head, 0), Vector3(0.83, 0.25, 0.69), Color("#d18c43"))
		"cap":
			_oval(head_style, Vector3(0, 2.05 + head, -0.03), Vector3(0.95, 0.22, 0.76), Color("#385fba"))
			_oval(head_style, Vector3(0.03, 2.00 + head, 0.36), Vector3(0.67, 0.045, 0.39), Color("#263e87"))
		"beanie":
			_oval(head_style, Vector3(0, 2.02 + head, -0.035), Vector3(0.91, 0.42, 0.76), Color("#9e3a6a"))
			_oval(head_style, Vector3(0, 2.24 + head, -0.03), Vector3.ONE * 0.19, Color("#ed859d"))
		"visor", "headband":
			var tint := Color("#f08236") if items.cabeça == "visor" else Color("#39c6aa")
			_oval(head_style, Vector3(0, 1.85 + head, 0), Vector3(0.91, 0.10, 0.78), tint)
			if items.cabeça == "visor":
				_oval(head_style, Vector3(0, 1.82 + head, 0.43), Vector3(0.70, 0.045, 0.33), tint.darkened(0.21))
	match items.get("rosto", ""):
		"glasses":
			for side in [-1.0, 1.0]:
				var ring := MeshInstance3D.new()
				var torus := TorusMesh.new()
				torus.inner_radius = 0.108
				torus.outer_radius = 0.127
				ring.mesh = torus
				ring.rotation.x = PI * 0.5
				ring.position = Vector3(side * 0.171, 1.58 + head, 0.424)
				_tint(ring, Color("#232c45"))
				head_style.add_child(ring)
			_oval(head_style, Vector3(0, 1.60 + head, 0.427), Vector3(0.115, 0.024, 0.025), Color("#232c45"))
		"glasses_square":
			var tint := Color("#483469")
			for side in [-1.0, 1.0]:
				for edge in [-1.0, 1.0]:
					_block(head_style, Vector3(side * 0.17, 1.58 + head + edge * 0.091, 0.44), Vector3(0.25, 0.025, 0.028), tint)
					_block(head_style, Vector3(side * 0.17 + edge * 0.115, 1.58 + head, 0.44), Vector3(0.023, 0.19, 0.028), tint)
			_block(head_style, Vector3(0, 1.60 + head, 0.44), Vector3(0.11, 0.025, 0.028), tint)
		"glasses_sport":
			_oval(head_style, Vector3(0, 1.58 + head, 0.425), Vector3(0.64, 0.24, 0.16), Color("#184464"))
			_oval(head_style, Vector3(0, 1.62 + head, 0.502), Vector3(0.47, 0.035, 0.025), Color("#53d3df"))
	if items.has("orelhas"):
		for side in [-1.0, 1.0]:
			var center := Vector3(side * (0.44 + look.ears * 0.03), 1.49 + head, 0.115)
			for ray in range(5):
				var angle := ray * TAU / 5.0
				var point := _oval(head_style, center + Vector3(sin(angle), cos(angle), 0) * 0.029, Vector3(0.026, 0.064, 0.025), Color("#f5b544"))
				point.rotation.z = -angle

static func _block(parent: Node3D, at: Vector3, size: Vector3, color: Color) -> MeshInstance3D:
	var part := MeshInstance3D.new()
	var shape := BoxMesh.new()
	shape.size = size
	part.mesh = shape
	part.position = at
	_tint(part, color)
	parent.add_child(part)
	return part

static func _head_offset(look: Dictionary) -> float:
	return float(look.height) * (0.2356 if look.height >= 0.0 else 0.186)

static func add_wristwear(hand: Node3D, source: Dictionary) -> void:
	var old := hand.get_node_or_null("AcessorioPulso")
	if old != null:
		old.free()
	var look := clean(source)
	var item: String = look.equipped.get("pulsos", "")
	if item.is_empty():
		return
	var parent := Node3D.new()
	parent.name = "AcessorioPulso"
	hand.add_child(parent)
	var colors: Array = CATALOG.get(item, {}).get("colors", [Color("#30354b")])
	var color: Color = colors[0]
	_oval(parent, Vector3(0, -0.086, 0), Vector3(0.169, 0.077, 0.163), color)
	if item == "gloves":
		_oval(parent, Vector3(0, -0.016, 0), Vector3(0.223, 0.142, 0.226), color)

static func _add_preview_wristwear(avatar: Node3D, parent: Node3D, look: Dictionary) -> void:
	if not look.equipped.has("pulsos"):
		return
	for mesh in avatar.find_children("*", "MeshInstance3D", true, false):
		var part := String(mesh.name).to_lower()
		if not part.begins_with("mão") and not part.begins_with("m_o"):
			continue
		var wrist := Node3D.new()
		parent.add_child(wrist)
		wrist.position = avatar.to_local(mesh.global_position) + Vector3(-signf(mesh.position.x) * 0.065, look.height * 0.09, 0)
		wrist.rotation.z = signf(mesh.position.x) * PI * 0.5
		add_wristwear(wrist, look)

static func _lock(parent: Node3D, at: Vector3, size: Vector3, color: Color, tilt := 0.0) -> void:
	_oval(parent, at, size, color).rotation.z = tilt

static func _add_hair(parent: Node3D, look: Dictionary, include_base := true) -> void:
	var style: int = look.hair_style
	if style in [1, 2]:
		return
	var hair := Node3D.new()
	parent.add_child(hair)
	hair.position.y = _head_offset(look)
	var color: Color = look.hair
	if include_base:
		_lock(hair, Vector3(0, 1.89, -0.04), Vector3(0.87, 0.44, 0.76), color)
	match style:
		0:
			for i in range(6):
				var angle := i * TAU / 6.0
				var radius := 0.29 if i % 2 == 0 else 0.33
				_lock(hair, Vector3(cos(angle) * radius, 2.00 + sin(angle) * 0.045, sin(angle) * radius), Vector3(0.36, 0.32, 0.34), color.lightened(i % 3 * 0.027), -0.24)
			_lock(hair, Vector3(-0.10, 2.12, 0.07), Vector3(0.41, 0.31, 0.43), color.lightened(0.055), -0.28)
		3, 4, 13, 14:
			var tall := 0.16 if style == 4 else 0.0
			var curl := 0.33 if style < 5 else 0.22
			for i in range(14):
				var angle := i * TAU / 14.0
				var radius := 0.33 if style != 13 else 0.30
				_lock(hair, Vector3(cos(angle) * radius, 1.98 + tall + sin(i * 2.6) * 0.04, sin(angle) * radius - 0.035), Vector3.ONE * curl, color.lightened(0.035 * (i % 3)))
			for i in range(5):
				var angle := i * TAU / 5.0
				_lock(hair, Vector3(cos(angle) * 0.17, 2.09 + tall, sin(angle) * 0.17 - 0.06), Vector3.ONE * curl, color)
			if style == 14:
				for side in [-1.0, 1.0]:
					for i in range(4):
						_lock(hair, Vector3(side * (0.36 + i * 0.025), 1.88 - i * 0.14, -0.14), Vector3(0.25, 0.27, 0.27), color.lightened(i * 0.022))
		5:
			if include_base:
				hair.get_child(0).scale = Vector3(0.79, 0.28, 0.69)
			for i in range(5):
				_lock(hair, Vector3(0, 2.02 + sin(i * PI / 4.0) * 0.13, 0.31 - i * 0.155), Vector3(0.22, 0.42, 0.25), color.lightened(i * 0.022))
		6, 17, 18:
			for i in range(4):
				var direction := -1.0 if style == 17 else 1.0
				_lock(hair, Vector3((i - 1.5) * 0.15 * direction, 2.10 - i * (0.064 if style == 17 else 0.023), 0.20 + i * 0.03), Vector3(0.32, 0.34 if style == 6 else 0.25, 0.39), color.lightened(i * 0.029), direction * (0.76 if style == 17 else 0.43))
			if style == 18:
				if include_base:
					hair.get_child(0).scale = Vector3(0.77, 0.26, 0.70)
		7, 8:
			for i in range(5):
				_lock(hair, Vector3((i - 2) * 0.143, 1.93, 0.32), Vector3(0.22, 0.24, 0.20), color.lightened(i * 0.018))
			if style == 8:
				for side in [-1.0, 1.0]:
					_lock(hair, Vector3(side * 0.35, 1.69, -0.06), Vector3(0.29, 0.64, 0.60), color, side * 0.16)
				_lock(hair, Vector3(0, 1.69, -0.31), Vector3(0.71, 0.63, 0.26), color)
		9, 16:
			if style == 9:
				_lock(hair, Vector3(0, 2.18, -0.20), Vector3(0.36, 0.33, 0.35), color.lightened(0.06))
			else:
				for side in [-1.0, 1.0]:
					_lock(hair, Vector3(side * 0.32, 2.10, -0.15), Vector3.ONE * 0.32, color.lightened(0.06))
		10, 11, 19:
			var tails := [-1.0, 1.0] if style == 11 else [0.0]
			if style == 19:
				tails = [-1.0, -0.4, 0.4, 1.0]
			for side in tails:
				_lock(hair, Vector3(side * 0.33, 1.95, -0.37), Vector3(0.13, 0.12, 0.13), Color("#d9946c"))
				for i in range(5):
					var x: float = side * (0.33 + i * 0.024)
					var shift := sin(i * 2.0) * 0.045 if style == 11 else 0.0
					_lock(hair, Vector3(x + shift, 1.9 - i * 0.095, -0.44 - i * 0.027), Vector3(0.19 if style == 10 else 0.12, 0.20, 0.18), color.lightened(i * 0.02), shift * 8)
		12:
			for row in range(5):
				for i in range(8):
					var at := float(i) / 7.0
					_lock(hair, Vector3((row - 2) * 0.14, 1.94 + sin(at * PI) * 0.20, 0.34 - at * 0.72), Vector3(0.12, 0.12, 0.15), color.lightened(0.13 if i % 2 == 0 else 0.04))
		15:
			for i in range(8):
				var angle := i * TAU / 8.0
				var spike := CylinderMesh.new()
				spike.top_radius = 0.012
				spike.bottom_radius = 0.103
				spike.height = 0.30 + i % 3 * 0.055
				var tuft := MeshInstance3D.new()
				tuft.mesh = spike
				hair.add_child(tuft)
				tuft.position = Vector3(cos(angle) * 0.27, 2.05, sin(angle) * 0.27)
				tuft.quaternion = Quaternion(Vector3.UP, Vector3(cos(angle) * 0.53, 1.0, sin(angle) * 0.53).normalized())
				_tint(tuft, color.lightened(i * 0.018))


static func _add_mouth(parent: Node3D, look: Dictionary) -> void:
	var style: int = look.mouth
	if style == 0:
		return
	var y := 1.41 + _head_offset(look)
	var ink := Color("#41252e")
	if style == 5:
		_oval(parent, Vector3(0, y, 0.372), Vector3(0.098, 0.105, 0.035), ink)
		_oval(parent, Vector3(0, y - 0.023, 0.390), Vector3(0.050, 0.024, 0.009), Color("#be6c79"))
		return
	var points: Array[Vector2]
	match style:
		1: points = [Vector2(-0.076, 0), Vector2(0.0, 0), Vector2(0.076, 0)]
		2: points = [Vector2(-0.078, -0.026), Vector2(-0.037, 0.012), Vector2(0.037, 0.012), Vector2(0.078, -0.026)]
		3: points = [Vector2(-0.081, -0.021), Vector2(-0.038, 0.017), Vector2(0.0, 0.028), Vector2(0.048, 0.017), Vector2(0.088, -0.019)]
		4: points = [Vector2(-0.078, -0.007), Vector2(-0.021, -0.02), Vector2(0.042, -0.008), Vector2(0.087, 0.032)]
		_: points = [Vector2(-0.081, 0.027), Vector2(-0.052, -0.011), Vector2(0.004, -0.024), Vector2(0.061, -0.012), Vector2(0.082, 0.025)]
	for i in range(points.size() - 1):
		var segment := points[i + 1] - points[i]
		var center := (points[i + 1] + points[i]) * 0.5
		_lock(parent, Vector3(center.x, y + center.y, 0.382 - absf(center.x) * 0.18),
			Vector3(segment.length() + 0.021, 0.023 if style == 3 else 0.018, 0.025), ink, segment.angle())
