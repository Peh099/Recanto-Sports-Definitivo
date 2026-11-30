extends Control
const V := preload("res://game/ui/recanto/recanto_theme.gd")
const FRIENDS := preload("res://game/volleyball/catalog.gd")
const FX := preload("res://game/ui/recanto/menu_fx.gd")
## The sinuca room shot from the game, with the player's avatar in it
## (docs/identidade-visual, "Fundos de quadra"; atleta_no_fundo.gd).
const FIGURE := preload("res://game/ui/recanto/atleta_no_fundo.gd")
var size_picker: OptionButton
var mode_picker: OptionButton
var address: LineEdit
var lineup: VBoxContainer
var picks: Array[OptionButton] = []

## The room behind the page, the player in it, darker on the left where the
## page sits (the identity's 40 % interface area).
func _build_backdrop() -> void:
	var backdrop := FX.LiveBackdrop.new()
	backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(backdrop)
	backdrop.texture = FIGURE.background("sinuca")
	backdrop.modulate = Color("#a3a8bf")
	var figure := FIGURE.new()
	add_child(figure)
	figure.show_sport("sinuca")
	backdrop.figure = figure.get_texture()
	var shade := TextureRect.new()
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	shade.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var gradient := Gradient.new()
	gradient.offsets = PackedFloat32Array([0.0, 0.40, 0.72, 1.0])
	gradient.colors = PackedColorArray([Color("#14172bf0"), Color("#14172ba5"), Color("#14172b45"), Color("#14172b10")])
	var ramp := GradientTexture2D.new()
	ramp.gradient = gradient
	ramp.fill_from = Vector2(0, 0)
	ramp.fill_to = Vector2(1, 0)
	shade.texture = ramp
	add_child(shade)

func _ready() -> void:
	theme = V.build()
	var bg := ColorRect.new()
	bg.color = Color("#132d30")
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(bg)
	_build_backdrop()
	var margin := MarginContainer.new()
	add_child(margin)
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for edge in ["left","right","top","bottom"]: margin.add_theme_constant_override("margin_"+edge,32)
	var scroll := ScrollContainer.new()
	margin.add_child(scroll)
	var box := VBoxContainer.new()
	box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(box)
	box.add_child(V.label("RECANTO SPORTS / SINUCA",17,V.MINT,V.NUMBERS))
	box.add_child(V.label("SINUCA • BOLA 8",56,V.CREAM,V.DISPLAY))
	box.add_child(V.label("Bolas no triângulo. Lisas contra listradas. Encaçape seu grupo e deixe a 8 por último.",17,V.MUTED))
	size_picker = _choice(box,"Equipes",["1 × 1","2 × 2 • parceiros alternam tacadas"])
	size_picker.item_selected.connect(func(_i): _roster())
	mode_picker = _choice(box,"Jogadores locais",["Você e bots dos amigos","Pessoas no mesmo aparelho • revezar controle"])
	lineup = VBoxContainer.new()
	box.add_child(lineup)
	_roster()
	var row := HBoxContainer.new()
	box.add_child(row)
	var local := _button(row,"Jogar local",func(): _launch(""))
	_button(row,"Criar sala LAN",func(): _launch("host"))
	address = LineEdit.new()
	address.custom_minimum_size.x = 220
	address.placeholder_text = "IP do anfitrião"
	address.text = "127.0.0.1"
	row.add_child(address)
	_button(row,"Entrar na sala",func(): _launch("join"))
	local.grab_focus()
	box.add_child(V.label("LAN/VPN • UDP 27648 • até 2 ou 4 pessoas • vagas vazias ficam com bots.\nPrimeira pessoa: arraste o botão direito para mirar; segure/solte o esquerdo para tacar.\nC alterna visão superior; E passa giz. Abra Tacada para cantar bola/caçapa e escolher efeito.\nNa saída, branca atrás da linha. Após falta, branca livre na mesa. Controle: esquerdo mira/força, direito efeito, X taca, Y giz, A confirma.\nEsc abre pausa e controles configuráveis.",16,V.MUTED))
	_button(box,"Voltar aos esportes",func(): GameConfig.set_meta("sinuca_return",true); GameConfig.goto_scene("res://game/ui/menu.tscn"))

func _choice(parent: Node, title: String, options: Array) -> OptionButton:
	parent.add_child(V.label(title,15,V.MUTED))
	var picker := OptionButton.new()
	for option in options: picker.add_item(option)
	parent.add_child(picker)
	return picker

func _button(parent: Node, title: String, action: Callable) -> Button:
	var button := Button.new()
	button.text = title
	V.button(button,"primary" if title == "Jogar local" else "secondary",V.MINT)
	button.pressed.connect(action)
	parent.add_child(button)
	return button

func _roster() -> void:
	for child in lineup.get_children(): child.queue_free()
	picks.clear()
	var friends: Array = FRIENDS.BOTS.keys()
	var row := HBoxContainer.new()
	lineup.add_child(row)
	for i in (size_picker.selected+1)*2:
		var column := VBoxContainer.new()
		row.add_child(column)
		var picker := _choice(column,"Equipe %d • jogador %d" % [i%2+1,i/2+1],["Você"] if i == 0 else friends)
		picker.select(0 if i == 0 else (i-1)%friends.size())
		picks.append(picker)

func _launch(network: String) -> void:
	var roster: Array[String] = []
	for picker in picks: roster.append(picker.get_item_text(picker.selected))
	GameConfig.set_meta("sinuca_settings",{"size":size_picker.selected+1,"hotseat":mode_picker.selected == 1,"network":network,"address":address.text.strip_edges(),"roster":roster})
	GameConfig.goto_scene("res://game/billiards/billiards.tscn")
