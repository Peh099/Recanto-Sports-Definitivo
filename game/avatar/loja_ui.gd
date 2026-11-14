extends VBoxContainer
## Shop and inventory screen of the athlete wardrobe (game/avatar/wardrobe.gd).
##
## Layout: featured item banner (shop only), category pills, a grid of item
## cards (icon on a rarity backdrop, name, price or state badge) and a detail
## panel with the main action. Selecting a card tries the item on the preview.
## The wardrobe owns the profile data and saving; this screen only emits intents.
## Item icons: game/avatar/loja/icones/<id>.png (tools/render_icones_loja.gd).

signal selected(id: String)       ## try the item on
signal action(id: String)         ## buy (not owned) or equip/remove (owned)
signal cleared                    ## stop trying on
signal open_shop                  ## inventory empty state: go to the shop

const VISUAL := preload("res://game/ui/recanto/recanto_theme.gd")
const LOOK := preload("res://game/avatar/avatar_look.gd")
const ICONS := "res://game/avatar/loja/icones/%s.png"
const CARD_SIZE := Vector2(152, 206)
const ICON_SIZE := 112
## Item types added with the new base athlete, flagged "NOVO" in the shop.
const NEW_ITEMS := ["top_tshirt", "top_long", "top_hoodie", "bottom_short_short", "bottom_pants", "socks_low",
	"socks_knee", "shoes_low", "shoes_low_black", "cap_back", "bandana", "headphones", "chain", "whistle",
	"sleeve_arm", "watch"]
const CARD_BG := Color("#1b2038")

var mode := "loja"                 ## "loja" or "inventario"
var _data: Dictionary = {}
var _preview := ""
var _selected := ""
var _category := ""
var _grid := GridContainer.new()
var _scroll := ScrollContainer.new()
var _pills := HBoxContainer.new()
var _pill_scroll := ScrollContainer.new()
var _banner := PanelContainer.new()
var _detail := PanelContainer.new()
var _cards := {}
var _grid_key := ""
static var _icon_cache := {}


func _ready() -> void:
	add_theme_constant_override("separation", 12)
	size_flags_vertical = SIZE_EXPAND_FILL
	if mode == "loja":
		add_child(_banner)
	# Categories: one row that scrolls sideways, so the grid keeps its height.
	_pills.add_theme_constant_override("separation", 8)
	_pill_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_pill_scroll.custom_minimum_size.y = 50
	_pill_scroll.add_child(_pills)
	add_child(_pill_scroll)
	_scroll.size_flags_vertical = SIZE_EXPAND_FILL
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	add_child(_scroll)
	_grid.add_theme_constant_override("h_separation", 12)
	_grid.add_theme_constant_override("v_separation", 12)
	_grid.size_flags_horizontal = SIZE_EXPAND_FILL
	_scroll.add_child(_grid)
	_scroll.resized.connect(_fit_columns)
	add_child(_detail)


## Redraws the screen for the profile `data` while `preview` is being tried on.
func refresh(data: Dictionary, preview: String) -> void:
	_data = data
	_preview = preview
	if not _selected.is_empty() and not LOOK.CATALOG.has(_selected):
		_selected = ""
	if not preview.is_empty():
		_selected = preview
	_build_pills()
	var ids := _visible_ids()
	var key := "%s|%s" % [_category, ",".join(ids)]
	if key != _grid_key:
		_grid_key = key
		_build_grid(ids)
	for id in _cards:
		_style_card(id)
	if mode == "loja":
		_build_banner()
	_build_detail()


## Short celebration on the detail panel after a purchase.
func celebrate(id: String) -> void:
	_selected = id
	_build_detail()
	var flash := VISUAL.label("COMPRADO!", 34, VISUAL.YELLOW, VISUAL.DISPLAY)
	flash.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	flash.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	flash.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	flash.add_theme_color_override("font_outline_color", VISUAL.NIGHT)
	flash.add_theme_constant_override("outline_size", 10)
	_detail.add_child(flash)
	flash.pivot_offset = _detail.size * 0.5
	flash.scale = Vector2.ONE * 0.6
	var tween := create_tween()
	tween.tween_property(flash, "scale", Vector2.ONE * 1.1, 0.18).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tween.tween_interval(0.7)
	tween.tween_property(flash, "modulate:a", 0.0, 0.35)
	tween.tween_callback(flash.queue_free)
	if _cards.has(id):
		var card: Control = _cards[id]
		card.pivot_offset = card.size * 0.5
		var pop := create_tween()
		pop.tween_property(card, "scale", Vector2.ONE * 1.08, 0.12)
		pop.tween_property(card, "scale", Vector2.ONE, 0.18)


# ------------------------------------------------------------------ data ---
func _owned(id: String) -> bool:
	return id in _data.get("owned", [])

func _equipped(id: String) -> bool:
	var item: Dictionary = LOOK.CATALOG[id]
	return _data.look.equipped.get(item.slot) == id

func _slot_label(slot: String) -> String:
	for entry in LOOK.SHOP_SLOTS:
		if entry[0] == slot:
			return entry[1]
	return slot

func _all_ids() -> Array:
	var ids := []
	for entry in LOOK.SHOP_SLOTS:
		for id in LOOK.CATALOG:
			if LOOK.CATALOG[id].slot == entry[0] and (mode == "loja" or _owned(id)):
				ids.append(id)
	return ids

func _visible_ids() -> Array:
	var out := []
	for id in _all_ids():
		if _category.is_empty() or (_category == "novo" and id in NEW_ITEMS) or LOOK.CATALOG[id].slot == _category:
			out.append(id)
	return out

static func icon(id: String) -> Texture2D:
	if _icon_cache.has(id):
		return _icon_cache[id]
	var path := ICONS % id
	_icon_cache[id] = load(path) if ResourceLoader.exists(path) else null
	return _icon_cache[id]


# ------------------------------------------------------------- building ---
func _pill(text: String, active: bool, on_press: Callable) -> Button:
	var pill := Button.new()
	pill.text = text
	VISUAL.button(pill, "primary" if active else "secondary")
	pill.custom_minimum_size.y = 38
	for state in ["normal", "hover", "pressed", "disabled"]:
		var box := pill.get_theme_stylebox(state).duplicate() as StyleBoxFlat
		box.set_corner_radius_all(19)
		box.content_margin_left = 16
		box.content_margin_right = 16
		box.content_margin_top = 6
		box.content_margin_bottom = 6
		pill.add_theme_stylebox_override(state, box)
	pill.add_theme_font_size_override("font_size", 15)
	pill.pressed.connect(on_press)
	return pill

func _build_pills() -> void:
	for child in _pills.get_children():
		child.queue_free()
	var all := _all_ids()
	var counts := {}
	for id in all:
		var slot: String = LOOK.CATALOG[id].slot
		counts[slot] = int(counts.get(slot, 0)) + 1
	_pills.add_child(_pill("Tudo · %d" % all.size(), _category.is_empty(), _set_category.bind("")))
	if mode == "loja":
		_pills.add_child(_pill("★ Novidades", _category == "novo", _set_category.bind("novo")))
	for entry in LOOK.SHOP_SLOTS:
		if counts.has(entry[0]):
			_pills.add_child(_pill("%s · %d" % [entry[1], counts[entry[0]]], _category == entry[0], _set_category.bind(entry[0])))

func _set_category(category: String) -> void:
	_category = category
	_scroll.scroll_vertical = 0
	refresh(_data, _preview)

func _fit_columns() -> void:
	_grid.columns = maxi(2, int((_scroll.size.x - 8) / (CARD_SIZE.x + 12)))

func _build_grid(ids: Array) -> void:
	for child in _grid.get_children():
		child.queue_free()
	_cards.clear()
	if ids.is_empty():
		var empty := VBoxContainer.new()
		empty.add_child(VISUAL.label("Nada por aqui ainda." if mode == "inventario" else "Nenhum item nesta categoria.", 20, VISUAL.CREAM, VISUAL.DISPLAY))
		if mode == "inventario":
			empty.add_child(VISUAL.label("Itens comprados na Loja aparecem aqui para equipar.", 16, VISUAL.MUTED))
			var go := Button.new()
			go.text = "Ir para a Loja"
			VISUAL.button(go, "primary")
			go.pressed.connect(func(): open_shop.emit())
			empty.add_child(go)
		_grid.add_child(empty)
		return
	for id in ids:
		var card := _card(id)
		_grid.add_child(card)
		_cards[id] = card
	_fit_columns()

func _icon_box(id: String, size: int) -> PanelContainer:
	var tier: Array = LOOK.rarity(id)
	var box := PanelContainer.new()
	box.mouse_filter = MOUSE_FILTER_IGNORE
	# A backdrop tinted by the rarity color.
	var style := VISUAL.surface(CARD_BG.lerp(tier[1], 0.22), 12, 4)
	style.set_border_width_all(0)
	box.add_theme_stylebox_override("panel", style)
	var picture := TextureRect.new()
	picture.mouse_filter = MOUSE_FILTER_IGNORE
	picture.custom_minimum_size = Vector2(size, size)
	picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	picture.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	picture.texture = icon(id)
	box.add_child(picture)
	if picture.texture == null:
		var initials := VISUAL.label(String(LOOK.CATALOG[id].name).left(2).to_upper(), int(size * 0.35), VISUAL.CREAM, VISUAL.DISPLAY)
		initials.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		initials.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		box.add_child(initials)
	return box

func _coin(size: int) -> Control:
	var coin := Control.new()
	coin.custom_minimum_size = Vector2(size, size)
	coin.mouse_filter = MOUSE_FILTER_IGNORE
	coin.draw.connect(func():
		var r := size * 0.5
		coin.draw_circle(Vector2(r, r), r, VISUAL.YELLOW.darkened(0.25))
		coin.draw_circle(Vector2(r, r - 1), r - 1.5, VISUAL.YELLOW)
		coin.draw_circle(Vector2(r, r - 1), r * 0.55, VISUAL.YELLOW.darkened(0.12)))
	return coin

func _price(value: int, pixels: int, affordable := true) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.mouse_filter = MOUSE_FILTER_IGNORE
	row.add_theme_constant_override("separation", 6)
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	var coin := _coin(pixels)
	coin.size_flags_vertical = SIZE_SHRINK_CENTER
	row.add_child(coin)
	row.add_child(VISUAL.label(str(value), pixels, VISUAL.CREAM if affordable else VISUAL.CORAL, VISUAL.NUMBERS))
	return row

func _badge(text: String, color: Color) -> PanelContainer:
	var badge := PanelContainer.new()
	badge.mouse_filter = MOUSE_FILTER_IGNORE
	badge.add_theme_stylebox_override("panel", VISUAL.surface(color, 8, 3, color))
	var label := VISUAL.label(text, 12, VISUAL.NIGHT, VISUAL.DISPLAY)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	badge.add_child(label)
	return badge

func _card(id: String) -> Button:
	var item: Dictionary = LOOK.CATALOG[id]
	var card := Button.new()
	card.custom_minimum_size = CARD_SIZE
	card.size_flags_horizontal = SIZE_EXPAND_FILL   # cards share the row width
	card.focus_mode = FOCUS_ALL
	card.pressed.connect(_choose.bind(id))
	var column := VBoxContainer.new()
	column.mouse_filter = MOUSE_FILTER_IGNORE
	column.add_theme_constant_override("separation", 6)
	column.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	column.offset_left = 8
	column.offset_right = -8
	column.offset_top = 8
	column.offset_bottom = -8
	card.add_child(column)
	column.add_child(_icon_box(id, ICON_SIZE))
	var name := VISUAL.label(item.name, 15, VISUAL.CREAM)
	name.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	name.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	name.custom_minimum_size.y = 38
	name.mouse_filter = MOUSE_FILTER_IGNORE
	column.add_child(name)
	var footer := HBoxContainer.new()
	footer.name = "Rodape"
	footer.mouse_filter = MOUSE_FILTER_IGNORE
	footer.alignment = BoxContainer.ALIGNMENT_CENTER
	column.add_child(footer)
	if mode == "loja" and id in NEW_ITEMS:
		var ribbon := _badge("NOVO", VISUAL.CORAL)
		ribbon.position = Vector2(4, 4)
		card.add_child(ribbon)
	return card

func _style_card(id: String) -> void:
	var card: Button = _cards[id]
	var tier: Array = LOOK.rarity(id)
	var chosen := id == _selected
	var base := VISUAL.surface(CARD_BG, 16, 0, tier[1].darkened(0.35))
	base.set_border_width_all(2)
	base.border_width_top = 5
	base.border_color = tier[1].darkened(0.2)
	var hover := base.duplicate() as StyleBoxFlat
	hover.bg_color = CARD_BG.lightened(0.08)
	hover.border_color = tier[1]
	var picked := base.duplicate() as StyleBoxFlat
	picked.bg_color = CARD_BG.lightened(0.1)
	picked.border_color = VISUAL.YELLOW
	picked.set_border_width_all(3)
	picked.border_width_top = 5
	card.add_theme_stylebox_override("normal", picked if chosen else base)
	card.add_theme_stylebox_override("hover", picked if chosen else hover)
	card.add_theme_stylebox_override("pressed", picked)
	card.add_theme_stylebox_override("focus", VISUAL.focus())
	var footer := card.find_child("Rodape", true, false) as HBoxContainer
	for child in footer.get_children():
		child.queue_free()
	if _equipped(id):
		footer.add_child(_badge("EQUIPADO", VISUAL.YELLOW))
	elif _owned(id):
		footer.add_child(_badge("ADQUIRIDO", VISUAL.MINT))
	elif id == _preview:
		footer.add_child(_badge("PROVANDO", VISUAL.LAVENDER))
	else:
		footer.add_child(_price(int(LOOK.CATALOG[id].price), 17, int(_data.credits) >= int(LOOK.CATALOG[id].price)))

func _featured() -> String:
	var pool := []
	for id in LOOK.CATALOG:
		if LOOK.CATALOG[id].has("part") and int(LOOK.CATALOG[id].price) >= 110 and not _owned(id):
			pool.append(id)
	if pool.is_empty():
		return ""
	pool.sort()
	var week := int(Time.get_unix_time_from_system() / 604800.0)
	return pool[week % pool.size()]

func _build_banner() -> void:
	for child in _banner.get_children():
		child.queue_free()
	var id := _featured()
	# The banner gives way to the detail panel once an item is picked.
	_banner.visible = not id.is_empty() and _category.is_empty() and _selected.is_empty()
	if not _banner.visible:
		return
	var item: Dictionary = LOOK.CATALOG[id]
	var tier: Array = LOOK.rarity(id)
	var style := VISUAL.surface(Color("#2c2357"), 16, 10, VISUAL.YELLOW)
	style.set_border_width_all(2)
	style.shadow_color = Color(VISUAL.YELLOW, 0.18)
	style.shadow_size = 10
	_banner.add_theme_stylebox_override("panel", style)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 16)
	_banner.add_child(row)
	row.add_child(_icon_box(id, 76))
	var info := VBoxContainer.new()
	info.add_theme_constant_override("separation", 0)
	info.size_flags_horizontal = SIZE_EXPAND_FILL
	row.add_child(info)
	info.add_child(VISUAL.label("★ DESTAQUE DA SEMANA", 15, VISUAL.YELLOW, VISUAL.DISPLAY))
	info.add_child(VISUAL.label(String(item.name).to_upper(), 26, VISUAL.CREAM, VISUAL.DISPLAY))
	var bottom := HBoxContainer.new()
	bottom.add_child(VISUAL.label("%s · %s" % [tier[0], _slot_label(item.slot)], 15, tier[1]))
	bottom.add_child(_price(int(item.price), 20, int(_data.credits) >= int(item.price)))
	var spacer := Control.new()
	spacer.size_flags_horizontal = SIZE_EXPAND_FILL
	bottom.add_child(spacer)
	var see := Button.new()
	see.text = "Provar"
	VISUAL.button(see, "primary")
	see.custom_minimum_size = Vector2(120, 40)
	see.pressed.connect(_choose.bind(id))
	bottom.add_child(see)
	info.add_child(bottom)

func _build_detail() -> void:
	for child in _detail.get_children():
		child.queue_free()
	var style := VISUAL.surface(Color("#1e2440"), 16, 10)
	_detail.add_theme_stylebox_override("panel", style)
	_detail.visible = not (_selected.is_empty() and mode == "loja")
	if _selected.is_empty():
		var hint := VISUAL.label("Toque num item para provar no atleta." if mode == "loja" else "Escolha um item para equipar.", 17, VISUAL.MUTED)
		hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_detail.add_child(hint)
		return
	var id := _selected
	var item: Dictionary = LOOK.CATALOG[id]
	var tier: Array = LOOK.rarity(id)
	style.border_color = tier[1]
	style.set_border_width_all(2)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 14)
	_detail.add_child(row)
	row.add_child(_icon_box(id, 72))
	var info := VBoxContainer.new()
	info.add_theme_constant_override("separation", 4)
	info.size_flags_horizontal = SIZE_EXPAND_FILL
	row.add_child(info)
	var title := HBoxContainer.new()
	title.add_child(VISUAL.label(String(item.name).to_upper(), 24, VISUAL.CREAM, VISUAL.DISPLAY))
	var rarity := VISUAL.label("%s · %s" % [tier[0], _slot_label(item.slot)], 14, tier[1])
	rarity.size_flags_vertical = SIZE_SHRINK_CENTER
	title.add_child(rarity)
	info.add_child(title)
	var desc := VISUAL.label(item.get("desc", ""), 15, VISUAL.MUTED)
	desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	info.add_child(desc)
	var actions := HBoxContainer.new()
	info.add_child(actions)
	var main := Button.new()
	main.size_flags_horizontal = SIZE_EXPAND_FILL
	var price := int(item.price)
	var credits := int(_data.credits)
	if _equipped(id):
		main.text = "Remover"
		VISUAL.button(main, "secondary")
	elif _owned(id):
		main.text = "Equipar"
		VISUAL.button(main, "primary", VISUAL.MINT)
	elif credits >= price:
		main.text = "Comprar · %d créditos" % price
		VISUAL.button(main, "primary")
	else:
		main.text = "Faltam %d créditos" % (price - credits)
		VISUAL.button(main, "primary")
		main.disabled = true
	main.pressed.connect(func(): action.emit(id))
	actions.add_child(main)
	if id == _preview:
		var off := Button.new()
		off.text = "Tirar"
		VISUAL.button(off)
		off.custom_minimum_size.x = 90
		off.pressed.connect(func():
			_selected = ""
			cleared.emit())
		actions.add_child(off)

func _choose(id: String) -> void:
	_selected = id
	selected.emit(id)
