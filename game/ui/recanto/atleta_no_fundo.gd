extends SubViewport
## The player's own avatar, drawn live over a sport's menu background (the
## visual identity's "fundos de quadra": the arena shot from the game itself
## by tools/captura_fundos_esportes.gd). A transparent view seen from the
## very camera of that shot (game/data/fundos_esportes.json), lit by the
## scene's sun, the avatar standing where the shot left room for it and
## holding the sport's object: dribbling the basketball, a volleyball at the
## hip, the football at the feet, the racket, the golf club or the cue.
## The menu lays its texture over the background, in step with it
## (menu_fx.gd LiveBackdrop.figure).

const DATA := "res://game/data/fundos_esportes.json"
const VISUAL := preload("res://game/ui/recanto/recanto_theme.gd")
const LOOK := preload("res://game/avatar/avatar_look.gd")
const MOTION := preload("res://game/avatar/athlete_motion.gd")
const ARM := preload("res://game/avatar/athlete_arm.gd")
const HAND := preload("res://game/avatar/athlete_hand.gd")
const PROPS := preload("res://game/ui/recanto/sports_props.gd")
const POSES := preload("res://game/ui/recanto/poses_menu.gd")
## The hand that holds things, in athlete space (facing +Z): -X is the right.
const MAIN_SIDE := -1.0
const BALL_RADIUS := 0.23
const FOOTBALL_RADIUS := 0.127
const DRIBBLE_PERIOD := 0.54
## The dribbling hand stays this clear of the ball (as on the loading screen).
const PALM_CLEARANCE := 0.035
## Tennis ready stance (actor space): the hitting palm in front of the right
## hip, the racket tilted out on the right (handle, grip to head) with its
## strings to the front, clear of the ball the other hand holds in view; the
## racket at the tennis game's size (athlete_visual.gd RACKET_SCALE) with a
## handle the closed fingers fit round.
const RACKET_SCALE := 0.75
const RACKET_HANDLE := 0.045
const READY_PALM := Vector3(-0.27, 0.64, 0.22)
const READY_HANDLE := Vector3(-0.80, 0.55, 0.15)
const READY_STRINGS := Vector3(0.0, 0.1, 1.0)
## The forehand, in a loop of FOREHAND_PERIOD s (phases 0..1): the other
## hand holds the ball (BALL_HOLD, actor space) and lets it drop at
## BALL_DROP, once the racket is back (out of the ball's way: the ready
## racket stands in front of the held ball); it bounces at BALL_BOUNCE ahead of the athlete and meets the
## strings at BALL_HIT, where the racket really is (measured each loop,
## poses_menu.strings_hit); it flies off the strings' way at BALL_SPEED m/s,
## out of sight by BALL_GONE, and a new ball is in the hand from BALL_BACK.
## Racket keys [phase, palm, handle, strings] (actor space, right hand -X):
## ready, backswing, the swing, the hit, follow-through over the other
## shoulder, ready again (the tennis game's forehand, mirrored).
const FOREHAND_PERIOD := 2.4
const TENNIS_BALL_RADIUS := 0.07
const BALL_HOLD := Vector3(0.24, 0.86, 0.34)
const BALL_DROP := 0.40
const BALL_BOUNCE := 0.55
const BALL_HIT := 0.70
const BALL_GONE := 0.80
const BALL_BACK := 0.94
const BALL_SPEED := 9.0
## The last stretch before the hit (phase) the ball is drawn onto the strings.
const BALL_SNAP := 0.05
const FOREHAND := [
	[0.0, READY_PALM, READY_HANDLE, READY_STRINGS],
	[0.18, READY_PALM, READY_HANDLE, READY_STRINGS],
	[0.40, Vector3(-0.42, 0.78, -0.08), Vector3(-0.45, 0.55, -0.70), Vector3(0.0, 0.0, 1.0)],
	[0.52, Vector3(-0.42, 0.78, -0.08), Vector3(-0.45, 0.55, -0.70), Vector3(0.0, 0.0, 1.0)],
	[0.64, Vector3(-0.44, 0.70, 0.06), Vector3(-0.35, 0.80, -0.20), Vector3(0.0, 0.0, 1.0)],
	[0.70, Vector3(-0.40, 0.76, 0.28), Vector3(-0.80, 0.50, 0.30), Vector3(0.0, 0.12, 1.0)],
	[0.82, Vector3(0.02, 0.98, 0.30), Vector3(0.40, 0.80, -0.40), Vector3(0.8, 0.0, 0.4)],
	[1.0, READY_PALM, READY_HANDLE, READY_STRINGS],
]

static var _data: Dictionary = {}

var sport := ""
var _stage: Node3D
var _camera: Camera3D
var _sun: DirectionalLight3D
var _fill: DirectionalLight3D
var _actor: Node3D
var _avatar: Node3D
var _motion: MOTION
var _look: Dictionary = {}
var _hands: Array = []
var _arms: Array = []
var _prop: Node3D
var _time := 0.0
## Tennis: the ball, where it meets the strings and the way it is sent
## (actor space, measured at the last hit) and the loop's last phase.
var _tennis_ball: MeshInstance3D
var _hit_at := Vector3.INF
var _hit_way := Vector3.BACK
var _last_phase := 0.0

## Every sport's background: image, camera, the avatar's place, its object.
static func data() -> Dictionary:
	if _data.is_empty():
		var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(DATA))
		_data = parsed if parsed is Dictionary else {}
	return _data

## The background image of [param name] (a sport: basquete, tenis, volei,
## futebol, sinuca, golfe), or null.
static func background(name: String) -> Texture2D:
	var info: Dictionary = data().get(name, {})
	var path := String(info.get("imagem", ""))
	return load(path) as Texture2D if path != "" and ResourceLoader.exists(path) else null

func _init() -> void:
	transparent_bg = true
	own_world_3d = true
	msaa_3d = Viewport.MSAA_4X
	anisotropic_filtering_level = Viewport.ANISOTROPY_16X
	texture_mipmap_bias = -0.35
	size = Vector2i(1600, 900)
	render_target_update_mode = SubViewport.UPDATE_DISABLED

## Shows the player in [param name]'s arena ("" hides and stops drawing).
func show_sport(name: String) -> void:
	if name == sport:
		return
	sport = name
	var info: Dictionary = data().get(name, {})
	if info.is_empty():
		render_target_update_mode = SubViewport.UPDATE_DISABLED
		return
	render_target_update_mode = SubViewport.UPDATE_ALWAYS
	_build(info)

func _vec(value: Variant) -> Vector3:
	var a: Array = value if value is Array else []
	return Vector3(float(a[0]), float(a[1]), float(a[2])) if a.size() == 3 else Vector3.ZERO

func _build(info: Dictionary) -> void:
	if _stage == null or not is_instance_valid(_stage):
		_stage = Node3D.new()
		add_child(_stage)
		var world := WorldEnvironment.new()
		world.environment = Environment.new()
		world.environment.background_mode = Environment.BG_CLEAR_COLOR
		world.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
		world.environment.ambient_light_color = VISUAL.CREAM
		world.environment.ambient_light_energy = 0.62
		_stage.add_child(world)
		_camera = Camera3D.new()
		_camera.near = 0.05
		_stage.add_child(_camera)
		_camera.current = true
		_sun = DirectionalLight3D.new()
		_stage.add_child(_sun)
		# A soft fill from the camera side, so the face never sinks into shadow.
		_fill = DirectionalLight3D.new()
		_fill.light_color = VISUAL.LAVENDER
		_fill.light_energy = 0.35
		_stage.add_child(_fill)
		_actor = Node3D.new()
		_stage.add_child(_actor)
		_shadow_blob()
		_look = LOOK.local_look()
		_avatar = LOOK.attach(_actor, _look, true)
		if _avatar == null:
			return
		_motion = _avatar.get_meta("motion") as MOTION
		# The real hand turns all the way (palm down on a ball, round a handle),
		# not only the 32° of a bare wrist.
		_motion.measured_palm = true
		_motion.wrist_limit = 65.0
		for side in [-1.0, 1.0]:
			var hand := HAND.new()
			_actor.add_child(hand)
			var skin := StandardMaterial3D.new()
			skin.albedo_color = _look.skin
			hand.setup(side, 0.068, skin)
			LOOK.add_wristwear(hand, _look)
			_hands.append(hand)
			var arm := ARM.new(_actor, hand, LOOK.shirt_color(_look))
			arm.model_motion = _motion
			arm.wrist_offset = 0.046
			arm.cover_shoulder(_actor)
			_arms.append(arm)
	else:
		var latest_look := LOOK.local_look()
		if latest_look != _look and _avatar != null:
			_look = latest_look
			LOOK.apply(_avatar, _look)
		if _motion != null:
			_motion.gait_feet = {}
			_motion.gait_weight = 0.0
			_motion.gait_bounce = 0.0
			_motion.gait_slide = 0.0
			_motion.reset_bind()
			for s in [-1.0, 1.0]:
				_motion.set_hand_wrap(s, Vector2.ZERO)
	_camera.fov = float(info.get("fov", 50.0))
	_camera.position = _vec(info.camera)
	_camera.look_at(_vec(info.alvo), Vector3.UP)
	var sol: Dictionary = info.get("sol", {})
	_sun.light_color = Color(String(sol.get("cor", "fff3da")))
	_sun.light_energy = float(sol.get("energia", 1.0)) * 1.15
	var toward := _vec(sol.get("direcao", [-0.4, -0.8, -0.4])).normalized()
	_sun.look_at(_sun.position + toward, Vector3.UP if absf(toward.y) < 0.98 else Vector3.FORWARD)
	_fill.look_at(_fill.position + (_vec(info.atleta) - _camera.position).normalized(), Vector3.UP)
	_actor.position = _vec(info.atleta)
	_actor.rotation.y = float(info.get("giro", 0.0))
	if _prop != null and is_instance_valid(_prop):
		_prop.queue_free()
		_prop = null
	if _tennis_ball != null and is_instance_valid(_tennis_ball):
		_tennis_ball.queue_free()
		_tennis_ball = null
	_hit_at = Vector3.INF
	_time = 0.0
	_last_phase = 0.0
	_prop = _build_prop(String(info.get("objeto", "")))
	if _prop != null:
		_actor.add_child(_prop)
	if String(info.get("objeto", "")) == "raquete":
		_tennis_ball = _sphere(TENNIS_BALL_RADIUS, PROPS.tennis_ball_material())
		_actor.add_child(_tennis_ball)
	# Pose immediately so the very first rendered frame of the new sport is clean.
	_process(0.0)

## A soft dark disc under the feet: the avatar stands on the photographed
## ground (it casts no real shadow there).
func _shadow_blob() -> void:
	var disc := MeshInstance3D.new()
	var quad := QuadMesh.new()
	quad.size = Vector2(1.1, 1.1)
	quad.orientation = PlaneMesh.FACE_Y
	disc.mesh = quad
	var paint := StandardMaterial3D.new()
	paint.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	paint.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	var spot := GradientTexture2D.new()
	spot.fill = GradientTexture2D.FILL_RADIAL
	spot.fill_from = Vector2(0.5, 0.5)
	spot.fill_to = Vector2(1.0, 0.5)
	var fade := Gradient.new()
	fade.set_color(0, Color(0, 0, 0, 0.45))
	fade.set_color(1, Color(0, 0, 0, 0.0))
	spot.gradient = fade
	paint.albedo_texture = spot
	disc.material_override = paint
	disc.position.y = 0.01
	disc.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_actor.add_child(disc)

func _sphere(radius: float, material: Material) -> MeshInstance3D:
	var ball := MeshInstance3D.new()
	var mesh := SphereMesh.new()
	mesh.radius = radius
	mesh.height = radius * 2.0
	ball.mesh = mesh
	ball.material_override = material
	return ball

func _stick(length: float, radius: float, tint: Color, tip: Color) -> Node3D:
	var stick := Node3D.new()
	var body := MeshInstance3D.new()
	var tube := CylinderMesh.new()
	tube.top_radius = radius * 0.7
	tube.bottom_radius = radius
	tube.height = length
	body.mesh = tube
	var paint := StandardMaterial3D.new()
	paint.albedo_color = tint
	paint.roughness = 0.45
	body.material_override = paint
	body.position.y = length * 0.5
	stick.add_child(body)
	var end := MeshInstance3D.new()
	var cap := BoxMesh.new()
	cap.size = Vector3(radius * 4.0, radius * 3.0, radius * 6.0)
	end.mesh = cap
	var end_paint := StandardMaterial3D.new()
	end_paint.albedo_color = tip
	end_paint.metallic = 0.5
	end_paint.roughness = 0.35
	end.material_override = end_paint
	stick.add_child(end)
	return stick

func _build_prop(kind: String) -> Node3D:
	match kind:
		"bola_basquete":
			return _sphere(BALL_RADIUS, PROPS.basketball_material())
		"bola_volei":
			return _sphere(BALL_RADIUS, PROPS.volleyball_material())
		"bola_futebol":
			return _sphere(FOOTBALL_RADIUS, PROPS.soccer_ball_material())
		"raquete":
			return PROPS.tennis_racket(RACKET_HANDLE)
		"taco_golfe":
			return _stick(0.76, 0.012, Color("#c9ccd3"), Color("#3b4170"))
		"taco_sinuca":
			return _pool_cue()
	return null

## The pool cue as in the game (billiards/motion.gd, same parts and colors),
## standing on its butt: rubber bumper on the floor, dark wrapped butt, maple
## shaft tapering up to the ivory ferrule and the blue-chalked tip. Its
## origin is the floor point, +Y up to the tip (1.45 m).
func _pool_cue() -> Node3D:
	const TABLE := preload("res://game/billiards/table.gd")
	const LENGTH := 1.45
	var cue := Node3D.new()
	TABLE.rod(cue, Vector3.ZERO, Vector3(0, 0.012, 0), 0.0150, Color("#141418"), 0.0150)
	TABLE.rod(cue, Vector3(0, 0.012, 0), Vector3(0, 0.38, 0), 0.0145, Color("#262633"), 0.0124)
	TABLE.rod(cue, Vector3(0, 0.38, 0), Vector3(0, LENGTH - 0.025, 0), 0.0124, Color("#bb8954"), 0.0055)
	TABLE.rod(cue, Vector3(0, LENGTH - 0.025, 0), Vector3(0, LENGTH - 0.006, 0), 0.0055, Color("#eee1c4"), 0.0054)
	TABLE.rod(cue, Vector3(0, LENGTH - 0.006, 0), Vector3(0, LENGTH, 0), 0.0054, Color("#468eb5"), 0.0050)
	return cue

func _process(delta: float) -> void:
	if _actor == null or _motion == null or render_target_update_mode == SubViewport.UPDATE_DISABLED:
		return
	_time += delta
	var kind := String(data().get(sport, {}).get("objeto", ""))
	_motion.gait_feet = {}
	_motion.gait_weight = 0.0
	if kind == "bola_futebol":
		# Keepy-uppy: the kicking foot comes up to the ball (poses_menu.gd).
		POSES.juggle_leg(_actor, _motion, MAIN_SIDE, _time)
	_motion.animate("idle", delta, 1.0, false, -1.0, true)
	for i in _arms.size():
		var side := -1.0 if i == 0 else 1.0
		var main := side == MAIN_SIDE
		var target := Vector3(side * 0.29, 0.80, 0.18)
		var palm := Vector3.DOWN
		var fingers := Vector3.BACK
		var contact := false
		if kind == "bola_futebol":
			# Arms out for balance.
			target = Vector3(side * 0.42, 0.86, 0.12)
		elif kind == "raquete" and not main and _prop != null:
			# The other hand: holds the ball, lets it drop, out for balance
			# through the swing, back for the next ball.
			var u := fposmod(_time / FOREHAND_PERIOD, 1.0)
			var holding := BALL_HOLD - Vector3.UP * (TENNIS_BALL_RADIUS + 0.015)
			var balance := Vector3(0.32, 0.95, 0.42)
			if u < BALL_DROP:
				target = holding
				palm = Vector3.UP
				contact = true
			elif u < 0.84:
				target = holding.lerp(balance, smoothstep(BALL_DROP, BALL_DROP + 0.12, u)).lerp(Vector3(0.24, 0.84, 0.22), smoothstep(0.72, 0.84, u))
			else:
				target = Vector3(0.24, 0.84, 0.22).lerp(holding, smoothstep(0.84, BALL_BACK, u))
				palm = Vector3.DOWN.lerp(Vector3.UP, smoothstep(0.84, BALL_BACK, u)).normalized()
				contact = u > BALL_BACK - 0.03
		if main:
			match kind:
				"bola_basquete":
					var bounce := 1.0 - pow(absf(fposmod(_time / DRIBBLE_PERIOD + 0.5, 1.0) * 2.0 - 1.0), 2.0)
					_prop.position = Vector3(0.34 * MAIN_SIDE, lerpf(0.24, 0.58, bounce), 0.30)
					target = _prop.position + Vector3(0, BALL_RADIUS + 0.02, 0)
					contact = true
				"bola_volei":
					# Held against the hip, the hand over its outside.
					_prop.position = Vector3(0.36 * MAIN_SIDE, 0.70, 0.12)
					target = _prop.position + Vector3(0.10 * MAIN_SIDE, BALL_RADIUS * 0.75, 0.0)
					palm = Vector3(-MAIN_SIDE * 0.6, -0.8, 0.0).normalized()
					contact = true
				"raquete":
					# The forehand: the hand turned to hold the handle as in the game.
					var key := POSES.sample_stroke(FOREHAND, fposmod(_time / FOREHAND_PERIOD, 1.0))
					var hold := POSES.racket_hand(key[1], key[2], MAIN_SIDE)
					target = key[0]
					fingers = hold[0]
					palm = hold[1]
					contact = true
				"taco_golfe", "taco_sinuca":
					target = Vector3(0.36 * MAIN_SIDE, 0.86, 0.22)
					if kind == "taco_sinuca":
						var sway := sin(_time * 1.65)
						target += Vector3(0.035 * MAIN_SIDE * sway,0.10 + 0.045 * sway,0.035 * cos(_time * 1.65))
					palm = Vector3(-MAIN_SIDE, 0, 0)
		var shoulder := ARM.shoulder(_actor, _actor, side, _look.height, _look.weight)
		_arms[i].pose(_hands[i], shoulder, target, Vector3(side * 0.64, -0.76, -0.1),
			1.31, delta, Vector3.ZERO, Vector3.BACK, Vector3.ZERO, fingers, palm, 0.50, contact)
		if main and kind == "raquete" and _prop != null:
			# The racket in the closed fingers, before the other hand reaches it.
			POSES.grip_racket(_prop, _motion, MAIN_SIDE, RACKET_SCALE)
	if _prop == null:
		return
	var hand := _hands[0 if MAIN_SIDE < 0.0 else 1] as Node3D
	match kind:
		"bola_basquete", "bola_volei":
			_keep_ball_off_hand()
		"bola_futebol":
			POSES.juggle_ball(_actor, _motion, MAIN_SIDE, _prop, FOOTBALL_RADIUS, _time)
			_prop.rotate_x(delta * 5.0)
		"raquete":
			_forehand_ball(delta)
		"taco_golfe", "taco_sinuca":
			# Standing on its end beside the foot, held cleanly at the grip in the real palm.
			var grip: Vector3 = _actor.to_local(_motion.palm_surface(MAIN_SIDE)[0]) if _motion.experimental_skeleton != null else hand.position
			if _motion.experimental_skeleton != null:
				_motion.set_hand_wrap(MAIN_SIDE, Vector2(1.1, 1.0))
			var foot := Vector3(grip.x + 0.06 * MAIN_SIDE, 0.0, grip.z + 0.05)
			var up := grip - foot
			_prop.position = foot
			_prop.basis = Basis(Quaternion(Vector3.UP, up.normalized())) if up.length() > 0.1 else Basis()

## The forehand's ball over the loop: in the hand, dropped, bounced, met by
## the strings where they really are, sent off their way, back in the hand.
func _forehand_ball(delta: float) -> void:
	if _tennis_ball == null:
		return
	var u := fposmod(_time / FOREHAND_PERIOD, 1.0)
	var live: Array = POSES.strings_hit(_prop, _actor, TENNIS_BALL_RADIUS)
	if _last_phase < BALL_HIT and u >= BALL_HIT or _hit_at == Vector3.INF:
		# Measured where the strings meet it, for this loop and the next.
		_hit_at = live[0]
		_hit_way = live[1]
	_last_phase = u
	var t := u * FOREHAND_PERIOD
	var bounce := Vector3(lerpf(BALL_HOLD.x, _hit_at.x, 0.7), TENNIS_BALL_RADIUS, _hit_at.z + 0.25)
	var at := BALL_HOLD
	_tennis_ball.visible = u < BALL_GONE or u >= BALL_BACK
	if u >= BALL_DROP and u < BALL_BOUNCE:
		at = POSES.arc(BALL_HOLD, bounce, BALL_DROP * FOREHAND_PERIOD, BALL_BOUNCE * FOREHAND_PERIOD, t)
	elif u >= BALL_BOUNCE and u < BALL_HIT:
		at = POSES.arc(bounce, _hit_at, BALL_BOUNCE * FOREHAND_PERIOD, BALL_HIT * FOREHAND_PERIOD, t)
		# Onto the strings where they are now, so racket and ball meet.
		at = at.lerp(live[0], smoothstep(BALL_HIT - BALL_SNAP, BALL_HIT, u))
	elif u >= BALL_HIT and u < BALL_GONE:
		at = _hit_at + _hit_way * BALL_SPEED * (t - BALL_HIT * FOREHAND_PERIOD)
	_tennis_ball.position = at
	_tennis_ball.rotate_x(delta * 9.0)

## A ball in hand never lets the palm or fingers sink into it (the hand eases
## to its target a little late): it gives way, a palm's clearance off.
func _keep_ball_off_hand() -> void:
	if _motion.experimental_skeleton == null:
		return
	var surface: Array = _motion.palm_surface(MAIN_SIDE)
	var palm: Vector3 = surface[0]
	var fingers: Vector3 = palm + (surface[2] as Vector3).normalized() * 0.07 if surface.size() > 2 else palm
	var radius := BALL_RADIUS + PALM_CLEARANCE
	for point in [palm, fingers]:
		var gap: Vector3 = _prop.global_position - point
		if gap.length() < radius:
			var level := Vector2(gap.x, gap.z).length()
			var below := sqrt(maxf(radius * radius - level * level, 0.0))
			_prop.global_position.y = minf(_prop.global_position.y, point.y - below)
