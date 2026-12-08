extends Node3D
## Golfe arcade: a round on one of the courses of game/golf/campo_golfe.gd
## (Morro do Recanto, Orla do Recanto), the player against 1 to 3 friend
## bots (or people on LAN), stroke play.
## Original to Recanto Sports: our athletes, our course, the arcade golf
## mechanics of the genre.
##
## A turn: aim (left/right; it starts along the fairway, not at the cup,
## and turns slowly at first for precision), pick the club (the best one is chosen for the
## distance), then the three-press swing (game/golf/regras_golfe.gd): start,
## power, accuracy; spin held during the swing (forward topspin, back
## backspin, left/right curve). The ball (game/golf/bola_golfe.gd) flies,
## bounces and rolls by the ground and the slope; water and out of bounds
## cost a stroke and the ball comes back. Who is farthest from the hole
## plays next. Keys of every sport's list (game/core/teclas_esportes.gd
## "golfe"), gamepad included; Esc / Start pause.
##
## "ver_campo" (Space) turns the free camera on and off: the stick / WASD
## fly it over the hole, Q/E (LB/RB, right stick) turn it, the mouse wheel
## (right stick) brings it closer; dragging the mouse moves (left) or turns
## (right) it. The mini map (game/golf/mapa_golfe.gd) shows the hole from
## above with the balls, the aim and the things passing across it.
##
## Settings: GameConfig meta "golfe_settings" {course: index in
## campo_golfe.gd COURSES, rivals: 1 to 3 friend bot names or "Aleatório",
## holes: 3 or 9 (9: the whole course)} (normalize()).
##
## On LAN (game/golf/lan_golfe.gd, LAN.md) the host runs the round and sends
## its state (estado_lan_golfe.gd); a guest only shows it and sends its own
## golfer's aim/spin and presses. Seats are the golfers' indices.

const VISUAL := preload("res://game/ui/recanto/recanto_theme.gd")
const LOOK := preload("res://game/avatar/avatar_look.gd")
const PROGRESS := preload("res://game/core/progresso_atleta.gd")
const END_SCREEN := preload("res://game/ui/recanto/fim_de_partida.gd")
const VERSUS := preload("res://game/ui/recanto/versus_intro.gd")
const ATTR := preload("res://game/core/atributos_atleta.gd")
const KEYS := preload("res://game/core/teclas_esportes.gd")
const FRIENDS := preload("res://game/core/bots_amigos.gd")
const CATALOG := preload("res://game/volleyball/catalog.gd")
const RULES := preload("res://game/golf/regras_golfe.gd")
const BODY_GUARD := preload("res://game/avatar/body_guard.gd")
const COLLIDER := preload("res://game/avatar/body_collider.gd")
const ATHLETE_PHYSICS := preload("res://game/avatar/athlete_physics.gd")
const BALL := preload("res://game/golf/bola_golfe.gd")
const COURSE := preload("res://game/golf/campo_golfe.gd")
const MOVES := preload("res://game/avatar/movimentos_golfe.gd")
const MAP := preload("res://game/golf/mapa_golfe.gd")
const CHAOS := preload("res://game/golf/caos_golfe.gd")
const RACE := preload("res://game/golf/corrida_golfe.gd")
const CARD_VIEW := preload("res://game/golf/carta_caos_golfe.gd")
## The Caos card: seconds it stays big in the middle, and its scale once
## tucked under the score panel for the rest of the hole.
const CARD_HOLD := 2.4
const CARD_BIG := 0.88
const CARD_SMALL := 0.4
const PAUSE_SCENE := preload("res://game/ui/pause_menu.tscn")
## Golf's own sounds (tools/audio/gerar_sfx.py): a club's drive and a putt,
## the hard "tic" of the ball on what is not ground (a pin, a ball, a cart),
## the crowd and the boom of a quake or a bomb.
const SOUND_HIT := preload("res://game/audio/sfx/golfe/tacada_drive.wav")
const SOUND_PUTT := preload("res://game/audio/sfx/golfe/tacada_putt.wav")
const SOUND_BOUNCE := preload("res://game/audio/sfx/golfe/quique.wav")
const SOUND_CHEER := preload("res://game/audio/sfx/comum/torcida_vibra.wav")
const SOUND_BOOM := preload("res://game/audio/sfx/comum/impacto.wav")
## What the ball meets, by ground.
const GROUND_SOUNDS := {
	"grass": preload("res://game/audio/sfx/golfe/chao_grama.wav"),
	"sand": preload("res://game/audio/sfx/golfe/chao_areia.wav"),
	"water": preload("res://game/audio/sfx/golfe/chao_agua.wav"),
	"floor": preload("res://game/audio/sfx/golfe/chao_piso.wav"),
	"dirt": preload("res://game/audio/sfx/golfe/chao_terra.wav"),
}
## How each ground feels: how deep a ball at rest sits in it (m, of the
## shown radius BALL_SHOWN), the colour and amount of what a shot or a
## landing throws up, its sound [GROUND_SOUNDS key, dB, pitch] and the tint
## of its name on the HUD. Sand swallows the ball and sprays; the rough hides
## it and throws grass; the water splashes; the sidewalk only knocks.
const GROUND_FEEL := {
	"tee": {"spray": Color("#7fbf5a"), "amount": 8, "sound": ["grass", -14.0, 1.2]},
	"fairway": {"spray": Color("#6ab64a"), "amount": 10, "sound": ["grass", -12.0, 1.15]},
	"franja": {"spray": Color("#74b850"), "amount": 8, "sound": ["grass", -14.0, 1.2]},
	"green": {"spray": Color("#8fd468"), "amount": 3, "sound": ["grass", -20.0, 1.35]},
	"rough": {"spray": Color("#3f7a34"), "amount": 26, "sound": ["grass", -5.0, 0.9]},
	"mato": {"spray": Color("#5b6b34"), "amount": 30, "sound": ["grass", -4.0, 0.8]},
	"bunker": {"spray": Color("#ecd9a4"), "amount": 48, "sound": ["sand", -1.0, 0.85]},
	"duna": {"spray": Color("#e3cf98"), "amount": 40, "sound": ["sand", -2.0, 0.95]},
	"agua": {"sink": 0.06, "spray": Color("#d8eeff"), "amount": 60, "sound": ["water", 0.0, 1.0]},
	"lama": {"spray": Color("#6b5236"), "amount": 30, "sound": ["dirt", -2.0, 0.7]},
	"calcada": {"spray": Color("#b8b2a6"), "amount": 14, "sound": ["floor", -6.0, 1.1]},
	"telhado": {"spray": Color("#78bf58"), "amount": 10, "sound": ["floor", -8.0, 1.0]},
}
## The name of each ground on the HUD and its tint there.
const GROUND_NAMES := {"tee": "Tee", "fairway": "Fairway", "franja": "Franja", "green": "Green", "rough": "Rough",
	"mato": "Mato", "bunker": "Areia", "duna": "Duna", "agua": "Água", "lama": "Lama", "calcada": "Calçada", "telhado": "Telhado"}

const COLORS := [VISUAL.CORAL, VISUAL.MINT, VISUAL.LAVENDER, VISUAL.YELLOW]
const RANDOM := "Aleatório"
## Round lengths offered by the menu (9: every hole of the course).
const ROUNDS := [3, 9]
const GOLF_GREEN := Color("#4ade80")
## Visible ball radius (m): bigger than a real one, to be seen from afar.
const BALL_SHOWN := 0.09
## Aim turn speed (rad/s) and the club's length (m, from the hands).
## Aim turn (rad/s): slow and precise while the key is tapped or just
## pressed (AIM_FINE), speeding up toward AIM_FAST when held for long
## (AIM_RAMP s); on the green a share of it (AIM_GREEN), for fine putts.
const AIM_FINE := 0.1
const AIM_FAST := 0.55
const AIM_RAMP := Vector2(0.35, 1.8)
const AIM_GREEN := 0.4
const CLUB_LENGTH := 0.95
## How far the golfer's fingers (x, radians over the knuckles) and thumbs
## (y) close round the club's grip (athlete_motion.gd set_hand_wrap).
const CLUB_HAND_WRAP := Vector2(1.35, 1.05)
## The lead hand sits this far above the trail hand on the grip (m).
const CLUB_HANDS_GAP := 0.07
## Clearance kept between the arms and the trunk or head (m).
const CLUB_ARM_MARGIN := 0.03
const TOUCH := preload("res://game/avatar/volley_touch.gd")
## Clearance for the head box (including when it tilts at impact).
const CLUB_CLEARANCE := 0.07
## The drive's finish: the club from the hands toward the target (athlete +X,
## their left), up and a little in front ((x, up, z) in the athlete's axes).
const CLUB_FINISH := Vector3(0.72, 0.64, 0.22)
## Seconds after the contact for the club to reach the finish's direction.
const CLUB_FINISH_TIME := 0.22
## The top of the backswing: the club from the hands up and away from the
## target (athlete axes, as CLUB_FINISH), reached at CLUB_TOP_AT of the
## swing clip (movimentos_golfe.gd's top).
const CLUB_TOP := Vector3(-0.62, 0.76, 0.12)
const CLUB_TOP_AT := 0.38
## The shaft keeps this far (m) outside the head sphere.
const CLUB_HEAD_CLEAR := 0.04
## The club's samples for the body physics (club space): the shaft below the
## hands down to the head, and the head's toe and heel.
static var club_points := _club_points()

static func _club_points() -> PackedVector3Array:
	var points := COLLIDER.rod_points(Vector3(0, 0, -0.16), Vector3(0, 0, -CLUB_LENGTH), 8)
	points.append_array(PackedVector3Array([Vector3(0.05, 0, -CLUB_LENGTH), Vector3(-0.05, 0, -CLUB_LENGTH)]))
	return points
## Seconds a result stays on screen, and between holes.
const RESULT_TIME := 1.7
const HOLE_END_TIME := 3.2
## States in which the free camera may stay on (it gives way to the swing
## and to the ball in flight).
const FREE_STATES := ["inicio", "mira", "bot", "resultado", "fim_buraco"]
## The free camera: speed (m/s per m of distance, plus a base), turn (rad/s),
## and the distance range (m) from the point it looks at.
const FREE_SPEED := 0.9
const FREE_TURN := 1.6
const FREE_NEAR := 14.0
const FREE_FAR := 170.0

## One player of the round.
class Golfer:
	var name := ""
	var seat := 0
	var own := false      ## the person at this computer
	var person := false   ## another person, on LAN
	var bot := false
	var look: Dictionary = {}
	var node: Node3D
	var motion: RefCounted
	var club_mesh: Node3D
	var tag: Label3D
	var attr: RefCounted
	var ball: BALL
	var ball_mesh: MeshInstance3D
	var strokes := 0
	var scores: Array = []
	var holed := false
	var safe := Vector3.ZERO      ## where the ball goes back after a penalty
	var swing_target := Vector3.INF ## visual club head target for the current stroke
	var club_address := Vector3.ZERO ## the club's direction (hands → head) at address
	var club := 0
	var anim := "golfe_postura"
	var anim_t := 0.0
	## Golfe Caos: Terremoto energy (0..1) and whether it is armed for the
	## next shot; swings on this hole (the bomb's fuse); where the ball was
	## before another knocked it (Vector3.INF: not knocked) and how far down
	## a chain of knocks it is.
	var energy := 0.0
	var armed := false
	var fuse := 0
	var push_from := Vector3.INF
	var push_depth := 0
	## Phase 3: this bot goes for the rooftop cup on its next shot.
	var try_roof := false
	## The last swing was perfect (energy), and its Terremoto went off.
	var last_perfect := false
	var quaked := false
	## Corrida (everyone at once): this golfer's own swing — its step
	## ("espera" ball resting before the next shot, "mira", "forca",
	## "precisao", "tacada", "voo", "empurrada" knocked away), the time left
	## in it, its aim, meter mark and power, spin, the shot waiting for the
	## contact, a bot's plan, its place in the cup this hole (0: not in) and
	## the points of each hole.
	var race_phase := ""
	var race_t := 0.0
	var race_aim := Vector3.FORWARD
	var race_mark := 0.0
	var race_power := 0.0
	var race_spin := Vector2.ZERO
	var race_pending: Dictionary = {}
	var race_contact := 0.0
	var race_plan: Dictionary = {}
	var race_place := 0
	var race_held := 0.0
	var points: Array = []

	func total_points() -> int:
		var sum := 0
		for p in points:
			sum += int(p)
		return sum
	## The bomb goes off once a hole.
	var bombed := false
	## Phase 2: the item kept from a box ("" none), whether it is armed for
	## the next shot, and the item of the shot in play (for its look).
	var item := ""
	var item_armed := false
	var shot_item := ""
	var trail: CPUParticles3D

	func total() -> int:
		var sum := 0
		for s in scores:
			sum += int(s)
		return sum + (strokes if not holed else 0)

var golfers: Array[Golfer] = []
## Golfe Caos (design/gdd/golfe-caos.md): on, the hole's card (chaos_card), the golfers
## whose balls were knocked and still move, whether this shot's Terremoto
## went off, the last swing's "perfect", the camera's shake left (s).
var chaos := false
## Corrida: everyone plays at once (design/gdd/golfe-caos.md, fase 3); the
## time left once the first ball is in (INF: nobody yet), how many are in,
## the bots waiting for a plan and the one being planned.
var race := false
var _race_left := INF
var _race_arrived := 0
var _race_queue: Array[Golfer] = []
var _plan_for: Golfer = null
var chaos_card := ""
var _knocked: Array[Golfer] = []
var _quaked := false
var _last_perfect := false
var _shake := 0.0
## Phase 2: the item boxes of the hole [{p: Vector2, taken, node}] and the
## balls riding a capybara [{g, k: its mover, until: course clock, from}].
var _boxes: Array = []
var _rides: Array = []
## Phase 3: the rooftop cup of this hole (Vector3.INF: none).
var _roof_cup := Vector3.INF
var hole_index := 0
## Holes in this round (the first ones of the course).
var round_holes := 3
var hole_data: Dictionary = {}
var hole_node: Node3D
## The ground the ball plays on (with the things passing at this moment),
## and the same ground without them, for the bots' plans and the aim line.
var ground: Callable
var ground_still: Callable
var wind := Vector3.ZERO
var current := -1
## mira | forca | precisao | tacada | voo | resultado | bot | inicio | fim_buraco | fim
var state := "inicio"
var state_time := 0.0
var aim := Vector3.FORWARD
var mark := 0.0
## How long the aim key has been held (s), for its speed.
var _aim_held := 0.0
## The aim marker while the aim turns: redrawn at most every MARKER_EVERY s
## (a whole simulated flight each time), and once more when the turn stops.
const MARKER_EVERY := 0.06
var _marker_age := MARKER_EVERY
var _marker_stale := false
var power_mark := 0.0
var accuracy_mark: Variant = null
var spin := Vector2.ZERO
## The free camera is on (Space): where it looks, its heading and distance.
var viewing := false
var _free_focus := Vector3.ZERO
var _free_yaw := 0.0
var _free_distance := 55.0
var presenting := false
## QA: the computer also plays the player's shots (tools/verificar_golfe.gd).
var autoplay := false
## LAN (lan_golfe.gd sets these before adding the scene): the room, this
## computer's seat and the host's round {holes, lineup, people}.
var lan: Node = null
var local_seat := 0
var preset_settings: Dictionary = {}
## A guest's last state from the host (to notice changes).
var _guest_hole := -1
var _guest_state := ""
var camera: Camera3D
var pause_menu: Control
var _rng := RandomNumberGenerator.new()
var _bot_plan: Dictionary = {}
## The bot's plan is worked out on a worker thread (it simulates hundreds of
## shots): its task, and its answer once done.
var _plan_task := -1
var _plan_out: Dictionary = {}
var _pending_launch: Dictionary = {}
var _contact_left := -1.0
## The predicted path of a full swing: a line from the ball to where it lands.
var _landing_marker: MeshInstance3D
var _landing_point := Vector3.ZERO
var _aim_path := PackedVector3Array()
var _slope_grid: MeshInstance3D
var _camera_target := Vector3.ZERO
# HUD
var _hud: Control
var _hole_label: Label
var _score_label: Label
var _club_label: Label
var _wind_label: Label
var _wind_arrow: Control
var _info_label: Label
var _lie_label: Label
var _message: Label
var _message_left := 0.0
var _meter: Meter
## Command card of the bottom-left corner and its F1 sheet (painel_comandos.gd).
var painel: PainelComandos
var _scorecard: PanelContainer
var _strip: PanelContainer
var _result: PanelContainer
var _map: Control
var _chaos_label: Label
var _top_panel: Control
## The Caos card on screen, the hole it was dealt for (-1: none yet) and
## its animation.
var _card_view: Control
var _card_hole := -1
var _card_tween: Tween
var _race_label: Label
var _energy_label: Label


func _ready() -> void:
	_rng.randomize()
	var settings: Dictionary = GameConfig.get_meta("golfe_settings", {}) if Engine.get_main_loop().root.has_node("GameConfig") else {}
	var chosen: Dictionary = preset_settings if not preset_settings.is_empty() else normalize(settings)
	COURSE.use(int(chosen.get("course", 0)))
	COURSE.clock = 0.0
	round_holes = mini(int(chosen.get("holes", 3)), COURSE.count())
	# Golfe Caos (on LAN too: the host draws, the snapshot carries it).
	chaos = bool(chosen.get("chaos", false))
	race = bool(chosen.get("race", false))
	# The rooftop hole of the city holes, a Caos thing (phase 3).
	COURSE.roof = chaos
	_build_world()
	if not preset_settings.is_empty():
		_build_golfers_lan(preset_settings)
	else:
		_build_golfers(chosen.rivals)
	_dress_golfers()
	camera = Camera3D.new()
	camera.fov = 52.0
	camera.far = 2000.0
	add_child(camera)
	camera.make_current()
	_build_hud()
	_build_pause_menu()
	_start_hole(0)
	# On LAN the room starts the presentation once everyone has loaded.
	if DisplayServer.get_name() != "headless" and lan == null:
		_present_match.call_deferred()

func is_guest() -> bool:
	return lan != null and not lan.call("is_host")

func is_lan_host() -> bool:
	return lan != null and lan.call("is_host")

## The golfer at this computer.
func own_golfer() -> Golfer:
	for g in golfers:
		if g.own:
			return g
	return golfers[0]


## Settings from the menu, made valid: {rivals: 1..3 names, holes: 3 | 9}.
## An old {rival: name} is read as one rival.
static func normalize(settings: Dictionary) -> Dictionary:
	var rivals: Array = settings.get("rivals", [settings.get("rival", RANDOM)])
	var clean: Array = []
	for name in rivals.slice(0, 3):
		clean.append(String(name) if FRIENDS.is_friend(String(name)) else RANDOM)
	if clean.is_empty():
		clean.append(RANDOM)
	var holes := int(settings.get("holes", 3))
	var course := clampi(int(settings.get("course", 0)), 0, COURSE.course_count() - 1)
	return {"rivals": clean, "holes": holes if holes in ROUNDS else 3, "course": course, "chaos": bool(settings.get("chaos", false)),
		"race": bool(settings.get("race", false))}

## Places of [param totals] (strokes; fewer is better): 1 for the best, ties
## share a place.
static func places(totals: Array) -> Array:
	var result: Array = []
	for t in totals:
		var place := 1
		for other in totals:
			if int(other) < int(t):
				place += 1
		result.append(place)
	return result


# ------------------------------------------------------------------- world ---
func _build_world() -> void:
	var theme := COURSE.theme()
	var sky_top := Color("#528bc5")
	var horizon := Color("#ccdce7")
	var fill := Color("#d7e4f0")
	var sunlight := Color("#fff0d5")
	var sun_angle := Vector3(-40, 32, 0)
	match theme:
		"orla":
			sky_top = Color("#559bd9")
			horizon = Color("#e1e8e7")
			fill = Color("#d8e9f4")
			sunlight = Color("#fff0d8")
			sun_angle = Vector3(-39, 129, 0)
		"centro":
			sky_top = Color("#698fba")
			horizon = Color("#d6e0e8")
			fill = Color("#dbe5ef")
			sunlight = Color("#fff3e6")
			sun_angle = Vector3(-53, -37, 0)

	var env := WorldEnvironment.new()
	var environment := Environment.new()
	var sky := Sky.new()
	var sky_material := ProceduralSkyMaterial.new()
	sky_material.sky_top_color = sky_top
	sky_material.sky_horizon_color = horizon
	sky_material.ground_horizon_color = horizon
	sky_material.ground_bottom_color = Color("#77806e")
	sky.sky_material = sky_material
	environment.background_mode = Environment.BG_SKY
	environment.sky = sky
	# A neutral fill keeps the shadow side of the golfer and ball readable.
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.ambient_light_color = fill
	environment.ambient_light_energy = 0.48 if theme != "centro" else 0.57
	environment.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	environment.tonemap_mode = Environment.TONE_MAPPER_AGX
	environment.tonemap_exposure = 1.10
	environment.adjustment_enabled = true
	environment.adjustment_saturation = 1.03
	environment.adjustment_contrast = 1.02
	environment.fog_enabled = true
	environment.fog_mode = Environment.FOG_MODE_DEPTH
	environment.fog_light_color = horizon
	environment.fog_density = 0.35
	environment.fog_depth_begin = 420.0
	environment.fog_depth_end = 1900.0
	environment.fog_sky_affect = 0.0
	environment.ssao_enabled = true
	environment.ssao_radius = 1.15
	environment.ssao_intensity = 0.72
	environment.ssao_light_affect = 0.25
	environment.ssr_enabled = true
	environment.ssr_max_steps = 48
	environment.glow_enabled = true
	environment.glow_intensity = 0.18
	environment.glow_bloom = 0.015
	env.environment = environment
	add_child(env)

	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = sun_angle
	sun.light_energy = 1.36
	sun.light_color = sunlight
	sun.shadow_enabled = true
	sun.shadow_opacity = 0.82
	sun.light_angular_distance = 0.8
	sun.directional_shadow_max_distance = 180.0
	# Reserve a cascade for the player, ball and nearby contours.
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS
	sun.directional_shadow_split_1 = 0.065
	sun.directional_shadow_split_2 = 0.21
	sun.directional_shadow_split_3 = 0.48
	sun.directional_shadow_blend_splits = true
	sun.shadow_blur = 1.2
	# Smoother edges than the default for this scene (put back on leaving).
	var viewport := Engine.get_main_loop().root as Viewport
	if viewport != null and viewport.msaa_3d == Viewport.MSAA_DISABLED:
		viewport.msaa_3d = Viewport.MSAA_2X
		tree_exiting.connect(func(): viewport.msaa_3d = Viewport.MSAA_DISABLED)
	add_child(sun)
	_landing_marker = MeshInstance3D.new()
	var glow := StandardMaterial3D.new()
	glow.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	glow.vertex_color_use_as_albedo = true
	glow.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	glow.cull_mode = BaseMaterial3D.CULL_DISABLED
	glow.no_depth_test = true
	_landing_marker.material_override = glow
	add_child(_landing_marker)
	_slope_grid = MeshInstance3D.new()
	var lines := StandardMaterial3D.new()
	lines.albedo_color = Color(1, 1, 1, 0.75)
	lines.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	lines.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	lines.vertex_color_use_as_albedo = true
	_slope_grid.material_override = lines
	add_child(_slope_grid)

func _build_golfers(rivals: Array) -> void:
	var you := Golfer.new()
	you.own = true
	you.name = VERSUS.player_name()
	you.look = LOOK.local_look().duplicate(true)
	var card: Dictionary = you.look.get("ficha", {})
	you.attr = ATTR.live(ATTR.of_look(you.look), card)
	golfers.append(you)
	# "Aleatório" draws a friend not already playing.
	var free: Array = FRIENDS.STYLES.keys().filter(func(n): return not rivals.has(n))
	for k in rivals.size():
		var rival := String(rivals[k])
		if not FRIENDS.is_friend(rival) or golfers.any(func(o): return o.name == rival):
			rival = String(free.pop_at(_rng.randi() % free.size())) if not free.is_empty() else "Samuel"
		var bot := Golfer.new()
		bot.bot = true
		bot.name = rival
		var color: Color = COLORS[k + 1]
		bot.look = CATALOG.bot_look(rival, color) if CATALOG.BOTS.has(rival) else LOOK.bot_look(k + 1, color)
		bot.attr = ATTR.live(FRIENDS.stats(rival), FRIENDS.card(rival))
		golfers.append(bot)

## The LAN round: a golfer per seat, people with their own look and card,
## the other seats the host's friend bots. [param config]: {lineup: name per
## seat, people: {seat: {name, look}}}.
func _build_golfers_lan(config: Dictionary) -> void:
	var lineup: Array = config.get("lineup", [])
	var people: Dictionary = config.get("people", {})
	for seat in lineup.size():
		var g := Golfer.new()
		var person: Dictionary = people.get(seat, people.get(str(seat), {}))
		if not person.is_empty():
			g.own = seat == local_seat
			g.person = not g.own
			g.name = String(person.get("name", "Jogador"))
			g.look = LOOK.clean(person.get("look", {}))
			g.attr = ATTR.live(ATTR.of_look(g.look), g.look.get("ficha", {}))
		else:
			var rival := String(lineup[seat])
			g.bot = true
			g.name = rival
			var color: Color = COLORS[seat % COLORS.size()]
			g.look = CATALOG.bot_look(rival, color) if CATALOG.BOTS.has(rival) else LOOK.bot_look(seat, color)
			g.attr = ATTR.live(FRIENDS.stats(rival), FRIENDS.card(rival))
		golfers.append(g)

## Bodies, clubs, name tags and balls for every golfer.
func _dress_golfers() -> void:
	for i in golfers.size():
		var g := golfers[i]
		g.seat = i
		g.attr.triggered.connect(_on_attribute_trigger.bind(g))
		g.node = Node3D.new()
		g.node.name = "Golfista%d" % i
		add_child(g.node)
		var avatar := LOOK.attach(g.node, g.look)
		if avatar != null:
			g.motion = avatar.get_meta("motion")
		g.club_mesh = _club_model()
		add_child(g.club_mesh)
		g.tag = Label3D.new()
		g.tag.text = "VOCÊ" if g.own else g.name
		VISUAL.world_label(g.tag, (COLORS[i % COLORS.size()] as Color).lightened(0.35))
		g.tag.font_size = 64
		g.tag.outline_size = 12
		g.tag.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		g.tag.no_depth_test = true
		g.tag.position = Vector3.UP * 2.0
		g.node.add_child(g.tag)
		g.ball = BALL.new()
		g.ball_mesh = MeshInstance3D.new()
		var sphere := SphereMesh.new()
		sphere.radius = BALL_SHOWN
		sphere.height = BALL_SHOWN * 2.0
		g.ball_mesh.mesh = sphere
		var white := StandardMaterial3D.new()
		white.albedo_color = Color("#fbfbf6") if g.own else Color("#fff0a8")
		white.roughness = 0.35
		g.ball_mesh.material_override = white
		add_child(g.ball_mesh)

## The club: a shaft and a head, posed from the hands every frame.
func _club_model() -> Node3D:
	var club := Node3D.new()
	var shaft := MeshInstance3D.new()
	var tube := CylinderMesh.new()
	tube.top_radius = 0.012
	tube.bottom_radius = 0.012
	tube.height = CLUB_LENGTH
	shaft.mesh = tube
	shaft.rotation_degrees.x = 90.0
	shaft.position.z = -CLUB_LENGTH * 0.5
	var metal := StandardMaterial3D.new()
	metal.albedo_color = Color("#c9ccd3")
	metal.metallic = 0.8
	metal.roughness = 0.3
	shaft.material_override = metal
	club.add_child(shaft)
	var head := MeshInstance3D.new()
	var box := BoxMesh.new()
	# Toe to heel across the shaft, flat along the ground at address.
	box.size = Vector3(0.11, 0.05, 0.07)
	head.mesh = box
	head.position = Vector3(0, 0, -CLUB_LENGTH)
	var dark := StandardMaterial3D.new()
	dark.albedo_color = Color("#2a2d36")
	dark.metallic = 0.6
	head.material_override = dark
	club.add_child(head)
	return club


# ------------------------------------------------------------------- holes ---
func _start_hole(index: int) -> void:
	hole_index = index
	hole_data = COURSE.hole(index)
	if hole_node != null:
		hole_node.queue_free()
	hole_node = COURSE.build(self, index)
	_roof_cup = COURSE.roof_cup(hole_data)
	var data := hole_data
	if chaos and not is_guest():
		chaos_card = CHAOS.draw(_rng, chaos_card, hole_data)
	_rides.clear()
	_race_left = INF
	_race_arrived = 0
	_race_queue.clear()
	var tide := chaos and chaos_card == "mare"
	ground = func(x: float, z: float) -> Dictionary: return _tide(COURSE.query(data, x, z), tide)
	ground_still = func(x: float, z: float) -> Dictionary: return _tide(COURSE.query(data, x, z, true), tide)
	viewing = false
	wind = RULES.wind(_rng) * (CHAOS.wind_scale(chaos_card) if chaos else 1.0) if not is_guest() else wind
	if chaos:
		_apply_card_look(false)
		_build_boxes()
	var tee := COURSE.tee(hole_data)
	var pin := COURSE.pin(hole_data)
	for i in golfers.size():
		var g := golfers[i]
		g.strokes = 0
		g.holed = false
		var offset := Vector3(1.3 * (i - (golfers.size() - 1) * 0.5), 0, 0)
		var spot := Vector3(tee.x + offset.x, 0, tee.z)
		spot.y = float(ground.call(spot.x, spot.z).h)
		g.ball.pos = spot
		g.ball.vel = Vector3.ZERO
		g.ball.state = "parada"
		g.ball.lie = "tee"
		g.item_armed = false
		g.shot_item = ""
		g.race_phase = ""
		g.race_place = 0
		g.race_plan = {}
		g.race_pending = {}
		g.quaked = false
		g.ball.mods = _shot_mods(g) if chaos else {}
		g.ball.sticky = false
		g.safe = spot
		g.swing_target = Vector3.INF
		g.fuse = 0
		g.bombed = false
		g.armed = false
		g.push_from = Vector3.INF
		g.club = RULES.best_club(_distance(g), "tee")
	for g in golfers:
		g.attr.set_decisive(index == round_holes - 1)
	var title := "BURACO %d · %s · PAR %d · %d m" % [index + 1, String(hole_data.name).to_upper(), int(hole_data.par),
		roundi(Vector2(tee.x - pin.x, tee.z - pin.z).length())]
	_show_message(title, 2.6, VISUAL.CREAM)
	# The card itself is dealt once the presentation is over (_deal_card()).
	_card_hole = -1
	if _card_view != null:
		if _card_tween != null:
			_card_tween.kill()
		_card_view.visible = false
	state = "inicio"
	state_time = 0.0
	current = -1
	if _map != null:
		_map.set("tide", tide)
		_map.call("set_hole", hole_data)
		_map.set("boxes", _box_spots())
		_map.set("roof_cup", _roof_cup)
	if camera != null:
		camera.position = Vector3.ZERO
		_camera_target = Vector3.ZERO
		_overview_camera(1.0)
	_update_hud()

func _distance(g: Golfer) -> float:
	var pin := COURSE.pin(hole_data)
	return Vector2(g.ball.pos.x - pin.x, g.ball.pos.z - pin.z).length()

func _next_turn() -> void:
	var list := []
	for g in golfers:
		list.append({"holed": g.holed, "strokes": g.strokes, "distance": _distance(g)})
	current = RULES.next_turn(list)
	if current < 0:
		_end_hole()
		return
	var g := golfers[current]
	if chaos:
		for other in golfers:
			other.shot_item = ""
			other.ball.mods = _shot_mods(other)
	if chaos and chaos_card == "furacao":
		wind = RULES.wind(_rng) * CHAOS.wind_scale(chaos_card)
	g.club = RULES.best_club(_distance(g), g.ball.lie)
	# The aim starts along the hole where the ball is (the way the fairway
	# runs there), never straight at the cup: the player lines it up.
	aim = start_aim(hole_data, g.ball.pos)
	_aim_held = 0.0
	spin = Vector2.ZERO
	mark = 0.0
	power_mark = 0.0
	accuracy_mark = null
	if g.own:
		viewing = false
	_place_golfers()
	if g.bot or (autoplay and g.own):
		state = "bot"
		if chaos:
			_bot_item(g)
		# In the water: near the cup it splashes out, farther it goes back +1.
		var splash := _bot_water(g)
		if splash.is_empty():
			_start_plan(g)
		else:
			_finish_plan_task()
			_bot_plan = splash
			aim = splash.aim
			g.club = int(splash.club)
			_place_golfers()
	else:
		state = "mira"
	state_time = 0.0
	# Only this screen's player aiming sees the marker: no flight to work out
	# for the others (on a bot's turn it would also run beside its plan).
	if g.own and not autoplay:
		_update_landing_marker()
	else:
		_landing_marker.visible = false
		_landing_point = g.ball.pos
	_update_slope_grid()
	_update_hud()

## The player at the ball stands beside it; the others wait near theirs.
func _place_golfers() -> void:
	for i in golfers.size():
		var g := golfers[i]
		var playing := i == current
		var direction := aim if playing else (COURSE.pin(hole_data) - g.ball.pos).normalized()
		direction.y = 0.0
		direction = direction.normalized()
		var front := direction.cross(Vector3.UP)
		var spot := g.ball.pos - front * 0.62
		if not playing:
			spot = _waiting_spot(i, g)
		spot.y = float(ground.call(spot.x, spot.z).h)
		g.node.position = spot
		g.node.rotation.y = atan2(front.x, front.z)
		g.node.visible = not g.holed
		g.anim = "golfe_postura"
		g.anim_t = 0.0
	_enforce_golfer_separation()

func _enforce_golfer_separation() -> void:
	var sep_entries: Array = []
	var nodes: Array = []
	for i in golfers.size():
		var gf := golfers[i]
		if not gf.node.visible:
			continue
		sep_entries.append({
			"pos": gf.node.position,
			"radius": 0.55,
			"height": 1.65,
			"weight": 0.05 if i == current else 1.0,
		})
		nodes.append(gf.node)
	if ATHLETE_PHYSICS.separate_3d(sep_entries, 3):
		var idx := 0
		for i in golfers.size():
			if not golfers[i].node.visible:
				continue
			var p: Vector3 = sep_entries[idx].pos
			p.y = float(ground.call(p.x, p.z).h)
			golfers[i].node.position = p
			idx += 1
	var pin := COURSE.pin(hole_data)
	var pin_obs := [COLLIDER.box(Transform3D(Basis.IDENTITY, pin + Vector3.UP * 1.1), Vector3(0.05, 1.1, 0.05), "bandeira")]
	for gf in golfers:
		var guard := BODY_GUARD.of(gf.node)
		if guard != null:
			guard.set_obstacles("bandeira", pin_obs)
	ATHLETE_PHYSICS.sync_peer_guards(nodes, 3.0)

## Where a golfer waits: behind the one playing and to the left of the line
## (off the shot and out of the camera's way) when close by; otherwise
## beside their own ball.
func _waiting_spot(i: int, g: Golfer) -> Vector3:
	var player := golfers[current] if current >= 0 else golfers[0]
	if current >= 0 and g.ball.pos.distance_to(player.ball.pos) < 14.0:
		var right := aim.cross(Vector3.UP).normalized()
		var rank := 0
		for k in i:
			if k != current:
				rank += 1
		return player.ball.pos - aim * (5.5 + rank * 1.2) - right * (3.0 + rank * 1.5)
	var direction := Vector3(COURSE.pin(hole_data).x - g.ball.pos.x, 0, COURSE.pin(hole_data).z - g.ball.pos.z).normalized()
	var front := direction.cross(Vector3.UP)
	return g.ball.pos - front * 1.8 - direction * 1.4

func _end_hole() -> void:
	var par := int(hole_data.par)
	for g in golfers:
		g.scores.append(g.strokes)
		if race:
			g.points.append(RACE.points_for(g.race_place) if g.race_place > 0 else 0)
		if g.strokes <= par:
			g.attr.scored()
		else:
			g.attr.team_lost_point()
	state = "fim_buraco"
	state_time = 0.0
	_show_scorecard(true)

func _finish() -> void:
	state = "fim"
	var you := own_golfer()
	var reward := {}
	if race:
		# The most points; fewer strokes break a tie.
		var place: Array = RACE.places(golfers.map(func(o): return o.total_points()), golfers.map(func(o): return o.total()))
		var mine := golfers.find(you)
		var won_race := int(place[mine]) == 1 and place.count(1) == 1
		var best := 0
		for g in golfers:
			if g != you:
				best = maxi(best, g.total_points())
		if Engine.get_main_loop().root.has_node("GameConfig"):
			# Olympiad (design/olimpiada.md): points first, fewer strokes break a tie.
			reward = PROGRESS.finish_match(won_race, {"sport": "golfe", "mine": you.total_points(), "theirs": best, "unit": "pontos",
				"totals": _olympiad_totals(func(g): return g.total_points() * 1000 - g.total()), "lower_better": false})
		_show_result(won_race, reward)
		return
	var best_rival := 999
	for g in golfers:
		if g != you:
			best_rival = mini(best_rival, g.total())
	var won := you.total() < best_rival
	if Engine.get_main_loop().root.has_node("GameConfig"):
		reward = PROGRESS.finish_match(won, {"sport": "golfe", "mine": you.total(), "theirs": best_rival, "unit": "tacadas",
			"totals": _olympiad_totals(func(g): return g.total()), "lower_better": true})
	_show_result(won, reward)

## Each golfer's [param value] by olympiad id (olimpiada.gd): locally the
## local golfer is "Você" and the friend bots their name; in a LAN olympiad
## the room knows the id of every seat (lan_golfe.gd olimp_id_of), so a bot
## playing for someone who dropped still scores for them.
func _olympiad_totals(value: Callable) -> Dictionary:
	var you := own_golfer()
	var totals := {}
	for i in golfers.size():
		var g := golfers[i]
		var id := String(lan.call("olimp_id_of", i)) if lan != null and lan.has_method("olimp_id_of") else ""
		if id.is_empty():
			id = "Você" if g == you else String(g.name)
		totals[id] = value.call(g)
	return totals


# -------------------------------------------------------------------- loop ---
func _physics_process(dt: float) -> void:
	_animate(dt)
	if presenting or (lan == null and pause_menu != null and pause_menu.call("is_open")):
		return
	COURSE.clock += dt
	if chaos and _card_hole != hole_index and CHAOS.LABELS.has(chaos_card) and state not in ["fim_buraco", "fim"]:
		_deal_card()
	if viewing and state not in FREE_STATES:
		viewing = false
	if is_guest():
		_guest_frame(dt)
		return
	var sim_dt := dt
	if lan == null and not autoplay and not viewing and state in ["inicio", "bot", "voo", "resultado"]:
		if _fast_forward_held():
			sim_dt = dt * 3.0
	state_time += sim_dt
	_message_left -= dt
	_message.visible = _message_left > 0.0
	for g in golfers:
		g.attr.tick(dt)
	if not _rides.is_empty():
		_ride()
	match state:
		"inicio":
			_overview_camera(sim_dt)
			if state_time > 2.8:
				if race:
					_race_begin()
				else:
					_next_turn()
		"corrida":
			_race_frame(dt)
		"mira":
			if not viewing:
				_aim_input(dt)
			_aim_camera(dt)
		"forca":
			_read_spin()
			mark = minf(1.0, mark + dt * _meter_speed())
			if mark >= 1.0:
				_set_power(1.0)
			_aim_camera(dt)
		"precisao":
			_read_spin()
			mark -= dt * _meter_speed() * 1.3
			var limit := float(RULES.tuning().get("medidor", {}).get("erro_max", 0.13))
			if mark < -limit - 0.02:
				_swing_now(null)
			_aim_camera(dt)
		"bot":
			_aim_camera(dt)
			_poll_plan()
			if state_time > 1.1 and not _bot_plan.is_empty():
				_bot_swing()
		"tacada":
			_aim_camera(dt)
			_contact_left -= dt
			if _contact_left <= 0.0 and not _pending_launch.is_empty():
				_launch()
		"voo":
			_fly(sim_dt)
		"resultado":
			_flight_camera(sim_dt)
			if state_time > RESULT_TIME and _rides.is_empty():
				_next_turn()
		"fim_buraco":
			_overview_camera(dt)
			if state_time > HOLE_END_TIME:
				_show_scorecard(false)
				if hole_index + 1 < round_holes:
					_start_hole(hole_index + 1)
				else:
					_finish()
	_apply_shake(dt)
	_update_hud()

func _apply_shake(dt: float) -> void:
	if camera == null:
		return
	if _shake > 0.0 and not GameConfig.reduce_motion:
		_shake = maxf(0.0, _shake - dt)
		camera.h_offset = _rng.randf_range(-1.0, 1.0) * _shake * 0.9
		camera.v_offset = _rng.randf_range(-1.0, 1.0) * _shake * 0.9
	else:
		_shake = 0.0
		camera.h_offset = 0.0
		camera.v_offset = 0.0

## A LAN guest's frame: the state comes from the host (apply_snapshot());
## here only the camera, the message and the HUD follow it.
func _guest_frame(dt: float) -> void:
	state_time += dt
	# This guest's own meter runs here, ahead of the network (apply_snapshot
	# leaves it alone while the swing is on).
	if current >= 0 and golfers[current].own:
		if _phase() == "forca":
			mark = minf(1.0, mark + dt * _meter_speed())
		elif _phase() == "precisao":
			mark = maxf(-1.0, mark - dt * _meter_speed() * 1.3)
		if race and state == "corrida":
			# The race keeps the meter per golfer: this one runs here.
			golfers[current].race_mark = mark
	_message_left -= dt
	_message.visible = _message_left > 0.0
	if race and state == "corrida":
		if _race_left < INF:
			_race_left = maxf(0.0, _race_left - dt)
		_race_camera(dt)
		_update_hud()
		return
	match state:
		"inicio", "fim_buraco", "fim":
			_overview_camera(dt)
		"voo", "resultado":
			_flight_camera(dt)
		_:
			_aim_camera(dt)
	_apply_shake(dt)
	_update_hud()

## The host's state arrived (estado_lan_golfe.gd already set the fields):
## rebuild what changed with it on this screen.
func guest_changed(previous_state: String, previous_current: int, previous_hole: int, previous_aim: Vector3, previous_club: int, previous_phase: String) -> void:
	if state != previous_state:
		state_time = 0.0
		if state == "fim_buraco":
			_show_scorecard(true)
		elif previous_state == "fim_buraco":
			_show_scorecard(false)
		if state == "fim":
			_show_scorecard(false)
			_finish()
	if current != previous_current or hole_index != previous_hole:
		viewing = false
		_update_slope_grid()
	var mine := current >= 0 and golfers[current].own and _phase() in ["mira", "forca", "precisao"]
	if mine and (_phase() != previous_phase or current != previous_current or hole_index != previous_hole or aim.distance_to(previous_aim) > 0.0005 or golfers[current].club != previous_club):
		_update_landing_marker()
	elif not mine:
		_landing_marker.visible = false
	if state in ["voo", "resultado"]:
		_slope_grid.visible = false

## On the host: the person in [param seat] left the room; a bot plays on.
func drop_person(seat: int) -> void:
	if seat < 0 or seat >= golfers.size() or not golfers[seat].person:
		return
	var g := golfers[seat]
	g.person = false
	g.bot = true
	if current == seat and state in ["mira", "forca", "precisao"]:
		_start_plan(g)
		state = "bot"
		state_time = 0.0

## A sound or message the host sent (lan_golfe.gd).
func network_event(kind: String, args: Array) -> void:
	match kind:
		"message":
			_show_message(String(args[0]), float(args[1]), args[2] if args[2] is Color else VISUAL.CREAM)
		"terreno":
			if args.size() == 3 and args[0] is Vector3 and (args[0] as Vector3).is_finite() and GROUND_FEEL.has(String(args[1])):
				_ground_fx(args[0], String(args[1]), clampf(float(args[2]), 0.0, 1.0))
		"terremoto":
			if args.size() == 1 and args[0] is Vector3 and (args[0] as Vector3).is_finite():
				_quake_fx(args[0])
				_shake = 0.7
		"sound":
			var streams := {"hit": SOUND_HIT, "putt": SOUND_PUTT, "bounce": SOUND_BOUNCE, "cheer": SOUND_CHEER, "boom": SOUND_BOOM}
			if streams.has(args[0]):
				_sound(streams[args[0]], float(args[1]), float(args[2]))

func _meter_speed() -> float:
	return float(RULES.tuning().get("medidor", {}).get("velocidade", 0.85))

func _fast_forward_held() -> bool:
	if Input.is_key_pressed(KEY_SPACE) or Input.is_key_pressed(KEY_SHIFT):
		return true
	if Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT):
		return true
	for pad in Input.get_connected_joypads():
		if Input.is_joy_button_pressed(pad, JOY_BUTTON_A) or Input.is_joy_button_pressed(pad, JOY_BUTTON_RIGHT_SHOULDER):
			return true
	return false

func _is_cancel_swing(event: InputEvent) -> bool:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_RIGHT:
		return true
	if event is InputEventJoypadButton and event.pressed and event.button_index == JOY_BUTTON_B:
		return true
	return KEYS.is_pause(event)

func _unhandled_input(event: InputEvent) -> void:
	if not presenting and not viewing and current >= 0 and golfers[current].own and not autoplay:
		if _phase() in ["forca", "precisao"] and _is_cancel_swing(event):
			local_press("cancelar")
			get_viewport().set_input_as_handled()
			return
	if KEYS.is_pause(event) and state != "fim" and not presenting:
		pause_menu.call("set_open", true)
		get_viewport().set_input_as_handled()
		return
	if presenting:
		return
	# The free camera is anyone's, on any turn (this screen only).
	if KEYS.pressed("golfe", "ver_campo", event):
		local_press("ver_campo")
		get_viewport().set_input_as_handled()
		return
	if viewing:
		# While it flies, the keys and the mouse are the camera's.
		if _free_camera_input(event):
			get_viewport().set_input_as_handled()
		return
	if current < 0 or not golfers[current].own or autoplay:
		return
	for command in ["tacada", "taco_proximo", "taco_anterior", "especial", "item", "dropar"]:
		if KEYS.pressed("golfe", command, event):
			local_press(command)
			get_viewport().set_input_as_handled()
			return

## A press by the person at this computer: played here, or sent to the
## host (the field view is only this screen's).
func local_press(command: String) -> void:
	if command == "ver_campo":
		set_free_camera(not viewing)
		return
	if is_guest():
		# The mark as this screen shows it: the host takes it if close to its own.
		lan.call("send_press", command, mark)
	elif race:
		_press_race(own_golfer(), command)
	else:
		_press(command)

## A press from a LAN guest in [param seat] (lan_golfe.gd), on the host;
## [param seen_mark]: the meter as the guest saw it when pressing.
func remote_press(seat: int, command: String, seen_mark := NAN) -> void:
	if race:
		if seat >= 0 and seat < golfers.size() and golfers[seat].person:
			_press_race(golfers[seat], command, seen_mark)
	elif current == seat and golfers[seat].person:
		_press(command, seen_mark)

## How far a guest's meter may be from the host's and still count (its
## screen runs ahead of the network delay).
const MARK_TOLERANCE := 0.25

## What a press does to the golfer at the ball ([param seen_mark]: a LAN
## guest's meter, used when close to this one).
func _press(command: String, seen_mark := NAN) -> void:
	if current < 0:
		return
	var g := golfers[current]
	var at := mark
	if is_finite(seen_mark) and absf(seen_mark - mark) <= MARK_TOLERANCE:
		at = clampf(seen_mark, -1.0, 1.0)
	match command:
		"tacada":
			match state:
				"mira":
					viewing = false
					state = "forca"
					mark = 0.0
					state_time = 0.0
				"forca":
					_set_power(at)
				"precisao":
					_swing_now(at)
		"cancelar":
			if state in ["forca", "precisao"]:
				state = "mira"
				mark = 0.0
				state_time = 0.0
				_update_landing_marker()
		"taco_proximo", "taco_anterior":
			if state == "mira":
				g.club = RULES.cycle(g.club, 1 if command == "taco_proximo" else -1, g.ball.lie)
				_update_landing_marker()
		"dropar":
			if state == "mira" and String(g.ball.lie) == "agua":
				_drop(g)
				aim = start_aim(hole_data, g.ball.pos)
				_place_golfers()
				_update_landing_marker()
		"item":
			if chaos and state == "mira" and g.item != "":
				g.item_armed = not g.item_armed
				g.ball.mods = _shot_mods(g)
				_update_landing_marker()
				_show_message("%s %s" % [CHAOS.ITEM_NAMES[g.item], "PRONTO" if g.item_armed else "GUARDADO"], 1.0, VISUAL.MINT if g.item_armed else VISUAL.MUTED)
		"especial":
			if chaos and state == "mira":
				if g.energy >= 1.0:
					g.armed = not g.armed
					_update_landing_marker()
					_show_message("TERREMOTO ARMADO" if g.armed else "TERREMOTO GUARDADO", 1.0, VISUAL.CORAL if g.armed else VISUAL.MUTED)
				else:
					_show_message("ESPECIAL %d%%" % roundi(g.energy * 100.0), 0.8, VISUAL.LAVENDER)

## The stick / keys of the golfer at the ball: this computer's, a LAN
## guest's (sent to the host) or nothing (bots).
func _held() -> Vector2:
	if current < 0:
		return Vector2.ZERO
	var g := golfers[current]
	if g.own and not autoplay:
		return KEYS.move("golfe")
	if g.person and lan != null:
		var data: Dictionary = lan.call("input_for", g.seat)
		return data.get("axis", Vector2.ZERO)
	return Vector2.ZERO

func _aim_input(dt: float) -> void:
	var turn := _held().x
	if absf(turn) <= 0.1:
		_aim_held = 0.0
		_marker_age = MARKER_EVERY
		if _marker_stale:
			_marker_stale = false
			_update_landing_marker()
		return
	_aim_held += dt
	var rate := aim_rate(_aim_held, String(golfers[current].ball.lie) == "green")
	aim = aim.rotated(Vector3.UP, -turn * rate * dt).normalized()
	_place_golfers()
	_marker_age += dt
	if _marker_age >= MARKER_EVERY:
		_marker_age = 0.0
		_marker_stale = false
		_update_landing_marker()
	else:
		_marker_stale = true

## Aim turn speed (rad/s) after holding the key [param held] s: slow at
## first (taps move it a hair), faster when held; slower on the green.
static func aim_rate(held: float, on_green: bool) -> float:
	var rate := lerpf(AIM_FINE, AIM_FAST, smoothstep(AIM_RAMP.x, AIM_RAMP.y, held))
	return rate * (AIM_GREEN if on_green else 1.0)

## Where the aim points when a turn starts at [param from]: along the hole's
## path where the ball is (toward the cup's end of it), not at the cup.
static func start_aim(h: Dictionary, from: Vector3) -> Vector3:
	var way := COURSE.direction(h, from.x, from.z)
	var pin := COURSE.pin(h)
	# Past the end of its leg (beyond the cup), the hole runs back.
	if way.dot(Vector2(pin.x - from.x, pin.z - from.z)) < 0.0:
		way = -way
	return Vector3(way.x, 0, way.y).normalized()

func _read_spin() -> void:
	var held := _held()
	spin = Vector2(clampf(held.x, -1, 1), clampf(-held.y, -1, 1))

func _set_power(value: float) -> void:
	power_mark = clampf(value, 0.0, 1.0)
	mark = power_mark
	state = "precisao"
	_update_landing_marker()

## The 3rd press (or none): the swing starts, the ball leaves at contact.
func _swing_now(accuracy: Variant) -> void:
	var g := golfers[current]
	accuracy_mark = accuracy
	var tec := float(_card(g).tecnica)
	var result := RULES.swing(power_mark, accuracy, tec)
	# Low-technique athletes carry natural execution scatter even on a clean press.
	var deficit := ATTR.skill_deficit(tec)
	if deficit > 0.0 and not bool(result.get("missed", false)):
		result["error"] = float(result.error) + _rng.randf_range(-0.028, 0.028) * deficit
	_start_swing(g, result, spin)
	if result.perfect:
		_show_message("PERFEITA!", 0.9, VISUAL.YELLOW)
	elif result.missed:
		_show_message("ERROU A BATIDA", 0.9, VISUAL.CORAL)

func _start_swing(g: Golfer, result: Dictionary, chosen_spin: Vector2) -> void:
	_last_perfect = bool(result.get("perfect", false))
	g.last_perfect = _last_perfect
	var launch := _splash(g, RULES.shot(g.club, result, aim, g.ball.lie, chosen_spin, _card(g)))
	launch.wind = RULES.felt_wind(wind, float(_card(g).folego))
	_pending_launch = launch
	var putting := String(RULES.club(g.club).id) == RULES.PUTTER
	g.anim = "golfe_putt" if putting else "golfe_swing"
	g.anim_t = 0.0
	g.swing_target = _club_ball_target(g.ball.pos, g.ball.lie, aim, 0.035)
	var length := 0.9 if putting else 1.15
	_contact_left = float(MOVES.CONTACT.get(g.anim, 0.5)) * length
	state = "tacada"
	state_time = 0.0
	_landing_marker.visible = false

func _launch() -> void:
	var g := golfers[current]
	var launch := _pending_launch
	_pending_launch = {}
	_launch_ball(g, launch)
	_slope_grid.visible = false
	state = "voo"
	state_time = 0.0

## [param g]'s ball leaves with [param launch] (RULES.shot() plus the wind
## felt): the armed item and Terremoto are spent, one stroke more.
func _launch_ball(g: Golfer, launch: Dictionary) -> void:
	_ground_fx(g.ball.pos, String(g.ball.lie), 0.25 if String(RULES.club(g.club).id) == RULES.PUTTER else 1.0)
	g.safe = g.ball.pos
	g.shot_item = g.item if g.item_armed else ""
	if g.item_armed:
		g.item = ""
		g.item_armed = false
	g.ball.sticky = chaos and g.armed
	if g.ball.sticky:
		g.energy = 0.0
		g.armed = false
	g.quaked = false
	if not race:
		_quaked = false
		_knocked.clear()
	g.ball.launch(g.ball.pos + Vector3.UP * 0.02, launch.velocity, launch.back, launch.side, launch.keep)
	g.ball.set_meta("wind", launch.wind)
	g.strokes += 1
	g.fuse += 1
	if not race or g.own:
		if String(RULES.club(g.club).id) == RULES.PUTTER:
			_sound(SOUND_PUTT, -2.0)
			if g.own:
				Haptics.pulse(Haptics.Kind.LIGHT)
		else:
			_sound(SOUND_HIT, -2.0, randf_range(0.96, 1.04))
			if g.own:
				var perfect_hit := absf(float(launch.get("error", 1.0))) <= 0.03
				Haptics.pulse(Haptics.Kind.PERFECT if perfect_hit else Haptics.Kind.MEDIUM)
				if perfect_hit:
					_shake = maxf(_shake, 0.12)

func _fly(dt: float) -> void:
	var g := golfers[current]
	var steps := maxi(1, int(ceil(dt / BALL.DT)))
	var bounces_before: int = g.ball.bounces
	var hits_before: int = g.ball.hits
	var pin_before: int = g.ball.pin_hits
	var pin := COURSE.pin(hole_data)
	var run_over_before: int = g.ball.run_over
	for i in steps:
		g.ball.step(dt / steps, g.ball.get_meta("wind", Vector3.ZERO), ground, pin)
		for other in _knocked:
			other.ball.step(dt / steps, Vector3.ZERO, ground, pin)
		if chaos:
			_knock_balls()
			if g.ball.stuck and not _quaked:
				_quake(g)
	if g.ball.bounces > bounces_before and g.ball.bounces <= 2:
		# Bouncing on: the ground it bounces on, softer than the landing.
		var bounce_sound: Array = GROUND_FEEL.get(String(g.ball.lie), GROUND_FEEL.fairway).sound
		_sound(GROUND_SOUNDS[bounce_sound[0]], float(bounce_sound[1]) - 6.0, float(bounce_sound[2]) * randf_range(0.94, 1.06))
	if bounces_before == 0 and g.ball.bounces > 0:
		# The first landing: what the ground throws up.
		_ground_fx(g.ball.pos, String(g.ball.lie), 0.7)
	if g.ball.hits > hits_before:
		_sound(SOUND_BOUNCE, -6.0, 0.8)
	if g.ball.pin_hits > pin_before:
		_pin_hit(g.ball)
	if chaos:
		if g.ball.run_over > run_over_before:
			_show_message("ATROPELOU A BOLA!", 1.4, VISUAL.CORAL)
			_sound(SOUND_BOUNCE, 0.0, 0.6)
		_take_boxes()
		if String(g.ball.state) == "rolando":
			_capybaras(g)
	_flight_camera(dt)
	if g.ball.moving():
		return
	for other in _knocked:
		if other.ball.moving():
			return
	_ball_stopped(g)
	for other in _knocked:
		_knocked_stopped(other)
	_knocked.clear()
	if chaos:
		_take_boxes()
		_capybaras()

## The ball met the flagstick (bola_golfe.gd _pin): a metallic tick, the flag
## wobbles away from the ball (more the harder the hit) and settles back, and
## a word on screen.
func _pin_hit(ball: BALL) -> void:
	_sound(SOUND_BOUNCE, -4.0, 1.3)
	_show_message("NA BANDEIRA!", 1.0, VISUAL.CREAM)
	var flag := hole_node.get_node_or_null("Bandeira") as Node3D if hole_node != null else null
	if flag == null:
		return
	var away := Vector3(ball.vel.x, 0.0, ball.vel.z)
	var push := Vector3(flag.position.x - ball.pos.x, 0.0, flag.position.z - ball.pos.z)
	if push.length() < 0.001:
		push = away
	if push.length() < 0.001:
		return
	# Tilt about the horizontal axis across the hit, from the cup (the flag's origin).
	var axis := push.normalized().cross(Vector3.DOWN)
	var lean := clampf(ball.pin_speed * 1.6, 2.0, 12.0)
	var tween := flag.create_tween()
	for k in 4:
		var amount := lean * pow(-0.55, k)
		tween.tween_property(flag, "quaternion", Quaternion(axis, deg_to_rad(amount)), 0.09 + k * 0.03)\
			.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	tween.tween_property(flag, "quaternion", Quaternion.IDENTITY, 0.18).set_trans(Tween.TRANS_SINE)

func _ball_stopped(g: Golfer) -> void:
	var pin := COURSE.pin(hole_data)
	match String(g.ball.state):
		"buraco":
			g.holed = true
			var on_roof := _roof_cup.is_finite() and g.ball.pos.distance_to(_roof_cup) < 1.0
			if not on_roof:
				g.ball.pos = pin
			var name := RULES.score_name(g.strokes, int(hole_data.par))
			if on_roof:
				name = "Buraco no telhado! · " + name
			elif g.ball.pin_hits > 0:
				name = "Bateu na bandeira e caiu! · " + name
			_show_message(name.to_upper(), 2.2, VISUAL.YELLOW if g.strokes <= int(hole_data.par) else VISUAL.CREAM)
			_sound(SOUND_BOUNCE, -4.0, 1.42)
			_sound(SOUND_CHEER, -4.0)
			if g.own:
				Haptics.pulse(Haptics.Kind.GOAL)
			g.anim = "golfe_comemora"
			g.anim_t = 0.0
		"agua":
			# It stays in the water: next shot from there (wild) or back +1.
			_rest_in_water(g)
		"fora":
			g.strokes += RULES.penalty()
			_show_message("FORA · +%d" % RULES.penalty(), 1.8, VISUAL.CORAL)
			g.ball.pos = g.safe
			g.ball.state = "parada"
			g.ball.lie = String(ground.call(g.safe.x, g.safe.z).lie)
		_:
			g.ball.state = "parada"
			var lie_name: String = {"fairway": "FAIRWAY", "rough": "ROUGH", "bunker": "BUNKER", "green": "GREEN", "tee": "TEE", "lama": "LAMA", "mato": "MATO", "duna": "DUNA", "calcada": "CALÇADA", "telhado": "TELHADO", "agua": "ÁGUA"}.get(g.ball.lie, String(g.ball.lie).to_upper())
			if not _quaked and (not race or g.own):
				_show_message("%s · %d m do buraco" % [lie_name, roundi(_distance(g))], 1.6, VISUAL.CREAM)
	if chaos:
		_chaos_after_shot(g)
	if not g.holed and g.strokes >= RULES.max_strokes():
		g.holed = true
		_show_message("%s recolhe a bola" % g.name, 1.6, VISUAL.MUTED)
	if race:
		return
	state = "resultado"
	state_time = 0.0

## Card multipliers for a shot of [param g] now.
func _card(g: Golfer) -> Dictionary:
	var lie: String = g.ball.lie
	var id := String(RULES.club(g.club).id)
	return {
		"forca": g.attr.mult("forca", "saque" if lie == "tee" else ""),
		"tecnica": g.attr.mult("tecnica", "recepcao" if id == RULES.PUTTER else ""),
		"alcance": g.attr.mult("alcance", "bloqueio"),
		"velocidade": g.attr.mult("velocidade"),
		"folego": g.attr.endurance_gain(),
	}


# --------------------------------------------------------------------- bot ---
## The bot's shot: the club and aim for its target (the pin, or the fairway
## ahead when it cannot reach), the power found by simulating the shot on
## the real ground and wind, then its own small mistakes.
func _plan_shot(g: Golfer) -> Dictionary:
	var pin := COURSE.pin(hole_data)
	var from: Vector3 = g.ball.pos
	var card := _card(g)
	var lie: String = g.ball.lie
	var club := RULES.best_club(_distance(g), lie)
	var reach := RULES.club_reach(club, lie, card)
	var felt := RULES.felt_wind(wind, float(card.folego))
	# Targets in order: the pin when in reach, then points along the hole,
	# each shorter; the first whose simulated ball ends in play (not in the
	# water, out of bounds or behind a tree) is the one.
	var targets: Array = []
	if lie == "green" or _distance(g) <= reach * 1.02:
		targets.append(pin)
	for share in [0.95, 0.8, 0.65, 0.5, 0.35]:
		var spot := _layup(from, reach * share)
		if targets.is_empty() or spot.distance_to(targets.back()) > 4.0:
			targets.append(spot)
	# Phase 3: now and then a bot goes for the rooftop cup (when it is nearer
	# than the real one and in reach), if its shot really ends up there.
	if g.try_roof and _roof_cup.is_finite() and lie != "telhado":
		var roof_far := Vector2(_roof_cup.x - from.x, _roof_cup.z - from.z).length()
		var roof_club := RULES.best_club(roof_far, lie)
		var roof_reach := RULES.club_reach(roof_club, lie, card)
		if roof_far < _distance(g) and roof_far <= roof_reach * 1.02:
			var try := _plan_to(g, roof_club, _roof_cup, felt, card)
			var ends := _simulate_ball(g, roof_club, try.aim, float(try.power), felt, card)
			if String(ends.lie) == "telhado" or String(ends.state) == "buraco":
				var miss := clampf(_rng.randfn(0.0, 0.03 * ATTR.spread_scale(float(card.tecnica))), -0.1, 0.1)
				return {"club": roof_club, "aim": try.aim, "power": float(try.power), "accuracy": miss}
	var plan := {}
	for target in targets:
		plan = _plan_to(g, club, target, felt, card)
		if plan.safe:
			break
	# Its own mistakes: técnica keeps them small.
	var sloppiness := 0.035 * ATTR.spread_scale(float(card.tecnica))
	var accuracy: float = clampf(_rng.randfn(0.0, sloppiness), -0.12, 0.12)
	# Power off by a share of the shot (a short putt stays short).
	var power_error := _rng.randfn(0.0, 0.05 * ATTR.spread_scale(float(card.tecnica)))
	return {"club": club, "aim": plan.aim, "power": clampf(float(plan.power) * (1.0 + power_error), 0.02, 1.0), "accuracy": accuracy}

## Aim and power that take the ball to [param target] (corrected for wind
## and slope) and whether that shot ends in play: {aim, power, safe}.
func _plan_to(g: Golfer, club: int, target: Vector3, felt: Vector3, card: Dictionary) -> Dictionary:
	var from: Vector3 = g.ball.pos
	var direction := Vector3(target.x - from.x, 0, target.z - from.z).normalized()
	var power := 1.0
	var end := from
	for attempt in 3:
		power = _power_for(g, club, direction, target, felt, card)
		end = _simulate(g, club, direction, power, felt, card)
		# Turn toward the side the ball missed (wind, slope).
		var want := atan2(target.x - from.x, target.z - from.z)
		var got := atan2(end.x - from.x, end.z - from.z)
		direction = direction.rotated(Vector3.UP, wrapf(want - got, -PI, PI) * 0.9)
	var ball := _simulate_ball(g, club, direction, power, felt, card)
	var safe: bool = ball.state not in ["agua", "fora"] and String(ground_still.call(ball.pos.x, ball.pos.z).lie) not in ["agua", "fora"]
	# A shot that comes back off a tree, far short of where it was meant to go,
	# is not safe either.
	if ball.hits > 0 and Vector2(ball.pos.x - target.x, ball.pos.z - target.z).length() > 25.0:
		safe = false
	return {"aim": direction, "power": power, "safe": safe}

## Starts working out [param g]'s shot off the main thread (the ground and
## the ball are pure functions; nothing else changes while a bot thinks).
func _start_plan(g: Golfer) -> void:
	_finish_plan_task()
	# (Drawn here, on the main thread: the plan runs on a worker.)
	g.try_roof = chaos and _roof_cup.is_finite() and _rng.randf() < float(CHAOS.tuning().get("telhado", {}).get("bot", 0.35))
	_bot_plan = {}
	_plan_out = {}
	_plan_task = WorkerThreadPool.add_task(func(): _plan_out = _plan_shot(g), true, "plano do bot do golfe")

## Takes the plan when it is ready: the bot turns to it with its club.
func _poll_plan() -> void:
	if _plan_task < 0 or not WorkerThreadPool.is_task_completed(_plan_task):
		return
	_finish_plan_task()
	if current < 0 or _plan_out.is_empty():
		return
	_bot_plan = _plan_out
	aim = _bot_plan.aim
	golfers[current].club = int(_bot_plan.club)
	_place_golfers()

func _finish_plan_task() -> void:
	if _plan_task >= 0:
		WorkerThreadPool.wait_for_task_completion(_plan_task)
		_plan_task = -1

func _exit_tree() -> void:
	_finish_plan_task()

func _bot_swing() -> void:
	var g := golfers[current]
	if chaos and g.energy >= 1.0 and bool(CHAOS.tuning().get("bot_terremoto", true)):
		g.armed = _quake_would_hit(g, float(_bot_plan.power))
		if g.armed:
			_show_message("%s ARMOU O TERREMOTO" % g.name.to_upper(), 1.2, VISUAL.CORAL)
	power_mark = float(_bot_plan.power)
	var result := RULES.swing(power_mark, float(_bot_plan.accuracy), _card(g).tecnica)
	_start_swing(g, result, Vector2.ZERO)

## The farthest point along the hole's path, ahead of [param from], that a
## shot of [param distance] m reaches (the pin if none: go for it).
func _layup(from: Vector3, distance: float) -> Vector3:
	var total := COURSE.length(hole_data)
	var left_now := (1.0 - float(COURSE.along(hole_data, from.x, from.z).t)) * total
	var best := COURSE.pin(hole_data)
	var best_left := INF
	var walked := 0.0
	var path: Array = hole_data.path
	for i in range(1, path.size()):
		var a: Vector2 = path[i - 1]
		var b: Vector2 = path[i]
		var seg := a.distance_to(b)
		for k in 41:
			var p := a.lerp(b, k / 40.0)
			var left := total - (walked + seg * k / 40.0)
			if left < left_now - 5.0 and left < best_left and Vector2(from.x, from.z).distance_to(p) <= distance:
				best_left = left
				best = Vector3(p.x, 0, p.y)
		walked += seg
	return best

## Where the shot stops, as if there were no cup: the bot plans where the
## ball would roll to (counting a holed ball as "reached" would push its
## power to the fastest that still drops, and any slip then runs far past).
func _simulate(g: Golfer, club: int, direction: Vector3, power: float, felt: Vector3, card: Dictionary) -> Vector3:
	return _simulate_ball(g, club, direction, power, felt, card).pos

func _simulate_ball(g: Golfer, club: int, direction: Vector3, power: float, felt: Vector3, card: Dictionary) -> BALL:
	var launch := RULES.shot(club, {"power": power, "error": 0.0}, direction, g.ball.lie, Vector2.ZERO, card)
	var no_cup := Vector3(0, -1000, 0)
	return BALL.simulate(g.ball.pos + Vector3.UP * 0.02, launch.velocity, launch.back, launch.side, launch.keep,
		felt, ground_still, no_cup, g.ball.mods)

## Power that stops the ball at [param target] (a little past the cup on putts).
func _power_for(g: Golfer, club: int, direction: Vector3, target: Vector3, felt: Vector3, card: Dictionary) -> float:
	var from: Vector3 = g.ball.pos
	var want := Vector2(target.x - from.x, target.z - from.z).length()
	if String(RULES.club(club).id) == RULES.PUTTER:
		want += 0.4
	var low := 0.03
	var high := 1.0
	for i in 10:
		var mid := (low + high) * 0.5
		var end := _simulate(g, club, direction, mid, felt, card)
		var reached := Vector2(end.x - from.x, end.z - from.z).dot(Vector2(direction.x, direction.z))
		if reached < want:
			low = mid
		else:
			high = mid
	return (low + high) * 0.5


# ------------------------------------------------------------ animation ---
func _animate(dt: float) -> void:
	if hole_node != null:
		COURSE.place_movers(hole_node, hole_data)
	for g in golfers:
		if g.motion == null:
			continue
		g.anim_t += dt
		var length: float = {"golfe_swing": 1.15, "golfe_putt": 0.9, "golfe_comemora": 0.9}.get(g.anim, 1.0)
		var back: Vector2 = MOVES.recovery(g.anim)
		if g.anim in ["golfe_swing", "golfe_putt"] and g.anim_t > length + back.y:
			g.anim = "golfe_postura"
		var looping: bool = g.anim in ["golfe_postura", "golfe_comemora"]
		var phase := -1.0 if looping else clampf(g.anim_t / length, 0.0, 1.0)
		if g.anim == "golfe_postura":
			g.motion.alive = 0.25
		elif g.anim == "golfe_swing":
			# Real golf X-factor kinetic chain (+yaw turns toward +X = target, -yaw coils back):
			# shoulders coil deeper away from the target (-X) than hips on backswing;
			# hips unwind FIRST toward the target (+X) to lead the downswing into impact,
			# followed by spine & chest into a balanced finish facing the hole;
			# head counter-rotates to stay locked on the ball through impact, then watches flight.
			var rec_fade := 1.0 - smoothstep(length + back.x, length + back.y, g.anim_t)
			var back_coil := smoothstep(0.0, 0.38, phase) * (1.0 - smoothstep(0.40, 0.58, phase))
			var hip_release := smoothstep(0.38, 0.68, phase)
			var chest_release := smoothstep(0.45, 0.76, phase)
			var hip_coil := (-back_coil * 0.38 + hip_release * 0.56) * rec_fade
			var spine_coil := (-back_coil * 0.24 + chest_release * 0.22) * rec_fade
			var chest_coil := (-back_coil * 0.66 + chest_release * 0.54) * rec_fade
			g.motion.hips_yaw = hip_coil
			g.motion.spine_yaw = spine_coil
			g.motion.chest_yaw = chest_coil
			var eye_lock := 1.0 - smoothstep(0.56, 0.78, phase)
			g.motion.head_turn = clampf(-(hip_coil + spine_coil + chest_coil) * 0.82 * eye_lock, -0.88, 0.88)
		if looping:
			g.motion.animate(g.anim, dt, 1.0, true, -1.0, true)
		elif g.anim in ["golfe_swing", "golfe_putt"] and g.anim_t > length + back.x:
			var recovery := smoothstep(length + back.x, length + back.y, g.anim_t)
			g.motion.animate(g.anim + "_recupera", dt, 1.0, false, recovery, true)
		else:
			g.motion.animate_action(g.anim, dt, phase, float(MOVES.CONTACT.get(g.anim, -1.0)))
		if g.anim in ["golfe_postura", "golfe_swing", "golfe_putt"]:
			if g.anim == "golfe_swing":
				_transfer_swing_weight(g, phase, length)
			_pose_feet_on_lie(g)
		_pose_club(g)
		g.ball_mesh.position = _visible_ball_center(g.ball.pos, g.ball.lie, g.ball.moving())
		g.ball_mesh.visible = not g.holed
		if chaos:
			_item_look(g)
	if chaos:
		for box in _boxes:
			var node: Node3D = box.node
			node.rotation.y += dt * 1.6
			node.position.y = float(box.y) + 0.8 + 0.18 * sin(COURSE.clock * 2.4 + float(box.p.x))

func _transfer_swing_weight(g: Golfer, phase: float, length: float) -> void:
	var rig: Skeleton3D = g.motion.experimental_skeleton
	if rig == null:
		return
	var hip := rig.find_bone("Hips")
	if hip < 0:
		return
	# Load the trail leg at the top and move onto the lead leg through impact.
	# Return to center before the swing hands control back to the address pose.
	var shift := -0.045 * smoothstep(0.0, 0.32, phase) + 0.105 * smoothstep(0.32, 0.74, phase)
	shift *= 1.0 - smoothstep(length + 0.22, length + 0.58, g.anim_t)
	var pose := rig.get_bone_global_pose(hip)
	var settle := 0.045 * smoothstep(0.53, 0.78, phase) * (1.0 - smoothstep(length + 0.22, length + 0.58, g.anim_t))
	pose.origin += rig.global_basis.inverse() * (g.node.global_basis.x.normalized() * shift - Vector3.UP * settle)
	rig.set_bone_global_pose(hip, pose)

func _pose_feet_on_lie(g: Golfer) -> void:
	var rig: Skeleton3D = g.motion.experimental_skeleton
	if rig == null:
		return
	var forward := g.node.global_basis.z.normalized()
	var lead_support := 0.0
	if g.anim == "golfe_swing":
		lead_support = smoothstep(0.35, 0.62, g.anim_t) * (1.0 - smoothstep(1.37, 1.73, g.anim_t))
	var feet := {}
	for side: float in [-1.0, 1.0]:
		if not g.motion.pose_ankles.has(side):
			continue
		var ankle: Vector3 = g.motion.pose_ankles[side]
		var floor_y := _club_floor(ankle)
		var rise := clampf(floor_y - g.node.global_position.y, -0.18, 0.18)
		var target_y := ankle.y + rise
		if lead_support > 0.0 and (ankle - g.node.global_position).dot(g.node.global_basis.x) > 0.0:
			var bone := rig.find_bone("Foot.R" if side > 0.0 else "Foot.L")
			if bone >= 0:
				var rest_height := rig.to_global(rig.get_bone_global_rest(bone).origin).y - g.node.global_position.y
				target_y = lerpf(target_y, floor_y + rest_height, lead_support)
		ankle.y = target_y
		var slope := _club_floor(ankle + forward * 0.12) - floor_y
		feet[side] = {"ankle": ankle, "pitch": -clampf(atan2(slope, 0.12), -0.3, 0.3)}
	g.motion.gait_feet = feet
	g.motion.gait_knees = forward
	g.motion.gait_right = forward.cross(Vector3.UP)
	g.motion.gait_weight = 0.85
	g.motion._apply_gait_legs()
	g.motion._sync_leg_supports()
	g.motion.gait_weight = 0.0

## Keep the render sphere tangent to the drawn surface. The simulation
## stores the contact point at ground level, not the centre of the sphere.
func _club_ball_target(at: Vector3, lie: String, direction: Vector3, trailing: float) -> Vector3:
	var flat := Vector3(direction.x, 0.0, direction.z).normalized()
	return _visible_ball_center(at, lie) - flat * (BALL_SHOWN + trailing)

func _visible_ball_center(at: Vector3, lie: String, moving := false) -> Vector3:
	var center := at + Vector3.UP * BALL_SHOWN
	if lie == "agua" and not moving:
		center.y -= float(GROUND_FEEL.agua.sink)
		return center
	var surface_y := COURSE.visible_height(hole_data, at.x, at.z)
	center.y = (maxf(at.y, surface_y) if moving or lie == "telhado" else surface_y) + BALL_SHOWN
	return center

func _club_floor(at: Vector3) -> float:
	var floor_y := COURSE.visible_height(hole_data, at.x, at.z)
	var surface: Dictionary = ground_still.call(at.x, at.z)
	var solid: Dictionary = surface.get("solid", {})
	if solid.get("roof", false) and at.y >= float(solid.top) - 1.5:
		floor_y = maxf(floor_y, float(solid.top))
	if surface.lie == "agua":
		floor_y = maxf(floor_y, COURSE.water_surface(hole_data, at.x, at.z))
	return floor_y

## Both hands on the grip, as a golfer holds it: the clips move the arms
## apart at times. On the imported rig, model side +1.0 (".R") sits on the
## golfer's +X (target / lead) side and side -1.0 (".L") sits on the -X
## (backswing / trail) side. Both hands meet around their midpoint with the
## lead hand just above the trail hand, each arm keeping its elbow pole on
## its own side so the elbows never cross.
func _hands_together(g: Golfer, skeleton: Skeleton3D, chest: Vector3) -> void:
	var basis := g.node.global_basis.orthonormalized()
	var lead_raw: Vector3 = g.motion.palm_surface(1.0)[0]
	var trail_raw: Vector3 = g.motion.palm_surface(-1.0)[0]
	var mid := (lead_raw + trail_raw) * 0.5
	var along := (mid - chest).normalized()
	if along.length_squared() < 0.001:
		along = basis.z
	_hand_onto(g, skeleton, 1.0, mid - along * (CLUB_HANDS_GAP * 0.5), chest + basis * Vector3(1.0, -0.3, 0.4), along, -basis.z)
	_hand_onto(g, skeleton, -1.0, mid + along * (CLUB_HANDS_GAP * 0.5), chest + basis * Vector3(-1.0, -0.3, 0.4), along, basis.z)
	TOUCH.keep_arms_out(g.motion, basis, CLUB_ARM_MARGIN)
	var lead: Vector3 = g.motion.palm_surface(1.0)[0]
	along = (lead - chest).normalized()
	_hand_onto(g, skeleton, -1.0, lead + along * CLUB_HANDS_GAP, chest + basis * Vector3(-1.0, -0.3, 0.4), along, basis.z)

## Puts the palm of [param side]'s hand on [param target] (the wrist follows).
func _hand_onto(g: Golfer, skeleton: Skeleton3D, side: float, target: Vector3, pole: Vector3, fingers: Vector3, palm_normal: Vector3) -> void:
	var hand := skeleton.find_bone("Hand.R" if side > 0.0 else "Hand.L")
	for i in 4:
		var wrist := skeleton.global_transform * skeleton.get_bone_global_pose(hand).origin
		var palm: Vector3 = g.motion.palm_surface(side)[0]
		g.motion.reach_experimental_arm(side, target - (palm - wrist), pole, fingers, palm_normal)

## The club follows the hands: from the chest through the grip.
func _pose_club(g: Golfer) -> void:
	var skeleton: Skeleton3D = g.motion.experimental_skeleton if g.motion != null else null
	g.club_mesh.visible = skeleton != null and g.node.visible and not g.holed
	if skeleton == null:
		return
	var left := skeleton.find_bone("Hand.L")
	var right := skeleton.find_bone("Hand.R")
	var chest := skeleton.find_bone("Chest")
	if left < 0 or right < 0 or chest < 0:
		return
	var grip := skeleton.global_transform * ((skeleton.get_bone_global_pose(left).origin + skeleton.get_bone_global_pose(right).origin) * 0.5)
	if g.motion.has_finger_bones(1.0) and g.motion.has_finger_bones(-1.0):
		_hands_together(g, skeleton, skeleton.global_transform * skeleton.get_bone_global_pose(chest).origin)
		grip = ((g.motion.palm_surface(-1.0)[0] as Vector3) + (g.motion.palm_surface(1.0)[0] as Vector3)) * 0.5
	# Both hands closed round the grip, as a real golfer holds it: the
	# fingers and thumbs wrapped (last: reaching the arms resets them).
	for side in [-1.0, 1.0]:
		g.motion.set_hand_wrap(side, CLUB_HAND_WRAP)
	var body := skeleton.global_transform * skeleton.get_bone_global_pose(chest).origin
	var along := (grip - body).normalized()
	var addressing := g.anim == "golfe_postura" and (
		(race and state == "corrida" and g.race_phase == "mira")
		or (current >= 0 and golfers[current] == g and state in ["mira", "bot"]))
	var contact_weight := 0.0
	var stroke_target := Vector3.INF
	if addressing or g.anim in ["golfe_swing", "golfe_putt"]:
		var flat_aim := g.race_aim if race else aim
		flat_aim.y = 0.0
		flat_aim = flat_aim.normalized()
		var ball_point := g.safe if g.ball.moving() else g.ball.pos
		stroke_target = _club_ball_target(ball_point, g.ball.lie, flat_aim, 0.06 if addressing else 0.035)
		if not addressing and g.swing_target.is_finite():
			stroke_target = g.swing_target
	if g.anim == "golfe_swing":
		var length := 1.15
		var contact_t := float(MOVES.CONTACT.get("golfe_swing", 0.55)) * length
		var back: Vector2 = MOVES.recovery("golfe_swing")
		contact_weight = 1.0 - smoothstep(0.0, 0.13, absf(g.anim_t - contact_t))
		var side := g.node.global_basis.orthonormalized()
		var impact_dir := (stroke_target - grip).normalized() if stroke_target.is_finite() and stroke_target.distance_to(grip) > 0.01 else along
		var base_dir := g.club_address if g.club_address != Vector3.ZERO else impact_dir
		var top_dir := (side.x * CLUB_TOP.x + Vector3.UP * CLUB_TOP.y + side.z * CLUB_TOP.z).normalized()
		var ahead := (side.x * CLUB_FINISH.x + Vector3.UP * CLUB_FINISH.y + side.z * CLUB_FINISH.z).normalized()
		var top_t := CLUB_TOP_AT * length
		if g.anim_t < top_t:
			# Smooth takeaway away from target (-X) up to the top of the backswing.
			along = base_dir.slerp(top_dir, smoothstep(0.0, top_t, g.anim_t)).normalized()
		elif g.anim_t < contact_t:
			# Athletic downswing with wrist lag at the top, accelerating squarely into the ball.
			var down_u := clampf((g.anim_t - top_t) / maxf(contact_t - top_t, 0.001), 0.0, 1.0)
			var down_ease := pow(down_u * down_u * (3.0 - 2.0 * down_u), 1.35)
			along = top_dir.slerp(impact_dir, down_ease).normalized()
		else:
			# Continuous forward sweep through impact up into the high finish (+X), then recovery.
			var follow_u := smoothstep(contact_t, contact_t + CLUB_FINISH_TIME, g.anim_t)
			var finish_dir := impact_dir.slerp(ahead, follow_u).normalized()
			var rec_u := smoothstep(length + back.x, length + back.y, g.anim_t)
			along = finish_dir.slerp(base_dir, rec_u).normalized()
	elif g.anim == "golfe_putt":
		var length := 0.9
		var contact_t := float(MOVES.CONTACT.get("golfe_putt", 0.5)) * length
		var back: Vector2 = MOVES.recovery("golfe_putt")
		contact_weight = 1.0 - smoothstep(0.0, 0.11, absf(g.anim_t - contact_t))
		var side := g.node.global_basis.orthonormalized()
		var impact_dir := (stroke_target - grip).normalized() if stroke_target.is_finite() and stroke_target.distance_to(grip) > 0.01 else along
		var base_dir := g.club_address if g.club_address != Vector3.ZERO else impact_dir
		var putt_back := (base_dir - side.x * 0.20 + Vector3.UP * 0.04).normalized()
		var putt_through := (base_dir + side.x * 0.44 + Vector3.UP * 0.07).normalized()
		var phase := clampf(g.anim_t / length, 0.0, 1.0)
		if phase < 0.35:
			along = base_dir.slerp(putt_back, smoothstep(0.0, 0.35, phase)).normalized()
		elif phase < 0.50:
			along = putt_back.slerp(impact_dir, smoothstep(0.35, 0.50, phase)).normalized()
		elif g.anim_t <= length + back.x:
			along = impact_dir.slerp(putt_through, smoothstep(0.50, 0.72, phase)).normalized()
		else:
			var rec_u := smoothstep(length + back.x, length + back.y, g.anim_t)
			along = putt_through.slerp(base_dir, rec_u).normalized()
	var head := stroke_target if addressing and stroke_target.is_finite() else grip + along * CLUB_LENGTH
	if addressing:
		g.club_address = (head - grip).normalized()
	# The shaft never goes through the head: tilted away from it, about the
	# hands, as far as it takes (the finish carried it across the face).
	var face_center := COLLIDER.head_center(g.motion)
	var face_room := COLLIDER.head_radius() + CLUB_HEAD_CLEAR
	for attempt in 10:
		var near := Geometry3D.get_closest_point_to_segment(face_center, grip, head)
		if near.distance_to(face_center) >= face_room or near.is_equal_approx(grip):
			break
		var away := (near - face_center).normalized() if near.distance_to(face_center) > 0.001 else g.node.global_basis.z.normalized()
		var reach := grip.distance_to(head)
		head = grip + ((head - grip).normalized() + away * 0.35).normalized() * reach
	# Keep the club physically rigid (exact CLUB_LENGTH, never squash/stretch via
	# scale.z) before clearing the drawn ground so the real head clears slopes.
	var shaft := head - grip
	if shaft.length_squared() > 0.0001:
		head = grip + shaft.normalized() * CLUB_LENGTH
	if ground_still.is_valid():
		for _pass in 3:
			# Check the head footprint: an uphill edge can be above its centre.
			var floor_y := _club_floor(head)
			for offset in [Vector3(0.06, 0, 0), Vector3(-0.06, 0, 0), Vector3(0, 0, 0.06), Vector3(0, 0, -0.06)]:
				floor_y = maxf(floor_y, _club_floor(head + offset))
			var min_y := maxf(head.y, floor_y + CLUB_CLEARANCE)
			for fraction in [0.5, 0.75]:
				var shaft_point := grip.lerp(head, fraction)
				var clearance := _club_floor(shaft_point) + 0.014 - shaft_point.y
				if clearance > 0.0:
					min_y = maxf(min_y, head.y + clearance / fraction)
			if min_y <= head.y + 0.0001:
				break
			var dy := clampf(min_y - grip.y, -CLUB_LENGTH, CLUB_LENGTH)
			var horiz := sqrt(maxf(0.0, CLUB_LENGTH * CLUB_LENGTH - dy * dy))
			var flat := Vector2(head.x - grip.x, head.z - grip.z)
			if flat.length_squared() < 0.000001:
				var fwd := g.node.global_basis.z
				flat = Vector2(fwd.x, fwd.z)
			flat = flat.normalized()
			head = Vector3(grip.x + flat.x * horiz, grip.y + dy, grip.z + flat.y * horiz)
	g.club_mesh.global_position = grip
	shaft = head - grip
	if shaft.length_squared() > 0.0001:
		var up := Vector3.FORWARD if absf(shaft.normalized().dot(Vector3.UP)) > 0.99 else Vector3.UP
		g.club_mesh.look_at(head, up)
		g.club_mesh.scale = Vector3.ONE
	# Body physics (body_guard.gd): swinging, the club rides on both hands and
	# never goes into the body. At address and at the ball the head is on the
	# ball, so the club is left where the shot needs it.
	var guard := BODY_GUARD.of(g.node)
	if guard != null:
		if addressing or contact_weight > 0.0 or not g.club_mesh.visible:
			guard.release("taco")
		else:
			guard.hold("taco", COLLIDER.held(g.club_mesh, [1.0, -1.0], club_points, 0.02, "taco"))


# ---------------------------------------------------------------- camera ---
func _aim_camera(dt: float) -> void:
	if viewing:
		_free_camera(dt)
		return
	if current < 0:
		return
	var g := golfers[current]
	var putting := String(g.ball.lie) == "green"
	var target: Vector3
	var at: Vector3
	# A little to the right of the line (the athlete stands on its left),
	# so the shot's arc is seen from the side and not edge-on.
	if putting:
		var right := aim.cross(Vector3.UP).normalized()
		at = g.ball.pos - aim * 3.4 + right * 1.6 + Vector3.UP * 2.3
		target = g.ball.pos + aim * 4.5 - Vector3.UP * 0.6
	else:
		var right := aim.cross(Vector3.UP).normalized()
		at = g.ball.pos - aim * 8.0 + right * 4.5 + Vector3.UP * 4.2
		target = g.ball.pos + aim * 30.0 - Vector3.UP * 3.5
	_move_camera(at, target, dt, 6.0)

func _flight_camera(dt: float) -> void:
	if viewing:
		_free_camera(dt)
		return
	if current < 0:
		return
	var g := golfers[current]
	var ball: Vector3 = g.ball.pos
	var travel := Vector3(g.ball.vel.x, 0, g.ball.vel.z)
	var behind := travel.normalized() if travel.length() > 0.5 else aim
	var at := ball - behind * 13.0 + Vector3.UP * (5.0 + clampf(ball.y * 0.3, 0.0, 8.0))
	if ground.is_valid():
		var floor_h := float(ground.call(at.x, at.z).h)
		at.y = maxf(at.y, floor_h + 1.5)
	_move_camera(at, ball, dt, 3.5)

func _overview_camera(dt: float) -> void:
	if viewing:
		_free_camera(dt)
		return
	var tee := COURSE.tee(hole_data)
	var pin := COURSE.pin(hole_data)
	var mid := (tee + pin) * 0.5
	var forward := Vector3(pin.x - tee.x, 0, pin.z - tee.z).normalized()
	var reach := Vector2(tee.x - pin.x, tee.z - pin.z).length()
	_move_camera(tee - forward * 30.0 + Vector3.UP * (30.0 + reach * 0.18), mid, dt, 2.0)

## Turns the free camera on (starting over where the aimed shot lands, or
## over the ball at play) or off (back to the turn's camera).
func set_free_camera(on: bool) -> void:
	if on == viewing or (on and (state not in FREE_STATES or hole_data.is_empty())):
		return
	viewing = on
	if not on:
		return
	var forward := -camera.global_basis.z if camera != null else aim
	forward.y = 0.0
	forward = forward.normalized() if forward.length() > 0.01 else Vector3.FORWARD
	_free_yaw = atan2(-forward.x, -forward.z)
	var mine := current >= 0 and golfers[current].own and state == "mira"
	if mine:
		_free_focus = _landing_point
	elif current >= 0:
		_free_focus = golfers[current].ball.pos
	else:
		_free_focus = (COURSE.tee(hole_data) + COURSE.pin(hole_data)) * 0.5
	_free_distance = 60.0
	_landing_marker.visible = mine and not autoplay

## The free camera's mouse: the wheel brings it closer / farther, a drag
## with the left button moves it over the ground, with the right turns it;
## a gamepad press of the shot button closes it (true: used).
func _free_camera_input(event: InputEvent) -> bool:
	if event is InputEventMouseButton and event.pressed:
		if event.button_index == MOUSE_BUTTON_WHEEL_UP:
			_free_distance = maxf(FREE_NEAR, _free_distance * 0.88)
			return true
		if event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			_free_distance = minf(FREE_FAR, _free_distance * 1.14)
			return true
		# The left button only drags here (no swing by accident).
		return event.button_index == MOUSE_BUTTON_LEFT
	if event is InputEventMouseMotion:
		if event.button_mask & MOUSE_BUTTON_MASK_RIGHT:
			_free_yaw -= event.relative.x * 0.006
			return true
		if event.button_mask & MOUSE_BUTTON_MASK_LEFT:
			var forward := Vector3(-sin(_free_yaw), 0, -cos(_free_yaw))
			var right := forward.cross(Vector3.UP)
			var meters := _free_distance * 0.0025
			_free_focus += (-right * event.relative.x + forward * event.relative.y) * meters
			_clamp_free_focus()
			return true
	if event is InputEventJoypadButton and KEYS.pressed("golfe", "tacada", event):
		set_free_camera(false)
		return true
	return false

## The free camera's frame: the stick / WASD move the point it looks at
## (as seen from the camera), Q/E and the right stick turn and zoom it.
func _free_camera(dt: float) -> void:
	var move := KEYS.move("golfe")
	var turn := float(KEYS.held("golfe", "taco_proximo")) - float(KEYS.held("golfe", "taco_anterior"))
	var right_stick := KEYS.stick(JOY_AXIS_RIGHT_X, JOY_AXIS_RIGHT_Y)
	turn += right_stick.x
	_free_yaw -= turn * FREE_TURN * dt
	if absf(right_stick.y) > 0.0:
		_free_distance = clampf(_free_distance * (1.0 + right_stick.y * dt * 1.4), FREE_NEAR, FREE_FAR)
	var forward := Vector3(-sin(_free_yaw), 0, -cos(_free_yaw))
	var right := forward.cross(Vector3.UP)
	_free_focus += (right * move.x - forward * move.y) * (FREE_SPEED * _free_distance + 8.0) * dt
	_clamp_free_focus()
	var at := _free_focus - forward * _free_distance * 0.72 + Vector3.UP * _free_distance * 0.78
	# Never under the ground (a mound, the hill past the rough).
	at.y = maxf(at.y, COURSE.height(hole_data, at.x, at.z) + 3.0)
	_move_camera(at, _free_focus, dt, 7.0)

## Keeps the free camera's point over the drawn ground, at its height.
func _clamp_free_focus() -> void:
	var area := COURSE.bounds(hole_data).grow(-20.0)
	_free_focus.x = clampf(_free_focus.x, area.position.x, area.end.x)
	_free_focus.z = clampf(_free_focus.z, area.position.y, area.end.y)
	_free_focus.y = COURSE.height(hole_data, _free_focus.x, _free_focus.z)

func _move_camera(at: Vector3, target: Vector3, dt: float, rate: float) -> void:
	var blend := 1.0 - exp(-dt * rate)
	camera.position = camera.position.lerp(at, blend) if camera.position != Vector3.ZERO else at
	_camera_target = _camera_target.lerp(target, blend) if _camera_target != Vector3.ZERO else target
	if camera.position.distance_to(_camera_target) > 0.1:
		camera.look_at(_camera_target, Vector3.UP)


# ------------------------------------------------------------- previews ---
## Half width of the aim line's dashes by the ball (m), and how much it
## grows per meter away from it (so it still reads far off, but thin).
const DASH_WIDTH := 0.035
const DASH_GROWTH := 0.0036

## The yellow line: the path of a full, perfect swing of the club (no wind,
## no spin), from the ball to where it first lands; on the green, the putt's
## line along the ground.
func _update_landing_marker() -> void:
	if current < 0 or not golfers[current].own or autoplay:
		_landing_marker.visible = false
		return
	var g := golfers[current]
	var locked := _phase() == "precisao"
	var power := (g.race_power if race else power_mark) if locked else 1.0
	var direction := g.race_aim if race else aim
	var club := RULES.club(g.club)
	var origin := g.ball.pos + Vector3.UP * (BALL_SHOWN + 0.05)
	var points := PackedVector3Array([origin])
	if String(club.id) == RULES.PUTTER:
		points.append(origin + direction * float(club.distancia) * power)
	else:
		var lie_name := String(g.ball.lie)
		var preview_lie := lie_name if lie_name != "agua" else "fairway"
		var launch := RULES.shot(g.club, {"power": power, "error": 0.0}, direction, preview_lie, Vector2.ZERO, _card(g))
		var flat_ground := func(_x: float, _z: float) -> Dictionary:
			return {"h": 0.0, "n": Vector3.UP, "lie": preview_lie}
		var flight := BALL.new()
		flight.launch(Vector3.UP * 0.02, launch.velocity, launch.back, 0.0, launch.keep)
		var steps := 0
		while flight.moving() and flight.bounces == 0:
			flight.step(BALL.DT, Vector3.ZERO, flat_ground, Vector3.INF)
			steps += 1
			if steps % 6 == 0 or flight.bounces > 0:
				points.append(origin + flight.pos)
	_landing_point = points[-1]
	_aim_path = points
	_landing_marker.mesh = _ribbon(points)
	_landing_marker.visible = _landing_marker.mesh.get_surface_count() > 0

## A dashed flat band along [param points]: dashes sized to the shot's
## length, wider far from the ball so it reads at any distance, fading
## toward the end.
func _ribbon(points: PackedVector3Array) -> ArrayMesh:
	var mesh := ArrayMesh.new()
	if points.size() < 2:
		return mesh
	var total := 0.0
	for i in range(1, points.size()):
		total += points[i - 1].distance_to(points[i])
	if total <= 0.001:
		return mesh
	# Dashes short by the ball (close to the camera) and longer far away, so
	# they look even on screen.
	var longest := clampf(total / 28.0, 0.25, 6.0)
	# Cut into pieces a fifth of the dash there (fine by the ball, coarse
	# far off: a long drive stays a few hundred pieces).
	var dense := PackedVector3Array([points[0]])
	var along := 0.0
	for i in range(1, points.size()):
		var a := points[i - 1]
		var b := points[i]
		var piece := clampf(clampf(0.35 + along * 0.045, 0.25, longest) / 5.0, 0.05, 1.2)
		var n := maxi(1, ceili(a.distance_to(b) / piece))
		for k in range(1, n + 1):
			dense.append(a.lerp(b, float(k) / n))
		along += a.distance_to(b)
	var vertices := PackedVector3Array()
	var colors := PackedColorArray()
	var walked := 0.0
	var phase := 0.0
	for i in range(1, dense.size()):
		var a := dense[i - 1]
		var b := dense[i]
		var step := a.distance_to(b)
		var side := (b - a).cross(Vector3.UP).normalized()
		if side.is_zero_approx():
			continue
		walked += step
		var dash := clampf(0.35 + walked * 0.045, 0.25, longest)
		phase += step / dash
		if fmod(phase, 1.75) > 1.0:
			continue
		var t := walked / total
		var tint := Color(VISUAL.YELLOW, lerpf(1.0, 0.7, t))
		var wa := side * (DASH_WIDTH + a.distance_to(dense[0]) * DASH_GROWTH)
		var wb := side * (DASH_WIDTH + b.distance_to(dense[0]) * DASH_GROWTH)
		for v in [a - wa, a + wa, b + wb, a - wa, b + wb, b - wb]:
			vertices.append(v)
			colors.append(tint)
	if vertices.is_empty():
		return mesh
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = vertices
	arrays[Mesh.ARRAY_COLOR] = colors
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh

## Arrows over the green showing where the ball breaks (downhill).
func _update_slope_grid() -> void:
	_slope_grid.visible = false
	if current < 0 or String(golfers[current].ball.lie) != "green":
		return
	var pin := COURSE.pin(hole_data)
	var lines := ImmediateMesh.new()
	lines.surface_begin(Mesh.PRIMITIVE_LINES)
	var radius := float(hole_data.green_radius)
	var step := 1.4
	var x := -radius
	while x <= radius:
		var z := -radius
		while z <= radius:
			var p := Vector3(pin.x + x, 0, pin.z + z)
			if COURSE.lie(hole_data, p.x, p.z) == "green":
				p.y = COURSE.height(hole_data, p.x, p.z) + 0.04
				var fall := COURSE.slope(hole_data, p.x, p.z)
				var steep := clampf(fall.length() * 14.0, 0.15, 1.0)
				var dir := Vector3(fall.x, 0, fall.y).normalized() if fall.length() > 0.001 else Vector3.ZERO
				var tint := Color(1, 1, 1, 0.35).lerp(Color(VISUAL.YELLOW, 0.9), steep)
				lines.surface_set_color(tint)
				lines.surface_add_vertex(p)
				lines.surface_set_color(tint)
				lines.surface_add_vertex(p + dir * 0.55 * steep)
			z += step
		x += step
	lines.surface_end()
	_slope_grid.mesh = lines
	_slope_grid.visible = true


# ------------------------------------------------------------------- HUD ---
func _build_hud() -> void:
	var layer := CanvasLayer.new()
	add_child(layer)
	_hud = Control.new()
	_hud.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hud.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	layer.add_child(_hud)
	var top := VISUAL.hud_panel(VISUAL.LINE, 12)
	top.set_anchors_and_offsets_preset(Control.PRESET_TOP_LEFT)
	top.offset_left = 18
	top.offset_top = 14
	top.offset_right = 470
	_hud.add_child(top)
	_top_panel = top
	var column := VBoxContainer.new()
	top.add_child(column)
	_hole_label = VISUAL.label("", 26, VISUAL.CREAM, VISUAL.DISPLAY)
	column.add_child(_hole_label)
	_score_label = VISUAL.label("", 16, VISUAL.MUTED, VISUAL.NUMBERS)
	column.add_child(_score_label)
	_chaos_label = VISUAL.label("", 16, VISUAL.YELLOW)
	_chaos_label.visible = chaos
	column.add_child(_chaos_label)
	_race_label = VISUAL.label("", 16, VISUAL.MINT)
	_race_label.visible = race
	column.add_child(_race_label)
	var wind_box := VISUAL.hud_panel(VISUAL.LINE, 12)
	wind_box.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	wind_box.offset_left = -190
	wind_box.offset_right = -18
	wind_box.offset_top = 14
	_hud.add_child(wind_box)
	var wind_row := HBoxContainer.new()
	wind_box.add_child(wind_row)
	_wind_arrow = WindArrow.new()
	_wind_arrow.custom_minimum_size = Vector2(54, 54)
	wind_row.add_child(_wind_arrow)
	_wind_label = VISUAL.label("", 22, VISUAL.CREAM, VISUAL.NUMBERS)
	wind_row.add_child(_wind_label)
	# The mini map, under the wind.
	_map = MAP.new()
	_map.name = "MiniMapa"
	_map.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_map.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	_map.offset_left = -190
	_map.offset_right = -18
	_map.offset_top = 100
	_map.offset_bottom = 400
	_hud.add_child(_map)
	# A slim strip at the bottom: one line of club info over a long meter,
	# low enough to leave the athlete and the ball in sight.
	var bottom := PanelContainer.new()
	_strip = bottom
	bottom.mouse_filter = Control.MOUSE_FILTER_IGNORE
	# The same HUD panel as the score (docs/identidade-visual: cream on the
	# dark panel), only slimmer.
	bottom.add_theme_stylebox_override("panel", VISUAL.surface(Color(VISUAL.PANEL, 0.96), 14, 8, VISUAL.LINE))
	bottom.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	bottom.offset_left = -330
	bottom.offset_right = 330
	bottom.offset_top = -72
	bottom.offset_bottom = -16
	bottom.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_hud.add_child(bottom)
	var strip := VBoxContainer.new()
	strip.add_theme_constant_override("separation", 3)
	bottom.add_child(strip)
	var line := HBoxContainer.new()
	line.add_theme_constant_override("separation", 12)
	strip.add_child(line)
	_club_label = VISUAL.label("", 17, GOLF_GREEN, VISUAL.DISPLAY)
	line.add_child(_club_label)
	# The ground the ball lies on, in its own tint, with what it costs.
	_lie_label = VISUAL.label("", 15, VISUAL.CREAM, VISUAL.DISPLAY)
	_lie_label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	line.add_child(_lie_label)
	_info_label = VISUAL.label("", 13, VISUAL.CREAM, VISUAL.NUMBERS)
	_info_label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	line.add_child(_info_label)
	_energy_label = VISUAL.label("", 15, VISUAL.LAVENDER, VISUAL.DISPLAY)
	_energy_label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_energy_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_energy_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_energy_label.visible = chaos
	line.add_child(_energy_label)
	_meter = Meter.new()
	_meter.custom_minimum_size = Vector2(640, 22)
	strip.add_child(_meter)
	_message = VISUAL.label("", 64, VISUAL.YELLOW, VISUAL.DISPLAY)
	_message.add_theme_color_override("font_outline_color", VISUAL.NIGHT)
	_message.add_theme_constant_override("outline_size", 16)
	_message.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_message.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_message.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	_message.offset_left = -620
	_message.offset_right = 620
	_message.offset_top = -200
	_message.offset_bottom = -80
	_hud.add_child(_message)
	_scorecard = PanelContainer.new()
	_scorecard.add_theme_stylebox_override("panel", VISUAL.surface(VISUAL.PANEL, 24, 24, GOLF_GREEN))
	# Sized by its content, kept centred as it grows.
	_scorecard.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	_scorecard.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_scorecard.grow_vertical = Control.GROW_DIRECTION_BOTH
	_scorecard.hide()
	_hud.add_child(_scorecard)
	_result = PanelContainer.new()
	_result.add_theme_stylebox_override("panel", VISUAL.surface(VISUAL.PANEL, 24, 24, VISUAL.YELLOW))
	_result.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	_result.offset_left = -300
	_result.offset_right = 300
	_result.offset_top = -190
	_result.offset_bottom = 190
	_result.hide()
	_hud.add_child(_result)
	_card_view = CARD_VIEW.new()
	_card_view.name = "CartaCaos"
	_card_view.visible = false
	_hud.add_child(_card_view)

func _update_hud() -> void:
	if hole_data.is_empty():
		return
	_hole_label.text = "BURACO %d · %s · PAR %d" % [hole_index + 1, String(hole_data.name).to_upper(), int(hole_data.par)]
	var parts: Array = []
	for g in golfers:
		if race:
			parts.append("%s %d pts%s" % ["VOCÊ" if g.own else g.name, g.total_points(), (" · %dº" % g.race_place) if g.race_place > 0 else ""])
		else:
			parts.append("%s %d (%+d)" % ["VOCÊ" if g.own else g.name, g.total(), g.total() - _par_so_far(g)])
	_score_label.text = "   ·   ".join(parts)
	if race:
		var running := state == "corrida" and _race_left < INF
		_race_label.text = ("CORRIDA · TEMPO: %d s" % ceili(maxf(_race_left, 0.0))) if running else "CORRIDA · todos jogam ao mesmo tempo"
	_wind_label.text = "%.0f m/s" % wind.length()
	var facing := -camera.global_basis.z
	var relative := atan2(wind.x, wind.z) - atan2(facing.x, facing.z)
	_wind_arrow.set("angle", relative)
	_wind_arrow.set("strength", wind.length() / 6.0)
	_wind_arrow.queue_redraw()
	if current >= 0:
		var g := golfers[current]
		var club := RULES.club(g.club)
		_club_label.text = "%s · %s" % ["VOCÊ" if g.own else g.name.to_upper(), String(club.nome).to_upper()]
		var lie := String(g.ball.lie)
		_lie_label.text = ground_text(lie)
		_lie_label.add_theme_color_override("font_color", ground_tint(lie))
		# The reach as this ground and athlete's card let the club go.
		var reach := RULES.club_reach(g.club, lie, _card(g))
		_info_label.text = "até %d m · buraco a %d m · tacada %d" % [roundi(reach), roundi(_distance(g)), g.strokes + 1]
	_meter.set("mark", mark)
	var phase := _phase()
	_meter.set("power", power_mark if phase in ["precisao", "tacada"] else -1.0)
	_meter.set("active", phase in ["forca", "precisao"])
	_meter.set("zone", RULES.perfect_zone(float(_card(golfers[current]).tecnica) if current >= 0 else 1.0))
	_meter.queue_redraw()
	_update_command_rows(phase)
	if chaos:
		_update_chaos_hud()
	_update_map()

## The mini map's markers now: the balls, the aim line on this screen's
## turn and the free camera.
func _update_map() -> void:
	if _map == null:
		return
	var balls: Array = []
	for i in golfers.size():
		var g := golfers[i]
		if g.holed:
			continue
		balls.append({"p": g.ball.pos, "color": COLORS[i % COLORS.size()], "own": g.own, "playing": i == current})
	_map.set("balls", balls)
	var aiming := current >= 0 and _phase() in ["mira", "forca", "precisao"] and _landing_marker.visible
	_map.set("aim_path", _aim_path if aiming else PackedVector3Array())
	_map.set("view", {"focus": _free_focus, "forward": Vector3(-sin(_free_yaw), 0, -cos(_free_yaw))} if viewing else {})
	_map.queue_redraw()

func _par_so_far(g: Golfer) -> int:
	var par := 0
	for i in g.scores.size():
		par += int(COURSE.hole(i).par)
	return par

func _show_message(text: String, seconds: float, tint: Color) -> void:
	if is_lan_host():
		lan.call("broadcast_event", "message", [text, seconds, tint])
	_message.text = text
	_message.add_theme_color_override("font_color", tint)
	_message_left = seconds
	_message.visible = true

## The scorecard after each hole: strokes per hole and the total.
## The scorecard after each hole: a column per hole (its number and par),
## strokes coloured against par, and the total.
func _show_scorecard(on: bool) -> void:
	for child in _scorecard.get_children():
		child.queue_free()
	_scorecard.visible = on
	if not on:
		return
	var grid := GridContainer.new()
	grid.columns = round_holes + (3 if race else 2)
	grid.add_theme_constant_override("h_separation", 18 if round_holes > 3 else 30)
	grid.add_theme_constant_override("v_separation", 6)
	_scorecard.add_child(grid)
	var cell := func(text: String, size: int, tint: Color, font: Font = VISUAL.NUMBERS) -> void:
		var label := VISUAL.label(text, size, tint, font)
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		grid.add_child(label)
	cell.call("BURACO", 14, VISUAL.MUTED)
	for i in round_holes:
		cell.call(str(i + 1), 16, VISUAL.CREAM if i == hole_index else VISUAL.MUTED)
	cell.call("PONTOS" if race else "TOTAL", 14, VISUAL.MUTED)
	if race:
		cell.call("TACADAS", 14, VISUAL.MUTED)
	cell.call("PAR", 14, VISUAL.MUTED)
	for i in round_holes:
		cell.call(str(int(COURSE.hole(i).par)), 16, VISUAL.MUTED)
	if race:
		cell.call("", 16, VISUAL.MUTED)
	cell.call(str(_course_par()), 16, VISUAL.MUTED)
	if race:
		# Corrida: the points of each hole, their total, the strokes (tie-break).
		for g in golfers:
			cell.call("VOCÊ" if g.own else g.name, 20, VISUAL.CREAM, VISUAL.DISPLAY)
			for i in round_holes:
				var got := int(g.points[i]) if i < g.points.size() else -1
				cell.call(str(got) if got >= 0 else "·", 20, VISUAL.YELLOW if got >= 3 else (VISUAL.CREAM if got > 0 else VISUAL.MUTED))
			cell.call(str(g.total_points()), 20, VISUAL.YELLOW)
			cell.call(str(g.total()), 20, VISUAL.CREAM)
		return
	for g in golfers:
		cell.call("VOCÊ" if g.own else g.name, 20, VISUAL.CREAM, VISUAL.DISPLAY)
		for i in round_holes:
			var tint := VISUAL.CREAM
			if i < g.scores.size():
				var diff := int(g.scores[i]) - int(COURSE.hole(i).par)
				tint = VISUAL.MINT if diff < 0 else (VISUAL.CORAL if diff > 0 else VISUAL.CREAM)
			cell.call(str(g.scores[i]) if i < g.scores.size() else "·", 20, tint)
		cell.call(str(g.total()), 20, VISUAL.YELLOW)

func _show_result(won: bool, reward: Dictionary) -> void:
	_show_scorecard(false)
	if _card_view != null:
		_card_view.visible = false
	_strip.hide()
	var totals: Array = golfers.map(func(o): return o.total())
	var place: Array = places(totals)
	if race:
		place = RACE.places(golfers.map(func(o): return o.total_points()), totals)
	var tied := not won and int(place[golfers.find(own_golfer())]) == 1
	var order: Array = range(golfers.size())
	order.sort_custom(func(a, b): return int(totals[a]) < int(totals[b]))
	if race:
		order = RACE.ranking(golfers.map(func(o): return o.total_points()), totals)
	var lines: Array = []
	for i in order:
		var g := golfers[i]
		var text := "%dº  %s  %d tacadas (%+d)" % [int(place[i]), "VOCÊ" if g.own else g.name, g.total(), g.total() - _par_so_far(g)]
		if race:
			text = "%dº  %s  %d pontos · %d tacadas" % [int(place[i]), "VOCÊ" if g.own else g.name, g.total_points(), g.total()]
		lines.append(text)
	# The end screen every sport shares (game/ui/recanto/fim_de_partida.gd).
	var again := Callable()
	if lan == null:
		again = func(): get_tree().reload_current_scene()
	elif is_lan_host():
		again = func(): lan.call("restart_match")
	END_SCREEN.show_end(self, {"sport": "golfe", "outcome": "win" if won else ("draw" if tied else "loss"),
		"score": "", "lines": lines, "reward": reward, "again": again,
		"waiting": lan != null and not is_lan_host(), "back": _back_to_menu})

func _back_to_menu() -> void:
	GameConfig.set_meta("golfe_return", true)
	GameConfig.goto_scene("res://game/ui/menu.tscn")

func _on_attribute_trigger(kind: String, g: Golfer) -> void:
	var words := {"chamas": ["EM CHAMAS!", VISUAL.CORAL], "virada": ["VIRADA!", VISUAL.MINT], "decisivo": ["DECISIVO!", VISUAL.YELLOW]}
	var entry: Array = words.get(kind, [kind.to_upper(), VISUAL.CREAM])
	_show_message("%s · %s" % ["VOCÊ" if g.own else g.name.to_upper(), entry[0]], 1.6, entry[1])

func _sound(stream: AudioStream, volume_db := 0.0, pitch := 1.0) -> void:
	if is_lan_host():
		var key: String = {SOUND_HIT: "hit", SOUND_PUTT: "putt", SOUND_BOUNCE: "bounce", SOUND_CHEER: "cheer", SOUND_BOOM: "boom"}.get(stream, "")
		if not key.is_empty():
			lan.call("broadcast_event", "sound", [key, volume_db, pitch])
	if DisplayServer.get_name() == "headless":
		return
	var voice := AudioStreamPlayer.new()
	voice.stream = stream
	voice.volume_db = volume_db
	voice.pitch_scale = pitch
	voice.bus = "sfx" if AudioServer.get_bus_index("sfx") >= 0 else "Master"
	add_child(voice)
	voice.finished.connect(voice.queue_free)
	voice.play()


# ----------------------------------------------------------- pause, intro ---
const CONTROLS_TEXT := "{esquerda}/{direita} ou analógico: mirar  •  {taco_anterior}/{taco_proximo}: trocar de taco  •  {ver_campo}: câmera livre (mover com {frente}/{tras}/{esquerda}/{direita}, girar com {taco_anterior}/{taco_proximo}, zoom na roda do mouse)\n{tacada}: tacada em 3 toques — começa, define a força, acerta a precisão perto da marca\nDurante o swing segure {frente} (topspin), {tras} (backspin), {esquerda}/{direita} (curva)\nA linha tracejada indica a direção e o alcance aproximado em terreno plano. No green, as setas mostram a queda.\nO minimapa mostra o buraco de cima, as bolas, a mira e o que passa pelo campo (carrinhos, capivaras, bicicletas)."

func controls_text() -> String:
	return KEYS.fill("golfe", CONTROLS_TEXT)

## Commands of the moment on the card (painel_comandos.gd): the free
## camera, the aim, each touch of the swing, the water.
func _update_command_rows(phase: String) -> void:
	if painel == null:
		return
	var own := current >= 0 and golfers[current].own
	var rows: Array = [["ver_campo", "Ver o campo"]]
	if viewing:
		rows = [["mover", "Mover a câmera"], ["taco_anterior", "Girar à esquerda"], ["taco_proximo", "Girar à direita"],
			["roda", "Zoom"], ["ver_campo", "Voltar à tacada"]]
	elif own and phase == "mira":
		rows = [["tacada", "Começar a tacada"], ["esquerda", "Mirar à esquerda"], ["direita", "Mirar à direita"],
			["taco_anterior", "Taco anterior"], ["taco_proximo", "Próximo taco"], ["ver_campo", "Ver o campo"]]
		if String(golfers[current].ball.lie) == "agua":
			rows.push_front(["dropar", "Sair da água (+1)"])
		if chaos:
			rows.append_array([["especial", "Terremoto"], ["item", "Usar item"]])
	elif own and phase == "forca":
		rows = [["tacada", "Clique: definir a força"]]
	elif own and phase == "precisao":
		rows = [["tacada", "Clique na marca: precisão"], ["frente", "Segure: topspin"], ["tras", "Segure: backspin"],
			["esquerda", "Segure: curva à esquerda"], ["direita", "Segure: curva à direita"]]
	painel.set_rows(rows)

## Tabs of the F1 sheet: aiming, the swing, the free camera (and Caos).
func _command_tabs() -> Array:
	var tabs: Array = [
		{"title": "Mira", "color": GOLF_GREEN, "items": [["esquerda", "Mirar à esquerda"], ["direita", "Mirar à direita"],
			["taco_anterior", "Taco anterior"], ["taco_proximo", "Próximo taco"], ["tacada", "Começar a tacada"],
			["dropar", "Sair da água (+1)"], ["esc", "Pausa e controles"]]},
		{"title": "Swing", "color": VISUAL.YELLOW, "items": [["tacada", "3 cliques: começa, força, precisão"],
			["frente", "Segure: topspin"], ["tras", "Segure: backspin"], ["esquerda", "Curva à esquerda"],
			["direita", "Curva à direita"]]},
		{"title": "Câmera livre", "color": VISUAL.MINT, "items": [["ver_campo", "Abrir / voltar"], ["mover", "Mover"],
			["taco_anterior", "Girar à esquerda"], ["taco_proximo", "Girar à direita"], ["roda", "Zoom"]]},
	]
	if chaos:
		tabs.append({"title": "Caos", "color": VISUAL.CORAL, "items": [["especial", "Terremoto"], ["item", "Item: foguete, ímã, fantasma"]]})
	return tabs

func _build_pause_menu() -> void:
	var overlay := CanvasLayer.new()
	overlay.layer = 10
	add_child(overlay)
	pause_menu = PAUSE_SCENE.instantiate()
	pause_menu.set("sports_style", true)
	pause_menu.set("sport_label", "GOLFE")
	pause_menu.set("sport_color", GOLF_GREEN)
	pause_menu.set("pauses_tree", lan == null)
	pause_menu.set("leave_override", _back_to_menu)
	overlay.add_child(pause_menu)
	pause_menu.call("set_teams_available", false)
	pause_menu.call("set_controls_text", controls_text())
	pause_menu.call("set_key_sport", "golfe", func(): pause_menu.call("set_controls_text", controls_text()))
	InputPrompts.device_changed.connect(func(_id):
		if is_instance_valid(pause_menu): pause_menu.call("set_controls_text", controls_text()))
	painel = PainelComandos.make(self, "golfe")
	painel.accent = GOLF_GREEN
	painel.blocked = func(): return bool(pause_menu.call("is_open")) or presenting or state == "fim"
	painel.set_tabs(_command_tabs())

func _present_match() -> void:
	presenting = true
	var sides := [{"label": "VOCÊ", "color": COLORS[0], "athletes": []},
		{"label": "RIVAL" if golfers.size() == 2 else "RIVAIS", "color": COLORS[1], "athletes": []}]
	for g in golfers:
		sides[0 if g.own else 1].athletes.append({"look": g.look, "name": g.name,
			"tag": "VOCÊ" if g.own else ("CPU" if g.bot else "LAN"), "info": "NV %d" % int(PROGRESS.snapshot().level) if g.own else "",
			"stats": g.attr.base, "style": ATTR.style_name(String(g.attr.ficha.get("estilo", "")))})
	var details: Array = [("%d buracos" % round_holes) if round_holes != 1 else "1 buraco", COURSE.course_name(), "Par %d" % _course_par()]
	if chaos:
		details.push_front("MODO CAOS")
	var intro := VERSUS.play(self, {"sport": "golfe", "details": details,
		"teams": sides, "skippable": lan == null})
	await intro.finished
	presenting = false

# ------------------------------------------------------------------ água ---
## [param g]'s ball stays where it went in, floating: the next shot is from
## there (wild, see _splash()) or back where it was hit with a stroke more.
func _rest_in_water(g: Golfer) -> void:
	_ground_fx(g.ball.pos, "agua", 1.0)
	g.ball.state = "parada"
	g.ball.lie = "agua"
	g.ball.vel = Vector3.ZERO
	g.ball.pos.y = COURSE.water_surface(hole_data, g.ball.pos.x, g.ball.pos.z)
	if not race or g.own:
		var who := "VOCÊ" if g.own else g.name.to_upper()
		_show_message(KEYS.fill("golfe", "ÁGUA! %s · BATA DAQUI OU {dropar} PARA VOLTAR (+1)" % who) if g.own else "%s NA ÁGUA" % who, 2.2, VISUAL.MINT)

## Back from the water to where the ball was hit, one stroke more.
func _drop(g: Golfer) -> void:
	g.strokes += RULES.penalty()
	g.ball.pos = g.safe
	g.ball.state = "parada"
	g.ball.lie = String(ground.call(g.safe.x, g.safe.z).lie)
	g.club = RULES.best_club(_distance(g), g.ball.lie)
	_show_message("%s VOLTA · +%d" % ["VOCÊ" if g.own else g.name.to_upper(), RULES.penalty()], 1.4, VISUAL.CORAL)

## A shot from inside the water ([param launch]: RULES.shot()): weaker and
## thrown off line at random, and it always splashes up and out.
func _splash(g: Golfer, launch: Dictionary) -> Dictionary:
	if String(g.ball.lie) != "agua":
		return launch
	var water: Dictionary = RULES.tuning().get("agua", {})
	var span: Array = water.get("forca", [0.55, 1.0])
	var off := deg_to_rad(_rng.randf_range(-1.0, 1.0) * float(water.get("desvio", 25.0)))
	var keep := _rng.randf_range(float(span[0]), float(span[1]))
	var v: Vector3 = (launch.velocity as Vector3).rotated(Vector3.UP, off) * keep
	v.y = maxf(v.y, float(water.get("sobe", 6.0)))
	var out := launch.duplicate()
	out.velocity = v
	return out

## A bot in the water: near the cup a plain chip at it from there; farther,
## back with a stroke (then it plans as usual: {} returned).
func _bot_water(g: Golfer) -> Dictionary:
	if String(g.ball.lie) != "agua":
		return {}
	var distance := _distance(g)
	if distance > float(RULES.tuning().get("agua", {}).get("bot_perto", 45.0)):
		_drop(g)
		return {}
	var club := RULES.best_club(distance, "agua")
	var reach := float(RULES.club(club).distancia) * float(RULES.lie_info("agua").get("forca", 1.0))
	var pin := COURSE.pin(hole_data)
	var toward := Vector3(pin.x - g.ball.pos.x, 0, pin.z - g.ball.pos.z).normalized()
	return {"club": club, "aim": toward, "power": clampf(distance / maxf(reach, 1.0), 0.15, 1.0), "accuracy": 0.0}

# ---------------------------------------------------------------- corrida ---
## The step of this screen's swing: the round's state, or in a race the
## local golfer's own.
func _phase() -> String:
	if race and state == "corrida" and current >= 0:
		return golfers[current].race_phase
	return state

## Whether a bot plays [param g] here (bots, and this screen's golfer on
## autoplay).
func _race_bot(g: Golfer) -> bool:
	return g.bot or (g.own and autoplay)

## The race starts on the hole: everyone gets ready at once; this screen
## follows its own golfer.
func _race_begin() -> void:
	state = "corrida"
	state_time = 0.0
	current = golfers.find(own_golfer())
	for g in golfers:
		g.race_phase = "espera"
		g.race_t = RACE.reaction(_rng) if _race_bot(g) else 0.0
	_landing_marker.visible = false

## One frame of the race: each golfer's swing, every ball moving, the
## deadline, then the end of the hole.
func _race_frame(dt: float) -> void:
	_race_plans()
	for g in golfers:
		if g.holed:
			continue
		g.race_t += dt if g.race_phase != "espera" else -dt
		match g.race_phase:
			"espera":
				if g.race_t <= 0.0 and not g.ball.moving() and not _rides.any(func(r: Dictionary) -> bool: return r.g == g):
					_race_ready(g)
			"mira":
				if _race_bot(g):
					if not g.race_plan.is_empty() and g.race_t > 0.4:
						_race_bot_swing(g)
					elif g.race_plan.is_empty() and _plan_for != g and not _race_queue.has(g):
						# (A person who left the room: the bot takes over.)
						_race_queue.append(g)
				else:
					_race_aim(g, dt)
			"forca":
				g.race_spin = _race_spin(g)
				g.race_mark = minf(1.0, g.race_mark + dt * _meter_speed())
				if g.race_mark >= 1.0:
					g.race_power = 1.0
					g.race_phase = "precisao"
					if g.own:
						_update_landing_marker()
			"precisao":
				g.race_spin = _race_spin(g)
				g.race_mark -= dt * _meter_speed() * 1.3
				var limit := float(RULES.tuning().get("medidor", {}).get("erro_max", 0.13))
				if g.race_mark < -limit - 0.02:
					_race_swing(g, RULES.swing(g.race_power, null, _card(g).tecnica))
			"tacada":
				g.race_contact -= dt
				if g.race_contact <= 0.0 and not g.race_pending.is_empty():
					var launch := g.race_pending
					g.race_pending = {}
					_launch_ball(g, launch)
					g.race_phase = "voo"
	_race_balls(dt)
	if _race_left < INF:
		_race_left -= dt
		if _race_left <= 0.0:
			for g in golfers:
				if not g.holed:
					g.holed = true
					g.race_phase = ""
			_show_message("TEMPO!", 1.6, VISUAL.CORAL)
	var me := golfers[current]
	aim = me.race_aim
	mark = me.race_mark
	power_mark = me.race_power
	_race_camera(dt)
	if golfers.all(func(g: Golfer) -> bool: return g.holed and not g.ball.moving()) and _rides.is_empty():
		_landing_marker.visible = false
		_end_hole()

## The camera of this screen's golfer: its ball in the air, its aim, or the
## whole hole once it is in.
func _race_camera(dt: float) -> void:
	var me := golfers[current]
	if viewing:
		_free_camera(dt)
	elif me.holed:
		_overview_camera(dt)
	elif me.race_phase in ["voo", "empurrada"]:
		_flight_camera(dt)
	else:
		_aim_camera(dt)

## Every ball moving, stepped together (with the knocks and the Terremoto
## in the Caos); a shot that comes to rest is played out for its golfer.
func _race_balls(dt: float) -> void:
	var steps := maxi(1, int(ceil(dt / BALL.DT)))
	var pin := COURSE.pin(hole_data)
	var hits: Array = golfers.map(func(g: Golfer) -> int: return g.ball.run_over)
	var landed: Array = golfers.map(func(g: Golfer) -> int: return g.ball.bounces)
	for i in steps:
		for g in golfers:
			if g.ball.moving():
				var blowing: Vector3 = g.ball.get_meta("wind", Vector3.ZERO) if g.race_phase == "voo" else Vector3.ZERO
				g.ball.step(dt / steps, blowing, ground, pin)
		if chaos:
			_knock_balls()
			for g in golfers:
				if g.ball.stuck and not g.quaked and g.race_phase == "voo":
					g.quaked = true
					_quake(g)
	for k in golfers.size():
		if int(landed[k]) == 0 and golfers[k].ball.bounces > 0:
			_ground_fx(golfers[k].ball.pos, String(golfers[k].ball.lie), 0.7)
	if chaos:
		for k in golfers.size():
			if golfers[k].ball.run_over > int(hits[k]):
				_show_message("ATROPELOU A BOLA!", 1.4, VISUAL.CORAL)
		_take_boxes()
	for g in golfers:
		if g.ball.moving():
			continue
		if _knocked.has(g):
			_knocked.erase(g)
			_knocked_stopped(g)
		elif g.race_phase == "voo":
			_ball_stopped(g)
			if g.holed and String(g.ball.state) == "buraco":
				_race_arrive(g)
			if chaos:
				_capybaras(g)
			_race_rest(g)

## [param g] is in the cup: its place, and the clock starts for the rest.
func _race_arrive(g: Golfer) -> void:
	if g.race_place > 0:
		return
	_race_arrived += 1
	g.race_place = _race_arrived
	_show_message("%s CHEGOU EM %dº · +%d" % ["VOCÊ" if g.own else g.name.to_upper(), g.race_place, RACE.points_for(g.race_place)], 1.8, VISUAL.YELLOW)
	if _race_left == INF:
		_race_left = RACE.deadline()

## After a shot (or a knock): a pause, then the next shot.
func _race_rest(g: Golfer) -> void:
	g.race_phase = "espera" if not g.holed else ""
	g.race_t = RACE.reaction(_rng) if _race_bot(g) else RACE.pause()
	g.race_plan = {}
	if g.own:
		_landing_marker.visible = false

## [param g]'s ball is at rest: it lines up its next shot (a bot asks for a
## plan; the hurricane blows anew).
func _race_ready(g: Golfer) -> void:
	g.race_phase = "mira"
	g.race_t = 0.0
	g.race_held = 0.0
	g.race_mark = 0.0
	g.race_power = 0.0
	g.race_spin = Vector2.ZERO
	g.race_plan = {}
	g.race_aim = start_aim(hole_data, g.ball.pos)
	g.club = RULES.best_club(_distance(g), g.ball.lie)
	g.shot_item = ""
	if chaos:
		g.ball.mods = _shot_mods(g)
		if chaos_card == "furacao":
			wind = RULES.wind(_rng) * CHAOS.wind_scale(chaos_card)
	_place_racer(g)
	if _race_bot(g):
		var splash := _bot_water(g)
		if not splash.is_empty():
			g.race_plan = splash
			g.race_aim = splash.aim
			g.club = int(splash.club)
			_place_racer(g)
		elif not _race_queue.has(g):
			_race_queue.append(g)
	elif g.own:
		aim = g.race_aim
		_update_landing_marker()

## The bots' plans, one at a time on a worker thread (they share caches).
func _race_plans() -> void:
	if _plan_task >= 0:
		if not WorkerThreadPool.is_task_completed(_plan_task):
			return
		_finish_plan_task()
		var g := _plan_for
		_plan_for = null
		if g != null and g.race_phase == "mira" and not g.ball.moving() and not _plan_out.is_empty():
			g.race_plan = _plan_out
			g.race_aim = _plan_out.aim
			g.club = int(_plan_out.club)
			g.race_t = 0.0
			_place_racer(g)
	while _plan_task < 0 and not _race_queue.is_empty():
		var g: Golfer = _race_queue.pop_front()
		if g.race_phase != "mira" or g.holed:
			continue
		g.try_roof = chaos and _roof_cup.is_finite() and _rng.randf() < float(CHAOS.tuning().get("telhado", {}).get("bot", 0.35))
		if chaos:
			_bot_item(g)
		_plan_out = {}
		_plan_for = g
		_plan_task = WorkerThreadPool.add_task(func(): _plan_out = _plan_shot(g), true, "plano do bot do golfe (corrida)")

## A bot swings its plan (with the Terremoto when it would hit someone).
func _race_bot_swing(g: Golfer) -> void:
	var plan := g.race_plan
	if chaos and g.energy >= 1.0 and bool(CHAOS.tuning().get("bot_terremoto", true)):
		g.armed = _quake_would_hit(g, float(plan.power), g.race_aim)
	g.race_power = float(plan.power)
	_race_swing(g, RULES.swing(g.race_power, float(plan.accuracy), _card(g).tecnica))

## A person's aim in a race: this screen's stick or a LAN guest's.
func _race_aim(g: Golfer, dt: float) -> void:
	if g.own and viewing:
		return
	var turn := _race_axis(g).x
	if absf(turn) <= 0.1:
		g.race_held = 0.0
		return
	g.race_held += dt
	g.race_aim = g.race_aim.rotated(Vector3.UP, -turn * aim_rate(g.race_held, String(g.ball.lie) == "green") * dt).normalized()
	_place_racer(g)
	if g.own:
		aim = g.race_aim
		_marker_age += dt
		if _marker_age >= MARKER_EVERY:
			_marker_age = 0.0
			_update_landing_marker()

func _race_axis(g: Golfer) -> Vector2:
	if g.own and not autoplay:
		return KEYS.move("golfe")
	if g.person and lan != null:
		var data: Dictionary = lan.call("input_for", g.seat)
		return data.get("axis", Vector2.ZERO)
	return Vector2.ZERO

func _race_spin(g: Golfer) -> Vector2:
	var held := _race_axis(g)
	return Vector2(clampf(held.x, -1, 1), clampf(-held.y, -1, 1))

## A press of [param g] in a race ([param seen_mark]: a LAN guest's meter).
func _press_race(g: Golfer, command: String, seen_mark := NAN) -> void:
	if state != "corrida" or g.holed:
		return
	var at := g.race_mark
	if is_finite(seen_mark) and absf(seen_mark - g.race_mark) <= MARK_TOLERANCE:
		at = clampf(seen_mark, -1.0, 1.0)
	match command:
		"tacada":
			match g.race_phase:
				"mira":
					if g.own:
						viewing = false
					g.race_phase = "forca"
					g.race_mark = 0.0
				"forca":
					g.race_power = clampf(at, 0.0, 1.0)
					g.race_mark = g.race_power
					g.race_phase = "precisao"
					if g.own:
						_update_landing_marker()
				"precisao":
					_race_swing(g, RULES.swing(g.race_power, at, _card(g).tecnica))
		"cancelar":
			if g.race_phase in ["forca", "precisao"]:
				g.race_phase = "mira"
				g.race_mark = 0.0
				if g.own:
					_update_landing_marker()
		"taco_proximo", "taco_anterior":
			if g.race_phase == "mira":
				g.club = RULES.cycle(g.club, 1 if command == "taco_proximo" else -1, g.ball.lie)
				if g.own:
					_update_landing_marker()
		"dropar":
			if g.race_phase == "mira" and String(g.ball.lie) == "agua":
				_drop(g)
				g.race_aim = start_aim(hole_data, g.ball.pos)
				_place_racer(g)
				if g.own:
					aim = g.race_aim
					_update_landing_marker()
		"item":
			if chaos and g.race_phase == "mira" and g.item != "":
				g.item_armed = not g.item_armed
				g.ball.mods = _shot_mods(g)
				if g.own:
					_update_landing_marker()
					_show_message("%s %s" % [CHAOS.ITEM_NAMES[g.item], "PRONTO" if g.item_armed else "GUARDADO"], 1.0, VISUAL.MINT if g.item_armed else VISUAL.MUTED)
		"especial":
			if chaos and g.race_phase == "mira" and g.energy >= 1.0:
				g.armed = not g.armed
				if g.own:
					_update_landing_marker()
					_show_message("TERREMOTO ARMADO" if g.armed else "TERREMOTO GUARDADO", 1.0, VISUAL.CORAL if g.armed else VISUAL.MUTED)

## [param g] swings with [param result] (RULES.swing()): the ball leaves at
## the club's contact.
func _race_swing(g: Golfer, result: Dictionary) -> void:
	g.last_perfect = bool(result.get("perfect", false))
	var launch := _splash(g, RULES.shot(g.club, result, g.race_aim, g.ball.lie, g.race_spin, _card(g)))
	launch.wind = RULES.felt_wind(wind, float(_card(g).folego))
	g.race_pending = launch
	var putting := String(RULES.club(g.club).id) == RULES.PUTTER
	g.anim = "golfe_putt" if putting else "golfe_swing"
	g.anim_t = 0.0
	g.swing_target = _club_ball_target(g.ball.pos, g.ball.lie, g.race_aim, 0.035)
	g.race_contact = float(MOVES.CONTACT.get(g.anim, 0.5)) * (0.9 if putting else 1.15)
	g.race_phase = "tacada"
	if g.own:
		_landing_marker.visible = false
		if result.get("perfect", false):
			_show_message("PERFEITA!", 0.9, VISUAL.YELLOW)
		elif result.get("missed", false):
			_show_message("ERROU A BATIDA", 0.9, VISUAL.CORAL)

## [param g] stands at its own ball, facing its own aim.
func _place_racer(g: Golfer) -> void:
	var direction := g.race_aim
	direction.y = 0.0
	direction = direction.normalized() if direction.length() > 0.01 else Vector3.FORWARD
	var front := direction.cross(Vector3.UP)
	var spot := g.ball.pos - front * 0.62
	spot.y = float(ground.call(spot.x, spot.z).h)
	g.node.position = spot
	g.node.rotation.y = atan2(front.x, front.z)
	g.node.visible = not g.holed
	if g.anim not in ["golfe_swing", "golfe_putt"]:
		g.anim = "golfe_postura"
		g.anim_t = 0.0
	_enforce_golfer_separation()


# ------------------------------------------------------------------- caos ---
## The ground's answer at high tide: a bunker is water.
static func _tide(answer: Dictionary, tide: bool) -> Dictionary:
	if not tide or String(answer.get("lie", "")) != "bunker":
		return answer
	var wet := answer.duplicate()
	wet.lie = "agua"
	return wet

## What [param g]'s ball plays under now: the card, the traffic and the
## item armed for the next shot.
func _shot_mods(g: Golfer) -> Dictionary:
	var mods := CHAOS.ball_mods(chaos_card).duplicate(true)
	mods.merge(CHAOS.traffic_mods())
	if _roof_cup.is_finite():
		mods["cups"] = [_roof_cup]
	if g.item_armed:
		mods.merge(CHAOS.item_mods(g.item))
	return mods

## The card's look on the hole: water over the bunkers at high tide (and,
## with [param on_map], on the map). Also called on a LAN guest when the
## host's card arrives.
func _apply_card_look(on_map := true) -> void:
	if hole_node == null:
		return
	for child in hole_node.get_children():
		if String(child.name).begins_with("Mare"):
			child.queue_free()
	var tide := chaos_card == "mare"
	_card_hole = -1
	if tide:
		_flood_bunkers()
	if _map != null and on_map:
		_map.set("tide", tide)
		_map.call("set_hole", hole_data)
		_map.set("boxes", _box_spots())
		_map.set("roof_cup", _roof_cup)

## The item boxes of the hole: a spinning "?" cube over each spot.
func _build_boxes() -> void:
	_boxes.clear()
	var paint := StandardMaterial3D.new()
	paint.albedo_color = VISUAL.YELLOW
	paint.emission_enabled = true
	paint.emission = VISUAL.YELLOW
	paint.emission_energy_multiplier = 0.35
	for spot in CHAOS.boxes(hole_data):
		var p: Vector2 = spot
		var y := float(COURSE.query(hole_data, p.x, p.y).h)
		var node := MeshInstance3D.new()
		node.name = "Caixa"
		var cube := BoxMesh.new()
		cube.size = Vector3.ONE * 1.1
		node.mesh = cube
		node.material_override = paint
		node.position = Vector3(p.x, y + 0.8, p.y)
		for side in 4:
			var mark := Label3D.new()
			mark.text = "?"
			mark.font_size = 96
			mark.outline_size = 18
			VISUAL.world_label(mark, VISUAL.NIGHT)
			mark.outline_modulate = VISUAL.CREAM
			var normal := Vector3.FORWARD.rotated(Vector3.UP, side * PI * 0.5)
			mark.position = normal * 0.56
			mark.rotation.y = side * PI * 0.5 + PI
			node.add_child(mark)
		hole_node.add_child(node)
		_boxes.append({"p": p, "y": y, "taken": false, "node": node})

## The boxes still standing (for the mini map).
func _box_spots() -> Array:
	var spots: Array = []
	for box in _boxes:
		if not box.taken:
			spots.append(Vector3(box.p.x, 0, box.p.y))
	return spots

## A box a ball rolls, rests or flies low by goes to the ball's owner (one
## item each: with one kept, the box stays).
func _take_boxes() -> void:
	for g in golfers:
		if g.holed or g.item != "" or String(g.ball.state) not in ["voo", "rolando", "parada"]:
			continue
		for box in _boxes:
			if box.taken or not CHAOS.takes_box(g.ball.pos, box.p, float(box.y)):
				continue
			box.taken = true
			(box.node as Node3D).visible = false
			g.item = CHAOS.draw_item(_rng)
			_show_message("%s PEGOU: %s" % ["VOCÊ" if g.own else g.name.to_upper(), CHAOS.ITEM_NAMES[g.item]], 1.6, VISUAL.MINT)
			_sound(SOUND_CHEER, -10.0, 1.1)
			if _map != null:
				_map.set("boxes", _box_spots())
			break

## Which boxes are gone (LAN), and showing a host's list on a guest.
func boxes_taken() -> Array:
	return _boxes.map(func(box: Dictionary) -> bool: return bool(box.taken))

func show_boxes_taken(taken: Array) -> void:
	if taken.size() != _boxes.size():
		return
	for i in _boxes.size():
		_boxes[i].taken = bool(taken[i])
		(_boxes[i].node as Node3D).visible = not bool(taken[i])
	if _map != null:
		_map.set("boxes", _box_spots())

## After a shot (or while rolling slowly): balls near a capybara are taken for
## a ride (in a race, only [param only]'s: the others may be lining up a shot).
func _capybaras(only: Golfer = null) -> void:
	for g in golfers:
		if only != null and g != only:
			continue
		if g.holed or _rides.any(func(r: Dictionary) -> bool: return r.g == g):
			continue
		if g.ball.moving() and not (String(g.ball.state) == "rolando" and g.ball.vel.length() < 4.5):
			continue
		var k := CHAOS.capybara_near(hole_data, g.ball.pos, COURSE.clock)
		if k < 0:
			continue
		g.ball.vel = Vector3.ZERO
		g.ball.state = "parada"
		_rides.append({"g": g, "k": k, "until": COURSE.clock + CHAOS.ride_time(), "from": g.ball.pos})
		_show_message("A CAPIVARA LEVOU A BOLA DE %s!" % ("VOCÊ" if g.own else g.name.to_upper()), 1.8, VISUAL.YELLOW)

## The balls riding capybaras: on their backs, then dropped where they are
## (back where they were taken if that is water or out).
func _ride() -> void:
	for ride in _rides.duplicate():
		var g: Golfer = ride.g
		var now := COURSE.mover_at(hole_data, int(ride.k), COURSE.clock)
		var p: Vector2 = now.p
		var y := float(ground.call(p.x, p.y).h)
		g.ball.pos = Vector3(p.x, y + 0.95, p.y)
		if COURSE.clock < float(ride.until):
			continue
		_rides.erase(ride)
		var drop := p - (now.dir as Vector2) * 1.4
		var below: Dictionary = ground.call(drop.x, drop.y)
		g.ball.state = "parada"
		g.ball.vel = Vector3.ZERO
		if String(below.lie) in ["agua", "fora"]:
			g.ball.pos = ride.from
			g.ball.lie = String(ground.call(g.ball.pos.x, g.ball.pos.z).lie)
			_show_message("A CAPIVARA DESISTIU", 1.2, VISUAL.MUTED)
		else:
			g.ball.pos = Vector3(drop.x, float(below.h), drop.y)
			g.ball.lie = String(below.lie)

## A bot's item: the magnet on the green, the rocket when the hole is out of
## reach, the ghost when a tree or a building stands on the line.
func _bot_item(g: Golfer) -> void:
	if g.item == "":
		return
	var lie := String(g.ball.lie)
	var distance := _distance(g)
	var club := RULES.best_club(distance, lie)
	var reach := float(RULES.club(club).distancia) * float(RULES.lie_info(lie).get("forca", 1.0))
	var use := false
	match g.item:
		"ima":
			use = lie == "green" and distance > 3.0
		"foguete":
			use = lie != "green" and distance > reach * 1.1
		"fantasma":
			use = lie != "green" and _blocked(g.ball.pos, COURSE.pin(hole_data), minf(distance, reach))
	if use:
		g.item_armed = true
		g.ball.mods = _shot_mods(g)
		_show_message("%s USOU: %s" % [g.name.to_upper(), CHAOS.ITEM_NAMES[g.item]], 1.2, VISUAL.MINT)

## Whether something solid stands on the line from [param from] toward
## [param to] within [param reach] m.
func _blocked(from: Vector3, to: Vector3, reach: float) -> bool:
	var way := Vector2(to.x - from.x, to.z - from.z).normalized()
	var walked := 4.0
	while walked < reach:
		var p := Vector2(from.x, from.z) + way * walked
		if ground_still.call(p.x, p.y).has("solid"):
			return true
		walked += 3.0
	return false

## The look of [param g]'s ball with an item: see-through as a ghost, a
## trail of fire behind a rocket.
func _item_look(g: Golfer) -> void:
	var ghost := (g.shot_item == "fantasma" and g.ball.moving()) or (g.item_armed and g.item == "fantasma")
	g.ball_mesh.transparency = 0.6 if ghost else 0.0
	var fire := g.shot_item == "foguete" and String(g.ball.state) == "voo"
	if fire and g.trail == null:
		g.trail = CPUParticles3D.new()
		g.trail.local_coords = false
		g.trail.amount = 48
		g.trail.lifetime = 0.45
		g.trail.direction = Vector3.UP
		g.trail.spread = 25.0
		g.trail.initial_velocity_min = 0.3
		g.trail.initial_velocity_max = 1.2
		g.trail.gravity = Vector3.ZERO
		g.trail.scale_amount_min = 0.12
		g.trail.scale_amount_max = 0.3
		var spark := SphereMesh.new()
		spark.radius = 0.5
		spark.height = 1.0
		spark.radial_segments = 6
		spark.rings = 3
		var glow := StandardMaterial3D.new()
		glow.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		glow.vertex_color_use_as_albedo = true
		spark.material = glow
		g.trail.mesh = spark
		var ramp := Gradient.new()
		ramp.set_color(0, Color("#fff1a8"))
		ramp.set_color(1, Color("#ff5a2a", 0.0))
		g.trail.color_ramp = ramp
		g.ball_mesh.add_child(g.trail)
	if g.trail != null:
		g.trail.emitting = fire

## Deals the hole's card: it flips in, big in the middle of the screen,
## stays a moment, then shrinks under the score panel for the rest of the
## hole.
func _deal_card() -> void:
	if _card_view == null:
		return
	_card_hole = hole_index
	if _card_tween != null:
		_card_tween.kill()
	var view := _hud.size
	var full: Vector2 = CARD_VIEW.CARD_SIZE
	var pivot := full * 0.5
	_card_view.card = chaos_card
	_card_view.visible = true
	_card_view.position = Vector2(view.x * 0.5 - pivot.x, view.y * 0.5 - 140.0)
	_card_view.scale = Vector2(0.02, 1.0)
	_card_view.modulate.a = 1.0
	# Tucked under the score panel: its top-left corner there once small
	# (a scaled Control shows at position + pivot * (1 - scale)).
	var corner := Vector2(_top_panel.position.x, _top_panel.get_rect().end.y + 10.0)
	var tucked := corner - pivot * (1.0 - CARD_SMALL)
	_card_tween = create_tween()
	_card_tween.tween_property(_card_view, "scale", Vector2.ONE * CARD_BIG, 0.35).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_card_tween.tween_interval(CARD_HOLD)
	_card_tween.tween_property(_card_view, "position", tucked, 0.5).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	_card_tween.parallel().tween_property(_card_view, "scale", Vector2.ONE * CARD_SMALL, 0.5).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	_sound(SOUND_BOUNCE, -6.0, 1.6)

## The ground's name for the HUD with what it costs: "AREIA · força 55% ·
## erro ×2".
static func ground_text(lie: String) -> String:
	var info := RULES.lie_info(lie)
	var text := String(GROUND_NAMES.get(lie, lie.capitalize())).to_upper()
	var force := float(info.get("forca", 1.0))
	var error := float(info.get("erro", 1.0))
	if force < 0.999:
		text += " · força %d%%" % roundi(force * 100.0)
	if error > 1.001:
		text += (" · erro ×%.1f" % error).replace(".", ",")
	return text

## The tint of a ground on the HUD (the Recanto palette): grass green for
## the cut grass, yellow for sand, mint for water, coral for mud, muted for
## the paved and the wild.
static func ground_tint(lie: String) -> Color:
	match lie:
		"bunker", "duna":
			return VISUAL.YELLOW
		"agua":
			return VISUAL.MINT
		"lama":
			return VISUAL.CORAL
		"rough", "mato", "calcada", "telhado":
			return VISUAL.MUTED
	return GOLF_GREEN

## What a shot or a landing on [param lie] throws up at [param at] and how
## it sounds ([param power]: 1 a full shot, less a landing or a putt).
func _ground_fx(at: Vector3, lie: String, power: float) -> void:
	if is_lan_host():
		lan.call("broadcast_event", "terreno", [at, lie, power])
	var feel: Dictionary = GROUND_FEEL.get(lie, GROUND_FEEL.fairway)
	var sound: Array = feel.sound
	_sound(GROUND_SOUNDS[sound[0]], float(sound[1]) + linear_to_db(clampf(power, 0.2, 1.0)), float(sound[2]))
	var amount := roundi(float(feel.amount) * power)
	if amount < 2 or DisplayServer.get_name() == "headless":
		return
	var spray := CPUParticles3D.new()
	spray.one_shot = true
	spray.explosiveness = 0.92
	spray.amount = amount
	spray.lifetime = 0.9
	spray.local_coords = false
	spray.direction = Vector3.UP
	spray.spread = 55.0
	var splash := lie == "agua"
	spray.initial_velocity_min = 1.5 * power + (1.5 if splash else 0.0)
	spray.initial_velocity_max = 4.5 * power + (3.0 if splash else 0.0)
	spray.gravity = Vector3(0, -9.8, 0)
	spray.scale_amount_min = 0.05
	spray.scale_amount_max = 0.12 if lie in ["bunker", "duna", "agua"] else 0.09
	spray.color = feel.spray
	var bit := BoxMesh.new()
	bit.size = Vector3.ONE * 0.5
	var paint := StandardMaterial3D.new()
	paint.vertex_color_use_as_albedo = true
	paint.roughness = 0.9
	bit.material = paint
	spray.mesh = bit
	spray.position = at + Vector3.UP * 0.05
	if not splash:
		spray.position.y = _visible_ball_center(at, lie).y - BALL_SHOWN + 0.05
	add_child(spray)
	spray.emitting = true
	get_tree().create_timer(spray.lifetime + 0.4).timeout.connect(spray.queue_free)

## High tide: water over every bunker of the hole.
func _flood_bunkers() -> void:
	var water := StandardMaterial3D.new()
	water.albedo_color = Color("#3f8fc0", 0.86)
	water.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	water.roughness = 0.08
	water.metallic_specular = 0.8
	for bunker in hole_data.get("bunkers", []):
		var c: Vector2 = bunker[0]
		var disc := MeshInstance3D.new()
		disc.name = "Mare"
		var shape := CylinderMesh.new()
		shape.top_radius = float(bunker[1]) * 1.08
		shape.bottom_radius = shape.top_radius
		shape.height = 0.06
		shape.radial_segments = 32
		disc.mesh = shape
		disc.material_override = water
		disc.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		disc.position = Vector3(c.x, float(COURSE.query(hole_data, c.x, c.y).h) + 0.18, c.y)
		hole_node.add_child(disc)

## Strokes [param g] is behind the leader (0 when leading).
func _behind(g: Golfer) -> int:
	var best := 999999
	for other in golfers:
		best = mini(best, other.total())
	return maxi(0, g.total() - best)

func _gain(g: Golfer, kind: String) -> void:
	g.energy = minf(1.0, g.energy + CHAOS.energy_gain(CHAOS.energy_base(kind), _behind(g)))

## Every moving ball against every ball at rest of someone else still on
## the hole (not the one who swung): a touch knocks it away.
func _knock_balls() -> void:
	# Turns: the shooter's ball and the knocked ones; the race: every ball
	# in the air or rolling (each golfer's shot is depth 0).
	var shooter: Golfer = golfers[current] if not race and current >= 0 else null
	var movers: Array[Golfer] = []
	if race:
		for g in golfers:
			if g.ball.moving():
				movers.append(g)
	else:
		movers.append(shooter)
		movers.append_array(_knocked)
	for mover in movers:
		if not mover.ball.moving():
			continue
		var depth := 0 if (mover == shooter or (race and not _knocked.has(mover))) else mover.push_depth
		if depth >= CHAOS.chain() or mover.ball.mods.has("fantasma"):
			continue
		for rest in golfers:
			if rest == mover or rest == shooter or rest.holed or String(rest.ball.state) != "parada":
				continue
			var hit := CHAOS.collide(mover.ball.pos, mover.ball.vel, rest.ball.pos)
			if hit.is_empty():
				continue
			var kept: Vector3 = hit.moving
			mover.ball.vel = Vector3(kept.x, mover.ball.vel.y, kept.z)
			_knock(rest, hit.rest, depth + 1)
			_show_message("BATEU NA BOLA DE %s!" % rest.name.to_upper(), 1.2, VISUAL.YELLOW)
			_sound(SOUND_BOUNCE, -2.0, 1.5)

## Sends [param g]'s resting ball off at [param velocity] (knocked or
## thrown by the wave); it then plays out with the shot.
func _knock(g: Golfer, velocity: Vector3, depth: int) -> void:
	if g.push_from == Vector3.INF:
		g.push_from = g.ball.pos
	g.push_depth = depth
	g.ball.sticky = false
	if race:
		# Its swing (if any) is off: it plays again once the ball stops.
		g.race_phase = "empurrada"
		g.race_pending = {}
		g.anim = "golfe_postura"
	g.ball.launch(g.ball.pos + Vector3.UP * 0.02, velocity, 0.0, 0.0, 1.0)
	if not _knocked.has(g):
		_knocked.append(g)
	_gain(g, "consolo")

## The Terremoto: [param g]'s ball stuck where it landed; every ball at
## rest of the others within reach is thrown away from it.
func _quake(g: Golfer) -> void:
	_quaked = true
	var centre: Vector3 = g.ball.pos
	for other in golfers:
		if other == g or other.holed or String(other.ball.state) != "parada":
			continue
		var push := CHAOS.quake_velocity(centre, other.ball.pos)
		if push.is_finite():
			_knock(other, push, 1)
	_show_message("TERREMOTO!", 1.6, VISUAL.CORAL)
	_sound(SOUND_BOOM, 0.0, 0.8)
	_shake = 0.7
	_quake_fx(centre)
	if is_lan_host():
		lan.call("broadcast_event", "terremoto", [centre])

## The wave on the ground: a ring growing to the Terremoto's reach, fading.
func _quake_fx(centre: Vector3) -> void:
	var ring := MeshInstance3D.new()
	var shape := TorusMesh.new()
	shape.inner_radius = 0.86
	shape.outer_radius = 1.0
	shape.rings = 48
	ring.mesh = shape
	var glow := StandardMaterial3D.new()
	glow.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	glow.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	glow.albedo_color = Color(VISUAL.CORAL, 0.9)
	ring.material_override = glow
	ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	ring.position = centre + Vector3.UP * 0.25
	ring.scale = Vector3(0.5, 0.6, 0.5)
	add_child(ring)
	var reach := CHAOS.quake_radius()
	var tween := create_tween().set_parallel()
	tween.tween_property(ring, "scale", Vector3(reach, 1.2, reach), 0.55).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
	tween.tween_property(glow, "albedo_color:a", 0.0, 0.75)
	tween.chain().tween_callback(ring.queue_free)

## A knocked ball comes to rest: the plain rules, for its owner (water or
## out: +1 and back where it was; in the cup: holed).
func _knocked_stopped(g: Golfer) -> void:
	match String(g.ball.state):
		"buraco":
			g.holed = true
			if not (_roof_cup.is_finite() and g.ball.pos.distance_to(_roof_cup) < 1.0):
				g.ball.pos = COURSE.pin(hole_data)
			_show_message("A BOLA DE %s CAIU NO BURACO!" % g.name.to_upper(), 1.8, VISUAL.YELLOW)
		"agua":
			# Back from the water it would go where it was knocked from.
			g.safe = g.push_from
			_rest_in_water(g)
		"fora":
			g.strokes += RULES.penalty()
			_show_message("BOLA DE %s · FORA · +%d" % [g.name.to_upper(), RULES.penalty()], 1.8, VISUAL.CORAL)
			g.ball.pos = g.push_from
			g.ball.state = "parada"
			g.ball.lie = String(ground.call(g.ball.pos.x, g.ball.pos.z).lie)
		_:
			g.ball.state = "parada"
	g.ball.vel = Vector3.ZERO
	g.push_from = Vector3.INF
	g.push_depth = 0
	if race:
		if g.holed and String(g.ball.state) == "buraco":
			_race_arrive(g)
		_race_rest(g)
	if not g.holed and g.strokes >= RULES.max_strokes():
		g.holed = true

## After [param g]'s shot is played out: energy for a good shot, and the
## bomb going off when its fuse is spent.
func _chaos_after_shot(g: Golfer) -> void:
	if g.last_perfect:
		_gain(g, "perfeita")
	if String(g.ball.state) == "parada" and String(g.ball.lie) in ["fairway", "green"]:
		_gain(g, "bom_lugar")
	# The bomb, once a hole (never past the stroke limit: then the ball is
	# picked up).
	if chaos_card == "bomba" and not g.holed and not g.bombed and g.fuse >= CHAOS.fuse(int(hole_data.par)) and g.strokes < RULES.max_strokes():
		g.bombed = true
		_quake_fx(g.ball.pos)
		_shake = 0.5
		_sound(SOUND_BOOM, -2.0)
		# Back where the last swing was played from (the tee was too harsh
		# on a par 5: nobody finished), one stroke more.
		g.strokes += RULES.penalty()
		g.ball.pos = g.safe
		g.ball.state = "parada"
		g.ball.lie = String(ground.call(g.safe.x, g.safe.z).lie)
		g.fuse = 0
		_show_message("BUM! · %s VOLTA PARA ONDE BATEU · +%d" % ["VOCÊ" if g.own else g.name.to_upper(), RULES.penalty()], 2.0, VISUAL.CORAL)

## Whether [param g]'s planned shot (aim and club now, [param power]) would
## land within the Terremoto's reach of someone else's ball at rest.
func _quake_would_hit(g: Golfer, power: float, toward := Vector3.ZERO) -> bool:
	var felt := RULES.felt_wind(wind, float(_card(g).folego))
	var ball := _simulate_ball(g, g.club, aim if toward == Vector3.ZERO else toward, power, felt, _card(g))
	var landed: Vector3 = ball.landed_at if ball.landed_at != Vector3.INF else ball.pos
	for other in golfers:
		if other != g and not other.holed and Vector2(other.ball.pos.x - landed.x, other.ball.pos.z - landed.z).length() < CHAOS.quake_radius() * 0.9:
			return true
	return false

## The card, the fuse and this screen's Terremoto energy.
func _update_chaos_hud() -> void:
	var you := own_golfer()
	# The card itself is on screen (the small card under this panel); only
	# the bomb's fuse is written here.
	var parts: Array[String] = []
	if chaos_card == "bomba":
		parts.append("BOMBA · já explodiu" if you.bombed else "BOMBA · pavio %d/%d" % [you.fuse, CHAOS.fuse(int(hole_data.par))])
	if _roof_cup.is_finite():
		parts.append("★ TELHADO: jogue por cima dos prédios")
	var text := "  ·  ".join(parts)
	_chaos_label.text = text
	_chaos_label.visible = not text.is_empty()
	var item_text := ""
	if you.item != "":
		item_text = KEYS.fill("golfe", "%s %s ({item})" % [CHAOS.ITEM_NAMES[you.item], "PRONTO" if you.item_armed else "·"]) + "   "
	if you.armed:
		_energy_label.text = item_text + "TERREMOTO ARMADO"
		_energy_label.add_theme_color_override("font_color", VISUAL.CORAL)
	elif you.energy >= 1.0:
		_energy_label.text = item_text + KEYS.fill("golfe", "TERREMOTO · PRONTO ({especial})")
		_energy_label.add_theme_color_override("font_color", VISUAL.YELLOW)
	else:
		_energy_label.text = item_text + "ESPECIAL %d%%" % roundi(you.energy * 100.0)
		_energy_label.add_theme_color_override("font_color", VISUAL.LAVENDER)

func _course_par() -> int:
	var par := 0
	for i in round_holes:
		par += int(COURSE.hole(i).par)
	return par


# ----------------------------------------------------------------- widgets ---
## The swing meter: the impact zone near the left, power to the right.
class Meter extends Control:
	var mark := 0.0
	var power := -1.0
	var active := false
	var zone := 0.02
	const LOW := -0.18

	func _x(v: float) -> float:
		return (v - LOW) / (1.0 - LOW) * size.x

	## The swing meter in the Recanto palette (docs/identidade-visual): a
	## rounded night track, the power scale from mint to the action yellow,
	## the miss side in coral, the perfect band in cream, the set power and
	## the moving mark as cream ticks outlined in night.
	func _draw() -> void:
		var h := size.y
		var bar := Rect2(0, h * 0.18, size.x, h * 0.64)
		var track := StyleBoxFlat.new()
		track.bg_color = VISUAL.NIGHT
		track.set_corner_radius_all(int(bar.size.y * 0.5))
		track.border_color = VISUAL.LINE
		track.set_border_width_all(2)
		draw_style_box(track, bar.grow(2.0))
		var steps := 30
		for i in steps:
			var v0 := float(i) / steps
			var v1 := float(i + 1) / steps
			var c := VISUAL.MINT.lerp(VISUAL.YELLOW, v0)
			draw_rect(Rect2(_x(v0), bar.position.y, _x(v1) - _x(v0), bar.size.y), c)
		draw_rect(Rect2(_x(LOW), bar.position.y, _x(-zone) - _x(LOW), bar.size.y), Color(VISUAL.CORAL, 0.7))
		# Impact zone: the perfect band around 0.
		draw_rect(Rect2(_x(-zone), 0, _x(zone) - _x(-zone), h), Color(VISUAL.CREAM, 0.9))
		if power >= 0.0:
			_tick(_x(power), VISUAL.CORAL)
		if active or power >= 0.0:
			_tick(_x(mark), VISUAL.CREAM)

	func _tick(x: float, color: Color) -> void:
		draw_rect(Rect2(x - 4, -1, 8, size.y + 2), VISUAL.NIGHT)
		draw_rect(Rect2(x - 2, 0, 4, size.y), color)

## The wind: an arrow turned as seen from the camera, longer when stronger.
class WindArrow extends Control:
	var angle := 0.0
	var strength := 0.0

	func _draw() -> void:
		var c := size * 0.5
		var r := minf(size.x, size.y) * 0.45
		draw_circle(c, r, VISUAL.NIGHT)
		draw_arc(c, r, 0, TAU, 32, VISUAL.LINE, 3.0, true)
		var dir := Vector2(sin(angle), -cos(angle))
		var tip := c + dir * r * (0.35 + 0.55 * clampf(strength, 0.0, 1.0))
		draw_line(c - dir * r * 0.5, tip, GOLF_GREEN, 4.0, true)
		var side := Vector2(-dir.y, dir.x)
		draw_colored_polygon(PackedVector2Array([tip + dir * 6, tip - dir * 6 + side * 7, tip - dir * 6 - side * 7]), GOLF_GREEN)
