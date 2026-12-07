extends VBoxContainer
## Profile screen of the athlete wardrobe (game/avatar/wardrobe.gd), built
## like a game's player card and character creator.
##
## Top: athlete card with the level medal, the editable name, the XP bar and
## four stat tiles (credits, collection, style, next level bonus). Below:
## section chips ROSTO / CABELO / CORPO / PARTIDAS. The look sections use
## carousels for styles, swatch rows for colors and meters for sizes, plus a
## randomize button. PARTIDAS lists the latest matches saved by
## game/core/progresso_atleta.gd. There is a single athlete per player.
## The wardrobe owns the profile data and saving; this screen only emits intents.

signal changed(key: String, value: Variant)   ## one look field changed
signal randomized(patch: Dictionary)          ## several look fields at once
signal athlete_renamed(new_name: String)              ## the athlete's name was saved

const VISUAL := preload("res://game/ui/recanto/recanto_theme.gd")
const FX := preload("res://game/ui/recanto/menu_fx.gd")
const LOOK := preload("res://game/avatar/avatar_look.gd")
const LOJA := preload("res://game/avatar/loja_ui.gd")
const PROGRESS := preload("res://game/core/progresso_atleta.gd")
const WIDGETS := preload("res://game/ui/recanto/progress_widgets.gd")

const SECTIONS := [["rosto", "ROSTO"], ["cabelo", "CABELO"], ["corpo", "CORPO"], ["ficha", "FICHA"], ["partidas", "PARTIDAS"]]
const ATTR := preload("res://game/core/atributos_atleta.gd")
const STAT_COLORS := {"velocidade": VISUAL.MINT, "forca": VISUAL.CORAL, "tecnica": VISUAL.LAVENDER,
	"alcance": VISUAL.YELLOW, "folego": Color("#6fc3ff")}
## What each attribute does in volleyball (shown on the FICHA section).
## What each attribute does in tennis (game/tennis/tennis.gd). Fôlego there
## fills the special energy faster (no stamina), so it shows as a gain.
const TENNIS_EFFECTS := [["velocidade", "Deslocamento"], ["forca", "Velocidade, profundidade e saque"], ["tecnica", "Precisão da mira, saque e bloqueio"],
	["alcance", "Alcance da raquete"], ["folego_energia", "Energia do especial"]]
## What each attribute does in basketball (game/basketball/basketball.gd).
## What each attribute does in futebol (game/soccer/soccer.gd).
const SOCCER_EFFECTS := [["velocidade", "Corrida e carrinho"], ["forca", "Força do chute, passe e proteção"], ["tecnica", "Precisão de chute, passe e drible"],
	["alcance", "Domínio, carrinho e bloqueio"], ["folego", "Estamina"]]
const BASKET_EFFECTS := [["velocidade", "Corrida"], ["forca", "Distância de arremesso, passe e enterrada"], ["tecnica", "Precisão de arremesso, passe e roubo"],
	["alcance", "Pulo e toco"], ["folego", "Estamina"]]
const VOLLEY_EFFECTS := [["velocidade", "Deslocamento"], ["forca", "Força do ataque e saque"], ["tecnica", "Precisão de recepção, levantamento e ataque"],
	["alcance", "Pulo, bloqueio e alcance"], ["folego", "Estamina"]]
const GOLF_EFFECTS := [["velocidade", "Efeito (spin) na tacada"], ["forca", "Distância dos tacos"], ["tecnica", "Zona perfeita e precisão"],
	["alcance", "Saída do rough e areia"], ["folego_energia", "Estabilidade no vento"]]
const BILLIARDS_EFFECTS := [["velocidade", "Agilidade da mira e posicionamento"], ["forca", "Potência da tacada e saída"], ["tecnica", "Precisão, efeito e controle de escorregada"],
	["alcance", "Linha guia de mira"], ["folego", "Desgaste do giz"]]
const SKIN := ["#f6d7c3", "#eac3a1", "#d9a27e", "#c58c65", "#a76a48", "#89573e", "#6b3f2a", "#4a2a1c"]
const HAIR := ["#1d1a1d", "#3b2a20", "#593d2b", "#8a5a35", "#c8914f", "#e8c77a", "#d8d8d8", "#b83a2e", "#2f5fd0", "#6a3fb8"]
const EYES := ["#3b2a20", "#5b3a1e", "#2f6f3e", "#3a6fb0", "#6aa6d8", "#7a5ab8", "#8a8f99", "#c08a2e"]
const JERSEY_PRESETS := [1, 7, 9, 10, 11, 23, 30, 99]
## Look fields the randomize button may change.
const CHOICES := {"eye_style": LOOK.EYE_STYLES, "brow_style": LOOK.BROW_STYLES, "mouth": LOOK.MOUTH_STYLES,
	"hair_style": LOOK.HAIR_STYLES, "beard": LOOK.BEARD_STYLES}
const COLORS := {"skin": SKIN, "eyes": EYES, "brow_color": HAIR, "hair": HAIR, "beard_color": HAIR}
const SIZES := ["eye_size", "nose_size", "brow_size", "face", "ears", "height", "weight"]
const SPORTS := {
	"basquete": ["BASQUETE", VISUAL.CORAL], "tenis": ["TÊNIS", VISUAL.MINT],
	"volei": ["VÔLEI", VISUAL.LAVENDER], "futebol": ["FUTEBOL", VISUAL.YELLOW],
	"sinuca": ["SINUCA", VISUAL.MINT], "golfe": ["GOLFE", VISUAL.GOLF],
}

var _data: Dictionary = {}
var _section := "rosto"
var _mini: VBoxContainer
var _card_number_field: LineEdit
var _body_number_field: LineEdit
var _preset_buttons: Dictionary = {}
var _card := PanelContainer.new()
var _chips := HBoxContainer.new()
var _scroll := ScrollContainer.new()
var _body := VBoxContainer.new()


func _ready() -> void:
	add_theme_constant_override("separation", 8)
	size_flags_vertical = SIZE_EXPAND_FILL
	add_child(_card)
	_chips.add_theme_constant_override("separation", 6)
	add_child(_chips)
	_scroll.size_flags_vertical = SIZE_EXPAND_FILL
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_scroll.follow_focus = true
	add_child(_scroll)
	_body.size_flags_horizontal = SIZE_EXPAND_FILL
	_body.add_theme_constant_override("separation", 10)
	_scroll.add_child(_body)

func focus_default() -> void:
	for child in _chips.get_children():
		if child is Button and not (child as Button).disabled:
			(child as Button).grab_focus.call_deferred()
			return


## Builds the whole screen for the profile [param data] (credits, owned, look).
func show_profile(data: Dictionary) -> void:
	_data = data
	update_card(data)
	_build_chips()
	_build_body()

## Rebuilds only the athlete card (credits, items and level change elsewhere).
func update_card(data: Dictionary) -> void:
	_data = data
	_build_card()


# ------------------------------------------------------------ athlete card ---
func _build_card() -> void:
	for child in _card.get_children():
		child.queue_free()
	var style := VISUAL.surface(Color("#1e2440"), 16, 10, VISUAL.LAVENDER.darkened(0.3))
	style.set_border_width_all(2)
	style.border_width_bottom = 4
	style.shadow_color = Color(VISUAL.LAVENDER, 0.16)
	style.shadow_size = 8
	_card.add_theme_stylebox_override("panel", style)
	var snap := PROGRESS.snapshot()
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	_card.add_child(row)
	var badge: Control = WIDGETS.LevelBadge.new(64.0)
	badge.level = int(snap.level)
	badge.size_flags_vertical = SIZE_SHRINK_CENTER
	row.add_child(badge)
	var info := VBoxContainer.new()
	info.add_theme_constant_override("separation", 4)
	info.size_flags_horizontal = SIZE_EXPAND_FILL
	row.add_child(info)
	var name_row := HBoxContainer.new()
	name_row.add_theme_constant_override("separation", 8)
	var field := _name_field()
	field.size_flags_horizontal = SIZE_EXPAND_FILL
	name_row.add_child(field)
	var edit_hint := VISUAL.label("✎", 16, VISUAL.MUTED)
	edit_hint.size_flags_vertical = SIZE_SHRINK_CENTER
	name_row.add_child(edit_hint)
	name_row.add_child(_jersey_badge())
	info.add_child(name_row)
	var bar := ProgressBar.new()
	VISUAL.meter(bar, VISUAL.MINT, 10)
	bar.max_value = maxf(1.0, float(snap.needed))
	bar.value = 0.0
	info.add_child(bar)
	bar.create_tween().tween_property(bar, "value", float(snap.into), 0.5).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	var top := int(PROGRESS.tuning().get("nivel_maximo", 99))
	var xp_line := "NÍVEL MÁXIMO" if int(snap.level) >= top else \
		"%d / %d XP  ·  faltam %d para o NV %d" % [int(snap.into), int(snap.needed), int(snap.needed) - int(snap.into), int(snap.level) + 1]
	info.add_child(VISUAL.label(xp_line, 13, VISUAL.MUTED, VISUAL.NUMBERS))
	var tiles := HBoxContainer.new()
	tiles.add_theme_constant_override("separation", 8)
	info.add_child(tiles)
	var all := LOJA.catalog_ids()
	var owned := 0
	for id in all:
		if id in _data.get("owned", []):
			owned += 1
	tiles.add_child(_tile("COLEÇÃO", "%d/%d" % [owned, all.size()], VISUAL.MINT))
	tiles.add_child(_tile("ESTILO", "★ %d" % LOJA.style_level(_data.look.equipped), VISUAL.LAVENDER))
	tiles.add_child(_tile("BÔNUS NV %d" % (int(snap.level) + 1), "+%d" % int(PROGRESS.tuning().get("creditos_por_nivel", 0)), VISUAL.CORAL))

func _name_field() -> LineEdit:
	var field := LineEdit.new()
	var profile := ProfileStore.active()
	field.text = profile.name.to_upper() if profile != null else "ATLETA"
	field.placeholder_text = "NOME DO ATLETA"
	field.max_length = 24
	field.flat = true
	field.add_theme_font_override("font", VISUAL.DISPLAY)
	field.add_theme_font_size_override("font_size", 28)
	field.add_theme_color_override("font_color", VISUAL.CREAM)
	field.tooltip_text = "Clique para renomear o atleta"
	var idle := StyleBoxFlat.new()
	idle.bg_color = Color.TRANSPARENT
	idle.border_width_bottom = 2
	idle.border_color = Color(VISUAL.CREAM, 0.12)
	idle.content_margin_left = 2
	var editing := idle.duplicate() as StyleBoxFlat
	editing.border_color = VISUAL.YELLOW
	editing.bg_color = Color(VISUAL.NIGHT, 0.6)
	field.add_theme_stylebox_override("normal", idle)
	field.add_theme_stylebox_override("focus", editing)
	var commit := func(_text := ""):
		_rename(field)
	field.text_submitted.connect(func(text: String):
		commit.call(text)
		field.release_focus())
	field.focus_exited.connect(commit)
	return field

func _rename(field: LineEdit) -> void:
	var profile := ProfileStore.active()
	var wanted := field.text.strip_edges()
	if profile == null or wanted.is_empty() or wanted.to_upper() == profile.name.to_upper():
		field.text = profile.name.to_upper() if profile != null else "ATLETA"
		return
	profile.set_name(wanted)
	ProfileStore.save()
	field.text = profile.name.to_upper()
	FX.play(self, FX.SFX_SUCCESS, -8.0)
	athlete_renamed.emit(profile.name)

func _current_number() -> int:
	var look: Variant = _data.get("look", {})
	if look is Dictionary:
		return LOOK.clean_number((look as Dictionary).get("number", LOOK.DEFAULT_NUMBER))
	return LOOK.DEFAULT_NUMBER

## Compact "#23" jersey number picker in the athlete card header (0–99).
func _jersey_badge() -> PanelContainer:
	var pill := PanelContainer.new()
	pill.size_flags_vertical = SIZE_SHRINK_CENTER
	pill.tooltip_text = "Número da camisa (0–99)"
	var style := VISUAL.surface(VISUAL.NIGHT, 12, 4, VISUAL.YELLOW.darkened(0.35))
	style.border_width_bottom = 3
	style.content_margin_left = 6
	style.content_margin_right = 6
	pill.add_theme_stylebox_override("panel", style)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 2)
	pill.add_child(row)
	var prev := _mini_step_button("‹", -1)
	row.add_child(prev)
	var hash_lbl := VISUAL.label("#", 17, VISUAL.YELLOW.darkened(0.15), VISUAL.DISPLAY)
	hash_lbl.size_flags_vertical = SIZE_SHRINK_CENTER
	row.add_child(hash_lbl)
	_card_number_field = _number_edit(20, 34)
	row.add_child(_card_number_field)
	var next := _mini_step_button("›", 1)
	row.add_child(next)
	return pill

func _mini_step_button(glyph: String, delta: int) -> Button:
	var btn := Button.new()
	btn.text = glyph
	btn.custom_minimum_size = Vector2(24, 28)
	btn.focus_mode = FOCUS_ALL
	btn.mouse_default_cursor_shape = CURSOR_POINTING_HAND
	btn.tooltip_text = "Diminuir número da camisa" if delta < 0 else "Aumentar número da camisa"
	var normal := StyleBoxFlat.new()
	normal.bg_color = Color(VISUAL.CREAM, 0.06)
	normal.set_corner_radius_all(8)
	var hover := normal.duplicate() as StyleBoxFlat
	hover.bg_color = Color(VISUAL.YELLOW, 0.22)
	btn.add_theme_stylebox_override("normal", normal)
	btn.add_theme_stylebox_override("hover", hover)
	btn.add_theme_stylebox_override("pressed", hover)
	btn.add_theme_stylebox_override("focus", VISUAL.focus())
	btn.add_theme_font_override("font", VISUAL.DISPLAY)
	btn.add_theme_font_size_override("font_size", 18)
	btn.add_theme_color_override("font_color", VISUAL.CREAM)
	btn.add_theme_color_override("font_hover_color", VISUAL.YELLOW)
	btn.pressed.connect(func(): _step_jersey_number(delta))
	FX.juice(btn, 1.08)
	return btn

func _number_edit(font_size: int, min_width: int) -> LineEdit:
	var field := LineEdit.new()
	field.text = str(_current_number())
	field.max_length = 2
	field.alignment = HORIZONTAL_ALIGNMENT_CENTER
	field.flat = true
	field.select_all_on_focus = true
	field.add_theme_constant_override("minimum_character_width", 2)
	field.custom_minimum_size = Vector2(min_width, 28)
	field.tooltip_text = "Digite o número da camisa (0–99)"
	field.add_theme_font_override("font", VISUAL.NUMBERS)
	field.add_theme_font_size_override("font_size", font_size)
	field.add_theme_color_override("font_color", VISUAL.YELLOW)
	var idle := StyleBoxFlat.new()
	idle.bg_color = Color.TRANSPARENT
	idle.border_width_bottom = 2
	idle.border_color = Color(VISUAL.YELLOW, 0.18)
	var editing := idle.duplicate() as StyleBoxFlat
	editing.border_color = VISUAL.YELLOW
	editing.bg_color = Color(VISUAL.NIGHT, 0.8)
	field.add_theme_stylebox_override("normal", idle)
	field.add_theme_stylebox_override("focus", editing)
	field.text_changed.connect(func(raw: String):
		var filtered := ""
		for ch in raw:
			if ch >= "0" and ch <= "9":
				filtered += ch
		if filtered != raw:
			var caret := field.caret_column
			field.text = filtered
			field.caret_column = mini(caret, filtered.length()))
	field.text_submitted.connect(func(_text: String):
		_commit_number_field(field)
		field.release_focus())
	field.focus_exited.connect(func(): _commit_number_field(field))
	return field

func _step_jersey_number(delta: int) -> void:
	var next_val := posmod(_current_number() + delta, LOOK.MAX_NUMBER - LOOK.MIN_NUMBER + 1) + LOOK.MIN_NUMBER
	_set_jersey_number(next_val)

func _commit_number_field(field: LineEdit) -> void:
	if field == null or not is_instance_valid(field):
		return
	var digits := ""
	for ch in field.text:
		if ch >= "0" and ch <= "9":
			digits += ch
	if digits.is_empty():
		field.text = str(_current_number())
		return
	_set_jersey_number(digits.to_int())

func _set_jersey_number(value: int, animate := true) -> void:
	var clean := LOOK.clean_number(value)
	var prev := _current_number()
	if _data.has("look") and _data.look is Dictionary:
		_data.look["number"] = clean
	_sync_number_widgets(clean, animate and clean != prev)
	if clean != prev:
		FX.play(self, FX.SFX_HOVER, -10.0, 1.1)
		changed.emit("number", clean)

func _sync_number_widgets(value: int, animate: bool) -> void:
	var label := str(value)
	for f in [_card_number_field, _body_number_field]:
		if f != null and is_instance_valid(f):
			if f.text != label:
				f.text = label
			if animate:
				f.pivot_offset = f.size * 0.5
				f.scale = Vector2(1.18, 1.18)
				f.create_tween().tween_property(f, "scale", Vector2.ONE, 0.15).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	for preset in _preset_buttons:
		var btn: Button = _preset_buttons[preset]
		if btn != null and is_instance_valid(btn):
			var on: bool = int(preset) == value
			FX.sport_button(btn, VISUAL.YELLOW if on else VISUAL.LAVENDER, 14, on)
			btn.custom_minimum_size = Vector2(0, 32)
			btn.size_flags_horizontal = SIZE_EXPAND_FILL

func _tile(title: String, value: String, tint: Color) -> PanelContainer:
	var tile := PanelContainer.new()
	tile.size_flags_horizontal = SIZE_EXPAND_FILL
	var style := VISUAL.surface(VISUAL.NIGHT, 12, 8, tint.darkened(0.35))
	style.border_width_bottom = 3
	tile.add_theme_stylebox_override("panel", style)
	var stack := VBoxContainer.new()
	stack.add_theme_constant_override("separation", -2)
	tile.add_child(stack)
	var head := VISUAL.label(title, 12, VISUAL.MUTED, VISUAL.DISPLAY)
	head.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	stack.add_child(head)
	var number := VISUAL.label(value, 21, tint, VISUAL.DISPLAY)
	number.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	stack.add_child(number)
	return tile


# ---------------------------------------------------------------- sections ---
func _build_chips(refocus_section := "") -> void:
	for child in _chips.get_children():
		child.queue_free()
	var to_focus: Button = null
	for entry in SECTIONS:
		var chip := Button.new()
		chip.text = entry[1]
		var on: bool = entry[0] == _section
		var tint: Color = {"partidas": VISUAL.YELLOW, "ficha": VISUAL.CORAL}.get(entry[0], VISUAL.LAVENDER)
		FX.sport_button(chip, tint, 17, on)
		chip.custom_minimum_size.y = 36
		chip.size_flags_horizontal = SIZE_EXPAND_FILL
		chip.pressed.connect(func():
			if _section == entry[0]:
				return
			_section = entry[0]
			_build_chips(entry[0])
			_build_body()
			_scroll.scroll_vertical = 0)
		FX.juice(chip, 1.04)
		_chips.add_child(chip)
		if entry[0] == refocus_section:
			to_focus = chip
	if to_focus != null and not InputPrompts._pointer:
		to_focus.grab_focus.call_deferred()

func _build_body() -> void:
	_body_number_field = null
	_preset_buttons.clear()
	for child in _body.get_children():
		child.queue_free()
	match _section:
		"rosto":
			_carousel("OLHOS", "eye_style", LOOK.EYE_STYLES)
			_swatches("COR DOS OLHOS", "eyes", EYES)
			_carousel("SOBRANCELHAS", "brow_style", LOOK.BROW_STYLES)
			_swatches("COR DAS SOBRANCELHAS", "brow_color", HAIR)
			_carousel("BOCA", "mouth", LOOK.MOUTH_STYLES)
			_meter("FORMATO DO ROSTO", "face", "fino", "largo")
			_meter("TAMANHO DOS OLHOS", "eye_size", "menor", "maior")
			_meter("TAMANHO DO NARIZ", "nose_size", "menor", "maior")
			_meter("SOBRANCELHAS", "brow_size", "finas", "grossas")
			_meter("ORELHAS", "ears", "menores", "maiores")
		"cabelo":
			_carousel("CORTE DE CABELO", "hair_style", LOOK.HAIR_STYLES)
			_swatches("COR DO CABELO", "hair", HAIR)
			_carousel("BARBA", "beard", LOOK.BEARD_STYLES)
			_swatches("COR DA BARBA", "beard_color", HAIR)
		"corpo":
			_mini = _slot("ATRIBUTOS · ALTURA E PORTE MUDAM A FICHA")
			_refresh_mini()
			_meter("ALTURA", "height", "baixo · mais rápido e técnico", "alto · mais alcance")
			_meter("PORTE FÍSICO", "weight", "esguio · mais rápido e fôlego", "robusto · mais força")
			_swatches("PELE", "skin", SKIN)
			_jersey_number_slot()
		"ficha":
			_build_ficha()
		"partidas":
			_build_history()
	if _section not in ["partidas", "ficha"]:
		var dice := Button.new()
		dice.text = "ALEATÓRIO"
		FX.sport_button(dice, VISUAL.YELLOW, 20)
		dice.custom_minimum_size.y = 46
		dice.pressed.connect(_randomize.bind(dice))
		FX.juice(dice, 1.03)
		_body.add_child(dice)

## A card holding one look field: a title on top and the control below.
func _slot(title: String) -> VBoxContainer:
	var card := PanelContainer.new()
	var style := VISUAL.surface(Color("#1b2038"), 14, 10, VISUAL.LINE)
	style.border_width_bottom = 3
	card.add_theme_stylebox_override("panel", style)
	_body.add_child(card)
	var stack := VBoxContainer.new()
	stack.add_theme_constant_override("separation", 6)
	card.add_child(stack)
	stack.add_child(VISUAL.label(title, 14, VISUAL.MUTED, VISUAL.DISPLAY))
	return stack

func _arrow(text: String) -> Button:
	var arrow := Button.new()
	arrow.text = text
	FX.sport_button(arrow, VISUAL.LAVENDER, 22)
	arrow.custom_minimum_size = Vector2(58, 40)
	FX.juice(arrow, 1.08)
	return arrow

## "‹  Curto clássico  2/20  ›": steps through a style list, wrapping around.
func _carousel(title: String, key: String, options: Array) -> void:
	var stack := _slot(title)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	stack.add_child(row)
	var back := _arrow("‹")
	row.add_child(back)
	var middle := VBoxContainer.new()
	middle.size_flags_horizontal = SIZE_EXPAND_FILL
	middle.add_theme_constant_override("separation", -4)
	row.add_child(middle)
	var value := VISUAL.label("", 22, VISUAL.CREAM, VISUAL.DISPLAY)
	value.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	middle.add_child(value)
	var count := VISUAL.label("", 12, VISUAL.MUTED, VISUAL.NUMBERS)
	count.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	middle.add_child(count)
	var next := _arrow("›")
	row.add_child(next)
	var show := func(index: int):
		value.text = String(options[index]).to_upper()
		count.text = "%d / %d" % [index + 1, options.size()]
	show.call(clampi(int(_data.look.get(key, 0)), 0, options.size() - 1))
	for step in [-1, 1]:
		(back if step < 0 else next).pressed.connect(func():
			var index := posmod(int(_data.look.get(key, 0)) + step, options.size())
			show.call(index)
			value.pivot_offset = value.size * 0.5
			value.scale = Vector2(1.15, 1.15)
			value.create_tween().tween_property(value, "scale", Vector2.ONE, 0.15).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
			changed.emit(key, index))

## Dedicated jersey number picker in CORPO: steppers, typed 0–99 input and iconic quick picks.
func _jersey_number_slot() -> void:
	var stack := _slot("NÚMERO DA CAMISA")
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	stack.add_child(row)
	var back := _arrow("‹")
	back.pressed.connect(func(): _step_jersey_number(-1))
	row.add_child(back)
	var middle := HBoxContainer.new()
	middle.size_flags_horizontal = SIZE_EXPAND_FILL
	middle.alignment = BoxContainer.ALIGNMENT_CENTER
	middle.add_theme_constant_override("separation", 4)
	row.add_child(middle)
	var hash_lbl := VISUAL.label("#", 26, VISUAL.YELLOW.darkened(0.15), VISUAL.DISPLAY)
	hash_lbl.size_flags_vertical = SIZE_SHRINK_CENTER
	middle.add_child(hash_lbl)
	_body_number_field = _number_edit(28, 46)
	middle.add_child(_body_number_field)
	var next := _arrow("›")
	next.pressed.connect(func(): _step_jersey_number(1))
	row.add_child(next)
	var presets := HBoxContainer.new()
	presets.add_theme_constant_override("separation", 5)
	stack.add_child(presets)
	var current := _current_number()
	for num in JERSEY_PRESETS:
		var btn := Button.new()
		btn.text = "#%d" % num
		var on: bool = num == current
		FX.sport_button(btn, VISUAL.YELLOW if on else VISUAL.LAVENDER, 14, on)
		btn.custom_minimum_size = Vector2(0, 32)
		btn.size_flags_horizontal = SIZE_EXPAND_FILL
		btn.pressed.connect(func(): _set_jersey_number(num))
		FX.juice(btn, 1.06)
		presets.add_child(btn)
		_preset_buttons[num] = btn

## A row of round color swatches and a "+" for a free color.
func _swatches(title: String, key: String, palette: Array) -> void:
	var stack := _slot(title)
	var row := HFlowContainer.new()
	row.add_theme_constant_override("h_separation", 8)
	row.add_theme_constant_override("v_separation", 8)
	stack.add_child(row)
	var dots: Array[Button] = []
	var current: Color = _data.look.get(key, Color.WHITE)
	for hex in palette:
		var tint := Color(hex)
		var dot := Button.new()
		dot.custom_minimum_size = Vector2(34, 34)
		dot.flat = true
		dot.focus_mode = FOCUS_ALL
		dot.mouse_default_cursor_shape = CURSOR_POINTING_HAND
		dot.set_meta("on", tint.is_equal_approx(current))
		dot.draw.connect(func():
			var r := dot.size.x * 0.5
			var c := dot.size * 0.5
			if bool(dot.get_meta("on")):
				dot.draw_circle(c, r, VISUAL.YELLOW, true, -1.0, true)
			dot.draw_circle(c, r - 4.0, VISUAL.NIGHT, true, -1.0, true)
			dot.draw_circle(c, r - 6.0, tint, true, -1.0, true))
		dot.pressed.connect(func():
			for other in dots:
				other.set_meta("on", other == dot)
				other.queue_redraw()
			dot.pivot_offset = dot.size * 0.5
			dot.scale = Vector2(1.25, 1.25)
			dot.create_tween().tween_property(dot, "scale", Vector2.ONE, 0.16).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
			FX.play(self, FX.SFX_HOVER, -10.0, 1.1)
			changed.emit(key, tint))
		dots.append(dot)
		row.add_child(dot)
	var free := ColorPickerButton.new()
	free.text = "+"
	free.edit_alpha = false
	free.color = current
	free.custom_minimum_size = Vector2(46, 34)
	free.tooltip_text = "Outra cor"
	free.color_changed.connect(func(tint: Color):
		for other in dots:
			other.set_meta("on", false)
			other.queue_redraw()
		changed.emit(key, tint))
	row.add_child(free)

## A size meter from -1 to 1 with words at both ends.
func _meter(title: String, key: String, low: String, high: String) -> void:
	var stack := _slot(title)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	stack.add_child(row)
	var low_lbl := VISUAL.label(low, 13, VISUAL.MUTED)
	low_lbl.custom_minimum_size.x = 76
	low_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	row.add_child(low_lbl)
	var slider := HSlider.new()
	slider.min_value = -1.0
	slider.max_value = 1.0
	slider.step = 0.05
	slider.size_flags_horizontal = SIZE_EXPAND_FILL
	slider.size_flags_vertical = SIZE_SHRINK_CENTER
	for part in [["slider", VISUAL.LINE], ["grabber_area", VISUAL.MINT], ["grabber_area_highlight", VISUAL.YELLOW]]:
		var track := VISUAL.surface(part[1], 5, 0, part[1])
		track.content_margin_top = 5
		track.content_margin_bottom = 5
		slider.add_theme_stylebox_override(part[0], track)
	slider.set_value_no_signal(float(_data.look.get(key, 0.0)))
	slider.value_changed.connect(func(v: float):
		changed.emit(key, v)
		if key in ["height", "weight"]:
			_refresh_mini())
	row.add_child(slider)
	var high_lbl := VISUAL.label(high, 13, VISUAL.MUTED)
	high_lbl.custom_minimum_size.x = 76
	high_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	high_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	row.add_child(high_lbl)

func _randomize(button: Button) -> void:
	var patch := {}
	for key in CHOICES:
		patch[key] = randi() % (CHOICES[key] as Array).size()
	for key in COLORS:
		var palette: Array = COLORS[key]
		patch[key] = Color(palette[randi() % palette.size()])
	for key in SIZES:
		patch[key] = snappedf(randf_range(-0.7, 0.7), 0.05)
	FX.play(self, FX.SFX_SUCCESS, -6.0)
	FX.confetti(self, button.global_position - global_position + Vector2(button.size.x * 0.5, 0), 50, 520.0)
	randomized.emit(patch)


# ------------------------------------------------------------- athlete card ---
func _ficha() -> Dictionary:
	return ATTR.clean_ficha(_data.look.get("ficha", {}))

## Saves a new card and redraws the section where it was, keeping the scroll.
func _set_card(card: Dictionary) -> void:
	var keep := _scroll.scroll_vertical
	changed.emit("ficha", card)
	_build_body()
	_restore_scroll.call_deferred(keep)

func _restore_scroll(value: int) -> void:
	_scroll.scroll_vertical = value

## Ten pips per attribute, half pips for .5 (like a sports game's stat bars).
static func pips(value: float, tint: Color) -> Control:
	var bar := Control.new()
	bar.custom_minimum_size = Vector2(170, 16)
	bar.size_flags_horizontal = SIZE_EXPAND_FILL
	bar.mouse_filter = MOUSE_FILTER_IGNORE
	bar.draw.connect(func():
		var gap := 3.0
		var w := (bar.size.x - gap * 9.0) / 10.0
		for i in 10:
			var rect := Rect2(Vector2(i * (w + gap), 2.0), Vector2(w, bar.size.y - 4.0))
			bar.draw_rect(rect, Color(VISUAL.CREAM, 0.10))
			var fill := clampf(value - i, 0.0, 1.0)
			if fill > 0.0:
				bar.draw_rect(Rect2(rect.position, Vector2(rect.size.x * fill, rect.size.y)), tint))
	return bar

## One row per attribute: name, pips and the value.
func _stat_rows(parent: Container, stats: Dictionary) -> void:
	for stat in ATTR.STATS:
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 10)
		parent.add_child(row)
		var caption := VISUAL.label(String(ATTR.NAMES[stat]).to_upper(), 15, STAT_COLORS[stat], VISUAL.DISPLAY)
		caption.custom_minimum_size.x = 92
		row.add_child(caption)
		var bar := pips(float(stats[stat]), STAT_COLORS[stat])
		bar.size_flags_vertical = SIZE_SHRINK_CENTER
		row.add_child(bar)
		var number := VISUAL.label("%.1f" % float(stats[stat]), 15, VISUAL.CREAM, VISUAL.NUMBERS)
		number.custom_minimum_size.x = 38
		number.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		row.add_child(number)

func _refresh_mini() -> void:
	if _mini == null or not is_instance_valid(_mini):
		return
	for child in _mini.get_children():
		if not (child is Label):
			child.queue_free()
	var rows := VBoxContainer.new()
	rows.add_theme_constant_override("separation", 4)
	_mini.add_child(rows)
	_stat_rows(rows, ATTR.of_look(_data.look))

## Pentagon chart of the five attributes.
func _radar(stats: Dictionary) -> Control:
	var chart := Control.new()
	chart.custom_minimum_size = Vector2(210, 200)
	chart.mouse_filter = MOUSE_FILTER_IGNORE
	chart.draw.connect(func():
		var c := chart.size * 0.5 + Vector2(0, 6)
		var r := minf(chart.size.x, chart.size.y) * 0.38
		var corner := func(i: int, k: float) -> Vector2:
			return c + Vector2.from_angle(-PI * 0.5 + TAU * i / 5.0) * r * k
		for ring in [0.2, 0.4, 0.6, 0.8, 1.0]:
			var outline := PackedVector2Array()
			for i in 6:
				outline.append(corner.call(i % 5, ring))
			chart.draw_polyline(outline, Color(VISUAL.CREAM, 0.12 if ring < 1.0 else 0.3), 1.5, true)
		var shape := PackedVector2Array()
		for i in 5:
			var stat: String = ATTR.STATS[i]
			chart.draw_line(c, corner.call(i, 1.0), Color(VISUAL.CREAM, 0.12), 1.0, true)
			shape.append(corner.call(i, float(stats[stat]) / 10.0))
		chart.draw_colored_polygon(shape, Color(VISUAL.CORAL, 0.35))
		shape.append(shape[0])
		chart.draw_polyline(shape, VISUAL.CORAL, 2.5, true)
		for i in 5:
			var stat: String = ATTR.STATS[i]
			chart.draw_circle(shape[i], 4.0, STAT_COLORS[stat])
			var at: Vector2 = corner.call(i, 1.22)
			chart.draw_string(VISUAL.DISPLAY, at - Vector2(20, -6), ATTR.SHORT[stat], HORIZONTAL_ALIGNMENT_CENTER, 40, 15, STAT_COLORS[stat]))
	return chart

func _build_ficha() -> void:
	var card := _ficha()
	var stats := ATTR.of_look(_data.look)
	var t := ATTR.tuning()
	# Attributes: radar and pips.
	var top := _slot("ATRIBUTOS")
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 14)
	top.add_child(row)
	row.add_child(_radar(stats))
	var rows := VBoxContainer.new()
	rows.add_theme_constant_override("separation", 8)
	rows.size_flags_horizontal = SIZE_EXPAND_FILL
	rows.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_child(rows)
	_stat_rows(rows, stats)
	var hint := VISUAL.label("Altura e porte (aba CORPO) também mudam os atributos: alto ganha alcance, baixo ganha velocidade e técnica.", 13, VISUAL.MUTED)
	hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	top.add_child(hint)
	# Play style.
	var styles: Array = (t.get("estilos", {}) as Dictionary).keys()
	var style_box := _slot("ESTILO DE JOGO")
	var line := HBoxContainer.new()
	line.add_theme_constant_override("separation", 10)
	style_box.add_child(line)
	var back := _arrow("‹")
	line.add_child(back)
	var middle := VBoxContainer.new()
	middle.size_flags_horizontal = SIZE_EXPAND_FILL
	middle.add_theme_constant_override("separation", -2)
	line.add_child(middle)
	var index := styles.find(card.estilo)
	var style_title := VISUAL.label(ATTR.style_name(card.estilo).to_upper(), 24, VISUAL.CREAM, VISUAL.DISPLAY)
	style_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	middle.add_child(style_title)
	var desc := VISUAL.label(String(t.estilos[card.estilo].get("desc", "")), 14, VISUAL.MUTED)
	desc.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	middle.add_child(desc)
	var next := _arrow("›")
	line.add_child(next)
	for step in [-1, 1]:
		(back if step < 0 else next).pressed.connect(func():
			var changed_card := card.duplicate(true)
			changed_card.estilo = styles[posmod(index + step, styles.size())]
			_set_card(changed_card))
	# Specialties: pick up to especialidades_max.
	var most := int(t.get("especialidades_max", 2))
	var chosen: Array = card.especialidades
	var specs := _slot("ESPECIALIDADES  ·  %d/%d  ·  ATIVAM DURANTE A PARTIDA" % [chosen.size(), most])
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 8)
	grid.add_theme_constant_override("v_separation", 8)
	specs.add_child(grid)
	var known: Dictionary = t.get("especialidades", {})
	for id in known:
		grid.add_child(_specialty_card(id, known[id], id in chosen, card, most))
	# What it means in each sport.
	_sport_effects("NO BASQUETE", BASKET_EFFECTS, stats)
	_sport_effects("NO VÔLEI", VOLLEY_EFFECTS, stats)
	_sport_effects("NO TÊNIS", TENNIS_EFFECTS, stats)
	_sport_effects("NO FUTEBOL", SOCCER_EFFECTS, stats)
	_sport_effects("NO GOLFE", GOLF_EFFECTS, stats)
	_sport_effects("NA SINUCA", BILLIARDS_EFFECTS, stats)

## One sport's list: what each attribute changes and by how much.
func _sport_effects(title: String, effects: Array, stats: Dictionary) -> VBoxContainer:
	var box := _slot(title)
	for entry in effects:
		var stat: String = entry[0]
		# "folego_energia": fôlego as a gain (tennis), not as stamina spent.
		var effect := ATTR.multiplier(float(stats["folego" if stat == "folego_energia" else stat]))
		if stat == "folego":
			effect = 2.0 - effect   # stamina spent
		var percent := roundi((effect - 1.0) * 100.0)
		var good := percent < 0 if stat == "folego" else percent > 0
		var item := HBoxContainer.new()
		box.add_child(item)
		var label := VISUAL.label(String(entry[1]) + (" (gasto)" if stat == "folego" else ""), 15, VISUAL.CREAM)
		label.size_flags_horizontal = SIZE_EXPAND_FILL
		item.add_child(label)
		item.add_child(VISUAL.label("%+d%%" % percent if percent != 0 else "±0%", 16,
			VISUAL.MUTED if percent == 0 else (VISUAL.MINT if good else VISUAL.CORAL), VISUAL.NUMBERS))
	return box

func _specialty_card(id: String, info: Dictionary, on: bool, card: Dictionary, most: int) -> Button:
	var button := Button.new()
	button.custom_minimum_size = Vector2(0, 88)
	button.size_flags_horizontal = SIZE_EXPAND_FILL
	button.focus_mode = FOCUS_ALL
	var tint: Color = VISUAL.YELLOW if on else VISUAL.LINE
	var normal := VISUAL.surface(Color("#2a2550") if on else VISUAL.NIGHT, 12, 8, tint)
	normal.set_border_width_all(2 if on else 1)
	normal.border_width_bottom = 4
	var hover := normal.duplicate() as StyleBoxFlat
	hover.border_color = VISUAL.YELLOW
	button.add_theme_stylebox_override("normal", normal)
	button.add_theme_stylebox_override("focus", VISUAL.focus())
	button.add_theme_stylebox_override("hover", hover)
	button.add_theme_stylebox_override("pressed", hover)
	var stack := VBoxContainer.new()
	stack.mouse_filter = MOUSE_FILTER_IGNORE
	stack.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	stack.offset_left = 10
	stack.offset_right = -10
	stack.offset_top = 6
	stack.offset_bottom = -6
	stack.add_theme_constant_override("separation", 0)
	button.add_child(stack)
	var title := VISUAL.label(String(info.get("nome", id)).to_upper(), 17, VISUAL.YELLOW if on else VISUAL.CREAM, VISUAL.DISPLAY)
	title.mouse_filter = MOUSE_FILTER_IGNORE
	stack.add_child(title)
	var desc := VISUAL.label(String(info.get("desc", "")), 12, VISUAL.MUTED)
	desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	desc.mouse_filter = MOUSE_FILTER_IGNORE
	stack.add_child(desc)
	button.pressed.connect(func():
		var picked: Array = card.especialidades.duplicate()
		if id in picked:
			picked.erase(id)
		elif picked.size() >= most:
			# Full: shake and show a floating notice instead of failing silently.
			FX.play(self, preload("res://game/sfx/Ui/cozy/Negative/Error_06.ogg"), -6.0)
			var at := button.global_position + Vector2(20.0, -14.0)
			FX.float_text(self, "LIMITE %d/%d — DESMARQUE UMA" % [most, most], at, at + Vector2(0, -54), VISUAL.CORAL)
			var origin := button.position.x
			var shake := button.create_tween()
			for offset in [8.0, -6.0, 4.0, 0.0]:
				shake.tween_property(button, "position:x", origin + offset, 0.04)
			return
		else:
			picked.append(id)
			FX.play(self, FX.SFX_SUCCESS, -8.0)
		var changed_card := card.duplicate(true)
		changed_card.especialidades = picked
		_set_card(changed_card))
	FX.juice(button, 1.03)
	return button


# ----------------------------------------------------------------- history ---
func _build_history() -> void:
	var history := PROGRESS.history()
	if history.is_empty():
		var empty := _slot("ÚLTIMAS PARTIDAS")
		var line := VISUAL.label("Nenhuma partida ainda. Jogue basquete, tênis, vôlei, futebol, sinuca ou golfe para começar seu histórico!", 16, VISUAL.CREAM)
		line.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		empty.add_child(line)
		return
	var wins := 0
	var streak := 0
	var counting := true
	for entry in history:
		if bool(entry.get("won", false)):
			wins += 1
			if counting:
				streak += 1
		else:
			counting = false
	var summary := HBoxContainer.new()
	summary.add_theme_constant_override("separation", 8)
	_body.add_child(summary)
	summary.add_child(_tile("VITÓRIAS", str(wins), VISUAL.MINT))
	summary.add_child(_tile("DERROTAS", str(history.size() - wins), VISUAL.CORAL))
	summary.add_child(_tile("APROVEITAMENTO", "%d%%" % roundi(100.0 * wins / history.size()), VISUAL.YELLOW))
	summary.add_child(_tile("SEQUÊNCIA", "%d V" % streak if streak > 0 else "-", VISUAL.LAVENDER))
	var now := int(Time.get_unix_time_from_system())
	for entry in history:
		_body.add_child(_match_row(entry, now))

func _match_row(entry: Dictionary, now: int) -> PanelContainer:
	var won := bool(entry.get("won", false))
	var sport: Array = SPORTS.get(String(entry.get("sport", "")), ["PARTIDA", VISUAL.CREAM])
	var accent: Color = VISUAL.MINT if won else VISUAL.CORAL
	var row := PanelContainer.new()
	var style := VISUAL.surface(Color("#1b2038"), 14, 10, accent.darkened(0.4))
	style.border_width_left = 6
	style.border_color = accent
	row.add_theme_stylebox_override("panel", style)
	var line := HBoxContainer.new()
	line.add_theme_constant_override("separation", 12)
	row.add_child(line)
	var chip := LOJA.badge(String(sport[0]), sport[1], 14)
	chip.custom_minimum_size.x = 96
	chip.size_flags_vertical = SIZE_SHRINK_CENTER
	line.add_child(chip)
	var middle := VBoxContainer.new()
	middle.add_theme_constant_override("separation", -2)
	middle.size_flags_horizontal = SIZE_EXPAND_FILL
	line.add_child(middle)
	middle.add_child(VISUAL.label("VITÓRIA" if won else "DERROTA", 20, accent, VISUAL.DISPLAY))
	middle.add_child(VISUAL.label(time_ago(now - int(entry.get("at", now))), 13, VISUAL.MUTED))
	var score := VISUAL.label("%d × %d" % [int(entry.get("mine", 0)), int(entry.get("theirs", 0))], 26, VISUAL.CREAM, VISUAL.NUMBERS)
	score.size_flags_vertical = SIZE_SHRINK_CENTER
	line.add_child(score)
	var unit := VISUAL.label(String(entry.get("unit", "")), 13, VISUAL.MUTED)
	unit.size_flags_vertical = SIZE_SHRINK_CENTER
	line.add_child(unit)
	var reward := VISUAL.label("+%d XP\n+%d" % [int(entry.get("xp", 0)), int(entry.get("credits", 0))], 13, VISUAL.YELLOW, VISUAL.NUMBERS)
	reward.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	reward.custom_minimum_size.x = 70
	reward.size_flags_vertical = SIZE_SHRINK_CENTER
	line.add_child(reward)
	return row

## "agora", "há 5 min", "há 2 h", "ontem", "há 3 dias".
static func time_ago(seconds: int) -> String:
	if seconds < 60:
		return "agora"
	if seconds < 3600:
		return "há %d min" % (seconds / 60)
	if seconds < 86400:
		return "há %d h" % (seconds / 3600)
	if seconds < 172800:
		return "ontem"
	return "há %d dias" % (seconds / 86400)
