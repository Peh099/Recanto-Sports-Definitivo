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

const SECTIONS := [["rosto", "ROSTO"], ["cabelo", "CABELO"], ["corpo", "CORPO"], ["partidas", "PARTIDAS"]]
const SKIN := ["#f6d7c3", "#eac3a1", "#d9a27e", "#c58c65", "#a76a48", "#89573e", "#6b3f2a", "#4a2a1c"]
const HAIR := ["#1d1a1d", "#3b2a20", "#593d2b", "#8a5a35", "#c8914f", "#e8c77a", "#d8d8d8", "#b83a2e", "#2f5fd0", "#6a3fb8"]
const EYES := ["#3b2a20", "#5b3a1e", "#2f6f3e", "#3a6fb0", "#6aa6d8", "#7a5ab8", "#8a8f99", "#c08a2e"]
## Look fields the randomize button may change.
const CHOICES := {"eye_style": LOOK.EYE_STYLES, "brow_style": LOOK.BROW_STYLES, "mouth": LOOK.MOUTH_STYLES,
	"hair_style": LOOK.HAIR_STYLES, "beard": LOOK.BEARD_STYLES}
const COLORS := {"skin": SKIN, "eyes": EYES, "brow_color": HAIR, "hair": HAIR, "beard_color": HAIR}
const SIZES := ["eye_size", "nose_size", "brow_size", "face", "ears", "height", "weight"]
const SPORTS := {"basquete": ["BASQUETE", VISUAL.CORAL], "tenis": ["TÊNIS", VISUAL.MINT], "volei": ["VÔLEI", VISUAL.LAVENDER]}

var _data: Dictionary = {}
var _section := "rosto"
var _card := PanelContainer.new()
var _chips := HBoxContainer.new()
var _scroll := ScrollContainer.new()
var _body := VBoxContainer.new()


func _ready() -> void:
	add_theme_constant_override("separation", 12)
	size_flags_vertical = SIZE_EXPAND_FILL
	add_child(_card)
	_chips.add_theme_constant_override("separation", 8)
	add_child(_chips)
	_scroll.size_flags_vertical = SIZE_EXPAND_FILL
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	add_child(_scroll)
	_body.size_flags_horizontal = SIZE_EXPAND_FILL
	_body.add_theme_constant_override("separation", 10)
	_scroll.add_child(_body)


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
	var style := VISUAL.surface(Color("#1e2440"), 18, 14, VISUAL.LAVENDER.darkened(0.3))
	style.set_border_width_all(2)
	style.border_width_bottom = 5
	style.shadow_color = Color(VISUAL.LAVENDER, 0.18)
	style.shadow_size = 10
	_card.add_theme_stylebox_override("panel", style)
	var snap := PROGRESS.snapshot()
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 16)
	_card.add_child(row)
	var badge: Control = WIDGETS.LevelBadge.new(84.0)
	badge.level = int(snap.level)
	badge.size_flags_vertical = SIZE_SHRINK_CENTER
	row.add_child(badge)
	var info := VBoxContainer.new()
	info.add_theme_constant_override("separation", 6)
	info.size_flags_horizontal = SIZE_EXPAND_FILL
	row.add_child(info)
	info.add_child(_name_field())
	var bar := ProgressBar.new()
	VISUAL.meter(bar, VISUAL.MINT, 12)
	bar.max_value = maxf(1.0, float(snap.needed))
	bar.value = 0.0
	info.add_child(bar)
	bar.create_tween().tween_property(bar, "value", float(snap.into), 0.5).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	var top := int(PROGRESS.tuning().get("nivel_maximo", 99))
	var xp_line := "NÍVEL MÁXIMO" if int(snap.level) >= top else \
		"%d / %d XP  ·  faltam %d para o NV %d" % [int(snap.into), int(snap.needed), int(snap.needed) - int(snap.into), int(snap.level) + 1]
	info.add_child(VISUAL.label(xp_line, 14, VISUAL.MUTED, VISUAL.NUMBERS))
	var tiles := HBoxContainer.new()
	tiles.add_theme_constant_override("separation", 8)
	info.add_child(tiles)
	var all := LOJA.catalog_ids()
	var owned := 0
	for id in all:
		if id in _data.get("owned", []):
			owned += 1
	tiles.add_child(_tile("CRÉDITOS", str(int(_data.get("credits", 0))), VISUAL.YELLOW))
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
	field.add_theme_font_size_override("font_size", 34)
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
func _build_chips() -> void:
	for child in _chips.get_children():
		child.queue_free()
	for entry in SECTIONS:
		var chip := Button.new()
		chip.text = entry[1]
		var on: bool = entry[0] == _section
		FX.sport_button(chip, VISUAL.LAVENDER if entry[0] != "partidas" else VISUAL.YELLOW, 18, on)
		chip.custom_minimum_size.y = 40
		chip.size_flags_horizontal = SIZE_EXPAND_FILL
		chip.pressed.connect(func():
			if _section == entry[0]:
				return
			_section = entry[0]
			_build_chips()
			_build_body()
			_scroll.scroll_vertical = 0)
		FX.juice(chip, 1.04)
		_chips.add_child(chip)

func _build_body() -> void:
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
			_swatches("PELE", "skin", SKIN)
			_meter("ALTURA", "height", "baixo", "alto")
			_meter("PORTE FÍSICO", "weight", "esguio", "robusto")
		"partidas":
			_build_history()
	if _section != "partidas":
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
	row.add_child(VISUAL.label(low, 13, VISUAL.MUTED))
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
	slider.value_changed.connect(func(v: float): changed.emit(key, v))
	row.add_child(slider)
	row.add_child(VISUAL.label(high, 13, VISUAL.MUTED))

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


# ----------------------------------------------------------------- history ---
func _build_history() -> void:
	var history := PROGRESS.history()
	if history.is_empty():
		var empty := _slot("ÚLTIMAS PARTIDAS")
		var line := VISUAL.label("Nenhuma partida ainda. Jogue basquete, tênis ou vôlei para começar seu histórico!", 16, VISUAL.CREAM)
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
