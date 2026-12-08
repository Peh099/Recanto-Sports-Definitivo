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
const PROPS := preload("res://game/ui/recanto/sports_props.gd")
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
	"lava": {"sink": 0.08, "spray": Color("#ff7226"), "amount": 68, "sound": ["dirt", 1.0, 0.6]},
	"abismo": {"sink": 0.08, "spray": Color("#4a2e63"), "amount": 48, "sound": ["dirt", 0.0, 0.5]},
	"lama": {"spray": Color("#6b5236"), "amount": 30, "sound": ["dirt", -2.0, 0.7]},
	"calcada": {"spray": Color("#b8b2a6"), "amount": 14, "sound": ["floor", -6.0, 1.1]},
	"telhado": {"spray": Color("#78bf58"), "amount": 10, "sound": ["floor", -8.0, 1.0]},
}
## The name of each ground on the HUD and its tint there.
const GROUND_NAMES := {"tee": "Tee", "fairway": "Fairway", "franja": "Franja", "green": "Green", "rough": "Rough",
	"mato": "Mato", "bunker": "Areia", "duna": "Duna", "agua": "Água", "lava": "Lava", "abismo": "Abismo",
	"lama": "Lama", "calcada": "Calçada", "telhado": "Telhado"}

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
	var club_visual_kind := ""
	var weapon_mesh: Node3D
	var weapon_equipped := ""
	var weapon_ammo := 0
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
	## The shot's inclination (degrees added to the club's launch angle,
	## regras_golfe.gd launch_angle()): W/S at the aim.
	var loft := 0.0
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
	var shield := false
	var shield_mesh: MeshInstance3D
	var ride_cooldown_until := -99.0
	var trail: CPUParticles3D
	## Free-roam & knockback body physics: live world position while running or
	## launched flying (Vector3.INF when standing beside the ball), 3D velocity,
	## airborne state, respawn countdown after dying in lava/sea/abyss, and run speed.
	var free_pos := Vector3.INF
	var free_yaw := 0.0
	var body_vel := Vector3.ZERO
	var body_air := false
	var dead_left := 0.0
	var roam_speed := 0.0
	## Walking to their spot (the ball, or beside it to wait) after a shot:
	## where to (Vector3.INF: there) and the way to face once there.
	var walk_to := Vector3.INF
	var walk_yaw := 0.0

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
## Phase 2: the item boxes of the hole [{p: Vector2, taken, respawn_at, node}] and the
## balls riding a capybara/caramelo [{g, k: its mover, kind, until: course clock, from}].
var _boxes: Array = []
var _rides: Array = []
## Scheduled bombardment shells & hole-card chaos event timers.
var _barrage: Array = []
var _card_event_timer := 4.5
## Live free-roaming animals (capybaras & caramelos) that actively wander,
## chase resting/slow balls off-track and carry them away.
var _animal_roam: Array = []
## Free-run mode: the local golfer runs around the map collecting items and
## dodging hazards (Shift toggles; WASD off-turn enters automatically).
var _roaming := false
var _roam_cam_yaw := 0.0
## Literal manual-aim weapons (exclusive to Caos Corrida): equipped weapon
## aiming with crosshair, vertical pitch, target assist on rival balls, and live 3D projectiles.
const WEAPON_ITEMS := ["canhao", "raio", "guerra", "escopeta", "sniper", "bazuca"]
## Where the hands hold each weapon (its own space: the barrel along -Z):
## the grip (trigger hand) and under the barrel (the other).
const WEAPON_GRIP := Vector3(0.0, -0.1, -0.04)
const WEAPON_FORE := {
	"canhao": Vector3(0.0, -0.09, -0.5),
	"raio": Vector3(0.0, -0.075, -0.44),
	"guerra": Vector3(0.0, -0.1, -0.36),
	"escopeta": Vector3(0.0, -0.09, -0.44),
	"sniper": Vector3(0.0, -0.08, -0.52),
	"bazuca": Vector3(0.0, -0.1, -0.5),
}
const WEAPON_NAMES := {
	"canhao": "CANHÃO DE MÃO",
	"raio": "RIFLE DE RAIOS",
	"guerra": "LANÇA-GRANADAS",
	"escopeta": "ESCOPETA DE CHOQUE",
	"sniper": "SNIPER LASER",
	"bazuca": "BAZUCA",
}
const WEAPON_AMMO := {
	"canhao": 3,
	"raio": 3,
	"guerra": 3,
	"escopeta": 4,
	"sniper": 3,
	"bazuca": 2,
}
var _aiming_weapon := false
var _weapon_pitch := -0.05
## First person with a weapon out: the arms and the weapon in front of the
## camera (_viewmodel), this screen's own body hidden from it (its meshes on
## OWN_LAYER), the eye height smoothed, and the kick of the last shot.
const OWN_LAYER := 2
const FP_PITCH := 1.25
var _viewmodel: Node3D
var _eye_height := 1.6
var _recoil := 0.0
var _projectiles: Array = []
## Walk-to-ball requirement: the player must physically walk/climb to their ball
## before taking the next shot (active in real play; toggleable in tests).
const WALK_TO_BALL_DIST := 4.2
## Longest (s) a bot's turn waits for it to walk to its ball.
const BOT_WALK_GIVEUP := 30.0
const REACH_BALL_DIST := 3.5
## Nobody is moved to their ball after a shot: within this many m of their
## spot a golfer steps onto it, farther they walk there — the bots and the
## others on their own (BOT_WALK m/s, BOT_RUN when far or on their turn),
## this screen's player by running there (_tick_roam).
const WALK_SNAP := 2.5
const BOT_WALK := 7.0
const BOT_RUN := 12.0
## How much slower an athlete wades through a river or a lake, and how deep.
const WADE_SPEED := 0.45
const WADE_DEPTH := 0.95
var require_walk_to_ball := true
var _must_walk_to_ball := false
var _ball_beacon: Node3D
var _crosshair: Control
## The HUD's pointer to this screen's own ball (BallLocator).
var _locator: Control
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
var _slope_anchor := Vector3.INF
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
	# Corrida is an exclusive sub-mode of Caos.
	race = bool(chosen.get("race", false))
	chaos = bool(chosen.get("chaos", false)) or race
	# The rooftop hole of the city holes, a Caos thing (phase 3).
	COURSE.roof = chaos
	COURSE.race_mode = race
	# Walking/roaming the map is exclusive to Caos Corrida.
	require_walk_to_ball = race and DisplayServer.get_name() != "headless"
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
	var is_race := bool(settings.get("race", false))
	var is_chaos := bool(settings.get("chaos", false)) or is_race
	return {"rivals": clean, "holes": holes if holes in ROUNDS else 3, "course": course, "chaos": is_chaos,
		"race": is_race}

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
	var sky_top := Color("#2b78d6")
	var horizon := Color("#d9e6ec")
	var fog_tint := Color("#c6def0")
	var sunlight := Color("#fff0cc")
	var sun_angle := Vector3(-36, 34, 0)
	var sun_energy := 1.48
	match theme:
		"orla":
			sky_top = Color("#1b84e2")
			horizon = Color("#def0f4")
			fog_tint = Color("#cfeaf2")
			sunlight = Color("#ffefd0")
			sun_angle = Vector3(-35, 126, 0)
			sun_energy = 1.52
		"centro":
			sky_top = Color("#2f6bc4")
			horizon = Color("#f2d8bd")
			fog_tint = Color("#ebd7c4")
			sunlight = Color("#ffe4bd")
			sun_angle = Vector3(-33, -42, 0)
			sun_energy = 1.55
		"vulcao":
			sky_top = Color("#2d1824")
			horizon = Color("#d9652b")
			fog_tint = Color("#b84f26")
			sunlight = Color("#ffc48a")
			sun_angle = Vector3(-28, 45, 0)
			sun_energy = 1.65
		"abismo":
			sky_top = Color("#1e62b5")
			horizon = Color("#b8dce8")
			fog_tint = Color("#a8cedf")
			sunlight = Color("#fff3d6")
			sun_angle = Vector3(-38, -60, 0)
			sun_energy = 1.52

	var env := WorldEnvironment.new()
	var environment := Environment.new()
	var sky := Sky.new()
	var sky_material := ProceduralSkyMaterial.new()
	sky_material.sky_top_color = sky_top
	sky_material.sky_horizon_color = horizon
	sky_material.sky_curve = 0.14
	sky_material.ground_horizon_color = horizon
	sky_material.ground_bottom_color = Color("#5d6d58") if theme != "centro" else Color("#6a6864")
	sky_material.sun_angle_max = 22.0
	sky_material.sun_curve = 0.18
	sky.sky_material = sky_material
	environment.background_mode = Environment.BG_SKY
	environment.sky = sky
	# Natural sky-hemisphere ambient bounce gives shadows cool blue richness against warm sun.
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	environment.ambient_light_sky_contribution = 0.68
	environment.ambient_light_color = horizon
	environment.ambient_light_energy = 0.62 if theme != "centro" else 0.72
	environment.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	environment.tonemap_mode = Environment.TONE_MAPPER_AGX
	environment.tonemap_exposure = 1.12
	environment.adjustment_enabled = true
	environment.adjustment_saturation = 1.10
	environment.adjustment_contrast = 1.05
	environment.fog_enabled = true
	environment.fog_mode = Environment.FOG_MODE_DEPTH
	environment.fog_light_color = fog_tint
	environment.fog_sun_scatter = 0.28
	environment.fog_density = 0.36
	environment.fog_depth_begin = 300.0
	environment.fog_depth_end = 1850.0
	environment.fog_sky_affect = 0.0
	environment.ssao_enabled = true
	environment.ssao_radius = 1.25
	environment.ssao_intensity = 0.85
	environment.ssao_light_affect = 0.28
	environment.ssr_enabled = true
	environment.ssr_max_steps = 48
	environment.glow_enabled = true
	environment.glow_intensity = 0.24
	environment.glow_bloom = 0.04
	env.environment = environment
	add_child(env)

	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = sun_angle
	sun.light_energy = sun_energy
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
		g.weapon_mesh = _weapon_model()
		g.weapon_mesh.visible = false
		add_child(g.weapon_mesh)
		if g.own:
			# Its own layer: the first-person camera leaves it out.
			_set_layers(g.node, 1 << (OWN_LAYER - 1))
			_set_layers(g.weapon_mesh, 1 << (OWN_LAYER - 1))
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
		sphere.radial_segments = 48
		sphere.rings = 24
		g.ball_mesh.mesh = sphere
		g.ball_mesh.material_override = PROPS.golf_ball_material(
			Color("#eeeee9") if g.own else Color("#f8de5a"),
			Color("#17387a") if g.own else Color("#1d2b44")
		)
		add_child(g.ball_mesh)

## Puts every mesh under [param node] on [param mask] (render layers).
static func _set_layers(node: Node, mask: int) -> void:
	if node is VisualInstance3D:
		(node as VisualInstance3D).layers = mask
	for child in node.get_children():
		_set_layers(child, mask)

## Detailed multi-part golf club with tour grip, tapered shaft, ferrule and 4
## swappable heads (Driver/Wood, Iron, Wedge, Mallet Putter) toggled by _sync_club_visual().
func _club_model() -> Node3D:
	var club := Node3D.new()
	# Child 0: Tapered metallic/graphite shaft.
	var shaft := MeshInstance3D.new()
	shaft.name = "Shaft"
	var tube := CylinderMesh.new()
	tube.top_radius = 0.011
	tube.bottom_radius = 0.0072
	tube.height = CLUB_LENGTH - 0.22
	tube.radial_segments = 14
	shaft.mesh = tube
	shaft.rotation_degrees.x = 90.0
	shaft.position.z = -0.22 - (CLUB_LENGTH - 0.22) * 0.5
	var chrome := StandardMaterial3D.new()
	chrome.albedo_color = Color("#dce2eb")
	chrome.metallic = 0.88
	chrome.roughness = 0.20
	shaft.material_override = chrome
	club.add_child(shaft)
	# Child 1: Club-head reference box at -CLUB_LENGTH (keeps ground-clearance & swing checks exact).
	var head_ref := MeshInstance3D.new()
	head_ref.name = "HeadRef"
	var ref_box := BoxMesh.new()
	ref_box.size = Vector3(0.11, 0.05, 0.07)
	head_ref.mesh = ref_box
	head_ref.position = Vector3(0.0, 0.0, -CLUB_LENGTH)
	head_ref.visible = false
	club.add_child(head_ref)
	# Rubber tour grip + accent collar at the hands.
	var grip := MeshInstance3D.new()
	var grip_tube := CylinderMesh.new()
	grip_tube.top_radius = 0.0155
	grip_tube.bottom_radius = 0.013
	grip_tube.height = 0.26
	grip_tube.radial_segments = 14
	grip.mesh = grip_tube
	grip.rotation_degrees.x = 90.0
	grip.position.z = -0.11
	var grip_mat := StandardMaterial3D.new()
	grip_mat.albedo_color = Color("#181b20")
	grip_mat.roughness = 0.88
	grip.material_override = grip_mat
	club.add_child(grip)
	var collar := MeshInstance3D.new()
	var col_mesh := CylinderMesh.new()
	col_mesh.top_radius = 0.014
	col_mesh.bottom_radius = 0.014
	col_mesh.height = 0.022
	collar.mesh = col_mesh
	collar.rotation_degrees.x = 90.0
	collar.position.z = -0.245
	var accent_mat := StandardMaterial3D.new()
	accent_mat.albedo_color = Color("#2ec98c")
	accent_mat.metallic = 0.45
	accent_mat.roughness = 0.32
	collar.material_override = accent_mat
	club.add_child(collar)
	# Ferrule & hosel right above the club head.
	var ferrule := MeshInstance3D.new()
	var f_tube := CylinderMesh.new()
	f_tube.top_radius = 0.0098
	f_tube.bottom_radius = 0.0115
	f_tube.height = 0.055
	ferrule.mesh = f_tube
	ferrule.rotation_degrees.x = 90.0
	ferrule.position.z = -CLUB_LENGTH + 0.045
	ferrule.material_override = grip_mat
	club.add_child(ferrule)
	var gold_ring := MeshInstance3D.new()
	var gr_mesh := CylinderMesh.new()
	gr_mesh.top_radius = 0.0112
	gr_mesh.bottom_radius = 0.0112
	gr_mesh.height = 0.012
	gold_ring.mesh = gr_mesh
	gold_ring.rotation_degrees.x = 90.0
	gold_ring.position.z = -CLUB_LENGTH + 0.068
	var gold_mat := StandardMaterial3D.new()
	gold_mat.albedo_color = Color("#e8be54")
	gold_mat.metallic = 0.85
	gold_mat.roughness = 0.24
	gold_ring.material_override = gold_mat
	club.add_child(gold_ring)

	# 1. Driver / Wood head: aerodynamic dark carbon crown, titanium sole & sweet-spot face.
	var wood := Node3D.new()
	wood.name = "HeadWood"
	wood.position = Vector3(0.0, 0.0, -CLUB_LENGTH)
	var crown := MeshInstance3D.new()
	var c_sphere := SphereMesh.new()
	c_sphere.radius = 0.056
	c_sphere.height = 0.112
	c_sphere.radial_segments = 20
	c_sphere.rings = 12
	crown.mesh = c_sphere
	crown.scale = Vector3(1.18, 0.58, 1.05)
	crown.position = Vector3(0.036, -0.012, -0.006)
	var carbon_mat := StandardMaterial3D.new()
	carbon_mat.albedo_color = Color("#1e2330")
	carbon_mat.metallic = 0.55
	carbon_mat.roughness = 0.22
	crown.material_override = carbon_mat
	wood.add_child(crown)
	var wood_face := MeshInstance3D.new()
	var wf_box := BoxMesh.new()
	wf_box.size = Vector3(0.108, 0.052, 0.016)
	wood_face.mesh = wf_box
	wood_face.position = Vector3(0.042, -0.008, 0.042)
	wood_face.rotation_degrees.x = -11.0
	var ti_face := StandardMaterial3D.new()
	ti_face.albedo_color = Color("#d8dde6")
	ti_face.metallic = 0.86
	ti_face.roughness = 0.25
	wood_face.material_override = ti_face
	wood.add_child(wood_face)
	var wood_stripe := MeshInstance3D.new()
	var ws_box := BoxMesh.new()
	ws_box.size = Vector3(0.088, 0.008, 0.014)
	wood_stripe.mesh = ws_box
	wood_stripe.position = Vector3(0.038, 0.022, 0.030)
	wood_stripe.material_override = accent_mat
	wood.add_child(wood_stripe)
	club.add_child(wood)

	# 2. Forged Iron head: chrome cavity-back blade with dark insert & angled lofted face.
	var iron := Node3D.new()
	iron.name = "HeadIron"
	iron.position = Vector3(0.0, 0.0, -CLUB_LENGTH)
	var blade := MeshInstance3D.new()
	var b_box := BoxMesh.new()
	b_box.size = Vector3(0.098, 0.046, 0.022)
	blade.mesh = b_box
	blade.position = Vector3(0.036, -0.004, 0.012)
	blade.rotation_degrees = Vector3(-28.0, 0.0, -6.0)
	blade.material_override = chrome
	iron.add_child(blade)
	var cavity := MeshInstance3D.new()
	var cav_box := BoxMesh.new()
	cav_box.size = Vector3(0.068, 0.026, 0.010)
	cavity.mesh = cav_box
	cavity.position = Vector3(0.038, -0.003, -0.001)
	cavity.rotation_degrees = Vector3(-28.0, 0.0, -6.0)
	cavity.material_override = carbon_mat
	iron.add_child(cavity)
	var sole := MeshInstance3D.new()
	var s_box := BoxMesh.new()
	s_box.size = Vector3(0.098, 0.014, 0.032)
	sole.mesh = s_box
	sole.position = Vector3(0.036, -0.022, 0.004)
	sole.material_override = chrome
	iron.add_child(sole)
	club.add_child(iron)

	# 3. Wedge head: satin bronze-copper high-loft blade with bounce sole.
	var wedge := Node3D.new()
	wedge.name = "HeadWedge"
	wedge.position = Vector3(0.0, 0.0, -CLUB_LENGTH)
	var bronze := StandardMaterial3D.new()
	bronze.albedo_color = Color("#c48b56")
	bronze.metallic = 0.78
	bronze.roughness = 0.28
	var w_blade := MeshInstance3D.new()
	var wb_box := BoxMesh.new()
	wb_box.size = Vector3(0.092, 0.052, 0.018)
	w_blade.mesh = wb_box
	w_blade.position = Vector3(0.034, -0.002, 0.012)
	w_blade.rotation_degrees = Vector3(-46.0, 0.0, -5.0)
	w_blade.material_override = bronze
	wedge.add_child(w_blade)
	var w_sole := MeshInstance3D.new()
	var wsb := BoxMesh.new()
	wsb.size = Vector3(0.092, 0.016, 0.036)
	w_sole.mesh = wsb
	w_sole.position = Vector3(0.034, -0.020, 0.002)
	w_sole.material_override = bronze
	wedge.add_child(w_sole)
	club.add_child(wedge)

	# 4. Mallet Putter head: anodized navy body, milled face insert & crisp white sightline.
	var putter := Node3D.new()
	putter.name = "HeadPutter"
	putter.position = Vector3(0.0, 0.0, -CLUB_LENGTH)
	var p_body := MeshInstance3D.new()
	var pb_box := BoxMesh.new()
	pb_box.size = Vector3(0.115, 0.028, 0.068)
	p_body.mesh = pb_box
	p_body.position = Vector3(0.034, -0.006, -0.006)
	var navy := StandardMaterial3D.new()
	navy.albedo_color = Color("#203049")
	navy.metallic = 0.65
	navy.roughness = 0.26
	p_body.material_override = navy
	putter.add_child(p_body)
	var p_face := MeshInstance3D.new()
	var pf_box := BoxMesh.new()
	pf_box.size = Vector3(0.104, 0.024, 0.008)
	p_face.mesh = pf_box
	p_face.position = Vector3(0.034, -0.006, 0.030)
	p_face.material_override = ti_face
	putter.add_child(p_face)
	var sight := MeshInstance3D.new()
	var si_box := BoxMesh.new()
	si_box.size = Vector3(0.008, 0.004, 0.056)
	sight.mesh = si_box
	sight.position = Vector3(0.034, 0.010, -0.008)
	var white_mat := StandardMaterial3D.new()
	white_mat.albedo_color = Color("#f6f8fa")
	white_mat.emission_enabled = true
	white_mat.emission = Color("#ffffff")
	white_mat.emission_energy_multiplier = 0.3
	sight.material_override = white_mat
	putter.add_child(sight)
	club.add_child(putter)

	return club

## Switches the visible 3D club head to match [param g]'s active club.
func _sync_club_visual(g: Golfer) -> void:
	if g == null or g.club_mesh == null:
		return
	var id := String(RULES.club(g.club).id)
	var want := "HeadIron"
	if id in ["driver", "madeira3"]:
		want = "HeadWood"
	elif id == "wedge":
		want = "HeadWedge"
	elif id == RULES.PUTTER:
		want = "HeadPutter"
	if g.club_visual_kind == want:
		return
	g.club_visual_kind = want
	for head_name: String in ["HeadWood", "HeadIron", "HeadWedge", "HeadPutter"]:
		var part := g.club_mesh.get_node_or_null(head_name) as Node3D
		if part != null:
			part.visible = head_name == want

## Literal 3D handheld weapons (Bazuca / Canhão, Rifle de Raios, Lança-Granadas)
## posed in the athlete's hands while aiming & shooting manually.
func _weapon_model() -> Node3D:
	var root := Node3D.new()
	var gunmetal := StandardMaterial3D.new()
	gunmetal.albedo_color = Color("#2a2f3a")
	gunmetal.metallic = 0.72
	gunmetal.roughness = 0.34
	var olive := StandardMaterial3D.new()
	olive.albedo_color = Color("#46593a")
	olive.metallic = 0.35
	olive.roughness = 0.58
	var ember := StandardMaterial3D.new()
	ember.albedo_color = Color("#ff762b")
	ember.emission_enabled = true
	ember.emission = Color("#ff5b1c")
	ember.emission_energy_multiplier = 1.4
	var volt := StandardMaterial3D.new()
	volt.albedo_color = Color("#7cf4ff")
	volt.emission_enabled = true
	volt.emission = Color("#4be8ff")
	volt.emission_energy_multiplier = 1.6

	# 1. Bazuca / Canhão de Mão ("canhao") — barrel points along -Z.
	var bazuca := Node3D.new()
	bazuca.name = "canhao"
	var b_tube := MeshInstance3D.new()
	var bt := CylinderMesh.new()
	bt.top_radius = 0.085
	bt.bottom_radius = 0.075
	bt.height = 1.05
	b_tube.mesh = bt
	b_tube.rotation_degrees.x = 90.0
	b_tube.position.z = -0.28
	b_tube.material_override = gunmetal
	bazuca.add_child(b_tube)
	var b_muzzle := MeshInstance3D.new()
	var bm := CylinderMesh.new()
	bm.top_radius = 0.115
	bm.bottom_radius = 0.088
	bm.height = 0.14
	b_muzzle.mesh = bm
	b_muzzle.rotation_degrees.x = 90.0
	b_muzzle.position.z = -0.82
	b_muzzle.material_override = ember
	bazuca.add_child(b_muzzle)
	var b_grip := MeshInstance3D.new()
	var bg := BoxMesh.new()
	bg.size = Vector3(0.055, 0.18, 0.07)
	b_grip.mesh = bg
	b_grip.position = Vector3(0.0, -0.11, -0.05)
	b_grip.material_override = gunmetal
	bazuca.add_child(b_grip)
	root.add_child(bazuca)

	# 2. Rifle de Raios ("raio") — sleek Tesla carbine with glowing rings.
	var rifle := Node3D.new()
	rifle.name = "raio"
	var r_body := MeshInstance3D.new()
	var rb := BoxMesh.new()
	rb.size = Vector3(0.085, 0.13, 0.72)
	r_body.mesh = rb
	r_body.position = Vector3(0.0, 0.0, -0.24)
	r_body.material_override = gunmetal
	rifle.add_child(r_body)
	var r_barrel := MeshInstance3D.new()
	var rba := CylinderMesh.new()
	rba.top_radius = 0.026
	rba.bottom_radius = 0.032
	rba.height = 0.55
	r_barrel.mesh = rba
	r_barrel.rotation_degrees.x = 90.0
	r_barrel.position.z = -0.68
	r_barrel.material_override = volt
	rifle.add_child(r_barrel)
	for k in 3:
		var coil := MeshInstance3D.new()
		var ct := TorusMesh.new()
		ct.inner_radius = 0.038
		ct.outer_radius = 0.054
		coil.mesh = ct
		coil.rotation_degrees.x = 90.0
		coil.position.z = -0.48 - float(k) * 0.14
		coil.material_override = volt
		rifle.add_child(coil)
	root.add_child(rifle)

	# 3. Lança-Granadas ("guerra") — chunky rotary-drum grenade launcher.
	var launcher := Node3D.new()
	launcher.name = "guerra"
	var l_body := MeshInstance3D.new()
	var lb := BoxMesh.new()
	lb.size = Vector3(0.11, 0.14, 0.56)
	l_body.mesh = lb
	l_body.position = Vector3(0.0, 0.0, -0.22)
	l_body.material_override = olive
	launcher.add_child(l_body)
	var l_drum := MeshInstance3D.new()
	var ld := CylinderMesh.new()
	ld.top_radius = 0.095
	ld.bottom_radius = 0.095
	ld.height = 0.18
	l_drum.mesh = ld
	l_drum.rotation_degrees.x = 90.0
	l_drum.position = Vector3(0.0, -0.02, -0.26)
	l_drum.material_override = gunmetal
	launcher.add_child(l_drum)
	var l_barrel := MeshInstance3D.new()
	var lba := CylinderMesh.new()
	lba.top_radius = 0.052
	lba.bottom_radius = 0.052
	lba.height = 0.38
	l_barrel.mesh = lba
	l_barrel.rotation_degrees.x = 90.0
	l_barrel.position.z = -0.62
	l_barrel.material_override = gunmetal
	launcher.add_child(l_barrel)
	var l_tip := MeshInstance3D.new()
	var lt := CylinderMesh.new()
	lt.top_radius = 0.058
	lt.bottom_radius = 0.058
	lt.height = 0.04
	l_tip.mesh = lt
	l_tip.rotation_degrees.x = 90.0
	l_tip.position.z = -0.80
	l_tip.material_override = ember
	launcher.add_child(l_tip)
	root.add_child(launcher)

	# 4. Escopeta de Choque ("escopeta") — wide twin-barrel repulsor shotgun.
	var shotgun := Node3D.new()
	shotgun.name = "escopeta"
	var s_body := MeshInstance3D.new()
	var sb := BoxMesh.new()
	sb.size = Vector3(0.14, 0.12, 0.48)
	s_body.mesh = sb
	s_body.position = Vector3(0.0, 0.0, -0.18)
	s_body.material_override = gunmetal
	shotgun.add_child(s_body)
	for side_x: float in [-0.042, 0.042]:
		var s_bar := MeshInstance3D.new()
		var sbm := CylinderMesh.new()
		sbm.top_radius = 0.036
		sbm.bottom_radius = 0.036
		sbm.height = 0.54
		s_bar.mesh = sbm
		s_bar.rotation_degrees.x = 90.0
		s_bar.position = Vector3(side_x, 0.015, -0.56)
		s_bar.material_override = gunmetal
		shotgun.add_child(s_bar)
	var s_mouth := MeshInstance3D.new()
	var sm := BoxMesh.new()
	sm.size = Vector3(0.16, 0.09, 0.08)
	s_mouth.mesh = sm
	s_mouth.position = Vector3(0.0, 0.015, -0.84)
	s_mouth.material_override = volt
	shotgun.add_child(s_mouth)
	root.add_child(shotgun)

	# 5. Sniper Laser ("sniper") — long-barrel precision rifle with scope and crimson glow.
	var crimson := StandardMaterial3D.new()
	crimson.albedo_color = Color("#ff2e55")
	crimson.emission_enabled = true
	crimson.emission = Color("#ff1e4a")
	crimson.emission_energy_multiplier = 1.8
	var sniper := Node3D.new()
	sniper.name = "sniper"
	var sn_body := MeshInstance3D.new()
	var snb := BoxMesh.new()
	snb.size = Vector3(0.075, 0.11, 0.64)
	sn_body.mesh = snb
	sn_body.position = Vector3(0.0, 0.0, -0.22)
	sn_body.material_override = gunmetal
	sniper.add_child(sn_body)
	var sn_bar := MeshInstance3D.new()
	var snbm := CylinderMesh.new()
	snbm.top_radius = 0.022
	snbm.bottom_radius = 0.028
	snbm.height = 0.88
	sn_bar.mesh = snbm
	sn_bar.rotation_degrees.x = 90.0
	sn_bar.position = Vector3(0.0, 0.01, -0.82)
	sn_bar.material_override = gunmetal
	sniper.add_child(sn_bar)
	var sn_scope := MeshInstance3D.new()
	var sns := CylinderMesh.new()
	sns.top_radius = 0.032
	sns.bottom_radius = 0.028
	sns.height = 0.34
	sn_scope.mesh = sns
	sn_scope.rotation_degrees.x = 90.0
	sn_scope.position = Vector3(0.0, 0.095, -0.28)
	sn_scope.material_override = crimson
	sniper.add_child(sn_scope)
	var sn_tip := MeshInstance3D.new()
	var snt := CylinderMesh.new()
	snt.top_radius = 0.032
	snt.bottom_radius = 0.024
	snt.height = 0.08
	sn_tip.mesh = snt
	sn_tip.rotation_degrees.x = 90.0
	sn_tip.position = Vector3(0.0, 0.01, -1.26)
	sn_tip.material_override = crimson
	sniper.add_child(sn_tip)
	root.add_child(sniper)

	# 6. Bazuca ("bazuca") — heavy shoulder-fired rocket launcher with warhead tip.
	var rocket := Node3D.new()
	rocket.name = "bazuca"
	var rk_tube := MeshInstance3D.new()
	var rkt := CylinderMesh.new()
	rkt.top_radius = 0.105
	rkt.bottom_radius = 0.105
	rkt.height = 1.24
	rk_tube.mesh = rkt
	rk_tube.rotation_degrees.x = 90.0
	rk_tube.position.z = -0.30
	rk_tube.material_override = olive
	rocket.add_child(rk_tube)
	var rk_head := MeshInstance3D.new()
	var rkh := CylinderMesh.new()
	rkh.top_radius = 0.02
	rkh.bottom_radius = 0.11
	rkh.height = 0.26
	rk_head.mesh = rkh
	rk_head.rotation_degrees.x = 90.0
	rk_head.position.z = -1.02
	rk_head.material_override = ember
	rocket.add_child(rk_head)
	root.add_child(rocket)

	return root

## Glowing vertical beacon + pulsing ring over the player's ball when they must
## walk/climb up to it before swinging.
func _ensure_ball_beacon() -> void:
	if _ball_beacon != null:
		return
	_ball_beacon = Node3D.new()
	_ball_beacon.name = "SinalBola"
	var beam := MeshInstance3D.new()
	var col := CylinderMesh.new()
	col.top_radius = 0.18
	col.bottom_radius = 0.45
	col.height = 24.0
	col.radial_segments = 16
	beam.mesh = col
	beam.position.y = 12.0
	var bmat := StandardMaterial3D.new()
	bmat.albedo_color = Color(_own_color(), 0.32)
	bmat.emission_enabled = true
	bmat.emission = _own_color()
	bmat.emission_energy_multiplier = 0.8
	bmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	bmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	bmat.cull_mode = BaseMaterial3D.CULL_DISABLED
	beam.material_override = bmat
	beam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_ball_beacon.add_child(beam)
	var ring := MeshInstance3D.new()
	ring.name = "Anel"
	var torus := TorusMesh.new()
	torus.inner_radius = REACH_BALL_DIST - 0.18
	torus.outer_radius = REACH_BALL_DIST
	torus.rings = 32
	ring.mesh = torus
	ring.position.y = 0.18
	var rmat := StandardMaterial3D.new()
	rmat.albedo_color = Color(_own_color(), 0.9)
	rmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	rmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	ring.material_override = rmat
	ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_ball_beacon.add_child(ring)
	_ball_beacon.visible = false
	add_child(_ball_beacon)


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
	for shell in _barrage:
		var warn: Node3D = shell.get("warn", null)
		if warn != null and is_instance_valid(warn):
			warn.queue_free()
	_barrage.clear()
	_clear_projectiles()
	_card_event_timer = 4.5
	_race_left = INF
	_race_arrived = 0
	_race_queue.clear()
	var tide := chaos and chaos_card == "mare"
	ground = func(x: float, z: float) -> Dictionary: return _tide(COURSE.query(data, x, z), tide)
	ground_still = func(x: float, z: float) -> Dictionary: return _tide(COURSE.query(data, x, z, true), tide)
	viewing = false
	_roaming = false
	_aiming_weapon = false
	_weapon_pitch = -0.05
	_must_walk_to_ball = false
	_ensure_ball_beacon()
	if _ball_beacon != null:
		_ball_beacon.visible = false
	wind = RULES.wind(_rng) * (CHAOS.wind_scale(chaos_card) if chaos else 1.0) if not is_guest() else wind
	if chaos:
		_apply_card_look(false)
	# Golfe Normal is plain golf: no boxes, items, weapons nor thieving animals.
	_boxes.clear()
	_animal_roam.clear()
	if chaos:
		_build_boxes()
		_init_animals()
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
		g.weapon_equipped = ""
		g.weapon_ammo = 0
		if g.weapon_mesh != null:
			g.weapon_mesh.visible = false
		g.shield = false
		g.ride_cooldown_until = -99.0
		g.free_pos = Vector3.INF
		g.free_yaw = 0.0
		g.body_vel = Vector3.ZERO
		g.body_air = false
		g.dead_left = 0.0
		g.roam_speed = 0.0
		if g.node != null:
			g.node.rotation.x = 0.0
			g.node.rotation.z = 0.0
		if g.shield_mesh != null:
			g.shield_mesh.visible = false
		g.race_phase = ""
		g.race_place = 0
		g.race_plan = {}
		g.race_pending = {}
		g.quaked = false
		g.ball.mods = _shot_mods(g)
		g.ball.sticky = false
		g.safe = spot
		g.swing_target = Vector3.INF
		g.fuse = 0
		g.bombed = false
		g.armed = false
		g.push_from = Vector3.INF
		g.club = RULES.best_club(_distance(g), "tee")
		_sync_club_visual(g)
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
	for other in golfers:
		other.shot_item = ""
		other.ball.mods = _shot_mods(other)
	if chaos and chaos_card == "furacao":
		wind = RULES.wind(_rng) * CHAOS.wind_scale(chaos_card)
	g.club = RULES.best_club(_distance(g), g.ball.lie)
	g.loft = 0.0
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
		_check_walk_to_ball(g)
	_sync_club_visual(g)
	_place_golfers()
	if g.bot or (autoplay and g.own):
		state = "bot"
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
	if g.own and not autoplay and not _roaming and not _must_walk_to_ball:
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
		# Keep running, knocked-airborne, or respawning golfers where their body physics put them.
		if g.dead_left > 0.0 or g.body_air or g.body_vel.length_squared() > 0.04 or (g.own and _roaming):
			continue
		var playing := i == current
		var direction := aim if playing else (COURSE.pin(hole_data) - g.ball.pos).normalized()
		direction.y = 0.0
		direction = direction.normalized()
		var front := direction.cross(Vector3.UP)
		var spot := g.ball.pos - front * 0.62
		if not playing:
			spot = _waiting_spot(i, g)
		spot.y = float(ground.call(spot.x, spot.z).h)
		var yaw := atan2(front.x, front.z)
		var from := g.node.position
		var gap := Vector2(spot.x - from.x, spot.z - from.z).length()
		# Walking to the ball is exclusive to Caos Corrida (Normal and Caos Normal
		# position golfers directly at their ball).
		var mine := g.own and not autoplay and not is_guest()
		var walks := race and require_walk_to_ball and state != "inicio" and not g.holed \
			and gap > (WALK_TO_BALL_DIST if mine else WALK_SNAP)
		if walks:
			if mine:
				# This screen's player goes there on their own feet.
				g.walk_to = Vector3.INF
				if g.anim in ["golfe_postura", "jog", "sprint"]:
					g.anim = "idle"
				continue
			g.walk_to = spot
			g.walk_yaw = yaw
			continue
		g.free_pos = Vector3.INF
		g.walk_to = Vector3.INF
		g.node.position = spot
		g.node.rotation = Vector3(0.0, yaw, 0.0)
		g.node.visible = not g.holed
		g.anim = "golfe_postura"
		g.anim_t = 0.0
	_enforce_golfer_separation()

## The golfers walking to their spot (_place_golfers()) take their steps:
## around lava and chasms, wading through water, over the bridges.
func _walk_golfers(dt: float) -> void:
	if hole_data.is_empty():
		return
	for i in golfers.size():
		var g := golfers[i]
		if not g.walk_to.is_finite() or g.node == null:
			continue
		if g.holed or g.body_air or g.dead_left > 0.0 or (g.own and _roaming):
			g.walk_to = Vector3.INF
			continue
		var pos := g.node.position
		var to := Vector2(g.walk_to.x - pos.x, g.walk_to.z - pos.z)
		var gap := to.length()
		if gap <= WALK_SNAP * 0.5:
			g.walk_to = Vector3.INF
			g.roam_speed = 0.0
			_place_golfers()
			continue
		var my_turn := i == current and state in ["bot", "mira"]
		var speed := BOT_RUN if (my_turn or gap > 40.0) else BOT_WALK
		var way := to / gap
		# Around what cannot be walked into.
		for turn in [0.0, 0.7, -0.7, 1.4, -1.4]:
			var probe := Vector2(pos.x, pos.z) + way.rotated(turn) * 2.5
			if COURSE.lie(hole_data, probe.x, probe.y) not in ["lava", "abismo"]:
				way = way.rotated(turn)
				break
		var wet := COURSE.lie(hole_data, pos.x, pos.z) == "agua" and not COURSE.on_bridge(hole_data, pos.x, pos.z)
		if wet:
			speed *= WADE_SPEED
		var step := minf(speed * dt, gap)
		var next := pos + Vector3(way.x, 0.0, way.y) * step
		next.y = COURSE.walk_height(hole_data, next.x, next.z, WADE_DEPTH)
		g.node.position = next
		g.node.rotation = Vector3(0.0, lerp_angle(g.node.rotation.y, atan2(way.x, way.y), minf(1.0, dt * 10.0)), 0.0)
		g.roam_speed = speed
		g.anim = "sprint" if speed > 9.0 else "jog"
		if race and not g.body_air:
			var jp := COURSE.jump_at(hole_data, next.x, next.z)
			if not jp.is_empty():
				var jd: Vector2 = jp.dir
				_launch_athlete(g, Vector3(jd.x * float(jp.speed_h), float(jp.speed_v), jd.y * float(jp.speed_h)))

## A bot whose turn it is and that is neither at its ball nor on its way
## (knocked into the air, back from a fall, pushed off) sets out again; one
## still not there after BOT_WALK_GIVEUP s is put at its ball (the round
## never waits forever on a walk).
func _keep_bot_walking(g: Golfer) -> void:
	if g.own and not autoplay or _at_ball(g) or g.body_air or g.dead_left > 0.0:
		return
	if state_time > BOT_WALK_GIVEUP:
		g.walk_to = Vector3.INF
		g.node.position = g.ball.pos
		_place_golfers()
	elif not g.walk_to.is_finite():
		_place_golfers()

## Whether [param g] stands at their ball (not still walking there).
func _at_ball(g: Golfer) -> bool:
	return not g.walk_to.is_finite() and Vector2(g.node.position.x - g.ball.pos.x, g.node.position.z - g.ball.pos.z).length() <= WALK_TO_BALL_DIST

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
		_sync_roam_mouse_mode()
		return
	_sync_roam_mouse_mode()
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
	if state in ["mira", "forca", "precisao", "bot", "tacada", "voo", "resultado", "corrida"]:
		if chaos:
			_tick_boxes(sim_dt)
			_tick_animals(sim_dt)
			_tick_barrage(sim_dt)
			_tick_projectiles(sim_dt)
		_tick_roam(dt)
		_walk_golfers(sim_dt)
		_tick_athlete_physics(dt)
		_update_ball_beacon()
		if chaos:
			_chaos_tick(sim_dt)
	if not _knocked.is_empty() and state not in ["voo", "corrida"]:
		_step_loose_knocked(sim_dt)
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
			if not viewing and not _roaming:
				_aim_input(dt)
			if _roaming and not viewing:
				_roam_camera(dt)
			else:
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
			if _roaming and not viewing:
				_roam_camera(dt)
			else:
				_aim_camera(dt)
			_poll_plan()
			if require_walk_to_ball:
				_keep_bot_walking(golfers[current])
			if state_time > 1.1 and not _bot_plan.is_empty() and (_at_ball(golfers[current]) or not require_walk_to_ball):
				_bot_swing()
		"tacada":
			if _roaming and not viewing:
				_roam_camera(dt)
			else:
				_aim_camera(dt)
			_contact_left -= dt
			if _contact_left <= 0.0 and not _pending_launch.is_empty():
				_launch()
		"voo":
			_fly(sim_dt)
		"resultado":
			if _roaming and not viewing:
				_roam_camera(dt)
			else:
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
	if _roaming:
		return false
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
	# Toggle free-run mode (Shift / RT) — exclusive to Caos Corrida.
	if race and not viewing and not autoplay and state in ["mira", "bot", "voo", "resultado", "corrida"] and KEYS.pressed("golfe", "correr", event):
		if _must_walk_to_ball and _roaming:
			var you_walk := own_golfer()
			if you_walk != null:
				var d := Vector2(you_walk.node.position.x - you_walk.ball.pos.x, you_walk.node.position.z - you_walk.ball.pos.z).length()
				if d > REACH_BALL_DIST:
					_show_message("ANDE ATÉ A SUA BOLA (%d m) PARA JOGAR!" % roundi(d), 1.4, VISUAL.YELLOW)
					get_viewport().set_input_as_handled()
					return
		set_roaming(not _roaming)
		get_viewport().set_input_as_handled()
		return
	# While aiming a manual weapon (Bazuca, Rifle de Raios, Lança-Granadas):
	# mouse moves crosshair freely, Left Click / F fires real projectiles, Right Click stows.
	if _aiming_weapon and not viewing and not autoplay:
		var you_w := own_golfer()
		if you_w == null or you_w.weapon_equipped == "" or you_w.weapon_ammo <= 0:
			stow_weapon(you_w)
		else:
			if event is InputEventMouseMotion:
				_apply_roam_mouse_look(event.relative)
				get_viewport().set_input_as_handled()
				return
			if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_RIGHT:
				stow_weapon(you_w)
				get_viewport().set_input_as_handled()
				return
			if KEYS.pressed("golfe", "tacada", event) or KEYS.pressed("golfe", "item", event):
				fire_aimed_weapon(you_w, _weapon_aim_dir())
				get_viewport().set_input_as_handled()
				return
			if KEYS.pressed("golfe", "ver_campo", event):
				_roam_jump()
				get_viewport().set_input_as_handled()
				return
	# While running freely across the map: mouse automatically turns the camera
	# (like basketball), Space jumps, F equips weapons or uses items, R unleashes
	# Terremoto, and Left Click returns to the ball (when close enough).
	if _roaming and not viewing:
		if KEYS.pressed("golfe", "ver_campo", event):
			_roam_jump()
			get_viewport().set_input_as_handled()
			return
		if event is InputEventMouseMotion:
			_apply_roam_mouse_look(event.relative)
			get_viewport().set_input_as_handled()
			return
		if KEYS.pressed("golfe", "item", event):
			local_press("item")
			get_viewport().set_input_as_handled()
			return
		if chaos and KEYS.pressed("golfe", "especial", event):
			var mine_sp := own_golfer()
			if mine_sp != null and mine_sp.energy >= 1.0:
				mine_sp.energy = 0.0
				mine_sp.armed = false
				_quake_at(mine_sp, mine_sp.node.position)
				get_viewport().set_input_as_handled()
				return
		if KEYS.pressed("golfe", "tacada", event):
			if _must_walk_to_ball:
				var you_w2 := own_golfer()
				var d2 := Vector2(you_w2.node.position.x - you_w2.ball.pos.x, you_w2.node.position.z - you_w2.ball.pos.z).length() if you_w2 != null else 0.0
				if d2 > REACH_BALL_DIST:
					_show_message("CHEGUE PERTO DA SUA BOLA (%d m) PARA BATER!" % roundi(d2), 1.4, VISUAL.YELLOW)
					get_viewport().set_input_as_handled()
					return
			set_roaming(false)
			get_viewport().set_input_as_handled()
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
	# Allow weapons & instant items (escudo, canhao, raio, guerra) even while waiting off-turn.
	if not autoplay and state in ["mira", "bot", "voo", "resultado", "corrida"] and KEYS.pressed("golfe", "item", event):
		var mine := own_golfer()
		if mine != null and (mine.weapon_equipped != "" or CHAOS.is_instant_item(mine.item)) and (race or current < 0 or not golfers[current].own or state != "mira"):
			local_press("item")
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
	elif command == "item" and own_golfer() != null:
		var me := own_golfer()
		if race and me.weapon_equipped != "" and me.weapon_ammo > 0:
			if _aiming_weapon:
				fire_aimed_weapon(me, _weapon_aim_dir())
			else:
				_aiming_weapon = true
				set_roaming(true)
			return
		if race and me.item in WEAPON_ITEMS:
			equip_weapon(me)
			return
		if CHAOS.is_instant_item(me.item):
			_use_instant_item(me)
			return
		if race:
			_press_race(me, command)
		else:
			_press(command)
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
	elif command == "item" and seat >= 0 and seat < golfers.size() and golfers[seat].person and CHAOS.is_instant_item(golfers[seat].item):
		_use_instant_item(golfers[seat])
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
					if g.own and _must_walk_to_ball:
						var dist_ball := Vector2(g.node.position.x - g.ball.pos.x, g.node.position.z - g.ball.pos.z).length()
						if dist_ball > REACH_BALL_DIST:
							_show_message("ANDE ATÉ A SUA BOLA (%d m) PARA BATER!" % roundi(dist_ball), 1.4, VISUAL.YELLOW)
							return
					# A LAN guest's athlete still on the way: the swing waits.
					if not g.own and require_walk_to_ball and not _at_ball(g):
						return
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
				_sync_club_visual(g)
				_update_landing_marker()
		"dropar":
			if state == "mira" and String(g.ball.lie) == "agua":
				_drop(g)
				aim = start_aim(hole_data, g.ball.pos)
				if g.own:
					_check_walk_to_ball(g)
				_place_golfers()
				_update_landing_marker()
		"item":
			if state == "mira" and g.item != "":
				if CHAOS.is_instant_item(g.item):
					_use_instant_item(g)
				else:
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
	_loft_input(golfers[current], _held().y, dt)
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

## W/S at the aim tilt [param g]'s shot higher (W) or lower (S), never
## for a putt: [param axis] is the held move's y (W is -1).
func _loft_input(g: Golfer, axis: float, dt: float) -> void:
	if absf(axis) <= 0.2 or String(RULES.club(g.club).id) == RULES.PUTTER:
		return
	var tilt: Dictionary = RULES.tuning().get("inclinacao", {})
	var span := RULES.loft_range()
	var before := g.loft
	g.loft = clampf(g.loft - axis * float(tilt.get("velocidade", 22.0)) * dt, span.x, span.y)
	if g.loft != before and (g.own or not race):
		_marker_stale = true
		_marker_age += dt
		if _marker_age >= MARKER_EVERY:
			_marker_age = 0.0
			_marker_stale = false
			_update_landing_marker()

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
	g.swing_target = _club_ball_target(g.ball.pos, g.ball.lie, aim, 0.014)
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
	var is_putt := String(RULES.club(g.club).id) == RULES.PUTTER
	var perfect_hit := absf(float(launch.get("error", 1.0))) <= 0.03
	_ground_fx(g.ball.pos, String(g.ball.lie), 0.25 if is_putt else 1.0)
	_impact_fx(g.ball.pos, is_putt, perfect_hit)
	g.safe = g.ball.pos
	# Keep the local golfer physically standing at their strike spot so they must
	# walk/climb to wherever the ball lands for their next shot!
	if g.own and require_walk_to_ball and not autoplay and g.node != null:
		g.free_pos = g.node.position
		g.free_yaw = g.node.rotation.y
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
		if is_putt:
			_sound(SOUND_PUTT, -2.0)
			if g.own:
				Haptics.pulse(Haptics.Kind.LIGHT)
		else:
			_sound(SOUND_HIT, -2.0, randf_range(0.96, 1.04))
			if g.own:
				Haptics.pulse(Haptics.Kind.PERFECT if perfect_hit else Haptics.Kind.MEDIUM)
				if perfect_hit:
					_shake = maxf(_shake, 0.14)

## Crisp visual sweet-spot flash & spark burst right when the club face meets the ball.
func _impact_fx(at: Vector3, is_putt: bool, perfect: bool) -> void:
	if DisplayServer.get_name() == "headless":
		return
	var ring := MeshInstance3D.new()
	var shape := TorusMesh.new()
	shape.inner_radius = 0.65
	shape.outer_radius = 1.0
	shape.rings = 24
	ring.mesh = shape
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.albedo_color = Color(VISUAL.YELLOW if perfect else VISUAL.CREAM, 0.92)
	ring.material_override = mat
	ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	ring.position = at + Vector3.UP * (BALL_SHOWN + 0.06)
	ring.scale = Vector3.ONE * 0.12
	add_child(ring)
	var end_r := 0.55 if is_putt else (1.85 if perfect else 1.15)
	var tween := create_tween().set_parallel()
	tween.tween_property(ring, "scale", Vector3(end_r, 0.4, end_r), 0.24).set_ease(Tween.EASE_OUT)
	tween.tween_property(mat, "albedo_color:a", 0.0, 0.26)
	tween.chain().tween_callback(ring.queue_free)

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
	if chaos and String(g.ball.state) == "rolando":
		_capybaras(g)
	if _roaming and not viewing:
		_roam_camera(dt)
	else:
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
	_take_boxes()
	if chaos:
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
			var haz := String(g.ball.lie)
			if haz == "lava":
				_ground_fx(g.ball.pos, "lava", 1.0)
				_show_message("BOLA NA LAVA! · +%d" % RULES.penalty(), 1.8, VISUAL.CORAL)
			elif haz == "abismo":
				_ground_fx(g.ball.pos, "abismo", 1.0)
				_show_message("CAIU NO ABISMO! · +%d" % RULES.penalty(), 1.8, VISUAL.CORAL)
			else:
				_show_message("FORA · +%d" % RULES.penalty(), 1.8, VISUAL.CORAL)
			g.ball.pos = g.safe
			g.ball.state = "parada"
			g.ball.lie = String(ground.call(g.safe.x, g.safe.z).lie)
		_:
			g.ball.state = "parada"
			var moved_playable := _ensure_playable_lie(g)
			var lie_name: String = {"fairway": "FAIRWAY", "rough": "ROUGH", "bunker": "BUNKER", "green": "GREEN", "tee": "TEE", "lama": "LAMA", "mato": "MATO", "duna": "DUNA", "calcada": "CALÇADA", "telhado": "TELHADO", "agua": "ÁGUA"}.get(g.ball.lie, String(g.ball.lie).to_upper())
			if not moved_playable and not _quaked and (not race or g.own):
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
		"loft": g.loft,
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
	# A plain shot first; when none ends in play (a mountain face, a river
	# short of the plateau), the high one over it.
	var plan := {}
	var high := card.duplicate()
	high["loft"] = float(RULES.tuning().get("inclinacao", {}).get("bot", 18.0))
	var chosen_loft := 0.0
	for try_card: Dictionary in ([card, high] if String(RULES.club(club).id) != RULES.PUTTER else [card]):
		for target in targets:
			plan = _plan_to(g, club, target, felt, try_card)
			if plan.safe:
				break
		chosen_loft = float(try_card.get("loft", 0.0))
		if plan.safe:
			break
	if not plan.safe:
		plan = _plan_to(g, club, targets.back(), felt, card)
		chosen_loft = 0.0
	# Its own mistakes: técnica keeps them small.
	var sloppiness := 0.035 * ATTR.spread_scale(float(card.tecnica))
	var accuracy: float = clampf(_rng.randfn(0.0, sloppiness), -0.12, 0.12)
	# Power off by a share of the shot (a short putt stays short).
	var power_error := _rng.randfn(0.0, 0.05 * ATTR.spread_scale(float(card.tecnica)))
	return {"club": club, "aim": plan.aim, "power": clampf(float(plan.power) * (1.0 + power_error), 0.02, 1.0), "accuracy": accuracy, "loft": chosen_loft}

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
		# Turn toward the side the ball missed (wind, slope); a ball that
		# rolled back down a mountain face says nothing about the line (and
		# would turn the aim around, back over the river).
		var went := Vector2(end.x - from.x, end.z - from.z)
		if went.dot(Vector2(direction.x, direction.z)) < 3.0:
			continue
		var want := atan2(target.x - from.x, target.z - from.z)
		var got := atan2(end.x - from.x, end.z - from.z)
		direction = direction.rotated(Vector3.UP, clampf(wrapf(want - got, -PI, PI) * 0.9, -0.5, 0.5))
	var ball := _simulate_ball(g, club, direction, power, felt, card)
	var safe: bool = ball.state not in ["agua", "fora"] and String(ground_still.call(ball.pos.x, ball.pos.z).lie) not in ["agua", "fora"]
	# A shot that comes back off a tree, far short of where it was meant to go,
	# is not safe either.
	if ball.hits > 0 and Vector2(ball.pos.x - target.x, ball.pos.z - target.z).length() > 25.0:
		safe = false
	# Nor one that comes back down a mountain face: under a third of the way
	# to where it was meant to go (or behind where it started).
	var meant := Vector2(from.x - target.x, from.z - target.z).length()
	if Vector2(ball.pos.x - target.x, ball.pos.z - target.z).length() > meant * 0.7 + 2.0:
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
	if DisplayServer.get_name() != "headless":
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE

func _bot_swing() -> void:
	var g := golfers[current]
	if chaos and g.energy >= 1.0 and bool(CHAOS.tuning().get("bot_terremoto", true)):
		g.armed = _quake_would_hit(g, float(_bot_plan.power))
		if g.armed:
			_show_message("%s ARMOU O TERREMOTO" % g.name.to_upper(), 1.2, VISUAL.CORAL)
	power_mark = float(_bot_plan.power)
	g.loft = float(_bot_plan.get("loft", 0.0))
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
		_place_roaming_animals()
	for g in golfers:
		if g.motion == null:
			continue
		g.anim_t += dt
		var length: float = {"golfe_swing": 1.15, "golfe_putt": 0.9, "golfe_comemora": 0.9, "jump": 0.75}.get(g.anim, 1.0)
		var back: Vector2 = MOVES.recovery(g.anim)
		if g.anim in ["golfe_swing", "golfe_putt"] and g.anim_t > length + back.y:
			g.anim = "golfe_postura"
		var looping: bool = g.anim in ["golfe_postura", "golfe_comemora", "idle", "jog", "sprint"]
		var phase := -1.0 if looping else clampf(g.anim_t / length, 0.0, 1.0)
		if g.anim in ["golfe_postura", "idle"]:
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
			var pace := clampf(g.roam_speed / 7.2, 0.7, 1.5) if g.anim in ["jog", "sprint"] else 1.0
			g.motion.animate(g.anim, dt, pace, true, -1.0, true)
		elif g.anim == "jump":
			g.motion.animate("jump", dt, 1.0, false, phase, false)
		elif g.anim in ["golfe_swing", "golfe_putt"] and g.anim_t > length + back.x:
			var recovery := smoothstep(length + back.x, length + back.y, g.anim_t)
			g.motion.animate(g.anim + "_recupera", dt, 1.0, false, recovery, true)
		else:
			g.motion.animate_action(g.anim, dt, phase, float(MOVES.CONTACT.get(g.anim, -1.0)))
		if g.anim in ["golfe_postura", "golfe_swing", "golfe_putt"] and not g.body_air and g.dead_left <= 0.0:
			if g.anim == "golfe_swing":
				_transfer_swing_weight(g, phase, length)
			_pose_feet_on_lie(g)
		_sync_club_visual(g)
		_pose_club(g)
		_pose_weapon(g)
		g.ball_mesh.position = _visible_ball_center(g.ball.pos, g.ball.lie, g.ball.moving())
		if g.ball.moving():
			var flat_v := Vector3(g.ball.vel.x, 0.0, g.ball.vel.z)
			if flat_v.length_squared() > 0.0004:
				var axis := flat_v.normalized().cross(Vector3.DOWN).normalized()
				var spin_sign := -1.0 if g.ball.state == "voo" and g.ball.backspin > 0.0 else 1.0
				var spin_speed := flat_v.length() / maxf(BALL_SHOWN, 0.04)
				g.ball_mesh.rotate(axis, spin_sign * minf(spin_speed, 32.0) * dt)
		g.ball_mesh.visible = not g.holed
		_item_look(g)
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
	var using_weapon := _is_holding_weapon_out(g)
	var holding_club := g.anim in ["golfe_postura", "golfe_swing", "golfe_putt", "golfe_comemora"] and not g.body_air and g.dead_left <= 0.0 and not using_weapon
	g.club_mesh.visible = skeleton != null and g.node.visible and not g.holed and holding_club
	if skeleton == null or not holding_club:
		var free_guard := BODY_GUARD.of(g.node)
		if free_guard != null:
			free_guard.release("taco")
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
		stroke_target = _club_ball_target(ball_point, g.ball.lie, flat_aim, 0.042 if addressing else 0.014)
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

## Arrows showing the green's break on the green, AND vivid 3D steep-terrain
## slope arrows around the golfer/ball on mountainous slopes so surrounding
## inclines always read clearly.
func _update_slope_grid() -> void:
	if _slope_grid == null or hole_data.is_empty():
		return
	_slope_grid.visible = false
	var lines := ImmediateMesh.new()
	var on_green := not _roaming and current >= 0 and String(golfers[current].ball.lie) == "green"
	if on_green:
		var pin := COURSE.pin(hole_data)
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
		return
	# Steep surrounding mountain terrain indicators around the running golfer or active ball.
	var you := own_golfer()
	var center := Vector3.INF
	if _roaming and you != null and you.node != null:
		center = you.node.position
	elif current >= 0:
		center = golfers[current].ball.pos
	if not center.is_finite():
		return
	_slope_anchor = center
	var has_any := false
	var span := 28.0
	var step := 4.0
	var gx := -span
	while gx <= span:
		var gz := -span
		while gz <= span:
			if gx * gx + gz * gz <= span * span:
				var wx := center.x + gx
				var wz := center.z + gz
				var fall := COURSE.slope(hole_data, wx, wz)
				var mag := fall.length()
				if mag > 0.10:
					if not has_any:
						lines.surface_begin(Mesh.PRIMITIVE_LINES)
						has_any = true
					var y0 := COURSE.height(hole_data, wx, wz) + 0.16
					var d2 := fall / mag
					var len_m := clampf(mag * 4.2, 0.65, 2.2)
					var y1 := COURSE.height(hole_data, wx + d2.x * len_m, wz + d2.y * len_m) + 0.16
					var p0 := Vector3(wx, y0, wz)
					var p1 := Vector3(wx + d2.x * len_m, y1, wz + d2.y * len_m)
					var w_steep := clampf((mag - 0.10) / 0.28, 0.0, 1.0)
					var tint := Color(VISUAL.YELLOW, 0.55).lerp(Color(VISUAL.CORAL, 0.95), w_steep)
					lines.surface_set_color(tint)
					lines.surface_add_vertex(p0)
					lines.surface_set_color(tint)
					lines.surface_add_vertex(p1)
					# Arrowhead chevron pointing downhill.
					var side := Vector3(-d2.y, 0.0, d2.x) * 0.34
					var back := (p0 - p1).normalized() * 0.42
					lines.surface_set_color(tint)
					lines.surface_add_vertex(p1)
					lines.surface_set_color(tint)
					lines.surface_add_vertex(p1 + back + side)
					lines.surface_set_color(tint)
					lines.surface_add_vertex(p1)
					lines.surface_set_color(tint)
					lines.surface_add_vertex(p1 + back - side)
			gz += step
		gx += step
	if has_any:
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
	_crosshair = WeaponCrosshair.new()
	_crosshair.name = "MiraArma"
	_crosshair.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_crosshair.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_crosshair.visible = false
	_hud.add_child(_crosshair)
	_locator = BallLocator.new()
	_locator.name = "SuaBola"
	_locator.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_locator.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_hud.add_child(_locator)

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
		var tilt := "" if String(club.id) == RULES.PUTTER else " · inclinação %+d° (W/S)" % roundi(g.loft)
		_info_label.text = "até %d m · buraco a %d m · tacada %d%s" % [roundi(reach), roundi(_distance(g)), g.strokes + 1, tilt]
	_meter.set("mark", mark)
	var phase := _phase()
	_meter.set("power", power_mark if phase in ["precisao", "tacada"] else -1.0)
	_meter.set("active", phase in ["forca", "precisao"])
	_meter.set("zone", RULES.perfect_zone(float(_card(golfers[current]).tecnica) if current >= 0 else 1.0))
	_meter.queue_redraw()
	_update_command_rows(phase)
	_update_chaos_hud()
	_update_crosshair()
	_update_viewmodel(get_physics_process_delta_time())
	_update_ball_locator()
	_update_map()

## Where this screen's ball is: a tag over it when in sight, an arrow on
## the edge of the screen toward it when not; with the meters from the
## athlete to it. Hidden while standing at it or while it flies (the camera
## follows it then).
func _update_ball_locator() -> void:
	if _locator == null or camera == null:
		return
	var you := own_golfer()
	var show_it := you != null and not you.holed and not you.ball.moving() and not presenting \
		and state not in ["inicio", "fim_buraco", "fim"] and not _aiming_weapon
	var body := you.node.position if you != null and you.node != null else Vector3.ZERO
	var far := 0.0
	if show_it:
		far = Vector2(body.x - you.ball.pos.x, body.z - you.ball.pos.z).length()
		show_it = far > WALK_TO_BALL_DIST or viewing
	_locator.visible = show_it
	if not show_it:
		return
	var target := you.ball.pos + Vector3.UP * 0.4
	var centre := _hud.size * 0.5
	var screen := camera.unproject_position(target)
	var behind := camera.is_position_behind(target)
	var inner := Rect2(Vector2(70, 110), _hud.size - Vector2(140, 220))
	_locator.set("color", _own_color())
	_locator.set("text", "SUA BOLA · %d m" % roundi(far))
	if not behind and inner.has_point(screen):
		_locator.set("edge", false)
		_locator.set("at", screen)
	else:
		var way := screen - centre
		if behind:
			way = -way
		if way.length() < 1.0:
			way = Vector2.DOWN
		way = way.normalized()
		# Out to the edge of the inner rect along that way.
		var half := inner.size * 0.5
		var reach := minf(half.x / maxf(absf(way.x), 0.001), half.y / maxf(absf(way.y), 0.001))
		_locator.set("edge", true)
		_locator.set("at", inner.get_center() + way * reach)
		_locator.set("angle", way.angle())
	_locator.queue_redraw()

## This screen's golfer's colour (its ball on the map, its beacon, its pointer).
func _own_color() -> Color:
	var you := own_golfer()
	var i := golfers.find(you) if you != null else 0
	return COLORS[maxi(i, 0) % COLORS.size()]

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
	var overrides := {}
	for a in _animal_roam:
		overrides[int(a.k)] = a.pos
	_map.set("mover_overrides", overrides)
	var you := own_golfer()
	_map.set("runner_pos", you.node.position if (_roaming and you != null and you.dead_left <= 0.0) else Vector3.INF)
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
const CONTROLS_TEXT := "{esquerda}/{direita} ou analógico: mirar  •  {frente}/{tras}: inclinação da tacada (mais alta passa por cima das montanhas)  •  {taco_anterior}/{taco_proximo}: trocar de taco\nDepois da tacada você fica onde bateu: ande até a sua bola ({mover}, Espaço pula; nos rios use a ponte ou atravesse nadando)  •  {correr}: andar pelo mapa\n{ver_campo}: câmera livre (mover com {frente}/{tras}/{esquerda}/{direita}, girar com {taco_anterior}/{taco_proximo}, zoom na roda do mouse)\n{tacada}: tacada em 3 toques — começa, define a força, acerta a precisão perto da marca\nDurante o swing segure {frente} (topspin), {tras} (backspin), {esquerda}/{direita} (curva)\nModo Caos: {item} usa o item (armas miram em primeira pessoa), {especial} Terremoto"

func controls_text() -> String:
	return KEYS.fill("golfe", CONTROLS_TEXT)

## Commands of the moment on the card (painel_comandos.gd): the free
## camera, running on foot, the aim, each touch of the swing, the water.
func _update_command_rows(phase: String) -> void:
	if painel == null:
		return
	var own := current >= 0 and golfers[current].own
	var rows: Array = [["correr", "Correr pelo mapa"], ["ver_campo", "Ver o campo"]]
	if viewing:
		rows = [["mover", "Mover a câmera"], ["taco_anterior", "Girar à esquerda"], ["taco_proximo", "Girar à direita"],
			["roda", "Zoom"], ["ver_campo", "Voltar à tacada"]]
	elif _aiming_weapon:
		rows = [["mover", "Andar (1ª pessoa)"], ["tacada", "Atirar no centro da mira"], ["ver_campo", "Pular"], ["correr", "Guardar arma"]]
	elif _roaming:
		rows = [["mover", "Andar até a bola"], ["ver_campo", "Pular"], ["taco_anterior", "Girar câmera"], ["taco_proximo", "Girar câmera"],
			["correr", "Voltar à bola"]]
		if chaos:
			rows.append(["item", "Equipar / usar item"])
			rows.append(["especial", "Terremoto"])
	elif own and phase == "mira":
		rows = [["tacada", "Começar a tacada"], ["esquerda", "Mirar à esquerda"], ["direita", "Mirar à direita"],
			["frente", "Tacada mais alta"], ["tras", "Tacada mais baixa"],
			["taco_anterior", "Taco anterior"], ["taco_proximo", "Próximo taco"], ["correr", "Andar pelo mapa"], ["ver_campo", "Ver o campo"]]
		if String(golfers[current].ball.lie) == "agua":
			rows.push_front(["dropar", "Sair da água (+1)"])
		if chaos:
			rows.append(["item", "Usar item"])
			rows.append(["especial", "Terremoto"])
	elif own and phase == "forca":
		rows = [["tacada", "Clique: definir a força"]]
	elif own and phase == "precisao":
		rows = [["tacada", "Clique na marca: precisão"], ["frente", "Segure: topspin"], ["tras", "Segure: backspin"],
			["esquerda", "Segure: curva à esquerda"], ["direita", "Segure: curva à direita"]]
	painel.set_rows(rows)

## Tabs of the F1 sheet: aiming, running, the swing, the free camera (and Caos).
func _command_tabs() -> Array:
	var tabs: Array = [
		{"title": "Mira", "color": GOLF_GREEN, "items": [["esquerda", "Mirar à esquerda"], ["direita", "Mirar à direita"],
			["frente", "Tacada mais alta"], ["tras", "Tacada mais baixa"],
			["taco_anterior", "Taco anterior"], ["taco_proximo", "Próximo taco"], ["tacada", "Começar a tacada"],
			["correr", "Andar pelo mapa"], ["dropar", "Sair da água (+1)"], ["esc", "Pausa e controles"]]},
		{"title": "Swing", "color": VISUAL.YELLOW, "items": [["tacada", "3 cliques: começa, força, precisão"],
			["frente", "Segure: topspin"], ["tras", "Segure: backspin"], ["esquerda", "Curva à esquerda"],
			["direita", "Curva à direita"]]},
		{"title": "Explorar", "color": VISUAL.MINT, "items": [["correr", "Correr pelo mapa / voltar"], ["mover", "Correr"],
			["ver_campo", "Pular (correndo) / Câmera livre"], ["taco_anterior", "Girar câmera"], ["taco_proximo", "Girar câmera"]]},
	]
	if chaos:
		tabs.append({"title": "Caos", "color": VISUAL.CORAL, "items": [
			["especial", "Terremoto"],
			["item", "Item: foguete, ímã, fantasma, canhão, escudo, raio, guerra"],
			["tacada", "Com arma: atirar (mira em 1ª pessoa)"]]})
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

## The race starts on the hole: everyone gets ready at once with a hole-wide
## time limit; this screen follows its own golfer.
func _race_begin() -> void:
	state = "corrida"
	state_time = 0.0
	_race_left = RACE.hole_time_limit(int(hole_data.get("par", 4)))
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
		if g.holed or g.dead_left > 0.0:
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
	elif _roaming:
		_roam_camera(dt)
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

## [param g] is in the cup: its place, and the remaining clock tightens to the deadline.
func _race_arrive(g: Golfer) -> void:
	if g.race_place > 0:
		return
	_race_arrived += 1
	g.race_place = _race_arrived
	_show_message("%s CHEGOU EM %dº · +%d" % ["VOCÊ" if g.own else g.name.to_upper(), g.race_place, RACE.points_for(g.race_place)], 1.8, VISUAL.YELLOW)
	_race_left = minf(_race_left, RACE.deadline())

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
	g.loft = 0.0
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
		_check_walk_to_ball(g)
		aim = g.race_aim
		if not _must_walk_to_ball and not _roaming:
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
	g.loft = float(plan.get("loft", 0.0))
	_race_swing(g, RULES.swing(g.race_power, float(plan.accuracy), _card(g).tecnica))

## A person's aim in a race: this screen's stick or a LAN guest's.
func _race_aim(g: Golfer, dt: float) -> void:
	if g.own and (viewing or _roaming):
		return
	_loft_input(g, _race_axis(g).y, dt)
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
			if g.item != "":
				if CHAOS.is_instant_item(g.item) and g.race_phase in ["espera", "mira", "voo", "empurrada"]:
					_use_instant_item(g)
				elif g.race_phase == "mira":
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
	if g.dead_left > 0.0 or g.body_air or g.body_vel.length_squared() > 0.04 or (g.own and _roaming):
		return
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
	var mods := {}
	if chaos:
		mods = CHAOS.ball_mods(chaos_card).duplicate(true)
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

## The item boxes of the hole: a spinning "?" cube with a tall glowing light pillar
## so players spot them from the tee and know flying drives can grab them.
func _build_boxes() -> void:
	_boxes.clear()
	var paint := StandardMaterial3D.new()
	paint.albedo_color = VISUAL.YELLOW
	paint.emission_enabled = true
	paint.emission = VISUAL.YELLOW
	paint.emission_energy_multiplier = 0.45
	var beam_mat := StandardMaterial3D.new()
	beam_mat.albedo_color = Color(VISUAL.YELLOW, 0.16)
	beam_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	beam_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	beam_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	for spot in CHAOS.boxes(hole_data, race):
		var p: Vector2 = spot
		var y := float(COURSE.query(hole_data, p.x, p.y).h)
		var node := MeshInstance3D.new()
		node.name = "Caixa"
		var cube := BoxMesh.new()
		cube.size = Vector3.ONE * 1.35
		node.mesh = cube
		node.material_override = paint
		node.position = Vector3(p.x, y + 0.95, p.y)
		var beam := MeshInstance3D.new()
		var col := CylinderMesh.new()
		col.top_radius = 0.28
		col.bottom_radius = 0.65
		col.height = 11.0
		col.radial_segments = 12
		beam.mesh = col
		beam.material_override = beam_mat
		beam.position = Vector3(0.0, 5.2, 0.0)
		beam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		node.add_child(beam)
		for side in 4:
			var mark := Label3D.new()
			mark.text = "?"
			mark.font_size = 110
			mark.outline_size = 18
			VISUAL.world_label(mark, VISUAL.NIGHT)
			mark.outline_modulate = VISUAL.CREAM
			var normal := Vector3.FORWARD.rotated(Vector3.UP, side * PI * 0.5)
			mark.position = normal * 0.69
			mark.rotation.y = side * PI * 0.5 + PI
			node.add_child(mark)
		hole_node.add_child(node)
		_boxes.append({"p": p, "y": y, "taken": false, "respawn_at": -1.0, "node": node})

## The boxes still standing (for the mini map).
func _box_spots() -> Array:
	var spots: Array = []
	for box in _boxes:
		if not box.taken:
			spots.append(Vector3(box.p.x, 0, box.p.y))
	return spots

## A box a ball rolls, rests or flies low by — or an athlete running on foot
## beside it — goes to the owner (one item each: with one kept, the box stays).
func _take_boxes() -> void:
	var foot_r := float(CHAOS.tuning().get("caixas", {}).get("raio_pe", 3.8))
	for g in golfers:
		if g.holed or g.item != "":
			continue
		var ball_ok := String(g.ball.state) in ["voo", "rolando", "parada"]
		var foot_ok := race and g.node != null and g.node.visible and g.dead_left <= 0.0
		var foot2 := Vector2(g.node.position.x, g.node.position.z) if foot_ok else Vector2.INF
		var foot_y := g.node.position.y if foot_ok else 9999.0
		for box in _boxes:
			if box.taken:
				continue
			var by_ball := ball_ok and CHAOS.takes_box(g.ball.pos, box.p, float(box.y))
			var by_foot := foot_ok and foot2.distance_to(box.p) < foot_r and absf(foot_y - float(box.y)) < 3.8
			if not by_ball and not by_foot:
				continue
			box.taken = true
			box.respawn_at = -1.0
			box.relocate_at = COURSE.clock + CHAOS.box_respawn(race)
			(box.node as Node3D).visible = false
			g.item = CHAOS.draw_item(_rng, race)
			var prefix := "PEGOU NO MAPA" if by_foot and not by_ball else "PEGOU"
			var hint := " (F equipar mira!)" if g.own and g.item in WEAPON_ITEMS else ""
			_show_message("%s %s: %s%s" % ["VOCÊ" if g.own else g.name.to_upper(), prefix, CHAOS.ITEM_NAMES[g.item], hint], 1.8, VISUAL.MINT)
			_sound(SOUND_CHEER, -10.0, 1.1)
			if _map != null:
				_map.set("boxes", _box_spots())
			break

## Relocates collected boxes to brand-new random spots on the map and checks pickups every frame.
func _tick_boxes(_dt: float) -> void:
	if _boxes.is_empty():
		return
	var box_changed := false
	for box in _boxes:
		var reloc := float(box.get("relocate_at", -1.0))
		if box.taken and reloc > 0.0 and COURSE.clock >= reloc:
			var new_p := _random_box_spot(box.p)
			box.p = new_p
			box.y = float(COURSE.query(hole_data, new_p.x, new_p.y).h)
			box.taken = false
			box.relocate_at = -1.0
			box.respawn_at = -1.0
			var node: Node3D = box.node
			node.position = Vector3(new_p.x, float(box.y) + 0.95, new_p.y)
			node.visible = true
			box_changed = true
		elif box.taken and float(box.get("respawn_at", -1.0)) > 0.0 and COURSE.clock >= float(box.respawn_at):
			box.taken = false
			box.respawn_at = -1.0
			(box.node as Node3D).visible = true
			box_changed = true
	if box_changed and _map != null:
		_map.set("boxes", _box_spots())
	_take_boxes()

## Picks a random dry, playable spot across the entire hole at least 24 m from [param old_pos].
func _random_box_spot(old_pos: Vector2) -> Vector2:
	if hole_data.is_empty():
		return old_pos
	var path: Array = hole_data.path
	var tee2: Vector2 = path[0]
	var pin2: Vector2 = path[path.size() - 1]
	var corr := float(hole_data.get("corridor_half", 40.0))
	var margin := float(CHAOS.tuning().get("caixas", {}).get("margem", 14.0))
	for _attempt in 28:
		var frac := _rng.randf_range(0.10, 0.90)
		var base := CHAOS._along_path(path, frac)
		var ahead := CHAOS._path_dir(path, frac)
		var across := Vector2(-ahead.y, ahead.x)
		var side := _rng.randf_range(-corr * 0.92, corr * 0.92)
		var p := base + across * side
		if p.distance_to(old_pos) < 24.0:
			continue
		if p.distance_to(tee2) <= margin or p.distance_to(pin2) <= margin:
			continue
		var lie := COURSE.lie(hole_data, p.x, p.y)
		if lie not in ["fairway", "rough", "mato", "duna", "calcada"]:
			continue
		if COURSE.query(hole_data, p.x, p.y, true).has("solid"):
			continue
		var crowded := false
		for other in _boxes:
			if not other.taken and (other.p as Vector2).distance_to(p) < 10.0:
				crowded = true
				break
		if not crowded:
			return p
	return old_pos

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

## Initializes free-roaming capybaras and caramelo dogs for the current hole so
## they actively patrol, wander across the fairway, and chase nearby balls.
func _init_animals() -> void:
	_animal_roam.clear()
	var movers: Array = hole_data.get("movers", [])
	for k in movers.size():
		var m: Array = movers[k]
		var kind := String(m[2])
		if kind not in CHAOS.THIEF_ANIMALS:
			continue
		var a: Vector2 = m[0]
		var b: Vector2 = m[1]
		var phase := fmod(float(k) * 0.37, 1.0)
		var dir := (b - a).normalized() if a.distance_to(b) > 0.05 else Vector2(1.0, 0.0)
		_animal_roam.append({
			"k": k,
			"kind": kind,
			"pos": a.lerp(b, phase),
			"dir": dir,
			"home_a": a,
			"home_b": b,
			"home_t": phase,
			"home_sign": 1.0,
			"carry_dir": dir,
			"carrying": null,
			"chasing": false,
			"wander_t": float(k) * 1.7,
		})

## Live AI for capybaras & caramelos (runs in both normal Golf and Chaos):
## they wander around the hole, spot ANY resting or slow-rolling ball within
## reach — even off-turn when a golfer is stopped — run straight toward it,
## scoop it onto their back, and trot away!
func _tick_animals(dt: float) -> void:
	if _animal_roam.is_empty() or hole_data.is_empty():
		return
	var cfg: Dictionary = CHAOS.tuning().get("capivara", {})
	var mult := float(cfg.get("invasao_mult", 1.45)) if (chaos and chaos_card == "invasao") else 1.0
	var cap_detect := maxf(28.0, float(cfg.get("raio", 14.0)) * 2.0) * mult
	var dog_detect := maxf(24.0, float(cfg.get("raio_caramelo", 11.5)) * 2.0) * mult
	var pin := COURSE.pin(hole_data)
	var pin2 := Vector2(pin.x, pin.z)
	var area := COURSE.bounds(hole_data).grow(-14.0)
	for a in _animal_roam:
		var kind := String(a.kind)
		var pos: Vector2 = a.pos
		var dir: Vector2 = a.dir
		a.wander_t = float(a.wander_t) + dt
		# 1. Currently carrying a stolen ball: trot away across safe terrain.
		if a.carrying != null:
			var still_riding := _rides.any(func(r: Dictionary) -> bool: return r.g == a.carrying and r.get("roam", null) == a)
			if not still_riding:
				a.carrying = null
			else:
				var carry_speed := 4.4 if kind == "caramelo" else 3.7
				var cdir: Vector2 = a.carry_dir
				var next := pos + cdir * carry_speed * dt
				var ahead := pos + cdir * 3.5
				var ahead_lie := COURSE.lie(hole_data, ahead.x, ahead.y)
				if not area.has_point(ahead) or ahead_lie in ["agua", "lava", "abismo", "fora"]:
					cdir = cdir.rotated(1.1)
					a.carry_dir = cdir
					next = pos + cdir * carry_speed * dt
				a.pos = next
				a.dir = cdir.normalized()
				a.chasing = true
				continue
		# 2. Scan all golfers' balls (even off-turn and stopped!) for a chase target.
		var detect := cap_detect if kind == "capivara" else dog_detect
		var target: Golfer = null
		var best_d := detect
		for g in golfers:
			if g.holed or _rides.any(func(r: Dictionary) -> bool: return r.g == g):
				continue
			if COURSE.clock < g.ride_cooldown_until:
				continue
			if race and g.race_phase in ["forca", "precisao", "tacada"]:
				continue
			if not race and current >= 0 and golfers[current] == g and state in ["forca", "precisao", "tacada"]:
				continue
			if g.ball.moving() and not (String(g.ball.state) == "rolando" and g.ball.vel.length() < 5.5):
				continue
			var b2 := Vector2(g.ball.pos.x, g.ball.pos.z)
			var d := pos.distance_to(b2)
			if d < best_d:
				best_d = d
				target = g
		if target != null:
			var b2 := Vector2(target.ball.pos.x, target.ball.pos.z)
			var to_ball := b2 - pos
			var dist := to_ball.length()
			a.chasing = true
			if dist <= 2.35:
				var animal_label := "O CARAMELO" if kind == "caramelo" else "A CAPIVARA"
				if target.shield:
					target.shield = false
					target.ride_cooldown_until = COURSE.clock + CHAOS.ride_cooldown()
					_shield_pop_fx(target.ball.pos)
					_sound(SOUND_BOUNCE, -2.0, 1.8)
					_show_message("ESCUDO DE %s ESPANTOU %s!" % ["VOCÊ" if target.own else target.name.to_upper(), animal_label], 1.8, VISUAL.MINT)
					var flee := (pos - b2).normalized() if dist > 0.05 else Vector2(1.0, 0.0)
					a.pos = pos + flee * 5.0
					a.dir = flee
					continue
				target.ball.vel = Vector3.ZERO
				target.ball.state = "parada"
				# Carry the ball away from the hole to really disrupt the golfer!
				var away_pin := (b2 - pin2).normalized() if b2.distance_to(pin2) > 1.0 else Vector2(1.0, 0.0)
				var side_angle := _rng.randf_range(-0.9, 0.9)
				a.carry_dir = away_pin.rotated(side_angle).normalized()
				a.carrying = target
				a.dir = a.carry_dir
				_rides.append({"g": target, "k": int(a.k), "kind": kind, "until": COURSE.clock + CHAOS.ride_time(), "from": target.ball.pos, "roam": a})
				_sound(SOUND_BOUNCE, -6.0, 1.45)
				_show_message("%s PEGOU E LEVOU A BOLA DE %s!" % [animal_label, "VOCÊ" if target.own else target.name.to_upper()], 2.0, VISUAL.YELLOW)
				continue
			var chase_dir := to_ball / maxf(dist, 0.001)
			var chase_speed := 6.0 if kind == "caramelo" else 5.2
			var step_to := pos + chase_dir * minf(chase_speed * dt, dist)
			var step_lie := COURSE.lie(hole_data, step_to.x, step_to.y)
			if step_lie in ["lava", "abismo"]:
				chase_dir = chase_dir.rotated(0.95)
				step_to = pos + chase_dir * chase_speed * dt
			a.pos = step_to
			a.dir = chase_dir
			continue
		# 3. Free patrol & playful meandering across the fairway when no ball is close.
		a.chasing = false
		var ha: Vector2 = a.home_a
		var hb: Vector2 = a.home_b
		var seg_len := maxf(ha.distance_to(hb), 1.0)
		var patrol_speed := 3.1 if kind == "caramelo" else 2.5
		var t := float(a.home_t) + float(a.home_sign) * (patrol_speed * dt / seg_len)
		if t >= 1.0:
			t = 1.0
			a.home_sign = -1.0
		elif t <= 0.0:
			t = 0.0
			a.home_sign = 1.0
		a.home_t = t
		var base_way := (hb - ha).normalized()
		var perp := Vector2(-base_way.y, base_way.x)
		var goal := ha.lerp(hb, t) + perp * (sin(float(a.wander_t) * 0.75) * 4.5)
		var to_goal := goal - pos
		if to_goal.length() > 0.15:
			var step_dir := to_goal.normalized()
			var next_p := pos + step_dir * minf(patrol_speed * dt, to_goal.length())
			if COURSE.lie(hole_data, next_p.x, next_p.y) not in ["agua", "lava", "abismo", "fora"]:
				a.pos = next_p
			a.dir = step_dir
		else:
			a.dir = dir

## Applies live roaming animal positions onto the 3D mover nodes in hole_node.
func _place_roaming_animals() -> void:
	if hole_node == null or _animal_roam.is_empty():
		return
	var nodes: Array = hole_node.get_meta("movers", [])
	for a in _animal_roam:
		var k := int(a.k)
		if k < 0 or k >= nodes.size():
			continue
		var node: Node3D = nodes[k]
		if node == null:
			continue
		var p: Vector2 = a.pos
		var d: Vector2 = a.dir
		var y := COURSE.height(hole_data, p.x, p.y)
		node.position = Vector3(p.x, y, p.y)
		if d.length_squared() > 0.0001:
			node.rotation.y = atan2(-d.x, -d.y)
		var body := node.get_node_or_null("Corpo") as Node3D
		if body != null:
			var bob_rate := 14.0 if bool(a.chasing) else 9.0
			body.position.y = (0.07 if bool(a.chasing) else 0.04) * absf(sin(COURSE.clock * bob_rate + float(k)))

## Capybaras and caramelo dogs snatch nearby resting or slow-rolling balls —
## even when a golfer is stopped and waiting for their turn — unless protected by ESCUDO.
func _capybaras(only: Golfer = null) -> void:
	var movers: Array = hole_data.get("movers", [])
	for g in golfers:
		if only != null and g != only:
			continue
		if g.holed or _rides.any(func(r: Dictionary) -> bool: return r.g == g):
			continue
		if COURSE.clock < g.ride_cooldown_until:
			continue
		# Never steal a ball right out of an active mid-swing meter/contact.
		if race and g.race_phase in ["forca", "precisao", "tacada"]:
			continue
		if not race and current >= 0 and golfers[current] == g and state in ["forca", "precisao", "tacada"]:
			continue
		if g.ball.moving() and not (String(g.ball.state) == "rolando" and g.ball.vel.length() < 5.2):
			continue
		var k := CHAOS.capybara_near(hole_data, g.ball.pos, COURSE.clock, chaos_card)
		if k < 0:
			continue
		var kind := String(movers[k][2]) if k < movers.size() else "capivara"
		var animal_label := "O CARAMELO" if kind == "caramelo" else "A CAPIVARA"
		if g.shield:
			g.shield = false
			g.ride_cooldown_until = COURSE.clock + CHAOS.ride_cooldown()
			_shield_pop_fx(g.ball.pos)
			_sound(SOUND_BOUNCE, -2.0, 1.8)
			_show_message("ESCUDO DE %s ESPANTOU %s!" % ["VOCÊ" if g.own else g.name.to_upper(), animal_label], 1.8, VISUAL.MINT)
			continue
		g.ball.vel = Vector3.ZERO
		g.ball.state = "parada"
		_rides.append({"g": g, "k": k, "kind": kind, "until": COURSE.clock + CHAOS.ride_time(), "from": g.ball.pos})
		_show_message("%s LEVOU A BOLA DE %s!" % [animal_label, "VOCÊ" if g.own else g.name.to_upper()], 1.8, VISUAL.YELLOW)

## The balls riding capybaras / caramelos: on their backs, then dropped where they are
## (back where they were taken if that is water, lava, abyss or out).
func _ride() -> void:
	for ride in _rides.duplicate():
		var g: Golfer = ride.g
		var p: Vector2
		var dir: Vector2
		if ride.has("roam") and ride.roam is Dictionary:
			var roam: Dictionary = ride.roam
			p = roam.pos
			dir = roam.dir
		else:
			var now := COURSE.mover_at(hole_data, int(ride.k), COURSE.clock)
			p = now.p
			dir = now.dir
		var y := float(ground.call(p.x, p.y).h)
		g.ball.pos = Vector3(p.x, y + 0.95, p.y)
		if COURSE.clock < float(ride.until):
			continue
		_rides.erase(ride)
		if ride.has("roam") and ride.roam is Dictionary:
			(ride.roam as Dictionary).carrying = null
		g.ride_cooldown_until = COURSE.clock + CHAOS.ride_cooldown()
		var drop := p - dir * 1.4
		var below: Dictionary = ground.call(drop.x, drop.y)
		g.ball.state = "parada"
		g.ball.vel = Vector3.ZERO
		var kind := String(ride.get("kind", "capivara"))
		var animal_label := "O CARAMELO" if kind == "caramelo" else "A CAPIVARA"
		if String(below.lie) in ["agua", "fora", "lava", "abismo"]:
			g.ball.pos = ride.from
			g.ball.lie = String(ground.call(g.ball.pos.x, g.ball.pos.z).lie)
			_show_message("%s DESISTIU" % animal_label, 1.2, VISUAL.MUTED)
		else:
			g.ball.pos = Vector3(drop.x, float(below.h), drop.y)
			g.ball.lie = String(below.lie)
			_ensure_playable_lie(g)
		# If the golfer whose ball was carried is currently aiming, refresh their pose & aim.
		if not race and current >= 0 and golfers[current] == g and state == "mira" and not _roaming:
			aim = start_aim(hole_data, g.ball.pos)
			_place_golfers()
			_update_landing_marker()

## Steps scheduled war bombardment shells (works in both normal Golf and Chaos).
func _tick_barrage(dt: float) -> void:
	for shell in _barrage.duplicate():
		shell.delay = float(shell.delay) - dt
		var warn: Node3D = shell.get("warn", null)
		if warn != null and is_instance_valid(warn):
			# The warning on the ground pulses faster as the shell comes down.
			var left := maxf(float(shell.delay), 0.0)
			var rate := lerpf(16.0, 5.0, clampf(left / maxf(float(shell.get("warn_time", 2.0)), 0.01), 0.0, 1.0))
			var pulse := 0.92 + 0.08 * sin(COURSE.clock * rate)
			warn.scale = Vector3(pulse, 1.0, pulse)
		if float(shell.delay) <= 0.0:
			_barrage.erase(shell)
			if warn != null and is_instance_valid(warn):
				warn.queue_free()
			_detonate_shell(shell)

## A red circle on the ground where a shell will fall ([param radius] m),
## shown for the time it takes to come down: everyone sees it coming.
func _bomb_warning(spot: Vector3, radius: float) -> Node3D:
	if DisplayServer.get_name() == "headless":
		return null
	var node := Node3D.new()
	node.position = spot + Vector3.UP * 0.12
	var ring := MeshInstance3D.new()
	var torus := TorusMesh.new()
	torus.inner_radius = radius - 0.35
	torus.outer_radius = radius
	torus.rings = 48
	torus.ring_segments = 6
	ring.mesh = torus
	ring.scale = Vector3(1.0, 0.15, 1.0)
	var paint := StandardMaterial3D.new()
	paint.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	paint.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	paint.albedo_color = Color(VISUAL.CORAL, 0.9)
	paint.no_depth_test = true
	ring.material_override = paint
	ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.add_child(ring)
	var disc := MeshInstance3D.new()
	var plate := CylinderMesh.new()
	plate.top_radius = radius
	plate.bottom_radius = radius
	plate.height = 0.02
	plate.radial_segments = 40
	disc.mesh = plate
	var fill := StandardMaterial3D.new()
	fill.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	fill.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	fill.albedo_color = Color(VISUAL.CORAL, 0.22)
	disc.material_override = fill
	disc.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.add_child(disc)
	var mark := Label3D.new()
	mark.text = "!"
	mark.font_size = 160
	mark.outline_size = 24
	VISUAL.world_label(mark, VISUAL.CORAL)
	mark.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	mark.no_depth_test = true
	mark.position = Vector3.UP * 3.0
	node.add_child(mark)
	add_child(node)
	return node

## Schedules a shell on [param spot] in [param delay] s with its warning.
func _schedule_shell(spot: Vector3, attacker: Golfer, delay: float, radius: float, mild: bool) -> void:
	_barrage.append({"spot": spot, "attacker": attacker, "delay": delay, "warn_time": delay, "radius": radius,
		"mild": mild, "warn": _bomb_warning(spot, radius)})

## Per-frame Chaos systems: extra track-based capybara check and hole-card strikes.
func _chaos_tick(dt: float) -> void:
	_capybaras()
	# Periodic Chaos card strikes (Tempestade / Zona de Guerra).
	if chaos_card in ["tempestade", "guerra"] and state in ["mira", "forca", "precisao", "bot", "voo", "corrida"]:
		_card_event_timer -= dt
		if _card_event_timer <= 0.0:
			var cfg: Dictionary = CHAOS.tuning().get("eventos_carta", {})
			var interval := float(cfg.get("tempestade_intervalo" if chaos_card == "tempestade" else "guerra_intervalo", 7.0))
			_card_event_timer = interval * _rng.randf_range(0.85, 1.2)
			_trigger_card_hazard()

# -------------------------------------------- free-run, knockback & deaths ---
## Toggles free-run exploration mode so the player can run across the map,
## jump over hazards, and grab item boxes on foot.
func set_roaming(on: bool) -> void:
	var you := own_golfer()
	if (on and not race) or you == null or you.holed or hole_data.is_empty():
		_roaming = false
		return
	if on == _roaming:
		return
	if on:
		viewing = false
		_roaming = true
		if not you.free_pos.is_finite():
			you.free_pos = you.node.position
			you.free_yaw = you.node.rotation.y
		var fwd := -camera.global_basis.z if camera != null else aim
		fwd.y = 0.0
		fwd = fwd.normalized() if fwd.length() > 0.01 else Vector3.FORWARD
		_roam_cam_yaw = atan2(-fwd.x, -fwd.z)
		_landing_marker.visible = false
		_show_message("MODO CORRIDA · WASD mover · Espaço pular · Pegue caixas!", 1.8, VISUAL.MINT)
	else:
		_roaming = false
		_aiming_weapon = false
		you.roam_speed = 0.0
		if not you.body_air and you.dead_left <= 0.0:
			you.free_pos = Vector3.INF
			you.body_vel = Vector3.ZERO
			_place_golfers()
		if current >= 0 and golfers[current] == you and state == "mira" and not autoplay:
			_update_landing_marker()

## Checks whether [param g] (the local golfer) must walk/climb up to their ball
## before swinging: triggers automatically whenever their character is farther
## than WALK_TO_BALL_DIST from the ball.
func _check_walk_to_ball(g: Golfer) -> void:
	if not race or not require_walk_to_ball or autoplay or is_guest() or g == null or not g.own or g.holed:
		_must_walk_to_ball = false
		if _roaming and not _aiming_weapon:
			set_roaming(false)
		return
	var body_pos := g.free_pos if g.free_pos.is_finite() else (g.node.position if g.node != null else g.ball.pos)
	var dist := Vector2(body_pos.x - g.ball.pos.x, body_pos.z - g.ball.pos.z).length()
	if dist > WALK_TO_BALL_DIST:
		_must_walk_to_ball = true
		if not g.free_pos.is_finite():
			g.free_pos = body_pos
		if not _roaming:
			set_roaming(true)
		_show_message("ANDE E ESCALE ATÉ A SUA BOLA (%d m) PARA JOGAR!" % roundi(dist), 2.4, VISUAL.YELLOW)
	else:
		_must_walk_to_ball = false
		if _roaming and not _aiming_weapon:
			set_roaming(false)

## Called automatically the moment the local golfer walks within REACH_BALL_DIST of their ball.
func _arrive_at_ball() -> void:
	var you := own_golfer()
	if you == null:
		return
	_must_walk_to_ball = false
	if _aiming_weapon:
		stow_weapon(you)
	_roaming = false
	you.roam_speed = 0.0
	you.free_pos = Vector3.INF
	you.body_vel = Vector3.ZERO
	aim = start_aim(hole_data, you.ball.pos)
	_place_golfers()
	if current >= 0 and golfers[current] == you and state == "mira" and not autoplay:
		_update_landing_marker()
	_show_message("CHEGOU NA BOLA! PODE MIRAR E BATER!", 1.4, VISUAL.MINT)

func _update_ball_beacon() -> void:
	if _ball_beacon == null:
		return
	var you := own_golfer()
	var far := you != null and you.node != null and Vector2(you.node.position.x - you.ball.pos.x, you.node.position.z - you.ball.pos.z).length() > WALK_TO_BALL_DIST
	var show_it := (_must_walk_to_ball or far) and you != null and not you.holed and not you.ball.moving()
	_ball_beacon.visible = show_it
	if show_it:
		_ball_beacon.position = you.ball.pos
		var ring := _ball_beacon.get_node_or_null("Anel") as Node3D
		if ring != null:
			var s := 1.0 + 0.08 * sin(COURSE.clock * 5.0)
			ring.scale = Vector3(s, 1.0, s)

## Ensures [param g]'s resting ball is never trapped in an impossible-to-hit spot
## (inside/against trees, rocks, buildings, props, or unclimbably steep cliff walls).
func _ensure_playable_lie(g: Golfer) -> bool:
	if g == null or g.holed or hole_data.is_empty():
		return false
	if String(g.ball.state) != "parada" or String(g.ball.lie) == "agua":
		return false
	var check := COURSE.playable_spot(hole_data, g.ball.pos)
	if not bool(check.moved):
		return false
	g.ball.pos = check.pos
	g.ball.lie = String(check.lie)
	if not race or g.own:
		_show_message("BOLA MOVIDA PARA LOCAL JOGÁVEL", 1.6, VISUAL.MINT)
	return true

func _roam_jump() -> void:
	var you := own_golfer()
	if you == null or you.dead_left > 0.0 or you.body_air:
		return
	if not you.free_pos.is_finite():
		you.free_pos = you.node.position
	# Extra upward scramble impulse so players can climb steep mountain ledges!
	you.body_vel.y = 9.2
	you.body_air = true
	you.anim = "jump"
	you.anim_t = 0.0
	_sound(SOUND_BOUNCE, -10.0, 1.35)

## Runs & climbs the local player's character freely across the mountainous course
## (auto-activates when pressing WASD off-turn, or when walking to the ball!).
func _tick_roam(dt: float) -> void:
	if not race or autoplay or is_guest() or hole_data.is_empty():
		return
	var you := own_golfer()
	if you == null or you.holed or you.dead_left > 0.0:
		return
	var move := KEYS.move("golfe")
	var waiting_off_turn := not race and state in ["bot", "voo", "resultado"] and (current < 0 or golfers[current] != you)
	if not _roaming and not viewing and waiting_off_turn and move.length() > 0.25:
		set_roaming(true)
	if not _roaming or viewing:
		return
	var turn := float(KEYS.held("golfe", "taco_proximo")) - float(KEYS.held("golfe", "taco_anterior"))
	var right_stick := KEYS.stick(JOY_AXIS_RIGHT_X, JOY_AXIS_RIGHT_Y)
	turn += right_stick.x
	_roam_cam_yaw -= turn * 2.1 * dt
	# Automatically swing the camera behind the character as you curve left/right
	# while circulating around the map (just like basketball / 3rd-person traversal).
	if not _aiming_weapon and absf(move.x) > 0.12:
		_roam_cam_yaw -= move.x * 1.45 * dt
	if absf(right_stick.y) > 0.05:
		_weapon_pitch = clampf(_weapon_pitch - right_stick.y * 1.4 * dt, -(FP_PITCH if _aiming_weapon else 0.55), FP_PITCH if _aiming_weapon else 0.65)
	if not you.free_pos.is_finite():
		you.free_pos = you.node.position
	var fwd := Vector3(-sin(_roam_cam_yaw), 0.0, -cos(_roam_cam_yaw))
	var right := fwd.cross(Vector3.UP)
	var wish := right * move.x - fwd * move.y
	if wish.length() > 1.0:
		wish = wish.normalized()
	var base_speed := 10.5 if _aiming_weapon else 13.4
	# Allow horizontal steering even mid-air (with reduced control if knocked fast).
	var knocked_fast := Vector2(you.body_vel.x, you.body_vel.z).length() > 13.5
	if not knocked_fast:
		if wish.length() > 0.08:
			# Mountain climbing resistance: steep uphill slopes slow stride slightly
			# while remaining fully climbable so players physically scale every peak!
			var cur_h := COURSE.height(hole_data, you.free_pos.x, you.free_pos.z)
			var probe_x := you.free_pos.x + wish.x * 1.2
			var probe_z := you.free_pos.z + wish.z * 1.2
			var slope_up := maxf(0.0, (COURSE.height(hole_data, probe_x, probe_z) - cur_h) / 1.2)
			var climb_mult := clampf(1.0 - slope_up * 0.42, 0.58, 1.0)
			var run_speed := base_speed * climb_mult
			# Wading through a river or a lake (the bridge is the quick way).
			if COURSE.lie(hole_data, you.free_pos.x, you.free_pos.z) == "agua" and not COURSE.on_bridge(hole_data, you.free_pos.x, you.free_pos.z):
				run_speed *= WADE_SPEED
			var next_x := you.free_pos.x + wish.x * run_speed * dt
			var next_z := you.free_pos.z + wish.z * run_speed * dt
			# Golfe Normal: lava and chasms stop the athlete at their edge.
			if chaos or COURSE.lie(hole_data, next_x, next_z) not in ["lava", "abismo"]:
				you.free_pos.x = next_x
				you.free_pos.z = next_z
			var target_yaw := atan2(fwd.x, fwd.z) if _aiming_weapon else atan2(wish.x, wish.z)
			you.free_yaw = lerp_angle(you.free_yaw, target_yaw, minf(1.0, dt * 12.0))
			you.roam_speed = wish.length() * run_speed
			if not you.body_air:
				you.anim = "sprint" if you.roam_speed > 8.2 else "jog"
		else:
			you.roam_speed = 0.0
			if _aiming_weapon:
				you.free_yaw = lerp_angle(you.free_yaw, atan2(fwd.x, fwd.z), minf(1.0, dt * 12.0))
			if not you.body_air:
				you.anim = "idle"
	# Keep within extended map bounds (wide enough to fall off cliffs into sea!).
	var area := COURSE.bounds(hole_data).grow(-6.0)
	you.free_pos.x = clampf(you.free_pos.x, area.position.x, area.end.x)
	you.free_pos.z = clampf(you.free_pos.z, area.position.y, area.end.y)
	if not you.body_air:
		you.free_pos.y = COURSE.walk_height(hole_data, you.free_pos.x, you.free_pos.z, WADE_DEPTH)
		var jp := COURSE.jump_at(hole_data, you.free_pos.x, you.free_pos.z)
		if not jp.is_empty():
			var jd: Vector2 = jp.dir
			_launch_athlete(you, Vector3(jd.x * float(jp.speed_h), float(jp.speed_v), jd.y * float(jp.speed_h)))
			_sound(SOUND_BOUNCE, -4.0, 1.5)
			_show_message("JUMP! VOANDO PARA A PRÓXIMA MONTANHA!", 1.3, VISUAL.MINT)
	you.node.position = you.free_pos
	you.node.rotation.y = you.free_yaw
	if not _slope_anchor.is_finite() or Vector2(you.free_pos.x - _slope_anchor.x, you.free_pos.z - _slope_anchor.z).length() > 6.5:
		_update_slope_grid()
	# Automatically snap into address stance once the player walks up to their ball!
	if _must_walk_to_ball and not _aiming_weapon and current >= 0 and golfers[current] == you and state == "mira":
		var dist_ball := Vector2(you.free_pos.x - you.ball.pos.x, you.free_pos.z - you.ball.pos.z).length()
		if dist_ball <= REACH_BALL_DIST:
			_arrive_at_ball()

func _roam_camera(dt: float) -> void:
	var you := own_golfer()
	if you == null:
		return
	var focus := you.node.position if you.dead_left <= 0.0 else you.ball.pos
	var fwd := Vector3(-sin(_roam_cam_yaw), 0.0, -cos(_roam_cam_yaw))
	var right := fwd.cross(Vector3.UP)
	if _aiming_weapon and you.dead_left <= 0.0:
		# First person: the camera at the athlete's eyes, looking where the
		# crosshair is (the shot goes exactly there).
		var eye := _eye(you, dt)
		var aim_dir := _weapon_aim_dir()
		camera.position = eye
		_camera_target = eye + aim_dir * 50.0
		camera.look_at(_camera_target, Vector3.UP)
		return
	# Basketball-style free mouse-look & auto-following 3rd-person camera!
	var look_dir := _weapon_aim_dir()
	var at := focus - fwd * 7.6 + Vector3.UP * (3.8 - sin(_weapon_pitch) * 2.4)
	at.y = maxf(at.y, COURSE.height(hole_data, at.x, at.z) + 1.8)
	_move_camera(at, focus + Vector3.UP * 1.6 + look_dir * 8.0, dt, 10.0)

## The eyes of [param g] (first person): over the body, at its head's
## height (smoothed, so the run does not shake the view), a little ahead.
func _eye(g: Golfer, dt: float) -> Vector3:
	if g.motion != null and g.motion.experimental_skeleton != null:
		var head := COLLIDER.head_center(g.motion)
		_eye_height = lerpf(_eye_height, clampf(head.y - g.node.position.y, 1.2, 2.1), minf(1.0, dt * 8.0))
	var flat := Vector3(-sin(_roam_cam_yaw), 0.0, -cos(_roam_cam_yaw))
	return g.node.position + Vector3.UP * (_eye_height + 0.04) + flat * 0.14

## Whether the camera is in first person now.
func _first_person() -> bool:
	var you := own_golfer()
	return _aiming_weapon and _roaming and not viewing and you != null and you.dead_left <= 0.0 and you.weapon_equipped != ""

## Applies basketball-style mouse camera rotation while circulating or aiming a weapon.
func _apply_roam_mouse_look(relative: Vector2) -> void:
	var sens := 0.0028 * (GameConfig.basketball_mouse_sensitivity if Engine.get_main_loop().root.has_node("GameConfig") else 1.0)
	var inv_x := -1.0 if (Engine.get_main_loop().root.has_node("GameConfig") and GameConfig.invert_cam_x) else 1.0
	var inv_y := -1.0 if (Engine.get_main_loop().root.has_node("GameConfig") and GameConfig.invert_cam_y) else 1.0
	_roam_cam_yaw -= relative.x * sens * inv_x
	_weapon_pitch = clampf(_weapon_pitch - relative.y * sens * inv_y, -(FP_PITCH if _aiming_weapon else 0.55), FP_PITCH if _aiming_weapon else 0.65)

## Captures the mouse while circulating/aiming on foot (like basketball) and
## releases it whenever paused, viewing, swinging, or finished.
func _sync_roam_mouse_mode() -> void:
	if DisplayServer.get_name() == "headless":
		return
	var paused := lan == null and pause_menu != null and bool(pause_menu.call("is_open"))
	var want_capture := _roaming and not viewing and not presenting and not paused and state not in ["inicio", "fim_buraco", "fim"]
	var target_mode := Input.MOUSE_MODE_CAPTURED if want_capture else Input.MOUSE_MODE_VISIBLE
	if Input.mouse_mode != target_mode:
		Input.mouse_mode = target_mode

## Whether [param g] is actively aiming/holding a weapon out right now (never
## true while standing at the ball to aim or swing a golf club!).
func _is_holding_weapon_out(g: Golfer) -> bool:
	if g == null or g.weapon_equipped == "" or g.weapon_ammo <= 0:
		return false
	if g.anim in ["golfe_swing", "golfe_putt"]:
		return false
	return g.own and _aiming_weapon and _roaming

# -------------------------------------- literal manual-aim 3D weapons ---
## Equips a collected weapon (canhao, raio, guerra) in [param g]'s hands with
## manual crosshair aiming and 3 shots of ammo.
func equip_weapon(g: Golfer) -> void:
	if not race or g == null or g.item not in WEAPON_ITEMS:
		return
	g.weapon_equipped = g.item
	g.weapon_ammo = int(WEAPON_AMMO.get(g.item, 3))
	g.item = ""
	g.item_armed = false
	if g.own:
		_aiming_weapon = true
		_weapon_pitch = -0.04
		if not _roaming:
			set_roaming(true)
		_show_message("%s EQUIPADO (%d TIROS) · Mouse mira · Clique atira · Dir. guarda" % [WEAPON_NAMES.get(g.weapon_equipped, g.weapon_equipped.to_upper()), g.weapon_ammo], 2.2, VISUAL.CORAL)
	_sound(SOUND_BOUNCE, -6.0, 1.55)

func stow_weapon(g: Golfer) -> void:
	_aiming_weapon = false
	if g == null:
		return
	if g.weapon_ammo <= 0:
		g.weapon_equipped = ""
	if g.weapon_mesh != null:
		g.weapon_mesh.visible = false

## World-space manual aim direction from camera yaw & weapon vertical pitch.
func _weapon_aim_dir() -> Vector3:
	var cos_p := cos(_weapon_pitch)
	return Vector3(-sin(_roam_cam_yaw) * cos_p, sin(_weapon_pitch), -cos(_roam_cam_yaw) * cos_p).normalized()

## Finds the rival ball (preferred) or rival golfer closest to the center of the
## manual crosshair within a generous cone (~14°), making it easy in Race mode to
## target rival balls and blast them far away.
func _find_aim_assist_target(origin := Vector3.INF, aim_dir := Vector3.ZERO) -> Dictionary:
	var you := own_golfer()
	if not race or you == null or hole_data.is_empty():
		return {}
	var from := origin if origin.is_finite() else (_eye(you, 0.0) if camera != null else (you.node.position + Vector3.UP * 1.4))
	var dir := aim_dir.normalized() if aim_dir.length() > 0.01 else _weapon_aim_dir()
	var best := {}
	var best_score := -1.0
	var min_dot := cos(deg_to_rad(14.5))
	for other in golfers:
		if other == you or other.holed:
			continue
		# Priority 1: rival's golf ball (slight score bonus so aiming near rival balls locks cleanly).
		var to_ball := other.ball.pos + Vector3.UP * 0.12 - from
		var d_ball := to_ball.length()
		if d_ball > 1.5 and d_ball <= 195.0:
			var dot_b := dir.dot(to_ball / d_ball)
			if dot_b >= min_dot:
				var score := dot_b + 0.015
				if score > best_score:
					best_score = score
					best = {"kind": "ball", "golfer": other, "pos": other.ball.pos + Vector3.UP * 0.12, "dist": d_ball}
		# Priority 2: rival's character body.
		if other.node != null and other.dead_left <= 0.0:
			var body_p := other.node.position + Vector3.UP * 1.05
			var to_body := body_p - from
			var d_body := to_body.length()
			if d_body > 1.5 and d_body <= 185.0:
				var dot_p := dir.dot(to_body / d_body)
				if dot_p >= min_dot and dot_p > best_score:
					best_score = dot_p
					best = {"kind": "body", "golfer": other, "pos": body_p, "dist": d_body}
	return best

## Fires a real physical projectile from [param g]'s equipped weapon along [param dir].
func fire_aimed_weapon(g: Golfer, dir: Vector3) -> void:
	if not race or g == null or g.weapon_equipped == "" or g.weapon_ammo <= 0:
		return
	var kind := g.weapon_equipped
	var aim_d := dir.normalized() if dir.length() > 0.01 else Vector3.FORWARD
	g.weapon_ammo -= 1
	var muzzle := (g.node.position if g.node != null else g.ball.pos) + Vector3.UP * 1.38 + aim_d * 1.05
	if g.own and _first_person():
		# From the muzzle in view: just below the line of sight, ahead.
		muzzle = _eye(g, 0.0) + aim_d * 1.1 - Vector3.UP * 0.12
		_recoil = 1.0
	var speed := 74.0
	var grav := 11.0
	var blast_r := 7.5
	var pellets := 1
	var spread := 0.0
	match kind:
		"raio":
			speed = 155.0
			grav = 0.0
			blast_r = 6.0
		"guerra":
			speed = 50.0
			grav = 19.0
			blast_r = 12.5
		"escopeta":
			speed = 95.0
			grav = 4.0
			blast_r = 6.5
			pellets = 5
			spread = 0.065
		"sniper":
			speed = 230.0
			grav = 0.0
			blast_r = 5.5
		"bazuca":
			speed = 86.0
			grav = 4.5
			blast_r = 14.5
		_:
			speed = 76.0
			grav = 10.5
			blast_r = 7.5
	# Soft aim-assist toward rival balls (or rivals) inside the crosshair cone.
	if g.own and _aiming_weapon:
		var assist := _find_aim_assist_target(muzzle, aim_d)
		if not assist.is_empty():
			var tgt: Vector3 = assist.pos
			var to_t := tgt - muzzle
			var dist := to_t.length()
			if dist > 0.5:
				var flight_t := dist / maxf(speed, 1.0)
				var lift_comp := 0.5 * grav * flight_t * flight_t - (5.5 * flight_t if kind == "guerra" else 0.0)
				aim_d = (to_t + Vector3.UP * lift_comp).normalized()
	for shot_i in pellets:
		var shot_dir := aim_d
		if pellets > 1:
			var yaw_off := (float(shot_i) - float(pellets - 1) * 0.5) * spread
			var pitch_off := _rng.randf_range(-spread * 0.35, spread * 0.35)
			shot_dir = aim_d.rotated(Vector3.UP, yaw_off)
			shot_dir.y += pitch_off
			shot_dir = shot_dir.normalized()
		var proj_node: Node3D = null
		if DisplayServer.get_name() != "headless":
			proj_node = MeshInstance3D.new()
			var sp := SphereMesh.new()
			sp.radius = 0.34 if kind == "bazuca" else (0.28 if kind == "canhao" else (0.16 if kind in ["raio", "sniper"] else (0.15 if kind == "escopeta" else 0.24)))
			sp.height = sp.radius * 2.0
			(proj_node as MeshInstance3D).mesh = sp
			var pmat := StandardMaterial3D.new()
			var col := Color("#ff6a2b")
			match kind:
				"raio": col = Color("#70f4ff")
				"guerra": col = Color("#ffd447")
				"escopeta": col = Color("#58f0b8")
				"sniper": col = Color("#ff2e55")
				"bazuca": col = Color("#ff4500")
			pmat.albedo_color = col
			pmat.emission_enabled = true
			pmat.emission = col
			pmat.emission_energy_multiplier = 2.2
			(proj_node as MeshInstance3D).material_override = pmat
			proj_node.position = muzzle
			add_child(proj_node)
		_projectiles.append({
			"pos": muzzle,
			"vel": shot_dir * speed + Vector3.UP * (5.5 if kind == "guerra" else 0.0),
			"gravity": grav,
			"kind": kind,
			"owner": g,
			"life": 3.8,
			"blast_r": blast_r,
			"node": proj_node,
		})
	_sound(SOUND_BOOM, -2.5, 1.45 if kind in ["raio", "sniper"] else (0.76 if kind == "bazuca" else 0.96))
	_shake = maxf(_shake, 0.32 if kind in ["bazuca", "escopeta"] else 0.24)
	if g.weapon_ammo <= 0:
		g.weapon_equipped = ""
		if g.own:
			_aiming_weapon = false
			_show_message("MUNIÇÃO ACABOU! PEGUE OUTRA CAIXA NO MAPA!", 1.5, VISUAL.MUTED)

func _clear_projectiles() -> void:
	for p in _projectiles:
		var n: Node3D = p.get("node", null)
		if n != null and is_instance_valid(n):
			n.queue_free()
	_projectiles.clear()

func _tick_projectiles(dt: float) -> void:
	if _projectiles.is_empty() or hole_data.is_empty():
		return
	for p in _projectiles.duplicate():
		p.life = float(p.life) - dt
		if float(p.life) <= 0.0:
			_detonate_projectile(p)
			continue
		var vel: Vector3 = p.vel
		vel.y -= float(p.gravity) * dt
		p.vel = vel
		var prev: Vector3 = p.pos
		var next: Vector3 = prev + vel * dt
		p.pos = next
		var n: Node3D = p.get("node", null)
		if n != null and is_instance_valid(n):
			n.position = next
		var owner_g: Golfer = p.owner
		var hit := false
		# 1. Direct hit along segment prev->next (prevents fast sniper/laser tunneling!).
		for other in golfers:
			if other == owner_g or other.holed:
				continue
			if other.node != null and other.dead_left <= 0.0:
				var body_c := other.node.position + Vector3.UP * 0.95
				var closest_b := Geometry3D.get_closest_point_to_segment(body_c, prev, next)
				if closest_b.distance_to(body_c) <= 2.3:
					p.pos = closest_b
					hit = true
					break
			var closest_ball := Geometry3D.get_closest_point_to_segment(other.ball.pos, prev, next)
			if closest_ball.distance_to(other.ball.pos) <= 3.6:
				p.pos = closest_ball
				hit = true
				break
		# 2. Direct hit against a roaming capybara or caramelo (scares it off!).
		if not hit:
			for a in _animal_roam:
				var ap: Vector2 = a.pos
				var ay := COURSE.height(hole_data, ap.x, ap.y) + 0.6
				if next.distance_to(Vector3(ap.x, ay, ap.y)) <= 2.3:
					hit = true
					break
		# 3. Terrain or solid obstacle impact.
		if not hit:
			var gh := COURSE.height(hole_data, next.x, next.z)
			if next.y <= gh + 0.15:
				hit = true
			else:
				var q := COURSE.query(hole_data, next.x, next.z, true)
				if q.has("solid") and next.y <= float(q.solid.top):
					hit = true
		if hit:
			_detonate_projectile(p)

func _detonate_projectile(p: Dictionary) -> void:
	_projectiles.erase(p)
	var n: Node3D = p.get("node", null)
	if n != null and is_instance_valid(n):
		n.queue_free()
	var at: Vector3 = p.pos
	var kind := String(p.kind)
	var owner_g: Golfer = p.owner
	var blast_r := float(p.blast_r)
	if kind == "raio":
		_lightning_fx(at)
	else:
		_war_shell_fx(at, blast_r)
	_sound(SOUND_BOOM, -1.0, 1.25 if kind == "raio" else 0.82)
	_shake = maxf(_shake, 0.45)
	# Blast every rival golfer & ball caught in the explosion radius!
	for other in golfers:
		if other == owner_g or other.holed:
			continue
		var body_p := other.node.position if other.node != null else other.ball.pos
		var d_body := Vector2(body_p.x - at.x, body_p.z - at.z).length()
		var d_ball := Vector2(other.ball.pos.x - at.x, other.ball.pos.z - at.z).length()
		var ball_reach := maxf(blast_r, 4.5)
		if d_body <= blast_r or d_ball <= ball_reach:
			if other.shield:
				other.shield = false
				_shield_pop_fx(body_p)
				_show_message("ESCUDO DE %s BLOQUEOU O TIRO!" % ("VOCÊ" if other.own else other.name.to_upper()), 1.6, VISUAL.MINT)
				continue
			var push_dir := Vector2(body_p.x - at.x, body_p.z - at.z)
			if push_dir.length() < 0.25:
				push_dir = Vector2((p.vel as Vector3).x, (p.vel as Vector3).z)
			push_dir = push_dir.normalized() if push_dir.length() > 0.05 else Vector2(1.0, 0.0)
			# Lethal direct hits can kill rivals outright; otherwise launch them far (often into deep water!).
			var direct_kill := other.dead_left <= 0.0 and ((kind == "sniper" and d_body <= 3.2) \
				or (kind == "bazuca" and d_body <= 5.5) \
				or (kind in ["canhao", "raio"] and d_body <= 2.2))
			if direct_kill:
				_kill_athlete(other, "arma")
			elif d_body <= blast_r and other.dead_left <= 0.0:
				var launch_spd := 46.0 if kind == "escopeta" else (42.0 if kind == "bazuca" else (38.0 if kind == "guerra" else 32.0))
				var launch_up := 16.5 if kind in ["escopeta", "bazuca"] else 14.5
				_launch_athlete(other, Vector3(push_dir.x * launch_spd, launch_up, push_dir.y * launch_spd))
				_show_message("ARREMESSOU %s PARA LONGE!" % ("VOCÊ" if other.own else other.name.to_upper()), 1.7, VISUAL.CORAL)
			if d_ball <= ball_reach:
				var ball_dir := Vector2(other.ball.pos.x - at.x, other.ball.pos.z - at.z)
				if ball_dir.length() < 0.4:
					ball_dir = Vector2((p.vel as Vector3).x, (p.vel as Vector3).z)
				ball_dir = ball_dir.normalized() if ball_dir.length() > 0.05 else push_dir
				var ball_spd := 50.0 if kind == "sniper" else (46.0 if kind == "bazuca" else (44.0 if kind == "escopeta" else 36.0))
				var ball_up := 15.0 if kind in ["bazuca", "escopeta", "sniper"] else 12.5
				_knock(other, Vector3(ball_dir.x * ball_spd, ball_up, ball_dir.y * ball_spd), 1)
				if not direct_kill and d_body > blast_r:
					_show_message("BOLA DE %s ARREMESSADA PARA LONGE!" % ("VOCÊ" if other.own else other.name.to_upper()), 1.7, VISUAL.YELLOW)
	# Scare nearby roaming capybaras / caramelos away and drop any stolen ball!
	for a in _animal_roam:
		var ap: Vector2 = a.pos
		var d_a := ap.distance_to(Vector2(at.x, at.z))
		if d_a <= blast_r:
			var flee := (ap - Vector2(at.x, at.z)).normalized() if d_a > 0.1 else Vector2(1.0, 0.0)
			a.pos = ap + flee * 10.0
			a.dir = flee
			if a.carrying != null:
				for ride in _rides.duplicate():
					if ride.get("roam", null) == a:
						ride.until = COURSE.clock - 0.1

## Poses the 3D held weapon in [param g]'s hands pointing right along their manual aim!
func _pose_weapon(g: Golfer) -> void:
	if g == null or g.weapon_mesh == null:
		return
	var show_w := _is_holding_weapon_out(g) and g.node != null and g.node.visible and not g.holed and g.dead_left <= 0.0
	g.weapon_mesh.visible = show_w
	if not show_w:
		return
	for wname: String in WEAPON_ITEMS:
		var part := g.weapon_mesh.get_node_or_null(wname) as Node3D
		if part != null:
			part.visible = wname == g.weapon_equipped
	var aim_d := _weapon_aim_dir() if g.own else Vector3(sin(g.node.rotation.y), 0.0, cos(g.node.rotation.y)).normalized()
	var right := aim_d.cross(Vector3.UP).normalized() if absf(aim_d.y) < 0.98 else Vector3.RIGHT
	var skeleton: Skeleton3D = g.motion.experimental_skeleton if g.motion != null else null
	var chest := g.node.position + Vector3.UP * 1.3
	if skeleton != null and skeleton.find_bone("Chest") >= 0:
		chest = skeleton.global_transform * skeleton.get_bone_global_pose(skeleton.find_bone("Chest")).origin
	# Shouldered: the stock at the right of the chest, the barrel along the aim.
	var hold := chest + right * 0.17 + aim_d * 0.3 - Vector3.UP * 0.06
	g.weapon_mesh.global_position = hold
	g.weapon_mesh.look_at(hold + aim_d * 4.0, Vector3.UP)
	if skeleton == null:
		return
	# The hands on it: the trigger hand on the grip, the other under the
	# barrel (the arm on the body's right side holds the grip).
	var grip := g.weapon_mesh.global_transform * WEAPON_GRIP
	var fore: Vector3 = g.weapon_mesh.global_transform * WEAPON_FORE.get(g.weapon_equipped, Vector3(0, -0.06, -0.42))
	var trigger_side := 1.0 if (g.motion.palm_surface(1.0)[0] as Vector3).dot(right) >= (g.motion.palm_surface(-1.0)[0] as Vector3).dot(right) else -1.0
	var down := -g.weapon_mesh.global_basis.y.normalized()
	_hand_onto(g, skeleton, trigger_side, grip, chest + right * 0.7 - Vector3.UP * 0.5, -aim_d, right)
	_hand_onto(g, skeleton, -trigger_side, fore, chest - right * 0.7 - Vector3.UP * 0.5, aim_d, down)
	for side in [-1.0, 1.0]:
		g.motion.set_hand_wrap(side, CLUB_HAND_WRAP)

## The arms and the weapon in front of the first-person camera: the weapon
## low on the right, the right hand on its grip, the left under the barrel,
## sleeves of the athlete's shirt; it kicks back on each shot.
func _update_viewmodel(dt: float) -> void:
	var on := _first_person()
	if camera != null:
		var own_bit := 1 << (OWN_LAYER - 1)
		camera.cull_mask = (camera.cull_mask & ~own_bit) if on else (camera.cull_mask | own_bit)
	if not on:
		if _viewmodel != null:
			_viewmodel.visible = false
		return
	var you := own_golfer()
	if _viewmodel == null:
		_viewmodel = _build_viewmodel(you)
		camera.add_child(_viewmodel)
	_viewmodel.visible = true
	var gun := _viewmodel.get_node("Arma") as Node3D
	for wname: String in WEAPON_ITEMS:
		var part := gun.get_node_or_null(wname) as Node3D
		if part != null:
			part.visible = wname == you.weapon_equipped
	_recoil = maxf(0.0, _recoil - dt * 5.0)
	var bob := sin(COURSE.clock * 9.0) * 0.012 * clampf(you.roam_speed / 10.0, 0.0, 1.0)
	_viewmodel.position = Vector3(0.24, -0.25 + bob + _recoil * 0.02, -0.5 + _recoil * 0.09)
	_viewmodel.rotation = Vector3(_recoil * 0.16, 0.0, 0.0)

func _build_viewmodel(g: Golfer) -> Node3D:
	var root := Node3D.new()
	root.name = "BracosArma"
	var gun := _weapon_model()
	gun.name = "Arma"
	root.add_child(gun)
	var skin := StandardMaterial3D.new()
	skin.albedo_color = g.look.get("skin", Color("#b97950"))
	skin.roughness = 0.75
	var sleeve := StandardMaterial3D.new()
	sleeve.albedo_color = g.look.get("shirt", Color("#16898e"))
	sleeve.roughness = 0.85
	# Each arm: a forearm from below the view up to the hand, a fist round
	# the weapon, the sleeve at the elbow.
	for arm in [[WEAPON_GRIP, Vector3(0.16, -0.32, 0.34)], [Vector3(0.0, -0.08, -0.42), Vector3(-0.3, -0.34, 0.05)]]:
		var hand: Vector3 = arm[0]
		var elbow: Vector3 = arm[1]
		var fist := MeshInstance3D.new()
		var ball := SphereMesh.new()
		ball.radius = 0.048
		ball.height = 0.09
		fist.mesh = ball
		fist.scale = Vector3(1.0, 1.15, 1.35)
		fist.material_override = skin
		fist.position = hand
		root.add_child(fist)
		var fore := MeshInstance3D.new()
		var tube := CapsuleMesh.new()
		tube.radius = 0.036
		tube.height = hand.distance_to(elbow)
		fore.mesh = tube
		fore.material_override = skin
		fore.position = (hand + elbow) * 0.5
		fore.basis = Basis.looking_at((elbow - hand).normalized(), Vector3.UP) * Basis(Vector3.RIGHT, PI * 0.5)
		root.add_child(fore)
		var cuff := MeshInstance3D.new()
		var cloth := CylinderMesh.new()
		cloth.top_radius = 0.05
		cloth.bottom_radius = 0.055
		cloth.height = 0.16
		cuff.mesh = cloth
		cuff.material_override = sleeve
		cuff.position = hand.lerp(elbow, 0.85)
		cuff.basis = Basis.looking_at((elbow - hand).normalized(), Vector3.UP) * Basis(Vector3.RIGHT, PI * 0.5)
		root.add_child(cuff)
	for child in root.find_children("*", "VisualInstance3D", true, false):
		(child as GeometryInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return root

func _update_crosshair() -> void:
	if _crosshair == null:
		return
	var you := own_golfer()
	var show_x := race and _aiming_weapon and not viewing and you != null and you.weapon_equipped != "" and you.weapon_ammo > 0 and you.dead_left <= 0.0
	_crosshair.visible = show_x
	if show_x:
		var max_ammo := int(WEAPON_AMMO.get(you.weapon_equipped, 3))
		_crosshair.set("weapon_label", "%s · %d/%d" % [WEAPON_NAMES.get(you.weapon_equipped, you.weapon_equipped.to_upper()), you.weapon_ammo, max_ammo])
		var assist := _find_aim_assist_target()
		var locked_g: Golfer = assist.get("golfer", null)
		var locked_kind := String(assist.get("kind", ""))
		if locked_g != null:
			var prefix := "BOLA DE " if locked_kind == "ball" else ""
			_crosshair.set("locked_label", "ALVO: %s%s (%d m)" % [prefix, locked_g.name.to_upper(), roundi(float(assist.dist))])
		else:
			_crosshair.set("locked_label", "")
		var markers: Array = []
		if camera != null:
			for i in golfers.size():
				var other := golfers[i]
				if other == you or other.holed:
					continue
				var bp := other.ball.pos + Vector3.UP * 0.14
				if not camera.is_position_behind(bp):
					var scr := camera.unproject_position(bp)
					var d := camera.global_position.distance_to(bp)
					if d <= 200.0:
						markers.append({
							"at": scr,
							"color": COLORS[i % COLORS.size()],
							"name": other.name.to_upper(),
							"dist": roundi(d),
							"locked": other == locked_g and locked_kind == "ball",
						})
		_crosshair.set("ball_markers", markers)
		_crosshair.queue_redraw()

## Blasts a golfer's physical character flying across the map from an attack or shockwave.
func _launch_athlete(g: Golfer, velocity: Vector3) -> void:
	if g == null or g.holed or g.dead_left > 0.0 or g.node == null:
		return
	if not g.free_pos.is_finite():
		g.free_pos = g.node.position
	g.free_pos.y += 0.25
	g.body_vel = velocity
	g.body_air = true
	g.anim = "jump"
	g.anim_t = 0.0

## Steps airborne/knocked athlete physics and checks lethal terrains (lava, sea/water, abyss)
## for every active golfer on the map.
func _tick_athlete_physics(dt: float) -> void:
	if hole_data.is_empty():
		return
	var area := COURSE.bounds(hole_data).grow(-4.0)
	for g in golfers:
		if g.holed or g.node == null:
			continue
		if g.dead_left > 0.0:
			g.dead_left -= dt
			g.node.visible = false
			if g.dead_left <= 0.0:
				g.dead_left = 0.0
				g.body_vel = Vector3.ZERO
				g.body_air = false
				g.node.rotation = Vector3.ZERO
				g.node.visible = true
				if g.own and _roaming:
					var safe_p := g.ball.pos + Vector3(1.5, 0.0, 0.0)
					safe_p.y = COURSE.height(hole_data, safe_p.x, safe_p.z)
					g.free_pos = safe_p
					g.node.position = safe_p
				else:
					g.free_pos = Vector3.INF
					_place_golfers()
			continue
		var moving_body := g.body_air or g.body_vel.length_squared() > 0.04
		if moving_body:
			if not g.free_pos.is_finite():
				g.free_pos = g.node.position
			g.body_vel.y -= 18.0 * dt
			g.free_pos += g.body_vel * dt
			g.free_pos.x = clampf(g.free_pos.x, area.position.x, area.end.x)
			g.free_pos.z = clampf(g.free_pos.z, area.position.y, area.end.y)
			var gh := COURSE.walk_height(hole_data, g.free_pos.x, g.free_pos.z, WADE_DEPTH)
			var flat_spd := Vector2(g.body_vel.x, g.body_vel.z).length()
			if g.body_air and flat_spd > 8.0:
				g.node.rotation.x += dt * 7.5
			if g.free_pos.y <= gh:
				g.free_pos.y = gh
				g.body_air = false
				g.node.rotation.x = 0.0
				g.node.rotation.z = 0.0
				var damp := exp(-dt * 9.0)
				g.body_vel = Vector3(g.body_vel.x * damp, 0.0, g.body_vel.z * damp)
				if g.body_vel.length_squared() <= 0.04:
					g.body_vel = Vector3.ZERO
					if not (g.own and _roaming):
						g.anim = "golfe_postura"
			g.node.position = g.free_pos
		# Check lethal terrain whenever the character is running or knocked around the map.
		# In Caos: lava and chasms kill. In Race mode: deep rivers/seas (off bridges) also kill!
		if chaos and g.free_pos.is_finite() and not g.body_air:
			var lie := COURSE.lie(hole_data, g.free_pos.x, g.free_pos.z)
			if lie in ["lava", "abismo"]:
				_kill_athlete(g, lie)
			elif race and COURSE.is_deep_water(hole_data, g.free_pos.x, g.free_pos.z):
				_kill_athlete(g, "agua")

## Kills [param g] when falling or getting knocked into lava, deep water/sea, an abyss pit,
## or eliminated by a lethal weapon: +1 stroke penalty, dramatic VFX/sound, and in Race mode
## a longer respawn timer that costs valuable race time.
func _kill_athlete(g: Golfer, hazard: String) -> void:
	if g.dead_left > 0.0 or g.holed:
		return
	var at := g.free_pos if g.free_pos.is_finite() else g.node.position
	g.dead_left = RACE.death_respawn() if race else 1.9
	g.body_vel = Vector3.ZERO
	g.body_air = false
	g.strokes += RULES.penalty()
	if g.node != null:
		g.node.visible = false
		g.node.rotation = Vector3.ZERO
	var who := "VOCÊ" if g.own else g.name.to_upper()
	var wait_tag := " · RENASCE EM %ds" % ceili(g.dead_left) if race else ""
	_shake = maxf(_shake, 0.55)
	match hazard:
		"lava":
			_war_shell_fx(at, 8.5)
			_ground_fx(at, "lava", 1.0)
			_sound(SOUND_BOOM, -1.0, 0.72)
			_show_message("%s CAIU NA LAVA E MORREU! (+%d%s)" % [who, RULES.penalty(), wait_tag], 2.4, VISUAL.CORAL)
		"agua":
			_ground_fx(at, "agua", 1.0)
			_sound(SOUND_BOOM, -3.0, 0.85)
			_show_message("%s CAIU NO MAR FUNDO E MORREU! (+%d%s)" % [who, RULES.penalty(), wait_tag], 2.4, VISUAL.MINT)
		"arma":
			_war_shell_fx(at, 6.5)
			_sound(SOUND_BOOM, -1.0, 0.65)
			_show_message("%s FOI ELIMINADO! (+%d%s)" % [who, RULES.penalty(), wait_tag], 2.4, VISUAL.CORAL)
		_:
			_death_void_fx(at)
			_ground_fx(at, "abismo", 1.0)
			_sound(SOUND_BOOM, -1.0, 0.58)
			_show_message("%s CAIU NO ABISMO E MORREU! (+%d%s)" % [who, RULES.penalty(), wait_tag], 2.4, VISUAL.LAVENDER)

func _death_void_fx(at: Vector3) -> void:
	if DisplayServer.get_name() == "headless":
		return
	var ring := MeshInstance3D.new()
	var shape := TorusMesh.new()
	shape.inner_radius = 0.7
	shape.outer_radius = 1.0
	ring.mesh = shape
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.albedo_color = Color("#8f4dff", 0.92)
	ring.material_override = mat
	ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	ring.position = at + Vector3.UP * 0.4
	ring.scale = Vector3.ONE * 0.6
	add_child(ring)
	var tween := create_tween().set_parallel()
	tween.tween_property(ring, "scale", Vector3(6.5, 2.5, 6.5), 0.5).set_ease(Tween.EASE_OUT)
	tween.tween_property(mat, "albedo_color:a", 0.0, 0.55)
	tween.chain().tween_callback(ring.queue_free)

## Steps rival balls knocked by instant Chaos attacks (cannon, lightning, war) while not in "voo".
func _step_loose_knocked(dt: float) -> void:
	var steps := maxi(1, int(ceil(dt / BALL.DT)))
	var pin := COURSE.pin(hole_data)
	for i in steps:
		for other in _knocked:
			if other.ball.moving():
				other.ball.step(dt / steps, Vector3.ZERO, ground, pin)
		if chaos:
			_knock_balls()
	for other in _knocked.duplicate():
		if not other.ball.moving():
			_knocked.erase(other)
			_knocked_stopped(other)

## Executes an instant tactical Chaos item (canhao, escudo, raio, guerra) immediately.
func _use_instant_item(g: Golfer) -> void:
	var kind := g.item
	g.item = ""
	g.item_armed = false
	var who := "VOCÊ" if g.own else g.name.to_upper()
	match kind:
		"escudo":
			g.shield = true
			_sound(SOUND_CHEER, -6.0, 1.35)
			_show_message("%s ATIVOU ESCUDO ANTI-ROUBO E ATAQUES!" % who, 1.8, VISUAL.MINT)
		"canhao":
			var target := _best_rival_target(g)
			if target == null:
				_show_message("CANHÃO SEM ALVO!", 1.2, VISUAL.MUTED)
				return
			_show_message("%s DISPAROU CANHÃO EM %s!" % [who, "VOCÊ" if target.own else target.name.to_upper()], 1.8, VISUAL.CORAL)
			_cannon_fx(g.ball.pos, target.ball.pos)
			_attack_ball(target, g, "canhao")
		"raio":
			var targets := _rival_targets(g)
			if targets.is_empty():
				_show_message("RAIO SEM ALVOS!", 1.2, VISUAL.MUTED)
				return
			_show_message("%s INVOCOU RAIOS NOS RIVAIS!" % who, 1.8, VISUAL.YELLOW)
			for target in targets:
				_lightning_fx(target.ball.pos)
				_attack_ball(target, g, "raio")
		"guerra":
			var targets := _rival_targets(g)
			if targets.is_empty():
				_show_message("GUERRA SEM ALVOS!", 1.2, VISUAL.MUTED)
				return
			var cfg: Dictionary = CHAOS.tuning().get("itens", {}).get("guerra", {})
			var salvos := int(cfg.get("salvas", 4))
			_show_message("%s CHAMOU BOMBARDEIO DE GUERRA!" % who, 2.0, VISUAL.CORAL)
			for s in salvos:
				var victim: Golfer = targets[s % targets.size()]
				var jitter := Vector3(_rng.randf_range(-2.5, 2.5), 0.0, _rng.randf_range(-2.5, 2.5))
				var spot: Vector3 = victim.ball.pos + jitter
				spot.y = float(ground.call(spot.x, spot.z).h)
				_schedule_shell(spot, g, float(cfg.get("aviso", 1.2)) + float(s) * 0.42, float(cfg.get("raio", 8.0)), false)
		"escopeta", "sniper", "bazuca":
			var target := _best_rival_target(g)
			if target == null:
				_show_message("%s SEM ALVO!" % CHAOS.ITEM_NAMES.get(kind, kind.to_upper()), 1.2, VISUAL.MUTED)
				return
			_show_message("%s ATIROU %s EM %s!" % [who, CHAOS.ITEM_NAMES.get(kind, kind.to_upper()), "VOCÊ" if target.own else target.name.to_upper()], 1.8, VISUAL.CORAL)
			_cannon_fx(g.ball.pos, target.ball.pos)
			if kind == "sniper" and not target.shield and target.dead_left <= 0.0:
				_kill_athlete(target, "arma")
				_knock(target, CHAOS.attack_velocity("sniper", g.ball.pos, target.ball.pos, _rng), 1)
			else:
				_attack_ball(target, g, kind)

func _rival_targets(attacker: Golfer) -> Array[Golfer]:
	var list: Array[Golfer] = []
	for other in golfers:
		if other == attacker or other.holed:
			continue
		if race and other.race_phase in ["forca", "precisao", "tacada"]:
			continue
		if not race and current >= 0 and golfers[current] == other and state in ["forca", "precisao", "tacada"]:
			continue
		list.append(other)
	return list

func _best_rival_target(attacker: Golfer) -> Golfer:
	var best: Golfer = null
	var best_d := INF
	for other in _rival_targets(attacker):
		var d := _distance(other)
		if d < best_d:
			best_d = d
			best = other
	return best

func _attack_ball(target: Golfer, attacker: Golfer, kind: String) -> void:
	if target.shield:
		target.shield = false
		_shield_pop_fx(target.ball.pos)
		_sound(SOUND_BOUNCE, -2.0, 1.8)
		_show_message("ESCUDO DE %s BLOQUEOU %s!" % ["VOCÊ" if target.own else target.name.to_upper(), CHAOS.ITEM_NAMES.get(kind, kind.to_upper())], 1.7, VISUAL.MINT)
		return
	var from_pos := attacker.node.position if (attacker != null and attacker.node != null) else (target.ball.pos + Vector3(1, 0, 0))
	var vel := CHAOS.attack_velocity(kind, from_pos, target.ball.pos, _rng)
	_knock(target, vel, 1)
	# Launch the rival's physical character flying far across the map too — if they
	# land in lava, the sea/water, or an abyss pit, they die (+1 stroke penalty)!
	var body_dir := Vector2(vel.x, vel.z).normalized()
	var body_speed := maxf(24.0, Vector2(vel.x, vel.z).length() * 1.25)
	_launch_athlete(target, Vector3(body_dir.x * body_speed, maxf(11.5, vel.y * 1.15), body_dir.y * body_speed))
	_sound(SOUND_BOOM, -2.0, 1.15 if kind == "raio" else 0.85)
	_shake = maxf(_shake, 0.45)

func _detonate_shell(shell: Dictionary) -> void:
	var spot: Vector3 = shell.spot
	var attacker: Golfer = shell.get("attacker", null)
	var radius := float(shell.get("radius", 15.0))
	var mild := bool(shell.get("mild", false))
	_war_shell_fx(spot, radius)
	_sound(SOUND_BOOM, -1.0, _rng.randf_range(0.72, 0.95))
	_shake = maxf(_shake, 0.3 if mild else 0.55)
	for g in golfers:
		if g == attacker or g.holed:
			continue
		if _playing_now(g):
			continue
		var d := Vector2(g.ball.pos.x - spot.x, g.ball.pos.z - spot.z).length()
		if d > radius:
			continue
		if mild:
			_shell_push(g, spot, radius)
		else:
			_attack_ball(g, attacker, "guerra")

## Whether [param g] is the one playing right now (aiming, swinging, or the
## ball in the air): the Caos leaves the shot being played alone.
func _playing_now(g: Golfer) -> bool:
	if race:
		return g.race_phase in ["mira", "forca", "precisao", "tacada"]
	return current >= 0 and golfers[current] == g and state in ["mira", "forca", "precisao", "tacada", "voo"]

## A card's shell landing near [param g]'s resting ball: a hop away from the
## blast, a few meters (game/data/golfe.json caos.eventos_carta); the
## athletes stay on their feet.
func _shell_push(g: Golfer, spot: Vector3, radius: float) -> void:
	if g.ball.moving():
		return
	if g.shield:
		g.shield = false
		_shield_pop_fx(g.ball.pos)
		_show_message("ESCUDO DE %s SEGUROU A BOMBA!" % ("VOCÊ" if g.own else g.name.to_upper()), 1.5, VISUAL.MINT)
		return
	var cfg: Dictionary = CHAOS.tuning().get("eventos_carta", {})
	var push: Array = cfg.get("guerra_empurrao", [8.0, 3.5])
	var away := Vector2(g.ball.pos.x - spot.x, g.ball.pos.z - spot.z)
	var d := away.length()
	away = away / d if d > 0.05 else Vector2.from_angle(_rng.randf_range(0.0, TAU))
	var speed := lerpf(float(push[0]), float(push[1]), clampf(d / maxf(radius, 0.1), 0.0, 1.0))
	_knock(g, Vector3(away.x * speed, float(cfg.get("guerra_sobe", 4.0)), away.y * speed), 1)
	_show_message("BOMBA EMPURROU A BOLA DE %s!" % ("VOCÊ" if g.own else g.name.to_upper()), 1.4, VISUAL.CORAL)

func _trigger_card_hazard() -> void:
	var candidates: Array[Golfer] = []
	for g in golfers:
		if g.holed:
			continue
		if race and g.race_phase in ["forca", "precisao", "tacada"]:
			continue
		if not race and current >= 0 and golfers[current] == g and state in ["forca", "precisao", "tacada"]:
			continue
		if chaos_card == "guerra" and (_playing_now(g) or g.ball.moving()):
			continue
		if g.strokes > 0 or String(g.ball.lie) != "tee":
			candidates.append(g)
	if candidates.is_empty():
		return
	var target: Golfer = candidates[_rng.randi_range(0, candidates.size() - 1)]
	var cfg: Dictionary = CHAOS.tuning().get("eventos_carta", {})
	var radius := float(cfg.get("raio_impacto", 15.0))
	if chaos_card == "tempestade":
		var hit_spot := target.ball.pos + Vector3(_rng.randf_range(-5.0, 5.0), 0.0, _rng.randf_range(-5.0, 5.0))
		hit_spot.y = float(ground.call(hit_spot.x, hit_spot.z).h)
		_lightning_fx(hit_spot)
		_sound(SOUND_BOOM, -2.0, 1.35)
		_shake = maxf(_shake, 0.4)
		for g in candidates:
			if Vector2(g.ball.pos.x - hit_spot.x, g.ball.pos.z - hit_spot.z).length() <= radius * 0.65:
				_show_message("RAIO DA TEMPESTADE ACERTOU %s!" % ("VOCÊ" if g.own else g.name.to_upper()), 1.6, VISUAL.YELLOW)
				_attack_ball(g, null, "raio")
	elif chaos_card == "guerra":
		# Beside a resting ball (never the one being played), with the
		# warning on the ground first: time to see it and nothing to do
		# about it but watch.
		var war_r := float(cfg.get("guerra_raio", 6.0))
		var drop := Vector3.INF
		for attempt in 8:
			var offset := Vector2.from_angle(_rng.randf_range(0.0, TAU)) * _rng.randf_range(war_r * 0.4, war_r * 1.3)
			var spot := target.ball.pos + Vector3(offset.x, 0.0, offset.y)
			var clear := true
			for g in golfers:
				if _playing_now(g) and Vector2(g.ball.pos.x - spot.x, g.ball.pos.z - spot.z).length() < war_r + 4.0:
					clear = false
			if clear:
				drop = spot
				break
		if not drop.is_finite():
			return
		drop.y = float(ground.call(drop.x, drop.z).h)
		_schedule_shell(drop, null, float(cfg.get("guerra_aviso", 2.2)), war_r, true)

## A bot's item: uses defensive shields and offensive attacks (cannon, lightning, war)
## opportunistically, plus magnet on the green, rocket for distance and ghost past obstacles.
func _bot_item(g: Golfer) -> void:
	if g.item == "":
		return
	if CHAOS.is_instant_item(g.item):
		if g.item == "escudo":
			if not g.shield:
				_use_instant_item(g)
			return
		var target := _best_rival_target(g)
		if target != null and target.strokes > 0 and _rng.randf() < 0.72:
			_use_instant_item(g)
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
	# Glowing protective cyan bubble around shielded balls.
	if g.shield and g.shield_mesh == null:
		g.shield_mesh = MeshInstance3D.new()
		var dome := SphereMesh.new()
		dome.radius = BALL_SHOWN * 2.6
		dome.height = BALL_SHOWN * 5.2
		dome.radial_segments = 24
		dome.rings = 12
		g.shield_mesh.mesh = dome
		var mat := StandardMaterial3D.new()
		mat.albedo_color = Color(VISUAL.MINT, 0.32)
		mat.emission_enabled = true
		mat.emission = VISUAL.MINT
		mat.emission_energy_multiplier = 0.85
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		mat.cull_mode = BaseMaterial3D.CULL_DISABLED
		g.shield_mesh.material_override = mat
		g.shield_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		g.ball_mesh.add_child(g.shield_mesh)
	if g.shield_mesh != null:
		g.shield_mesh.visible = g.shield and not g.holed
		if g.shield:
			var pulse := 1.0 + 0.08 * sin(COURSE.clock * 6.0)
			g.shield_mesh.scale = Vector3.ONE * pulse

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
		"lama", "lava":
			return VISUAL.CORAL
		"abismo":
			return VISUAL.LAVENDER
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
## rest and every rival athlete within reach is thrown far away from it.
func _quake(g: Golfer) -> void:
	_quaked = true
	_quake_at(g, g.ball.pos)

func _quake_at(g: Golfer, centre: Vector3) -> void:
	for other in golfers:
		if other == g or other.holed:
			continue
		var push_ball := CHAOS.quake_velocity(centre, other.ball.pos) if String(other.ball.state) == "parada" else Vector3.INF
		var body_pos := other.node.position if other.node != null else other.ball.pos
		var push_body := CHAOS.quake_velocity(centre, body_pos)
		if push_ball.is_finite() or push_body.is_finite():
			if other.shield:
				other.shield = false
				_shield_pop_fx(other.ball.pos)
				_show_message("ESCUDO DE %s BLOQUEOU O TERREMOTO!" % ("VOCÊ" if other.own else other.name.to_upper()), 1.6, VISUAL.MINT)
			else:
				if push_ball.is_finite():
					_knock(other, push_ball, 1)
				var launch := push_body if push_body.is_finite() else push_ball
				_launch_athlete(other, Vector3(launch.x * 1.45, maxf(12.0, launch.y * 1.5), launch.z * 1.45))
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

## Protective shield shatter ring when repelling an animal or blocking an attack.
func _shield_pop_fx(at: Vector3) -> void:
	if DisplayServer.get_name() == "headless":
		return
	var ring := MeshInstance3D.new()
	var shape := TorusMesh.new()
	shape.inner_radius = 0.78
	shape.outer_radius = 1.0
	shape.rings = 32
	ring.mesh = shape
	var glow := StandardMaterial3D.new()
	glow.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	glow.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	glow.albedo_color = Color(VISUAL.MINT, 0.92)
	ring.material_override = glow
	ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	ring.position = at + Vector3.UP * 0.25
	ring.scale = Vector3.ONE * 0.4
	add_child(ring)
	var tween := create_tween().set_parallel()
	tween.tween_property(ring, "scale", Vector3(4.5, 2.2, 4.5), 0.4).set_ease(Tween.EASE_OUT)
	tween.tween_property(glow, "albedo_color:a", 0.0, 0.45)
	tween.chain().tween_callback(ring.queue_free)

## Glowing cannonball arcing from shooter to target with blast ring on impact.
func _cannon_fx(from: Vector3, to: Vector3) -> void:
	if DisplayServer.get_name() == "headless":
		return
	var shell := MeshInstance3D.new()
	var sphere := SphereMesh.new()
	sphere.radius = 0.42
	sphere.height = 0.84
	shell.mesh = sphere
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color("#202229")
	mat.emission_enabled = true
	mat.emission = Color("#ff6a2b")
	mat.emission_energy_multiplier = 1.6
	shell.material_override = mat
	shell.position = from + Vector3.UP * 0.8
	add_child(shell)
	var mid := from.lerp(to, 0.5) + Vector3.UP * clampf(from.distance_to(to) * 0.22, 4.0, 18.0)
	var tween := create_tween()
	tween.tween_property(shell, "position", mid, 0.16).set_ease(Tween.EASE_OUT)
	tween.tween_property(shell, "position", to + Vector3.UP * 0.3, 0.16).set_ease(Tween.EASE_IN)
	tween.tween_callback(func() -> void:
		shell.queue_free()
		_war_shell_fx(to, 6.0))

## Jagged sky lightning bolt striking down onto [param at].
func _lightning_fx(at: Vector3) -> void:
	if DisplayServer.get_name() == "headless":
		return
	var root := Node3D.new()
	root.position = at
	add_child(root)
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.albedo_color = Color("#fff48f", 0.96)
	var prev := Vector3(0.0, 36.0, 0.0)
	for s in 8:
		var t := float(s + 1) / 8.0
		var next := Vector3(0.0, lerpf(36.0, 0.0, t), 0.0)
		if s < 7:
			next.x = _rng.randf_range(-1.8, 1.8)
			next.z = _rng.randf_range(-1.8, 1.8)
		var seg := MeshInstance3D.new()
		var cyl := CylinderMesh.new()
		cyl.top_radius = 0.26
		cyl.bottom_radius = 0.26
		cyl.height = maxf(0.1, prev.distance_to(next))
		cyl.radial_segments = 8
		seg.mesh = cyl
		seg.material_override = mat
		seg.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		seg.position = (prev + next) * 0.5
		var dir := (next - prev).normalized()
		var side := dir.cross(Vector3.RIGHT if absf(dir.x) < 0.8 else Vector3.FORWARD).normalized()
		seg.basis = Basis(side, dir, side.cross(dir)).orthonormalized()
		root.add_child(seg)
		prev = next
	var flash := MeshInstance3D.new()
	var disc := CylinderMesh.new()
	disc.top_radius = 3.6
	disc.bottom_radius = 3.6
	disc.height = 0.12
	flash.mesh = disc
	flash.material_override = mat
	flash.position = Vector3.UP * 0.15
	root.add_child(flash)
	var tween := create_tween()
	tween.tween_property(mat, "albedo_color:a", 0.0, 0.45).set_ease(Tween.EASE_OUT)
	tween.tween_callback(root.queue_free)

## Fiery artillery blast fireball + expanding shockwave ring at [param at].
func _war_shell_fx(at: Vector3, radius: float) -> void:
	if DisplayServer.get_name() == "headless":
		return
	var fire := MeshInstance3D.new()
	var sphere := SphereMesh.new()
	sphere.radius = 1.0
	sphere.height = 2.0
	fire.mesh = sphere
	var fmat := StandardMaterial3D.new()
	fmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	fmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	fmat.albedo_color = Color("#ff6829", 0.92)
	fire.material_override = fmat
	fire.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	fire.position = at + Vector3.UP * 0.5
	fire.scale = Vector3.ONE * 0.6
	add_child(fire)
	var ring := MeshInstance3D.new()
	var shape := TorusMesh.new()
	shape.inner_radius = 0.84
	shape.outer_radius = 1.0
	ring.mesh = shape
	var rmat := StandardMaterial3D.new()
	rmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	rmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	rmat.albedo_color = Color("#ffd052", 0.9)
	ring.material_override = rmat
	ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	ring.position = at + Vector3.UP * 0.25
	ring.scale = Vector3(0.5, 0.6, 0.5)
	add_child(ring)
	var tween := create_tween().set_parallel()
	tween.tween_property(fire, "scale", Vector3.ONE * clampf(radius * 0.32, 2.2, 5.2), 0.32).set_ease(Tween.EASE_OUT)
	tween.tween_property(fmat, "albedo_color:a", 0.0, 0.42)
	tween.tween_property(ring, "scale", Vector3(radius * 0.85, 1.0, radius * 0.85), 0.45).set_ease(Tween.EASE_OUT)
	tween.tween_property(rmat, "albedo_color:a", 0.0, 0.50)
	tween.chain().tween_callback(func() -> void:
		fire.queue_free()
		ring.queue_free())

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
			_ensure_playable_lie(g)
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

## The card, the fuse, free-run indicator, held item and Terremoto energy.
func _update_chaos_hud() -> void:
	var you := own_golfer()
	# The card itself is on screen (the small card under this panel); only
	# the bomb's fuse, rooftop hint and roaming status are written here.
	var parts: Array[String] = []
	if you != null and you.dead_left > 0.0:
		parts.append("MORREU · RENASCENDO EM %d s..." % ceili(you.dead_left))
	elif _aiming_weapon and you.weapon_equipped != "":
		var max_a := int(WEAPON_AMMO.get(you.weapon_equipped, 3))
		parts.append("MIRANDO %s (%d/%d) · Mouse mira · Clique atira · Dir. guarda" % [WEAPON_NAMES.get(you.weapon_equipped, you.weapon_equipped.to_upper()), you.weapon_ammo, max_a])
	elif _must_walk_to_ball and you != null:
		var d_ball := roundi(Vector2(you.node.position.x - you.ball.pos.x, you.node.position.z - you.ball.pos.z).length())
		parts.append("ANDE E ESCALE ATÉ A SUA BOLA (%d m) · WASD correr · Espaço pular" % d_ball)
	elif _roaming:
		parts.append("CORRENDO PELO MAPA · WASD mover · Espaço pular · Shift/Clique voltar")
	if chaos and chaos_card == "bomba":
		parts.append("BOMBA · já explodiu" if you.bombed else "BOMBA · pavio %d/%d" % [you.fuse, CHAOS.fuse(int(hole_data.par))])
	if chaos and _roof_cup.is_finite():
		parts.append("★ TELHADO: jogue por cima dos prédios")
	var text := "  ·  ".join(parts)
	_chaos_label.text = text
	_chaos_label.visible = not text.is_empty()
	var item_text := ""
	if you.shield:
		item_text += "ESCUDO ATIVO   "
	if you.weapon_equipped != "" and you.weapon_ammo > 0:
		var max_a2 := int(WEAPON_AMMO.get(you.weapon_equipped, 3))
		item_text += "%s (%d/%d)   " % [WEAPON_NAMES.get(you.weapon_equipped, you.weapon_equipped.to_upper()), you.weapon_ammo, max_a2]
	if you.item != "":
		var ready_tag := "EQUIPAR" if you.item in WEAPON_ITEMS else ("USAR" if CHAOS.is_instant_item(you.item) else ("PRONTO" if you.item_armed else "·"))
		item_text += KEYS.fill("golfe", "%s %s ({item})" % [CHAOS.ITEM_NAMES[you.item], ready_tag]) + "   "
	if not chaos:
		_energy_label.visible = not item_text.is_empty()
		_energy_label.text = item_text.strip_edges()
		_energy_label.add_theme_color_override("font_color", VISUAL.MINT)
		return
	_energy_label.visible = true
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

## Center-screen aiming crosshair shown while holding a manual weapon in Race mode,
## with target markers over rival balls and lock-on indicator.
class WeaponCrosshair extends Control:
	var weapon_label := ""
	var locked_label := ""
	var ball_markers: Array = []

	func _draw() -> void:
		var c := size * 0.5
		var gap := 8.0
		var arm := 14.0
		var shadow := Color(VISUAL.NIGHT, 0.85)
		var locked := not locked_label.is_empty()
		var fg := VISUAL.CORAL if locked else VISUAL.YELLOW
		# Highlight visible rival balls so targeting them to blast them far away is effortless.
		for m in ball_markers:
			var at: Vector2 = m.at
			var col: Color = m.color
			var is_lock := bool(m.locked)
			var r := 20.0 if is_lock else 13.0
			draw_arc(at, r + 2.0, 0.0, TAU, 24, shadow, 3.5, true)
			draw_arc(at, r, 0.0, TAU, 24, VISUAL.CORAL if is_lock else col, 2.5 if is_lock else 1.8, true)
			if is_lock:
				draw_line(at + Vector2(-r - 6, 0), at + Vector2(-r + 3, 0), VISUAL.CORAL, 2.5, true)
				draw_line(at + Vector2(r - 3, 0), at + Vector2(r + 6, 0), VISUAL.CORAL, 2.5, true)
				draw_line(at + Vector2(0, -r - 6), at + Vector2(0, -r + 3), VISUAL.CORAL, 2.5, true)
				draw_line(at + Vector2(0, r - 3), at + Vector2(0, r + 6), VISUAL.CORAL, 2.5, true)
			var tag := "%s %dm" % [String(m.name), int(m.dist)]
			draw_string(VISUAL.BODY_BOLD, at + Vector2(-46.0, -r - 6.0), tag, HORIZONTAL_ALIGNMENT_CENTER, 92.0, 13, VISUAL.CREAM)
		for dir: Vector2 in [Vector2.UP, Vector2.DOWN, Vector2.LEFT, Vector2.RIGHT]:
			draw_line(c + dir * gap, c + dir * (gap + arm), shadow, 5.0, true)
			draw_line(c + dir * gap, c + dir * (gap + arm), fg, 2.5, true)
		draw_arc(c, 22.0 if locked else 18.0, 0.0, TAU, 32, Color(VISUAL.CORAL if locked else VISUAL.CREAM, 0.72 if locked else 0.55), 2.0 if locked else 1.5, true)
		draw_circle(c, 3.0, VISUAL.CORAL)
		if not weapon_label.is_empty():
			draw_string(VISUAL.DISPLAY, c + Vector2(-140.0, 44.0), weapon_label, HORIZONTAL_ALIGNMENT_CENTER, 280.0, 16, VISUAL.YELLOW)
		if locked:
			draw_string(VISUAL.DISPLAY, c + Vector2(-170.0, 68.0), locked_label, HORIZONTAL_ALIGNMENT_CENTER, 340.0, 15, VISUAL.CORAL)

## The HUD's pointer to this screen's own ball (golfe.gd _update_ball_locator()):
## a tag with a tip down over the ball, or an arrow on the screen's edge.
class BallLocator extends Control:
	var at := Vector2.ZERO
	var edge := false
	var angle := 0.0
	var text := ""
	var color := Color.WHITE

	func _draw() -> void:
		var font: Font = VISUAL.DISPLAY
		var size_px := 18
		var width := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, size_px).x + 24.0
		var night := Color(VISUAL.NIGHT, 0.9)
		if edge:
			var way := Vector2.from_angle(angle)
			var side := Vector2(-way.y, way.x)
			var tip := at + way * 26.0
			var arrow := PackedVector2Array([tip, at - way * 6.0 + side * 20.0, at - way * 6.0 - side * 20.0])
			draw_colored_polygon(PackedVector2Array([tip + way * 4.0, at - way * 10.0 + side * 25.0, at - way * 10.0 - side * 25.0]), night)
			draw_colored_polygon(arrow, color)
			# The tag beside the arrow, toward the middle of the screen.
			var tag_at := at - way * 34.0 - Vector2(width * 0.5, 14.0)
			tag_at.x = clampf(tag_at.x, 8.0, size.x - width - 8.0)
			tag_at.y = clampf(tag_at.y, 8.0, size.y - 36.0)
			_tag(Rect2(tag_at, Vector2(width, 30.0)), font, size_px)
			return
		var box := Rect2(at - Vector2(width * 0.5, 62.0), Vector2(width, 30.0))
		_tag(box, font, size_px)
		var tip := at - Vector2(0, 14.0)
		draw_colored_polygon(PackedVector2Array([tip + Vector2(0, 4), tip + Vector2(-13, -21), tip + Vector2(13, -21)]), night)
		draw_colored_polygon(PackedVector2Array([tip, tip + Vector2(-9, -18), tip + Vector2(9, -18)]), color)

	func _tag(box: Rect2, font: Font, size_px: int) -> void:
		draw_rect(box.grow(2.0), Color(VISUAL.NIGHT, 0.9))
		draw_rect(box, Color(VISUAL.PANEL, 0.95))
		draw_rect(box, color, false, 2.0)
		draw_string(font, box.position + Vector2(0, 22), text, HORIZONTAL_ALIGNMENT_CENTER, box.size.x, size_px, VISUAL.CREAM)
