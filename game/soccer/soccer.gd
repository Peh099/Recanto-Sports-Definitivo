extends Node3D
## Futebol arcade: 2x2, 3x3 or 4x4 (outfield players and a computer goalkeeper
## per team) on a small caged pitch inside the Arena Recanto. The ball bounces off
## the boards and the end walls; it only goes into the net through the goal
## mouth. The player controls one outfield athlete and takes over whoever gets
## the ball by pass (or Q). Original mode of Recanto Sports: our athletes, our
## art and our electro-funk music.
##
## Controls (the standard of every sport, changeable in the menu,
## game/core/teclas_esportes.gd): WASD move · Ctrl sprint · left mouse shoot
## (hold to charge) · right mouse pass · Shift slide tackle · Q switch
## player · Esc pause. Gamepad: stick, A pass, X shoot, B tackle, LB switch,
## RT sprint.
##
## Every athlete plays with their card (game/core/atributos_atleta.gd):
## speed, shot power (Canhão on long shots), technique (aim, tackles won and
## kept), reach (pickups, tackles, the keeper's saves; Muralha) and stamina;
## EM CHAMAS, VIRADA and DECISIVO switch on during the match.
##
## Match settings: GameConfig meta "futebol_settings", chosen on the menu's
## setup page (pitch, team size, side, by time or by goals, the bots of each team;
## game/soccer/regras_futebol.gd). A tie when the clock runs out goes to
## golden goal.

const VISUAL := preload("res://game/ui/recanto/recanto_theme.gd")
const PROPS := preload("res://game/ui/recanto/sports_props.gd")
const LOOK := preload("res://game/avatar/avatar_look.gd")
const ATHLETE_PHYSICS := preload("res://game/avatar/athlete_physics.gd")
const BODY_GUARD := preload("res://game/avatar/body_guard.gd")
const COLLIDER := preload("res://game/avatar/body_collider.gd")
const PROGRESS := preload("res://game/core/progresso_atleta.gd")
const END_SCREEN := preload("res://game/ui/recanto/fim_de_partida.gd")
const VERSUS := preload("res://game/ui/recanto/versus_intro.gd")
const ATTR := preload("res://game/core/atributos_atleta.gd")
const MOVES := preload("res://game/avatar/movimentos_futebol.gd")
const PAUSE_SCENE := preload("res://game/ui/pause_menu.tscn")
const RULES := preload("res://game/soccer/regras_futebol.gd")
const NET_STATE := preload("res://game/soccer/estado_lan_futebol.gd")
const TUNING := preload("res://game/soccer/ajustes_futebol.gd")
## Plays as pure rules: Q's pick, the shot's spin, turning runs, lofted
## passes, the keeper's distribution, team play, strikes in the air, pitches.
const PLAYS := preload("res://game/soccer/jogadas_futebol.gd")
const CINEMA := preload("res://game/soccer/cinema_futebol.gd")
const REPLAY := preload("res://game/soccer/replay_futebol.gd")
const ANIME_FX := preload("res://game/soccer/anime_fx_futebol.gd")
const POSES := preload("res://game/ui/recanto/poses_menu.gd")
## Futebol Caos: its rules and its look.
const CHAOS := preload("res://game/soccer/caos_futebol.gd")
const CHAOS_FX := preload("res://game/soccer/efeitos_caos_futebol.gd")
const KEYS := preload("res://game/core/teclas_esportes.gd")
const FRIENDS := preload("res://game/volleyball/catalog.gd")
const FRIEND_BOTS := preload("res://game/core/bots_amigos.gd")
## Football's own sounds (tools/audio/gerar_sfx.py): kick, bounce, the ball
## in the net, the referee's whistle, the crowd's cheer and its murmur.
const SOUND_KICK := preload("res://game/audio/sfx/futebol/chute.wav")
const SOUND_BOUNCE := preload("res://game/audio/sfx/futebol/quique.wav")
const SOUND_NET := preload("res://game/audio/sfx/futebol/rede.wav")
const SOUND_WHISTLE := preload("res://game/audio/sfx/comum/apito.wav")
const SOUND_CHEER := preload("res://game/audio/sfx/comum/torcida_vibra.wav")
const SOUND_CROWD := preload("res://game/audio/sfx/comum/torcida_ambiente.wav")
## Sounds a LAN host tells the guests to play, by name.
const SOUNDS := {"kick": SOUND_KICK, "bounce": SOUND_BOUNCE, "net": SOUND_NET, "whistle": SOUND_WHISTLE, "cheer": SOUND_CHEER}

const HALF_LENGTH := 17.0
const HALF_WIDTH := 10.5
const GOAL_HALF := 2.8
const GOAL_HEIGHT := 2.2
const GOAL_DEPTH := 1.4
const BALL_R := 0.22
const DRIBBLE_STEP_DISTANCE := 2.4
const DRIBBLE_CONTACT_PHASE := 0.18
const DRIBBLE_STRIDE_CONTACT := 0.19
## Penalty area (as drawn on the pitch): depth from the goal line and half
## width. The keeper uses the hands only inside it and never leaves it.
const AREA_DEPTH := 4.0
const AREA_HALF := 4.5
## A ball kicked toward the own goal is turned this far past the post (m).
const OWN_GOAL_MARGIN := 0.9
const GRAVITY := 16.0
## How long each kick plays (seconds); the ball leaves at the clip's contact
## moment (movimentos_futebol.gd CONTACT).
const KICK_CLIPS := {"shot": ["fut_chute", 0.5], "pass": ["fut_passe", 0.38], "throw": ["fut_lancamento", 0.6]}
const CELEBRATIONS := ["fut_comemora_aviao", "fut_comemora_soco", "fut_comemora_joelho"]
## Tuning from game/data/futebol.json (ajustes_futebol.gd documents each).
var run_pace: float = TUNING.number("atletas", "corrida")
var sprint_pace: float = TUNING.number("atletas", "arrancada")
var bot_pace: float = TUNING.number("atletas", "ritmo_bots")
var accel: float = TUNING.number("atletas", "aceleracao")
var tackle_time: float = TUNING.number("acoes", "carrinho_s")
var stun_time: float = TUNING.number("acoes", "atordoado_s")
var charge_time: float = TUNING.number("acoes", "carga_chute_s")
var dead_ball_time: float = TUNING.number("bola", "parada_s")
var celebration_time: float = TUNING.number("gol", "comemoracao_s")
var restart_time: float = TUNING.number("gol", "reinicio_s")
const TEAM_COLORS := [VISUAL.CORAL, VISUAL.MINT]
const TEAM_NAMES := ["CASA", "VISITANTE"]

## One athlete on the pitch.
class Athlete:
	var index := 0
	var team := 0
	## Position in the team: 0 is the keeper.
	var slot := 0
	var keeper := false
	var human := false
	## The player's own athlete (look, name and VOCÊ tag); control can move.
	var own := false
	var name := ""
	var look: Dictionary = {}
	var node: Node3D
	var motion: RefCounted
	var tag: Label3D
	var attr: RefCounted
	var home := Vector3.ZERO
	var velocity := Vector3.ZERO
	var facing := Vector3.RIGHT
	var intent := Vector3.ZERO
	var sprinting := false
	var stamina := 1.0
	var stun := 0.0
	var kick_cool := 0.0
	var tackle_t := 0.0
	var tackle_cool := 0.0
	var think := 0.0
	var hold := 0.0
	var celebration_left := 0.0
	var celebrate_clip := "nice1"
	var anim := ""
	var anim_t := 0.0
	var anim_len := 1.0
	## +1 anatomical right leg (".L" on this rig), -1 anatomical left leg (".R").
	var kick_side := 1.0
	var touch := 0.0
	var dribble_facing := Vector3.ZERO
	var entry_phase_offset := INF
	var entry_phase_elapsed := 0.0
	var lean_now := 0.0
	var prev_fwd := 0.0
	## On a LAN guest: 1 on fire, 2 comeback (the host's card state).
	var mood := 0
	## Kick waiting for the foot to meet the ball: {velocity, left, shot}.
	var pending := {}
	var parry_point := Vector3.INF
	# Futebol Caos (caos_futebol.gd): the powers kept (two at most), the
	# special meter and the seconds left of each effect on this athlete.
	var powers: Array = []
	var meter := 0.0
	var burned := 0.0
	var fast := 0.0
	var ginga := 0.0
	var fire_armed := 0.0
	var power_think := 0.0
	## Drible (Shift with the ball): seconds left of the cut, and until the next.
	var cut_t := 0.0
	var cut_cool := 0.0
	## Seconds carrying the ball since getting it (a solo run, coletivo).
	var solo := 0.0
	## Seconds since getting the ball (posse.protecao_s shields it).
	var held_t := 0.0
	## Dribble combos (fintas): seconds left to chain one after a cut, the
	## cut's direction, and seconds until the next combo.
	var combo_t := 0.0
	var combo_dir := Vector3.ZERO
	var feint_cool := 0.0

var athletes: Array[Athlete] = []
var ball: MeshInstance3D
var ball_shadow: MeshInstance3D
var ball_velocity := Vector3.ZERO
## The shot's spin (jogadas_futebol.gd spin_target): x/z sideways m/s², y
## extra fall (> 0 dips). Cleared by any touch, a board or the frame.
var ball_spin := Vector3.ZERO
## The person who may still bend their shot, and for how long (s).
var _spin_seat := -1
var _spin_left := 0.0
var owner_index := -1
var last_touch_team := -1
var last_kicker := -1
var score := [0, 0]
var match_seconds := 180.0
var golden_goal := false
## The match's rules (RULES.normalize of the menu's choices).
var settings: Dictionary = {}
## Athletes per team, keeper included.
var team_size := 4
## The player's team: 0 casa, 1 visitante.
var human_team := 0
var state := "kickoff"           ## kickoff | play | goal | over
var state_time := 0.0
var kickoff_team := 0
var human_index := 2
## Treino (settings.training): only the home team is built, the clock never
## runs and every goal restarts with the ball at the own feet.
var training := false
## LAN session (game/soccer/lan_futebol.gd) when playing on the network.
var lan: Node = null
## Settings handed over by the LAN session (otherwise GameConfig's).
var preset_settings: Dictionary = {}
## This machine's player: the athlete they start as (their seat).
var local_seat := -1
## Who plays whom: seat (one person) -> athlete index they control now.
var controllers: Dictionary = {}
## Shot charge of each seat, -1 when not charging.
var charges: Dictionary = {}
## Buttons each seat held on the last frame (presses are the changes).
var _held_before: Dictionary = {}
## People on LAN: seat -> {name, look}.
var _people: Dictionary = {}
var _finished := false
## LAN guest: where the last snapshot put the athletes and the ball.
var _net_targets: Array = []
var _net_ball := Vector3.ZERO
var presenting := false
## QA: the computer also plays the player's athlete (tools/captura_futebol.gd).
var autoplay := false
## QA counters: passes, shots, tackles that won the ball, keeper saves.
var stats := {"passes": 0, "chutes": 0, "carrinhos": 0, "defesas": 0, "posse_trocas": 0, "bolas_destravadas": 0,
	"caixas": 0, "poderes": 0, "queimados": 0, "especiais": 0, "reposicoes": 0,
	"passes_altos": 0, "aereos": 0, "dribles": 0, "cinematicos": 0, "bicicletas": 0, "fintas": 0, "fintas_certas": 0, "replays": 0}
## The cinematic play running (cinema_futebol.gd; {} when none): {kind,
## actor, t (real s in), freeze, slow, scale, title, color, released, and
## per kind aim / ball_at / velocity / header / struck}.
var cinema: Dictionary = {}
var _cinema_cool := 0.0
var _cinema_overlay: CanvasLayer
## Seconds each seat has held a full shot charge (the superchute).
var _full_hold: Dictionary = {}
## The ball in flight came from a cinematic strike (saving it is epic), and
## who struck it: teammates cannot touch, strike or score on that finishing play.
var _cinema_shot := false
var _cinema_shot_actor := -1
var _cinema_shot_t := 0.0
var _anime_fx: Node3D
var _anime_trail_tint := Color(0, 0, 0, 0)
var _last_ball_pos := Vector3.ZERO
var _cam_look := Vector3.ZERO
## The camera cuts (no glide) into and out of a cinematic.
var _cam_cut := false
var _hud_layer: CanvasLayer
## Goal replays (replay_futebol.gd): the frames kept, the overlay, whether
## one plays, its start on the recorder's clock, real s into it, the camera
## style, and real s since the goal (the recording stops depois_s after it).
## [member replays] false turns them off (measurement tools).
var replays := true
var _recorder := REPLAY.Recorder.new()
var _replay_overlay: CanvasLayer
var _replay_on := false
var _replay_from := 0.0
var _replay_t := 0.0
var _replay_style := 0
var _since_goal := 0.0
## The ball of a chapéu or caneta: its owner picking it up keeps the move going.
var _feint_ball := false
## Seats whose shoot button started a chapéu: ignored until let go.
var _shoot_lock: Dictionary = {}
## Name next to REPLAY (the scorer, on the host).
var _replay_title := ""
## QA: the mate the keeper's last distribution went to.
var throw_target := -1
## Who the ball in flight was passed to (-1: nobody): he comes to meet it.
var pass_target := -1
## QA: what the last shot was (chute, voleio, cabeceio) when it goes in.
var last_shot_kind := ""
var match_reward := {}
var camera: Camera3D
var pause_menu: PauseMenu
var _marker: MeshInstance3D
var _rng := RandomNumberGenerator.new()
## Side (+1 / -1) of the goal the ball is inside, 0 when it is not in a net.
var _in_net := 0.0
var _dead_ball := 0.0
var _shake := 0.0
var _hitstop := 0.0
var _crowd: MultiMeshInstance3D
var _crowd_heads: MultiMeshInstance3D
var _crowd_base: Array[Transform3D] = []
var _crowd_jump := 0.0
var _crowd_voice: AudioStreamPlayer
var _led_paint: Array[StandardMaterial3D] = []
var _clock := 0.0
# HUD
var _score_label: Label
var _clock_label: Label
var _message: Label
var _message_left := 0.0
var _stamina_bar: ProgressBar
var _charge_bar: ProgressBar
var _charge_fill: StyleBoxFlat
## Over the bar: CHUTE while charging a shot, PASSE / PASSE ALTO while the
## pass is held.
var _charge_label: Label
## Command card of the bottom-left corner and its F1 sheet (painel_comandos.gd).
var painel: PainelComandos
var _result: PanelContainer
# Futebol Caos (settings.chaos; caos_futebol.gd has the rules).
var chaos := false
## The pitch played on (futebol.json mapas): colors, ball roll and bounce,
## the athletes' pace and grip.
var pitch: Dictionary = {}
## Boxes on the pitch: id -> [power, position].
var boxes: Dictionary = {}
var _box_id := 0
var _box_left := 0.0
## Seconds the ball stays frozen where it is (nobody touches it meanwhile).
var ball_frozen := 0.0
var _frozen_at := Vector3.ZERO
## The ball is burning (CHAOS.FIRE_*) since [member fire_kicker] kicked it.
var fire_ball := 0
var fire_kicker := -1
## Seconds left of each team's keeper's giant hands.
var giant_hands := [0.0, 0.0]
## Trave Maluca: width of the goal each team defends (1 normal), the
## seconds it lasts, and the width the frames are drawn at now (eases in).
var goal_size := [1.0, 1.0]
var _goal_left := 0.0
var _goal_drawn := [1.0, 1.0]
## Each team's goal frame (scaled on z) and the end boards beside it.
var _goal_frames: Array = [null, null]
var _end_boards: Array = [[], []]
## Whoever passed to the current carrier's team (an assist if it ends in a goal).
var assist_from := -1
## Completed passes in a row by each team (team play, jogadas_futebol.gd).
var pass_chain := [0, 0]
## The shot in flight: passes before it and the shooter's solo run (s); the
## keeper's reach against it (jogadas_futebol.gd keeper_reach).
var _shot_chain := 0
var _shot_solo := 0.0
## Seconds each seat has held pass (-1: not held); the HUD fills its bar to
## the lofted pass with it (a guest gets it in the snapshot).
var pass_holds: Dictionary = {}
var _last_kick_pass := false
## Simulation seconds since the last pass left the passer's foot.
var _pass_t := 0.0
var _fx: Node3D
var _power_labels: Array[Label] = []
var _power_icons: Array[TextureRect] = []
var _meter_bar: ProgressBar
var _meter_label: Label


func _ready() -> void:
	_rng.randomize()
	var chosen: Dictionary = preset_settings
	if chosen.is_empty() and Engine.get_main_loop().root.has_node("GameConfig"):
		chosen = GameConfig.get_meta("futebol_settings", {})
	settings = RULES.normalize(chosen)
	team_size = int(settings.size)
	_people = chosen.get("people", {})
	if local_seat < 0:
		local_seat = maxi(0, _seat_in(settings.roster, RULES.YOU))
	human_team = RULES.seat_team(local_seat, team_size)
	match_seconds = RULES.start_seconds(settings)
	var lineup: Variant = chosen.get("lineup", [])
	if not (lineup is Array and (lineup as Array).size() == 2):
		lineup = RULES.resolve_names(settings.roster, _rng)
	settings.lineup = lineup
	chaos = bool(settings.chaos)
	training = bool(settings.get("training", false))
	pitch = PLAYS.map(int(settings.get("map", 0)))
	_build_pitch()
	_build_stadium()
	_build_athletes()
	_build_ball()
	if chaos:
		_fx = CHAOS_FX.new()
		_fx.name = "Caos"
		add_child(_fx)
		_fx.setup(ball)
		_box_left = CHAOS.first_box()
	camera = Camera3D.new()
	camera.fov = 48.0
	add_child(camera)
	camera.make_current()
	_build_hud()
	_cinema_overlay = CINEMA.Overlay.new()
	add_child(_cinema_overlay)
	_replay_overlay = REPLAY.Overlay.new()
	add_child(_replay_overlay)
	_anime_fx = ANIME_FX.new()
	add_child(_anime_fx)
	_build_pause_menu()
	_crowd_voice = AudioStreamPlayer.new()
	_crowd_voice.stream = SOUND_CROWD
	_crowd_voice.volume_db = -20.0
	_crowd_voice.bus = "sfx" if AudioServer.get_bus_index("sfx") >= 0 else "Master"
	add_child(_crowd_voice)
	if DisplayServer.get_name() != "headless":
		_crowd_voice.play()
		_crowd_voice.finished.connect(_crowd_voice.play)
	_reset_kickoff(0)
	_update_camera(1.0)
	if lan == null:
		_present_match.call_deferred()


# ------------------------------------------------------------------- pitch ---
func _paint(color: Color, rough := 0.85) -> StandardMaterial3D:
	var paint := StandardMaterial3D.new()
	paint.albedo_color = color
	paint.roughness = rough
	return paint

func _box(at: Vector3, size: Vector3, color: Color, parent: Node3D = self) -> MeshInstance3D:
	var mesh := BoxMesh.new()
	mesh.size = size
	var node := MeshInstance3D.new()
	node.mesh = mesh
	node.material_override = _paint(color)
	node.position = at
	parent.add_child(node)
	return node

func _cylinder(at: Vector3, radius: float, height: float, color: Color, sides := 16, parent: Node3D = self) -> MeshInstance3D:
	var mesh := CylinderMesh.new()
	mesh.top_radius = radius
	mesh.bottom_radius = radius
	mesh.height = height
	mesh.radial_segments = sides
	var node := MeshInstance3D.new()
	node.mesh = mesh
	node.material_override = _paint(color, 0.4)
	node.position = at
	parent.add_child(node)
	return node

func _build_pitch() -> void:
	var world := WorldEnvironment.new()
	world.environment = Environment.new()
	var sky := Sky.new()
	var sky_paint := ProceduralSkyMaterial.new()
	var sky_colors: Array = pitch.get("ceu", ["#2b2f63", "#e98f73"])
	sky_paint.sky_top_color = Color(String(sky_colors[0]))
	sky_paint.sky_horizon_color = Color(String(sky_colors[1]))
	sky_paint.ground_horizon_color = Color(String(sky_colors[1]))
	sky_paint.ground_bottom_color = Color("#1f2036")
	sky.sky_material = sky_paint
	world.environment.background_mode = Environment.BG_SKY
	world.environment.sky = sky
	world.environment.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	world.environment.ambient_light_energy = 0.85
	world.environment.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	world.environment.glow_enabled = true
	world.environment.glow_intensity = 0.55
	world.environment.glow_bloom = 0.05
	world.environment.ssao_enabled = true
	world.environment.ssao_intensity = 1.2
	add_child(world)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-55, -30, 0)
	sun.light_energy = float(pitch.get("luz", 1.05))
	sun.light_color = Color("#ffe8d0")
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 60.0
	add_child(sun)
	var fill := DirectionalLight3D.new()
	fill.rotation_degrees = Vector3(-35, 150, 0)
	fill.light_energy = 0.35
	fill.light_color = Color("#a9c4ff")
	add_child(fill)
	# Grass: mown stripes with a fine noise so it does not look flat.
	var noise := FastNoiseLite.new()
	noise.frequency = 0.08
	var grain := NoiseTexture2D.new()
	grain.noise = noise
	grain.seamless = true
	grain.width = 256
	grain.height = 256
	# Gentle variation only (±8%), so the stripes stay clean.
	var tones := Gradient.new()
	tones.set_color(0, Color(0.86, 0.88, 0.86))
	tones.set_color(1, Color(1.0, 1.0, 1.0))
	grain.color_ramp = tones
	_box(Vector3(0, -0.09, 0), Vector3(90, 0.1, 70), Color("#2c2a42"))
	var runoff := _box(Vector3(0, -0.045, 0), Vector3(HALF_LENGTH * 2.0 + 4.0, 0.05, HALF_WIDTH * 2.0 + 1.4), Color(String(pitch.get("borda", "#3f8a4a"))))
	var turf := runoff.material_override as StandardMaterial3D
	turf.albedo_texture = grain
	turf.uv1_triplanar = true
	turf.uv1_scale = Vector3(0.35, 0.35, 0.35)
	var stripes := 12
	for i in stripes:
		var width := HALF_LENGTH * 2.0 / stripes
		var stripe := _box(Vector3(-HALF_LENGTH + width * (i + 0.5), -0.02, 0), Vector3(width, 0.04, HALF_WIDTH * 2.0),
			Color(String(pitch.get("grama", ["#58a85c", "#63b567"])[i % 2])))
		var grass := stripe.material_override as StandardMaterial3D
		grass.albedo_texture = grain
		grass.uv1_triplanar = true
		grass.uv1_scale = Vector3(0.35, 0.35, 0.35)
		grass.roughness = 0.95
	var line := Color(String(pitch.get("linha", "#f6f3e8")))
	_box(Vector3(0, 0.005, 0), Vector3(0.12, 0.012, HALF_WIDTH * 2.0), line)
	for side in [-1.0, 1.0]:
		_box(Vector3(0, 0.005, side * HALF_WIDTH), Vector3(HALF_LENGTH * 2.0 + 0.12, 0.012, 0.12), line)
		_box(Vector3(side * HALF_LENGTH, 0.005, 0), Vector3(0.12, 0.012, HALF_WIDTH * 2.0), line)
		# Penalty area, goal area and the penalty spot.
		_box(Vector3(side * (HALF_LENGTH - AREA_DEPTH), 0.005, 0), Vector3(0.12, 0.012, AREA_HALF * 2.0), line)
		_box(Vector3(side * (HALF_LENGTH - 1.6), 0.005, 0), Vector3(0.12, 0.012, 5.2), line)
		for edge in [-1.0, 1.0]:
			_box(Vector3(side * (HALF_LENGTH - AREA_DEPTH * 0.5), 0.005, edge * AREA_HALF), Vector3(AREA_DEPTH, 0.012, 0.12), line)
			_box(Vector3(side * (HALF_LENGTH - 0.8), 0.005, edge * 2.6), Vector3(1.6, 0.012, 0.12), line)
		var spot := _cylinder(Vector3(side * (HALF_LENGTH - 3.0), 0.006, 0), 0.12, 0.012, line)
		spot.material_override = _paint(line)
	_ring(Vector3(0, 0.006, 0), 2.9, 3.02, line)
	_cylinder(Vector3(0, 0.006, 0), 0.14, 0.012, line).material_override = _paint(line)
	for side in [-1.0, 1.0]:
		_build_goal(side)

func _ring(at: Vector3, inner: float, outer: float, color: Color) -> MeshInstance3D:
	var torus := TorusMesh.new()
	torus.inner_radius = inner
	torus.outer_radius = outer
	torus.rings = 64
	var ring := MeshInstance3D.new()
	ring.mesh = torus
	ring.scale = Vector3(1, 0.02, 1)
	ring.position = at
	ring.material_override = _paint(color)
	add_child(ring)
	return ring

## A net grid texture (white strings, transparent holes).
func _net_material() -> StandardMaterial3D:
	var image := Image.create(64, 64, false, Image.FORMAT_RGBA8)
	image.fill(Color(1, 1, 1, 0))
	for i in 64:
		for k in [0, 1, 32, 33]:
			image.set_pixel(i, k, Color(1, 1, 1, 0.85))
			image.set_pixel(k, i, Color(1, 1, 1, 0.85))
	var paint := StandardMaterial3D.new()
	paint.albedo_texture = ImageTexture.create_from_image(image)
	paint.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
	paint.alpha_scissor_threshold = 0.3
	paint.cull_mode = BaseMaterial3D.CULL_DISABLED
	paint.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	return paint

func _net_panel(center: Vector3, size: Vector2, rotation: Vector3, paint: StandardMaterial3D, parent: Node3D = self) -> void:
	var quad := QuadMesh.new()
	quad.size = size
	var panel := MeshInstance3D.new()
	panel.mesh = quad
	var own := paint.duplicate() as StandardMaterial3D
	own.uv1_scale = Vector3(size.x * 3.0, size.y * 3.0, 1)
	panel.material_override = own
	panel.position = center
	panel.rotation = rotation
	parent.add_child(panel)

func _build_goal(side: float) -> void:
	var white := Color("#f7f7f7")
	var x: float = side * HALF_LENGTH
	# One frame per goal, scaled on z when the Trave Maluca widens or narrows it.
	var frame := Node3D.new()
	frame.name = "Gol%d" % _defender_of(side)
	add_child(frame)
	_goal_frames[_defender_of(side)] = frame
	for edge in [-1.0, 1.0]:
		_cylinder(Vector3(x + side * 0.06, GOAL_HEIGHT * 0.5, edge * GOAL_HALF), 0.07, GOAL_HEIGHT, white, 16, frame)
		# Back stanchions of the frame.
		_cylinder(Vector3(x + side * GOAL_DEPTH, GOAL_HEIGHT * 0.5, edge * GOAL_HALF), 0.03, GOAL_HEIGHT, Color("#c9ccd6"), 16, frame)
	var bar := _cylinder(Vector3(x + side * 0.06, GOAL_HEIGHT, 0), 0.07, GOAL_HALF * 2.0 + 0.14, white, 16, frame)
	bar.rotation.x = PI * 0.5
	var net := _net_material()
	_net_panel(Vector3(x + side * GOAL_DEPTH, GOAL_HEIGHT * 0.5, 0), Vector2(GOAL_HALF * 2.0, GOAL_HEIGHT), Vector3(0, PI * 0.5, 0), net, frame)
	_net_panel(Vector3(x + side * GOAL_DEPTH * 0.5, GOAL_HEIGHT, 0), Vector2(GOAL_DEPTH, GOAL_HALF * 2.0), Vector3(-PI * 0.5, 0, 0), net, frame)
	for edge in [-1.0, 1.0]:
		_net_panel(Vector3(x + side * GOAL_DEPTH * 0.5, GOAL_HEIGHT * 0.5, edge * GOAL_HALF), Vector2(GOAL_DEPTH, GOAL_HEIGHT), Vector3.ZERO, net, frame)


# ----------------------------------------------------------------- stadium ---
func _build_stadium() -> void:
	var board := Color(String(pitch.get("placa", "#262a4d")))
	# Boards: low on the camera side, LED strips on top, and the end walls.
	for side in [-1.0, 1.0]:
		_box(Vector3(0, 0.45, side * (HALF_WIDTH + 0.45)), Vector3(HALF_LENGTH * 2.0 + 1.0, 0.9, 0.2), board)
		_led(Vector3(0, 0.62, side * (HALF_WIDTH + 0.33)), Vector3(HALF_LENGTH * 2.0, 0.36, 0.04), side)
		for edge in [-1.0, 1.0]:
			var length := HALF_WIDTH - GOAL_HALF + 0.5
			var end := _box(Vector3(side * (HALF_LENGTH + 0.45), 0.45, edge * (GOAL_HALF + 0.2 + length * 0.5)), Vector3(0.2, 0.9, length), board)
			end.set_meta("edge", edge)
			end.set_meta("length", length)
			_end_boards[_defender_of(side)].append(end)
		# Tall net fence behind each goal: the ball never leaves the cage.
		var fence := _net_material()
		_net_panel(Vector3(side * (HALF_LENGTH + 0.5), 2.7, 0), Vector2(HALF_WIDTH * 2.0, 3.6), Vector3(0, PI * 0.5, 0), fence)
	# Glass above the far boards.
	var glass := StandardMaterial3D.new()
	glass.albedo_color = Color(0.8, 0.9, 1.0, 0.07)
	glass.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_box(Vector3(0, 2.0, -(HALF_WIDTH + 0.45)), Vector3(HALF_LENGTH * 2.0, 2.2, 0.05), Color.WHITE).material_override = glass
	# Stands: far side and behind both goals, three tiers each, with a crowd.
	var seats: Array[Transform3D] = []
	var palette := [VISUAL.CORAL, VISUAL.MINT, VISUAL.YELLOW, VISUAL.LAVENDER, VISUAL.CREAM, Color("#ff9ad0"), Color("#79b8ff")]
	for tier in 4:
		var z := -(HALF_WIDTH + 2.2 + tier * 1.3)
		var y := 0.5 + tier * 0.75
		_box(Vector3(0, y * 0.5, z), Vector3(HALF_LENGTH * 2.0 + 6.0, y, 1.3), Color("#343a66").darkened(tier * 0.06))
		for k in int((HALF_LENGTH * 2.0 + 4.0) / 0.62):
			if _rng.randf() < 0.86:
				seats.append(Transform3D(Basis(), Vector3(-HALF_LENGTH - 2.0 + k * 0.62 + _rng.randf_range(-0.1, 0.1), y + 0.42, z + 0.1)))
		for side in [-1.0, 1.0]:
			var x: float = side * (HALF_LENGTH + 2.4 + tier * 1.3)
			_box(Vector3(x, y * 0.5, -1.5), Vector3(1.3, y, HALF_WIDTH * 2.0 + 4.0), Color("#343a66").darkened(tier * 0.06))
			for k in int((HALF_WIDTH * 2.0 + 2.0) / 0.62):
				if _rng.randf() < 0.82:
					seats.append(Transform3D(Basis(), Vector3(x - side * 0.1, y + 0.42, -HALF_WIDTH - 2.5 + k * 0.62)))
	var body := CapsuleMesh.new()
	body.radius = 0.2
	body.height = 0.78
	var multi := MultiMesh.new()
	multi.transform_format = MultiMesh.TRANSFORM_3D
	multi.use_colors = true
	multi.mesh = body
	multi.instance_count = seats.size()
	for i in seats.size():
		multi.set_instance_transform(i, seats[i])
		multi.set_instance_color(i, palette[_rng.randi() % palette.size()])
	_crowd = MultiMeshInstance3D.new()
	_crowd.multimesh = multi
	var crowd_paint := StandardMaterial3D.new()
	crowd_paint.vertex_color_use_as_albedo = true
	crowd_paint.roughness = 0.9
	_crowd.material_override = crowd_paint
	add_child(_crowd)
	_crowd_base = seats
	# Heads on the shirts (skin tones), moving with them.
	var skull := SphereMesh.new()
	skull.radius = 0.17
	skull.height = 0.34
	skull.radial_segments = 10
	skull.rings = 6
	var heads := MultiMesh.new()
	heads.transform_format = MultiMesh.TRANSFORM_3D
	heads.use_colors = true
	heads.mesh = skull
	heads.instance_count = seats.size()
	var skins := [Color("#f3d3be"), Color("#e2b48f"), Color("#c58c65"), Color("#a76a48"), Color("#7b4a33"), Color("#5a3424")]
	for i in seats.size():
		heads.set_instance_transform(i, seats[i].translated(Vector3.UP * 0.55))
		heads.set_instance_color(i, skins[_rng.randi() % skins.size()])
	_crowd_heads = MultiMeshInstance3D.new()
	_crowd_heads.multimesh = heads
	_crowd_heads.material_override = crowd_paint
	add_child(_crowd_heads)
	# Floodlight towers at the corners: a mast and a glowing lamp head.
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			var base := Vector3(sx * (HALF_LENGTH + 5.5), 0, sz * (HALF_WIDTH + 5.0))
			_cylinder(base + Vector3.UP * 6.0, 0.18, 12.0, Color("#3b4170"), 8)
			var lamp := _box(base + Vector3(0, 12.2, 0), Vector3(2.2, 1.0, 0.4), Color("#fff6d8"))
			lamp.look_at_from_position(lamp.position, Vector3(0, 0, 0))
			var glow := StandardMaterial3D.new()
			glow.albedo_color = Color("#fff6d8")
			glow.emission_enabled = true
			glow.emission = Color("#fff1c2")
			glow.emission_energy_multiplier = 4.0
			lamp.material_override = glow
	# Sponsor-free signs of the arena itself.
	for side in [-1.0, 1.0]:
		var sign := Label3D.new()
		sign.text = "ARENA RECANTO"
		VISUAL.world_label(sign, VISUAL.YELLOW)
		sign.font_size = 260
		sign.outline_size = 40
		sign.position = Vector3(side * 9.0, 5.4, -(HALF_WIDTH + 7.6))
		add_child(sign)

## An LED strip on a board; its color pulses with the match (goals flash it).
func _led(at: Vector3, size: Vector3, side: float) -> void:
	var strip := _box(at, size, VISUAL.NIGHT)
	var paint := StandardMaterial3D.new()
	paint.albedo_color = Color("#141833")
	paint.emission_enabled = true
	paint.emission = VISUAL.LAVENDER
	paint.emission_energy_multiplier = 1.4
	strip.material_override = paint
	_led_paint.append(paint)
	for k in 5:
		var text := Label3D.new()
		text.text = "RECANTO SPORTS" if k % 2 == 0 else "FUTEBOL ARCADE"
		VISUAL.world_label(text, VISUAL.CREAM)
		text.font_size = 48
		text.outline_size = 0
		text.position = at + Vector3(-HALF_LENGTH + 3.4 + k * 7.0, 0, side * -0.03)
		text.rotation.y = 0.0 if side < 0 else PI
		add_child(text)

func _animate_stadium(dt: float) -> void:
	_clock += dt
	_crowd_jump = maxf(0.0, _crowd_jump - dt)
	var multi := _crowd.multimesh
	var jump := smoothstep(0.0, 0.4, _crowd_jump)
	for i in _crowd_base.size():
		var t := _crowd_base[i]
		var bob := sin(_clock * 3.0 + i * 1.7) * 0.03 + absf(sin(_clock * 9.0 + i)) * 0.35 * jump
		multi.set_instance_transform(i, Transform3D(t.basis, t.origin + Vector3.UP * bob))
		_crowd_heads.multimesh.set_instance_transform(i, Transform3D(t.basis, t.origin + Vector3.UP * (bob + 0.55)))
	for k in _led_paint.size():
		var paint := _led_paint[k]
		if _crowd_jump > 0.0:
			paint.emission = TEAM_COLORS[maxi(last_touch_team, 0)] if fmod(_clock * 6.0, 1.0) < 0.5 else VISUAL.YELLOW
		else:
			paint.emission = VISUAL.LAVENDER.lerp(VISUAL.MINT, 0.5 + 0.5 * sin(_clock * 0.8 + k))


# -------------------------------------------------------------------- ball ---
func _build_ball() -> void:
	var sphere := SphereMesh.new()
	sphere.radius = BALL_R
	sphere.height = BALL_R * 2.0
	sphere.radial_segments = 48
	sphere.rings = 24
	ball = MeshInstance3D.new()
	ball.mesh = sphere
	ball.material_override = PROPS.soccer_ball_material()
	add_child(ball)
	var disc := CylinderMesh.new()
	disc.top_radius = BALL_R * 1.1
	disc.bottom_radius = BALL_R * 1.1
	disc.height = 0.01
	ball_shadow = MeshInstance3D.new()
	ball_shadow.mesh = disc
	var shade := StandardMaterial3D.new()
	shade.albedo_color = Color(0, 0, 0, 0.35)
	shade.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	shade.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	ball_shadow.material_override = shade
	add_child(ball_shadow)


# ---------------------------------------------------------------- athletes ---
## Athlete index of the first [param pick] in [param roster], -1 if none.
func _seat_in(roster: Array, pick: String) -> int:
	for team in roster.size():
		var at: int = (roster[team] as Array).find(pick)
		if at >= 0:
			return team * team_size + at
	return -1

func _build_athletes() -> void:
	var names: Array = settings.lineup
	for team in (1 if training else 2):
		for slot in team_size:
			var a := Athlete.new()
			a.index = athletes.size()
			a.team = team
			a.slot = slot
			a.keeper = slot == 0
			a.own = a.index == local_seat
			var person: bool = names[team][slot] == RULES.YOU
			var guest: Dictionary = _people.get(a.index, {})
			a.name = VERSUS.player_name() if a.own else (String(guest.get("name", "Jogador")) if person else String(names[team][slot]))
			var look: Dictionary
			if a.own:
				look = LOOK.local_look().duplicate(true)
			elif person:
				look = LOOK.clean(guest.get("look", {}))
			elif FRIENDS.BOTS.has(a.name):
				look = FRIENDS.bot_look(a.name, TEAM_COLORS[team])
			else:
				look = LOOK.bot_look(a.index, TEAM_COLORS[team])
			look.shirt = TEAM_COLORS[team] if not a.keeper else Color("#ffd45d")
			a.look = look
			# Friends' bots: their card is the same in every sport (bots_amigos.gd).
			var card: Dictionary = look.get("ficha", {}) if person else FRIEND_BOTS.card(a.name)
			if person:
				controllers[a.index] = a.index
			a.attr = ATTR.live(ATTR.compute(float(look.get("height", 0.0)), float(look.get("weight", 0.0)), card), card)
			a.attr.triggered.connect(_on_attribute_trigger.bind(a))
			a.node = Node3D.new()
			a.node.name = "Atleta%d" % a.index
			add_child(a.node)
			var avatar := LOOK.attach(a.node, look)
			if avatar != null:
				a.motion = avatar.get_meta("motion")
			a.tag = Label3D.new()
			a.tag.text = "VOCÊ" if a.own else a.name
			VISUAL.world_label(a.tag, (TEAM_COLORS[team] as Color).lightened(0.35))
			a.tag.font_size = 72
			a.tag.outline_size = 12
			a.tag.billboard = BaseMaterial3D.BILLBOARD_ENABLED
			a.tag.no_depth_test = true
			a.tag.position = Vector3.UP * 2.0
			a.node.add_child(a.tag)
			athletes.append(a)
	_refresh_humans()
	var ring := TorusMesh.new()
	ring.inner_radius = 0.55
	ring.outer_radius = 0.68
	_marker = MeshInstance3D.new()
	_marker.mesh = ring
	_marker.scale = Vector3(1, 0.05, 1)
	var glow := StandardMaterial3D.new()
	glow.albedo_color = VISUAL.YELLOW
	glow.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_marker.material_override = glow
	add_child(_marker)

func _side(team: int) -> float:
	return 1.0 if team == 0 else -1.0

func _formation_spot(a: Athlete) -> Vector3:
	var base := RULES.formation_spot(team_size, a.slot)
	return Vector3(base.x * _side(a.team), 0, base.z * _side(a.team))

func _reset_kickoff(team: int) -> void:
	kickoff_team = team
	state = "kickoff"
	state_time = 0.0
	owner_index = -1
	_in_net = 0.0
	_dead_ball = 0.0
	ball_velocity = Vector3.ZERO
	ball_spin = Vector3.ZERO
	_spin_left = 0.0
	pass_chain = [0, 0]
	ball.position = Vector3(0, BALL_R, 0)
	charges.clear()
	if not cinema.is_empty():
		_cinema_end()
	_clear_cinema_shot()
	_pass_t = 0.0
	if _anime_fx != null:
		_anime_fx.clear_trail()
	ball_frozen = 0.0
	fire_ball = CHAOS.FIRE_NONE
	fire_kicker = -1
	assist_from = -1
	for a in athletes:
		a.burned = 0.0
		a.fire_armed = 0.0
	# Everyone starts the play on their own seat.
	for seat in controllers.keys():
		controllers[seat] = seat
	_refresh_humans()
	for a in athletes:
		a.home = _formation_spot(a)
		a.node.position = a.home
		a.velocity = Vector3.ZERO
		a.stun = 0.0
		a.tackle_t = 0.0
		a.celebration_left = 0.0
		a.anim_t = 0.0
		a.pending = {}
		a.facing = Vector3(_side(a.team), 0, 0)
	# The kicking team's first forward takes the ball at the spot.
	var taker := athletes[team * team_size + RULES.own_slot(team_size)]
	taker.node.position = Vector3(-0.55 * _side(team), 0, 0)
	owner_index = taker.index
	_hand_over(taker)
	_show_message("PREPARAR...", 1.0, VISUAL.CREAM)


# -------------------------------------------------------------------- loop ---
func _physics_process(dt: float) -> void:
	if lan != null and not lan.is_host():
		_guest_frame(dt)
		return
	_animate_stadium(dt)
	if presenting or (lan == null and pause_menu != null and pause_menu.is_open()):
		_animate_all(0.0)
		return
	if lan == null and _hitstop > 0.0:
		_hitstop = maxf(0.0, _hitstop - dt)
		_update_camera(dt)
		return
	state_time += dt
	_message_left -= dt
	_message.visible = _message_left > 0.0
	for a in athletes:
		a.attr.tick(dt)
		a.attr.set_stamina(a.stamina)
		a.attr.set_decisive(golden_goal or (match_seconds <= 60.0 and state == "play"))
		a.tag.modulate = VISUAL.YELLOW if a.attr.on_fire() else (VISUAL.MINT if a.attr.comeback() else (TEAM_COLORS[a.team] as Color).lightened(0.35))
	var step := dt
	match state:
		"kickoff":
			if state_time >= 1.0:
				state = "play"
				_sound(SOUND_WHISTLE, -6.0)
				_show_message("VALENDO!", 0.8, VISUAL.YELLOW)
		"goal":
			if not cinema.is_empty():
				_cinema_time(dt)
			for a in athletes:
				a.celebration_left = maxf(0.0, a.celebration_left - dt)
				a.intent = Vector3.ZERO
			_step_athletes(dt, false)
			_step_ball(dt)
			if state_time >= restart_time:
				if replays and not autoplay and REPLAY.wanted(training, _recorder.span()):
					_replay_begin()
				else:
					_after_goal()
		"replay":
			_replay_t += dt
			if _replay_skip() or _replay_t >= REPLAY.duration(_replay_from, _recorder.last()):
				_replay_end()
				_after_goal()
			else:
				_replay_show(_replay_from + _replay_t * float(REPLAY.section().get("ritmo", 0.65)))
				_update_camera(dt)
				_step_anime_fx(dt)
				_update_hud()
				return
		"play":
			# A cinematic play stops the world for its wind-up, then slows it.
			step = _cinema_time(dt)
			if step < 0.0:
				_cinema_freeze_frame(dt)
				return
			if not golden_goal and not training:
				match_seconds = maxf(0.0, match_seconds - step)
				match RULES.verdict(settings, score, match_seconds, golden_goal):
					"golden":
						golden_goal = true
						_sound(SOUND_WHISTLE, -6.0)
						_show_message("GOL DE OURO!", 2.0, VISUAL.YELLOW)
					"finish":
						_finish()
			if not autoplay:
				_control_people(step)
				_shot_spin(step)
			for a in athletes:
				if not a.human or autoplay:
					_think(a, step)
			if chaos:
				_chaos_step(step)
			_step_athletes(step, true)
			_step_ball(step)
			_check_goal()
	_animate_all(step)
	_replay_record(dt)
	_chaos_visuals()
	_update_camera(dt)
	_step_anime_fx(dt)
	_update_hud()

## This machine's buttons and move (keyboard or the first gamepad).
func capture_input() -> Dictionary:
	# Keyboard, mouse and gamepad (teclas_esportes.gd); A also passes.
	var move := KEYS.move("futebol").limit_length(1.0)
	return {
		"x": move.x, "z": move.y,
		"sprint": KEYS.held("futebol", "correr"),
		"pass": KEYS.held("futebol", "passar") or KEYS.pad_held({"t": "joyb", "c": JOY_BUTTON_A}),
		"shoot": KEYS.held("futebol", "chutar"),
		"tackle": KEYS.held("futebol", "carrinho"),
		"switch": KEYS.held("futebol", "trocar"),
		"power1": KEYS.held("futebol", "poder1"),
		"power2": KEYS.held("futebol", "poder2"),
		"special": KEYS.held("futebol", "especial"),
	}


# ------------------------------------------------------------------ people ---
## Marks who is played by a person and which athlete this machine follows.
func _refresh_humans() -> void:
	for a in athletes:
		a.human = false
	for seat in controllers:
		athletes[int(controllers[seat])].human = true
	human_index = int(controllers.get(local_seat, local_seat))

func _give_control(seat: int, index: int) -> void:
	controllers[seat] = index
	_refresh_humans()

## Seat of the person playing [param a], -1 for a bot.
func _seat_of(a: Athlete) -> int:
	for seat in controllers:
		if int(controllers[seat]) == a.index:
			return int(seat)
	return -1

## [param a] got the ball: a person of its team takes it over (the one who
## passed, else the closest), unless someone already plays it.
func _hand_over(a: Athlete, from_seat := -1) -> void:
	if autoplay or a.keeper or a.human:
		return
	var seat := from_seat
	if seat < 0:
		var best_d := INF
		for candidate in controllers:
			var now: Athlete = athletes[int(controllers[candidate])]
			if now.team != a.team:
				continue
			var d := _flat(now.node.position).distance_to(_flat(a.node.position))
			if d < best_d:
				best_d = d
				seat = int(candidate)
	if seat >= 0:
		_give_control(seat, a.index)

## Moves every person's athlete: this machine's from its keys, guests' from
## what the LAN session received.
func _control_people(dt: float) -> void:
	for seat in controllers.keys():
		var input: Dictionary
		if int(seat) == local_seat:
			input = {} if pause_menu != null and pause_menu.is_open() else capture_input()
		elif lan != null:
			input = lan.input_for(int(seat))
		else:
			continue
		_control(int(seat), input, dt)

func _control(seat: int, input: Dictionary, dt: float) -> void:
	var me := athletes[int(controllers[seat])]
	var before: Dictionary = _held_before.get(seat, {})
	_held_before[seat] = input
	# Shoot pressed for a chapéu counts as nothing until it is let go.
	if _shoot_lock.has(seat):
		if bool(input.get("shoot", false)):
			input = input.duplicate()
			input.shoot = false
		else:
			_shoot_lock.erase(seat)
	var pressed := func(button: String) -> bool:
		return bool(input.get(button, false)) and not bool(before.get(button, false))
	var keys := Vector3(float(input.get("x", 0.0)), 0, float(input.get("z", 0.0))).limit_length(1.0)
	# The run turns toward the keys instead of snapping to 8 directions.
	me.intent = PLAYS.steer(_flat(me.velocity), keys, _flat(me.velocity).length() / sprint_pace, dt)
	me.sprinting = bool(input.get("sprint", false))
	# The keeper threw it to me and I am not steering: run to meet it (as a
	# bot would), so his ball is not left for the rivals.
	if keys.length() < 0.1 and _keeper_ball_for(me):
		me.intent = _toward(me.node.position, _pass_meet_point(me))
		me.sprinting = true
	var charge := float(charges.get(seat, -1.0))
	if pressed.call("switch"):
		_switch_player(seat)
		me = athletes[int(controllers[seat])]
	if chaos:
		if pressed.call("power1"):
			_use_power(me, 0)
		elif pressed.call("power2"):
			_use_power(me, 1)
		if pressed.call("special"):
			_special(me)
	# Pass on release: a tap goes on the ground, a hold (passe.alto_segurar_s) lofted.
	var hold := float(pass_holds.get(seat, -1.0))
	if pressed.call("pass"):
		hold = 0.0
	elif bool(input.get("pass", false)) and hold >= 0.0:
		hold += dt
	var pass_released := hold >= 0.0 and not bool(input.get("pass", false))
	pass_holds[seat] = -1.0 if pass_released else hold
	# A ball in the air within reach: shoot strikes it first time; Shift (or
	# shoot with Shift held) at a high one is the bicycle kick.
	var bike_key: bool = owner_index < 0 and pressed.call("tackle") and PLAYS.bicycle(ball.position.y, me.facing, Vector3.ZERO, true)
	if owner_index < 0 and (pressed.call("shoot") or bike_key) and me.kick_cool <= 0.0 and me.stun <= 0.0 and ball_frozen <= 0.0 \
			and fire_ball == CHAOS.FIRE_NONE and not _cinema_blocks(me) and not _pass_blocks_passer(me) \
			and PLAYS.air_strike(me.node.position, ball.position):
		_air_strike(me, false, -1.0, bike_key or bool(input.get("tackle", false)))
		charges[seat] = -1.0
		return
	# A teammate's pass on its way to me: shoot held charges the first-time
	# finish; a ball in the air within reach is struck at once with it, one on
	# the ground is shot as it arrives (or on release, if still held).
	var incoming := owner_index < 0 and _last_kick_pass and last_touch_team == me.team and last_kicker >= 0 \
		and last_kicker != me.index
	if incoming:
		if pressed.call("tackle"):
			charge = -1.0
		elif bool(input.get("shoot", false)):
			charge = minf(1.0, maxf(charge, 0.0) + dt / charge_time)
		if charge >= 0.0 and me.kick_cool <= 0.0 and me.stun <= 0.0 and ball_frozen <= 0.0 and fire_ball == CHAOS.FIRE_NONE \
				and not _cinema_blocks(me) and PLAYS.air_strike(me.node.position, ball.position):
			_air_strike(me, false, charge, bool(input.get("tackle", false)))
			charge = -1.0
		charges[seat] = charge
		return
	# Dribble combos: right after a Shift cut, Shift again (sainha, or the
	# elástico back against the cut), shoot (chapéu) or pass (caneta).
	if owner_index == me.index and me.pending.is_empty() and me.combo_t > 0.0:
		var combo := ""
		if pressed.call("tackle"):
			combo = PLAYS.feint_combo("tackle", keys, me.combo_dir)
		elif pressed.call("shoot"):
			combo = PLAYS.feint_combo("shoot", keys, me.combo_dir)
		elif pressed.call("pass"):
			combo = PLAYS.feint_combo("pass", keys, me.combo_dir)
		if combo != "" and _feint(me, combo, keys):
			pass_holds[seat] = -1.0
			charges[seat] = -1.0
			if combo == "chapeu":
				_shoot_lock[seat] = true
			return
	if owner_index == me.index and me.pending.is_empty():
		if pass_released:
			charge = -1.0
			_pass(me, me.intent if me.intent.length() > 0.2 else me.facing, hold >= float(PLAYS.section("passe").get("alto_segurar_s", 0.22)))
		elif charge >= 0.0 and pressed.call("tackle"):
			# Cancel shot charge without shooting on release.
			charge = -1.0
		elif pressed.call("tackle"):
			_dribble(me)
		elif bool(input.get("shoot", false)):
			charge = minf(1.0, maxf(charge, 0.0) + dt / charge_time)
			# Full and still held: the superchute (cinema_futebol.gd).
			_full_hold[seat] = float(_full_hold.get(seat, 0.0)) + dt if charge >= 1.0 else 0.0
			var rival := _nearest_opponent(me)
			var room: float = _flat(rival.node.position).distance_to(_flat(me.node.position)) if rival != null else INF
			if CINEMA.superchute_ready(float(_full_hold[seat]), room) \
					and _cinema_superchute(me, me.intent if me.intent.length() > 0.2 else me.facing):
				charge = -1.0
				_full_hold[seat] = 0.0
		elif charge >= 0.0:
			_full_hold[seat] = 0.0
			_shoot(me, charge, me.intent.z, me.intent if me.intent.length() > 0.2 else me.facing)
			charge = -1.0
	else:
		charge = -1.0
		if pressed.call("tackle"):
			_tackle(me)
	charges[seat] = charge

## Q: [param seat] always moves to another teammate nobody plays. A
## teammate on the ball is taken; with the ball at the own feet, the open
## mate ahead; otherwise the one goal-side of the ball, nearest to it
## (jogadas_futebol.gd switch_pick), the one facing the rival attack.
func _switch_player(seat: int) -> void:
	var me := athletes[int(controllers[seat])]
	var mates: Array = []
	for a in athletes:
		if a.team != me.team or a.keeper or a == me or a.human:
			continue
		mates.append({"index": a.index, "position": a.node.position})
	if mates.is_empty():
		return
	var pick := -1
	if owner_index >= 0 and owner_index != me.index and athletes[owner_index].team == me.team and not athletes[owner_index].keeper \
			and not athletes[owner_index].human:
		pick = owner_index
	elif owner_index == me.index:
		var ahead := _open_mate(me)
		pick = ahead.index if ahead != null and not ahead.human and not ahead.keeper else -1
	if pick < 0:
		pick = PLAYS.switch_pick(mates, ball.position, -HALF_LENGTH * _side(me.team))
	if pick >= 0:
		charges[seat] = -1.0
		_give_control(seat, pick)

## The shot's spin: for chute_efeito.janela s after a person's shot, the
## keys they hold (W/A/S/D) bend it toward jogadas_futebol.gd spin_target.
func _shot_spin(dt: float) -> void:
	if _spin_left <= 0.0:
		return
	_spin_left -= dt
	if owner_index >= 0 or not controllers.has(_spin_seat) or ball_frozen > 0.0 or fire_ball != CHAOS.FIRE_NONE:
		_spin_left = 0.0
		return
	var keys: Dictionary = _held_before.get(_spin_seat, {})
	var move := Vector3(float(keys.get("x", 0.0)), 0.0, float(keys.get("z", 0.0)))
	var gain := float(PLAYS.section("chute_efeito").get("ganho", 34.0))
	ball_spin = ball_spin.move_toward(PLAYS.spin_target(move, ball_velocity), gain * dt)

## A person left a LAN match: their athlete goes back to the computer.
func drop_person(seat: int) -> void:
	controllers.erase(seat)
	charges.erase(seat)
	_held_before.erase(seat)
	_refresh_humans()


# ---------------------------------------------------------------------- AI ---
func _think(a: Athlete, dt: float) -> void:
	a.sprinting = false
	if a.keeper:
		_keeper(a, dt)
		return
	if not a.pending.is_empty():
		a.intent = Vector3.ZERO
		return
	var ball_flat := _flat(ball.position)
	var pos := a.node.position
	var goal := Vector3(HALF_LENGTH * _side(a.team), 0, 0)
	var own_goal := -goal
	a.think -= dt
	# A ball in the air within reach: a cross near the rival goal is struck
	# first time; one near the own goal is headed away.
	if owner_index < 0 and a.kick_cool <= 0.0 and a.stun <= 0.0 and ball_frozen <= 0.0 and fire_ball == CHAOS.FIRE_NONE \
			and not _cinema_blocks(a) and not _pass_blocks_passer(a) and ball_velocity.y < 2.0 and PLAYS.air_strike(pos, ball.position):
		var third := float(PLAYS.section("aereo").get("terco", 0.4)) * HALF_LENGTH * 2.0
		if last_touch_team == a.team and _flat(goal).distance_to(ball_flat) < third:
			_air_strike(a, false, -1.0, _rng.randf() < float(PLAYS.section("aereo").get("bicicleta_bot_chance", 0.35)))
			return
		if last_touch_team != a.team and _flat(own_goal).distance_to(ball_flat) < third \
				and ball_velocity.y < 0.5 and ball.position.y <= float(PLAYS.section("aereo").get("corte_altura", 2.15)):
			var reach_duel := float(PLAYS.section("aereo").get("alcance", 1.35)) * 1.4
			var contested := false
			for r in athletes:
				if r.team == last_touch_team and not r.keeper and r.stun <= 0.0 \
						and _flat(r.node.position).distance_to(ball_flat) <= reach_duel:
					contested = true
					break
			var odds := float(PLAYS.section("aereo").get("corte_disputado", 0.4)) if contested else 0.85
			if _rng.randf() < clampf(odds * a.attr.mult("alcance", "bloqueio"), 0.15, 0.92):
				_air_strike(a, true)
			else:
				a.kick_cool = 0.4
			return
	if owner_index == a.index:
		var to_goal := goal - pos
		var nearest := _nearest_opponent(a)
		var pressure: float = _flat(nearest.node.position).distance_to(_flat(pos)) if nearest != null else INF
		if a.think <= 0.0:
			a.think = 0.25
			var chain := int(pass_chain[a.team])
			# Room near the goal: now and then the superchute.
			if to_goal.length() < 17.0 and pressure > 2.5 and _rng.randf() < float(CINEMA.of("superchute").get("bot_chance", 0.08)):
				var corner := Vector3(goal.x, 0, _rng.randf_range(-0.7, 0.7) * _goal_half(1 - a.team)) - pos
				if _cinema_superchute(a, corner):
					return
			var after_finta := not cinema.is_empty() and String(cinema.kind) == "finta" and int(cinema.actor) == a.index
			if (after_finta and to_goal.length() < 17.0) or (to_goal.length() < 12.5 and _rng.randf() < 0.3 + 0.12 * mini(chain, 3)):
				_shoot(a, _rng.randf_range(0.65, 1.0) if after_finta else _rng.randf_range(0.45, 1.0), _rng.randf_range(-1.0, 1.0))
				return
			var mate := _open_mate(a)
			if mate != null:
				var ahead: float = (mate.node.position.x - pos.x) * _side(a.team)
				var lane := PLAYS.lane_gap(pos, mate.node.position, _rival_spots(a.team))
				var room := PLAYS.marked_by(mate.node.position, _rival_spots(a.team))
				# Pass more: under pressure, after carrying a while, or to a
				# mate clearly better placed; lofted over a closed lane.
				var want := (pressure < 2.4 and _rng.randf() < 0.6) or (a.solo > 1.6 and _rng.randf() < 0.55) \
					or (ahead > 3.0 and room > 3.0 and _rng.randf() < 0.4)
				if want:
					_pass(a, mate.node.position - pos, lane < 0.9 and room > 2.0 and ahead > 2.0)
					return
			if pressure < 2.4 and a.feint_cool <= 0.0 and _rng.randf() < float(PLAYS.section("fintas").get("bot_chance", 0.35)):
				var moves := ["sainha", "elastico", "chapeu", "caneta"]
				if _feint(a, moves[_rng.randi() % moves.size()], Vector3.ZERO):
					return
			if pressure < 1.7 and a.cut_cool <= 0.0 and _rng.randf() < 0.3:
				_dribble(a)
				return
		var dodge := Vector3.ZERO
		if nearest != null and pressure < 3.0:
			var away := _flat(pos) - _flat(nearest.node.position)
			dodge = Vector3(0, 0, signf(away.z) if absf(away.z) > 0.1 else 1.0)
		a.intent = (to_goal.normalized() + dodge * 0.7).normalized()
		a.sprinting = a.stamina > 0.4
		return
	var mine := owner_index >= 0 and athletes[owner_index].team == a.team
	# The other keeper has the ball in his hands: nobody presses him, the
	# team drops back to its spots and waits for the throw.
	if _rival_keeper_holds(a.team):
		a.intent = _toward(pos, a.home)
		return
	# The ball was passed to him: meet it on its path (ground) or where it
	# comes down (lofted).
	if owner_index < 0 and pass_target == a.index and last_touch_team == a.team:
		a.intent = _toward(pos, _pass_meet_point(a))
		a.sprinting = a.stamina > 0.2
		return
	# A teammate's pass still travelling to someone else (or just played by
	# him): he does not chase it, he runs into open space away from the target.
	if _pass_active() and last_touch_team == a.team \
			and ((pass_target >= 0 and pass_target != a.index) or last_kicker == a.index):
		var lane := clampf(a.home.z * 0.8, -HALF_WIDTH + 1.5, HALF_WIDTH - 1.5)
		var spot := Vector3(clampf(ball_flat.x + (3.5 + 2.0 * float(a.slot % 3)) * _side(a.team), -HALF_LENGTH + 2, HALF_LENGTH - 2), 0, lane)
		if pass_target >= 0 and pass_target < athletes.size():
			var dest := _flat(athletes[pass_target].node.position)
			if spot.distance_to(dest) < 3.0:
				spot.z = clampf(dest.z + (3.5 if a.home.z >= dest.z else -3.5), -HALF_WIDTH + 1.5, HALF_WIDTH - 1.5)
		a.intent = _toward(pos, _box_detour(a, spot))
		return
	# A teammate's cinematic finishing play (or self-feint): stay clear of the
	# ball so the striker finishes it alone.
	if owner_index < 0 and _cinema_blocks(a):
		var lane := clampf(a.home.z * 0.9, -HALF_WIDTH + 1.5, HALF_WIDTH - 1.5)
		var hold := Vector3(clampf(ball_flat.x - 2.0 * _side(a.team), -HALF_LENGTH + 2, HALF_LENGTH - 2), 0, lane)
		a.intent = _toward(pos, _box_detour(a, hold))
		return
	# A teammate's lofted ball: the nearest attacker runs to where it comes down.
	if owner_index < 0 and last_touch_team == a.team and ball.position.y > 1.2 and _closest_to(_air_landing(1.3), a.team) == a:
		a.intent = _toward(pos, _air_landing(1.3))
		a.sprinting = a.stamina > 0.25
		return
	if owner_index < 0 or not mine:
		# The closest of the team goes to the ball; the rest hold a zone. A
		# carrier alone too long (coletivo.solo_s) gets a second marker.
		var double: bool = owner_index >= 0 and athletes[owner_index].solo > float(PLAYS.section("coletivo").get("solo_s", 2.5)) \
			and _second_closest_to_ball(a.team) == a
		if _closest_to_ball(a.team) == a or double:
			var target := ball_flat + Vector3(ball_velocity.x, 0, ball_velocity.z) * 0.25
			a.intent = (target - pos).limit_length(1.0)
			a.sprinting = a.stamina > 0.3
			# Bots seldom slide in from behind (it rarely works and drops them).
			var carrier: Athlete = athletes[owner_index] if owner_index >= 0 else null
			var rear := PLAYS.tackle_factor(carrier.node.position, carrier.facing, pos) if carrier != null else 1.0
			var rate := float(PLAYS.section("posse").get("bot_carrinho", 0.9)) * (PLAYS.control_shield(carrier.held_t) if carrier != null else 1.0)
			if owner_index >= 0 and _flat(pos).distance_to(ball_flat) < 2.0 and a.tackle_cool <= 0.0 and _rng.randf() < dt * rate * rear:
				_tackle(a)
			return
		var zone := own_goal.lerp(ball_flat, 0.55) + Vector3(0, 0, a.home.z * 0.6)
		a.intent = _toward(pos, _box_detour(a, zone))
		return
	# Teammate has the ball: run into space ahead of it, each at its own
	# depth and width, drifting so the lanes keep opening.
	var carrier := athletes[owner_index]
	var depth := (3.5 + 2.5 * float(a.slot % 3)) * _side(a.team)
	if carrier.keeper:
		depth = 6.0 * _side(a.team) + (a.home.x - carrier.node.position.x) * 0.3
	var wobble := sin(_clock * 0.9 + float(a.index) * 1.7) * 2.2
	var support := Vector3(clampf(ball_flat.x + depth, -HALF_LENGTH + 2, HALF_LENGTH - 2), 0,
		clampf(a.home.z * 1.25 + wobble, -HALF_WIDTH + 1.0, HALF_WIDTH - 1.0))
	a.intent = _toward(pos, _box_detour(a, support))
	a.sprinting = a.stamina > 0.5 and _flat(pos).distance_to(support) > 4.0

## Where [param a] meets the ball passed to him: on its path (ground) or
## where it comes down (lofted).
func _pass_meet_point(a: Athlete) -> Vector3:
	var ball_flat := _flat(ball.position)
	if ball.position.y > 1.2:
		return _air_landing(0.6)
	return Geometry3D.get_closest_point_to_segment(_flat(a.node.position), ball_flat, ball_flat + _flat(ball_velocity) * 2.0)

## Whether the ball in flight is the keeper's distribution to [param a].
func _keeper_ball_for(a: Athlete) -> bool:
	return owner_index < 0 and pass_target == a.index and last_touch_team == a.team and last_kicker >= 0 \
			and last_kicker < athletes.size() and athletes[last_kicker].keeper

func _toward(from: Vector3, to: Vector3) -> Vector3:
	var gap := _flat(to) - _flat(from)
	return gap.limit_length(1.0) if gap.length() > 0.4 else Vector3.ZERO

func _keeper(a: Athlete, dt: float) -> void:
	# Burned by a super shot: stuck where he is.
	if a.stun > 0.0:
		a.intent = Vector3.ZERO
		return
	var goal_side := -_side(a.team)
	var line_x := (HALF_LENGTH - 0.8) * goal_side
	var pos := a.node.position
	var goal_half := _goal_half(a.team)
	var target := Vector3(line_x, 0, clampf(ball.position.z * 0.6, -goal_half + 0.4, goal_half - 0.4))
	var incoming: bool = signf(ball_velocity.x) == goal_side and absf(ball_velocity.x) > 4.0 and owner_index < 0
	if incoming:
		var t := (line_x - ball.position.x) / ball_velocity.x
		if t > 0.0 and t < 1.6:
			target.z = clampf(ball.position.z + ball_velocity.z * t, -goal_half, goal_half)
	# A slow loose ball in the own area is the keeper's: go and pick it up.
	var in_area := _in_area(ball.position, a.team)
	var loose_mine: bool = owner_index < 0 and in_area and _flat(ball_velocity).length() < 6.0 and _closest_any(ball.position) == a
	if loose_mine:
		target = _flat(ball.position)
	if a.anim_t <= 0.0 or not a.anim.begins_with("fut_defesa"):
		a.intent = _toward(pos, target)
	a.sprinting = incoming or loose_mine
	if owner_index == a.index:
		a.hold += dt
		a.intent = Vector3.ZERO
		if a.hold > 0.8 and a.pending.is_empty():
			_keeper_distribute(a)
		return
	a.hold = 0.0
	# Caos: a frozen ball is nobody's; a burning one meets the keeper in
	# _fire_contacts (it burns him, or the giant hands hold it).
	if ball_frozen > 0.0 or fire_ball != CHAOS.FIRE_NONE:
		return
	var hands := _hands_on(a.team)
	if loose_mine and _flat(pos).distance_to(_flat(ball.position)) < 0.9 * a.attr.mult("alcance", "bloqueio") * (CHAOS.hands_reach() if hands else 1.0):
		_keeper_catch(a)
		return
	# Save: the ball reaches the keeper's body (reach and Muralha widen it),
	# with the hands only inside the area.
	var chest := pos + Vector3.UP * 0.9
	var reach: float = 1.15 * a.attr.mult("alcance", "bloqueio") * (CHAOS.hands_reach() if hands else 1.0)
	# A ball moved around by passes finds him out of place; a solo shot does not.
	if last_touch_team != a.team:
		reach *= PLAYS.keeper_reach(_shot_chain, _shot_solo)
	# A teammate's ball (a back pass) reaching him: he always holds it, at
	# any pace, so a pass back is never an own goal.
	if owner_index < 0 and in_area and last_touch_team == a.team and last_kicker != a.index and not _cinema_blocks(a) and a.stun <= 0.0 \
			and a.kick_cool <= 0.0 and ball.position.distance_to(chest) < reach and ball.position.y < GOAL_HEIGHT + 0.2:
		_keeper_catch(a)
		return
	if owner_index < 0 and in_area and ball.position.distance_to(chest) < reach and ball.position.y < GOAL_HEIGHT + 0.2 and a.stun <= 0.0 and last_touch_team != a.team:
		var speed := ball_velocity.length()
		var epic := CINEMA.epic_save(speed, _cinema_shot, _rng.randf())
		if hands or speed < 13.0 or _rng.randf() < 0.45 * a.attr.mult("tecnica", "recepcao"):
			_keeper_catch(a)
			stats.defesas += 1
			_show_message("DEFESA!", 0.8, VISUAL.MINT)
		else:
			_keeper_parry(a)
			stats.defesas += 1
			_sound(SOUND_BOUNCE, -4.0, 0.8)
			_show_message("ESPALMOU!", 0.8, VISUAL.MINT)
		if epic:
			_cinema_start("defesa", a)

## The keeper's distribution (futebol.json reposicao, PLAYS.keeper_choice):
## only to a mate ahead of him and not on top of him, on the ground through
## a free lane or lofted to an open mate; with nobody safe he waits up to
## espera_max_s, then plays the least bad forward mate or, with no mate
## ahead, a long clearance up the field. The ball always leaves forward.
func _keeper_distribute(a: Athlete) -> void:
	var r := PLAYS.section("reposicao")
	var forward := _side(a.team)
	var options: Array = []
	for m in athletes:
		if m.team == a.team and not m.keeper and m.stun <= 0.0:
			options.append({"index": m.index, "target": _flat(m.node.position) + _flat(m.velocity) * 0.4})
	if options.is_empty():
		return
	var timed_out := a.hold >= float(r.get("espera_max_s", 3.0))
	var rivals := _rival_spots(a.team)
	var choice := PLAYS.keeper_choice(ball.position, options, rivals, timed_out, forward)
	if not choice.safe:
		return
	var apex := float(r.get("apice", 3.6))
	var error := _rng.randf_range(-1.0, 1.0) * float(r.get("erro", 0.015))
	if bool(choice.get("clear", false)):
		var spot := PLAYS.clearance_target(ball.position, rivals, forward, HALF_LENGTH)
		var long_gap := (spot - _flat(ball.position)).rotated(Vector3.UP, error)
		stats.reposicoes += 1
		throw_target = -1
		pass_target = -1
		_kick(a, PLAYS.lofted_velocity(ball.position, _flat(ball.position) + long_gap, apex, GRAVITY), false)
		return
	var mate := athletes[int(choice.index)]
	var target := _ahead_of_keeper(_flat(mate.node.position) + _flat(mate.velocity) * 0.4, forward)
	var velocity: Vector3
	if choice.lofted:
		target = _ahead_of_keeper(_flat(mate.node.position) + _flat(mate.velocity) * PLAYS.lofted_time(ball.position, apex, GRAVITY) * 0.8, forward)
		var gap := (target - _flat(ball.position)).rotated(Vector3.UP, error)
		velocity = PLAYS.lofted_velocity(ball.position, _flat(ball.position) + gap, apex, GRAVITY)
	else:
		var gap := (target - _flat(ball.position)).rotated(Vector3.UP, error)
		var pace: Array = PLAYS.section("passe").get("velocidade", [10.0, 16.5])
		velocity = gap.normalized() * clampf(gap.length() * 1.1 + 5.0, float(pace[0]) + 1.0, float(pace[1])) + Vector3.UP * 0.8
	stats.passes += 1
	stats.reposicoes += 1
	throw_target = mate.index
	pass_target = mate.index
	_hand_over(mate)
	_kick(a, velocity, false)

## [param target] of the keeper's ball pushed at least reposicao.frente_min m
## ahead of the ball (x sign [param forward]): a mate running back toward
## the own goal is met in front of the keeper, never behind him.
func _ahead_of_keeper(target: Vector3, forward: float) -> Vector3:
	var ahead_min := float(PLAYS.section("reposicao").get("frente_min", 2.5))
	if (target.x - ball.position.x) * forward < ahead_min:
		target.x = ball.position.x + forward * ahead_min
	return target

func _keeper_parry(a: Athlete) -> void:
	_clear_cinema_shot()
	_pass_t = 0.0
	ball_spin = Vector3.ZERO
	_spin_left = 0.0
	ball_velocity = Vector3(-ball_velocity.x * 0.4, 2.5, ball_velocity.z * 0.6 + _rng.randf_range(-3, 3))
	last_touch_team = a.team
	a.kick_cool = 0.4
	var right := a.facing.cross(Vector3.UP)
	var lateral := (ball.position - a.node.position).dot(right)
	var centered := absf(lateral) < 0.10
	var dive_side := signf(lateral)
	a.velocity = right * dive_side * 5.5
	var clip := "fut_defesa_r" if dive_side > 0.0 else "fut_defesa_l"
	_play(a, "fut_defesa_centro" if centered else clip, 0.82)
	a.parry_point = ball.position

## [param p] moved back inside the penalty area of [param team] (keepers
## never leave it).
func _keep_in_area(p: Vector3, team: int) -> Vector3:
	var goal_x := -HALF_LENGTH * _side(team)
	p.x = clampf(p.x, goal_x - AREA_DEPTH, goal_x + AREA_DEPTH)
	p.z = clampf(p.z, -AREA_HALF, AREA_HALF)
	return p

## [param velocity] of a ball leaving an athlete of [param team] at
## [param from], turned wide of the post when it would go into the own goal
## (a pass, a clearance or a slide toward it): no own goal from a kick. A
## ball the own keeper is in the way of is left alone (he holds it), unless
## he is [param kicker] (his own throw always leaves the goal).
func _away_from_own_goal(team: int, from: Vector3, velocity: Vector3, kicker := -1) -> Vector3:
	var goal_x := -HALF_LENGTH * _side(team)
	var flat := Vector3(velocity.x, 0, velocity.z)
	if flat.length() < 0.1 or flat.x * signf(goal_x - from.x) <= 0.01:
		return velocity
	var cross_z := from.z + flat.z * (goal_x - from.x) / flat.x
	var wide := _goal_half(team) + OWN_GOAL_MARGIN
	if absf(cross_z) >= wide:
		return velocity
	var keeper := athletes[team * team_size]
	if keeper.index != kicker and keeper.stun <= 0.0 and _in_area(keeper.node.position, team):
		var start := _flat(from)
		var end := Vector3(goal_x, 0, cross_z)
		var closest := Geometry3D.get_closest_point_to_segment(_flat(keeper.node.position), start, end)
		if closest.distance_to(_flat(keeper.node.position)) < 0.8:
			return velocity
	var side := signf(cross_z) if absf(cross_z) > 0.05 else (signf(from.z) if absf(from.z) > 0.05 else 1.0)
	var aim := Vector3(goal_x, 0, side * (wide + 0.6))
	var turned := (aim - _flat(from)).normalized() * flat.length()
	return Vector3(turned.x, velocity.y, turned.z)

## Half width of the goal [param team] defends now (Trave Maluca).
func _goal_half(team: int) -> float:
	return GOAL_HALF * float(goal_size[team])

## The team defending the goal at x sign [param side].
func _defender_of(side: float) -> int:
	return 0 if side < 0.0 else 1

## Whether [param p] is inside the penalty area [param team] defends.
func _in_area(p: Vector3, team: int) -> bool:
	var goal_x := -HALF_LENGTH * _side(team)
	return absf(p.x - goal_x) <= AREA_DEPTH and absf(p.z) <= AREA_HALF

## Whether the ball is in the hands of the keeper of the other team than
## [param team] (nobody may take it from him).
func _rival_keeper_holds(team: int) -> bool:
	return owner_index >= 0 and athletes[owner_index].keeper and athletes[owner_index].team != team

func _keeper_catch(a: Athlete) -> void:
	var height := ball.position.y - a.node.position.y
	var clip := "fut_encaixe"
	if height < 0.60:
		clip = "fut_encaixe_baixo"
	elif height > 1.25:
		clip = "fut_encaixe_alto"
	_grab(a)
	_play(a, clip, 0.5)

func _grab(a: Athlete, passed := false) -> void:
	_clear_cinema_shot()
	_pass_t = 0.0
	ball_spin = Vector3.ZERO
	_spin_left = 0.0
	_shot_chain = 0
	_shot_solo = 0.0
	pass_chain[1 - a.team] = 0
	pass_chain[a.team] = int(pass_chain[a.team]) + 1 if passed else 0
	a.solo = 0.0
	a.held_t = 0.0
	pass_target = -1
	owner_index = a.index
	last_touch_team = a.team
	ball_velocity = Vector3.ZERO
	_in_net = 0.0

func _nearest_opponent(a: Athlete) -> Athlete:
	var best: Athlete = null
	var best_d := INF
	for o in athletes:
		if o.team == a.team:
			continue
		var d := _flat(o.node.position).distance_to(_flat(a.node.position))
		if d < best_d:
			best_d = d
			best = o
	return best

func _closest_to_ball(team: int) -> Athlete:
	var best: Athlete = null
	var best_d := INF
	for o in athletes:
		if o.team != team or o.keeper or o.stun > 0.0:
			continue
		var d := _flat(o.node.position).distance_to(_flat(ball.position))
		if d < best_d:
			best_d = d
			best = o
	return best

## The outfield athlete of [param team] nearest [param point].
func _closest_to(point: Vector3, team: int) -> Athlete:
	var best: Athlete = null
	var best_d := INF
	for o in athletes:
		if o.team != team or o.keeper or o.stun > 0.0:
			continue
		var d := _flat(o.node.position).distance_to(_flat(point))
		if d < best_d:
			best_d = d
			best = o
	return best

## The second outfield athlete of [param team] nearest the ball.
func _second_closest_to_ball(team: int) -> Athlete:
	var first := _closest_to_ball(team)
	var best: Athlete = null
	var best_d := INF
	for o in athletes:
		if o.team != team or o.keeper or o.stun > 0.0 or o == first:
			continue
		var d := _flat(o.node.position).distance_to(_flat(ball.position))
		if d < best_d:
			best_d = d
			best = o
	return best

## Where the rivals of [param team] stand (flat).
func _rival_spots(team: int) -> Array:
	var spots: Array = []
	for o in athletes:
		if o.team != team:
			spots.append(_flat(o.node.position))
	return spots

func _closest_any(point: Vector3) -> Athlete:
	var best: Athlete = null
	var best_d := INF
	for o in athletes:
		var d := _flat(o.node.position).distance_to(_flat(point))
		if d < best_d:
			best_d = d
			best = o
	return best

## The teammate ahead with the most room around them.
func _open_mate(a: Athlete) -> Athlete:
	var best: Athlete = null
	var best_score := -INF
	for m in athletes:
		if m.team != a.team or m == a or m.keeper:
			continue
		var room := INF
		for o in athletes:
			if o.team != a.team:
				room = minf(room, _flat(o.node.position).distance_to(_flat(m.node.position)))
		var ahead := (m.node.position.x - a.node.position.x) * _side(a.team)
		var value := room * 0.6 + ahead * 0.25
		if value > best_score:
			best_score = value
			best = m
	return best


# ----------------------------------------------------------------- actions ---
func _flat(v: Vector3) -> Vector3:
	return Vector3(v.x, 0, v.z)

## Starts a kick (a throw for a keeper holding the ball): the clip plays and
## the ball leaves at the foot contact (or the release).
func _kick(a: Athlete, velocity: Vector3, shot: bool) -> void:
	var kind := "shot" if shot else ("throw" if a.keeper else "pass")
	var clip: String = KICK_CLIPS[kind][0]
	var seconds: float = KICK_CLIPS[kind][1]
	var contact: float = float(MOVES.CONTACT.get(clip, 0.4)) * seconds
	a.pending = {"velocity": velocity, "contact_left": seconds - contact if owner_index == a.index else seconds, "shot": shot}
	_play(a, clip, seconds)
	a.facing = _flat(velocity).normalized() if _flat(velocity).length() > 0.1 else a.facing

func _release(a: Athlete) -> void:
	var velocity: Vector3 = a.pending.velocity
	var shot: bool = a.pending.shot
	var fire := int(a.pending.get("fire", CHAOS.FIRE_NONE))
	a.pending = {}
	if owner_index != a.index:
		return
	owner_index = -1
	last_touch_team = a.team
	last_kicker = a.index
	_last_kick_pass = not shot and not a.keeper
	_pass_t = 0.0
	ball_spin = Vector3.ZERO
	# A person's shot: W/A/S/D bend it for chute_efeito.janela s (_shot_spin).
	_spin_left = float(PLAYS.section("chute_efeito").get("janela", 0.0)) if shot and _seat_of(a) >= 0 else 0.0
	_spin_seat = _seat_of(a)
	_feint_ball = false
	if shot:
		_replay_mark()
		_keep_strike(a)
	if fire != CHAOS.FIRE_NONE:
		# A burning ball flies straight at the goal: no own-goal turn.
		fire_ball = fire
		fire_kicker = a.index
		ball_velocity = velocity
		_sound(SOUND_KICK, 0.0, 0.6)
		_shake = 0.35
		return
	ball_velocity = _away_from_own_goal(a.team, ball.position, velocity, a.index)
	if _last_kick_pass and ball_velocity.y > 4.5:
		ball.position.y = maxf(ball.position.y, 0.36)
	a.kick_cool = 0.35
	_sound(SOUND_KICK, -2.0 if shot else -8.0, 0.75 if shot else 1.05)
	if shot and velocity.length() > 19.0:
		if _anime_fx != null:
			_anime_fx.shockwave(ball.position, ball_velocity, VISUAL.YELLOW, 1.8, 0.3)
			_anime_fx.sparks(ball.position, VISUAL.YELLOW, 16, 8.0)
	if shot and velocity.length() > 24.0:
		_shake = 0.25

## Pass toward [param direction]: the teammate best lined up gets it, led a
## little; [param lofted] flies it over the defense (passe.alto_apice) to
## land a step ahead of him.
func _pass(a: Athlete, direction: Vector3, lofted := false) -> void:
	stats.passes += 1
	var dir := _flat(direction).normalized()
	# The aim decides (being in line counts far more than being near); with
	# nobody in line it still goes to the best placed teammate.
	var mates: Array = []
	for m in athletes:
		if m.team == a.team and m != a:
			mates.append({"index": m.index, "position": m.node.position})
	var pick := PLAYS.pass_pick(a.node.position, dir, mates)
	var best: Athlete = athletes[pick] if pick >= 0 else null
	var velocity: Vector3
	var p := PLAYS.section("passe")
	if best != null and lofted:
		var apex := float(p.get("alto_apice", 3.4))
		var flight := PLAYS.lofted_time(ball.position, apex, GRAVITY)
		var to_mate := _flat(best.node.position) - _flat(ball.position)
		var lead := _flat(best.velocity) * minf(flight * 0.35, 0.4)
		if to_mate.length() > 0.1 and lead.dot(to_mate.normalized()) < 0.0:
			lead = Vector3.ZERO
		var target := _flat(best.node.position) + lead.limit_length(2.0) + Vector3(_side(a.team) * 0.4, 0, 0)
		var gap := (target - _flat(ball.position)).rotated(Vector3.UP, _rng.randf_range(-1.0, 1.0) * float(p.get("alto_erro", 0.07)) * a.attr.spread())
		velocity = PLAYS.lofted_velocity(ball.position, _flat(ball.position) + gap, apex, GRAVITY)
		pass_target = best.index
		_hand_over(best, _seat_of(a))
	elif best != null:
		var to_mate := _flat(best.node.position) - _flat(ball.position)
		var lead := _flat(best.velocity) * 0.28
		if to_mate.length() > 0.1 and lead.dot(to_mate.normalized()) < 0.0:
			lead = Vector3.ZERO
		var target := _flat(best.node.position) + lead.limit_length(1.8)
		var gap := target - _flat(ball.position)
		# Technique keeps the pass on line; força zips it faster.
		gap = gap.rotated(Vector3.UP, _rng.randf_range(-1.0, 1.0) * float(p.get("erro", 0.05)) * a.attr.spread())
		var pace: Array = p.get("velocidade", [11.0, 22.0])
		var speed: float = clampf(gap.length() * 1.6 + 6.0, float(pace[0]), float(pace[1])) * float(a.attr.mult("forca"))
		velocity = gap.normalized() * speed + Vector3.UP * 0.9
		pass_target = best.index
		_hand_over(best, _seat_of(a))
	elif lofted:
		pass_target = -1
		velocity = PLAYS.lofted_velocity(ball.position, _flat(ball.position) + dir * 14.0, float(p.get("alto_apice", 3.4)), GRAVITY)
	else:
		velocity = dir * 12.0 * a.attr.mult("forca") + Vector3.UP * 0.9
	if lofted:
		stats.passes_altos += 1
		_show_message("PASSE ALTO!", 0.5, VISUAL.CYAN, false)
	_kick(a, velocity, false)

## Shot at the goal: [param power] 0..1 sets the pace and lift, [param aim]
## -1..1 picks the side of the goal (screen up/down). Força (Canhão from
## outside the area) adds pace, técnica keeps the aim.
## [param direction] (a person's aim: keys, else facing) sends it that way,
## goal or not; only the técnica spread (a few degrees) moves it.
func _shoot(a: Athlete, power: float, aim: float, direction := Vector3.ZERO) -> void:
	if chaos and a.fire_armed > 0.0:
		_fire_shot(a, CHAOS.FIRE_SHOT, aim)
		return
	stats.chutes += 1
	if chaos:
		_merit(a, "chute")
	var goal_x := HALF_LENGTH * _side(a.team)
	var long_shot: bool = absf(goal_x - a.node.position.x) > 10.0
	# Team play pays (passes in a row narrow the aim); a long solo run widens it.
	var spread: float = 0.22 * a.attr.spread() * PLAYS.shot_spread(int(pass_chain[a.team]), a.solo)
	_shot_chain = int(pass_chain[a.team])
	_shot_solo = a.solo
	last_shot_kind = "chute"
	var target := Vector3(goal_x, 0, clampf(aim + _rng.randf_range(-spread, spread), -1.15, 1.15) * _goal_half(1 - a.team) * 0.8)
	var gap := _flat(target) - _flat(ball.position)
	if _flat(direction).length() > 0.1:
		var along := _flat(direction).normalized().rotated(Vector3.UP, _rng.randf_range(-spread, spread) * float(PLAYS.section("chute_mira").get("desvio", 0.16)))
		gap = along * gap.length()
	var forca_scale := ATTR.power_scale(a.attr.mult("forca", "saque" if long_shot else ""), 1.25)
	var speed: float = lerpf(14.0, 27.0, power) * forca_scale * PLAYS.shot_pace(int(pass_chain[a.team]))
	var lift := lerpf(2.0, 5.2, power) * clampf(gap.length() / 14.0, 0.5, 1.2)
	_kick(a, gap.normalized() * speed + Vector3.UP * lift, true)
	if power > 0.6:
		if a.human:
			Haptics.pulse(Haptics.Kind.HEAVY if power > 0.88 else Haptics.Kind.MEDIUM, -1, clampf(power, 0.5, 1.0))
		if power > 0.88:
			_shake = maxf(_shake, 0.18)
			if lan == null:
				_hitstop = maxf(_hitstop, 0.04)
	if power > 0.9:
		_show_message("CHUTAÇO!", 0.7, VISUAL.CORAL)

func _tackle(a: Athlete) -> void:
	if a.tackle_cool > 0.0 or a.stun > 0.0 or a.stamina < 0.12 or not a.pending.is_empty():
		return
	var dir := a.intent if a.intent.length() > 0.2 else a.facing
	a.facing = _flat(dir).normalized()
	a.velocity = a.facing * 10.0 * a.attr.mult("velocidade")
	a.tackle_t = tackle_time
	a.tackle_cool = 1.1
	a.stamina -= 0.12 * a.attr.stamina_cost()
	_play(a, "fut_carrinho", tackle_time + 0.26)


## Drible (Shift with the ball): a quick cut toward the keys (or across the
## run), the ball with it; tackles miss during it and a defender close in
## front may be wrong-footed (técnica against técnica). futebol.json drible.
func _dribble(a: Athlete) -> void:
	var d := PLAYS.section("drible")
	if a.cut_cool > 0.0 or a.stun > 0.0 or a.stamina < float(d.get("estamina", 0.07)) or owner_index != a.index or not a.pending.is_empty():
		return
	var dir := _flat(a.intent).normalized() if a.intent.length() > 0.2 else Vector3.ZERO
	if dir == Vector3.ZERO or absf(dir.dot(a.facing)) > 0.92:
		# No keys (or straight on): cut across, away from the nearest rival.
		var across := a.facing.cross(Vector3.UP).normalized()
		var rival := _nearest_opponent(a)
		var away := 1.0
		if rival != null:
			away = -signf((rival.node.position - a.node.position).dot(across))
		dir = (across * (away if away != 0.0 else 1.0) + a.facing * 0.45).normalized()
	a.velocity = dir * float(d.get("impulso", 7.5)) * a.attr.mult("velocidade")
	a.facing = dir
	a.cut_t = float(d.get("duracao_s", 0.26))
	a.combo_t = float(PLAYS.section("fintas").get("janela_s", 0.4))
	a.combo_dir = dir
	stats.dribles += 1
	a.cut_cool = float(d.get("recarga_s", 0.9))
	a.stamina -= float(d.get("estamina", 0.07)) * a.attr.stamina_cost()
	var local := a.node.to_local(a.node.global_position + dir)
	_play(a, "fut_finta_r" if local.x < 0.0 else "fut_finta_l", 0.34)
	if _anime_fx != null:
		_anime_fx.sparks(a.node.position + Vector3.UP * 0.15, VISUAL.LAVENDER, 12, 5.5)
	var rival := _nearest_opponent(a)
	if rival != null and not rival.keeper and rival.stun <= 0.0:
		var to := _flat(rival.node.position - a.node.position)
		if to.length() < float(d.get("desequilibra", 1.7)) and to.normalized().dot(a.facing) > -0.2:
			var odds := clampf(0.4 + (a.attr.mult("tecnica") - rival.attr.mult("tecnica", "recepcao")) * 0.8, 0.15, 0.8)
			if _rng.randf() < odds:
				rival.stun = float(d.get("desequilibrio_s", 0.45))
				rival.velocity *= 0.3
				if a.human or rival.human:
					_show_message("DRIBLOU!", 0.6, VISUAL.LAVENDER)
				if _rng.randf() < float(CINEMA.of("finta").get("chance", 0.5)):
					_cinema_start("finta", a)

## Names of the dribble combos on screen and in their cinematic.
const FEINT_NAMES := {"sainha": "SAINHA!", "elastico": "ELÁSTICO!", "chapeu": "CHAPÉU!", "caneta": "CANETA!"}
const FEINT_TITLES := {"sainha": "SAINHA DO TUFÃO", "elastico": "ELÁSTICO SERPENTE", "chapeu": "CHAPÉU NAS NUVENS", "caneta": "CANETA FANTASMA"}

## A dribble combo [param move] (futebol.json fintas) by [param a], the keys
## [param keys] (a bot: none): sainha spins round the marker, elástico
## snaps back against the cut, chapéu lifts the ball over him, caneta rolls
## it through his legs; a marker close in front may be wrong-footed.
## Tackles miss while it lasts. Returns whether it was played.
func _feint(a: Athlete, move: String, keys: Vector3) -> bool:
	var f := PLAYS.section("fintas")
	var m: Dictionary = f.get(move, {})
	if m.is_empty() or owner_index != a.index or a.keeper or a.stun > 0.0 or not a.pending.is_empty() or a.feint_cool > 0.0 \
			or a.stamina < float(m.get("estamina", 0.08)):
		return false
	var rival := _nearest_opponent(a)
	var to_rival := _flat(rival.node.position - a.node.position) if rival != null else Vector3.ZERO
	var marked := rival != null and not rival.keeper and to_rival.length() < float(f.get("alcance", 2.6)) \
		and to_rival.normalized().dot(a.facing) > -0.2
	# The way past him: toward him (round his side) or on along the run.
	var ahead := to_rival.normalized() if marked else a.facing
	var across := ahead.cross(Vector3.UP).normalized()
	var side := -signf(to_rival.dot(a.facing.cross(Vector3.UP))) if marked else 1.0
	if _flat(keys).length() > 0.3:
		side = signf(_flat(keys).dot(across)) if absf(_flat(keys).dot(across)) > 0.1 else side
	if side == 0.0:
		side = 1.0
	var dur := float(m.get("duracao_s", 0.4))
	var push: float = float(m.get("impulso", 7.0)) * a.attr.mult("velocidade")
	a.feint_cool = float(f.get("recarga_s", 1.0))
	a.combo_t = 0.0
	a.cut_t = dur
	a.stamina -= float(m.get("estamina", 0.08)) * a.attr.stamina_cost()
	stats.fintas += 1
	var dir: Vector3
	match move:
		"sainha":
			dir = (ahead * 0.8 + across * side * 0.6).normalized()
			_play(a, "fut_sainha_r" if side > 0.0 else "fut_sainha_l", dur)
		"elastico":
			var back := _flat(keys).normalized() if _flat(keys).length() > 0.3 else -_flat(a.combo_dir)
			if back.length() < 0.1:
				back = across * side
			dir = (back.normalized() + ahead * 0.35).normalized()
			_play(a, "fut_finta_r" if a.node.to_local(a.node.global_position + dir).x < 0.0 else "fut_finta_l", dur)
		"chapeu", "caneta":
			# The ball leaves him: over the marker's head or between his feet.
			var reach := ahead * (float(m.get("distancia", 4.0)) if move == "chapeu" else 3.2)
			if move == "chapeu":
				ball_velocity = PLAYS.lofted_velocity(ball.position, _flat(ball.position) + reach, float(m.get("apice", 2.2)), GRAVITY)
			else:
				ball_velocity = ahead * float(m.get("bola", 7.0)) + Vector3.UP * 0.3
			owner_index = -1
			last_touch_team = a.team
			last_kicker = a.index
			_last_kick_pass = false
			_feint_ball = true
			ball_spin = Vector3.ZERO
			a.kick_cool = 0.3
			# He runs round the marker's side to meet it.
			dir = (ahead * 0.75 + across * side * (0.65 if marked else 0.0)).normalized()
			_play(a, "fut_passe", 0.3)
			_sound(SOUND_KICK, -12.0, 1.3)
	a.velocity = dir * push
	a.facing = dir if move != "sainha" else a.facing
	if a.human or (rival != null and rival.human):
		_show_message(String(FEINT_NAMES.get(move, "DRIBLE!")), 0.6, VISUAL.LAVENDER)
	if marked and rival.stun <= 0.0 and _rng.randf() < PLAYS.feint_odds(move, a.attr.mult("tecnica"), rival.attr.mult("tecnica", "recepcao")):
		rival.stun = float(m.get("desequilibrio_s", 0.6))
		rival.velocity *= 0.3
		# Beaten: he cannot touch the ball for a moment either.
		rival.kick_cool = maxf(rival.kick_cool, rival.stun)
		stats.fintas_certas += 1
		if _rng.randf() < float(CINEMA.of("finta").get("chance", 0.3)):
			_cinema_start("finta", a, {"title": String(FEINT_TITLES.get(move, "FINTA FANTASMA"))})
	return true

## A first-time strike of a ball in the air (jogadas_futebol.gd air_strike):
## a volley low, a header high, at the goal (aim from the keys for a person);
## [param clear] heads it away from the own goal instead.
## A shot of [param a] just struck stays his: teammates close by
## (aereo.repique_raio) leave it alone for aereo.repique_s, so nobody
## heads or traps it off his foot (rivals and keepers still can).
func _keep_strike(a: Athlete) -> void:
	var air := PLAYS.section("aereo")
	for m in athletes:
		if m.team == a.team and m != a and not m.keeper \
				and _flat(m.node.position).distance_to(_flat(ball.position)) < float(air.get("repique_raio", 3.0)):
			m.kick_cool = maxf(m.kick_cool, float(air.get("repique_s", 0.6)))

## The bicycle kick (jogadas_futebol.gd bicycle): his back to the goal or
## [param forced] (Shift held), a ball high enough: he flips over it.
func _air_strike(a: Athlete, clear: bool, charge := -1.0, forced := false) -> void:
	var air := PLAYS.section("aereo")
	var kind := PLAYS.air_kind(ball.position.y)
	var to_goal := Vector3(HALF_LENGTH * _side(a.team), 0, 0) - _flat(a.node.position)
	var bike := not clear and PLAYS.bicycle(ball.position.y, a.facing, to_goal, forced)
	if bike:
		kind = "bicicleta"
	var passed := _last_kick_pass and last_kicker >= 0 and last_kicker != a.index and athletes[last_kicker].team == a.team
	var velocity: Vector3
	if clear:
		var away := Vector3(_side(a.team), 0, signf(ball.position.z) * 0.6 if absf(ball.position.z) > 0.5 else 0.0).normalized()
		velocity = PLAYS.lofted_velocity(ball.position, _flat(ball.position) + away * 13.0, 3.6, GRAVITY)
	else:
		if passed:
			assist_from = last_kicker
			pass_chain[a.team] = int(pass_chain[a.team]) + 1
		var aim: float = a.intent.z if a.human else _rng.randf_range(-0.9, 0.9)
		var spread: float = 0.25 * a.attr.spread() * PLAYS.shot_spread(int(pass_chain[a.team]), 0.0)
		var goal_x := HALF_LENGTH * _side(a.team)
		var half := _goal_half(1 - a.team)
		var target := Vector3(goal_x, 0, clampf(aim + _rng.randf_range(-spread, spread), -1.1, 1.1) * half * 0.8)
		var flat := (_flat(target) - _flat(ball.position)).normalized()
		var pace: float = float(air.get(kind if kind in ["cabeceio", "bicicleta"] else "voleio", 20.0)) * a.attr.mult("forca")
		if charge >= 0.0:
			pace *= PLAYS.air_power(charge)
		# A header is driven down; a volley rises a little.
		velocity = flat * pace + Vector3.UP * (-1.5 if kind == "cabeceio" else (0.4 if bike else 1.2))
		_shot_chain = int(pass_chain[a.team])
		_shot_solo = 0.0
		stats.chutes += 1
		stats.aereos += 1
		last_shot_kind = kind
		if chaos:
			_merit(a, "chute")
		if bike:
			stats.bicicletas += 1
		_replay_mark()
		_keep_strike(a)
		_show_message({"cabeceio": "CABECEIO!", "bicicleta": "BICICLETA!"}.get(kind, "DE VOLEIO!"), 0.6, VISUAL.YELLOW, a.human)
	_feint_ball = false
	if clear:
		_clear_cinema_shot()
	_pass_t = 0.0
	ball_spin = Vector3.ZERO
	ball_velocity = _away_from_own_goal(a.team, ball.position, velocity, a.index)
	owner_index = -1
	last_touch_team = a.team
	last_kicker = a.index
	_last_kick_pass = false
	a.kick_cool = 0.3
	_spin_seat = _seat_of(a)
	_spin_left = float(PLAYS.section("chute_efeito").get("janela", 0.0)) if not clear and _spin_seat >= 0 else 0.0
	# A bicycle always puts his back to the goal he shoots at; other air strikes face it.
	var strike_dir := _flat(ball_velocity).normalized()
	if strike_dir.length() > 0.1:
		a.facing = -strike_dir if bike else strike_dir
		a.node.rotation.y = atan2(a.facing.x, a.facing.z)
	# Pick kicking leg from which lateral side the ball is on (+1 right, -1 left).
	var right_axis := _flat(a.facing).normalized().cross(Vector3.UP).normalized()
	var lateral := (_flat(ball.position) - _flat(a.node.position)).dot(right_axis)
	a.kick_side = -1.0 if lateral < -0.05 else 1.0
	if bike:
		a.stun = maxf(a.stun, float(air.get("bicicleta_queda_s", 0.45)))
		a.velocity = Vector3.ZERO
		_play(a, "fut_bicicleta", 0.85)
	elif kind == "cabeceio":
		_play(a, "fut_cabeceio", 0.5)
	else:
		_play(a, "fut_voleio", 0.55)
	_sound(SOUND_KICK, -3.0, 0.85 if kind == "voleio" else 1.15)
	# Charged on the way (a person) or a bot's from a pass: the time stops,
	# he leaps into it, and it flies harder (cinema.voleio).
	# A bicycle always is (when the cinematics allow one).
	if bike:
		if _cinema_start("bicicleta", a, {"ball_at": ball.position,
				"velocity": ball_velocity * float(CINEMA.of("bicicleta").get("ritmo", 1.1))}):
			ball_velocity = Vector3.ZERO
			_play(a, "fut_bicicleta", float(cinema.freeze) + 0.55)
	elif not clear:
		var cinematic := CINEMA.volley_cinematic(charge) if a.human else (passed and CINEMA.volley_cinematic(-1.0, _rng.randf()))
		if cinematic and _cinema_start("voleio", a, {"header": kind == "cabeceio", "ball_at": ball.position,
				"velocity": ball_velocity * float(CINEMA.of("voleio").get("ritmo", 1.15))}):
			ball_velocity = Vector3.ZERO
			_play(a, "fut_cabeceio" if kind == "cabeceio" else "fut_voleio",
				float(cinema.freeze) + (0.4 if kind == "cabeceio" else 0.45))

# ---------------------------------------------------------------- cinema ---
## Starts the cinematic [param kind] on [param a] (cinema_futebol.gd), with
## [param extra] merged into its state. Only the host (or a local match)
## starts them; one at a time, every cinema.recarga_s, except a save or a
## block cutting into a cinematic shot's flight. Returns whether it started.
func _cinema_start(kind: String, a: Athlete, extra := {}) -> bool:
	if lan != null and not lan.is_host():
		return false
	var cuts_in := kind in ["defesa", "bloqueio"] and not cinema.is_empty() and bool(cinema.released) \
		and String(cinema.kind) in ["superchute", "voleio", "bicicleta"]
	if not cuts_in and (not cinema.is_empty() or not CINEMA.allowed(_cinema_cool)):
		return false
	if cuts_in:
		_cinema_end()
	cinema = CINEMA.plan(kind, bool(extra.get("header", false)))
	cinema.merge(extra, true)
	cinema.actor = a.index
	cinema.t = 0.0
	cinema.released = float(cinema.freeze) <= 0.0
	stats.cinematicos += 1
	var kinds: Dictionary = stats.get("cinematicos_tipo", {})
	kinds[kind] = int(kinds.get(kind, 0)) + 1
	stats.cinematicos_tipo = kinds
	_message_left = 0.0
	_message.visible = false
	_cam_cut = true
	if _cinema_overlay != null:
		(_cinema_overlay as CINEMA.Overlay).open(String(cinema.title), "VOCÊ" if a.own else a.name.to_upper(), cinema.color)
	if _anime_fx != null:
		if kind in ["defesa", "bloqueio", "carrinho"]:
			_anime_fx.hissatsu_impact(ball.position, -ball_velocity, cinema.color, 32)
		elif kind == "finta":
			_anime_fx.shockwave(a.node.position + Vector3.UP * 0.15, Vector3.UP, cinema.color, 2.2, 0.36)
			_anime_fx.sparks(a.node.position + Vector3.UP * 0.5, cinema.color, 20, 7.5)
		else:
			_anime_fx.shockwave(a.node.position + Vector3.UP * 0.15, Vector3.UP, cinema.color, 2.4, 0.42)
	_shake = maxf(_shake, 0.18)
	return true

## The superchute of [param a] aimed along [param aim]: the world stops
## while he juggles and strikes (_cinema_freeze_frame, _cinema_release).
func _cinema_superchute(a: Athlete, aim: Vector3) -> bool:
	if owner_index != a.index or not a.pending.is_empty() or _flat(aim).length() < 0.01:
		return false
	if not _cinema_start("superchute", a, {"aim": _flat(aim).normalized()}):
		return false
	a.facing = _flat(aim).normalized()
	a.node.rotation.y = atan2(a.facing.x, a.facing.z)
	a.velocity = Vector3.ZERO
	a.anim_t = 0.0
	return true

## Real [param dt] → the simulation's step while a cinematic runs: -1 in
## the wind-up (the world stands still), slowed after, dt otherwise.
func _cinema_time(dt: float) -> float:
	_cinema_cool = maxf(0.0, _cinema_cool - dt)
	if cinema.is_empty():
		return dt
	cinema.t = float(cinema.t) + dt
	if float(cinema.t) < float(cinema.freeze):
		return -1.0
	if not bool(cinema.released):
		_cinema_release()
	if float(cinema.t) >= float(cinema.freeze) + float(cinema.slow):
		_cinema_end()
		return dt
	return dt * float(cinema.scale)

## One frame of the wind-up: only the actor moves (keepy-uppies, the leap),
## everyone else frozen in place.
func _cinema_freeze_frame(dt: float) -> void:
	var a := athletes[int(cinema.actor)]
	var t := float(cinema.t)
	a.anim_t = maxf(0.0, a.anim_t - dt)
	a.node.rotation.y = atan2(a.facing.x, a.facing.z)
	match String(cinema.kind):
		"superchute":
			var juggle := float(CINEMA.of("superchute").get("embaixadinhas_s", 1.2))
			if t >= juggle:
				if not bool(cinema.get("struck", false)):
					cinema.struck = true
					_play(a, "fut_superchute", float(cinema.freeze) - juggle + 0.32)
				# Last touch pops it up; it drops onto the striking foot.
				var u := clampf((t - juggle) / maxf(float(cinema.freeze) - juggle, 0.01), 0.0, 1.0)
				ball.position = a.node.position + a.facing * 0.55 + Vector3.UP * lerpf(1.15, 0.45, u * u)
		"voleio", "bicicleta":
			# The full leap and acrobatic body pose run in _pose_volley /
			# _pose_header / _pose_bicycle while the ball waits at the contact.
			ball.position = cinema.ball_at
	var held: Array = []
	for o in athletes:
		held.append(o.velocity)
		o.velocity = Vector3.ZERO
	_animate_all(dt)
	for i in athletes.size():
		athletes[i].velocity = held[i]
	a.velocity = Vector3.ZERO
	ball_shadow.position = Vector3(ball.position.x, 0.012, ball.position.z)
	_replay_record(dt)
	_chaos_visuals()
	_update_camera(dt)
	_step_anime_fx(dt)
	_update_hud()

## The wind-up is over: the strike leaves (superchute, voleio).
func _cinema_release() -> void:
	cinema.released = true
	var a := athletes[int(cinema.actor)]
	a.node.position.y = 0.0
	match String(cinema.kind):
		"superchute":
			var c := CINEMA.of("superchute")
			var spread: float = 0.08 * a.attr.spread()
			var dir: Vector3 = (cinema.aim as Vector3).rotated(Vector3.UP, _rng.randf_range(-spread, spread))
			var speed: float = 27.0 * ATTR.power_scale(a.attr.mult("forca", "saque"), 1.25) * float(c.get("ritmo", 1.3))
			ball.position = a.node.position + a.facing * 0.55 + Vector3.UP * 0.45
			owner_index = a.index
			a.pending = {"velocity": dir * speed + Vector3.UP * 2.6, "contact_left": 0.0, "shot": true}
			_release(a)
			stats.chutes += 1
			_shot_chain = int(pass_chain[a.team])
			_shot_solo = 0.0
			last_shot_kind = "superchute"
			_cinema_shot = true
			_cinema_shot_actor = a.index
			_cinema_shot_t = 0.0
			_anime_trail_tint = cinema.get("color", Color("#ff7a3c"))
			_shake = 0.45
			if lan == null:
				_hitstop = maxf(_hitstop, 0.045)
			if _anime_fx != null:
				_anime_fx.hissatsu_impact(ball.position, ball_velocity, _anime_trail_tint, 44)
			if chaos:
				_merit(a, "chute")
		"voleio", "bicicleta":
			ball.position = cinema.ball_at
			ball_velocity = cinema.velocity
			owner_index = -1
			last_touch_team = a.team
			last_kicker = a.index
			_last_kick_pass = false
			_keep_strike(a)
			_cinema_shot = true
			_cinema_shot_actor = a.index
			_cinema_shot_t = 0.0
			_anime_trail_tint = cinema.get("color", Color("#ffd84a"))
			_shake = 0.35
			if lan == null:
				_hitstop = maxf(_hitstop, 0.04)
			if _anime_fx != null:
				_anime_fx.hissatsu_impact(ball.position, ball_velocity, _anime_trail_tint, 38)

func _clear_cinema_shot() -> void:
	_cinema_shot = false
	_cinema_shot_actor = -1
	_cinema_shot_t = 0.0
	_anime_trail_tint = Color(0, 0, 0, 0)

## Updates the Super Onze anime effects: elemental ball trail, charging /
## hissatsu energy aura, and active shockwaves.
func _step_anime_fx(dt: float) -> void:
	if _anime_fx == null or ball == null:
		return
	var speed := (ball.position - _last_ball_pos).length() / maxf(dt, 0.001) if _replay_on else ball_velocity.length()
	_last_ball_pos = ball.position
	var tint := Color(0, 0, 0, 0)
	var boost := false
	if _cinema_shot and _anime_trail_tint.a > 0.01:
		tint = _anime_trail_tint
		boost = true
	elif fire_ball != CHAOS.FIRE_NONE:
		tint = Color("#ff5a14")
		boost = true
	_anime_fx.step(ball.position, speed, dt, camera, tint, boost)
	if not cinema.is_empty() and int(cinema.get("actor", -1)) >= 0 and int(cinema.actor) < athletes.size():
		var actor := athletes[int(cinema.actor)]
		_anime_fx.set_aura(actor.node.position, cinema.get("color", VISUAL.YELLOW), 1.0, dt)
		return
	if not _replay_on and state == "play" and controllers.has(local_seat):
		var me := athletes[int(controllers[local_seat])]
		var charge := float(charges.get(local_seat, -1.0))
		if charge > 0.25:
			var t := clampf((charge - 0.25) / 0.75, 0.0, 1.0)
			_anime_fx.set_aura(me.node.position, VISUAL.YELLOW.lerp(Color("#ff6a1a"), t), lerpf(0.28, 0.95, t), dt)
			return
		if me.attr.on_fire():
			_anime_fx.set_aura(me.node.position, Color("#ff8a2b"), 0.38, dt)
			return
	_anime_fx.set_aura(Vector3.ZERO, Color.WHITE, 0.0, dt)

## Whether a teammate pass is still travelling (in the air or rolling).
func _pass_active() -> bool:
	if owner_index >= 0 or not _last_kick_pass or last_kicker < 0 or last_kicker >= athletes.size():
		return false
	if _pass_t >= 2.4:
		return false
	return ball.position.y > BALL_R + 0.05 or _flat(ball_velocity).length() >= 0.8

## Whether [param a] is the passer of the active pass and must leave it alone
## so the ball goes to the intended teammate instead of coming back to him.
func _pass_blocks_passer(a: Athlete) -> bool:
	return _pass_active() and a.index == last_kicker and a.team == last_touch_team

## Whether [param a] must leave the loose ball alone because another teammate
## owns the active cinematic finishing play or self-feint (chapéu, caneta).
func _cinema_blocks(a: Athlete) -> bool:
	var actor := _cinema_shot_actor if _cinema_shot_actor >= 0 else last_kicker
	if _cinema_shot and actor >= 0 and actor < athletes.size():
		var striker := athletes[actor]
		if a.index != striker.index and a.team == striker.team:
			return true
	if _feint_ball and last_kicker >= 0 and last_kicker < athletes.size():
		var feinter := athletes[last_kicker]
		if a.index != feinter.index and a.team == feinter.team:
			return true
	return false

func _cinema_end() -> void:
	if cinema.has("actor") and int(cinema.actor) < athletes.size():
		athletes[int(cinema.actor)].node.position.y = 0.0
	cinema = {}
	_cinema_cool = float(CINEMA.section().get("recarga_s", 9.0))
	_cam_cut = true

## Whether [param a] is juggling in a superchute's wind-up.
func _juggling(a: Athlete) -> bool:
	return not cinema.is_empty() and String(cinema.kind) == "superchute" and int(cinema.actor) == a.index \
		and float(cinema.t) < float(CINEMA.of("superchute").get("embaixadinhas_s", 1.2))

## The cinematic camera: close on the actor, then after the ball of a
## cinematic strike. Returns false when no cinematic runs.
func _cinema_camera(dt: float) -> bool:
	if cinema.is_empty() or int(cinema.get("actor", -1)) < 0 or int(cinema.actor) >= athletes.size():
		return false
	var a := athletes[int(cinema.actor)]
	var view: Dictionary
	if bool(cinema.released) and String(cinema.kind) in ["superchute", "voleio", "bicicleta"]:
		var back := _flat(ball_velocity).normalized() if _flat(ball_velocity).length() > 1.0 else a.facing
		# Chasing the ball, high and wide of the striker so he never hides it.
		view = {"from": ball.position - back * 4.5 + back.cross(Vector3.UP) * 3.0 + Vector3.UP * 2.2, "at": ball.position}
	else:
		var view_kind := "cabeceio" if String(cinema.kind) == "voleio" and bool(cinema.get("header", false)) else String(cinema.kind)
		view = CINEMA.close_up(_flat(a.node.position), a.facing, float(cinema.t), view_kind, a.kick_side)
		# In the air: frame the ball too (a header at head height).
		if String(cinema.kind) in ["voleio", "bicicleta"]:
			var lift := maxf(0.0, lerpf(1.0, ball.position.y, 0.65) - 1.0)
			view.at = (view.at as Vector3) + Vector3.UP * lift
			view.from = (view.from as Vector3) + Vector3.UP * lift
	var weight := 1.0 - exp(-dt * 7.0)
	if _cam_cut:
		_cam_cut = false
		camera.position = view.from
		_cam_look = view.at
		camera.fov = float(CINEMA.section().get("fov", 34.0))
	camera.position = camera.position.lerp(view.from, weight)
	_cam_look = _cam_look.lerp(view.at, weight) if _cam_look != Vector3.ZERO else view.at
	if camera.position.distance_to(_cam_look) > 0.1:
		camera.look_at(_cam_look)
	camera.fov = lerpf(camera.fov, float(CINEMA.section().get("fov", 34.0)), weight)
	camera.h_offset = 0.0
	camera.v_offset = 0.0
	return true

## The cinematic for a LAN snapshot ({} when none).
func cinema_pack() -> Dictionary:
	if cinema.is_empty():
		return {}
	return {"k": cinema.kind, "a": cinema.actor, "t": cinema.t, "f": cinema.freeze, "s": cinema.slow,
		"ti": cinema.title, "c": (cinema.color as Color).to_html(), "r": cinema.released, "h": cinema.get("header", false)}

## A guest takes the host's cinematic ([method cinema_pack]).
func cinema_apply(data: Dictionary) -> void:
	if data.is_empty():
		cinema = {}
		return
	var fresh := cinema.is_empty() or String(cinema.kind) != String(data.get("k", "")) or int(cinema.actor) != int(data.get("a", -1))
	cinema = {"kind": String(data.get("k", "")), "actor": int(data.get("a", -1)), "t": float(data.get("t", 0.0)),
		"freeze": float(data.get("f", 0.0)), "slow": float(data.get("s", 0.0)), "title": String(data.get("ti", "")),
		"color": Color(String(data.get("c", "ffffff"))), "released": bool(data.get("r", true)), "header": bool(data.get("h", false))}
	if fresh and _cinema_overlay != null and int(cinema.actor) >= 0 and int(cinema.actor) < athletes.size():
		var a := athletes[int(cinema.actor)]
		(_cinema_overlay as CINEMA.Overlay).open(String(cinema.title), "VOCÊ" if a.own else a.name.to_upper(), cinema.color)

# ---------------------------------------------------------------- replays ---
## After a goal (and its replay): the match ends or the other team kicks off.
func _after_goal() -> void:
	if RULES.verdict(settings, score, match_seconds, golden_goal) == "finish":
		_finish()
	else:
		_reset_kickoff(kickoff_team)

## Starts the replay of the goal just scored (replay_futebol.gd); a LAN
## guest starts its own when the host's state says so.
func _replay_begin() -> void:
	if not cinema.is_empty():
		_cinema_end()
	if lan == null or lan.is_host():
		state = "replay"
		state_time = 0.0
		stats.replays += 1
	_replay_on = true
	_replay_t = 0.0
	if _anime_fx != null:
		_anime_fx.clear_trail()
	_replay_from = REPLAY.start_time(_recorder.first(), _recorder.last(), _recorder.mark)
	_replay_style = (int(score[0]) + int(score[1])) % 2
	_cam_cut = true
	_message_left = 0.0
	_message.visible = false
	for seat in controllers:
		_held_before[seat] = {"pass": true, "shoot": true}
	if _replay_overlay != null:
		var hint := KEYS.fill("futebol", "{passar} ou {chutar}: pular")
		(_replay_overlay as REPLAY.Overlay).open(_replay_title, hint)

## The replay is over: the camera cuts back, the recording starts afresh.
func _replay_end() -> void:
	_replay_on = false
	_replay_title = ""
	_cam_cut = true
	_recorder.clear()
	if _anime_fx != null:
		_anime_fx.clear_trail()

## Whether a person pressed pass or shoot to skip the replay (host or a
## local match: every seat; a guest's buttons reach the host).
func _replay_skip() -> bool:
	var inputs := {}
	for seat in controllers.keys():
		if int(seat) == local_seat:
			inputs[seat] = {} if pause_menu != null and pause_menu.is_open() else capture_input()
		elif lan != null:
			inputs[seat] = lan.input_for(int(seat))
	return _replay_skip_from(inputs)

## [method _replay_skip] on [param inputs] (seat → buttons held): a fresh
## press of pass or shoot, after the first instants of the replay.
func _replay_skip_from(inputs: Dictionary) -> bool:
	if _replay_t < 0.4:
		return false
	var skip := false
	for seat in inputs:
		var input: Dictionary = inputs[seat]
		var before: Dictionary = _held_before.get(seat, {})
		_held_before[seat] = input
		for button in ["pass", "shoot"]:
			if bool(input.get(button, false)) and not bool(before.get(button, false)):
				skip = true
	return skip

## Puts the recorded moment at clock time [param at] on the pitch: bodies,
## bone poses and the ball, between the two frames around it.
func _replay_show(at: float) -> void:
	var pair := _recorder.around(at)
	if pair.is_empty():
		return
	var a0: Dictionary = pair[0]
	var a1: Dictionary = pair[1]
	var w := float(pair[2])
	ball.transform = (a0.ball as Transform3D).interpolate_with(a1.ball, w)
	ball_shadow.position = Vector3(ball.position.x, 0.012, ball.position.z)
	ball_shadow.scale = Vector3.ONE * lerpf(1.0, 0.55, clampf(ball.position.y / 4.0, 0.0, 1.0))
	for i in mini(athletes.size(), (a0.bodies as Array).size()):
		var a := athletes[i]
		a.node.transform = (a0.bodies[i] as Transform3D).interpolate_with(a1.bodies[i], w)
		var rig: Skeleton3D = a.motion.experimental_skeleton if a.motion != null else null
		var p0: PackedFloat32Array = a0.bones[i]
		var p1: PackedFloat32Array = a1.bones[i]
		if rig == null or p0.size() != rig.get_bone_count() * 7 or p1.size() != p0.size():
			continue
		for b in rig.get_bone_count():
			var k := b * 7
			var q0 := Quaternion(p0[k], p0[k + 1], p0[k + 2], p0[k + 3])
			var q1 := Quaternion(p1[k], p1[k + 1], p1[k + 2], p1[k + 3])
			rig.set_bone_pose_rotation(b, q0.slerp(q1, w))
			rig.set_bone_pose_position(b, Vector3(p0[k + 4], p0[k + 5], p0[k + 6]).lerp(Vector3(p1[k + 4], p1[k + 5], p1[k + 6]), w))

## Keeps this frame for a replay: the play, and the goal up to
## replay.depois_s after it; a kick-off starts the recording afresh.
func _replay_record(dt: float) -> void:
	if not replays or dt <= 0.0 or _replay_on:
		return
	if state == "goal":
		_since_goal += dt
		if _since_goal > float(REPLAY.section().get("depois_s", 0.9)):
			return
	else:
		_since_goal = 0.0
	if state == "kickoff":
		if not _recorder.frames.is_empty():
			_recorder.clear()
		return
	if state != "play" and state != "goal":
		return
	var bodies: Array = []
	var bones: Array = []
	for a in athletes:
		bodies.append(a.node.transform)
		var rig: Skeleton3D = a.motion.experimental_skeleton if a.motion != null else null
		var pose := PackedFloat32Array()
		if rig != null:
			var n := rig.get_bone_count()
			pose.resize(n * 7)
			for b in n:
				var q := rig.get_bone_pose_rotation(b)
				var o := rig.get_bone_pose_position(b)
				var k := b * 7
				pose[k] = q.x
				pose[k + 1] = q.y
				pose[k + 2] = q.z
				pose[k + 3] = q.w
				pose[k + 4] = o.x
				pose[k + 5] = o.y
				pose[k + 6] = o.z
		bones.append(pose)
	_recorder.add(dt, {"ball": ball.transform, "bodies": bodies, "bones": bones})

## A strike at the goal leaves now: the replay starts a little before it.
func _replay_mark() -> void:
	_recorder.mark = _recorder.clock

## The replay's camera (replay_futebol.gd camera). False when none plays.
func _replay_camera(dt: float) -> bool:
	if not _replay_on:
		return false
	var goal_x := HALF_LENGTH * (1.0 if _recorder.frames.is_empty() or (_recorder.frames[-1].ball as Transform3D).origin.x >= 0.0 else -1.0)
	var view := REPLAY.camera(_replay_style, ball.position, goal_x)
	var weight := 1.0 - exp(-dt * 5.0)
	if _cam_cut:
		_cam_cut = false
		camera.position = view.from
		_cam_look = view.at
		camera.fov = float(view.fov)
	camera.position = camera.position.lerp(view.from, weight)
	# The lens stays on the ball (a shot crosses the frame quickly).
	_cam_look = _cam_look.lerp(view.at, 1.0 - exp(-dt * 18.0))
	if camera.position.distance_to(_cam_look) > 0.1:
		camera.look_at(_cam_look)
	camera.fov = lerpf(camera.fov, float(view.fov), weight)
	camera.h_offset = 0.0
	camera.v_offset = 0.0
	return true

## Where the ball comes down to [param height] (flat point), or its flat
## position when it is not up there.
func _air_landing(height: float) -> Vector3:
	var y := ball.position.y - height
	var vy := ball_velocity.y
	if y <= 0.0:
		return _flat(ball.position)
	var t := (vy + sqrt(maxf(vy * vy + 2.0 * GRAVITY * y, 0.0))) / GRAVITY
	return _flat(ball.position + ball_velocity * t)

# ----------------------------------------------------------------- physics ---
func _step_athletes(dt: float, live: bool) -> void:
	for a in athletes:
		a.kick_cool = maxf(0.0, a.kick_cool - dt)
		a.tackle_cool = maxf(0.0, a.tackle_cool - dt)
		a.cut_cool = maxf(0.0, a.cut_cool - dt)
		a.feint_cool = maxf(0.0, a.feint_cool - dt)
		a.combo_t = maxf(0.0, a.combo_t - dt)
		if owner_index == a.index:
			a.held_t += dt
		# A solo run only counts with a teammate to pass to (not in 2 × 2).
		if owner_index == a.index and live and team_size > 2:
			a.solo += dt
		a.stun = maxf(0.0, a.stun - dt)
		a.anim_t = maxf(0.0, a.anim_t - dt)
		if not a.pending.is_empty():
			# Release on the same animation clock sampled by _animate_all.
			if a.anim_t <= float(a.pending.contact_left):
				_release(a)
		var pos := a.node.position
		if a.tackle_t > 0.0:
			a.tackle_t -= dt
			a.velocity = a.velocity.move_toward(Vector3.ZERO, dt * 12.0)
			if live:
				_tackle_contact(a)
		elif a.stun > 0.0 or not live or a.celebration_left > 0.0:
			a.velocity = a.velocity.move_toward(Vector3.ZERO, dt * accel)
		elif a.cut_t > 0.0:
			# The drible's cut: the burst carries on, easing off.
			a.cut_t -= dt
			a.velocity = a.velocity.move_toward(Vector3.ZERO, dt * 6.0)
		elif a.keeper and a.anim.begins_with("fut_defesa") and a.anim_t > 0.0:
			a.velocity = a.velocity.move_toward(Vector3.ZERO, dt * 8.0)
		else:
			var can_sprint := a.sprinting and a.stamina > 0.08 and a.intent.length() > 0.3
			var top := _top_pace(a, can_sprint)
			if owner_index == a.index:
				top *= float(PLAYS.section("posse").get("ritmo_com_bola", 0.95)) * PLAYS.solo_pace(a.solo)
			if not a.pending.is_empty():
				top *= 0.35
			if a.keeper:
				top = (7.5 if a.sprinting else 4.5) * a.attr.mult("velocidade")
			if a.fast > 0.0:
				top *= CHAOS.speed_boost()
			var desired_v := a.intent * top
			var is_braking := desired_v.length_squared() < a.velocity.length_squared() * 0.7 or (a.velocity.length_squared() > 0.25 and desired_v.dot(a.velocity) < 0.0)
			var rate := (accel * 1.45 if is_braking else accel) * (CHAOS.speed_boost() if a.fast > 0.0 else 1.0) \
				* float(pitch.get("aceleracao", 1.0))
			a.velocity = a.velocity.move_toward(desired_v, dt * rate)
			var drain: float = 0.22 * a.attr.stamina_cost() if can_sprint and a.fast <= 0.0 else -0.14
			a.stamina = clampf(a.stamina - drain * dt, 0.0, 1.0)
		pos += a.velocity * dt
		var limit_x := HALF_LENGTH - 0.4 if not a.keeper else HALF_LENGTH - 0.3
		pos.x = clampf(pos.x, -limit_x, limit_x)
		pos.z = clampf(pos.z, -HALF_WIDTH + 0.4, HALF_WIDTH - 0.4)
		if a.keeper:
			pos = _keep_in_area(pos, a.team)
		a.node.position = pos
		var flat_v := _flat(a.velocity)
		if a.keeper and owner_index != a.index and not a.anim.begins_with("fut_defesa"):
			# The keeper keeps facing the play.
			var look := _flat(ball.position - pos)
			if look.length() > 0.3:
				a.facing = a.facing.slerp(look.normalized(), minf(1.0, dt * 8.0)).normalized()
		elif flat_v.length() > 0.5 and a.tackle_t <= 0.0 and a.pending.is_empty() and a.cut_t <= 0.0:
			var turn := lerpf(14.0, 7.0, clampf(flat_v.length() / sprint_pace, 0.0, 1.0))
			a.facing = a.facing.slerp(flat_v.normalized(), minf(1.0, dt * turn)).normalized()
		a.node.rotation.y = atan2(a.facing.x, a.facing.z)
	# 3D solid body separation (players never walk or tackle through each other).
	var sep_entries: Array = []
	var nodes: Array = []
	for a in athletes:
		sep_entries.append({
			"pos": a.node.position,
			"radius": 0.38,
			"height": 1.65,
			"weight": 0.35 if a.keeper else 1.0,
		})
		nodes.append(a.node)
	if ATHLETE_PHYSICS.separate_3d(sep_entries, 2):
		for i in athletes.size():
			var p: Vector3 = sep_entries[i].pos
			p.x = clampf(p.x, -HALF_LENGTH + 0.35, HALF_LENGTH - 0.35)
			p.z = clampf(p.z, -HALF_WIDTH + 0.35, HALF_WIDTH - 0.35)
			athletes[i].node.position = p
	# A push never moves a keeper out of the area.
	for a in athletes:
		if a.keeper:
			a.node.position = _keep_in_area(a.node.position, a.team)
	_sync_soccer_guards(nodes)

## Top speed of [param a] now (m/s): running or sprinting, bots a little
## slower, times the card's speed (body, style, Arranque, fatigue).
var _field_obs_cache: Array = []

func _sync_soccer_guards(nodes: Array) -> void:
	if _field_obs_cache.is_empty():
		for side: float in [-1.0, 1.0]:
			var gx: float = side * HALF_LENGTH
			var gh := _goal_half(_defender_of(side))
			# Goal posts & crossbar + side/back net walls + sidelines.
			_field_obs_cache.append(COLLIDER.box(Transform3D(Basis.IDENTITY, Vector3(gx, GOAL_HEIGHT * 0.5, -gh)), Vector3(0.08, GOAL_HEIGHT * 0.5, 0.08), "trave"))
			_field_obs_cache.append(COLLIDER.box(Transform3D(Basis.IDENTITY, Vector3(gx, GOAL_HEIGHT * 0.5, gh)), Vector3(0.08, GOAL_HEIGHT * 0.5, 0.08), "trave"))
			_field_obs_cache.append(COLLIDER.box(Transform3D(Basis.IDENTITY, Vector3(gx, GOAL_HEIGHT, 0.0)), Vector3(0.08, 0.08, gh), "travessao"))
			_field_obs_cache.append(COLLIDER.box(Transform3D(Basis.IDENTITY, Vector3(gx + side * GOAL_DEPTH, GOAL_HEIGHT * 0.5, 0.0)), Vector3(0.08, GOAL_HEIGHT * 0.5, gh), "rede_gol"))
			_field_obs_cache.append(COLLIDER.box(Transform3D(Basis.IDENTITY, Vector3(0.0, 0.45, side * (HALF_WIDTH + 0.45))), Vector3(HALF_LENGTH + 0.5, 0.45, 0.12), "placa"))
	for node in nodes:
		var g := BODY_GUARD.of(node)
		if g != null and not g.has_meta("field_set"):
			g.set_obstacles("campo", _field_obs_cache)
			g.set_meta("field_set", true)
	ATHLETE_PHYSICS.sync_peer_guards(nodes, 2.2)

func _top_pace(a: Athlete, sprint: bool) -> float:
	return (sprint_pace if sprint else run_pace) * (1.0 if a.human else bot_pace) * a.attr.mult("velocidade") \
		* float(pitch.get("ritmo", 1.0))

## A slide that reaches a keeper holding the ball says so once (tackle_t
## drops to this value, below any real tackle's).
const TACKLE_MESSAGE_AT := 0.001

## A sliding tackle: the tackler's reach (Muralha counts, as a block) and
## technique against the carrier's technique and strength (shielding the
## ball) decide if it wins the ball (regras_futebol.gd tackle_odds).
func _tackle_contact(a: Athlete) -> void:
	var foot := a.node.position + a.facing * 0.5
	var reach: float = 0.95 * a.attr.mult("alcance", "bloqueio")
	# The ball in the keeper's hands is his: a slide tackle never takes it.
	if _rival_keeper_holds(a.team):
		if a.human and _flat(athletes[owner_index].node.position).distance_to(_flat(foot)) < reach and a.tackle_t > TACKLE_MESSAGE_AT:
			_show_message("BOLA DO GOLEIRO", 0.7, VISUAL.CREAM)
			a.tackle_t = TACKLE_MESSAGE_AT
		return
	if owner_index >= 0 and athletes[owner_index].team != a.team:
		var victim := athletes[owner_index]
		if _flat(victim.node.position).distance_to(_flat(foot)) < reach:
			# Caos, super dribble: the carrier skips the slide, the tackler falls.
			if victim.ginga > 0.0:
				_show_feint(victim, a)
				a.tackle_t = 0.0
				a.stun = CHAOS.fall_time()
				a.velocity = a.facing * 2.0
				_play(a, "fut_derrubado", CHAOS.fall_time())
				_show_message("GINGA!", 0.6, CHAOS_FX.COLORS.ginga)
				return
			var odds := RULES.tackle_odds(a.attr.mult("tecnica", "recepcao"), victim.attr.mult("tecnica"), victim.attr.mult("forca"), TUNING.all().get("disputa", {}))
			# Mid-cut the carrier is gone; a long solo run is easier to stop.
			odds = 0.0 if victim.cut_t > 0.0 else minf(odds + PLAYS.solo_extra(victim.solo), 0.98)
			# From behind: much less likely, and a miss leaves the tackler down.
			var rear := PLAYS.tackle_factor(victim.node.position, victim.facing, a.node.position)
			odds *= rear
			# Just controlled: the ball is shielded a moment (posse.protecao_s).
			odds *= PLAYS.control_shield(victim.held_t)
			a.tackle_t = 0.0
			if _rng.randf() > odds:
				_show_feint(victim, a)
				if rear >= 1.0:
					# A slide from the front that misses leaves him down a moment.
					a.stun = maxf(a.stun, float(PLAYS.section("posse").get("erro_queda_s", 0.4)))
					a.velocity *= 0.4
				if rear < 1.0:
					var fall := float(PLAYS.section("carrinho").get("tras_queda_s", 0.7))
					a.stun = maxf(a.stun, fall)
					a.velocity *= 0.3
					_play(a, "fut_derrubado", fall)
					_show_message("POR TRÁS, NÃO!", 0.7, VISUAL.CORAL, a.human or victim.human)
				else:
					_show_message("DRIBLOU!", 0.6, VISUAL.LAVENDER)
				return
			victim.stun = stun_time
			victim.velocity = a.facing * 3.0
			victim.pending = {}
			_play(victim, "fut_derrubado", stun_time)
			owner_index = -1
			last_touch_team = a.team
			ball_velocity = _away_from_own_goal(a.team, ball.position, a.facing * 7.5 + Vector3.UP * 1.5)
			_show_slide_contact(a)
			a.kick_cool = 0.15
			stats.carrinhos += 1
			assist_from = -1
			if chaos:
				_merit(a, "roubada")
			_sound(SOUND_BOUNCE, -5.0, 0.7)
			_show_message("CARRINHO!", 0.7, VISUAL.CORAL)
			if CINEMA.saving_tackle(_flat(a.node.position).distance_to(Vector3(-HALF_LENGTH * _side(a.team), 0, 0))):
				_cinema_start("carrinho", a)
			return
	if owner_index < 0 and not _cinema_blocks(a) and not _pass_blocks_passer(a) and ball_frozen <= 0.0 and fire_ball == CHAOS.FIRE_NONE and _flat(ball.position).distance_to(_flat(foot)) < 0.75 * a.attr.mult("alcance", "bloqueio") and ball.position.y < 0.6:
		_clear_cinema_shot()
		_last_kick_pass = false
		_pass_t = 0.0
		_feint_ball = false
		_show_slide_contact(a)
		ball_velocity = _away_from_own_goal(a.team, ball.position, a.facing * 9.0 + Vector3.UP * 1.0)
		last_touch_team = a.team

func _show_slide_contact(a: Athlete) -> void:
	if a.anim != "fut_carrinho":
		return
	# An early collision can occur before the authored extension key.
	a.anim_t = minf(a.anim_t, a.anim_len * (1.0 - float(MOVES.CONTACT.fut_carrinho)))

func _step_ball(dt: float) -> void:
	if ball_frozen > 0.0:
		# Caos, frozen: the ball hangs where it was, nobody touches it.
		ball_frozen = maxf(0.0, ball_frozen - dt)
		ball.position = _frozen_at
		ball_velocity = Vector3.ZERO
		ball_shadow.position = Vector3(ball.position.x, 0.012, ball.position.z)
		return
	if owner_index >= 0:
		var o := athletes[owner_index]
		var hold: Vector3
		if o.keeper:
			hold = o.node.position + o.facing * 0.35 + Vector3.UP * 0.95
		else:
			# Dribbling: a touch every ~2.4 m sends the ball ahead, the athlete
			# runs onto it; standing still it rests at the foot.
			var speed := _flat(o.velocity).length()
			var predicted_facing := o.facing
			var turn_prediction := 0.0
			if o.touch > 0.0 and o.dribble_facing != Vector3.ZERO:
				var turn := o.dribble_facing.signed_angle_to(o.facing, Vector3.UP)
				var smoothing_delay := maxf(0.0, 1.0 / 16.0 - dt)
				turn_prediction = clampf(turn * smoothing_delay / maxf(dt, 0.001), -0.24, 0.24)
				predicted_facing = o.facing.rotated(Vector3.UP, turn_prediction)
			o.dribble_facing = o.facing
			o.touch += speed * dt / DRIBBLE_STEP_DISTANCE
			var outside_touch := smoothstep(0.6, 5.0, speed) * (1.0 - smoothstep(5.0, 6.9, speed))
			var touch_phase := fmod(o.touch, 1.0)
			var sprint_touch := smoothstep(6.9, 8.0, speed)
			var lead := 0.42 + 0.34 * touch_phase * clampf(speed / run_pace, 0.0, 1.0)
			# After the first stride, let the rolling ball come within reach
			# just before the next push. Begin early to account for smoothing.
			var approach := smoothstep(0.0, 0.09, touch_phase) * (1.0 - smoothstep(0.13, 0.34, touch_phase))
			lead -= lerpf(0.10, 0.18, sprint_touch) * approach * smoothstep(0.6, 5.0, speed) * smoothstep(0.55, 1.0, o.touch)
			lead += 0.07 * smoothstep(0.6, 5.0, speed)
			lead += absf(turn_prediction) * 0.45 * outside_touch
			# Give the first sprint stride room before the regular touch cadence takes over.
			lead += 0.22 * sprint_touch * (1.0 - smoothstep(0.10, DRIBBLE_CONTACT_PHASE, o.touch))
			# Preserve the initial clearance, then bring the ball in on the first touch.
			var first_touch := smoothstep(0.13, 0.21, o.touch) * (1.0 - smoothstep(0.23, 0.34, o.touch))
			lead -= 0.12 * sprint_touch * first_touch
			lead += 0.07 * sprint_touch * smoothstep(0.12, 0.22, o.touch) * (1.0 - smoothstep(0.28, 0.46, o.touch))
			hold = o.node.position + predicted_facing * lead + Vector3.UP * (BALL_R + 0.03 * absf(sin(o.touch * PI)))
			# Compensate for the distance the carrier travels while the ball smooths toward its target.
			hold += _flat(o.velocity) * (0.55 * maxf(0.0, 1.0 / 16.0 - dt))
			var first_stride_width := 0.10 * (1.0 - smoothstep(0.25, 0.45, o.touch))
			hold += predicted_facing.cross(Vector3.UP) * (0.16 * outside_touch - (0.16 + first_stride_width) * sprint_touch)
			# A dribble never carries the ball behind the goal line or the boards:
			# a goal needs a kick through the mouth.
			# Sainha: the ball turns round with him, under his sole.
			if o.anim.begins_with("fut_sainha") and o.anim_t > 0.0:
				var spin := spin_angle(1.0 - o.anim_t / maxf(o.anim_len, 0.01), 1.0 if o.anim.ends_with("_r") else -1.0)
				hold = o.node.position + o.facing.rotated(Vector3.UP, spin) * 0.45 + Vector3.UP * BALL_R
			hold.x = clampf(hold.x, -HALF_LENGTH + BALL_R, HALF_LENGTH - BALL_R)
			hold.z = clampf(hold.z, -HALF_WIDTH + BALL_R, HALF_WIDTH - BALL_R)
		ball.position = ball.position.lerp(hold, minf(1.0, dt * 16.0))
		ball_velocity = o.velocity
		if o.velocity.length() > 0.2:
			ball.rotate(o.facing.cross(Vector3.UP).normalized(), -o.velocity.length() * dt / BALL_R)
	else:
		_step_free_ball(dt)
	ball_shadow.position = Vector3(ball.position.x, 0.012, ball.position.z)
	var height := clampf(ball.position.y / 4.0, 0.0, 1.0)
	ball_shadow.scale = Vector3.ONE * lerpf(1.0, 0.55, height)

## Loose ball: gravity, bounces, rolling friction, the cage and the nets.
## The ball only goes into a goal through its mouth; anything else past the
## goal line bounces back into the pitch (end wall, net fence above).
func _step_free_ball(dt: float) -> void:
	var before := ball.position
	ball_velocity.y -= GRAVITY * dt
	if ball_spin != Vector3.ZERO:
		ball_velocity.x += ball_spin.x * dt
		ball_velocity.z += ball_spin.z * dt
		if ball.position.y > BALL_R + 0.05:
			ball_velocity.y -= ball_spin.y * dt
	ball.position += ball_velocity * dt
	if ball.position.y < BALL_R:
		ball.position.y = BALL_R
		if ball_velocity.y < -1.2:
			if ball_velocity.y < -4.0:
				_sound(SOUND_BOUNCE, -14.0, 1.2)
			ball_velocity.y = -ball_velocity.y * float(pitch.get("quique", 0.5))
		else:
			ball_velocity.y = 0.0
		var roll := exp(-dt * float(pitch.get("atrito", 0.9)))
		ball_velocity.x *= roll
		ball_velocity.z *= roll
	if absf(ball.position.z) > HALF_WIDTH - BALL_R and _in_net == 0.0:
		var wall_spd := absf(ball_velocity.z)
		ball.position.z = signf(ball.position.z) * (HALF_WIDTH - BALL_R)
		ball_velocity.z = -ball_velocity.z * 0.75
		ball_spin = Vector3.ZERO
		if wall_spd > 2.0:
			_sound(SOUND_BOUNCE, clampf(-18.0 + wall_spd * 0.6, -18.0, -4.0), 0.76)
	var past := absf(ball.position.x) > HALF_LENGTH - BALL_R
	if past:
		var side := signf(ball.position.x)
		var goal_half := _goal_half(_defender_of(side))
		var mouth: bool = absf(ball.position.z) < goal_half - BALL_R * 0.5 and ball.position.y < GOAL_HEIGHT - BALL_R * 0.5
		if _in_net == 0.0 and mouth and absf(before.x) <= HALF_LENGTH - BALL_R + 0.02:
			_in_net = side
		if _in_net == side:
			# Inside the goal: the net (sides, roof, back) holds it.
			if absf(ball.position.z) > goal_half - BALL_R:
				ball.position.z = signf(ball.position.z) * (goal_half - BALL_R)
				ball_velocity.z *= -0.2
			if ball.position.y > GOAL_HEIGHT - BALL_R:
				ball.position.y = GOAL_HEIGHT - BALL_R
				ball_velocity.y = minf(ball_velocity.y, 0.0)
			if absf(ball.position.x) > HALF_LENGTH + GOAL_DEPTH - BALL_R:
				ball.position.x = side * (HALF_LENGTH + GOAL_DEPTH - BALL_R)
				ball_velocity.x *= -0.2
		else:
			_clear_cinema_shot()
			var end_spd := absf(ball_velocity.x)
			ball.position.x = side * (HALF_LENGTH - BALL_R)
			ball_velocity.x = -end_spd * 0.7 * side
			ball_spin = Vector3.ZERO
			if end_spd > 2.0:
				_sound(SOUND_BOUNCE, clampf(-18.0 + end_spd * 0.6, -18.0, -4.0), 0.72)
	elif _in_net != 0.0 and absf(ball.position.x) < HALF_LENGTH - BALL_R:
		_in_net = 0.0
	var flat := _flat(ball_velocity)
	if flat.length() > 0.05:
		ball.rotate(flat.normalized().cross(Vector3.DOWN).normalized(), flat.length() * dt / BALL_R)
	if _last_kick_pass:
		_pass_t += dt
	if _cinema_shot:
		_cinema_shot_t += dt
		if _cinema_shot_t >= 2.5 or (_cinema_shot_t >= 0.4 and flat.length() < 2.0):
			_clear_cinema_shot()
	if state == "play":
		if fire_ball != CHAOS.FIRE_NONE:
			_fire_contacts(before)
		else:
			_pickups()
		_unstick(dt)

## A slow loose ball nobody can reach (along the end walls, out of the
## outfield players' limits) is nudged back toward the middle.
func _unstick(dt: float) -> void:
	var slow := _flat(ball_velocity).length() < 1.5
	var unreachable: bool = absf(ball.position.x) > HALF_LENGTH - 0.45 and _in_net == 0.0
	if slow and unreachable:
		_dead_ball += dt
		if _dead_ball >= dead_ball_time:
			_dead_ball = 0.0
			var inward := Vector3(-signf(ball.position.x) * 1.0, 0, -signf(ball.position.z) * 0.35).normalized()
			ball_velocity = inward * 4.5 + Vector3.UP * 2.0
			stats.bolas_destravadas += 1
	else:
		_dead_ball = 0.0

func _pickups() -> void:
	# A lofted pass climbing steeply off the passer's foot clears markers at boot height.
	if _last_kick_pass and ball_velocity.y > 4.5:
		return
	var best: Athlete = null
	var best_d := INF
	for a in athletes:
		if a.kick_cool > 0.0 or a.stun > 0.0 or a.tackle_t > 0.0 or a.keeper or a.celebration_left > 0.0 or _cinema_blocks(a) or _pass_blocks_passer(a):
			continue
		var d := _flat(a.node.position + a.facing * 0.3).distance_to(_flat(ball.position))
		# Cutting the other team's pass or shot is a block (Muralha counts).
		var reach: float = a.attr.mult("alcance", "bloqueio" if last_touch_team != a.team else "")
		if d < 0.8 * reach and ball.position.y < 0.9 and d < best_d:
			best_d = d
			best = a
	if best == null:
		return
	# Hard shots fly past outfield players (only a trap at low pace); a
	# defender's reach in the block (Muralha) stops harder ones.
	var relative := (ball_velocity - best.velocity).length()
	var stop := RULES.stop_pace(best.attr.mult("alcance", "bloqueio") if last_touch_team != best.team else 1.0, TUNING.all().get("disputa", {}))
	# A pass meant for a teammate is controlled at a higher pace.
	if (_last_kick_pass or (last_kicker >= 0 and athletes[last_kicker].keeper)) and last_touch_team == best.team:
		stop *= float(PLAYS.section("passe").get("dominio", 1.35))
	# The keeper's ball reaching the mate it was thrown to: he always controls it.
	if relative > stop and not _keeper_ball_for(best):
		return
	# A defender stopping a hard shot near his goal: the epic block.
	if last_touch_team != best.team and not _last_kick_pass and last_kicker >= 0 \
			and CINEMA.epic_block(ball_velocity.length(), _flat(best.node.position).distance_to(Vector3(-HALF_LENGTH * _side(best.team), 0, 0))):
		_cinema_start("bloqueio", best)
	if last_touch_team != best.team:
		stats.posse_trocas += 1
	# A teammate's pass reaching him: the passer is in line for the assist.
	if last_kicker >= 0 and last_kicker != best.index and athletes[last_kicker].team == best.team and _last_kick_pass:
		assist_from = last_kicker
	elif last_touch_team != best.team:
		assist_from = -1
	# His own chapéu or caneta picked up again: the move goes on.
	var own_feint := _feint_ball and last_kicker == best.index
	var chain := int(pass_chain[best.team])
	_grab(best, _last_kick_pass and last_kicker >= 0 and last_kicker != best.index and athletes[last_kicker].team == best.team)
	if own_feint:
		pass_chain[best.team] = chain
	_feint_ball = false
	best.touch = 0.0
	_hand_over(best)

func _check_goal() -> void:
	if _in_net != 0.0 and absf(ball.position.x) > HALF_LENGTH + BALL_R:
		var scorer := 0 if _in_net > 0.0 else 1
		score[scorer] += 1
		state = "goal"
		state_time = 0.0
		kickoff_team = 0 if training else 1 - scorer
		owner_index = -1
		last_touch_team = scorer
		var striker: Athlete = athletes[last_kicker] if last_kicker >= 0 and athletes[last_kicker].team == scorer else null
		_clear_cinema_shot()
		_pass_t = 0.0
		_feint_ball = false
		if chaos:
			fire_ball = CHAOS.FIRE_NONE
			if striker != null:
				_merit(striker, "gol")
				if assist_from >= 0 and assist_from != striker.index and athletes[assist_from].team == scorer:
					_merit(athletes[assist_from], "assistencia")
		assist_from = -1
		for a in athletes:
			a.intent = Vector3.ZERO
			if a.team == scorer:
				a.celebration_left = celebration_time
				a.celebrate_clip = CELEBRATIONS[_rng.randi() % CELEBRATIONS.size()] if a == striker else ("nice1" if a.index % 2 == 0 else "fut_comemora_soco")
				if a == striker:
					a.attr.scored()
				else:
					a.attr.team_won_point()
			else:
				a.attr.team_lost_point()
		_crowd_jump = celebration_time
		_shake = 0.45
		if lan == null:
			_hitstop = maxf(_hitstop, 0.055)
		Haptics.pulse(Haptics.Kind.GOAL)
		_sound(SOUND_NET, -2.0)
		_sound(SOUND_CHEER, -2.0)
		_sound(SOUND_WHISTLE, -8.0)
		_show_message("GOOOL!" if striker == null else "GOOOL DE %s!" % striker.name.to_upper(), celebration_time, TEAM_COLORS[scorer])
		_replay_title = "" if striker == null else ("SEU GOL" if striker.own else "GOL DE " + striker.name.to_upper())
		_goal_burst(scorer)
		if _anime_fx != null:
			_anime_fx.hissatsu_impact(ball.position, Vector3(-_in_net, 0, 0), TEAM_COLORS[scorer], 45)

func _goal_burst(team: int) -> void:
	_share("goal", [team])
	var burst := CPUParticles3D.new()
	burst.position = Vector3(HALF_LENGTH * (1.0 if team == 0 else -1.0), 1.2, 0)
	burst.amount = 110
	burst.one_shot = true
	burst.explosiveness = 0.95
	burst.lifetime = 1.8
	burst.direction = Vector3.UP
	burst.spread = 80.0
	burst.initial_velocity_min = 4.0
	burst.initial_velocity_max = 10.0
	var piece := BoxMesh.new()
	piece.size = Vector3(0.12, 0.12, 0.02)
	burst.mesh = piece
	var paint := StandardMaterial3D.new()
	paint.albedo_color = TEAM_COLORS[team]
	paint.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	burst.material_override = paint
	add_child(burst)
	burst.emitting = true
	burst.finished.connect(burst.queue_free)

func _on_attribute_trigger(kind: String, a: Athlete) -> void:
	_share("trigger", [kind, a.index])
	var words := {"chamas": ["EM CHAMAS!", VISUAL.CORAL], "virada": ["VIRADA!", VISUAL.MINT], "decisivo": ["DECISIVO!", VISUAL.YELLOW]}
	var entry: Array = words.get(kind, [kind.to_upper(), VISUAL.CREAM])
	var pop := Label3D.new()
	pop.text = String(entry[0])
	pop.font = VISUAL.DISPLAY
	pop.font_size = 110
	pop.outline_size = 24
	pop.modulate = entry[1]
	pop.outline_modulate = VISUAL.NIGHT
	pop.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	pop.no_depth_test = true
	pop.position = Vector3.UP * 2.6
	a.node.add_child(pop)
	var rise := pop.create_tween()
	rise.tween_property(pop, "position:y", 3.4, 1.6).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	rise.parallel().tween_property(pop, "modulate:a", 0.0, 0.5).set_delay(1.1)
	rise.tween_callback(pop.queue_free)
	if a.own:
		var specialty: String = {"chamas": "mao_quente", "virada": "resiliente", "decisivo": "decisivo"}.get(kind, kind)
		_show_message("%s · %s" % [String(entry[0]).trim_suffix("!"), ATTR.specialty_name(specialty).to_upper()], 1.4, entry[1], false)


# ------------------------------------------------------------ futebol caos ---
## Whether [param team]'s keeper has the giant hands now.
func _hands_on(team: int) -> bool:
	return chaos and float(giant_hands[team]) > 0.0

## The keeper's hands at [param size] (1 is normal): the Hand bones scale,
## fingers and gloves with them.
func _size_hands(a: Athlete, size: float) -> void:
	if a.motion == null or a.motion.experimental_skeleton == null:
		return
	var rig: Skeleton3D = a.motion.experimental_skeleton
	for suffix in [".R", ".L"]:
		var bone := rig.find_bone("Hand" + suffix)
		if bone >= 0:
			rig.set_bone_pose_scale(bone, Vector3.ONE * size)

## The goals' colliders follow their width now (players bump the posts
## where they are drawn).
func _refresh_goal_frames() -> void:
	_field_obs_cache.clear()
	for a in athletes:
		var g := BODY_GUARD.of(a.node)
		if g != null and g.has_meta("field_set"):
			g.remove_meta("field_set")

## The goal frames and the end boards ease to the goals' widths (host and
## guests, every frame).
func _draw_goal_sizes(dt: float) -> void:
	for team in 2:
		var want := float(goal_size[team])
		var now := float(_goal_drawn[team])
		if is_equal_approx(now, want) or _goal_frames[team] == null:
			continue
		now = move_toward(now, want, dt * 2.5)
		_goal_drawn[team] = now
		(_goal_frames[team] as Node3D).scale.z = now
		var half := GOAL_HALF * now
		for board in _end_boards[team]:
			var length0 := float(board.get_meta("length"))
			var length := maxf(0.2, HALF_WIDTH + 0.5 - (half + 0.2))
			board.scale.z = length / length0
			board.position.z = float(board.get_meta("edge")) * (half + 0.2 + length * 0.5)

## Where a bot with room for a power heads instead of [param spot]: a box
## lying close by, else [param spot].
func _box_detour(a: Athlete, spot: Vector3) -> Vector3:
	if not chaos or a.powers.size() >= CHAOS.slots():
		return spot
	var best := spot
	var best_d := 6.0
	for id in boxes:
		var d := _flat(a.node.position).distance_to(_flat(boxes[id][1]))
		if d < best_d:
			best_d = d
			best = boxes[id][1]
	return best

## One play frame of the Caos: effects run out, boxes drop and are picked
## up, bots use what they keep.
func _chaos_step(dt: float) -> void:
	for team in 2:
		giant_hands[team] = maxf(0.0, float(giant_hands[team]) - dt)
	if _goal_left > 0.0:
		_goal_left -= dt
		if _goal_left <= 0.0:
			goal_size = [1.0, 1.0]
			_refresh_goal_frames()
	for a in athletes:
		a.fast = maxf(0.0, a.fast - dt)
		a.ginga = maxf(0.0, a.ginga - dt)
		a.fire_armed = maxf(0.0, a.fire_armed - dt)
		a.burned = maxf(0.0, a.burned - dt)
	_box_left -= dt
	if _box_left <= 0.0:
		_box_left = CHAOS.box_interval()
		if boxes.size() < CHAOS.max_boxes():
			var taken: Array = boxes.values().map(func(box): return box[1])
			var spot := CHAOS.box_spot(_rng, HALF_LENGTH, HALF_WIDTH, AREA_DEPTH, taken)
			if spot.is_finite():
				_box_id += 1
				boxes[_box_id] = [CHAOS.draw_power(_rng), spot]
	for a in athletes:
		if a.keeper or a.stun > 0.0:
			continue
		for id in boxes.keys():
			var power := String(boxes[id][0])
			if CHAOS.picks_box(a.node.position, boxes[id][1]) and CHAOS.keep(a.powers, power):
				boxes.erase(id)
				stats.caixas += 1
				_sound(SOUND_WHISTLE, -14.0, 1.2)
				if a.human:
					_show_message("PEGOU: %s" % CHAOS.NAMES[power], 0.9, CHAOS_FX.COLORS[power])
				break
	for a in athletes:
		if a.keeper or (a.human and not autoplay) or a.stun > 0.0:
			continue
		a.power_think -= dt
		if a.power_think > 0.0:
			continue
		a.power_think = _rng.randf_range(0.45, 0.9)
		var see := _bot_sees(a)
		if CHAOS.bot_special(a.meter, see.has_ball, see.goal_distance):
			_special(a)
			continue
		var slot := CHAOS.bot_slot(a.powers, see)
		if slot >= 0:
			_use_power(a, slot)

## What a bot looks at to pick a power (caos_futebol.gd bot_slot).
func _bot_sees(a: Athlete) -> Dictionary:
	var pos := _flat(a.node.position)
	var own_goal_x := -HALF_LENGTH * _side(a.team)
	var nearest := _nearest_opponent(a)
	var rival_has := owner_index >= 0 and athletes[owner_index].team != a.team
	return {
		"has_ball": owner_index == a.index,
		"goal_distance": pos.distance_to(Vector3(HALF_LENGTH * _side(a.team), 0, 0)),
		"pressure": _flat(nearest.node.position).distance_to(pos) if nearest != null else INF,
		"ball_distance": pos.distance_to(_flat(ball.position)),
		"rival_shot": owner_index < 0 and last_touch_team != a.team and signf(ball_velocity.x) == signf(own_goal_x) \
			and absf(ball_velocity.x) > 8.0 and absf(ball.position.x - own_goal_x) < 14.0,
		"rival_near_area": rival_has and absf(ball.position.x - own_goal_x) < AREA_DEPTH + 5.0,
		"rival_has_ball": rival_has,
	}

## [param a] uses the power in [param slot] (0 or 1).
func _use_power(a: Athlete, slot: int) -> void:
	if state != "play":
		return
	var power := CHAOS.take(a.powers, slot)
	if power == "":
		return
	stats.poderes += 1
	var who := "VOCÊ" if a.own else a.name.to_upper()
	_show_message("%s · %s" % [who, CHAOS.NAMES[power]], 1.0, CHAOS_FX.COLORS[power])
	match power:
		"gelo":
			_freeze_ball()
		"fogo":
			a.fire_armed = CHAOS.duration("fogo")
			if owner_index == a.index and a.pending.is_empty():
				_fire_shot(a, CHAOS.FIRE_SHOT, a.intent.z if a.human else _rng.randf_range(-1.0, 1.0))
		"raio":
			a.fast = CHAOS.duration("raio")
		"ginga":
			a.ginga = CHAOS.duration("ginga")
		"luvas":
			giant_hands[a.team] = CHAOS.duration("luvas")
		"trave":
			# The rival goal grows, the own one shrinks.
			goal_size[1 - a.team] = CHAOS.goal_grow()
			goal_size[a.team] = CHAOS.goal_shrink()
			_goal_left = CHAOS.duration("trave")
			_refresh_goal_frames()

## Gelo: the ball stops where it is, even at someone's feet or in the
## keeper's hands, and nobody touches it until it thaws.
func _freeze_ball() -> void:
	if owner_index >= 0:
		athletes[owner_index].pending = {}
		owner_index = -1
	fire_ball = CHAOS.FIRE_NONE
	ball_frozen = CHAOS.duration("gelo")
	_frozen_at = Vector3(ball.position.x, maxf(ball.position.y, BALL_R), ball.position.z)
	ball_velocity = Vector3.ZERO
	_sound(SOUND_BOUNCE, -4.0, 1.6)

## A burning shot of [param kind] (CHAOS.FIRE_SHOT or FIRE_SPECIAL) at the
## goal, toward side [param aim] (-1..1).
func _fire_shot(a: Athlete, kind: int, aim: float) -> void:
	stats.chutes += 1
	a.fire_armed = 0.0
	if kind == CHAOS.FIRE_SHOT:
		_merit(a, "chute")
	var side := _side(a.team)
	var target := Vector3(side * (HALF_LENGTH + 0.6), 0.9 if kind == CHAOS.FIRE_SHOT else 1.1,
		clampf(aim, -1.0, 1.0) * _goal_half(1 - a.team) * 0.65)
	_kick(a, CHAOS.aimed_velocity(ball.position, target, CHAOS.fire_pace(kind), GRAVITY), true)
	a.pending.fire = kind
	if kind == CHAOS.FIRE_SPECIAL:
		_show_message("ESPECIAL DE %s!" % ("VOCÊ" if a.own else a.name.to_upper()), 1.2, CHAOS_FX.SPECIAL_COLOR)
	else:
		_show_message("SUPER CHUTE!", 0.8, CHAOS_FX.COLORS.fogo)

## The special: with a full meter and the ball, a burning shot no outfield
## player stops; only a keeper with the giant hands holds it.
func _special(a: Athlete) -> void:
	if state != "play" or a.keeper:
		return
	if not CHAOS.meter_full(a.meter):
		return
	if owner_index != a.index or not a.pending.is_empty():
		if a.own:
			_show_message("ESPECIAL: PEGUE A BOLA", 0.7, CHAOS_FX.SPECIAL_COLOR, false)
		return
	stats.especiais += 1
	a.meter = 0.0
	_fire_shot(a, CHAOS.FIRE_SPECIAL, a.intent.z if a.human else _rng.randf_range(-1.0, 1.0))

## [param a] did something that fills the special ([param merit]).
func _merit(a: Athlete, merit: String) -> void:
	if not chaos or a.keeper:
		return
	var was_full := CHAOS.meter_full(a.meter)
	a.meter = CHAOS.add_merit(a.meter, merit)
	if a.own and not was_full and CHAOS.meter_full(a.meter):
		_show_message("ESPECIAL PRONTO!", 1.2, CHAOS_FX.SPECIAL_COLOR, false)

## A burning ball meets the first body in its way (not its kicker): a
## super shot burns them and stops dead in front of them; the special flies
## through everyone; a keeper with the giant hands holds either.
## [param before] is where the ball was a frame ago.
func _fire_contacts(before: Vector3) -> void:
	if _flat(ball_velocity).length() < 6.0:
		fire_ball = CHAOS.FIRE_NONE
		return
	for o in athletes:
		if o.index == fire_kicker or o.burned > 0.0:
			continue
		var hands := o.keeper and _hands_on(o.team)
		var radius := 0.55 if not o.keeper else 0.75 * (CHAOS.hands_reach() if hands else 1.0)
		var top := GOAL_HEIGHT + 0.4 if hands else 2.0
		if _flat(o.node.position).distance_to(_flat(ball.position)) > radius or ball.position.y > top:
			continue
		if hands:
			fire_ball = CHAOS.FIRE_NONE
			_keeper_catch(o)
			stats.defesas += 1
			_sound(SOUND_BOUNCE, -2.0, 0.6)
			_show_message("MÃOS GIGANTES!", 1.0, CHAOS_FX.COLORS.luvas)
			return
		if fire_ball == CHAOS.FIRE_SPECIAL:
			continue
		_burn(o, before)
		return

## [param o] is hit by a super shot: black, stuck, the ball dead at their feet.
func _burn(o: Athlete, before: Vector3) -> void:
	stats.queimados += 1
	fire_ball = CHAOS.FIRE_NONE
	o.burned = CHAOS.burn_time()
	o.stun = CHAOS.burn_time()
	o.velocity = Vector3.ZERO
	o.intent = Vector3.ZERO
	o.pending = {}
	o.tackle_t = 0.0
	o.anim_t = 0.0
	var stop := CHAOS.burn_stop(o.node.position, before)
	stop.x = clampf(stop.x, -HALF_LENGTH + BALL_R, HALF_LENGTH - BALL_R)
	stop.z = clampf(stop.z, -HALF_WIDTH + BALL_R, HALF_WIDTH - BALL_R)
	ball.position = Vector3(stop.x, BALL_R, stop.z)
	ball_velocity = Vector3.ZERO
	_in_net = 0.0
	last_touch_team = o.team
	last_kicker = -1
	_shake = 0.4
	_sound(SOUND_BOUNCE, -1.0, 0.5)
	_show_message("QUEIMOU %s!" % ("VOCÊ" if o.own else o.name.to_upper()), 1.0, CHAOS_FX.COLORS.fogo)

## The Caos as it looks this frame (host and guests).
func _chaos_visuals() -> void:
	_draw_goal_sizes(get_physics_process_delta_time())
	if _fx == null:
		return
	_fx.show_boxes(boxes)
	_fx.show_ball(ball_frozen > 0.0, fire_ball)
	for a in athletes:
		_fx.set_burned(a.node, a.burned > 0.0)
		_fx.set_ring(a.node, "raio" if a.fast > 0.0 else ("ginga" if a.ginga > 0.0 else ("fogo" if a.fire_armed > 0.0 else "")))

## Futebol Caos for the LAN snapshot (estado_lan_futebol.gd): {} out of it.
func chaos_pack() -> Dictionary:
	if not chaos:
		return {}
	var lying: Array = []
	for id in boxes:
		lying.append([int(id), String(boxes[id][0]), (boxes[id][1] as Vector3).x, (boxes[id][1] as Vector3).z])
	var rows: Array = []
	for a in athletes:
		rows.append([a.powers.duplicate(), a.meter, a.burned, a.fast, a.ginga, a.fire_armed])
	return {"b": lying, "p": rows, "f": ball_frozen, "fb": fire_ball, "h": [float(giant_hands[0]), float(giant_hands[1])],
		"gs": [float(goal_size[0]), float(goal_size[1])]}

## A guest puts the host's Caos on its screen; damaged parts are skipped.
func chaos_apply(data: Dictionary) -> void:
	if not chaos or data.is_empty():
		return
	var lying: Variant = data.get("b", [])
	if lying is Array:
		boxes.clear()
		for row in lying:
			if row is Array and (row as Array).size() == 4 and String(row[1]) in CHAOS.POWERS:
				boxes[int(row[0])] = [String(row[1]), Vector3(float(row[2]), 0.0, float(row[3]))]
	var rows: Variant = data.get("p", [])
	if rows is Array and (rows as Array).size() == athletes.size():
		for i in athletes.size():
			var row: Variant = rows[i]
			if not (row is Array and (row as Array).size() == 6 and row[0] is Array):
				continue
			var a := athletes[i]
			a.powers = (row[0] as Array).filter(func(p): return String(p) in CHAOS.POWERS).slice(0, CHAOS.slots())
			a.meter = float(row[1])
			a.burned = float(row[2])
			a.fast = float(row[3])
			a.ginga = float(row[4])
			a.fire_armed = float(row[5])
	ball_frozen = float(data.get("f", 0.0))
	fire_ball = int(data.get("fb", CHAOS.FIRE_NONE))
	var hands: Variant = data.get("h", [0.0, 0.0])
	if hands is Array and (hands as Array).size() == 2:
		giant_hands = [float(hands[0]), float(hands[1])]
	var sizes: Variant = data.get("gs", [1.0, 1.0])
	if sizes is Array and (sizes as Array).size() == 2:
		goal_size = [clampf(float(sizes[0]), 0.3, 2.5), clampf(float(sizes[1]), 0.3, 2.5)]


# --------------------------------------------------------------- animation ---
func _play(a: Athlete, clip: String, seconds: float) -> void:
	a.parry_point = Vector3.INF
	a.anim = clip
	a.anim_t = seconds
	a.anim_len = seconds

func _show_feint(carrier: Athlete, challenger: Athlete) -> void:
	if carrier.keeper or carrier.anim_t > 0.0 or not carrier.pending.is_empty():
		return
	var local := carrier.node.to_local(challenger.node.global_position)
	_play(carrier, "fut_finta_r" if local.x < 0.0 else "fut_finta_l", 0.34)

func _pose_feint(a: Athlete) -> void:
	var rig: Skeleton3D = a.motion.experimental_skeleton
	if rig == null:
		return
	var phase := clampf(1.0 - a.anim_t / a.anim_len, 0.0, 1.0)
	var side := 1.0 if a.anim.ends_with("_r") else -1.0
	# Dip toward the challenge, then swing the shoulders away while the feet keep the dribble cadence.
	var shift := (smoothstep(0.13, 0.42, phase) * (1.0 - smoothstep(0.56, 1.0, phase))
		- 0.45 * smoothstep(0.0, 0.11, phase) * (1.0 - smoothstep(0.11, 0.32, phase))) * side
	var chest := rig.find_bone("Chest")
	if chest >= 0:
		var rotation := Quaternion(Vector3.UP, shift * 0.38) * Quaternion(Vector3.BACK, shift * 0.14)
		rig.set_bone_pose_rotation(chest, rig.get_bone_pose_rotation(chest) * rotation)

## Turns [param bone] of [param rig] by [param angle] rad about the world
## axis [param axis], and moves it [param lift] (world), on top of its pose.
func _turn_bone(rig: Skeleton3D, bone: int, axis: Vector3, angle: float, lift := Vector3.ZERO) -> void:
	var parent := rig.get_bone_parent(bone)
	var frame := rig.global_basis * (rig.get_bone_global_pose(parent).basis if parent >= 0 else Basis.IDENTITY)
	var inverse := frame.inverse()
	var local_axis := (inverse * axis).normalized()
	if local_axis.length() > 0.5 and angle != 0.0:
		rig.set_bone_pose_rotation(bone, Quaternion(local_axis, angle) * rig.get_bone_pose_rotation(bone))
	if lift != Vector3.ZERO:
		rig.set_bone_pose_position(bone, rig.get_bone_pose_position(bone) + inverse * lift)

## Angle (rad) of the sainha's spin at [param phase] 0..1, toward
## [param side]: a full turn, quick in the middle.
static func spin_angle(phase: float, side: float) -> float:
	return side * TAU * smoothstep(0.0, 1.0, clampf(phase, 0.0, 1.0))

## Sainha: the whole body turns a full circle on the run (the roulette).
func _pose_spin(a: Athlete) -> void:
	var rig: Skeleton3D = a.motion.experimental_skeleton
	if rig == null:
		return
	var hips := rig.find_bone("Hips")
	if hips < 0:
		return
	var phase := clampf(1.0 - a.anim_t / maxf(a.anim_len, 0.01), 0.0, 1.0)
	_turn_bone(rig, hips, Vector3.UP, spin_angle(phase, 1.0 if a.anim.ends_with("_r") else -1.0))

## Turns bone named [param bone_name] of [param rig] by [param angle] rad about
## world [param axis] and shifts it by [param lift] (world).
func _turn(rig: Skeleton3D, bone_name: String, axis: Vector3, angle: float, lift := Vector3.ZERO) -> void:
	var bone := rig.find_bone(bone_name)
	if bone >= 0:
		_turn_bone(rig, bone, axis, angle, lift)

## Bicycle: rises with his back to the goal, inverts back-down in the air with
## a scissor launch of the left leg, whips the right leg overhead toward the
## goal at contact, then lands smoothly on his back.
func _pose_bicycle(a: Athlete) -> void:
	var rig: Skeleton3D = a.motion.experimental_skeleton
	if rig == null:
		return
	var hips := rig.find_bone("Hips")
	if hips < 0:
		return
	var phase := clampf(1.0 - a.anim_t / maxf(a.anim_len, 0.01), 0.0, 1.0)
	var fwd := _flat(a.facing).normalized() if _flat(a.facing).length() > 0.01 else Vector3.BACK
	var right := fwd.cross(Vector3.UP).normalized()
	# On this rig ".L" bones are the athlete's anatomical right side and ".R" left.
	var s := 1.0 if a.kick_side >= 0.0 else -1.0
	var kick_sfx := ".L" if s > 0.0 else ".R"
	var sup_sfx := ".R" if s > 0.0 else ".L"
	var rise := smoothstep(0.0, 0.28, phase)
	var strike := smoothstep(0.24, 0.50, phase)
	var land := smoothstep(0.60, 1.0, phase)
	# Pitch backward so back faces the ground and chest faces the sky.
	var tilt := lerpf(0.0, 2.15, smoothstep(0.0, 0.42, phase)) - 0.55 * land
	var lift := 0.92 * rise * (1.0 - smoothstep(0.55, 0.92, phase)) - 0.45 * smoothstep(0.68, 1.0, phase)
	_turn_bone(rig, hips, right, tilt, Vector3.UP * lift)
	# Athletic arch in the upper back while inverted.
	var arch := 0.22 * rise * (1.0 - land)
	_turn(rig, "Spine", right, arch * 0.5)
	_turn(rig, "Chest", right, arch)
	_turn(rig, "Neck", right, -0.35 * rise * (1.0 - land))
	# Scissor support leg: drives up first to launch, drops as the kicking leg whips over.
	var sup_up := 1.25 * smoothstep(0.0, 0.24, phase) * (1.0 - smoothstep(0.24, 0.52, phase)) \
		- 0.25 * strike * (1.0 - land) + 0.55 * land
	var sup_knee := -0.85 * smoothstep(0.0, 0.25, phase) * (1.0 - 0.5 * strike) - 0.45 * land
	_turn(rig, "Thigh" + sup_sfx, right, sup_up)
	_turn(rig, "Shin" + sup_sfx, right, sup_knee)
	# Kicking leg (matching the ball's side): cocks back, then whips straight up over the head.
	var kick_cock := smoothstep(0.0, 0.24, phase) * (1.0 - smoothstep(0.22, 0.42, phase))
	var kick_whip := smoothstep(0.24, 0.50, phase)
	var kick_relax := smoothstep(0.62, 1.0, phase)
	var kick_thigh := -0.40 * kick_cock + 1.85 * kick_whip - 1.05 * kick_relax
	var kick_knee := -1.05 * kick_cock - 0.65 * kick_relax
	var kick_foot := -0.45 * kick_whip * (1.0 - kick_relax)
	_turn(rig, "Thigh" + kick_sfx, right, kick_thigh)
	_turn(rig, "Shin" + kick_sfx, right, kick_knee)
	_turn(rig, "Foot" + kick_sfx, right, kick_foot)
	# Arms spread wide for mid-air balance and cushion the landing.
	# ".R" is anatomical left (+fwd abducts left); ".L" is anatomical right (-fwd abducts right).
	var spread := 0.85 * rise * (1.0 - 0.35 * land)
	_turn(rig, "UpperArm.R", fwd, spread)
	_turn(rig, "UpperArm.L", fwd, -spread)
	_turn(rig, "UpperArm.R", right, -0.35 * rise + 0.55 * land)
	_turn(rig, "UpperArm.L", right, -0.35 * rise + 0.55 * land)
	_turn(rig, "Forearm.R", right, 0.45 * rise)
	_turn(rig, "Forearm.L", right, 0.45 * rise)

## Side-volley: leaps into the air, rolls the body sharply sideways away from
## the ball's side, tucks the support leg, and whips the kicking leg horizontally
## across the body through the ball with straight knee and pointed toes.
func _pose_volley(a: Athlete) -> void:
	var rig: Skeleton3D = a.motion.experimental_skeleton
	if rig == null:
		return
	var hips := rig.find_bone("Hips")
	if hips < 0:
		return
	var phase := clampf(1.0 - a.anim_t / maxf(a.anim_len, 0.01), 0.0, 1.0)
	var fwd := _flat(a.facing).normalized() if _flat(a.facing).length() > 0.01 else Vector3.FORWARD
	var right := fwd.cross(Vector3.UP).normalized()
	# +1 = anatomical right leg (".L"), leaning onto left side; -1 = left leg (".R"), leaning right.
	var s := 1.0 if a.kick_side >= 0.0 else -1.0
	var kick_sfx := ".L" if s > 0.0 else ".R"
	var sup_sfx := ".R" if s > 0.0 else ".L"
	var air_env := smoothstep(0.0, 0.26, phase) * (1.0 - smoothstep(0.62, 1.0, phase))
	var cock := smoothstep(0.0, 0.30, phase) * (1.0 - smoothstep(0.30, 0.50, phase))
	var whip := smoothstep(0.30, 0.54, phase) * (1.0 - smoothstep(0.68, 1.0, phase))
	var leap := float(CINEMA.of("voleio").get("salto", 0.55)) + 0.12
	var roll := -1.12 * s * air_env
	var yaw := (-0.38 * cock + 0.42 * whip) * s
	# Roll onto the support side in mid-air so the kicking leg is on top and strikes horizontally.
	_turn_bone(rig, hips, fwd, roll, Vector3.UP * (leap * air_env))
	var r_up := Vector3.UP.rotated(fwd, roll)
	var r_right := right.rotated(fwd, roll)
	_turn_bone(rig, hips, r_up, yaw)
	_turn(rig, "Spine", r_up, (-0.22 * cock + 0.28 * whip) * s)
	_turn(rig, "Chest", r_up, (-0.28 * cock + 0.35 * whip) * s)
	_turn(rig, "Chest", r_right, 0.18 * air_env)
	# Support leg tucked underneath for counterbalance.
	_turn(rig, "Thigh" + sup_sfx, r_right, 0.55 * air_env)
	_turn(rig, "Shin" + sup_sfx, r_right, -1.15 * air_env)
	# Kicking leg (top leg, matching ball side): cocks back wide, then whips straight across.
	var kick_thigh := -0.90 * cock + 1.45 * whip
	var kick_knee := -1.25 * cock - 0.12 * (1.0 - smoothstep(0.45, 0.54, phase)) * whip
	_turn(rig, "Thigh" + kick_sfx, r_right, kick_thigh)
	_turn(rig, "Thigh" + kick_sfx, fwd, -0.28 * s * cock)
	_turn(rig, "Shin" + kick_sfx, r_right, kick_knee)
	_turn(rig, "Foot" + kick_sfx, r_right, -0.45 * whip)
	# Arms: support arm reaches out/down for counterbalance, kicking-side arm high/back.
	_turn(rig, "UpperArm" + sup_sfx, fwd, 1.05 * s * air_env)
	_turn(rig, "UpperArm" + kick_sfx, fwd, -0.85 * s * air_env)
	_turn(rig, "UpperArm" + kick_sfx, r_right, -0.55 * cock + 0.45 * whip)
	_turn(rig, "Forearm" + sup_sfx, r_right, 0.5 * air_env)
	_turn(rig, "Forearm" + kick_sfx, r_right, 0.65 * air_env)

## Header: leaps forward into the air with legs tucked back, arches the spine
## and neck back like a bow, then snaps the forehead explosively through the ball.
func _pose_header(a: Athlete) -> void:
	var rig: Skeleton3D = a.motion.experimental_skeleton
	if rig == null:
		return
	var hips := rig.find_bone("Hips")
	if hips < 0:
		return
	var phase := clampf(1.0 - a.anim_t / maxf(a.anim_len, 0.01), 0.0, 1.0)
	var fwd := _flat(a.facing).normalized() if _flat(a.facing).length() > 0.01 else Vector3.FORWARD
	var right := fwd.cross(Vector3.UP).normalized()
	var air_env := smoothstep(0.0, 0.28, phase) * (1.0 - smoothstep(0.65, 1.0, phase))
	var cock := smoothstep(0.0, 0.34, phase) * (1.0 - smoothstep(0.34, 0.52, phase))
	var snap := smoothstep(0.36, 0.58, phase) * (1.0 - smoothstep(0.68, 1.0, phase))
	var leap := float(CINEMA.of("voleio").get("salto", 0.55))
	# Forward athletic lean in mid-air.
	_turn_bone(rig, hips, right, -0.42 * air_env - 0.18 * snap, Vector3.UP * (leap * air_env))
	# Back-arch wind-up -> violent forward snap through the ball.
	var bend := 0.55 * cock - 0.72 * snap
	_turn(rig, "Spine", right, bend * 0.45)
	_turn(rig, "Chest", right, bend * 0.75)
	_turn(rig, "Neck", right, bend * 0.65)
	# Legs trail back with knees bent while airborne.
	for suffix in [".L", ".R"]:
		_turn(rig, "Thigh" + suffix, right, -0.55 * air_env)
		_turn(rig, "Shin" + suffix, right, -1.05 * air_env)
	# Arms pull back like wings on wind-up and drive back-down on snap.
	_turn(rig, "UpperArm.R", fwd, 0.75 * air_env)
	_turn(rig, "UpperArm.L", fwd, -0.75 * air_env)
	_turn(rig, "UpperArm.R", right, -0.65 * cock - 0.85 * snap)
	_turn(rig, "UpperArm.L", right, -0.65 * cock - 0.85 * snap)
	_turn(rig, "Forearm.R", right, 0.55 * air_env)
	_turn(rig, "Forearm.L", right, 0.55 * air_env)

## Superchute strike: extra lean, open balance arm and explosive follow-through
## layered on top of fut_chute for the final Chute do Cometa strike.
func _pose_superchute(a: Athlete) -> void:
	var rig: Skeleton3D = a.motion.experimental_skeleton
	if rig == null:
		return
	var phase := clampf(1.0 - a.anim_t / maxf(a.anim_len, 0.01), 0.0, 1.0)
	var fwd := _flat(a.facing).normalized() if _flat(a.facing).length() > 0.01 else Vector3.FORWARD
	var right := fwd.cross(Vector3.UP).normalized()
	var strike := smoothstep(0.25, 0.55, phase) * (1.0 - smoothstep(0.75, 1.0, phase))
	_turn(rig, "Hips", fwd, -0.32 * strike, Vector3.UP * (0.12 * strike))
	_turn(rig, "Chest", right, 0.18 * strike)
	_turn(rig, "UpperArm.R", fwd, 0.7 * strike)
	_turn(rig, "UpperArm.L", fwd, -0.45 * strike)

func _animate_all(dt: float) -> void:
	for a in athletes:
		if a.motion == null:
			continue
		a.motion.right_ankle_offset = Vector3.ZERO
		a.motion.right_ankle_pitch = 0.0
		a.motion.gait_weight = 0.0
		a.motion.gait_slide = 0.0
		a.motion.lean = 0.0
		# The superchute's keepy-uppies (poses_menu.gd, the menus' juggle).
		var juggling := _juggling(a)
		if juggling:
			POSES.juggle_leg(a.node, a.motion, 1.0, float(cinema.t))
		var carrying := owner_index == a.index and not a.keeper
		if not carrying:
			a.entry_phase_offset = INF
			a.entry_phase_elapsed = 0.0
		# Active gaze toward the ball.
		var to_ball_local := a.node.to_local(ball.position)
		if Vector2(to_ball_local.x, to_ball_local.z).length() > 0.6 and to_ball_local.z > -0.4:
			a.motion.head_turn = clampf(atan2(to_ball_local.x, to_ball_local.z), -0.58, 0.58)
		# Feints are poses on top of the run; acrobatics (bicycle, volley,
		# header) are full-body procedural poses over a clean neutral base.
		var feint := a.anim_t > 0.0 and (a.anim.begins_with("fut_finta_") or a.anim.begins_with("fut_sainha"))
		var acro := a.anim_t > 0.0 and a.anim in ["fut_bicicleta", "fut_voleio", "fut_cabeceio"]
		if acro:
			a.motion.animate("idle", dt, 1.0, true, -1.0, true)
		elif a.anim_t > 0.0 and not feint:
			var phase := clampf(1.0 - a.anim_t / maxf(a.anim_len, 0.01), 0.0, 1.0)
			# Hip-shoulder kinetic chain torsion on kicks & passes: open on windup, whip through contact.
			if a.anim in ["fut_chute", "fut_passe", "fut_superchute"]:
				var open_w := smoothstep(0.0, 0.35, phase) * (1.0 - smoothstep(0.38, 0.60, phase))
				var whip_w := smoothstep(0.35, 0.65, phase) * (1.0 - smoothstep(0.75, 1.0, phase))
				var torque := 1.0 if a.anim != "fut_passe" else 0.55
				a.motion.hips_yaw = (open_w * 0.24 - whip_w * 0.32) * torque
				a.motion.spine_yaw = (open_w * 0.16 - whip_w * 0.18) * torque
				a.motion.chest_yaw = (open_w * 0.22 + whip_w * 0.20) * torque
			if a.parry_point.is_finite() and a.anim in ["fut_defesa_r", "fut_defesa_l"]:
				var contact_blend := 0.7 * (1.0 - smoothstep(0.0, 0.14, phase))
				a.motion.animate(a.anim, dt, 1.0, false, phase, true, Vector2(-1.0, 0.0), false, Vector2(0.0, 1.0), contact_blend)
			else:
				var clip := "fut_chute" if a.anim == "fut_superchute" else a.anim
				a.motion.animate_action(clip, dt, phase, float(MOVES.CONTACT.get(clip, -1.0)))
		elif a.celebration_left > 0.0:
			if a.celebrate_clip == "fut_comemora_joelho":
				var elapsed := celebration_time - a.celebration_left
				var phase := clampf(elapsed / a.motion.clip_length(a.celebrate_clip), 0.0, 1.0)
				a.motion.animate(a.celebrate_clip, dt, 1.0, false, phase, true)
			else:
				a.motion.animate(a.celebrate_clip, dt, 1.0, true, -1.0, true)
		else:
			var flat_v := _flat(a.velocity)
			var speed := flat_v.length()
			# Acceleration / braking forward lean.
			var fwd_spd := flat_v.dot(a.facing)
			var accel := (fwd_spd - a.prev_fwd) / maxf(dt, 0.001)
			a.prev_fwd = fwd_spd
			a.lean_now = lerpf(a.lean_now, clampf(accel * 0.025, -0.14, 0.20), 1.0 - exp(-6.5 * dt))
			a.motion.lean = a.lean_now
			if speed > 0.35:
				var clip := "sprint" if speed > 6.9 else "jog"
				var phase := -1.0
				if carrying:
					# Align the forward foot of the running clip with the ball's touch phase.
					var stride_contact := 0.18 if clip == "sprint" else DRIBBLE_STRIDE_CONTACT
					if clip == "sprint":
						stride_contact -= 0.10 * smoothstep(0.0, 0.18, a.touch) * (1.0 - smoothstep(0.23, 0.48, a.touch))
					phase = a.touch - DRIBBLE_CONTACT_PHASE + stride_contact
					if not is_finite(a.entry_phase_offset):
						var previous_phase: float = a.motion.loop_phase(clip)
						a.entry_phase_offset = wrapf(previous_phase - phase, -0.5, 0.5) if previous_phase >= 0.0 else 0.0
					# Absorb a positive offset slowly so the running cycle keeps moving forward.
					var correction_end := 0.46 if a.entry_phase_offset > 0.0 else 0.16
					phase = fposmod(phase + a.entry_phase_offset * (1.0 - smoothstep(0.05, correction_end, a.entry_phase_elapsed)), 1.0)
					a.entry_phase_elapsed += dt
					if clip == "sprint":
						var reach := smoothstep(0.01, 0.15, a.touch) * (1.0 - smoothstep(0.17, 0.30, a.touch))
						a.motion.right_ankle_offset = Vector3(-0.015, 0.035, 0.065) * reach
						a.motion.right_ankle_pitch = deg_to_rad(-50.0) * reach
				a.motion.animate(clip, dt, clampf(speed / (7.4 if clip == "sprint" else 4.8), 0.55, 1.55), true, phase, true)
			else:
				a.motion.alive = 0.85
				a.motion.animate("idle", dt, 1.0, true, -1.0, true)
			# Keepers wait crouched and wide; outfield players lower near the ball.
			if a.keeper and owner_index != a.index:
				a.motion.apply_basketball_stance(0.9, 0.0, 1.5, 0.05)
			elif owner_index >= 0 and athletes[owner_index].team != a.team and speed < 3.0 \
					and _flat(a.node.position).distance_to(_flat(ball.position)) < 3.0:
				a.motion.apply_basketball_stance(0.6, 0.0, 1.0)
		if juggling and (lan == null or lan.is_host()):
			POSES.juggle_ball(a.node, a.motion, 1.0, ball, BALL_R, float(cinema.t))
		if feint:
			if a.anim.begins_with("fut_sainha"):
				_pose_spin(a)
			else:
				_pose_feint(a)
		if a.anim_t > 0.0:
			match a.anim:
				"fut_bicicleta":
					_pose_bicycle(a)
				"fut_voleio":
					_pose_volley(a)
				"fut_cabeceio":
					_pose_header(a)
				"fut_superchute":
					_pose_superchute(a)
		if a.keeper and a.motion.experimental_skeleton != null:
			if owner_index == a.index and a.pending.is_empty():
				_pose_keeper_hands(a, ball.position, 1.0)
			elif a.anim_t > 0.0 and a.anim.begins_with("fut_defesa") and a.parry_point.is_finite():
				var weight := 1.0 - smoothstep(0.02, 0.16, a.anim_len - a.anim_t)
				if weight > 0.0:
					_pose_keeper_parry(a, weight)
			elif owner_index < 0 and a.stun <= 0.0 and not (a.anim_t > 0.0 and a.anim.begins_with("fut_defesa")) and _in_area(ball.position, a.team):
				var incoming := ball.position - (a.node.position + Vector3.UP * 0.9)
				if ball_velocity.dot(incoming) < 0.0 and incoming.dot(a.facing) > 0.0:
					var reach: float = 1.15 * a.attr.mult("alcance", "bloqueio")
					var weight := 1.0 - smoothstep(reach, reach + 0.55, incoming.length())
					if weight > 0.0:
						_pose_keeper_hands(a, ball.position, weight)
		if chaos and a.keeper:
			_size_hands(a, CHAOS.hands_scale() if _hands_on(a.team) else 1.0)
	var me := athletes[human_index]
	_marker.position = Vector3(me.node.position.x, 0.03, me.node.position.z)
	_marker.rotation.y += dt * 2.0

func _pose_keeper_hands(a: Athlete, ball_center: Vector3, weight: float) -> void:
	var right := a.facing.cross(Vector3.UP).normalized()
	var forward := a.facing.normalized()
	for side in [-1.0, 1.0]:
		# Close the gloves from each side and slightly from below, leaving
		# space in the middle for the ball rather than overlapping palms.
		var normal: Vector3 = (forward * 0.52 - right * side * 0.78 + Vector3.UP * 0.24).normalized()
		var target := ball_center - normal * BALL_R
		var palm: Vector3 = a.motion.palm_surface(side)[0]
		target = palm.lerp(target, weight)
		var fingers := Vector3.UP.slide(normal).normalized()
		var wrist: Vector3 = target - a.motion.palm_offset(side, fingers, normal)
		a.motion.reach_experimental_arm(side, wrist, right * side + Vector3.DOWN, fingers, normal)

func _pose_keeper_parry(a: Athlete, weight: float) -> void:
	if a.anim == "fut_defesa_centro":
		_pose_keeper_hands(a, a.parry_point, weight)
		return
	var right_shoulder: Vector3 = a.motion.experimental_shoulder(1.0)
	var left_shoulder: Vector3 = a.motion.experimental_shoulder(-1.0)
	var side := 1.0 if right_shoulder.distance_squared_to(a.parry_point) < left_shoulder.distance_squared_to(a.parry_point) else -1.0
	var shoulder := right_shoulder if side > 0.0 else left_shoulder
	var normal := shoulder.direction_to(a.parry_point)
	var fingers := Vector3.UP.slide(normal).normalized()
	if fingers.is_zero_approx():
		fingers = a.facing
	var palm: Vector3 = a.motion.palm_surface(side)[0]
	var target := palm.lerp(a.parry_point - normal * BALL_R, weight)
	var wrist: Vector3 = target - a.motion.palm_offset(side, fingers, normal)
	var pole := (shoulder - a.node.position).slide(Vector3.UP).normalized() + Vector3.DOWN
	a.motion.reach_experimental_arm(side, wrist, pole, fingers, normal)


# -------------------------------------------------------------- camera/HUD ---
func _update_camera(dt: float) -> void:
	if _cinema_overlay != null:
		(_cinema_overlay as CINEMA.Overlay).step(dt, not cinema.is_empty() and not _replay_on, GameConfig.reduce_motion)
	if _replay_overlay != null:
		(_replay_overlay as REPLAY.Overlay).step(dt, _replay_on)
	var plain := cinema.is_empty() and not _replay_on
	if _hud_layer != null:
		_hud_layer.visible = plain
	if painel != null:
		painel.visible = plain
	for a in athletes:
		a.tag.visible = plain
	_marker.visible = not _replay_on
	if _replay_camera(dt):
		return
	if _cinema_camera(dt):
		return
	camera.fov = lerpf(camera.fov, 48.0, 1.0 - exp(-dt * 4.0))
	if _cam_cut:
		_cam_cut = false
		camera.position = Vector3.ZERO
		_cam_look = Vector3.ZERO
		camera.fov = 48.0
	# Broadcast camera from the near side, following the ball along and a
	# little across the pitch, leading where it travels.
	var lead := Vector3(ball_velocity.x, 0, 0) * 0.12
	var x := clampf(ball.position.x * 0.85 + lead.x, -10.0, 10.0)
	var z := clampf(ball.position.z * 0.35, -2.5, 2.5)
	var target := Vector3(x, 11.0, 13.5 + z)
	camera.position = camera.position.lerp(target, minf(1.0, dt * 3.0)) if camera.position != Vector3.ZERO else target
	var look := Vector3(camera.position.x, 0, z - 0.6)
	_cam_look = look if _cam_look == Vector3.ZERO else _cam_look.lerp(look, minf(1.0, dt * 6.0))
	camera.look_at(_cam_look)
	_shake = maxf(0.0, _shake - dt)
	if _shake > 0.0 and not GameConfig.reduce_motion:
		camera.h_offset = _rng.randf_range(-1.0, 1.0) * _shake * 0.45
		camera.v_offset = _rng.randf_range(-1.0, 1.0) * _shake * 0.45
	else:
		camera.h_offset = 0.0
		camera.v_offset = 0.0

func _sound(stream: AudioStream, volume_db := 0.0, pitch := 1.0) -> void:
	if SOUNDS.values().has(stream):
		_share("sound", [SOUNDS.find_key(stream), volume_db, pitch])
	if DisplayServer.get_name() == "headless":
		return
	var voice := AudioStreamPlayer.new()
	voice.stream = stream
	voice.volume_db = volume_db
	voice.pitch_scale = pitch * _rng.randf_range(0.96, 1.04)
	voice.bus = "sfx" if AudioServer.get_bus_index("sfx") >= 0 else "Master"
	add_child(voice)
	voice.finished.connect(voice.queue_free)
	voice.play()

func _build_hud() -> void:
	var layer := CanvasLayer.new()
	_hud_layer = layer
	add_child(layer)
	var root := Control.new()
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	layer.add_child(root)
	var board := VISUAL.hud_panel(VISUAL.LINE, 12)
	board.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	board.offset_left = -230
	board.offset_right = 230
	board.offset_top = 14
	root.add_child(board)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 0)
	board.add_child(column)
	_score_label = VISUAL.label("", 34, VISUAL.CREAM, VISUAL.DISPLAY)
	_score_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	column.add_child(_score_label)
	_clock_label = VISUAL.label("", 18, VISUAL.MUTED, VISUAL.NUMBERS)
	_clock_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	column.add_child(_clock_label)
	_message = VISUAL.label("", 82, VISUAL.YELLOW, VISUAL.DISPLAY)
	_message.add_theme_color_override("font_outline_color", VISUAL.NIGHT)
	_message.add_theme_constant_override("outline_size", 18)
	_message.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_message.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_message.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	_message.offset_left = -620
	_message.offset_right = 620
	_message.offset_top = -170
	_message.offset_bottom = -40
	root.add_child(_message)
	# Bars low in the middle; the command card (painel_comandos.gd) has the
	# bottom-left corner.
	var bottom := VISUAL.hud_panel(VISUAL.LINE, 10)
	bottom.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	bottom.offset_left = -141
	bottom.offset_right = 141
	bottom.offset_top = -92
	bottom.offset_bottom = -18
	root.add_child(bottom)
	var bars := VBoxContainer.new()
	bottom.add_child(bars)
	bars.add_child(VISUAL.label("ESTAMINA", 14, VISUAL.MINT, VISUAL.DISPLAY))
	_stamina_bar = ProgressBar.new()
	VISUAL.meter(_stamina_bar, VISUAL.MINT, 10)
	_stamina_bar.max_value = 1.0
	bars.add_child(_stamina_bar)
	_charge_label = VISUAL.label("", 12, VISUAL.CORAL, VISUAL.DISPLAY)
	_charge_label.visible = false
	bars.add_child(_charge_label)
	_charge_bar = ProgressBar.new()
	_charge_fill = VISUAL.meter(_charge_bar, VISUAL.CORAL, 10)
	_charge_bar.max_value = 1.0
	bars.add_child(_charge_bar)
	if chaos:
		_build_chaos_hud(root)
	_build_result(root)

## Futebol Caos: the two powers the followed athlete keeps and its special.
func _build_chaos_hud(root: Control) -> void:
	var panel := VISUAL.hud_panel(VISUAL.LINE, 10)
	panel.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT)
	panel.offset_left = -330
	panel.offset_right = -18
	panel.offset_top = -132
	panel.offset_bottom = -18
	root.add_child(panel)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 3)
	panel.add_child(column)
	column.add_child(VISUAL.label("FUTEBOL CAOS", 14, VISUAL.CORAL, VISUAL.DISPLAY))
	for slot in CHAOS.slots():
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 6)
		column.add_child(row)
		var icon := TextureRect.new()
		icon.custom_minimum_size = Vector2(26, 26)
		icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		row.add_child(icon)
		_power_icons.append(icon)
		var line := VISUAL.label("", 16, VISUAL.CREAM)
		line.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		row.add_child(line)
		_power_labels.append(line)
	_meter_label = VISUAL.label("ESPECIAL", 14, CHAOS_FX.SPECIAL_COLOR, VISUAL.DISPLAY)
	column.add_child(_meter_label)
	_meter_bar = ProgressBar.new()
	VISUAL.meter(_meter_bar, CHAOS_FX.SPECIAL_COLOR, 10)
	_meter_bar.max_value = CHAOS.meter_max()
	column.add_child(_meter_bar)

func _update_chaos_hud() -> void:
	if _meter_bar == null:
		return
	var me := athletes[human_index]
	for slot in _power_labels.size():
		var key := KEYS.fill("futebol", "{poder%d}" % (slot + 1))
		var label := _power_labels[slot]
		if slot < me.powers.size():
			var power := String(me.powers[slot])
			label.text = "[%s]  %s" % [key, CHAOS.NAMES[power]]
			label.add_theme_color_override("font_color", CHAOS_FX.COLORS[power])
			_power_icons[slot].texture = CHAOS_FX.ICONS[power]
		else:
			label.text = "[%s]  —" % key
			label.add_theme_color_override("font_color", VISUAL.MUTED)
			_power_icons[slot].texture = null
	_meter_bar.value = me.meter
	var full := CHAOS.meter_full(me.meter)
	_meter_label.text = "ESPECIAL PRONTO  [%s]" % KEYS.fill("futebol", "{especial}") if full else "ESPECIAL  %d%%" % roundi(me.meter / CHAOS.meter_max() * 100.0)
	_meter_bar.modulate = Color.WHITE.lerp(VISUAL.YELLOW, 0.5 + 0.5 * sin(_clock * 10.0)) if full else Color.WHITE

func _update_hud() -> void:
	_score_label.text = "%s  %d  ×  %d  %s" % [TEAM_NAMES[0], score[0], score[1], TEAM_NAMES[1]]
	var seconds := int(ceil(match_seconds))
	_clock_label.text = "GOL DE OURO" if golden_goal else "%02d:%02d" % [seconds / 60, seconds % 60]
	if training:
		_score_label.text = "TREINO  ·  %d %s" % [score[0], "GOL" if score[0] == 1 else "GOLS"]
		_clock_label.text = "%d passes  ·  %d chutes  ·  Esc: pausa" % [int(stats.passes), int(stats.chutes)]
	elif settings.mode == "gols" and not golden_goal:
		_clock_label.text = "%s  ·  %s" % [RULES.goal_line(settings).to_upper(), _clock_label.text]
	_stamina_bar.value = athletes[human_index].stamina
	var charge := float(charges.get(local_seat, -1.0))
	_charge_bar.value = maxf(charge, 0.0)
	_charge_bar.modulate.a = 1.0 if charge >= 0.0 else 0.25
	var tint: Color = VISUAL.CORAL
	_charge_label.visible = charge >= 0.0
	_charge_label.text = "CHUTE"
	# Holding pass fills the bar to the lofted pass (passe.alto_segurar_s).
	var held := float(pass_holds.get(local_seat, -1.0))
	if held >= 0.0 and charge < 0.0 and owner_index == human_index:
		var full := PLAYS.pass_loft(held)
		_charge_bar.value = full
		_charge_bar.modulate.a = 1.0
		tint = VISUAL.CYAN if full >= 1.0 else VISUAL.CREAM
		_charge_label.visible = true
		_charge_label.text = "PASSE ALTO" if full >= 1.0 else "PASSE"
	_charge_fill.bg_color = tint
	_charge_fill.border_color = tint
	_charge_label.add_theme_color_override("font_color", tint)
	_update_chaos_hud()
	_update_command_rows(charge)

## Commands of the moment on the card (painel_comandos.gd): with the ball,
## charging a kick, or chasing it; the Caos powers kept.
func _update_command_rows(charge: float) -> void:
	if painel == null:
		return
	var me := athletes[human_index]
	var rows: Array = [["carrinho", "Carrinho"], ["trocar", "Trocar de jogador"], ["correr", "Correr"]]
	if charge >= 0.0:
		rows = [["chutar", "Solte para chutar" if charge < 1.0 else "Segure: %s!" % CINEMA.TITLES.superchute.capitalize()], ["mover", "Mirar o canto"]]
	elif owner_index == human_index:
		rows = [["chutar", "(Segure) Chutar"], ["passar", "Passar"], ["correr", "Correr"]]
		if chaos and CHAOS.meter_full(me.meter):
			rows.push_front(["especial", "Especial pronto!"])
	if chaos and charge < 0.0:
		for slot in mini(me.powers.size(), 2):
			rows.append(["poder%d" % (slot + 1), "Poder: %s" % CHAOS.NAMES[String(me.powers[slot])]])
	painel.set_rows(rows)

## Tabs of the F1 sheet, by situation.
func _command_tabs() -> Array:
	var tabs: Array = [
		{"title": "Geral", "color": VISUAL.YELLOW, "items": [["mover", "Mover"], ["correr", "Correr"],
			["trocar", "Trocar de jogador"], ["esc", "Pausa e controles"]]},
		{"title": "Com bola", "color": VISUAL.MINT, "items": [["chutar", "Segure: chutar"], ["passar", "Passar"],
			["correr", "Correr"]]},
		{"title": "Sem bola", "color": VISUAL.CORAL, "items": [["carrinho", "Carrinho"], ["trocar", "Trocar de jogador"],
			["correr", "Correr"]]},
	]
	if chaos:
		tabs.append({"title": "Caos", "color": VISUAL.LAVENDER, "items": [["poder1", "Poder 1"], ["poder2", "Poder 2"],
			["especial", "Especial (barra cheia)"]]})
	return tabs

## [param share]: a LAN host shows it on the guests' screens too.
func _show_message(text: String, seconds: float, tint: Color, share := true) -> void:
	# A cinematic has the screen: its own title says it.
	if not cinema.is_empty():
		return
	if share:
		_share("message", [text, seconds, tint])
	_message.text = text
	_message.add_theme_color_override("font_color", tint)
	_message_left = seconds
	_message.visible = true
	_message.pivot_offset = Vector2(700, 55)
	_message.scale = Vector2.ONE * 1.4
	_message.create_tween().tween_property(_message, "scale", Vector2.ONE, 0.2).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)

func _build_result(root: Control) -> void:
	_result = PanelContainer.new()
	_result.add_theme_stylebox_override("panel", VISUAL.surface(VISUAL.PANEL, 22, 24, VISUAL.YELLOW))
	_result.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	_result.offset_left = -260
	_result.offset_right = 260
	_result.offset_top = -150
	_result.offset_bottom = 150
	_result.hide()
	root.add_child(_result)

func _finish() -> void:
	if _finished:
		return
	_finished = true
	state = "over"
	_sound(SOUND_WHISTLE, -4.0, 0.95)
	var mine: int = score[human_team]
	var theirs: int = score[1 - human_team]
	var won := mine > theirs
	if Engine.get_main_loop().root.has_node("GameConfig"):
		match_reward = PROGRESS.finish_match(won, {"sport": "futebol", "mine": mine, "theirs": theirs, "unit": "gols"})
	# The end screen every sport shares (game/ui/recanto/fim_de_partida.gd).
	var again := Callable()
	if lan == null:
		again = func(): get_tree().reload_current_scene()
	elif lan.is_host():
		again = func(): lan.restart_match()
	END_SCREEN.show_end(self, {"sport": "futebol", "outcome": "win" if won else ("draw" if mine == theirs else "loss"),
		"score": "%s  %d × %d  %s" % [TEAM_NAMES[0], score[0], score[1], TEAM_NAMES[1]], "reward": match_reward,
		"again": again, "waiting": lan != null and not lan.is_host(), "back": _back_to_menu})


# ---------------------------------------------------------- pause/presenting ---
func _build_pause_menu() -> void:
	var overlay := CanvasLayer.new()
	overlay.layer = 10
	add_child(overlay)
	pause_menu = PAUSE_SCENE.instantiate() as PauseMenu
	pause_menu.sports_style = true
	pause_menu.sport_label = "FUTEBOL"
	pause_menu.sport_color = VISUAL.YELLOW
	# On LAN the match keeps going for everyone while one person pauses.
	pause_menu.pauses_tree = lan == null
	pause_menu.leave_override = _back_to_menu
	overlay.add_child(pause_menu)
	pause_menu.set_teams_available(false)
	pause_menu.set_controls_text(_controls())
	pause_menu.set_key_sport("futebol", _keys_changed)
	# Keyboard ↔ gamepad: the hints follow the device in use.
	var prompts := get_node_or_null("/root/InputPrompts")
	if prompts != null:
		prompts.device_changed.connect(func(_kind: int): _keys_changed())
	painel = PainelComandos.make(self, "futebol")
	painel.accent = VISUAL.YELLOW
	painel.blocked = func(): return pause_menu.is_open() or presenting or state == "over"
	painel.set_tabs(_command_tabs())

## Back to the menu: after a local match, on the futebol setup page with
## the same choices.
func _back_to_menu() -> void:
	if lan == null:
		GameConfig.set_meta("futebol_return", true)
	GameConfig.goto_scene("res://game/ui/menu.tscn")

## Controls for the pause menu, with the player's keys (menu CONTROLES).
## With the player's keys filled in (teclas_esportes.gd fill).
const CONTROLS_TEXT := "{mover}: mover  •  {correr}: correr\n{passar}: passe (para onde você aponta)  •  {chutar}: chute (segure para carregar, aponte para o canto)\n{carrinho}: carrinho (com a bola: drible)  •  {trocar}: trocar para o jogador mais perto da bola\nCombos depois do drible: {carrinho} de novo = sainha (para trás = elástico)  •  {chutar} = chapéu  •  {passar} = caneta  •  {carrinho} na bola alta = bicicleta\nA bola rebate nas placas e no alambrado. Empate no fim: gol de ouro."

const CHAOS_CONTROLS_TEXT := "\nFUTEBOL CAOS: pegue as caixas do campo (até 2 poderes) · {poder1}: poder 1 · {poder2}: poder 2 · {especial}: especial (com a bola e a barra cheia)\nGol > assistência > carrinho que rouba > chute enchem o especial."

static func controls_text() -> String:
	return KEYS.fill("futebol", CONTROLS_TEXT)

## The pause menu's controls: the Caos keys too in a Caos match.
func _controls() -> String:
	return controls_text() + (KEYS.fill("futebol", CHAOS_CONTROLS_TEXT) if chaos else "")

## Keys changed in the pause menu: hints show the new ones.
func _keys_changed() -> void:
	pause_menu.set_controls_text(_controls())

func _unhandled_input(event: InputEvent) -> void:
	if KEYS.is_pause(event) and state != "over" and not presenting:
		pause_menu.set_open(true)
		get_viewport().set_input_as_handled()

func _present_match() -> void:
	if DisplayServer.get_name() == "headless":
		return
	if training:
		_show_message("TREINO", 1.6, VISUAL.YELLOW)
		return
	presenting = true
	var teams := [{"label": TEAM_NAMES[0], "color": TEAM_COLORS[0], "athletes": []},
		{"label": TEAM_NAMES[1], "color": TEAM_COLORS[1], "athletes": []}]
	for a in athletes:
		var entry := {"look": a.look, "name": a.name, "tag": "VOCÊ" if a.own else ("LAN" if _seat_of(a) >= 0 or a.index in controllers else "CPU"),
			"info": "Goleiro" if a.keeper else ("NV %d" % int(PROGRESS.snapshot().level) if a.own else ""),
			"stats": a.attr.base, "style": ATTR.style_name(String(a.attr.ficha.get("estilo", "")))}
		teams[a.team].athletes.append(entry)
	var details := ["%dx%d" % [team_size, team_size], String(pitch.get("nome", "Arena Recanto")), RULES.goal_line(settings)]
	if lan != null:
		details[1] = "LAN"
	if chaos:
		details.append("Caos")
	var intro := VERSUS.play(self, {"sport": "futebol", "details": details, "teams": teams, "skippable": lan == null})
	await intro.finished
	presenting = false


# --------------------------------------------------------------- LAN guest ---
## Sends an event to the guests when this machine hosts a LAN match.
func _share(kind: String, args: Array) -> void:
	if lan != null and lan.is_host():
		lan.broadcast_event(kind, args)

## An event from the host (sounds, messages, goals, card triggers).
func network_event(kind: String, args: Array) -> void:
	match kind:
		"sound":
			if SOUNDS.has(args[0]):
				_sound(SOUNDS[args[0]], float(args[1]), float(args[2]))
		"message":
			_show_message(String(args[0]), float(args[1]), args[2] as Color, false)
		"goal":
			_crowd_jump = celebration_time
			_shake = 0.45
			_goal_burst(int(args[0]))
		"trigger":
			if int(args[1]) >= 0 and int(args[1]) < athletes.size():
				_on_attribute_trigger(String(args[0]), athletes[int(args[1])])

## A snapshot from the host: the bodies glide to it instead of jumping.
func apply_snapshot(data: Dictionary) -> void:
	var before: Array = athletes.map(func(a): return a.node.position)
	var ball_before := ball.position
	if not NET_STATE.apply(self, data):
		return
	var first := _net_targets.is_empty()
	_net_targets = athletes.map(func(a): return a.node.position)
	_net_ball = ball.position
	if not first:
		for i in athletes.size():
			athletes[i].node.position = before[i]
		ball.position = ball_before
	_refresh_humans()

## A LAN guest's frame: no simulation, only the host's state drawn smoothly.
func _guest_frame(dt: float) -> void:
	_animate_stadium(dt)
	_message_left -= dt
	_message.visible = _message_left > 0.0
	if presenting:
		_animate_all(0.0)
		return
	# The host's replay: played from this machine's own recording.
	if state == "replay" and replays:
		if not _replay_on:
			_replay_begin()
		_replay_t += dt
		_replay_show(minf(_replay_from + _replay_t * float(REPLAY.section().get("ritmo", 0.65)), _recorder.last()))
		_update_camera(dt)
		_update_hud()
		return
	if _replay_on:
		_replay_end()
	var weight := 1.0 - exp(-dt * 20.0)
	for i in mini(_net_targets.size(), athletes.size()):
		var a := athletes[i]
		var target: Vector3 = _net_targets[i]
		a.node.position = a.node.position.lerp(target, weight) if a.node.position.distance_to(target) < 2.5 else target
		a.anim_t = maxf(0.0, a.anim_t - dt)
		a.celebration_left = maxf(0.0, a.celebration_left - dt)
		a.node.rotation.y = atan2(a.facing.x, a.facing.z)
		a.tag.modulate = VISUAL.YELLOW if a.mood == 1 else (VISUAL.MINT if a.mood == 2 else (TEAM_COLORS[a.team] as Color).lightened(0.35))
	if not _net_targets.is_empty():
		ball.position = ball.position.lerp(_net_ball, weight) if ball.position.distance_to(_net_ball) < 3.0 else _net_ball
		var flat := Vector3(ball_velocity.x, 0, ball_velocity.z)
		if flat.length() > 0.1:
			ball.rotate(flat.normalized().cross(Vector3.DOWN).normalized(), flat.length() * dt / BALL_R)
		ball_shadow.position = Vector3(ball.position.x, 0.012, ball.position.z)
		ball_shadow.scale = Vector3.ONE * lerpf(1.0, 0.55, clampf(ball.position.y / 4.0, 0.0, 1.0))
	if owner_index >= 0 and not athletes[owner_index].keeper:
		var carrier := athletes[owner_index]
		carrier.touch += _flat(carrier.velocity).length() * dt / DRIBBLE_STEP_DISTANCE
	_animate_all(dt)
	_replay_record(dt)
	_chaos_visuals()
	_update_camera(dt)
	_step_anime_fx(dt)
	_update_hud()
	if state == "over":
		_finish()
