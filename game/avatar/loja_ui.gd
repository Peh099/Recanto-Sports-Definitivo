extends VBoxContainer
## Shop and inventory screen of the athlete wardrobe (game/avatar/wardrobe.gd).
##
## Layout: featured item banner with its weekly countdown (shop only) or the
## collection panel (inventory only), category pills, a grid of item cards and
## a detail panel with the main action. Cards read like game loot: a glow and
## stars in the rarity color, a light sweep on Épico and Lendário items and a
## hover pop. A purchase opens a full-screen "new item" reveal.
## Selecting a card tries the item on the preview.
## The wardrobe owns the profile data and saving; this screen only emits intents.
## Item icons: game/avatar/loja/icones/<id>.png (tools/render_icones_loja.gd).

signal selected(id: String)       ## try the item on
signal action(id: String)         ## buy (not owned) or equip/remove (owned)
signal cleared                    ## stop trying on
signal open_shop                  ## inventory empty state: go to the shop

const VISUAL := preload("res://game/ui/recanto/recanto_theme.gd")
const FX := preload("res://game/ui/recanto/menu_fx.gd")
const LOOK := preload("res://game/avatar/avatar_look.gd")
const ICONS := "res://game/avatar/loja/icones/%s.png"
const SFX_UNLOCK := preload("res://game/sfx/Ui/cozy/Actions/Unlock_04.ogg")
const SFX_ERROR := preload("res://game/sfx/Ui/cozy/Negative/Error_06.ogg")
const CARD_SIZE := Vector2(148, 188)
const ICON_SIZE := 100
## Catalog groups shown alongside the equipment slots.
const CATEGORY_FILTERS := {"basquete": "Basquete", "tenis": "Tênis", "volei": "Vôlei", "futebol": "Futebol", "golfe": "Golfe", "sinuca": "Sinuca", "natal": "Natal"}
const EQUIPPED_CATEGORY := "equipados"
## Latest additions, flagged "NOVO" in the shop.
const NEW_ITEMS := ["colete_tech_preto", "colete_tech_areia", "jaqueta_track_brasil", "jaqueta_track_neon",
	"hoodie_menta", "hoodie_coral", "shorts_tech_grafite", "shorts_tech_creme",
	"oculos_visor_neon", "oculos_visor_ouro", "mochila_tech_preta", "mochila_tech_branca",
	"corrente_prata_gelo", "luvas_treino_neon", "manguito_branco_ouro",
	"tenis_runner_neon", "tenis_retro_menta",
	"uniform_basket_neon", "uniform_tennis_slam", "uniform_volley_ouro",
	"top_polo", "bottom_baggy", "crown_gold", "cap_black", "beanie_mint", "glasses_aviator",
	"earrings_hoop", "leg_sleeve", "leg_sleeve_white", "racket_back",
	"uniform_fut_preto_branco", "uniform_fut_rubro_negro", "uniform_fut_faixa_azul", "uniform_fut_canarinho",
	"uniform_fut_grena", "uniform_fut_goleiro_neon", "chuteira_neon", "chuteira_classica", "chuteira_fogo",
	"luvas_goleiro_verde", "luvas_goleiro_laranja", "caneleira_preta", "caneleira_azul", "bracadeira_capitao",
	"uniform_golfe_verde_clube", "uniform_golfe_ceu_listrado", "uniform_golfe_rosa_caqui", "uniform_golfe_marinho",
	"uniform_golfe_por_do_sol", "sapato_golfe_classico", "sapato_golfe_preto", "luva_golfe_branca", "luva_golfe_preta",
	"bolsa_tacos_verde", "bolsa_tacos_vermelha", "viseira_golfe", "bone_golfe",
	"camisa_sinuca_petroleo", "bermuda_sinuca_jeans", "chinelo_sinuca", "bone_sinuca_petroleo",
	"luva_sinuca_petroleo", "luva_sinuca_grafite",
	"camisa_sinuca_torneio", "calca_sinuca_torneio", "sapato_sinuca_torneio",
	"camisa_sinuca_casual", "bermuda_sinuca_casual", "tenis_sinuca_coral",
	"camisa_sinuca_street", "calca_sinuca_street", "tenis_sinuca_street",
	"sueter_natal_pinheiros", "camiseta_natal_papai", "camiseta_natal_pinheiro", "bermuda_natal_vinho",
	"gorro_natal_vermelho", "gorro_natal_verde", "mochila_natal_presente", "mochila_natal_pinheiro",
	"mochila_natal_papai", "watch_digital_coral", "watch_analog_steel", "watch_analog_gold"]
const CARD_BG := Color("#1b2038")
## Rarity tiers (LOOK.RARITIES order) that get the moving light sweep.
const SHINY_FROM := 2
## The featured item rotates every week (seconds).
const WEEK := 604800
## Progressive card creation: fill the visible grid immediately, stream the rest at 60 FPS.
const INITIAL_BATCH := 12
const FRAME_BATCH := 3

var mode := "loja"                 ## "loja" or "inventario"
var _data: Dictionary = {}
var _preview := ""
var _selected := ""
var _category := ""
var _scroll_content := VBoxContainer.new()
var _grid := GridContainer.new()
var _empty_box := VBoxContainer.new()
var _scroll := ScrollContainer.new()
var _pills := HBoxContainer.new()
var _pill_scroll := ScrollContainer.new()
var _banner := PanelContainer.new()
var _collection := PanelContainer.new()
var _detail := PanelContainer.new()
var _card_pool := {}
var _cards := {}
var _grid_key := ""
var _pills_key := ""
var _banner_key := ""
var _collection_key := ""
var _pending_ids: Array = []
var _pending_cursor := 0
var _countdown: Label
var _countdown_clock := Timer.new()
var _reveal_layer: CanvasLayer
## Gamepad: the button of the banner (PROVAR) and the detail's main action,
## for focus moves; and whether the next detail should take the focus.
var _banner_button: Button
var _detail_button: Button
var _focus_detail := false
static var _icon_cache := {}
static var _catalog_ids_cache: Array = []
static var _glow_cache := {}
static var _card_style_cache := {}
static var _focus_style_cache: StyleBox
static var _icon_box_style_cache := {}
static var _badge_style_cache := {}
static var _pill_style_cache := {}


func _ready() -> void:
	set_process(false)
	add_theme_constant_override("separation", 12)
	# The reveal lives on its own canvas layer, so it closes with the screen.
	visibility_changed.connect(func():
		if is_visible_in_tree():
			if _pending_cursor < _pending_ids.size():
				set_process(true)
			reset_inventory_category()
		else:
			set_process(false)
			if _reveal_layer != null and is_instance_valid(_reveal_layer):
				_reveal_layer.queue_free())
	size_flags_vertical = SIZE_EXPAND_FILL
	if mode == "loja":
		add_child(_banner)
		_countdown_clock.wait_time = 30.0
		_countdown_clock.timeout.connect(_tick_countdown)
		add_child(_countdown_clock)
		_countdown_clock.start()
	else:
		_category = EQUIPPED_CATEGORY
		add_child(_collection)
	# Categories: one row that scrolls sideways with clear left/right nudge buttons.
	var pill_bar := HBoxContainer.new()
	pill_bar.add_theme_constant_override("separation", 6)
	var scroll_left := Button.new()
	scroll_left.text = "‹"
	scroll_left.custom_minimum_size = Vector2(30, 38)
	VISUAL.button(scroll_left)
	scroll_left.pressed.connect(func(): _pill_scroll.scroll_horizontal = maxi(0, _pill_scroll.scroll_horizontal - 220))
	pill_bar.add_child(scroll_left)
	_pills.add_theme_constant_override("separation", 8)
	_pill_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_pill_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_NEVER
	_pill_scroll.size_flags_horizontal = SIZE_EXPAND_FILL
	_pill_scroll.follow_focus = true
	_pill_scroll.custom_minimum_size.y = 42
	_pill_scroll.add_child(_pills)
	pill_bar.add_child(_pill_scroll)
	var scroll_right := Button.new()
	scroll_right.text = "›"
	scroll_right.custom_minimum_size = Vector2(30, 38)
	VISUAL.button(scroll_right)
	scroll_right.pressed.connect(func(): _pill_scroll.scroll_horizontal += 220)
	pill_bar.add_child(scroll_right)
	add_child(pill_bar)
	_scroll.size_flags_vertical = SIZE_EXPAND_FILL
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_scroll.follow_focus = true
	add_child(_scroll)
	_scroll_content.size_flags_horizontal = SIZE_EXPAND_FILL
	_scroll.add_child(_scroll_content)
	_grid.add_theme_constant_override("h_separation", 12)
	_grid.add_theme_constant_override("v_separation", 12)
	_grid.size_flags_horizontal = SIZE_EXPAND_FILL
	_scroll_content.add_child(_grid)
	_empty_box.size_flags_horizontal = SIZE_EXPAND_FILL
	_empty_box.visible = false
	_scroll_content.add_child(_empty_box)
	_scroll.resized.connect(_fit_columns)
	add_child(_detail)

func _process(_delta: float) -> void:
	if _pending_cursor >= _pending_ids.size() or not is_visible_in_tree():
		set_process(false)
		return
	var end := mini(_pending_cursor + FRAME_BATCH, _pending_ids.size())
	while _pending_cursor < end:
		var id: String = _pending_ids[_pending_cursor]
		_pending_cursor += 1
		var card := _ensure_card(id)
		card.visible = true
		_cards[id] = card
		_style_card(id)
	if _pending_cursor >= _pending_ids.size():
		_pending_ids.clear()
		_pending_cursor = 0
		set_process(false)
		_wire_focus.call_deferred()


## Redraws the screen for the profile `data` while `preview` is being tried on.
func refresh(data: Dictionary, preview: String) -> void:
	# The pills and cards are rebuilt: a gamepad keeps its place.
	var had := _focus_in(self)
	var focused_card := ""
	var focused := get_viewport().gui_get_focus_owner() if is_inside_tree() else null
	for id in _cards:
		if _cards[id] == focused:
			focused_card = id
	var on_pill := focused != null and _pills.is_ancestor_of(focused)
	var on_detail := focused != null and _detail.is_ancestor_of(focused)
	var to_detail := _focus_detail
	_data = data
	_preview = preview
	if not _selected.is_empty() and not LOOK.CATALOG.has(_selected):
		_selected = ""
	if not preview.is_empty() and mode == "loja":
		_selected = preview
	_build_pills()
	var ids := _visible_ids()
	if mode == "inventario" and _selected not in ids:
		_selected = ""
	var key := "%s|%s" % [_category, ",".join(ids)]
	if key != _grid_key:
		_grid_key = key
		_build_grid(ids)
	for id in _cards:
		_style_card(id)
	if mode == "loja":
		_build_banner()
	else:
		_build_collection()
	_build_detail()
	_wire_focus.call_deferred()
	if had and not to_detail:
		if on_detail and _detail_button != null:
			_focus_later(_detail_button)
		elif on_pill:
			_focus_later(_active_pill())
		elif _cards.has(focused_card):
			_focus_later(_cards[focused_card])
		else:
			focus_default.call_deferred()


## Full-screen "new item" reveal after a purchase.
func celebrate(id: String) -> void:
	_selected = id
	_build_detail()
	if _cards.has(id):
		var card: Control = _cards[id]
		card.pivot_offset = card.size * 0.5
		var pop := create_tween()
		pop.tween_property(card, "scale", Vector2.ONE * 1.12, 0.12)
		pop.tween_property(card, "scale", Vector2.ONE, 0.2)
	if _reveal_layer != null and is_instance_valid(_reveal_layer):
		_reveal_layer.queue_free()
	var layer := CanvasLayer.new()
	layer.layer = 120
	add_child(layer)
	_reveal_layer = layer
	var reveal := Reveal.new()
	reveal.setup(id, tier(id))
	reveal.equip_now.connect(func(): action.emit(id))
	reveal.closed.connect(layer.queue_free)
	layer.add_child(reveal)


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

## Every item sold in the shop, in shelf order.
static func catalog_ids() -> Array:
	if _catalog_ids_cache.is_empty():
		for entry in LOOK.SHOP_SLOTS:
			for id in LOOK.CATALOG:
				if LOOK.CATALOG[id].slot == entry[0] and not LOOK.CATALOG[id].get("bots_only", false):
					_catalog_ids_cache.append(id)
	return _catalog_ids_cache

func _all_ids() -> Array:
	var ids := []
	for id in catalog_ids():
		if mode == "loja" or _owned(id):
			ids.append(id)
	return ids

func _visible_ids() -> Array:
	if _category == EQUIPPED_CATEGORY:
		return _all_ids().filter(_equipped)
	var out := []
	for id in _all_ids():
		if _category.is_empty() or (_category == "novo" and id in NEW_ITEMS) \
				or (_category in CATEGORY_FILTERS and _in_catalog_group(id, _category)) or LOOK.CATALOG[id].slot == _category:
			out.append(id)
	return out

func _in_catalog_group(id: String, group: String) -> bool:
	var item: Dictionary = LOOK.CATALOG[id]
	return item.get("sport", "") == group or item.get("collection", "") == group

static func preload_icons_async(limit := 16) -> void:
	var ids := catalog_ids()
	for i in mini(limit, ids.size()):
		var id: String = ids[i]
		if _icon_cache.has(id):
			continue
		var path := ICONS % id
		if ResourceLoader.exists(path) and ResourceLoader.load_threaded_get_status(path) == ResourceLoader.THREAD_LOAD_INVALID_RESOURCE:
			ResourceLoader.load_threaded_request(path)

static func icon(id: String) -> Texture2D:
	if _icon_cache.has(id):
		return _icon_cache[id]
	var path := ICONS % id
	var status := ResourceLoader.load_threaded_get_status(path)
	if status == ResourceLoader.THREAD_LOAD_LOADED or status == ResourceLoader.THREAD_LOAD_IN_PROGRESS:
		_icon_cache[id] = ResourceLoader.load_threaded_get(path)
		return _icon_cache[id]
	_icon_cache[id] = load(path) if ResourceLoader.exists(path) else null
	return _icon_cache[id]

## Rarity tier of an item: 0 Comum, 1 Raro, 2 Épico, 3 Lendário (LOOK.RARITIES).
static func tier(id: String) -> int:
	var price := int(LOOK.CATALOG.get(id, {}).get("price", 0))
	for i in LOOK.RARITIES.size():
		if price <= int(LOOK.RARITIES[i][0]):
			return i
	return LOOK.RARITIES.size() - 1

static func tier_name(index: int) -> String:
	return String(LOOK.RARITIES[index][1])

static func tier_color(index: int) -> Color:
	return LOOK.RARITIES[index][2]

## Style level: the sum of the stars of every equipped item.
static func style_level(equipped: Dictionary) -> int:
	var total := 0
	for slot in equipped:
		var id := String(equipped[slot])
		if LOOK.CATALOG.has(id):
			total += tier(id) + 1
	return total

## Seconds until the featured item changes.
static func seconds_to_rotation(now: float) -> int:
	return WEEK - (int(now) % WEEK)

static func countdown_text(seconds: int) -> String:
	var days := seconds / 86400
	var hours := (seconds % 86400) / 3600
	var minutes := (seconds % 3600) / 60
	if days > 0:
		return "%dd %02dh" % [days, hours]
	return "%02dh %02dm" % [hours, minutes]


# ------------------------------------------------------------- building ---
static func _pill_styles(active: bool) -> Dictionary:
	if not _pill_style_cache.has(active):
		var tmp := Button.new()
		VISUAL.button(tmp, "primary" if active else "secondary")
		var styles := {}
		for state in ["normal", "hover", "pressed", "disabled"]:
			var box := tmp.get_theme_stylebox(state).duplicate() as StyleBoxFlat
			box.set_corner_radius_all(19)
			box.content_margin_left = 16
			box.content_margin_right = 16
			box.content_margin_top = 6
			box.content_margin_bottom = 6
			styles[state] = box
		tmp.free()
		_pill_style_cache[active] = styles
	return _pill_style_cache[active]

func _pill(text: String, active: bool, on_press: Callable) -> Button:
	var pill := Button.new()
	pill.text = text
	VISUAL.button(pill, "primary" if active else "secondary")
	pill.custom_minimum_size.y = 38
	var styles := _pill_styles(active)
	for state in styles:
		pill.add_theme_stylebox_override(state, styles[state])
	pill.add_theme_font_size_override("font_size", 15)
	pill.pressed.connect(on_press)
	pill.set_meta("ativa", active)
	FX.juice(pill, 1.04)
	return pill

func _build_pills() -> void:
	var all := _all_ids()
	var equipped_count := all.filter(_equipped).size() if mode == "inventario" else 0
	var pkey := "%s|%s|%d|%d" % [mode, _category, all.size(), equipped_count]
	if pkey == _pills_key:
		return
	_pills_key = pkey
	for child in _pills.get_children():
		child.queue_free()
	var counts := {}
	for id in all:
		var slot: String = LOOK.CATALOG[id].slot
		counts[slot] = int(counts.get(slot, 0)) + 1
	if mode == "inventario":
		_pills.add_child(_pill("Equipados · %d" % equipped_count, _category == EQUIPPED_CATEGORY,
			_set_category.bind(EQUIPPED_CATEGORY)))
	_pills.add_child(_pill("Tudo · %d" % all.size(), _category.is_empty(), _set_category.bind("")))
	if mode == "loja":
		_pills.add_child(_pill("★ Novidades", _category == "novo", _set_category.bind("novo")))
	for group in CATEGORY_FILTERS:
		var count := all.filter(func(id): return _in_catalog_group(id, group)).size()
		if count > 0:
			_pills.add_child(_pill("%s · %d" % [CATEGORY_FILTERS[group], count], _category == group, _set_category.bind(group)))
	for entry in LOOK.SHOP_SLOTS:
		if counts.has(entry[0]):
			_pills.add_child(_pill("%s · %d" % [entry[1], counts[entry[0]]], _category == entry[0], _set_category.bind(entry[0])))

func _set_category(category: String) -> void:
	_category = category
	_scroll.scroll_vertical = 0
	refresh(_data, _preview)

## Updates the default inventory category before refresh() so opening never rebuilds twice.
func prepare_inventory_category(data: Dictionary) -> void:
	if mode != "inventario" or data.is_empty():
		return
	_data = data
	var owned_ids := _all_ids()
	var equipped_count := owned_ids.filter(_equipped).size()
	var target := EQUIPPED_CATEGORY if equipped_count > 0 or owned_ids.is_empty() else ""
	if _category != target:
		_category = target
		_selected = ""

func reset_inventory_category() -> void:
	if mode != "inventario" or _data.is_empty():
		return
	var owned_ids := _all_ids()
	var equipped_count := owned_ids.filter(_equipped).size()
	var target := EQUIPPED_CATEGORY if equipped_count > 0 or owned_ids.is_empty() else ""
	if _category == target:
		return
	_selected = ""
	_set_category(target)

func _fit_columns() -> void:
	var cols := maxi(2, int((_scroll.size.x - 8) / (CARD_SIZE.x + 12)))
	if _grid.columns != cols:
		_grid.columns = cols

func _ensure_card(id: String) -> Button:
	if _card_pool.has(id):
		return _card_pool[id]
	var card := _card(id)
	_grid.add_child(card)
	_card_pool[id] = card
	return card

func _build_grid(ids: Array) -> void:
	_pending_ids.clear()
	_pending_cursor = 0
	set_process(false)
	_cards.clear()
	for child in _empty_box.get_children():
		child.queue_free()
	if ids.is_empty():
		_grid.visible = false
		_empty_box.visible = true
		if _category == EQUIPPED_CATEGORY:
			_empty_box.add_child(VISUAL.label("Nenhum item equipado", 20, VISUAL.CREAM, VISUAL.DISPLAY))
			var all_items := _pill("Ver todos os itens", false, _set_category.bind(""))
			_empty_box.add_child(all_items)
		elif mode == "inventario":
			_empty_box.add_child(VISUAL.label("Nada por aqui ainda.", 20, VISUAL.CREAM, VISUAL.DISPLAY))
			_empty_box.add_child(VISUAL.label("Itens comprados na Loja aparecem aqui para equipar.", 16, VISUAL.MUTED))
			var go := Button.new()
			go.text = "Ir para a Loja"
			VISUAL.button(go, "primary")
			go.pressed.connect(func(): open_shop.emit())
			FX.juice(go)
			_empty_box.add_child(go)
		else:
			_empty_box.add_child(VISUAL.label("Nenhum item nesta categoria.", 20, VISUAL.CREAM, VISUAL.DISPLAY))
		return
	_empty_box.visible = false
	_grid.visible = true
	var wanted := {}
	for id in ids:
		wanted[id] = true
	for pool_id in _card_pool:
		if not wanted.has(pool_id):
			(_card_pool[pool_id] as Button).visible = false
	var shown_now := 0
	for id in ids:
		if _card_pool.has(id):
			var existing: Button = _card_pool[id]
			existing.visible = true
			if existing.get_index() != shown_now:
				_grid.move_child(existing, shown_now)
			_cards[id] = existing
			shown_now += 1
		elif shown_now < INITIAL_BATCH:
			var card := _ensure_card(id)
			card.visible = true
			if card.get_index() != shown_now:
				_grid.move_child(card, shown_now)
			_cards[id] = card
			shown_now += 1
		else:
			_pending_ids.append(id)
	_fit_columns()
	if not _pending_ids.is_empty() and is_visible_in_tree():
		set_process(true)

## Row of four stars, the first `index + 1` lit in the rarity color.
static func stars(index: int, pixels: int) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.mouse_filter = MOUSE_FILTER_IGNORE
	row.add_theme_constant_override("separation", 0)
	for i in LOOK.RARITIES.size():
		var star := VISUAL.label("★", pixels, tier_color(index) if i <= index else Color(VISUAL.CREAM, 0.16), VISUAL.DISPLAY)
		star.add_theme_color_override("font_outline_color", Color(VISUAL.NIGHT, 0.85))
		star.add_theme_constant_override("outline_size", 4)
		star.mouse_filter = MOUSE_FILTER_IGNORE
		row.add_child(star)
	return row

## Compact 2-label star row for item cards (half the TextServer nodes vs 4 individual labels).
static func _card_stars(index: int, pixels: int) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.mouse_filter = MOUSE_FILTER_IGNORE
	row.add_theme_constant_override("separation", 0)
	var lit := VISUAL.label("★".repeat(index + 1), pixels, tier_color(index), VISUAL.DISPLAY)
	lit.add_theme_color_override("font_outline_color", Color(VISUAL.NIGHT, 0.85))
	lit.add_theme_constant_override("outline_size", 4)
	lit.mouse_filter = MOUSE_FILTER_IGNORE
	row.add_child(lit)
	var rem := LOOK.RARITIES.size() - (index + 1)
	if rem > 0:
		var dim := VISUAL.label("★".repeat(rem), pixels, Color(VISUAL.CREAM, 0.16), VISUAL.DISPLAY)
		dim.add_theme_color_override("font_outline_color", Color(VISUAL.NIGHT, 0.85))
		dim.add_theme_constant_override("outline_size", 4)
		dim.mouse_filter = MOUSE_FILTER_IGNORE
		row.add_child(dim)
	return row

## Radial glow in the rarity color, brighter for rarer items (cached per color/strength).
static func _glow(color: Color, strength: float) -> TextureRect:
	var key := "%s|%.2f" % [color.to_html(false), strength]
	var texture: GradientTexture2D = _glow_cache.get(key)
	if texture == null:
		var ramp := Gradient.new()
		ramp.offsets = PackedFloat32Array([0.0, 0.7, 1.0])
		ramp.colors = PackedColorArray([Color(color, strength), Color(color, strength * 0.25), Color(color, 0.0)])
		texture = GradientTexture2D.new()
		texture.gradient = ramp
		texture.fill = GradientTexture2D.FILL_RADIAL
		texture.fill_from = Vector2(0.5, 0.55)
		texture.fill_to = Vector2(1.0, 1.0)
		texture.width = 64
		texture.height = 64
		_glow_cache[key] = texture
	var glow := TextureRect.new()
	glow.texture = texture
	glow.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	glow.stretch_mode = TextureRect.STRETCH_SCALE
	glow.mouse_filter = MOUSE_FILTER_IGNORE
	return glow

## A slanted band of light that sweeps across `host` every few seconds.
static func add_shine(host: Control, tint: Color, every: float, alpha := 0.18) -> void:
	host.clip_contents = true
	var shine := Control.new()
	shine.mouse_filter = MOUSE_FILTER_IGNORE
	shine.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	shine.set_meta("phase", 0.0)
	shine.draw.connect(func():
		var w := shine.size.x
		var h := shine.size.y
		var x := lerpf(-h, w + h * 0.6, float(shine.get_meta("phase")))
		var band := maxf(18.0, w * 0.14)
		shine.draw_colored_polygon(PackedVector2Array([Vector2(x, 0), Vector2(x + band, 0),
			Vector2(x + band - h * 0.45, h), Vector2(x - h * 0.45, h)]), Color(tint, alpha)))
	host.add_child(shine)
	var sweep := shine.create_tween().set_loops()
	sweep.tween_interval(randf_range(0.0, every))
	sweep.tween_method(func(v: float):
		if not shine.is_visible_in_tree():
			return
		shine.set_meta("phase", v)
		shine.queue_redraw(), 0.0, 1.0, 0.85).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	sweep.tween_interval(every)

func _icon_box(id: String, size: int, with_stars := false) -> PanelContainer:
	var index := tier(id)
	var color := tier_color(index)
	var box := PanelContainer.new()
	box.mouse_filter = MOUSE_FILTER_IGNORE
	if not _icon_box_style_cache.has(index):
		var style := VISUAL.surface(CARD_BG.lerp(color, 0.16), 12, 4)
		style.set_border_width_all(0)
		_icon_box_style_cache[index] = style
	box.add_theme_stylebox_override("panel", _icon_box_style_cache[index])
	box.add_child(_glow(color, 0.35 + 0.15 * index))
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
	if with_stars:
		var corner := MarginContainer.new()
		corner.mouse_filter = MOUSE_FILTER_IGNORE
		corner.add_theme_constant_override("margin_right", 2)
		var row := _card_stars(index, 17)
		row.size_flags_horizontal = SIZE_SHRINK_END
		row.size_flags_vertical = SIZE_SHRINK_END
		corner.add_child(row)
		box.add_child(corner)
	return box

func _coin(size: int) -> Control:
	return coin(size)

## Gold coin drawn in code (no texture needed).
static func coin(size: int) -> Control:
	var disc := Control.new()
	disc.custom_minimum_size = Vector2(size, size)
	disc.mouse_filter = MOUSE_FILTER_IGNORE
	disc.draw.connect(func():
		var r := size * 0.5
		disc.draw_circle(Vector2(r, r), r, VISUAL.YELLOW.darkened(0.25))
		disc.draw_circle(Vector2(r, r - 1), r - 1.5, VISUAL.YELLOW)
		disc.draw_circle(Vector2(r, r - 1), r * 0.55, VISUAL.YELLOW.darkened(0.12))
		disc.draw_arc(Vector2(r, r - 1), r * 0.78, PI * 1.1, PI * 1.45, 8, Color(Color.WHITE, 0.7), maxf(1.0, r * 0.14)))
	return disc

func _price(value: int, pixels: int, affordable := true) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.mouse_filter = MOUSE_FILTER_IGNORE
	row.add_theme_constant_override("separation", 6)
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	var disc := _coin(pixels)
	disc.size_flags_vertical = SIZE_SHRINK_CENTER
	row.add_child(disc)
	row.add_child(VISUAL.label(str(value), pixels, VISUAL.CREAM if affordable else VISUAL.CORAL, VISUAL.NUMBERS))
	return row

static func badge(text: String, color: Color, pixels := 12) -> PanelContainer:
	var tag := PanelContainer.new()
	tag.mouse_filter = MOUSE_FILTER_IGNORE
	var key := color.to_html(false)
	if not _badge_style_cache.has(key):
		var style := VISUAL.surface(color, 8, 3, color.darkened(0.3))
		style.content_margin_left = 8
		style.content_margin_right = 8
		style.border_width_bottom = 2
		_badge_style_cache[key] = style
	tag.add_theme_stylebox_override("panel", _badge_style_cache[key])
	var label := VISUAL.label(text, pixels, VISUAL.NIGHT, VISUAL.DISPLAY)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	tag.add_child(label)
	return tag

func _badge(text: String, color: Color) -> PanelContainer:
	return badge(text, color)

func _card(id: String) -> Button:
	var item: Dictionary = LOOK.CATALOG[id]
	var index := tier(id)
	var card := Button.new()
	card.custom_minimum_size = CARD_SIZE
	card.size_flags_horizontal = SIZE_EXPAND_FILL   # cards share the row width
	card.focus_mode = FOCUS_ALL
	card.pressed.connect(_choose.bind(id))
	var column := VBoxContainer.new()
	column.mouse_filter = MOUSE_FILTER_IGNORE
	column.add_theme_constant_override("separation", 5)
	column.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	column.offset_left = 8
	column.offset_right = -8
	column.offset_top = 8
	column.offset_bottom = -8
	card.add_child(column)
	column.add_child(_icon_box(id, ICON_SIZE, true))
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
	card.set_meta("_rodape", footer)
	if index >= SHINY_FROM:
		add_shine(card, tier_color(index).lightened(0.5), 2.6 if index == 3 else 4.2, 0.14 if index == 3 else 0.1)
	if mode == "loja" and id in NEW_ITEMS:
		var ribbon := _badge("NOVO", VISUAL.CORAL)
		ribbon.position = Vector2(4, 4)
		ribbon.rotation = -0.08
		card.add_child(ribbon)
	FX.juice(card, 1.04)
	return card

static func _card_styles(index: int) -> Dictionary:
	if not _card_style_cache.has(index):
		var color := tier_color(index)
		var bg := CARD_BG.lerp(color, 0.07)
		var base := VISUAL.surface(bg, 16, 0, color.darkened(0.2))
		base.set_border_width_all(2)
		base.border_width_top = 5
		base.border_width_bottom = 4
		base.shadow_color = Color(Color.BLACK, 0.3)
		base.shadow_size = 4
		base.shadow_offset = Vector2(0, 3)
		var hover := base.duplicate() as StyleBoxFlat
		hover.bg_color = bg.lightened(0.08)
		hover.border_color = color.lightened(0.15)
		hover.shadow_color = Color(color, 0.45)
		hover.shadow_size = 12
		hover.shadow_offset = Vector2.ZERO
		var picked := base.duplicate() as StyleBoxFlat
		picked.bg_color = bg.lightened(0.1)
		picked.border_color = VISUAL.YELLOW
		picked.set_border_width_all(3)
		picked.border_width_top = 5
		picked.shadow_color = Color(VISUAL.YELLOW, 0.4)
		picked.shadow_size = 14
		picked.shadow_offset = Vector2.ZERO
		_card_style_cache[index] = {"base": base, "hover": hover, "picked": picked}
	if _focus_style_cache == null:
		_focus_style_cache = VISUAL.focus()
	return _card_style_cache[index]

func _style_card(id: String) -> void:
	var card: Button = _cards[id]
	var chosen := id == _selected
	var equipped := _equipped(id)
	var owned := _owned(id)
	var previewed := id == _preview
	var price := int(LOOK.CATALOG[id].price)
	var affordable := int(_data.credits) >= price
	var sig := "%d|%d|%d|%d|%d" % [int(chosen), int(equipped), int(owned), int(previewed), int(affordable)]
	if String(card.get_meta("_style_sig", "")) == sig:
		return
	card.set_meta("_style_sig", sig)
	var styles := _card_styles(tier(id))
	var have := mode == "loja" and owned
	card.add_theme_stylebox_override("normal", styles.picked if chosen else styles.base)
	card.add_theme_stylebox_override("hover", styles.picked if chosen else styles.hover)
	card.add_theme_stylebox_override("pressed", styles.picked)
	card.add_theme_stylebox_override("focus", _focus_style_cache)
	# Items already bought fade back in the shop, so the new ones stand out.
	card.modulate = Color(0.8, 0.8, 0.85) if have and not chosen else Color.WHITE
	var footer: HBoxContainer = card.get_meta("_rodape", null)
	if footer == null:
		footer = card.find_child("Rodape", true, false) as HBoxContainer
	for child in footer.get_children():
		child.queue_free()
	if equipped:
		footer.add_child(_badge("EQUIPADO", VISUAL.YELLOW))
	elif owned:
		footer.add_child(_badge("ADQUIRIDO", VISUAL.MINT))
	elif previewed:
		footer.add_child(_badge("PROVANDO", VISUAL.LAVENDER))
	else:
		footer.add_child(_price(price, 17, affordable))

func _featured() -> String:
	var pool := []
	for id in LOOK.CATALOG:
		if LOOK.CATALOG[id].has("part") and int(LOOK.CATALOG[id].price) >= 110 and not _owned(id) and not LOOK.CATALOG[id].get("bots_only", false):
			pool.append(id)
	if pool.is_empty():
		return ""
	pool.sort()
	var week := int(Time.get_unix_time_from_system() / float(WEEK))
	return pool[week % pool.size()]

func _tick_countdown() -> void:
	if _countdown != null and is_instance_valid(_countdown):
		_countdown.text = "RENOVA EM %s" %countdown_text(seconds_to_rotation(Time.get_unix_time_from_system()))

func _build_banner() -> void:
	var id := _featured()
	# The banner gives way to the detail panel once an item is picked.
	var show_banner := not id.is_empty() and _category.is_empty() and _selected.is_empty()
	_banner.visible = show_banner
	if not show_banner:
		_banner_key = ""
		return
	var affordable := int(_data.credits) >= int(LOOK.CATALOG[id].price)
	var bkey := "%s|%d" % [id, int(affordable)]
	if bkey == _banner_key:
		return
	_banner_key = bkey
	_banner_button = null
	for child in _banner.get_children():
		child.queue_free()
	_countdown = null
	var item: Dictionary = LOOK.CATALOG[id]
	var index := tier(id)
	var color := tier_color(index)
	var style := VISUAL.surface(Color("#2c2357"), 16, 10, VISUAL.YELLOW)
	style.set_border_width_all(2)
	style.border_width_bottom = 5
	style.shadow_color = Color(VISUAL.YELLOW, 0.22)
	style.shadow_size = 12
	_banner.add_theme_stylebox_override("panel", style)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 16)
	_banner.add_child(row)
	row.add_child(_icon_box(id, 76))
	var info := VBoxContainer.new()
	info.add_theme_constant_override("separation", 0)
	info.size_flags_horizontal = SIZE_EXPAND_FILL
	row.add_child(info)
	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 10)
	top.add_child(VISUAL.label("★ DESTAQUE DA SEMANA", 15, VISUAL.YELLOW, VISUAL.DISPLAY))
	var spacer_top := Control.new()
	spacer_top.size_flags_horizontal = SIZE_EXPAND_FILL
	top.add_child(spacer_top)
	_countdown = VISUAL.label("", 14, VISUAL.CREAM, VISUAL.NUMBERS)
	top.add_child(_countdown)
	_tick_countdown()
	info.add_child(top)
	info.add_child(VISUAL.label(String(item.name).to_upper(), 26, VISUAL.CREAM, VISUAL.DISPLAY))
	var bottom := HBoxContainer.new()
	bottom.add_theme_constant_override("separation", 10)
	var rarity := stars(index, 16)
	rarity.size_flags_vertical = SIZE_SHRINK_CENTER
	bottom.add_child(rarity)
	bottom.add_child(VISUAL.label("%s · %s" % [tier_name(index).to_upper(), _slot_label(item.slot)], 15, color))
	bottom.add_child(_price(int(item.price), 20, int(_data.credits) >= int(item.price)))
	var spacer := Control.new()
	spacer.size_flags_horizontal = SIZE_EXPAND_FILL
	bottom.add_child(spacer)
	var see := Button.new()
	_banner_button = see
	see.text = "PROVAR"
	FX.sport_button(see, VISUAL.YELLOW, 20)
	see.custom_minimum_size = Vector2(120, 40)
	see.pressed.connect(_choose.bind(id))
	FX.juice(see)
	bottom.add_child(see)
	info.add_child(bottom)
	add_shine.call_deferred(_banner, VISUAL.YELLOW, 3.0, 0.08)

## Inventory header: collection progress, items per rarity and style level.
func _build_collection() -> void:
	var all := catalog_ids()
	var owned := 0
	var per_tier := []
	per_tier.resize(LOOK.RARITIES.size())
	per_tier.fill(0)
	for id in all:
		if _owned(id):
			owned += 1
			per_tier[tier(id)] += 1
	var level := style_level(_data.look.equipped)
	var ckey := "%d|%d|%s" % [owned, level, str(per_tier)]
	if ckey == _collection_key:
		return
	_collection_key = ckey
	for child in _collection.get_children():
		child.queue_free()
	var style := VISUAL.surface(Color("#1e2440"), 14, 8, VISUAL.MINT.darkened(0.35))
	style.set_border_width_all(2)
	style.border_width_bottom = 4
	_collection.add_theme_stylebox_override("panel", style)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 14)
	_collection.add_child(row)
	var left := VBoxContainer.new()
	left.add_theme_constant_override("separation", 3)
	left.size_flags_horizontal = SIZE_EXPAND_FILL
	row.add_child(left)
	var head := HBoxContainer.new()
	head.add_child(VISUAL.label("COLEÇÃO", 18, VISUAL.MINT, VISUAL.DISPLAY))
	var gap := Control.new()
	gap.size_flags_horizontal = SIZE_EXPAND_FILL
	head.add_child(gap)
	var percent := roundi(100.0 * owned / maxf(1.0, all.size()))
	head.add_child(VISUAL.label("%d / %d  ·  %d%%" % [owned, all.size(), percent], 15, VISUAL.CREAM, VISUAL.NUMBERS))
	left.add_child(head)
	var bar := ProgressBar.new()
	VISUAL.meter(bar, VISUAL.MINT, 10)
	bar.max_value = maxf(1.0, all.size())
	bar.value = 0
	left.add_child(bar)
	bar.create_tween().tween_property(bar, "value", float(owned), 0.6).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	var tiers := HBoxContainer.new()
	tiers.add_theme_constant_override("separation", 12)
	for i in LOOK.RARITIES.size():
		var chip := HBoxContainer.new()
		chip.add_theme_constant_override("separation", 4)
		chip.add_child(VISUAL.label("★", 14, tier_color(i), VISUAL.DISPLAY))
		chip.add_child(VISUAL.label("%s %d" % [tier_name(i), per_tier[i]], 13, tier_color(i).lightened(0.2)))
		tiers.add_child(chip)
	left.add_child(tiers)
	# Style level: a medal with the sum of the equipped items' stars.
	var medal := PanelContainer.new()
	var medal_style := VISUAL.surface(VISUAL.NIGHT, 12, 6, VISUAL.YELLOW)
	medal_style.set_border_width_all(2)
	medal_style.border_width_bottom = 3
	medal.add_theme_stylebox_override("panel", medal_style)
	medal.custom_minimum_size.x = 96
	var stack := VBoxContainer.new()
	stack.add_theme_constant_override("separation", -4)
	medal.add_child(stack)
	var title := VISUAL.label("ESTILO", 13, VISUAL.MUTED, VISUAL.DISPLAY)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	stack.add_child(title)
	var value := VISUAL.label("★ %d" % level, 24, VISUAL.YELLOW, VISUAL.DISPLAY)
	value.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	stack.add_child(value)
	row.add_child(medal)

func _build_detail() -> void:
	_detail_button = null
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
	var index := tier(id)
	var color := tier_color(index)
	style.border_color = color
	style.set_border_width_all(2)
	style.border_width_bottom = 5
	style.shadow_color = Color(color, 0.22)
	style.shadow_size = 10
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	_detail.add_child(row)
	row.add_child(_icon_box(id, 56))
	var info := VBoxContainer.new()
	info.add_theme_constant_override("separation", 3)
	info.size_flags_horizontal = SIZE_EXPAND_FILL
	row.add_child(info)
	var title := HBoxContainer.new()
	title.add_theme_constant_override("separation", 8)
	title.add_child(VISUAL.label(String(item.name).to_upper(), 22, VISUAL.CREAM, VISUAL.DISPLAY))
	var tag := badge(tier_name(index).to_upper(), color, 12)
	tag.size_flags_vertical = SIZE_SHRINK_CENTER
	title.add_child(tag)
	var rating := stars(index, 15)
	rating.size_flags_vertical = SIZE_SHRINK_CENTER
	title.add_child(rating)
	var slot := VISUAL.label(_slot_label(item.slot), 13, VISUAL.MUTED)
	slot.size_flags_vertical = SIZE_SHRINK_CENTER
	slot.size_flags_horizontal = SIZE_EXPAND_FILL
	slot.clip_text = true
	slot.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	title.add_child(slot)
	info.add_child(title)
	var desc_text := String(item.get("desc", ""))
	if not desc_text.is_empty():
		var desc := VISUAL.label(desc_text, 14, VISUAL.MUTED)
		desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		info.add_child(desc)
	var price := int(item.price)
	var credits := int(_data.credits)
	var short := not _owned(id) and credits < price
	if short:
		# How close the player is: a bar of credits toward the price.
		var goal := HBoxContainer.new()
		goal.add_theme_constant_override("separation", 8)
		var bar := ProgressBar.new()
		VISUAL.meter(bar, VISUAL.CORAL, 10)
		bar.max_value = price
		bar.value = credits
		bar.size_flags_horizontal = SIZE_EXPAND_FILL
		bar.size_flags_vertical = SIZE_SHRINK_CENTER
		goal.add_child(bar)
		goal.add_child(VISUAL.label("%d / %d" % [credits, price], 14, VISUAL.CORAL, VISUAL.NUMBERS))
		info.add_child(goal)
	var actions := HBoxContainer.new()
	info.add_child(actions)
	var main := Button.new()
	main.size_flags_horizontal = SIZE_EXPAND_FILL
	if _equipped(id):
		main.text = "REMOVER"
		FX.sport_button(main, VISUAL.LAVENDER, 20, false)
	elif _owned(id):
		main.text = "EQUIPAR"
		FX.sport_button(main, VISUAL.MINT, 22)
	elif not short:
		main.text = "COMPRAR  ·  %d" % price
		FX.sport_button(main, VISUAL.YELLOW, 22)
	else:
		main.text = "FALTAM %d CRÉDITOS" % (price - credits)
		FX.sport_button(main, VISUAL.CORAL, 20, false)
	main.custom_minimum_size.y = 40
	main.pressed.connect(_main_action.bind(id, main, short))
	FX.juice(main, 1.03)
	actions.add_child(main)
	_detail_button = main
	if _focus_detail:
		_focus_detail = false
		_focus_later(main)
	if id == _preview and not _equipped(id):
		var off := Button.new()
		off.text = "Tirar"
		VISUAL.button(off)
		off.custom_minimum_size = Vector2(90, 40)
		off.pressed.connect(func():
			_selected = ""
			cleared.emit()
			focus_default())
		FX.juice(off)
		actions.add_child(off)

func _main_action(id: String, button: Button, short: bool) -> void:
	if short:
		# Not enough credits: the button shakes and says so, nothing is bought.
		FX.play(self, SFX_ERROR, -6.0)
		var origin := button.position
		var shake := button.create_tween()
		for offset in [10.0, -8.0, 6.0, -4.0, 0.0]:
			shake.tween_property(button, "position:x", origin.x + offset, 0.04)
		return
	if not _owned(id):
		if not bool(button.get_meta("confirm_buy", false)):
			button.set_meta("confirm_buy", true)
			button.text = "CONFIRMAR  ·  %d" % int(LOOK.CATALOG[id].price)
			FX.sport_button(button, VISUAL.MINT, 22)
			FX.play(self, FX.SFX_HOVER, -6.0)
			return
	if _owned(id):
		if _equipped(id):
			FX.play(self, FX.SFX_BACK, -8.0)
		else:
			FX.play(self, FX.SFX_SUCCESS, -6.0)
			var at := button.global_position + Vector2(button.size.x * 0.5 - 60.0, -10.0)
			FX.float_text(self, "EQUIPADO!", at, at + Vector2(0, -70), VISUAL.MINT)
	action.emit(id)

func _choose(id: String) -> void:
	_selected = id
	# With the gamepad the focus goes to COMPRAR / EQUIPAR (B comes back).
	_focus_detail = _using_pad() and _focus_in(self)
	selected.emit(id)


# ------------------------------------------------------------- gamepad ---
## Focus for a gamepad arriving on this screen: the chosen item's card, else
## the first card, else the active category.
func focus_default() -> void:
	if not is_visible_in_tree():
		return
	var target: Control = _cards.get(_selected) if _cards.has(_selected) else null
	if target == null and not _cards.is_empty():
		target = _cards.values()[0]
	if target == null:
		target = _first_focusable(_empty_box if _empty_box.visible else _grid)
	if target == null:
		target = _active_pill()
	if target != null:
		target.grab_focus()

func _focus_later(target: Control) -> void:
	if target != null:
		(func():
			if is_instance_valid(target) and target.is_visible_in_tree():
				target.grab_focus()).call_deferred()

func _using_pad() -> bool:
	var prompts := get_node_or_null("/root/InputPrompts")
	return prompts != null and prompts.call("using_gamepad")

func _focus_in(root: Node) -> bool:
	if not is_inside_tree():
		return false
	var focused := get_viewport().gui_get_focus_owner()
	return focused != null and root.is_ancestor_of(focused)

func _active_pill() -> Button:
	for pill in _pills.get_children():
		if pill is Button and not pill.is_queued_for_deletion() and (pill as Button).get_meta("ativa", false):
			return pill
	for pill in _pills.get_children():
		if pill is Button and not pill.is_queued_for_deletion():
			return pill
	return null

func _first_focusable(root: Node) -> Control:
	for node in root.find_children("*", "BaseButton", true, false):
		if not node.is_queued_for_deletion() and (node as Control).focus_mode == FOCUS_ALL:
			return node
	return null

## Explicit focus moves the geometry gets wrong: banner ↔ categories ↔ the
## first row of cards ↔ the detail's button.
func _wire_focus() -> void:
	if not is_inside_tree():
		return
	var pills: Array = _pills.get_children().filter(func(p): return p is Button and not p.is_queued_for_deletion())
	var cards: Array = _grid.get_children().filter(func(c): return c is Button and (c as Control).visible and not c.is_queued_for_deletion())
	var first_card: Control = cards[0] if not cards.is_empty() else _first_focusable(_empty_box if _empty_box.visible else _grid)
	var active := _active_pill()
	var top: Control = _banner_button if _banner_button != null and is_instance_valid(_banner_button) else _first_focusable(_collection)
	for pill in pills:
		if first_card != null:
			pill.focus_neighbor_bottom = pill.get_path_to(first_card)
		if top != null:
			pill.focus_neighbor_top = pill.get_path_to(top)
	if top != null and active != null:
		top.focus_neighbor_bottom = top.get_path_to(active)
	for i in mini(_grid.columns, cards.size()):
		if active != null:
			cards[i].focus_neighbor_top = cards[i].get_path_to(active)
	var detail := _detail_button if _detail_button != null and is_instance_valid(_detail_button) else null
	if detail != null:
		var back: Control = _cards.get(_selected) if _cards.has(_selected) else first_card
		if back != null:
			detail.focus_neighbor_top = detail.get_path_to(back)

func _unhandled_input(event: InputEvent) -> void:
	# B on the detail's button: back to the item card, not out of the screen.
	if event.is_action_pressed("ui_cancel") and _detail_button != null and is_instance_valid(_detail_button) \
			and _focus_in(_detail) and _cards.has(_selected):
		(_cards[_selected] as Control).grab_focus()
		get_viewport().set_input_as_handled()


## Full-screen reveal of a new item: rotating rays in the rarity color, the
## item popping in, stars lighting one by one, confetti and two choices.
class Reveal extends Control:
	signal equip_now
	signal closed

	var _id := ""
	var _tier := 0
	var _spin := 0.0
	var _rays := 0.0
	var _ring := 0.0
	var _leaving := false

	func setup(id: String, tier_index: int) -> void:
		_id = id
		_tier = tier_index

	func _ready() -> void:
		var loja: GDScript = load("res://game/avatar/loja_ui.gd")
		set_anchors_and_offsets_preset(PRESET_FULL_RECT)
		mouse_filter = MOUSE_FILTER_STOP
		modulate.a = 0.0
		var color: Color = loja.tier_color(_tier)
		var center := CenterContainer.new()
		center.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
		add_child(center)
		var stack := VBoxContainer.new()
		stack.alignment = BoxContainer.ALIGNMENT_CENTER
		stack.add_theme_constant_override("separation", 10)
		center.add_child(stack)
		var headline := VISUAL.label("NOVO ITEM!", 64, VISUAL.YELLOW, VISUAL.DISPLAY)
		headline.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		headline.add_theme_color_override("font_outline_color", VISUAL.NIGHT)
		headline.add_theme_constant_override("outline_size", 14)
		stack.add_child(headline)
		var picture := TextureRect.new()
		picture.texture = loja.icon(_id)
		picture.custom_minimum_size = Vector2(230, 230)
		picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		picture.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		picture.size_flags_horizontal = SIZE_SHRINK_CENTER
		stack.add_child(picture)
		var name := VISUAL.label(String(LOOK.CATALOG[_id].name).to_upper(), 40, VISUAL.CREAM, VISUAL.DISPLAY)
		name.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		name.add_theme_color_override("font_outline_color", VISUAL.NIGHT)
		name.add_theme_constant_override("outline_size", 10)
		stack.add_child(name)
		var rarity := HBoxContainer.new()
		rarity.alignment = BoxContainer.ALIGNMENT_CENTER
		rarity.add_theme_constant_override("separation", 12)
		rarity.add_child(loja.badge(String(loja.tier_name(_tier)).to_upper(), color, 18))
		var lights: HBoxContainer = loja.stars(_tier, 30)
		rarity.add_child(lights)
		stack.add_child(rarity)
		var buttons := HBoxContainer.new()
		buttons.alignment = BoxContainer.ALIGNMENT_CENTER
		buttons.add_theme_constant_override("separation", 16)
		var wear := Button.new()
		wear.text = "EQUIPAR AGORA"
		FX.sport_button(wear, VISUAL.MINT, 24)
		wear.custom_minimum_size = Vector2(230, 54)
		wear.pressed.connect(func():
			equip_now.emit()
			FX.play(self, FX.SFX_SUCCESS, -6.0)
			_close())
		buttons.add_child(wear)
		var later := Button.new()
		later.text = "CONTINUAR"
		FX.sport_button(later, VISUAL.CREAM, 22, false)
		later.custom_minimum_size = Vector2(180, 54)
		later.pressed.connect(_close)
		buttons.add_child(later)
		stack.add_child(buttons)
		for button in [wear, later]:
			FX.juice(button)
		# Entrance: backdrop, then the item pops, the stars light up, the buttons rise.
		var tween := create_tween()
		tween.tween_property(self, "modulate:a", 1.0, 0.18)
		headline.pivot_offset = Vector2(160, 40)
		headline.scale = Vector2.ONE * 2.2
		headline.modulate.a = 0.0
		picture.pivot_offset = picture.custom_minimum_size * 0.5
		picture.scale = Vector2.ZERO
		picture.rotation = -0.5
		name.modulate.a = 0.0
		buttons.modulate.a = 0.0
		for btn in buttons.get_children():
			if btn is Button:
				(btn as Button).disabled = true
		for star in lights.get_children():
			star.modulate.a = 0.0
		tween.tween_property(headline, "scale", Vector2.ONE, 0.22).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		tween.parallel().tween_property(headline, "modulate:a", 1.0, 0.12)
		tween.tween_property(picture, "scale", Vector2.ONE * 1.12, 0.32).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		tween.parallel().tween_property(picture, "rotation", 0.0, 0.32).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		tween.parallel().tween_property(self, "_ring", 1.0, 0.6).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		tween.tween_callback(func():
			FX.confetti(self, size * 0.5, 120 if _tier >= 2 else 80, 760.0)
			if _tier == 3:
				FX.confetti(self, Vector2(size.x * 0.2, size.y * 0.8), 70, 820.0)
				FX.confetti(self, Vector2(size.x * 0.8, size.y * 0.8), 70, 820.0))
		tween.tween_property(picture, "scale", Vector2.ONE, 0.18)
		tween.parallel().tween_property(name, "modulate:a", 1.0, 0.2)
		for star in lights.get_children():
			if star.get_theme_color("font_color") == color:
				star.pivot_offset = Vector2(10, 18)
				star.scale = Vector2.ONE * 1.8
				tween.tween_property(star, "modulate:a", 1.0, 0.06)
				tween.parallel().tween_property(star, "scale", Vector2.ONE, 0.14).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
				tween.tween_callback(func(): FX.play(self, FX.SFX_HOVER, -8.0, 1.0 + 0.12 * star.get_index()))
			else:
				tween.tween_property(star, "modulate:a", 1.0, 0.04)
		tween.tween_property(buttons, "modulate:a", 1.0, 0.2)
		tween.tween_callback(func():
			for btn in buttons.get_children():
				if btn is Button:
					(btn as Button).disabled = false
			wear.grab_focus())
		var rays := create_tween()
		rays.tween_property(self, "_rays", 1.0, 0.5)
		FX.play(self, SFX_UNLOCK, -4.0)
		FX.play(self, FX.SFX_LEVEL if _tier >= 2 else FX.SFX_REWARD, -5.0)

	func _process(delta: float) -> void:
		_spin += delta * (0.35 + 0.12 * _tier)
		queue_redraw()

	func _draw() -> void:
		var loja: GDScript = load("res://game/avatar/loja_ui.gd")
		var color: Color = loja.tier_color(_tier)
		draw_rect(Rect2(Vector2.ZERO, size), Color(VISUAL.NIGHT, 0.9))
		var c := size * 0.5 + Vector2(0, -20)
		var reach := size.length()
		var count := 14
		for i in count:
			var a := _spin + TAU * i / count
			var half := PI / count * 0.45
			draw_colored_polygon(PackedVector2Array([c, c + Vector2.from_angle(a - half) * reach,
				c + Vector2.from_angle(a + half) * reach]), Color(color, 0.14 * _rays))
		# Soft halo behind the item and a shockwave ring on its entrance.
		for i in 6:
			draw_circle(c, 210.0 - i * 28.0, Color(color, 0.05 * _rays))
		if _ring > 0.0 and _ring < 1.0:
			draw_arc(c, 60.0 + 380.0 * _ring, 0.0, TAU, 72, Color(VISUAL.CREAM, 0.6 * (1.0 - _ring)), 10.0 * (1.0 - _ring) + 1.0, true)

	func _gui_input(event: InputEvent) -> void:
		if event is InputEventMouseButton and event.pressed and modulate.a >= 1.0:
			accept_event()

	func _unhandled_input(event: InputEvent) -> void:
		if event.is_action_pressed("ui_cancel"):
			get_viewport().set_input_as_handled()
			_close()

	func _close() -> void:
		if _leaving:
			return
		_leaving = true
		mouse_filter = MOUSE_FILTER_IGNORE
		var out := create_tween()
		out.tween_property(self, "modulate:a", 0.0, 0.2)
		out.tween_callback(func(): closed.emit())
