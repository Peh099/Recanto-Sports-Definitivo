extends Node3D
## Basquete Caos court events in the match (design/gdd/basquete-caos.md,
## fase 2): one event at a time from the court's deck, each warned 1 s
## ahead, and their look. Urbana: Apagão, Vira-lata, Pipa com cerol, Moto na
## rua. Selva: Cipó da sorte, Macaco ladrão, Chuva tropical, Raiz brotando.
## Órbita: Gravidade zero, Portais, Chuva de meteoros, Aro em órbita.
## The rules are eventos_basquete.gd's; caos_basquete_jogo.gd forwards
## basketball.gd's hooks here.
##
## Each event kind has optional methods _build_<k> (once), _warn_<k>(dt)
## (the warning), _go_<k> (it starts to act), _on_<k>(dt) (acting), and
## _out_<k>(dt) (leaving: the animal goes, the roots sink).

const EVENTS := preload("res://game/basketball/eventos_basquete.gd")
const KIT := preload("res://game/volleyball/venues/chaos_fx_kit.gd")
const KEYS := preload("res://game/core/teclas_esportes.gd")
const VISUAL := preload("res://game/ui/recanto/recanto_theme.gd")

const TINT := Color("#7fe3ff")
const CARAMEL := Color("#c98a45")
const FUR := Color("#6b4a2f")
const BARK := Color("#6b4a2f")
const OUTRO := {"vira_lata": 1.4, "macaco": 1.2, "raiz": 0.5, "meteoros": 0.6, "portais": 0.4, "cipo": 0.7, "aro_orbita": 0.01}
const DARK_SHADER := """
shader_type canvas_item;
uniform float dark = 0.0;
uniform vec4 tint : source_color = vec4(0.01, 0.02, 0.07, 1.0);
uniform vec4 neon : source_color = vec4(0.5, 0.9, 1.0, 1.0);
uniform vec3 spots[3];
uniform float aspect = 1.7778;
void fragment() {
	float lit = 0.0;
	float ring = 0.0;
	for (int i = 0; i < 3; i++) {
		float r = spots[i].z;
		if (r > 0.0) {
			float d = length((UV - spots[i].xy) * vec2(aspect, 1.0));
			lit = max(lit, 1.0 - smoothstep(r * 0.55, r, d));
			ring = max(ring, 1.0 - smoothstep(0.0, r * 0.1, abs(d - r * 0.82)));
		}
	}
	COLOR = vec4(mix(tint.rgb, neon.rgb, ring), dark * max(1.0 - lit, ring * 0.7));
}
"""

var court: Node3D
var chaos: Node3D
var rng := RandomNumberGenerator.new()
var arena := ""
## The event going on ("" none), its warning, acting and leaving time.
var kind := ""
var warn_left := 0.0
var left := 0.0
var clock := 0.0
var _outro := 0.0
var _bag: Array = []
var _previous := ""
var _wait := 0.0
var _quiet := 0.0
## Athletes already hit by this event.
var _hit := {}
var _before: Array[Vector3] = []
## An animal holds the ball (Vira-lata, Macaco).
var _holding := false
## What happened (tools/verificar_basquete_caos.gd reads it): the events in
## order, the longest time out of play they gave, starts while another went on.
var stats := {"eventos": [], "volta_max": 0.0, "sobrepostos": 0}
## A LAN guest (fase 3): the host's lan_state() drives it; each event's
## random spots come from the seed the host sent, so they match.
var mirror := false
var _seed := 0

var _roots_by_kind := {}
var _layer: CanvasLayer
var _banner: Label
var _dark: ColorRect
var _dark_paint: ShaderMaterial

# Per event.
var _dog: Node3D
var _dog_legs: Array[Node3D] = []
var _dog_heading := Vector3.ZERO
var _dog_turn := 0.0
var _dog_exit := Vector3.ZERO
var _dog_steal_wait := 0.0
var _kite_line: MeshInstance3D
var _kite: Node3D
var _kite_string: MeshInstance3D
var _line_z := 0.0
var _bike: Node3D
var _bike_beam: MeshInstance3D
var _lane := 0.0
var _bike_dir := 1.0
var _bike_lanes: Array[float] = []
var _bike_dirs: Array[float] = []
var _bike_pass := 0
var _lucky := {}
var _lucky_vine := -1
var _lucky_branch: MeshInstance3D
var _monkey: Node3D
var _monkey_vine: MeshInstance3D
var _monkey_home := Vector3.ZERO
var _monkey_grabbed := -1.0
var _monkey_thrown := false
var _rain: GPUParticles3D
var _wet: MeshInstance3D
var _root_spots: Array = []
var _root_groups: Array[Node3D] = []
var _root_discs: Array[MeshInstance3D] = []
var _dirt: Array[GPUParticles3D] = []
var _float_specks: GPUParticles3D
var _portals: Array[Node3D] = []
var _portal_at: Array[Vector3] = []
var _portal_wait := 0.0
var _ball_before := Vector3.ZERO
var _craters: Array = []
var _shadows: Array[MeshInstance3D] = []
var _rocks: Array[MeshInstance3D] = []
var _holes: Array[Node3D] = []
var _fire: Array[GPUParticles3D] = []
var _orbit_team := 0
var _rim_paint := Color.WHITE

func setup(owner_court: Node3D, owner_chaos: Node3D) -> void:
	court = owner_court
	chaos = owner_chaos
	arena = String(court.arena_kind)
	rng.seed = Time.get_ticks_usec() + 77
	_wait = EVENTS.first_wait()
	_build_hud()

# --- Hooks ----------------------------------------------------------------------

func _acting(which: String) -> bool:
	return kind == which and warn_left <= 0.0 and left > 0.0

func ball_gravity_scale() -> float:
	return float(EVENTS.of("gravidade_zero").get("bola", 0.2)) if _acting("gravidade_zero") else 1.0

func jump_gravity_scale() -> float:
	return float(EVENTS.of("gravidade_zero").get("pulo", 0.7)) if _acting("gravidade_zero") else 1.0

func braking_scale() -> float:
	return float(EVENTS.of("chuva").get("frenagem", 0.5)) if _acting("chuva") else 1.0

func bounce_scale() -> float:
	return float(EVENTS.of("chuva").get("quique", 0.8)) if _acting("chuva") else 1.0

func speed_scale(index: int) -> float:
	if not (kind == "meteoros" and warn_left <= 0.0 and left > 0.0):
		return 1.0
	var m := EVENTS.of("meteoros")
	return EVENTS.speed_scale(court.roster[index].position, _craters, float(m.get("raio", 1.3)), float(m.get("lento", 0.6)))

func blocked(at: Vector3) -> bool:
	return _acting("raiz") and EVENTS.blocked(at, _root_spots, float(EVENTS.of("raiz").get("raio", 0.7)))

func rim_offset(team: int) -> Vector3:
	if not _acting("aro_orbita") or team != _orbit_team:
		return Vector3.ZERO
	var o := EVENTS.of("aro_orbita")
	var ramp := float(o.get("rampa", 0.5))
	var share := clampf(minf(clock, left) / ramp, 0.0, 1.0)
	var side := -1.0 if team == 0 else 1.0
	return EVENTS.rim_offset(clock, side, float(o.get("raio", 0.6)), float(o.get("volta", 3.0))) * share

func dunk_value(index: int, normal: int) -> int:
	if _lucky_vine < 0 or int(court.last_vine.get(index, -1)) != _lucky_vine:
		return normal
	var rim: Vector3 = court._hoop(court._team(index))
	return EVENTS.vine_dunk_value(normal, court._flat_distance(court.roster[index].position, rim), true)

func holds_ball() -> bool:
	return _holding

## A dead ball: whatever an animal held goes back to the restart.
func on_dead_ball() -> void:
	_holding = false
	_quiet = EVENTS.restart_quiet()

## Before basketball.gd steps the ball: true while an animal carries it.
func drives_ball(_dt: float) -> bool:
	if not _holding:
		return false
	match kind:
		"vira_lata":
			court.ball.position = _dog.to_global(Vector3(0.0, 0.5, -0.74))
		"macaco":
			court.ball.position = _monkey.global_position + Vector3(0.0, -0.75, -0.25)
	court.ball_velocity = Vector3.ZERO
	court.flight_kind = "loose"
	return true

## Starts [param which] now (tools/captura_basquete_eventos.gd).
func force(which: String) -> void:
	if kind != "":
		_finish()
	_start(which)

# --- Flow -------------------------------------------------------------------------

func tick(dt: float) -> void:
	_quiet = maxf(0.0, _quiet - dt)
	if _before.size() != court.roster.size():
		_before.assign(court.roster.map(func(a: Node3D): return a.position))
	if kind == "":
		_wait -= dt
		var restart: bool = court.basket_display_left > 0.0 or court.opening_tip or court.finished \
			or court.flight_kind == "scored" or _quiet > 0.0
		if EVENTS.may_start({"waited": _wait <= 0.0, "event": false, "special": not chaos.active.is_empty(), "restart": restart}):
			_start(EVENTS.draw(rng, arena, _bag, _previous))
	else:
		_step(dt)
	_before.assign(court.roster.map(func(a: Node3D): return a.position))

func _start(which: String) -> void:
	if which == "":
		return
	if kind != "":
		stats.sobrepostos = int(stats.sobrepostos) + 1
	kind = which
	_previous = which
	if not mirror:
		_seed = rng.randi()
	rng.seed = _seed
	warn_left = EVENTS.warning()
	left = _active_time(which)
	clock = 0.0
	_outro = float(OUTRO.get(which, 0.3))
	_hit.clear()
	_holding = false
	stats.eventos.append(which)
	if not _roots_by_kind.has(which):
		var root := Node3D.new()
		root.name = which
		add_child(root)
		_roots_by_kind[which] = root
		_call("_build_", which, [root])
	(_roots_by_kind[which] as Node3D).show()
	_call("_begin_", which, [])
	if not mirror:
		chaos._shout_text(String(EVENTS.NAMES.get(which, which.to_upper())), TINT, 1.4)

func _active_time(which: String) -> float:
	match which:
		"moto":
			var m := EVENTS.of("moto")
			var passes := maxi(1, int(m.get("passagens", 3)))
			var travel := float(m.get("travessia", 1.35))
			var gap := float(m.get("pausa_faixa", 0.65))
			return passes * travel + maxi(0, passes - 1) * gap
		"meteoros":
			return float(EVENTS.of("meteoros").get("buraco", 7.0))
	return EVENTS.duration(which)

func _step(dt: float) -> void:
	if warn_left > 0.0:
		warn_left -= dt
		_call("_warn_", kind, [dt])
		if warn_left <= 0.0:
			_call("_go_", kind, [])
		return
	if left > 0.0:
		left -= dt
		clock += dt
		_call("_on_", kind, [dt])
		if left <= 0.0 and _holds_on():
			left = 0.001
		return
	_outro -= dt
	_call("_out_", kind, [dt])
	if _outro <= 0.0:
		_finish()

## The event stays on past its time: someone still rides the lucky vine, or
## the monkey has not thrown the ball back yet.
func _holds_on() -> bool:
	if kind == "cipo":
		return _lucky_vine >= 0 and int(court.vine_riders[_lucky_vine]) >= 0
	if kind == "macaco":
		return _holding
	return false

func _finish() -> void:
	if kind == "vira_lata" and _holding:
		_drop_ball(_dog.global_position)
	_call("_end_", kind, [])
	if _roots_by_kind.has(kind):
		(_roots_by_kind[kind] as Node3D).hide()
	_holding = false
	kind = ""
	_wait = EVENTS.next_wait(rng)
	_dark.hide()

func _call(prefix: String, which: String, args: Array) -> void:
	var method := prefix + which
	if has_method(method):
		callv(method, args)

## Athlete [param index] is out of play for [param seconds] (capped); a
## carrier drops the ball.
func _knock(index: int, seconds: float) -> void:
	if mirror:
		return
	var out := EVENTS.knock(seconds)
	court.knock_time[index] = maxf(float(court.knock_time[index]), out)
	stats.volta_max = maxf(float(stats.volta_max), out)
	_hit[index] = true
	if int(court.owner_index) == index and not chaos.busy(index):
		court.owner_index = -1
		var away := Vector3(rng.randf_range(-1.0, 1.0), 0.0, rng.randf_range(-1.0, 1.0)).normalized()
		court._launch_ball(court.ball.position, away * 1.6 + Vector3.UP * 2.2, "loose")

func _drop_ball(at: Vector3) -> void:
	if mirror:
		return
	_holding = false
	court.owner_index = -1
	court._launch_ball(Vector3(at.x, maxf(0.4, court.ball.position.y), at.z), Vector3(0.0, 1.6, 0.0), "loose")

## Athlete [param index] takes the ball from an animal.
func _give(index: int) -> void:
	if mirror:
		return
	_holding = false
	court.flight_kind = "loose"
	court._take(index)
	court._begin_receive_carry()
	court.ball_gathered = false
	court.dribble_actor = -1
	court._basket_sound(court.STEAL_AUDIO)
	court.message = "Pegou a bola de volta!"

func _ball_loose_low(height: float) -> bool:
	return int(court.owner_index) < 0 and court.basket_display_left <= 0.0 and String(court.flight_kind) in ["loose", "swatted", ""] \
		and court.ball.position.y < height and absf(court.ball.position.x) < court.HALF.x and absf(court.ball.position.z) < court.HALF.y

func _flat(v: Vector3) -> Vector3:
	return Vector3(v.x, 0.0, v.z)

func _clamp_court(at: Vector3, margin := 0.4) -> Vector3:
	var limit: Vector2 = court.HALF - Vector2(margin, margin)
	return Vector3(clampf(at.x, -limit.x, limit.x), at.y, clampf(at.z, -limit.y, limit.y))

# --- HUD and helpers --------------------------------------------------------------

func _build_hud() -> void:
	_layer = CanvasLayer.new()
	_layer.layer = 0
	add_child(_layer)
	_dark = ColorRect.new()
	_dark.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_dark.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var shader := Shader.new()
	shader.code = DARK_SHADER
	_dark_paint = ShaderMaterial.new()
	_dark_paint.shader = shader
	_dark.material = _dark_paint
	_dark.hide()
	_layer.add_child(_dark)
	var top := CanvasLayer.new()
	top.layer = 3
	add_child(top)
	_banner = VISUAL.label("", 16, TINT, VISUAL.DISPLAY)
	top.add_child(_banner)
	_banner.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	_banner.offset_left = -300
	_banner.offset_right = 300
	_banner.offset_top = 102
	_banner.offset_bottom = 126
	_banner.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_banner.add_theme_constant_override("outline_size", 6)
	_banner.add_theme_color_override("font_outline_color", Color(0.04, 0.04, 0.09))

func _process(dt: float) -> void:
	if court == null:
		return
	if mirror and kind != "":
		_mirror_step(dt)
	var live: bool = kind != "" and not court.finished and not court.presenting
	_banner.visible = live
	if live:
		var name := String(EVENTS.NAMES.get(kind, kind))
		_banner.text = "%s em %.1f s" % [name, warn_left] if warn_left > 0.0 else "%s · %s" % [name, String(EVENTS.HINTS.get(kind, ""))]
	if _dark.visible:
		_update_dark()

## Darkness over the view with light around the ball and the rims (Apagão),
## or a light grey veil (Chuva).
func _update_dark() -> void:
	var view := get_viewport()
	var camera := view.get_camera_3d()
	var size := view.get_visible_rect().size
	var spots := PackedVector3Array([Vector3.ZERO, Vector3.ZERO, Vector3.ZERO])
	if kind == "apagao" and camera != null:
		# The ball the player holds is drawn where the view puts it.
		var held: bool = int(court.owner_index) == int(court.local_slot) and camera == court.camera
		var points := [court._held_position() if held else court.ball.global_position, court._hoop(0), court._hoop(1)]
		var ahead := -camera.global_transform.basis.z
		for i in points.size():
			var point: Vector3 = points[i]
			if ahead.dot(point - camera.global_position) < 0.1:
				continue
			var screen := camera.unproject_position(point) / size
			var distance := maxf(0.5, camera.global_position.distance_to(point))
			var reach := 0.55 if i == 0 else 1.5
			spots[i] = Vector3(screen.x, screen.y, clampf(reach / distance, 0.035, 0.3))
	_dark_paint.set_shader_parameter("spots", spots)
	_dark_paint.set_shader_parameter("aspect", size.x / maxf(size.y, 1.0))

func _part(parent: Node3D, mesh: Mesh, at: Vector3, color: Color, glow := false) -> MeshInstance3D:
	var item := MeshInstance3D.new()
	item.mesh = mesh
	var paint := KIT.lit(color, 0.0, 0.75)
	if glow:
		paint.emission_enabled = true
		paint.emission = color
		paint.emission_energy_multiplier = 1.6
	if color.a < 1.0:
		paint.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		paint.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	item.material_override = paint
	item.position = at
	parent.add_child(item)
	return item

func _box(parent: Node3D, size: Vector3, at: Vector3, color: Color, glow := false) -> MeshInstance3D:
	var mesh := BoxMesh.new()
	mesh.size = size
	return _part(parent, mesh, at, color, glow)

func _ball_mesh(parent: Node3D, radius: float, at: Vector3, color: Color, glow := false) -> MeshInstance3D:
	var mesh := SphereMesh.new()
	mesh.radius = radius
	mesh.height = radius * 2.0
	mesh.radial_segments = 14
	mesh.rings = 8
	return _part(parent, mesh, at, color, glow)

func _disc(parent: Node3D, radius: float, color: Color) -> MeshInstance3D:
	var mesh := CylinderMesh.new()
	mesh.top_radius = radius
	mesh.bottom_radius = radius
	mesh.height = 0.012
	mesh.radial_segments = 40
	var disc := _part(parent, mesh, Vector3.ZERO, color)
	disc.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return disc

## A thin cylinder (length 1, scaled) for vines, strings and branches.
func _stick(parent: Node3D, radius: float, color: Color, glow := false) -> MeshInstance3D:
	var mesh := CylinderMesh.new()
	mesh.top_radius = radius
	mesh.bottom_radius = radius
	mesh.height = 1.0
	mesh.radial_segments = 6
	var stick := _part(parent, mesh, Vector3.ZERO, color, glow)
	stick.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return stick

func _place_stick(stick: MeshInstance3D, from: Vector3, to: Vector3) -> void:
	var along := to - from
	var length := maxf(along.length(), 0.001)
	var up := along / length
	var side := up.cross(Vector3.FORWARD if absf(up.dot(Vector3.FORWARD)) < 0.95 else Vector3.RIGHT).normalized()
	stick.global_transform = Transform3D(Basis(side, up * length, side.cross(up)), (from + to) * 0.5)

# --- Urbana: Apagão ------------------------------------------------------------------

func _begin_apagao() -> void:
	_dark_paint.set_shader_parameter("tint", Color(0.01, 0.02, 0.07))
	_dark_paint.set_shader_parameter("dark", 0.0)
	_dark.show()

func _warn_apagao(_dt: float) -> void:
	# The lights flicker before they go.
	var flicker := 0.7 if fmod(warn_left * 9.0, 1.0) < 0.35 else 0.0
	_dark_paint.set_shader_parameter("dark", flicker)

func _on_apagao(_dt: float) -> void:
	var fade := clampf(left / 0.4, 0.0, 1.0)
	_dark_paint.set_shader_parameter("dark", float(EVENTS.of("apagao").get("escuro", 0.88)) * fade)

# --- Urbana: Vira-lata -----------------------------------------------------------------

func _build_vira_lata(root: Node3D) -> void:
	_dog = Node3D.new()
	root.add_child(_dog)
	_box(_dog, Vector3(0.28, 0.28, 0.72), Vector3(0, 0.46, 0), CARAMEL)
	_box(_dog, Vector3(0.22, 0.12, 0.5), Vector3(0, 0.36, 0.02), CARAMEL.lightened(0.35))
	_box(_dog, Vector3(0.24, 0.24, 0.28), Vector3(0, 0.66, -0.44), CARAMEL)
	_box(_dog, Vector3(0.14, 0.11, 0.17), Vector3(0, 0.6, -0.63), CARAMEL.lightened(0.3))
	_box(_dog, Vector3(0.06, 0.05, 0.04), Vector3(0, 0.64, -0.72), Color("#241a16"))
	for side in [-1.0, 1.0]:
		var ear := _box(_dog, Vector3(0.07, 0.14, 0.05), Vector3(side * 0.1, 0.8, -0.42), CARAMEL.darkened(0.35))
		ear.rotation.z = side * 0.35
		_box(_dog, Vector3(0.035, 0.035, 0.02), Vector3(side * 0.065, 0.7, -0.585), Color("#1b1414"))
	var tail := _stick(_dog, 0.03, CARAMEL.darkened(0.15))
	_place_stick(tail, _dog.to_global(Vector3(0, 0.55, 0.34)), _dog.to_global(Vector3(0, 0.78, 0.52)))
	tail.reparent(_dog)
	for corner in [Vector2(-0.1, -0.26), Vector2(0.1, -0.26), Vector2(-0.1, 0.26), Vector2(0.1, 0.26)]:
		var hip := Node3D.new()
		hip.position = Vector3(corner.x, 0.36, corner.y)
		_dog.add_child(hip)
		_box(hip, Vector3(0.07, 0.36, 0.07), Vector3(0, -0.18, 0), CARAMEL.darkened(0.1))
		_dog_legs.append(hip)

func _begin_vira_lata() -> void:
	var side := 1.0 if rng.randf() < 0.5 else -1.0
	var z_limit: float = court.HALF.y * 0.85
	var start_z := clampf(court.ball.position.z + rng.randf_range(-3.0, 3.0), -z_limit, z_limit)
	_dog.position = Vector3(side * (court.HALF.x + 0.9), 0.0, start_z)
	_dog_heading = Vector3(-side, 0.0, 0.0)
	_dog_exit = Vector3(-side * (court.HALF.x + 2.5), 0.0, start_z)
	_dog_steal_wait = 0.0
	_dog.rotation.y = atan2(-_dog_heading.x, -_dog_heading.z)

func _warn_vira_lata(_dt: float) -> void:
	# Barking at the fence: it hops in place.
	_dog.position.y = absf(sin(warn_left * 18.0)) * 0.08

func _on_vira_lata(dt: float) -> void:
	if mirror:
		_trot(dt)
		return
	var v := EVENTS.of("vira_lata")
	var speed := float(v.get("velocidade", 6.4))
	_dog_steal_wait = maxf(0.0, _dog_steal_wait - dt)
	var goal := _dog.position + _dog_heading
	if _holding:
		_dog_turn -= dt
		if _dog_turn <= 0.0:
			# Zigzag away from the nearest athlete.
			_dog_turn = float(v.get("zigue", 0.55))
			var away := Vector3.ZERO
			var nearest := INF
			for athlete: Node3D in court.roster:
				var gap := _flat(_dog.position - athlete.position)
				if gap.length() < nearest:
					nearest = gap.length()
					away = gap.normalized()
			_dog_heading = away.rotated(Vector3.UP, rng.randf_range(-1.0, 1.0)) if not away.is_zero_approx() else _dog_heading
		goal = _dog.position + _dog_heading
		for i in court.roster.size():
			if float(court.knock_time[i]) > 0.0 or court._flat_distance(court.roster[i].position, _dog.position) > float(v.get("pega", 0.95)):
				continue
			if court._human_slot(i) and not KEYS.held("basquete", "roubar"):
				continue
			_give(i)
			_dog_steal_wait = 1.1
			break
	else:
		# Always tracks the ball anywhere on the court (loose, carried, or in flight).
		var ball_spot := _clamp_court(Vector3(court.ball.position.x, 0.0, court.ball.position.z), 0.25)
		goal = ball_spot
		if _dog_steal_wait <= 0.0 and court.basket_display_left <= 0.0 and not court.opening_tip:
			var owner := int(court.owner_index)
			if owner < 0:
				if String(court.flight_kind) in ["loose", "swatted", "pass", ""] and court.ball.position.y < 1.6 \
						and court._flat_distance(ball_spot, _dog.position) < 0.75:
					_holding = true
					_dog_turn = 0.0
					court.pass_target = -1
					court.message = "O vira-lata pegou a bola!"
			elif not chaos.busy(owner) and court.roster[owner].position.y < 0.5 \
					and court._flat_distance(court.roster[owner].position, _dog.position) < float(v.get("rouba", 0.85)):
				# Snatches the ball right from the carrier anywhere on the court.
				court.owner_index = -1
				court.pass_target = -1
				var stumble := EVENTS.knock(float(v.get("tropeco", 0.6)))
				court.knock_time[owner] = maxf(float(court.knock_time[owner]), stumble)
				stats.volta_max = maxf(float(stats.volta_max), stumble)
				_holding = true
				_dog_turn = 0.0
				court._basket_sound(court.STEAL_AUDIO)
				court.message = "O vira-lata roubou a bola!"
				chaos._ring_at(Vector3(_dog.position.x, 0.05, _dog.position.z), CARAMEL, 1.0, 0.35)
	var to := _flat(goal - _dog.position)
	if to.length() > 0.05:
		_dog_heading = to.normalized()
	if _holding:
		# Carrying the ball it trots slower than a bot chasing it (4,2 m/s).
		speed = float(v.get("com_bola", 3.9))
	var next := _dog.position + _dog_heading * speed * dt
	var clamped := _clamp_court(next, 0.35)
	if _holding and not clamped.is_equal_approx(next):
		_dog_heading = _flat(-_dog.position).normalized()
	next = clamped
	_dog.position = Vector3(next.x, 0.0, next.z)
	_dog.rotation.y = lerp_angle(_dog.rotation.y, atan2(-_dog_heading.x, -_dog_heading.z), 1.0 - exp(-14.0 * dt))
	_trot(dt)

func _trot(_dt: float) -> void:
	var phase := Time.get_ticks_msec() * 0.022
	for i in _dog_legs.size():
		_dog_legs[i].rotation.x = sin(phase + (PI if i in [1, 2] else 0.0)) * 0.7
	_dog.position.y = absf(sin(phase)) * 0.04

func _out_vira_lata(dt: float) -> void:
	if mirror:
		_trot(dt)
		return
	if _holding:
		_drop_ball(_dog.global_position)
	var to := _flat(_dog_exit - _dog.position)
	if to.length() > 0.1:
		_dog_heading = to.normalized()
		_dog.position += _dog_heading * float(EVENTS.of("vira_lata").get("velocidade", 5.2)) * dt
		_dog.rotation.y = atan2(-_dog_heading.x, -_dog_heading.z)
		_trot(dt)

# --- Urbana: Pipa com cerol -----------------------------------------------------------

func _build_pipa(root: Node3D) -> void:
	_kite_line = _stick(root, 0.03, Color("#f4f0ff"), true)
	_kite = Node3D.new()
	root.add_child(_kite)
	var sail := QuadMesh.new()
	sail.size = Vector2(1.1, 1.1)
	var face := _part(_kite, sail, Vector3.ZERO, VISUAL.CORAL)
	face.rotation.z = PI / 4.0
	(face.material_override as StandardMaterial3D).cull_mode = BaseMaterial3D.CULL_DISABLED
	var stripe := QuadMesh.new()
	stripe.size = Vector2(0.12, 1.5)
	_part(_kite, stripe, Vector3(0, 0, 0.01), VISUAL.YELLOW)
	for k in 4:
		var bow := QuadMesh.new()
		bow.size = Vector2(0.22, 0.12)
		_part(_kite, bow, Vector3(0.05 * k, -0.85 - k * 0.3, 0), VISUAL.YELLOW if k % 2 == 0 else VISUAL.MINT)
	_kite_string = _stick(root, 0.006, Color("#e8e4f0"))

func _begin_pipa() -> void:
	var z_span: float = court.HALF.y * 0.72
	_line_z = rng.randf_range(-z_span, z_span)
	var height := float(EVENTS.of("pipa").get("altura", 1.3))
	var half: float = court.HALF.x + 0.3
	_place_stick(_kite_line, Vector3(-half, height, _line_z), Vector3(half, height, _line_z))
	_kite.global_position = Vector3(half + 4.0, 13.0, _line_z + 3.0)
	_place_stick(_kite_string, Vector3(half, height, _line_z), _kite.global_position)

func _warn_pipa(_dt: float) -> void:
	_kite_line.visible = fmod(warn_left * 6.0, 1.0) < 0.6
	_sway_kite()

func _go_pipa() -> void:
	_kite_line.visible = true

func _on_pipa(_dt: float) -> void:
	_sway_kite()
	var p := EVENTS.of("pipa")
	var cooldown := float(p.get("recarga", 2.4))
	for i in court.roster.size():
		if i >= _before.size():
			continue
		if _hit.has(i) and (clock - float(_hit[i])) < cooldown:
			continue
		var motion: Vector3 = court.movement_velocity[i]
		if EVENTS.kite_trips(_before[i], court.roster[i].position, _line_z, Vector2(motion.x, motion.z).length()):
			_knock(i, float(p.get("tropeco", 1.9)))
			_hit[i] = clock
			chaos._ring_at(Vector3(court.roster[i].position.x, 0.05, _line_z), Color("#f4f0ff"), 1.0, 0.35)

func _sway_kite() -> void:
	var t := Time.get_ticks_msec() * 0.001
	_kite.rotation = Vector3(sin(t * 1.3) * 0.15, -0.5, sin(t * 2.1) * 0.25)

# --- Urbana: Moto na rua ---------------------------------------------------------------

func _build_moto(root: Node3D) -> void:
	_bike = Node3D.new()
	root.add_child(_bike)
	var red := Color("#d8393f")
	for z in [-0.62, 0.62]:
		var wheel := CylinderMesh.new()
		wheel.top_radius = 0.32
		wheel.bottom_radius = 0.32
		wheel.height = 0.12
		var tyre := _part(_bike, wheel, Vector3(0, 0.32, z), Color("#1e1d22"))
		tyre.rotation.z = PI / 2.0
	_box(_bike, Vector3(0.26, 0.34, 1.05), Vector3(0, 0.62, 0), red)
	_box(_bike, Vector3(0.28, 0.1, 0.5), Vector3(0, 0.84, 0.18), Color("#26252c"))
	_box(_bike, Vector3(0.62, 0.05, 0.05), Vector3(0, 1.02, -0.46), Color("#9aa0ad"))
	_box(_bike, Vector3(0.42, 0.55, 0.3), Vector3(0, 1.18, 0.12), Color("#3b5b8f"))
	_ball_mesh(_bike, 0.17, Vector3(0, 1.58, 0.02), VISUAL.YELLOW)
	_ball_mesh(_bike, 0.09, Vector3(0, 0.82, -0.6), Color("#fff3b0"), true)
	var lamp := SpotLight3D.new()
	lamp.light_color = Color("#fff3b0")
	lamp.light_energy = 6.0
	lamp.spot_range = 14.0
	lamp.spot_angle = 22.0
	lamp.position = Vector3(0, 0.82, -0.66)
	_bike.add_child(lamp)
	var strip := PlaneMesh.new()
	strip.size = Vector2(court.HALF.x * 2.0 + 2.0, float(EVENTS.of("moto").get("faixa", 1.5)))
	_bike_beam = _part(root, strip, Vector3.ZERO, Color(1.0, 0.9, 0.35, 0.32))

func _begin_moto() -> void:
	var m := EVENTS.of("moto")
	var passes := maxi(1, int(m.get("passagens", 3)))
	_bike_lanes = EVENTS.bike_lanes(rng, passes, court.HALF)
	_bike_dirs.clear()
	var dir := 1.0 if rng.randf() < 0.5 else -1.0
	for k in passes:
		_bike_dirs.append(dir)
		dir = -dir
	_bike_pass = 0
	_lane = _bike_lanes[0]
	_bike_dir = _bike_dirs[0]
	_bike.position = Vector3(-_bike_dir * (court.HALF.x + 5.0), 0.0, _lane)
	_bike.rotation.y = atan2(-_bike_dir, 0.0)
	_bike_beam.position = Vector3(0, 0.025, _lane)
	_bike_beam.show()

func _warn_moto(_dt: float) -> void:
	_bike_beam.visible = fmod(warn_left * 5.0, 1.0) < 0.55
	# It revs at the corner, headlight on.
	_bike.position.x = -_bike_dir * (court.HALF.x + 2.0 + warn_left * 3.0)

func _go_moto() -> void:
	_bike_beam.show()

func _on_moto(_dt: float) -> void:
	var m := EVENTS.of("moto")
	var travel := float(m.get("travessia", 1.35))
	var gap := float(m.get("pausa_faixa", 0.65))
	var passes := maxi(1, _bike_lanes.size())
	var seg := travel + gap
	# Pass 0 drives right after warn_left; subsequent passes telegraph during gap then drive.
	var idx := 0
	var in_gap := false
	var share := 0.0
	if clock < travel or passes == 1:
		idx = 0
		share = clampf(clock / travel, 0.0, 1.0)
	else:
		var rest := clock - travel
		idx = mini(passes - 1, 1 + int(rest / seg))
		var local_t := rest - float(idx - 1) * seg
		if local_t < gap:
			in_gap = true
			share = local_t / maxf(gap, 0.01)
		else:
			share = clampf((local_t - gap) / travel, 0.0, 1.0)
	if idx != _bike_pass:
		_bike_pass = idx
		_lane = _bike_lanes[idx]
		_bike_dir = _bike_dirs[idx]
		_hit.clear()
		_bike_beam.position = Vector3(0, 0.025, _lane)
		_bike.position.z = _lane
		_bike.rotation.y = atan2(-_bike_dir, 0.0)
	if in_gap:
		_bike_beam.visible = fmod(share * 5.0, 1.0) < 0.55
		_bike.position = Vector3(-_bike_dir * (court.HALF.x + 2.5 + (1.0 - share) * 2.5), 0.0, _lane)
		_bike.rotation.z = 0.0
		return
	_bike_beam.show()
	_bike.position = Vector3(lerpf(-_bike_dir * (court.HALF.x + 2.0), _bike_dir * (court.HALF.x + 5.0), share), 0.0, _lane)
	_bike.rotation.z = sin(share * 18.0) * 0.04
	if mirror:
		return
	for i in court.roster.size():
		var at: Vector3 = court.roster[i].position
		if _hit.has(i) or not EVENTS.bike_hits(at, _lane, _bike.position.x):
			continue
		var pushed := _clamp_court(EVENTS.bike_push(at, _lane), 0.35)
		court.roster[i].position = Vector3(pushed.x, at.y, pushed.z)
		_knock(i, float(m.get("queda", 2.3)))
		chaos._ring_at(Vector3(at.x, 0.05, at.z), VISUAL.YELLOW, 1.3, 0.35)

func _end_moto() -> void:
	_bike_beam.hide()

# --- Selva: Cipó da sorte ----------------------------------------------------------------

func _build_cipo(root: Node3D) -> void:
	_lucky_branch = _stick(root, 0.14, BARK)

func _begin_cipo() -> void:
	var team := rng.randi() % 2
	if not _lucky.has(team):
		var rim: Vector3 = court._hoop(team)
		var anchor := Vector3(0.0, 40.0, rim.z - signf(rim.z) * float(EVENTS.of("cipo").get("do_aro", 4.6)))
		_lucky[team] = court.add_vine(anchor)
	_lucky_vine = int(_lucky[team])
	court.vine_ropes[_lucky_vine].setup(_vine_anchor(1.0), court.VINE_LENGTH)
	court.vine_ropes[_lucky_vine].show()
	_lower_vine(1.0)

func _vine_anchor(raised: float) -> Vector3:
	var base: Vector3 = court.vine_anchors[_lucky_vine]
	return Vector3(base.x, lerpf(6.3, 9.6, raised), base.z)

func _lower_vine(raised: float) -> void:
	var anchor := _vine_anchor(raised)
	court.vine_anchors[_lucky_vine] = anchor
	court.vine_ropes[_lucky_vine].anchor = anchor
	if int(court.vine_riders[_lucky_vine]) < 0:
		court._pose_vine(_lucky_vine, court.vine_meshes[_lucky_vine].quaternion)
	_place_stick(_lucky_branch, anchor + Vector3(0.4, 3.0, 0.3), anchor + Vector3.UP * 0.1)

func _warn_cipo(_dt: float) -> void:
	_lower_vine(clampf(warn_left / EVENTS.warning(), 0.0, 1.0))

func _go_cipo() -> void:
	_lower_vine(0.0)

func _out_cipo(_dt: float) -> void:
	_lower_vine(1.0 - clampf(_outro / float(OUTRO.cipo), 0.0, 1.0))

func _end_cipo() -> void:
	var anchor: Vector3 = court.vine_anchors[_lucky_vine]
	court.vine_anchors[_lucky_vine] = Vector3(anchor.x, 40.0, anchor.z)
	court.vine_ropes[_lucky_vine].anchor = court.vine_anchors[_lucky_vine]
	court.vine_ropes[_lucky_vine].hide()
	court._pose_vine(_lucky_vine, Quaternion.IDENTITY)

# --- Selva: Macaco ladrão ------------------------------------------------------------------

func _build_macaco(root: Node3D) -> void:
	_monkey_vine = _stick(root, 0.04, Color("#86a756"))
	_monkey = Node3D.new()
	root.add_child(_monkey)
	_ball_mesh(_monkey, 0.2, Vector3(0, -0.62, 0), FUR).scale = Vector3(1.0, 1.25, 0.9)
	_ball_mesh(_monkey, 0.13, Vector3(0, -0.62, -0.1), Color("#d9b48a")).scale = Vector3(1.0, 1.3, 0.5)
	_ball_mesh(_monkey, 0.15, Vector3(0, -0.3, -0.02), FUR)
	_ball_mesh(_monkey, 0.1, Vector3(0, -0.32, -0.12), Color("#d9b48a")).scale = Vector3(1.0, 0.8, 0.5)
	for side in [-1.0, 1.0]:
		_ball_mesh(_monkey, 0.055, Vector3(side * 0.15, -0.26, 0), Color("#d9b48a"))
		_ball_mesh(_monkey, 0.022, Vector3(side * 0.045, -0.27, -0.165), Color("#17110e"))
		var arm := _stick(_monkey, 0.04, FUR)
		_place_stick(arm, _monkey.to_global(Vector3(side * 0.16, -0.5, 0)), _monkey.to_global(Vector3(side * 0.05, 0.0, 0)))
		arm.reparent(_monkey)
		var leg := _stick(_monkey, 0.045, FUR)
		_place_stick(leg, _monkey.to_global(Vector3(side * 0.1, -0.78, 0)), _monkey.to_global(Vector3(side * 0.2, -1.05, -0.15)))
		leg.reparent(_monkey)
	var tail := _stick(_monkey, 0.025, FUR)
	_place_stick(tail, _monkey.to_global(Vector3(0, -0.8, 0.15)), _monkey.to_global(Vector3(0.25, -1.1, 0.45)))
	tail.reparent(_monkey)

func _begin_macaco() -> void:
	var side := 1.0 if rng.randf() < 0.5 else -1.0
	_monkey_home = Vector3(side * (court.HALF.x * 0.62), 2.9, rng.randf_range(-court.HALF.y * 0.68, court.HALF.y * 0.68))
	_monkey.global_position = _monkey_home + Vector3.UP * 6.0
	_monkey.rotation.y = PI * 0.5 * side
	_monkey_grabbed = -1.0
	_monkey_thrown = false
	_hang()

func _hang() -> void:
	var top := Vector3(_monkey.global_position.x, 9.2, _monkey.global_position.z)
	_place_stick(_monkey_vine, top, _monkey.global_position + Vector3.UP * 0.02)

func _warn_macaco(_dt: float) -> void:
	_monkey.global_position = _monkey_home + Vector3.UP * 6.0 * smoothstep(0.0, 1.0, warn_left / EVENTS.warning())
	_hang()

func _on_macaco(dt: float) -> void:
	if mirror:
		_hang()
		return
	var m := EVENTS.of("macaco")
	var hand := _monkey.global_position + Vector3(0.0, -0.75, -0.25)
	if _holding:
		_monkey_grabbed += dt
		var up := _monkey_home + Vector3.UP * 5.0
		_monkey.global_position = _monkey.global_position.move_toward(Vector3(_monkey.global_position.x, up.y, _monkey.global_position.z), 6.0 * dt)
		_monkey.rotation.z = sin(_monkey_grabbed * 14.0) * 0.15
		if _monkey_grabbed >= float(m.get("segura", 2.0)):
			_throw_back(float(m.get("arremesso", 1.1)))
	elif not _monkey_thrown:
		var free: bool = int(court.owner_index) < 0 and court.basket_display_left <= 0.0 and String(court.flight_kind) in ["pass", "loose", "swatted", ""]
		if free and hand.distance_to(court.ball.position) < float(m.get("pega", 1.2)):
			_holding = true
			_monkey_grabbed = 0.0
			court.pass_target = -1
			court.message = "O macaco roubou a bola!"
		elif _ball_loose_low(1.6) and court._flat_distance(court.ball.position, _monkey_home) < float(m.get("alcance_chao", 7.5)):
			# It swings down to the loose ball.
			var to: Vector3 = court.ball.position + Vector3(0.0, 0.75, 0.25) - _monkey.global_position
			_monkey.global_position += to.limit_length(8.5 * dt)
		else:
			_monkey.global_position = _monkey.global_position.move_toward(_monkey_home, 4.0 * dt)
	else:
		_monkey.global_position += Vector3.UP * 5.0 * dt
	_hang()

func _throw_back(time: float) -> void:
	if mirror:
		return
	_holding = false
	_monkey_thrown = true
	var limit: Vector2 = court.HALF * 0.7
	var spot := Vector3(rng.randf_range(-limit.x, limit.x), court.BALL_RADIUS, rng.randf_range(-limit.y, limit.y))
	var from: Vector3 = court.ball.position
	court.owner_index = -1
	court._launch_ball(from, EVENTS.throw_velocity(from, spot, time, court._gravity()), "loose")
	court.message = "O macaco devolveu a bola!"
	chaos._ring_at(Vector3(spot.x, 0.05, spot.z), VISUAL.MINT, 1.0, time)

func _out_macaco(dt: float) -> void:
	if mirror:
		_hang()
		return
	if _holding:
		_throw_back(float(EVENTS.of("macaco").get("arremesso", 1.1)))
	_monkey.global_position += Vector3.UP * 6.0 * dt
	_hang()

# --- Selva: Chuva tropical --------------------------------------------------------------------

func _build_chuva(root: Node3D) -> void:
	var drops := KIT.box_process(Vector3(court.HALF.x + 2.0, 0.5, court.HALF.y + 2.0), Vector3.DOWN, 4.0, Vector2(15.0, 19.0),
		Vector3(0, -9.8, 0), Vector2(0.8, 1.2))
	KIT.fade(drops, Color(0.78, 0.86, 1.0, 0.55), 0.02)
	var streak := KIT.particle_material(Color.WHITE, BaseMaterial3D.BILLBOARD_FIXED_Y)
	_rain = KIT.particles(root, KIT.quad(Vector2(0.025, 0.55), streak), drops, 1600, 0.75)
	_rain.position = Vector3(0, 11.0, 0)
	var sheen := PlaneMesh.new()
	sheen.size = court.HALF * 2.0
	_wet = MeshInstance3D.new()
	_wet.mesh = sheen
	var water := StandardMaterial3D.new()
	water.albedo_color = Color(0.55, 0.68, 0.85, 0.0)
	water.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	water.metallic = 0.4
	water.roughness = 0.05
	_wet.material_override = water
	_wet.position.y = 0.006
	root.add_child(_wet)

func _begin_chuva() -> void:
	_rain.amount_ratio = 0.2
	_rain.emitting = true
	_dark_paint.set_shader_parameter("tint", Color(0.2, 0.26, 0.36))
	_dark_paint.set_shader_parameter("dark", 0.0)
	_dark.show()

func _warn_chuva(_dt: float) -> void:
	var share := 1.0 - warn_left / EVENTS.warning()
	_rain.amount_ratio = lerpf(0.2, 1.0, share)
	_wet_level(share * 0.5)

func _on_chuva(_dt: float) -> void:
	_rain.amount_ratio = 1.0 if left > 1.0 else left
	_wet_level(minf(1.0, left))

func _wet_level(share: float) -> void:
	(_wet.material_override as StandardMaterial3D).albedo_color.a = 0.28 * share
	_dark_paint.set_shader_parameter("dark", 0.22 * share)

func _end_chuva() -> void:
	_rain.emitting = false
	_wet_level(0.0)

# --- Selva: Raiz brotando --------------------------------------------------------------------

func _build_raiz(root: Node3D) -> void:
	# Its own draw: the shapes are the same on every computer.
	var rng := RandomNumberGenerator.new()
	rng.seed = 31
	var r := float(EVENTS.of("raiz").get("raio", 0.7))
	for k in int(EVENTS.of("raiz").get("quantas", 3)):
		var disc := _disc(root, r, Color("#4a3423"))
		_root_discs.append(disc)
		var group := Node3D.new()
		root.add_child(group)
		for n in 6:
			var mesh := CylinderMesh.new()
			mesh.top_radius = 0.02
			mesh.bottom_radius = rng.randf_range(0.08, 0.14)
			mesh.height = rng.randf_range(0.7, 1.15)
			var a := TAU * n / 6.0 + rng.randf_range(-0.3, 0.3)
			var spot := Vector3(cos(a), 0.0, sin(a)) * r * rng.randf_range(0.1, 0.6)
			var piece := _part(group, mesh, spot + Vector3.UP * mesh.height * 0.4, BARK.lerp(Color("#8a6a44"), rng.randf()))
			piece.rotation = Vector3(sin(a) * rng.randf_range(0.25, 0.6), 0.0, -cos(a) * rng.randf_range(0.25, 0.6))
		_root_groups.append(group)
		var dirt := KIT.ring_process(r * 0.8, 0.0, Vector3.UP, 30.0, Vector2(0.6, 1.8), Vector3(0, -6.0, 0), Vector2(0.4, 0.9))
		KIT.fade(dirt, Color(0.42, 0.3, 0.2, 0.8), 0.05)
		_dirt.append(KIT.particles(root, KIT.quad(Vector2.ONE * 0.18, KIT.puff_material(Color.WHITE)), dirt, 40, 0.6))

func _begin_raiz() -> void:
	_root_spots = EVENTS.spots(rng, _root_groups.size(), court.HALF, float(EVENTS.of("raiz").get("distancia", 1.8)))
	for k in _root_groups.size():
		var at: Vector3 = _root_spots[k] if k < _root_spots.size() else Vector3(0, -20, 0)
		_root_discs[k].position = at + Vector3.UP * 0.008
		_root_groups[k].position = at + Vector3.DOWN * 1.2
		_dirt[k].global_position = at + Vector3.UP * 0.05
		_dirt[k].emitting = true

func _warn_raiz(_dt: float) -> void:
	# The ground trembles and swells.
	var shake := 1.0 + 0.08 * sin(warn_left * 60.0)
	for disc in _root_discs:
		disc.scale = Vector3(shake, 1.0, shake)

func _go_raiz() -> void:
	var r := float(EVENTS.of("raiz").get("raio", 0.7))
	for k in _root_groups.size():
		_dirt[k].emitting = false
		var rise := create_tween()
		rise.tween_property(_root_groups[k], "position:y", 0.0, 0.25).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	if mirror:
		return
	for i in court.roster.size():
		var at: Vector3 = court.roster[i].position
		for spot: Vector3 in _root_spots:
			var gap := _flat(at - spot)
			if gap.length() >= r:
				continue
			var out := spot + (gap.normalized() if gap.length() > 0.01 else Vector3.RIGHT) * (r + 0.4)
			out = _clamp_court(out, 0.35)
			court.roster[i].position = Vector3(out.x, at.y, out.z)
			_knock(i, float(EVENTS.of("raiz").get("tropeco", 0.6)))
			break

func _out_raiz(_dt: float) -> void:
	for group in _root_groups:
		group.position.y = lerpf(-1.2, 0.0, clampf(_outro / float(OUTRO.raiz), 0.0, 1.0))

# --- Órbita: Gravidade zero ------------------------------------------------------------------

func _build_gravidade_zero(root: Node3D) -> void:
	var specks := KIT.box_process(Vector3(court.HALF.x, 0.2, court.HALF.y), Vector3.UP, 25.0, Vector2(0.2, 0.7),
		Vector3(0, 0.12, 0), Vector2(0.4, 1.0))
	KIT.fade(specks, Color(0.8, 0.85, 1.0, 0.7), 0.15)
	_float_specks = KIT.particles(root, KIT.quad(Vector2.ONE * 0.09, KIT.puff_material(Color.WHITE)), specks, 160, 4.0)
	_float_specks.position.y = 0.2

func _begin_gravidade_zero() -> void:
	_float_specks.emitting = true

func _end_gravidade_zero() -> void:
	_float_specks.emitting = false

# --- Órbita: Portais --------------------------------------------------------------------------

func _build_portais(root: Node3D) -> void:
	var r := float(EVENTS.of("portais").get("raio", 0.9))
	for color in [Color("#4fb4ff"), Color("#ff9a3c")]:
		var portal := Node3D.new()
		root.add_child(portal)
		var ring := TorusMesh.new()
		ring.inner_radius = r - 0.09
		ring.outer_radius = r + 0.04
		ring.rings = 48
		ring.ring_segments = 10
		_part(portal, ring, Vector3.ZERO, color, true).rotation.x = PI / 2.0
		var face := CylinderMesh.new()
		face.top_radius = r - 0.06
		face.bottom_radius = r - 0.06
		face.height = 0.02
		face.radial_segments = 40
		var veil := _part(portal, face, Vector3.ZERO, Color(color, 0.38))
		veil.rotation.x = PI / 2.0
		var sparks := KIT.ring_process(r, r - 0.1, Vector3.UP, 180.0, Vector2(0.2, 0.6), Vector3.ZERO, Vector2(0.4, 0.9))
		(sparks as ParticleProcessMaterial).emission_ring_axis = Vector3.BACK
		KIT.fade(sparks, Color(color, 0.9), 0.05)
		var glitter := KIT.particles(portal, KIT.quad(Vector2.ONE * 0.08, KIT.puff_material(Color.WHITE)), sparks, 50, 0.7)
		glitter.local_coords = true
		glitter.emitting = true
		_portals.append(portal)

func _begin_portais() -> void:
	var p := EVENTS.of("portais")
	var span: Array = p.get("do_meio", [3.5, 7.5])
	var height := float(p.get("altura", 1.9))
	var x_span: float = court.HALF.x * 0.55
	var z_max: float = minf(float(span[1]), court.HALF.y - 2.5)
	var z_min: float = minf(float(span[0]), z_max)
	_portal_at = [Vector3(rng.randf_range(-x_span, x_span), height, -rng.randf_range(z_min, z_max)),
		Vector3(rng.randf_range(-x_span, x_span), height, rng.randf_range(z_min, z_max))]
	for k in 2:
		_portals[k].position = _portal_at[k]
		_portals[k].scale = Vector3.ONE * 0.01
	_portal_wait = 0.0
	_ball_before = court.ball.position

func _warn_portais(_dt: float) -> void:
	var grow := smoothstep(0.0, 1.0, 1.0 - warn_left / EVENTS.warning())
	for portal in _portals:
		portal.scale = Vector3.ONE * maxf(0.01, grow)
		portal.rotation.z += 0.05

func _on_portais(dt: float) -> void:
	_portal_wait = maxf(0.0, _portal_wait - dt)
	for portal in _portals:
		portal.rotation.z += dt * 2.0
		portal.scale = Vector3.ONE * clampf(left / 0.3, 0.01, 1.0)
	var ball_now: Vector3 = court.ball.position
	if not mirror and int(court.owner_index) < 0 and court.basket_display_left <= 0.0 and _portal_wait <= 0.0:
		var r := float(EVENTS.of("portais").get("raio", 0.9))
		for k in 2:
			var out := EVENTS.portal_exit(_ball_before, ball_now, _portal_at[k], _portal_at[1 - k], r)
			if out.has("at"):
				var velocity: Vector3 = court.ball_velocity
				court.ball.position = (out.at as Vector3) + velocity.normalized() * 0.06
				ball_now = court.ball.position
				_portal_wait = 0.35
				court.message = "Pelo portal!"
				chaos._ring_at(_portal_at[1 - k], Color("#fff1ca"), 1.3, 0.3)
				break
	_ball_before = ball_now

# --- Órbita: Chuva de meteoros -------------------------------------------------------------------

func _build_meteoros(root: Node3D) -> void:
	var r := float(EVENTS.of("meteoros").get("raio", 1.3))
	for k in int(EVENTS.of("meteoros").get("quantas", 3)):
		var shadow := _disc(root, r, Color(0.05, 0.02, 0.1, 0.0))
		_shadows.append(shadow)
		_rocks.append(_ball_mesh(root, 0.38, Vector3.ZERO, Color("#ff7a2f"), true))
		var flame := KIT.box_process(Vector3.ONE * 0.12, Vector3.UP, 25.0, Vector2(1.0, 2.5), Vector3.ZERO, Vector2(0.6, 1.3))
		KIT.fade(flame, Color(1.0, 0.55, 0.2, 0.85), 0.02)
		_fire.append(KIT.particles(root, KIT.quad(Vector2.ONE * 0.45, KIT.puff_material(Color.WHITE)), flame, 60, 0.45))
		var hole := Node3D.new()
		root.add_child(hole)
		_disc(hole, r * 0.92, Color("#2b2540"))
		var lip := TorusMesh.new()
		lip.inner_radius = r * 0.85
		lip.outer_radius = r * 1.05
		lip.rings = 40
		var rim := _part(hole, lip, Vector3(0, 0.02, 0), Color("#5d4f7a"))
		rim.scale.y = 0.4
		_disc(hole, r * 0.45, Color("#ff9a4a", 0.6)).position.y = 0.01
		_holes.append(hole)

func _begin_meteoros() -> void:
	_craters = EVENTS.spots(rng, _shadows.size(), court.HALF, float(EVENTS.of("meteoros").get("distancia", 2.4)))
	for k in _shadows.size():
		var at: Vector3 = _craters[k] if k < _craters.size() else Vector3(0, -30, 0)
		_shadows[k].position = at + Vector3.UP * 0.01
		_shadows[k].show()
		_holes[k].position = at + Vector3.UP * 0.006
		_holes[k].hide()
		_rocks[k].show()
		_fire[k].emitting = true

func _meteor_sky(at: Vector3) -> Vector3:
	return at + Vector3(4.0, 18.0, -3.0)

func _warn_meteoros(_dt: float) -> void:
	var share := 1.0 - warn_left / EVENTS.warning()
	for k in _shadows.size():
		_shadows[k].scale = Vector3(lerpf(0.3, 1.0, share), 1.0, lerpf(0.3, 1.0, share))
		(_shadows[k].material_override as StandardMaterial3D).albedo_color.a = 0.6 * share
		var at: Vector3 = _shadows[k].position
		_rocks[k].global_position = _meteor_sky(at).lerp(at, share * share)
		_fire[k].global_position = _rocks[k].global_position

func _go_meteoros() -> void:
	var r := float(EVENTS.of("meteoros").get("raio", 1.3))
	for k in _shadows.size():
		_shadows[k].hide()
		_rocks[k].hide()
		_fire[k].emitting = false
		_holes[k].show()
		chaos._ring_at(_holes[k].position + Vector3.UP * 0.05, Color("#ff9a4a"), r * 2.0, 0.5)
	court._feel.trigger(0.12, 0.1, 0.0, Haptics.Kind.IMPACT, 1.0, false)
	for i in court.roster.size():
		if EVENTS.hit(court.roster[i].position, _craters, r):
			_knock(i, float(EVENTS.of("meteoros").get("queda", 1.0)))

func _out_meteoros(_dt: float) -> void:
	var share := clampf(_outro / float(OUTRO.meteoros), 0.0, 1.0)
	for hole in _holes:
		hole.scale = Vector3(share, 1.0, share)

func _end_meteoros() -> void:
	for hole in _holes:
		hole.scale = Vector3.ONE

# --- Órbita: Aro em órbita ---------------------------------------------------------------------

func _begin_aro_orbita() -> void:
	_orbit_team = rng.randi() % 2
	_rim_paint = (court.rim_meshes[_orbit_team].material_override as StandardMaterial3D).albedo_color

func _warn_aro_orbita(_dt: float) -> void:
	var glow := 0.5 + 0.5 * sin(warn_left * 20.0)
	(court.rim_meshes[_orbit_team].material_override as StandardMaterial3D).albedo_color = _rim_paint.lerp(TINT, glow)

## The rim mesh follows the gameplay rim: caos_basquete_jogo.gd _place_rims.
func _on_aro_orbita(_dt: float) -> void:
	(court.rim_meshes[_orbit_team].material_override as StandardMaterial3D).albedo_color = _rim_paint.lerp(TINT, 0.45)

func _end_aro_orbita() -> void:
	(court.rim_meshes[_orbit_team].material_override as StandardMaterial3D).albedo_color = _rim_paint

# --- LAN (fase 3) ----------------------------------------------------------------

## What a guest needs to draw the event (caos_basquete_jogo.gd lan_state).
## Packed: [event index in the deck (-1 none), seed, warning, acting, clock,
## leaving, holding, the animal's pose or nothing].
func lan_state() -> Array:
	if kind == "":
		return [-1]
	var pose: Variant = null
	if kind == "vira_lata":
		pose = Vector4(_dog.position.x, _dog.position.y, _dog.position.z, _dog.rotation.y)
	elif kind == "macaco":
		pose = _monkey.global_position
	return [EVENTS.deck(arena).find(kind), _seed, warn_left, left, clock, _outro, _holding, pose]

## A guest follows the host's [param data]: a new event starts here with the
## host's seed, its phases change when the host's do.
func apply_lan_state(state: Array) -> void:
	var deck := EVENTS.deck(arena)
	var index := int(state[0])
	var data := {"k": String(deck[index]) if index >= 0 and index < deck.size() else ""}
	if state.size() >= 8:
		data.merge({"s": state[1], "w": state[2], "l": state[3], "c": state[4], "o": state[5], "h": state[6]})
		if state[7] is Vector4:
			data["dog"] = [Vector3(state[7].x, state[7].y, state[7].z), state[7].w]
		elif state[7] is Vector3:
			data["mk"] = state[7]
	var next := String(data.get("k", ""))
	var warn := float(data.get("w", 0.0))
	if next != kind:
		if kind != "":
			_finish()
		if next != "":
			_seed = int(data.get("s", 0))
			_start(next)
	elif kind != "" and warn_left > 0.0 and warn <= 0.0:
		_call("_go_", kind, [])
	warn_left = warn
	left = float(data.get("l", 0.0))
	clock = float(data.get("c", 0.0))
	_outro = float(data.get("o", 0.0))
	_holding = bool(data.get("h", false))
	if data.has("dog") and _dog != null:
		_dog.position = data.dog[0]
		_dog.rotation.y = float(data.dog[1])
	if data.has("mk") and _monkey != null:
		_monkey.global_position = data.mk

## Between the host's states a guest plays the event's look on its own clock
## (phase changes wait for the host).
func _mirror_step(dt: float) -> void:
	if warn_left > 0.0:
		_call("_warn_", kind, [dt])
		warn_left = maxf(0.0005, warn_left - dt)
	elif left > 0.0:
		_call("_on_", kind, [dt])
		left = maxf(0.0005, left - dt)
		clock += dt
	else:
		_call("_out_", kind, [dt])
		_outro = maxf(0.0005, _outro - dt)
