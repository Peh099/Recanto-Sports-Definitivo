extends RefCounted
## Cinematic plays of the futebol (anime style): the camera closes in on one
## athlete, black bars, speed lines and the move's name, the match frozen
## while the move winds up and slowed while it pays off. futebol.json cinema.
##
## Kinds (cinema.<kind>):
##   superchute  — the shot charged full and held on: keepy-uppies, then a
##                 strike much harder than any other (the world frozen);
##   voleio      — a strike in the air charged while the pass came;
##   bicicleta   — the bicycle kick (frozen while he flips over the ball);
##   finta       — a dribble that wrong-foots the defender (slow motion);
##   defesa      — the keeper saving a very hard or cinematic shot;
##   bloqueio    — a defender blocking a hard shot near the own goal;
##   carrinho    — a slide tackle that wins the ball near the own goal.
## soccer.gd runs them (_cinema_*); this file holds the rules and the overlay.

const PLAYS := preload("res://game/soccer/jogadas_futebol.gd")
const VISUAL := preload("res://game/ui/recanto/recanto_theme.gd")

## Name of each move on screen (a header uses CABEÇADA METEORO).
const TITLES := {
	"superchute": "CHUTE DO COMETA",
	"voleio": "VOLEIO RELÂMPAGO",
	"cabeceio": "CABEÇADA METEORO",
	"bicicleta": "BICICLETA ESTELAR",
	"finta": "FINTA FANTASMA",
	"defesa": "MURALHA DE AÇO",
	"bloqueio": "BLOQUEIO TITÂNICO",
	"carrinho": "CARRINHO TROVÃO",
}
const COLORS := {
	"superchute": Color("#ff7a3c"),
	"voleio": Color("#ffd84a"),
	"cabeceio": Color("#7fd8ff"),
	"bicicleta": Color("#ff5ec8"),
	"finta": Color("#c49bff"),
	"defesa": Color("#5fe3b0"),
	"bloqueio": Color("#5fe3b0"),
	"carrinho": Color("#ff6b6b"),
}

static func section() -> Dictionary:
	return PLAYS.section("cinema")

## The tuning of [param kind] (cinema.<kind>), {} when unknown.
static func of(kind: String) -> Dictionary:
	var c: Variant = section().get(kind, {})
	return c if c is Dictionary else {}

## The plan of a cinematic of [param kind]: {kind, freeze (real s with the
## world stopped), slow (real s slowed after), scale (sim speed while slow),
## title, color}. [param header] names a strike in the air at head height.
static func plan(kind: String, header := false) -> Dictionary:
	var c := of(kind)
	var name := "cabeceio" if kind == "voleio" and header else kind
	var freeze := 0.0
	match kind:
		"superchute":
			freeze = float(c.get("embaixadinhas_s", 1.2)) + float(c.get("toque_s", 0.35))
		"voleio", "bicicleta":
			freeze = float(c.get("pausa_s", 0.5))
	return {"kind": kind, "freeze": freeze, "slow": float(c.get("lento_s", 0.6)), "scale": float(c.get("escala", 0.3)),
		"title": String(TITLES.get(name, "LANCE ÉPICO")), "color": COLORS.get(name, Color.WHITE)}

## Whether holding a full shot charge [param held_full] s starts the
## superchute, with the nearest rival [param rival_distance] m away.
static func superchute_ready(held_full: float, rival_distance: float) -> bool:
	var c := of("superchute")
	return held_full >= float(c.get("segurar_s", 0.45)) and rival_distance >= float(c.get("espaco", 1.6))

## Whether a strike in the air charged to [param charge] is a cinematic
## volley (a person's); a bot's comes with [param bot_roll] under bot_chance.
static func volley_cinematic(charge: float, bot_roll := 1.0) -> bool:
	var c := of("voleio")
	return charge >= float(c.get("carga_min", 0.75)) or bot_roll < float(c.get("bot_chance", 0.3))

## Whether a keeper's save of a ball at [param speed] m/s is epic: any save
## of a cinematic shot is; a plain rocket when [param roll] (0..1) is under
## cinema.defesa.chance.
static func epic_save(speed: float, cinematic_shot: bool, roll := 0.0) -> bool:
	var c := of("defesa")
	return cinematic_shot or (speed >= float(c.get("velocidade_min", 26.0)) and roll < float(c.get("chance", 0.35)))

## Whether a defender stopping a rival shot at [param speed] m/s,
## [param goal_distance] m from the own goal, is an epic block.
static func epic_block(speed: float, goal_distance: float) -> bool:
	var c := of("bloqueio")
	return speed >= float(c.get("velocidade_min", 15.0)) and goal_distance <= float(c.get("distancia_gol", 10.0))

## Whether a slide tackle winning the ball [param goal_distance] m from the
## tackler's own goal saves the team.
static func saving_tackle(goal_distance: float) -> bool:
	return goal_distance <= float(of("carrinho").get("distancia_gol", 11.0))

## Camera of the close-up: {from, at} around [param actor] (feet) facing
## [param facing], [param t] s into it; a defender is seen from the front.
## [param side] (+1 right-footed, -1 left-footed) opens a volley's lens on the kicking side.
static func close_up(actor: Vector3, facing: Vector3, t: float, kind: String, side := 1.0) -> Dictionary:
	var c := section()
	var distance := float(c.get("camera_distancia", 3.4))
	var height := float(c.get("camera_altura", 1.5))
	var front := Vector3(facing.x, 0, facing.z).normalized() if Vector3(facing.x, 0, facing.z).length() > 0.01 else Vector3.RIGHT
	var defending := kind in ["defesa", "bloqueio", "carrinho"]
	# Strikers: from the side, a little ahead, swinging round toward the
	# front (voleio from the kicking side so the side-lean opens to the lens);
	# defenders: in front of them, the way the shot came.
	var sign_side := (-1.0 if side >= 0.0 else 1.0) if kind == "voleio" else 1.0
	var start := (1.15 if kind == "voleio" else (1.35 if not defending else 0.5)) * sign_side
	var turn := start + t * float(c.get("camera_giro", 0.55)) * sign_side
	var offset := front.rotated(Vector3.UP, turn) * distance
	return {"from": actor + offset + Vector3.UP * height, "at": actor + Vector3.UP * 1.0}

## Whether the cinematics can start (cinema.ativo and the cooldown spent,
## [param cooldown] s left).
static func allowed(cooldown: float) -> bool:
	return bool(section().get("ativo", true)) and cooldown <= 0.0


## The overlay: black bars, Super Onze / anime speed lines, skewed hissatsu
## banner, impact flash and the move's name.
class Overlay extends CanvasLayer:
	var _top: ColorRect
	var _bottom: ColorRect
	var _flash: ColorRect
	var _lines: Control
	var _banner: Control
	var _kicker: Label
	var _title: Label
	var _name: Label
	var _rng := RandomNumberGenerator.new()
	## 0..1, how far the bars and the lines are in.
	var amount := 0.0
	var tint := Color.WHITE
	var _seed := 0
	var _clock := 0.0

	func _init() -> void:
		layer = 6
		var root := Control.new()
		root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		root.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(root)
		_lines = Control.new()
		_lines.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		_lines.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_lines.draw.connect(_draw_lines)
		root.add_child(_lines)
		_flash = ColorRect.new()
		_flash.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		_flash.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_flash.color = Color(1, 1, 1, 0)
		root.add_child(_flash)
		_top = ColorRect.new()
		_top.color = Color.BLACK
		_top.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_top.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
		root.add_child(_top)
		_bottom = ColorRect.new()
		_bottom.color = Color.BLACK
		_bottom.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_bottom.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
		root.add_child(_bottom)
		_banner = Control.new()
		_banner.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		_banner.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_banner.draw.connect(_draw_banner)
		root.add_child(_banner)
		_kicker = VISUAL.label("★ TÉCNICA ESPECIAL ★", 18, Color.WHITE, VISUAL.DISPLAY)
		_kicker.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
		_kicker.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_kicker.offset_left = -640
		_kicker.offset_right = 640
		_kicker.offset_top = -236
		_kicker.offset_bottom = -208
		_kicker.add_theme_constant_override("outline_size", 8)
		_kicker.add_theme_color_override("font_outline_color", Color.BLACK)
		root.add_child(_kicker)
		_title = VISUAL.label("", 68, Color.WHITE, VISUAL.DISPLAY)
		_title.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
		_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_title.offset_left = -640
		_title.offset_right = 640
		_title.offset_top = -212
		_title.offset_bottom = -126
		_title.add_theme_constant_override("outline_size", 20)
		_title.add_theme_color_override("font_outline_color", Color.BLACK)
		root.add_child(_title)
		_name = VISUAL.label("", 26, Color.WHITE, VISUAL.DISPLAY)
		_name.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
		_name.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_name.offset_left = -640
		_name.offset_right = 640
		_name.offset_top = -126
		_name.offset_bottom = -90
		_name.add_theme_constant_override("outline_size", 10)
		_name.add_theme_color_override("font_outline_color", Color.BLACK)
		root.add_child(_name)
		visible = false

	## Starts the overlay for a move named [param title] by [param who].
	func open(title: String, who: String, color: Color) -> void:
		tint = color
		_title.text = title
		_title.add_theme_color_override("font_color", color.lightened(0.12))
		_kicker.add_theme_color_override("font_color", Color.WHITE)
		_name.text = who
		_flash.color = Color(color.lightened(0.35), 0.72)
		amount = 0.0
		_clock = 0.0
		visible = true

	## Moves the overlay on by [param dt] real s; [param on] keeps it in,
	## false fades it out. [param still] stops the speed lines (reduce motion).
	func step(dt: float, on: bool, still := false) -> void:
		amount = move_toward(amount, 1.0 if on else 0.0, dt * (6.0 if on else 3.5))
		visible = amount > 0.001
		_clock += dt
		var bar := 88.0 * amount
		_top.offset_bottom = bar
		_bottom.offset_top = -bar
		_flash.color.a = maxf(0.0, _flash.color.a - dt * 2.6)
		var punch := 1.0 if still else lerpf(1.55, 1.0, minf(1.0, amount * 1.15))
		_title.modulate.a = amount
		_kicker.modulate.a = amount
		_name.modulate.a = amount
		_banner.modulate.a = amount
		_title.scale = Vector2.ONE * punch
		_title.pivot_offset = _title.size * 0.5
		_banner.queue_redraw()
		_lines.modulate.a = 0.0 if still else amount
		if not still:
			_seed += 1
			_lines.queue_redraw()

	func _draw_banner() -> void:
		var size := _banner.size
		if size.x <= 0.0 or amount <= 0.001:
			return
		# Sleek anime diagonal energy ribbon behind the hissatsu title.
		var y_top := size.y - 234.0
		var y_bot := size.y - 94.0
		var slide := (1.0 - amount) * size.x * 0.35
		var skew := 36.0
		var left := -40.0 - slide
		var right := size.x + 40.0 - slide
		var poly := PackedVector2Array([
			Vector2(left + skew, y_top),
			Vector2(right + skew, y_top),
			Vector2(right - skew, y_bot),
			Vector2(left - skew, y_bot),
		])
		_banner.draw_colored_polygon(poly, Color(0.05, 0.06, 0.14, 0.68 * amount))
		# Top and bottom elemental energy stripes.
		var glow := Color(tint.r, tint.g, tint.b, 0.92 * amount)
		var core := Color(1.0, 1.0, 1.0, 0.85 * amount)
		_banner.draw_line(Vector2(left + skew, y_top), Vector2(right + skew, y_top), glow, 6.0)
		_banner.draw_line(Vector2(left + skew, y_top + 4.0), Vector2(right + skew, y_top + 4.0), core, 2.0)
		_banner.draw_line(Vector2(left - skew, y_bot), Vector2(right - skew, y_bot), glow, 6.0)
		_banner.draw_line(Vector2(left - skew, y_bot - 4.0), Vector2(right - skew, y_bot - 4.0), core, 2.0)

	func _draw_lines() -> void:
		var size := _lines.size
		if size.x <= 0.0:
			return
		_rng.seed = _seed
		var center := size * 0.5
		var reach := size.length() * 0.65
		for i in 110:
			var angle := _rng.randf() * TAU
			var dir := Vector2.from_angle(angle)
			var inner := reach * _rng.randf_range(0.36, 0.72)
			var width := _rng.randf_range(1.5, 6.5)
			var shade := Color.WHITE if i % 3 == 0 else (tint.lightened(0.25) if i % 3 == 1 else tint)
			_lines.draw_line(center + dir * inner, center + dir * reach, Color(shade, 0.65), width)
