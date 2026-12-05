extends Node
## Drives real-time cartoon facial life on an athlete's face ShaderMaterial:
## natural randomized blinking, playful eye glances, cheeky idle winks, and
## reactive humorous expressions (happy grin, wide-eyed excitement, effort).

const EXPR_NONE := -1
const EXPR_HAPPY := 0
const EXPR_EXCITED := 1
const EXPR_EFFORT := 2
const EXPR_WINK := 3
const EXPR_DIZZY := 4

const FAR_FACE_DIST_SQ := 28.0 * 28.0

var avatar: Node3D
var _rng := RandomNumberGenerator.new()
var _blink_timer := 1.8
var _blink_phase := -1.0
var _double_blink := false
var _look_timer := 1.5
var _look_target := Vector2.ZERO
var _look_now := Vector2.ZERO
var _wink_timer := 6.5
var _manual_expr := EXPR_NONE
var _manual_timer := 0.0
var _face_mat: ShaderMaterial = null
var _last_blink := -1.0
var _last_look := Vector2(99.0, 99.0)
var _last_expr := -99


static func install(target: Node3D) -> Node:
	if target == null:
		return null
	var existing := target.get_node_or_null("AthleteExpression")
	if is_instance_valid(existing):
		return existing
	var ctrl: Node = load("res://game/avatar/athlete_expression.gd").new()
	ctrl.name = "AthleteExpression"
	ctrl.avatar = target
	target.add_child(ctrl)
	target.set_meta("expression", ctrl)
	return ctrl


func _ready() -> void:
	_rng.randomize()
	_blink_timer = _rng.randf_range(1.2, 3.6)
	_look_timer = _rng.randf_range(1.4, 3.2)
	_wink_timer = _rng.randf_range(5.5, 11.0)


func bind_face_material(mat: ShaderMaterial) -> void:
	_face_mat = mat
	_last_blink = -1.0
	_last_look = Vector2(99.0, 99.0)
	_last_expr = -99


## Triggers a temporary cartoon reaction expression (e.g. EXPR_HAPPY on score).
func react(expr: int, duration := 1.25) -> void:
	_manual_expr = expr
	_manual_timer = maxf(duration, 0.1)


func _process(delta: float) -> void:
	if not is_instance_valid(avatar) or not avatar.is_visible_in_tree():
		return
	var cam := get_viewport().get_camera_3d() if get_viewport() != null else null
	if cam != null and cam.global_position.distance_squared_to(avatar.global_position) > FAR_FACE_DIST_SQ:
		return
	if _face_mat == null or not is_instance_valid(_face_mat):
		_find_face_material()
		if _face_mat == null:
			return
	var dt := minf(delta, 0.1)
	if _manual_timer > 0.0:
		_manual_timer -= dt
		if _manual_timer <= 0.0:
			_manual_expr = EXPR_NONE

	# 1. Determine reactive expression from athlete motion state.
	var active_expr := _manual_expr
	var motion = avatar.get_meta("motion") if avatar.has_meta("motion") else null
	var clip := ""
	var air := 0.0
	if motion != null:
		clip = String(motion.get("_clip"))
		air = float(motion.get("_air"))
	if active_expr == EXPR_NONE:
		if clip in ["fut_derrubado", "dive_burnout", "getup_back", "getup_front"]:
			active_expr = EXPR_DIZZY
		elif clip.begins_with("fut_comemora") or clip in ["golfe_comemora", "nice1", "intro_cool", "intro_sass"]:
			active_expr = EXPR_HAPPY
		elif clip.begins_with("jump_rise") or clip == "jump_fall" or clip.begins_with("spike") or clip.begins_with("dive") or clip == "set_air" or air > 0.14:
			active_expr = EXPR_EXCITED
		elif clip in ["charge", "serve", "fut_chute", "golfe_swing", "sprint_start", "kick_l", "kick_r"]:
			active_expr = EXPR_EFFORT

	# 2. Playful idle wink (only when standing/idling peacefully).
	var calm_idle := active_expr == EXPR_NONE and (clip.is_empty() or clip in ["idle", "idle_alt", "stand"])
	if calm_idle:
		_wink_timer -= dt
		if _wink_timer <= 0.0:
			_wink_timer = _rng.randf_range(7.0, 14.0)
			if _rng.randf() < 0.45:
				react(EXPR_WINK, 0.62)
				active_expr = EXPR_WINK

	# 3. Natural snappy cartoon blinking.
	var blink_val := 0.0
	if active_expr == EXPR_NONE:
		if _blink_phase >= 0.0:
			_blink_phase += dt / 0.135
			if _blink_phase >= 1.0:
				_blink_phase = -1.0
				if _double_blink:
					_double_blink = false
					_blink_timer = 0.09
				else:
					_blink_timer = _rng.randf_range(2.2, 4.8)
			else:
				blink_val = sin(_blink_phase * PI)
		else:
			_blink_timer -= dt
			if _blink_timer <= 0.0:
				_blink_phase = 0.0
				_double_blink = _rng.randf() < 0.22

	# 4. Playful subtle eye darts (glancing around naturally).
	_look_timer -= dt
	if _look_timer <= 0.0:
		_look_timer = _rng.randf_range(1.6, 3.8)
		if calm_idle and _rng.randf() < 0.65:
			_look_target = Vector2(_rng.randf_range(-0.7, 0.7), _rng.randf_range(-0.35, 0.45))
		else:
			_look_target = Vector2.ZERO
	if not calm_idle:
		_look_target = Vector2.ZERO
	_look_now = _look_now.lerp(_look_target, 1.0 - exp(-12.0 * dt))

	if absf(blink_val - _last_blink) > 0.004:
		_last_blink = blink_val
		_face_mat.set_shader_parameter("blink", blink_val)
	if _look_now.distance_squared_to(_last_look) > 0.0001:
		_last_look = _look_now
		_face_mat.set_shader_parameter("eye_look", _look_now)
	if active_expr != _last_expr:
		_last_expr = active_expr
		_face_mat.set_shader_parameter("expression_override", active_expr)


func _find_face_material() -> void:
	for node in avatar.find_children("Corpo", "MeshInstance3D", true, false):
		var body := node as MeshInstance3D
		if body.mesh == null:
			continue
		for s in body.mesh.get_surface_count():
			var mat := body.get_surface_override_material(s) as ShaderMaterial
			if mat != null and mat.shader != null and mat.shader.resource_path.ends_with("spatial_athlete_face.gdshader"):
				_face_mat = mat
				return
