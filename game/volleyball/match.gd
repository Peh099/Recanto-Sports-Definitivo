extends Node3D
## Volleyball match: phases (serve prep, rally, dead ball, set break),
## human input, bots, touches, blocks, landings and scoring, on top of the
## simulation in game/volleyball/sim/ and the venues in venues/.
## Rules: design/gdd/volei-mecanicas.md · Chaos: design/gdd/volei-caos.md.

const VISUAL := preload("res://game/ui/recanto/recanto_theme.gd")

const CATALOG := preload("res://game/volleyball/catalog.gd")
## The friends' athlete cards, the same in every sport.
const FRIEND_BOTS := preload("res://game/core/bots_amigos.gd")
## Keys of the standard of every sport, changeable in the menu.
const KEYS := preload("res://game/core/teclas_esportes.gd")
const ARENA := preload("res://game/volleyball/venues/arena.gd")
const TABLE := preload("res://game/volleyball/venues/venue_table.gd")
const OUT_FX := preload("res://game/volleyball/venues/out_ball_fx.gd")
const FLIGHT := preload("res://game/volleyball/sim/flight.gd")
const REFEREE := preload("res://game/volleyball/sim/referee.gd")
const BODY := preload("res://game/volleyball/sim/athlete_body.gd")
const CONTACT := preload("res://game/volleyball/sim/contact.gd")
const BOT := preload("res://game/volleyball/sim/volley_bot.gd")
const CHAOS := preload("res://game/volleyball/sim/chaos_rules.gd")
const TUNING := preload("res://game/volleyball/sim/tuning.gd")
const FX := preload("res://game/volleyball/volley_fx.gd")
const VIEW := preload("res://game/volleyball/match_view.gd")
const REPLAY := preload("res://game/volleyball/volley_replay.gd")
const LOOK := preload("res://game/avatar/avatar_look.gd")
const PROPS := preload("res://game/ui/recanto/sports_props.gd")
const KIND := preload("res://game/volleyball/sim/flight.gd").Kind
const COLORS := [VISUAL.MINT, VISUAL.CORAL]
const DT := 1.0 / 120.0

enum Phase { SERVE_PREP, TOSSED, LIVE, DEAD, SET_BREAK, FINISHED }

## One athlete on court.
class Seat:
	var id := 0
	var team := 0
	var name := ""
	var traits: Dictionary = {}
	var body: RefCounted            ## athlete_body.gd
	var node: Node3D
	var motion: RefCounted
	var look: Dictionary = {}
	var controller := "bot"         ## "human" | "bot" | "remote"
	var home := Vector3.ZERO
	var intent: RefCounted          ## athlete_body.gd Intent
	## Pending human/remote touch: kind hint, power, aim, expires at (clock).
	var pending := {}
	var hold := 0.0
	var hold_set := 0.0
	var holding_hit := false
	var holding_set := false
	## The current press already produced a touch (ignore its release).
	var hit_used := false
	var set_used := false
	var energy := 0.0
	var action := ""                ## last animation action
	var action_time := 0.0
	var callouts: Array = []
	## Last contact with the ball, for the animation (hands to the ball):
	## {at: ball centre, kind: flight Kind, clock: rally clock}.
	var contact := {}
	## Athlete card in play (game/core/atributos_atleta.gd Live).
	var attr: RefCounted
	## True when the card drives speed and reach (people; catalog bots keep
	## their own tuned multipliers).
	var carded := false
	var aura_left := 0.0
	## Modo Caos super attack swing, for the animation: {from: rally clock
	## of the press (the wind-up starts), hit: clock of the contact, at:
	## ball centre}. Empty when there is none.
	var power_swing := {}

var seats: Array[Seat] = []
var ball := FLIGHT.new()
var referee := REFEREE.new()
var bots: Array = []
var arena: ARENA
var fx: FX
var view: VIEW
var chaos: CHAOS
var camera: Camera3D
var ball_node: MeshInstance3D
var phase := Phase.SERVE_PREP
var phase_time := 0.0
var map_index := 0
## Modo Caos (settings "chaos"; design/gdd/volei-caos.md), on any venue.
var chaos_mode := false
var team_size := 3
var difficulty := "normal"
var paused := false
var _effects_ready := true
## True while the pre-match presentation is on screen (play is on hold).
var presenting := false
## Command card of the bottom-left corner and its F1 sheet (painel_comandos.gd).
var painel: PainelComandos
const PAUSE_SCENE := preload("res://game/ui/pause_menu.tscn")
const ATTR := preload("res://game/core/atributos_atleta.gd")
var pause_menu: PauseMenu
const VERSUS := preload("res://game/ui/recanto/versus_intro.gd")
const PROGRESS := preload("res://game/core/progresso_atleta.gd")
var local_id := 0
var rng := RandomNumberGenerator.new()
var _accum := 0.0
var _hitstop := 0.0
var _landed := false
## Per team: someone already dived for this ball (bot or person). Until the
## next touch no other bot of that team dives for it (_team_dived).
var _dive_claimed := [false, false]
## Serve spin window (_serve_spin): the server's seat id and seconds left.
var _spin_seat := -1
var _spin_left := 0.0
var _server_ready := 0.0
var _bot_serve: Dictionary = {}
var _block_follow_until := 0.0
var _last_set_time := -10.0
var _last_setter := -1
var _pending_attacker := -1
var _aim := Vector3.ZERO
## Instant replay of spike points (replay section of volei.json).
var replay := REPLAY.new()
var _last_spike_time := -INF
var _last_spike_team := -1
var _replay_window := Vector2.INF
var _ball_visible_live := true
## The venue's "ball out" animation took the ball (it left the arena).
var _ball_taken_out := false
## Tests set this to aim without a real mouse (INF = use the mouse).
var aim_override := Vector3.INF
var half_width := 4.5
var half_length := 9.0
var net_height := 2.2
## Lan session (Phase 5) — null for local matches.
var lan: Node = null
var match_settings: Dictionary = {}
## The settings this match was built from (restart_local plays them again).
var played_settings: Dictionary = {}

func _ready() -> void:
	rng.seed = Time.get_ticks_usec()
	var settings: Dictionary = match_settings if lan != null else (GameConfig.get_meta("recanto_volleyball", {}) if Engine.get_main_loop().root.has_node("GameConfig") else {})
	if Engine.get_main_loop().root.has_node("GameConfig"):
		GameConfig.remove_meta("recanto_volleyball")
	played_settings = settings.duplicate(true)
	map_index = clampi(int(settings.get("map", 0)), 0, TABLE.VENUES.size() - 1)
	chaos_mode = TABLE.chaos(settings)
	team_size = clampi(int(settings.get("team_size", 3)), 1, 3)
	difficulty = String(settings.get("difficulty", "normal"))
	var court: Dictionary = TUNING.get_section("quadra")
	half_width = float(court.meia_largura)
	half_length = float(court.meia_profundidade)
	net_height = float(TUNING.get_section("rede").altura)
	replay.keep = float(TUNING.get_section("replay").grava)
	referee.points_to_win = clampi(int(settings.get("points", 7)), 5, 25)
	referee.sets_to_win = clampi(int(settings.get("sets", 2)), 1, 3)
	referee.team_size = team_size
	arena = ARENA.new()
	add_child(arena)
	arena.build(map_index)
	fx = FX.new()
	add_child(fx)
	fx.clock = func() -> float: return referee.clock
	fx.log_keep = float(TUNING.get_section("replay").grava)
	ball.beach_wind = TABLE.venue(map_index).get("beach_wind", false)
	# Allies and rivals picked on the setup screen ("partner" of older saves).
	var allies: Array = settings.get("allies", [settings.get("partner", CATALOG.RANDOM)])
	_build_seats(allies, settings.get("rivals", []))
	_build_ball()
	for team in 2:
		bots.append(BOT.new(team, difficulty, rng.randi()))
	camera = Camera3D.new()
	add_child(camera)
	camera.fov = 58.0
	camera.make_current()
	var athlete_fill := DirectionalLight3D.new()
	athlete_fill.name = "AthleteFill"
	athlete_fill.light_cull_mask = 2
	athlete_fill.light_color = Color("#f3f5fa")
	athlete_fill.light_energy = 0.14
	athlete_fill.light_specular = 0.0
	athlete_fill.shadow_enabled = false
	camera.add_child(athlete_fill)
	fx.camera = camera
	view = VIEW.new()
	add_child(view)
	view.setup(self)
	_build_pause_menu()
	if chaos_mode:
		chaos = CHAOS.new()
		add_child(chaos)
		chaos.setup(self)
		_effects_ready = false
		_prepare_chaos_effects.call_deferred()
	referee.point_scored.connect(_on_point)
	referee.set_won.connect(func(winner): view.banner("SET " + ("CASA" if winner == 0 else "VISITANTE"), COLORS[winner]))
	referee.match_won.connect(_on_match_won)
	referee.serving_team = rng.randi() % 2
	_start_rally(false)
	if lan == null:
		_present_match.call_deferred()

## The same pause menu as the other sports (game/ui/pause_menu.tscn, sports
## style): continue, settings, how to play, back to menu and exit. It does not
## pause the scene tree: volleyball has its own [member paused] flag, which on
## LAN pauses every machine together (match_view.set_paused opens it there).
func _build_pause_menu() -> void:
	var overlay := CanvasLayer.new()
	overlay.layer = 10
	add_child(overlay)
	pause_menu = PAUSE_SCENE.instantiate() as PauseMenu
	pause_menu.sports_style = true
	pause_menu.sport_label = "VÔLEI"
	pause_menu.sport_color = VISUAL.LAVENDER
	pause_menu.pauses_tree = false
	pause_menu.leave_override = func():
		GameConfig.set_meta("volei_return", true)
		GameConfig.goto_scene("res://game/ui/menu.tscn")
	overlay.add_child(pause_menu)
	pause_menu.set_teams_available(false)
	pause_menu.set_controls_text(controls_text())
	var keys_changed := func():
		pause_menu.set_controls_text(controls_text())
	pause_menu.set_key_sport("volei", keys_changed)
	# Keyboard ↔ gamepad: the hints follow the device in use.
	var prompts := get_node_or_null("/root/InputPrompts")
	if prompts != null:
		prompts.device_changed.connect(func(_kind: int): keys_changed.call())
	pause_menu.opened.connect(func():
		if not paused:
			_set_pause(true))
	pause_menu.closed.connect(func():
		if paused:
			_set_pause(false))
	painel = PainelComandos.make(self, "volei")
	painel.accent = VISUAL.LAVENDER
	painel.blocked = func(): return pause_menu.is_open() or presenting or phase == Phase.FINISHED or replay.playing
	painel.set_tabs(_command_tabs())

## "Como jogar" text of the pause menu, with the player's keys.
func controls_text() -> String:
	return KEYS.fill("volei", "{mover}: mover  •  {correr}: correr  •  {lado}: de lado  •  {pular}: pular\n{tocar}: tocar na bola  •  {mergulhar}: defesa (mergulho ou bloqueio)\n{levantar}: levantar  •  {saque}: sacar  •  1 a 7: chamados para o time\n{camera}: trocar câmera  •  {zoom} ou roda do mouse: zoom" + ("\nModo Caos: {superataque} superataque  •  {superdefesa} superdefesa" if chaos_mode else ""))

## Commands of the moment on the card (painel_comandos.gd): the serve, in
## the air, or on the floor; the Caos supers at a Caos venue.
func _process(_delta: float) -> void:
	if painel == null:
		return
	var me := seat_by_id(local_id)
	if me == null:
		painel.set_rows([])
		return
	var rows: Array
	var serving: bool = phase == Phase.SERVE_PREP and referee.server_of(referee.serving_team) == local_id
	if serving:
		rows = [["tocar", "Lançar e sacar"], ["saque", "Saque rápido"], ["mover", "Posicionar"]]
	elif me.body.airborne:
		rows = [["tocar", "Atacar / tocar"], ["mergulhar", "Bloquear"], ["levantar", "Levantar"]]
	else:
		rows = [["tocar", "(Segure) Tocar na bola"], ["levantar", "Levantar"], ["mergulhar", "Mergulhar"],
			["pular", "(Segure) Pular"], ["correr", "Correr"], ["lado", "Andar de lado"]]
	# The Modo Caos swaps the moving rows for the two supers (F1 has them all).
	if chaos_mode:
		rows = rows.filter(func(r): return r[0] not in ["correr", "lado"])
		rows.append_array([["superataque", "Superataque"], ["superdefesa", "Superdefesa"]])
	painel.set_rows(rows)

## Tabs of the F1 sheet: moving, touching the ball, the camera (and Caos).
func _command_tabs() -> Array:
	var tabs: Array = [
		{"title": "Geral", "color": VISUAL.YELLOW, "items": [["mover", "Mover"], ["correr", "Correr"], ["lado", "Andar de lado"],
			["pular", "Segure: pular"], ["tecla:1", "1 a 7: chamados"], ["esc", "Pausa e controles"]]},
		{"title": "Na bola", "color": VISUAL.LAVENDER, "items": [["tocar", "Segure: tocar / atacar"], ["mergulhar", "Mergulho / bloqueio"],
			["levantar", "Levantar"], ["saque", "Saque rápido"]]},
		{"title": "Câmera", "color": VISUAL.MINT, "items": [["camera", "Trocar câmera"], ["zoom", "Zoom"], ["roda", "Zoom"]]},
	]
	if chaos_mode:
		tabs.append({"title": "Caos", "color": VISUAL.CORAL, "items": [["superataque", "Superataque"], ["superdefesa", "Superdefesa"]]})
	return tabs

## Pauses or resumes the match: locally at once, on LAN for everyone.
func _set_pause(on: bool) -> void:
	if lan != null:
		lan.request_command("pause")
	elif paused != on:
		paused = on
		view.set_paused(on)

## Pre-match presentation (game/ui/recanto/versus_intro.gd), after the Modo
## Caos warm-up. Play stays on hold until it ends; on LAN, lan_session.gd
## calls it on every machine when the match starts and only the host's
## simulation (the one that runs) is held.
func _present_match() -> void:
	if DisplayServer.get_name() == "headless" or presenting:
		return
	presenting = true
	while not _effects_ready:
		await get_tree().process_frame
	var teams := [{"label": "CASA", "color": COLORS[0], "athletes": []},
		{"label": "VISITANTE", "color": COLORS[1], "athletes": []}]
	for seat in seats:
		var athlete := {"look": seat.look, "name": seat.name, "tag": "CPU", "info": "", "stats": seat.attr.base,
			"style": ATTR.style_name(String(seat.attr.ficha.get("estilo", ""))) if seat.carded or FRIEND_BOTS.is_friend(seat.name) else ""}
		if seat.controller == "human" and seat.id == local_id:
			athlete.tag = "VOCÊ"
			athlete.name = VERSUS.player_name() if lan == null else seat.name
			athlete.info = "NV %d" % int(PROGRESS.snapshot().level)
		elif seat.controller == "remote" or seat.controller == "human":
			athlete.tag = "LAN"
		else:
			var words := String(CATALOG.describe(seat.name)) if CATALOG.BOTS.has(seat.name) else ""
			athlete.info = words.left(1).to_upper() + words.substr(1)
		teams[seat.team].athletes.append(athlete)
	var details := ["%dx%d" % [team_size, team_size], String(TABLE.venue(map_index).get("title", "")) + (" · Caos" if chaos_mode else ""),
		"%d pontos" % referee.points_to_win, "%d set%s" % [referee.sets_to_win, "s" if referee.sets_to_win > 1 else ""]]
	if lan != null:
		details.append("LAN")
	var intro := VERSUS.play(self, {"sport": "volei", "details": details, "teams": teams, "skippable": lan == null})
	await intro.finished
	presenting = false

# --- Setup -------------------------------------------------------------------

func _prepare_chaos_effects() -> void:
	var overlay := CanvasLayer.new()
	overlay.layer = 100
	add_child(overlay)
	var shade := ColorRect.new()
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	shade.color = VISUAL.NIGHT
	overlay.add_child(shade)
	var label := Label.new()
	label.text = "PREPARANDO MODO CAOS"
	label.add_theme_font_override("font", VISUAL.DISPLAY)
	label.add_theme_font_size_override("font_size", 28)
	label.add_theme_color_override("font_color", VISUAL.CREAM)
	label.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	shade.add_child(label)
	get_tree().create_timer(12.0).timeout.connect(func():
		if is_instance_valid(overlay) and not _effects_ready:
			push_warning("Preparação visual do modo Caos excedeu o tempo; continuando a partida.")
			overlay.queue_free()
			_effects_ready = true)
	await get_tree().process_frame
	if RenderingServer.get_current_rendering_method() == "gl_compatibility":
		chaos.hazards.weather.prepare(half_width, half_length)
		if is_instance_valid(overlay): overlay.queue_free()
		_effects_ready = true
		return
	await preload("res://game/volleyball/venues/chaos_warmup.gd").run(chaos.hazards, half_width, half_length)
	if is_instance_valid(overlay): overlay.queue_free()
	_effects_ready = true

## Seats for both teams: the human first at home, then the bots picked
## ([param allies] for home, [param rivals] for visitors; the rest drawn).
func _build_seats(allies: Array, rivals: Array) -> void:
	var names: Array = CATALOG.BOTS.keys()
	names.shuffle()
	var lineup := CATALOG.lineup(team_size, allies, rivals, names)
	for team in 2:
		var ring: Array = []
		for slot in team_size:
			var seat := Seat.new()
			seat.id = seats.size()
			seat.team = team
			seat.body = BODY.new()
			seat.body.id = seat.id
			seat.body.team = team
			seat.intent = BODY.Intent.new()
			var look: Dictionary
			if team == 0 and slot == 0:
				seat.controller = "human"
				seat.name = "Você"
				look = LOOK.local_look().duplicate(true)
				look.shirt = COLORS[team]
				if lan == null:
					local_id = seat.id
			else:
				seat.name = String(lineup[team][slot - 1 if team == 0 else slot])
				seat.traits = CATALOG.BOTS[seat.name]
				look = CATALOG.bot_look(seat.name, COLORS[team])
				seat.body.is_bot = true
				seat.body.move_scale = float(seat.traits.get("speed", 1.0))
				seat.body.reach_scale = float(seat.traits.get("reach", 1.0))
				seat.body.endless_stamina = seat.traits.get("endurance", false)
			var humans: Dictionary = match_settings.get("humans", {})
			if humans.has(seat.id):
				var human: Dictionary = humans[seat.id]
				seat.controller = "human" if seat.id == local_id else "remote"
				seat.name = human.name
				seat.traits = {}
				seat.body = BODY.new()
				seat.body.id = seat.id
				seat.body.team = team
				look = LOOK.clean(human.look)
				look.shirt = COLORS[team]
			elif lan != null:
				if team == 0 and slot == 0:
					# The home team's first seat, when the leader sat elsewhere.
					var first := String(match_settings.get("first", ""))
					seat.name = first if CATALOG.BOTS.has(first) and first not in lineup[0] + lineup[1] else String(names[0])
					seat.traits = CATALOG.BOTS[seat.name]
					look = CATALOG.bot_look(seat.name, COLORS[team])
				seat.controller = "bot"
				var lan_lineup: Array = match_settings.get("lineup", [])
				if lan_lineup.size() == team_size * 2:
					seat.name = String(lan_lineup[seat.id])
					seat.traits = CATALOG.BOTS[seat.name]
					look = CATALOG.bot_look(seat.name, COLORS[team])
				seat.body.is_bot = true
				seat.body.move_scale = float(seat.traits.get("speed", 1.0))
				seat.body.reach_scale = float(seat.traits.get("reach", 1.0))
				seat.body.endless_stamina = seat.traits.get("endurance", false)
			seat.look = look
			_attach_attributes(seat)
			seat.node = Node3D.new()
			seat.node.name = "Atleta%d" % seat.id
			add_child(seat.node)
			var avatar := LOOK.attach(seat.node, look)
			if avatar != null:
				seat.motion = avatar.get_meta("motion")
			seats.append(seat)
			ring.append(seat.id)
		referee.rotation[team] = ring

func _build_ball() -> void:
	var sphere := SphereMesh.new()
	sphere.radius = ball.radius()
	sphere.height = ball.radius() * 2.0
	ball_node = MeshInstance3D.new()
	ball_node.mesh = sphere
	ball_node.material_override = PROPS.volleyball_material()
	add_child(ball_node)

func side(team: int) -> float:
	return REFEREE.side_of(team)

func seat_by_id(id: int) -> Seat:
	return seats[id] if id >= 0 and id < seats.size() else null

func team_seats(team: int) -> Array[Seat]:
	var list: Array[Seat] = []
	for s in seats:
		if s.team == team:
			list.append(s)
	return list

## Home spot from the rotation (front row at the net, back row deep).
func _formation() -> void:
	for team in 2:
		var ring: Array = referee.rotation[team]
		var n := ring.size()
		var front := maxi(1, n / 2)
		for i in n:
			var seat := seat_by_id(int(ring[i]))
			var is_front := i < front
			var row_count := front if is_front else n - front
			var row_index := i if is_front else i - front
			var spread := half_width - 1.6
			var x := 0.0 if row_count <= 1 else lerpf(-spread, spread, float(row_index) / float(row_count - 1))
			var z := 1.8 if is_front else 0.65 * half_length
			if n == 1:
				z = 0.45 * half_length
			seat.home = Vector3(x, 0.0, side(team) * z)

# --- Rally flow --------------------------------------------------------------

func _start_rally(rotate: bool) -> void:
	referee.new_rally(rotate)
	_formation()
	for s in seats:
		s.body.position = s.home
		s.body.last_ground_z = s.home.z
		s.body.velocity = Vector3.ZERO
		s.body.facing = Vector3(0, 0, -side(s.team))
		s.body.down = 0.0
		s.body.diving = 0.0
		s.body.blocking = false
		s.body.airborne = false
		s.body.stamina = float(TUNING.get_section("atleta").estamina)
		s.body.burned_out = false
		s.body.jump_cooldown = 0.0
		s.pending.clear()
		s.holding_hit = false
		s.holding_set = false
		s.node.visible = true
	var server := seat_by_id(referee.server_of(referee.serving_team))
	server.body.position = Vector3(0.35 * half_width * side(server.team), 0.0, side(server.team) * (half_length + 0.8))
	server.body.last_ground_z = server.body.position.z
	ball.hold(_hands(server))
	ball_node.visible = true
	_landed = false
	_dive_claimed = [false, false]
	_block_follow_until = 0.0
	_pending_attacker = -1
	_bot_serve = {}
	for b in bots:
		b.reset()
	_last_spike_time = -INF
	_last_spike_team = -1
	_ball_taken_out = false
	_replay_window = Vector2.INF
	replay.clear()
	_server_ready = rng.randf_range(1.0, 2.2) if server.controller != "human" else 0.0
	phase = Phase.SERVE_PREP
	phase_time = 0.0
	if chaos != null:
		chaos.on_new_rally()
	view.whistle()

func _hands(seat: Seat) -> Vector3:
	return seat.body.position + Vector3(0.0, 0.96, 0.0) + seat.body.facing * 0.53

func _physics_process(delta: float) -> void:
	if not _effects_ready:
		return
	if lan != null and not lan.started:
		return
	if presenting:
		view.refresh()
		return
	if paused or phase == Phase.FINISHED:
		view.refresh()
		return
	if lan != null and not lan.is_host():
		view.refresh()
		return
	# Hit-stop: the match holds still for a moment on hard hits. Online the
	# host holds, and the guests (who only draw the host's frames) see it too.
	if _hitstop > 0.0:
		_hitstop = maxf(0.0, _hitstop - delta)
		view.refresh()
		return
	var before := referee.clock
	_accum += delta
	while _accum >= DT:
		_accum -= DT
		_tick(DT)
	view.refresh()
	if referee.clock > before and not replay.playing and (chaos == null or not chaos.blocks_rally()):
		_record_frame()

func _tick(dt: float) -> void:
	if _replay_tick(dt):
		return
	_tick_attributes(dt)
	phase_time += dt
	referee.clock += dt
	_read_human(dt)
	if chaos != null and chaos.blocks_rally():
		chaos.tick(dt)
		_move_bodies(dt)
		return
	match phase:
		Phase.SERVE_PREP: _serve_prep(dt)
		Phase.TOSSED, Phase.LIVE: _rally(dt)
		Phase.DEAD:
			_move_bodies(dt)
			_dead_ball(dt)
			if phase_time >= float(TUNING.get_section("regras").pausa_ponto):
				_start_rally(referee.take_rotation())
		Phase.SET_BREAK:
			_dead_ball(dt)
			if phase_time >= float(TUNING.get_section("regras").pausa_set):
				_switch_sides()
				_start_rally(false)
	if chaos != null:
		chaos.tick(dt)

# --- Replay ------------------------------------------------------------------

## A spike or block by [param s] struck at [param from] (also the chaos super
## attack): a point won from it within replay.janela gets a replay.
func mark_spike(s: Seat, from: Vector3) -> void:
	_last_spike_time = referee.clock
	_last_spike_team = s.team
	replay.focus = from

## Records up to 60 rendered poses per second for the instant replay.
func _record_frame() -> void:
	if phase != Phase.TOSSED and phase != Phase.LIVE and phase != Phase.DEAD and phase != Phase.SET_BREAK:
		return
	if not replay.frames.is_empty() and referee.clock - float(replay.frames.back().t) < 1.0 / 60.0 - 0.0001:
		return
	var poses: Array = []
	for s in seats:
		var pose: Array = view.pose_of(s)
		poses.append({"pos": s.body.position, "facing": s.body.facing, "clip": pose[0], "phase": pose[1], "grounded": pose[2],
			"landing_support": view.landing_support_of(s, pose), "arms": view.arms_of(s), "tilt": Vector2(s.node.rotation.x, s.node.rotation.z), "offset": s.node.position - s.body.position})
	# The ball as drawn (on the hands at a touch), so the replay shows it there.
	replay.record(referee.clock, ball_node.position, poses,
		{"ball_visible": ball_node.visible, "trail": ball.trail, "chaos": chaos.snapshot() if chaos != null else []})

## Runs the replay: starts it once the point has sunk in (replay.espera),
## plays it, and shortens the pause afterwards. True while it owns the tick.
func _replay_tick(dt: float) -> bool:
	var r: Dictionary = TUNING.get_section("replay")
	if replay.playing:
		var before := replay.time()
		replay.advance(dt)
		# Effects of the replayed moment (texts, rings, the crater) again.
		fx.replay(before, replay.time())
		if not replay.playing:
			_end_replay()
		return replay.playing
	if _replay_window != Vector2.INF and (phase == Phase.DEAD or phase == Phase.SET_BREAK) \
			and phase_time >= float(r.espera):
		var window := _replay_window
		_replay_window = Vector2.INF
		if replay.start(window.x, referee.clock, float(r.lento)):
			if chaos != null:
				chaos.begin_replay()
			_ball_visible_live = ball_node.visible
			# Effects from the first replayed frame on play again.
			fx.replay(window.x - 0.001, window.x)
			view.replay_started()
			return true
	return false

func _end_replay() -> void:
	replay.stop()
	if chaos != null:
		chaos.end_replay()
	ball_node.visible = _ball_visible_live
	view.replay_ended()
	# The replay already gave the point its pause: the next rally comes soon.
	var rules: Dictionary = TUNING.get_section("regras")
	var pause := float(rules.pausa_set) if phase == Phase.SET_BREAK else float(rules.pausa_ponto)
	phase_time = maxf(phase_time, pause - 0.6)

func _serve_prep(dt: float) -> void:
	var server := seat_by_id(referee.server_of(referee.serving_team))
	var s: Dictionary = TUNING.get_section("saque")
	# Humans walk the serve zone with the ball in their hands (run-up for
	# the jump serve); bots stand still until they toss.
	_move_bodies(dt, server.id if server.controller == "bot" else -1)
	ball.hold(_hands(server))
	if phase_time >= float(s.relogio):
		referee.fault(server.team, "falta de saque (tempo)")
		return
	if server.controller == "bot":
		if phase_time >= _server_ready:
			_bot_serve = bots[server.team].serve_choice({"id": server.id, "traits": server.traits, "body": server.body}, _world(server.team))
			var toss := float(_bot_serve.toss)
			_toss(server, toss, Vector3.ZERO)
	# Humans toss from input (_read_human).

## Tosses the ball up at [param up] with drift toward [param drift_to].
func _toss(server: Seat, up: float, drift: Vector3) -> void:
	ball.release(Vector3(drift.x, up, drift.z))
	phase = Phase.TOSSED
	phase_time = 0.0
	server.action = "serve"
	server.action_time = 0.0

func _rally(dt: float) -> void:
	_bot_brains(dt)
	_move_bodies(dt)
	_serve_spin(dt)
	var before := ball.position
	ball.step(dt)
	_ball_events(before)
	if phase == Phase.TOSSED:
		var server := seat_by_id(referee.server_of(referee.serving_team))
		if server != null and not server.body.airborne and referee.foot_fault(server.body.position.z):
			referee.fault(server.team, "pé na linha")
			return
		_serve_hit_window()
	_dive_receives()
	_try_pending_touches()
	_bot_touches()
	_blocks()
	_caroms()
	_line_faults()

func _ball_events(before: Vector3) -> void:
	if ball.net_event != "":
		arena.net_hit(ball.net_event_x, ball.net_event_y, ball.net_event_speed)
		if ball.net_event == "antenna":
			view.call_text(Vector3(ball.net_event_x, net_height + 0.6, 0), "antena", VISUAL.YELLOW)
			referee.fault(referee.last_team if referee.last_team >= 0 else referee.serving_team, "antena")
			return
	if signf(before.z) != signf(ball.position.z) and before.z != 0.0 and not ball.frozen:
		if ball.crossed_outside:
			referee.fault(referee.last_team if referee.last_team >= 0 else referee.serving_team, "fora da antena")
			return
		referee.on_cross(REFEREE.team_of_side(ball.position.z))
		if chaos != null:
			chaos.on_cross()
	if referee.is_lost(ball.position):
		_out_effect()
		referee.fault(referee.last_team if referee.last_team >= 0 else referee.serving_team, "bola fora")
		return
	if ball.grounded and not _landed:
		_landed = true
		if phase == Phase.TOSSED:
			referee.fault(referee.serving_team, "falta de saque (quicou)")
			return
		var landed_in := referee.is_in(ball.position, ball.radius())
		view.land_marker(ball.position, landed_in, referee.last_kind == KIND.BLOCK)
		referee.on_land(ball.position, ball.radius())

## After the point the ball keeps its path (base game): it bounces, rolls,
## shakes the net and bounces off the arena's walls until the next serve.
func _dead_ball(dt: float) -> void:
	if ball.frozen:
		return
	ball.step(dt)
	if ball.net_event != "":
		arena.net_hit(ball.net_event_x, ball.net_event_y, ball.net_event_speed)

## Venue animation of a ball leaving the arena (into the sea, off the roof).
func _out_effect() -> void:
	_ball_taken_out = true
	var style := String(TABLE.venue(map_index).out_style)
	var effect := OUT_FX.new()
	add_child(effect)
	effect.play(ball_node, ball.position, ball.velocity, style, TABLE.venue(map_index).floor.lightened(0.35))

func _on_point(winner: int, reason: String) -> void:
	phase = Phase.DEAD
	phase_time = 0.0
	# The ball keeps flying (walls on) unless the venue animation took it.
	ball.frozen = _ball_taken_out
	ball.walls = true
	# Spike or block point: the scoring team won within replay.janela of the play.
	var r: Dictionary = TUNING.get_section("replay")
	if winner == _last_spike_team and referee.clock - _last_spike_time <= float(r.janela):
		_replay_window = Vector2(_last_spike_time - float(r.antes), referee.clock)
	view.point(winner, reason)
	_attributes_on_point(winner)
	if chaos != null:
		chaos.on_point(winner, reason)
	if referee.finished:
		return
	if referee.score[0] == 0 and referee.score[1] == 0 and (referee.sets[0] + referee.sets[1]) > 0:
		phase = Phase.SET_BREAK

# --- Athlete card (game/core/atributos_atleta.gd) ------------------------------

## Gives seat [param seat] its card in play. People use their profile card
## (look.ficha with height and build); catalog bots keep their tuned speed and
## reach, and their play style, the same in every sport
## (game/core/bots_amigos.gd), sets power, technique and stamina.
func _attach_attributes(seat: Seat) -> void:
	seat.carded = seat.controller != "bot"
	var stats: Dictionary
	var card: Dictionary = {}
	if seat.carded:
		stats = ATTR.of_look(seat.look)
		card = seat.look.get("ficha", {})
	else:
		var shaped: Dictionary = seat.look.duplicate()
		if FRIEND_BOTS.is_friend(seat.name):
			card = FRIEND_BOTS.card(seat.name)
			shaped["ficha"] = card
		stats = ATTR.from_multipliers(float(seat.traits.get("speed", 1.0)), float(seat.traits.get("reach", 1.0)), shaped)
	seat.attr = ATTR.live(stats, card)
	seat.attr.triggered.connect(_on_attribute_trigger.bind(seat))

## Every tick: timers, fatigue from stamina, and the card into the body.
func _tick_attributes(dt: float) -> void:
	var full := float(TUNING.get_section("atleta").estamina)
	for s in seats:
		s.attr.tick(dt)
		s.attr.set_stamina(s.body.stamina / maxf(full, 0.01))
		s.body.stamina_scale = s.attr.stamina_cost()
		if s.carded:
			s.body.move_scale = s.attr.mult("velocidade")
			s.body.reach_scale = s.attr.mult("alcance")
			s.body.jump_scale = sqrt(s.attr.mult("alcance"))
		else:
			var base_vel := maxf(ATTR.multiplier(float(s.attr.base.get("velocidade", 5.0))), 0.01)
			var base_alc := maxf(ATTR.multiplier(float(s.attr.base.get("alcance", 5.0))), 0.01)
			s.body.move_scale = float(s.traits.get("speed", 1.0)) * (s.attr.mult("velocidade") / base_vel)
			s.body.reach_scale = float(s.traits.get("reach", 1.0)) * (s.attr.mult("alcance") / base_alc)
			s.body.jump_scale = sqrt(s.attr.mult("alcance"))
		# A glow at the feet while EM CHAMAS or VIRADA lasts.
		if s.attr.on_fire() or s.attr.comeback():
			s.aura_left -= dt
			if s.aura_left <= 0.0:
				s.aura_left = 0.45
				fx.ring(s.body.position, 0.85, VISUAL.CORAL if s.attr.on_fire() else VISUAL.MINT, 0.45)

## Who scored the point (the winning team's last toucher) and the decisive
## moment (a team one point from the set).
func _attributes_on_point(winner: int) -> void:
	var scorer := referee.last_toucher if referee.last_team == winner else -1
	for s in seats:
		if s.team != winner:
			s.attr.team_lost_point()
		elif s.id == scorer:
			s.attr.scored()
		else:
			s.attr.team_won_point()
	var decisive: bool = referee.score[0] >= referee.points_to_win - 1 or referee.score[1] >= referee.points_to_win - 1
	for s in seats:
		s.attr.set_decisive(decisive)

func _on_attribute_trigger(kind: String, s: Seat) -> void:
	var words := {"chamas": ["EM CHAMAS!", VISUAL.CORAL], "virada": ["VIRADA!", VISUAL.MINT], "decisivo": ["DECISIVO!", VISUAL.YELLOW]}
	var entry: Array = words.get(kind, [kind.to_upper(), VISUAL.CREAM])
	fx.text(s.body.position + Vector3.UP * 3.3, String(entry[0]), entry[1], 70, 1.4, 1.8)
	# Your own athlete also gets the big banner across the screen.
	if s.id == local_id:
		view.banner("%s  ·  %s" % [String(entry[0]).trim_suffix("!"), ATTR.specialty_name({"chamas": "mao_quente", "virada": "resiliente", "decisivo": "decisivo"}.get(kind, kind)).to_upper()], entry[1])
	fx.ring(s.body.position, 1.5, entry[1], 0.6)
	fx.burst(s.body.position + Vector3.UP, entry[1], 22, 1.5)

func _on_match_won(winner: int) -> void:
	phase = Phase.FINISHED
	# The reward first: the end screen shows it (and the Olympiad's points).
	var reward := {}
	if Engine.get_main_loop().root.has_node("GameConfig"):
		var progress := load("res://game/core/progresso_atleta.gd")
		if progress != null:
			var own: int = seat_by_id(local_id).team
			reward = progress.finish_match(winner == own, {"sport": "volei", "mine": int(referee.sets[own]),
				"theirs": int(referee.sets[1 - own]), "unit": "sets"})
	view.finish(winner, reward)

## "Jogar de novo" of a local match: the same settings (read once, then cleared
## from GameConfig in _ready) and a fresh scene.
func restart_local() -> void:
	GameConfig.set_meta("recanto_volleyball", played_settings)
	get_tree().reload_current_scene()

func _switch_sides() -> void:
	for s in seats:
		s.team = 1 - s.team
		s.body.team = s.team
	var rot: Array = referee.rotation
	referee.rotation = [rot[1], rot[0]]
	referee.score = [0, 0]
	var swap: Array = referee.sets
	referee.sets = [swap[1], swap[0]]
	referee.serving_team = 1 - referee.serving_team
	bots = [bots[1], bots[0]]
	for t in 2:
		bots[t].team = t

# --- Bodies ------------------------------------------------------------------

func _move_bodies(dt: float, frozen_id := -1) -> void:
	var gravity := float(TUNING.get_section("atleta").gravidade)
	for s in seats:
		if s.id == frozen_id:
			s.body.velocity = Vector3.ZERO
			continue
		if s.controller == "bot":
			_bot_intent(s)
		var was_air: bool = s.body.airborne
		if chaos != null and chaos.drive_dash(s, dt):
			s.action_time += dt
			continue
		if chaos != null:
			chaos.apply_slow(s)
		if ball.beach_wind:
			_beach_slow(s)
		s.body.step(dt, s.intent, gravity)
		# The right-click press is one-shot: drop it once the body has read it.
		if s.controller != "bot":
			s.intent.dive = false
		if s.body.launched_full:
			fx.ring(s.body.position, 1.1, Color(VISUAL.CREAM, 0.7), 0.4)
			if s.body.bam:
				fx.ring(s.body.position, 1.8, VISUAL.YELLOW, 0.5)
				fx.speed_lines(s.body.position + Vector3.UP * 0.4, VISUAL.YELLOW)
		if was_air and not s.body.airborne:
			s.action = "land"
			s.action_time = 0.0
		_keep_off_net(s)
		s.action_time += dt
	# Athletes are solid: nobody runs through a teammate or a rival
	# (atleta.corpo_raio, athlete_body.separate). The push can move a body
	# toward the net, so the net limit is applied again after it.
	var bodies: Array = []
	for s in seats:
		bodies.append(s.body)
	var radius := float(TUNING.get_section("atleta").get("corpo_raio", 0.3))
	# A dive (right click, or a bot's) that runs into a teammate knocks it down.
	for pair in BODY.dive_hits(bodies, radius):
		var hit: Seat = seat_by_id(pair[1].id)
		hit.body.knock_by_dive(pair[0].velocity)
		hit.action = ""
		fx.ring(hit.body.position, 1.0, Color(VISUAL.CORAL, 0.8), 0.35)
		fx.text(hit.body.position + Vector3.UP * 2.0, "derrubou!", VISUAL.CORAL, 36)
	BODY.separate(bodies, radius)
	for s in seats:
		if not s.body.chaos_dash:
			_keep_off_net(s)

## Keeps seat [param s] on its side of the net: nobody passes under it.
func _keep_off_net(s: Seat) -> void:
	var limit := float(TUNING.get_section("quadra").rede_corpo)
	if side(s.team) * s.body.position.z < limit:
		s.body.position.z = side(s.team) * limit

func _beach_slow(s: Seat) -> void:
	var near_line := absf(s.body.position.x) > half_width * 0.78
	s.body.slow_accel = 0.93 if near_line else 0.83
	s.body.slow_speed = 0.98 if near_line else 0.94

# --- Human input -------------------------------------------------------------

func capture_lan_input() -> Dictionary:
	var keys := KEYS.move("volei")
	var raw := Vector2(keys.x, -keys.y)
	var basis := camera.global_basis
	var forward := Vector3(-basis.z.x, 0, -basis.z.z).normalized()
	var right := Vector3(basis.x.x, 0, basis.x.z).normalized()
	var world := right * raw.x + forward * raw.y
	_aim = _mouse_ground()
	return {"move": Vector2(world.x, world.z).limit_length(1.0), "stick": raw.limit_length(1.0),
		"aim": _aim, "sprint": KEYS.held("volei", "correr"),
		"strafe": KEYS.held("volei", "lado"), "jump": KEYS.held("volei", "pular"),
		"block": KEYS.held("volei", "mergulhar"),
		"hit": KEYS.held("volei", "tocar"), "set": KEYS.held("volei", "levantar")}

func _read_human(dt: float) -> void:
	for me in seats:
		if me.controller == "bot":
			continue
		var data: Dictionary = capture_lan_input() if me.id == local_id else lan.input_for(me.id)
		_apply_player_input(me, data, dt)

func _apply_player_input(me: Seat, data: Dictionary, dt: float) -> void:
	me.intent.move = data.get("move", Vector2.ZERO)
	me.intent.stick = data.get("stick", Vector2.ZERO)
	me.intent.sprint = data.get("sprint", false)
	me.intent.strafe = data.get("strafe", false)
	me.intent.jump_held = data.get("jump", false)
	me.intent.aim = data.get("aim", Vector3.ZERO)
	me.intent.lane = me.intent.stick.x
	me.intent.dive_to = _dive_target(me)
	me.intent.block_held = data.get("block", false)
	if phase == Phase.SERVE_PREP and referee.server_of(referee.serving_team) == me.id:
		me.intent.strafe = true
	_human_hold(me, dt, data.get("hit", false), data.get("set", false))

func _mouse_ground() -> Vector3:
	if aim_override != Vector3.INF:
		return aim_override
	if KEYS.using_pad():
		return _pad_aim()
	var at := get_viewport().get_mouse_position()
	var origin := camera.project_ray_origin(at)
	var dir := camera.project_ray_normal(at)
	var hit: Variant = Plane(Vector3.UP, 0.0).intersects_ray(origin, dir)
	return hit if hit is Vector3 else Vector3.ZERO

## Gamepad aim: a spot on the other side of the net, moved by the right
## stick (left/right across the court, up/down deeper or shorter).
func _pad_aim() -> Vector3:
	var me := seat_by_id(local_id)
	var team: int = me.team if me != null else 0
	var stick := KEYS.stick(JOY_AXIS_RIGHT_X, JOY_AXIS_RIGHT_Y)
	var basis := camera.global_basis
	var right := Vector3(basis.x.x, 0, basis.x.z).normalized()
	var depth := -side(team) * half_length * clampf(0.55 - stick.y * 0.35, 0.15, 0.95)
	var across := right * stick.x * half_width * 0.9
	return Vector3(across.x, 0.0, depth + across.z)

func _human_hold(me: Seat, dt: float, hit_down: bool = false, set_down: bool = false) -> void:
	var t: Dictionary = TUNING.get_section("toque")
	var rate := float(t.carga_ar) if me.body.airborne else 1.0
	if hit_down:
		if not me.holding_hit and not me.hit_used:
			me.holding_hit = true
			me.hold = 0.0
		if me.holding_hit:
			me.hold += dt * rate
			if _contact_while_holding(me, false, me.hold / float(t.carga_max)):
				me.holding_hit = false
				me.hit_used = true
	else:
		if me.holding_hit:
			me.holding_hit = false
			_human_release(me, false, me.hold / float(t.carga_max))
		me.hit_used = false
	if set_down:
		if not me.holding_set and not me.set_used:
			me.holding_set = true
			me.hold_set = 0.0
		if me.holding_set:
			me.hold_set += dt * rate
			if _contact_while_holding(me, true, me.hold_set / float(t.carga_max)):
				me.holding_set = false
				me.set_used = true
	else:
		if me.holding_set:
			me.holding_set = false
			_human_release(me, true, me.hold_set / float(t.carga_max))
		me.set_used = false

## Holding the button winds the touch up: when the ball comes into reach the
## contact happens with the charge built so far. On the ground only a ball on
## its way down is played, so a rising ball (the serve toss) is not hit early.
func _contact_while_holding(me: Seat, setting: bool, charge: float) -> bool:
	if phase != Phase.LIVE and phase != Phase.TOSSED:
		return false
	# In the air holding only winds the attack up; it strikes on release, so
	# releasing at the top of the jump gives the strong (perfect) spike.
	if me.body.airborne:
		return false
	if not me.body.airborne and ball.velocity.y > 0.0:
		return false
	# A grounded pass waits for the ball to drop to arm height, unless it is
	# about to leave the reach before getting there.
	if not setting and not me.body.airborne and ball.position.y > me.body.position.y + 1.6:
		var next := ball.position + ball.velocity * (1.0 / 30.0)
		if me.body.can_reach(next, false, false):
			return false
	# Waiting under the ball with E held never turns into a quick set by
	# accident; a quick set needs releasing E at full charge.
	var held := clampf(charge, 0.0, 0.95 if setting else 1.0)
	me.pending = {"set": setting, "charge": held, "finesse": false, "until": referee.clock + 0.05}
	if _try_seat_touch(me):
		return true
	me.pending.clear()
	return false

func _human_release(me: Seat, setting: bool, charge: float) -> void:
	charge = clampf(charge, 0.0, 1.0)
	var t: Dictionary = TUNING.get_section("toque")
	var finesse := charge * float(t.carga_max) < float(t.leve)
	if phase == Phase.SERVE_PREP and referee.server_of(referee.serving_team) == me.id and not setting:
		if referee.foot_fault(me.body.position.z):
			referee.fault(me.team, "pé na linha")
			return
		if _in_serve_zone(me):
			var plan := toss_plan(me, charge)
			_toss(me, float(plan.up), plan.drift)
		return
	var window := float(t.fila_ar) if me.body.airborne else float(t.fila_chao)
	if setting:
		window = 0.9
	me.pending = {"set": setting, "charge": charge, "finesse": finesse, "until": referee.clock + window}
	if not _try_seat_touch(me):
		pass

## Space, Enter, a left click or A on the gamepad skip the replay.
func _skips_replay(event: InputEvent) -> bool:
	if event is InputEventJoypadButton and event.pressed and event.button_index == JOY_BUTTON_A:
		return true
	if event is InputEventKey and event.pressed and not event.echo:
		return event.physical_keycode in [KEY_SPACE, KEY_ENTER, KEY_KP_ENTER]
	return event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT

func _in_serve_zone(s: Seat) -> bool:
	var sv: Dictionary = TUNING.get_section("saque")
	var depth: float = side(s.team) * s.body.position.z
	return depth > referee.serve_line() - float(sv.zona_tolerancia) and depth <= half_length + float(sv.zona_fundo) \
		and absf(s.body.position.x) <= half_width + float(sv.zona_lado)

func _unhandled_input(event: InputEvent) -> void:
	if not _effects_ready:
		return
	if KEYS.is_pause(event) and not presenting and phase != Phase.FINISHED:
		pause_menu.set_open(true)
		get_viewport().set_input_as_handled()
		return
	if paused:
		return
	if replay.playing and _skips_replay(event):
		if lan != null:
			lan.request_command("skip")
		else:
			_end_replay()
		get_viewport().set_input_as_handled()
		return
	if event is InputEventMouseButton and event.pressed:
		if event.button_index == MOUSE_BUTTON_WHEEL_UP or event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			view.zoom(-1.0 if event.button_index == MOUSE_BUTTON_WHEEL_UP else 1.0)
			get_viewport().set_input_as_handled()
			return
	if KEYS.pressed("volei", "camera", event):
		view.cycle_camera()
		return
	if KEYS.pressed("volei", "zoom", event):
		view.cycle_zoom()
		return
	var me := seat_by_id(local_id)
	if me == null:
		return
	if KEYS.pressed("volei", "mergulhar", event):
		_request_command("dive")
	if KEYS.pressed("volei", "saque", event):
		_request_command("toss")
	elif KEYS.pressed("volei", "superataque", event):
		_request_command("power", 1)
	elif KEYS.pressed("volei", "superdefesa", event):
		_request_command("power", 2)
	elif event is InputEventKey and event.pressed and not event.echo \
			and event.physical_keycode >= KEY_1 and event.physical_keycode <= KEY_7:
		_request_command("callout", int(event.physical_keycode - KEY_1))

func _request_command(kind: String, value := 0) -> void:
	if lan != null:
		lan.request_command(kind, value)
	else:
		apply_lan_command(local_id, kind, value)

func apply_lan_command(id: int, kind: String, value := 0) -> void:
	var me := seat_by_id(id)
	if me == null:
		return
	if kind == "pause":
		paused = not paused
		view.set_paused(paused)
		return
	if paused or phase == Phase.FINISHED:
		return
	if kind == "skip" and replay.playing:
		_end_replay()
		return
	if replay.playing:
		return
	match kind:
		"dive":
			if not me.body.airborne:
				if me.body.jump_meter().charging:
					me.body.cancel_jump_charge()
				me.intent.dive = true
		"toss":
			if phase == Phase.SERVE_PREP and referee.server_of(referee.serving_team) == id:
				if referee.foot_fault(me.body.position.z):
					referee.fault(me.team, "pé na linha")
				elif _in_serve_zone(me):
					_toss(me, float(TUNING.get_section("saque").lancamento_rapido), Vector3.ZERO)
		"power":
			if chaos != null and value in [1, 2]:
				chaos.request_power(me, value, me.intent.aim)
		"callout": view.callout(me, clampi(value, 0, 6))

# --- Touches -----------------------------------------------------------------

func _try_pending_touches() -> void:
	for s in seats:
		if s.pending.is_empty():
			continue
		if referee.clock > float(s.pending.until):
			s.pending.clear()
			continue
		_try_seat_touch(s)

## True while a Modo Caos dash (super defense, counter) has the ball
## reserved: nobody plays it first, the dashing athlete included (its touch
## is the power's, chaos_rules._tick_dash). [param _s] keeps the call sites
## per seat.
func _ball_reserved(_s: Seat) -> bool:
	return chaos != null and chaos.reserved_by() >= 0

## Tries the pending touch of a human/remote seat. True when it happened.
func _try_seat_touch(s: Seat) -> bool:
	if s.pending.is_empty() or ball.frozen and phase != Phase.TOSSED or s.body.chaos_dash or _ball_reserved(s):
		return false
	var setting: bool = s.pending.get("set", false)
	var my_side := REFEREE.team_of_side(ball.position.z) == s.team
	var kind := CONTACT.auto_kind(my_side, s.body.airborne, ball.position.y, s.body.position.y, setting)
	if kind < 0 or kind == KIND.BLOCK:
		return false
	var attacking := kind == KIND.SPIKE or kind == KIND.DUMP
	if not s.body.can_reach(ball.position, attacking, kind == KIND.SET):
		return false
	# The queued touch waits while the ball still closes in on the hands
	# (and stays playable), within the queue's own window.
	if _closing_in(s, attacking, kind == KIND.SET) and referee.clock + 2.0 * DT <= float(s.pending.until):
		return false
	var charge := float(s.pending.charge)
	var finesse: bool = s.pending.finesse
	s.pending.clear()
	var target: Vector3 = s.intent.aim
	return _do_touch(s, kind, charge, target, {"finesse": finesse, "stick": s.intent.stick})

## True while the ball still gets closer to seat [param s]'s chest over the
## next ticks (toque.aproximar s) and stays playable there: the touch can
## wait for the closest point.
func _closing_in(s: Seat, attacking: bool, setting: bool) -> bool:
	var ahead := float(TUNING.get_section("toque").aproximar)
	var now := ball.position.distance_to(s.body.chest())
	var later := ball.position + ball.velocity * ahead + Vector3.DOWN * 0.5 * ball.gravity() * ahead * ahead
	var body_now: Vector3 = s.body.position
	s.body.position += s.body.velocity * ahead
	var closer: bool = later.distance_to(s.body.chest()) < now - 0.02
	var keeps: bool = s.body.can_reach(later, attacking, setting)
	s.body.position = body_now
	return closer and keeps

## Applies a touch. Returns true when the ball was played.
func _do_touch(s: Seat, kind: int, charge: float, target: Vector3, options := {}) -> bool:
	var is_serve := phase == Phase.TOSSED and referee.server_of(referee.serving_team) == s.id
	# Spike lock: airborne players cannot touch; grounded ones only bump.
	if ball.spike_lock > 0.0 and not is_serve and REFEREE.team_of_side(ball.position.z) == s.team:
		if s.body.airborne:
			return false
		kind = KIND.BUMP
	if referee.team_locked(s.id, s.team) and not is_serve:
		return false
	var above_net: bool = s.body.airborne and ball.position.y > net_height
	var fault := "" if is_serve else referee.check_touch(s.id, s.team, kind, above_net, team_size == 1)
	if fault != "":
		referee.fault(s.team, fault)
		return true
	# Any touch ends the serve's spin window (a serve opens a new one below).
	_spin_left = 0.0
	# A new ball: either team may dive for it again.
	_dive_claimed = [false, false]
	var t: Dictionary = TUNING.get_section("toque")
	var touch_number := (referee.touches + 1) if referee.touch_team == s.team else 1
	var from := ball.position
	var power := charge
	var launch := {}
	var stick: Vector2 = options.get("stick", Vector2.ZERO)
	launch.stick_y = stick.y * -side(s.team) if stick != Vector2.ZERO else 0.0
	# Fair net clearance: only chaos touches get auto-cleared over the tape.
	launch.clear = options.get("chaos", false)
	if s.body.airborne and stick.x != 0.0:
		launch.curve = -stick.x * float(TUNING.get_section("bola").curva) * -side(s.team)
	if is_serve:
		_serve_touch(s, charge, target, stick)
		return true
	match kind:
		KIND.BUMP:
			power = CONTACT.receive_quality(Vector2(s.body.velocity.x, s.body.velocity.z).length(), s.body.max_speed(),
				ball.velocity.length(), s.intent.strafe, s.body.diving > 0.0 or s.body.down > 0.0)
			# Technique (and Defensor nato) cleans up the pass; low técnica scatters placement.
			power = clampf(power * s.attr.mult("tecnica", "recepcao"), 0.0, 1.0)
			var bump_deficit: float = s.attr.deficit("recepcao")
			if bump_deficit > 0.0:
				var bump_err: float = 0.55 * bump_deficit
				target += Vector3(rng.randf_range(-bump_err, bump_err), 0.0, rng.randf_range(-bump_err, bump_err))
			var kick: bool = ball.position.y - s.body.position.y < float(t.chute) and s.body.airborne
			if kick:
				power = 0.2
			s.body.velocity *= 1.0 - float(t.planta) * clampf(ball.velocity.length() / 18.0, 0.0, 1.0)
			s.action = _receive_clip(s, from, kick)
		KIND.SET:
			var quick := charge >= 0.99 and target.distance_to(s.body.position) >= 1.0
			var tower := charge >= 0.99 and target.distance_to(s.body.position) < 1.0
			launch.quick = quick
			launch.tower = tower
			launch.finesse = options.get("finesse", false)
			if options.has("set_time"):
				launch.set_time = options.set_time
				launch.arrive = options.get("arrive", 3.5)
			var set_deficit: float = s.attr.deficit()
			if set_deficit > 0.0:
				var set_err: float = 0.55 * set_deficit
				target += Vector3(rng.randf_range(-set_err, set_err), 0.0, rng.randf_range(-set_err, set_err))
			target = _own_side(s.team, target)
			# Setter dump: airborne in the front third pushing at the net.
			if s.body.airborne and side(s.team) * s.body.position.z <= half_length / 3.0 + float(t.segunda_terco) \
					and stick.y * 1.0 > float(t.segunda_empurra):
				kind = KIND.DUMP
				target = _opp_side(s.team, target)
			else:
				_last_set_time = referee.clock
				_last_setter = s.id
			var back: bool = Vector3(target.x - s.body.position.x, 0, target.z - s.body.position.z).dot(s.body.facing) < -0.3
			if back:
				s.action = "backset_air" if s.body.airborne else "backset"
			else:
				s.action = "set_air" if s.body.airborne else "set"
		KIND.SPIKE:
			var result := CONTACT.spike_power(charge, s.body.approach_speed, s.body.velocity.y, stick.y > 0.45, touch_number == 3)
			power = float(result[0]) * ATTR.power_scale(s.attr.mult("forca"), 1.25)
			if bool(result[1]):
				fx.ring(from, 1.2, VISUAL.YELLOW, 0.35, -1.0)
				fx.text(from + Vector3.UP * 0.4, "perfeito", VISUAL.YELLOW, 40)
			launch.finesse = options.get("finesse", false)
			var spike_err: float = 0.12 * float(s.attr.spread()) + 0.65 * float(s.attr.deficit())
			target += Vector3(rng.randf_range(-spike_err, spike_err), 0.0, rng.randf_range(-spike_err, spike_err))
			target = _opp_side(s.team, target)
			# Always facing the attack: square to where the spike goes.
			s.body.face_toward(target)
			s.action = "spike"
			mark_spike(s, from)
			if power > 0.65:
				fx.big_spike(from, (target - from), _trail_tint(FLIGHT.trail_for(KIND.SPIKE, power, launch)))
		KIND.DUMP:
			var dump_err: float = 0.10 * float(s.attr.spread()) + 0.45 * float(s.attr.deficit())
			target += Vector3(rng.randf_range(-dump_err, dump_err), 0.0, rng.randf_range(-dump_err, dump_err))
			target = _opp_side(s.team, target)
			s.body.face_toward(target)
			s.action = "spike_light"
	if referee.clock - _last_set_time <= float(t.rapido_janela) and _last_setter != s.id \
			and (kind == KIND.SPIKE or kind == KIND.DUMP):
		fx.text(from + Vector3.UP * 0.6, "rápido!", VISUAL.MINT, 40)
	# Bot personality errors.
	if s.traits.has("set_miss") and (kind == KIND.SET or (kind == KIND.BUMP and touch_number == 2)) \
			and rng.randf() < float(s.traits.set_miss) and not options.get("chaos", false):
		ball.shank(rng)
		fx.text(from + Vector3.UP * 0.5, "espirrou!", VISUAL.YELLOW, 38)
	elif options.get("net_miss", false):
		ball.launch(KIND.SPIKE, from, Vector3(target.x, 0, -side(s.team) * 0.3), 1.0)
		ball.velocity = (Vector3(target.x, net_height - 0.4, 0) - from).normalized() * 28.0
	else:
		ball.launch(kind, from, target, power, launch)
	s.contact = {"at": from, "kind": kind, "clock": referee.clock}
	referee.on_touch(s.id, s.team, kind)
	s.body.touch_lock = float(t.trava_propria)
	s.body.used_touch_this_jump = s.body.airborne
	s.action_time = 0.0
	view.contact_sound(kind, power)
	view.combo(s.team, referee.touches, kind)
	if s.id == local_id:
		if phase == Phase.TOSSED:
			Haptics.pulse(Haptics.Kind.SERVE)
		else:
			match kind:
				KIND.SPIKE, KIND.DUMP: Haptics.pulse(Haptics.Kind.SPIKE, -1, clampf(0.6 + power * 0.4, 0.6, 1.0))
				KIND.BUMP: Haptics.pulse(Haptics.Kind.BUMP)
				KIND.SET: Haptics.pulse(Haptics.Kind.SET)
				_: Haptics.pulse(Haptics.Kind.LIGHT)
	if kind == KIND.SPIKE and power > 0.65 and not launch.get("finesse", false):
		_spike_impact(from, power)
	if chaos != null:
		chaos.on_touch(s, kind, touch_number, options.get("chaos", false))
	if phase == Phase.TOSSED:
		phase = Phase.LIVE
	return true

## Trail color of the touch style [param style] (flight.gd Trail, rastro.cores).
func _trail_tint(style: int) -> Color:
	return preload("res://game/volleyball/ball_trail.gd").tint_for(style, TUNING.get_section("rastro").get("cores", []))

## Hard spike feedback (volei.json impacto): above impacto.forte the match
## holds a short hit-stop with a flash at the hand in the trail color and a
## shake; at impacto.muito_forte the hold and the shake are longer. A lighter
## spike (power > 0.65) keeps the old tiny hold. Online the host holds and
## the guests see it in the frames they get.
func _spike_impact(at: Vector3, power: float) -> void:
	var hit: Dictionary = TUNING.get_section("impacto")
	var hold: Array = hit.get("pausa", [0.1, 0.16])
	var quake: Array = hit.get("tremor", [0.35, 0.55])
	var style := FLIGHT.trail_for(KIND.SPIKE, power)
	if style == FLIGHT.Trail.HUGE:
		fx.impact(at, _trail_tint(style), 2.0)
		fx.shake(float(quake[1]))
		_hitstop = maxf(_hitstop, float(hold[1]))
	elif style == FLIGHT.Trail.STRONG:
		fx.impact(at, _trail_tint(style), 1.0)
		fx.shake(float(quake[0]))
		_hitstop = maxf(_hitstop, float(hold[0]))
	else:
		fx.shake(0.22)
		_hitstop = maxf(_hitstop, 0.045)

## Receive clip by where the ball meets the body (base game): behind,
## to the right or left side, a kick when it was played off the feet in the
## air, or the plain forearm pass.
func _receive_clip(s: Seat, at: Vector3, kick: bool) -> String:
	var to := Vector3(at.x - s.body.position.x, 0.0, at.z - s.body.position.z)
	var right: Vector3 = s.body.facing.cross(Vector3.UP)
	var across := to.dot(right)
	if kick:
		return "kick_r" if across >= 0.0 else "kick_l"
	if to.dot(s.body.facing) < -0.25:
		return "recieve_back"
	if absf(across) > 0.45:
		return "recieve_r" if across > 0.0 else "recieve_l"
	return "recieve"

func _serve_touch(s: Seat, charge: float, target: Vector3, stick: Vector2) -> void:
	var sv: Dictionary = TUNING.get_section("saque")
	if referee.foot_fault(s.body.last_ground_z) or (not s.body.airborne and referee.foot_fault(s.body.position.z)):
		referee.fault(s.team, "pé na linha")
		return
	var serve_err: float = 0.14 * float(s.attr.spread()) + 0.70 * float(s.attr.deficit())
	target += Vector3(rng.randf_range(-serve_err, serve_err), 0.0, rng.randf_range(-serve_err, serve_err))
	target = _opp_side(s.team, target)
	var from := ball.position
	var serve_forca := ATTR.power_scale(s.attr.mult("forca", "saque"), 1.25)
	if s.body.airborne:
		s.body.face_toward(target)
		var floater := stick.y < -0.45
		var power: float = CONTACT.serve_power(maxf(charge, 0.35), s.body.approach_speed) * serve_forca
		if floater:
			ball.launch(KIND.SPIKE, from, target, minf(power, float(sv.flutuante_max)), {"floater": true})
		else:
			ball.launch(KIND.SPIKE, from, target, clampf(power, 0.35, 1.45), {"driven": true})
			if power > 0.9:
				fx.big_spike(from, target - from, VISUAL.YELLOW)
		s.action = "spike"
	else:
		ball.launch(KIND.BUMP, from, target, clampf(charge * serve_forca, 0.3, 1.0), {"serve": true})
		s.action = "serve"
	ball.touched_once = true
	# W/A/S/D right after the hit give the serve its spin (_serve_spin).
	_spin_seat = s.id
	_spin_left = float(sv.get("efeito", {}).get("janela", 0.0))
	s.contact = {"at": from, "kind": KIND.SPIKE, "clock": referee.clock,
		"serve": true, "serve_airborne": s.body.airborne}
	referee.on_serve(s.id)
	s.body.touch_lock = 0.12
	s.action_time = 0.0
	view.contact_sound(KIND.SPIKE if s.body.airborne else KIND.BUMP, charge)
	phase = Phase.LIVE

## Serve spin (saque.efeito): for efeito.janela s after a person's serve,
## until someone else touches it or it comes back (a block), W/A/S/D spin it: A/D
## bend it sideways (as seen on screen), W dips it (topspin), S floats it
## (backspin). The spin builds up at efeito.ganho while keys are held and
## then stays for the whole flight (flight.gd spin). Bots serve as before.
func _serve_spin(dt: float) -> void:
	if _spin_left <= 0.0:
		return
	_spin_left -= dt
	var s := seat_by_id(_spin_seat)
	if s == null or s.controller == "bot" or phase != Phase.LIVE or ball.frozen or ball.grounded \
			or side(s.team) * ball.velocity.z > 0.0:
		_spin_left = 0.0
		return
	var move: Vector2 = s.intent.move
	if move.length() < 0.1:
		return
	var e: Dictionary = TUNING.get_section("saque").efeito
	var ahead := move.y * -side(s.team)
	var target := Vector2(move.x * float(e.lado), ahead * (float(e.topspin) if ahead > 0.0 else float(e.backspin)))
	ball.spin = ball.spin.move_toward(target, float(e.ganho) * dt)

## Server reaching the tossed ball: humans hit with their pending touch;
## bots strike at the right moment.
func _serve_hit_window() -> void:
	var server := seat_by_id(referee.server_of(referee.serving_team))
	if server.controller != "bot" or _bot_serve.is_empty():
		if server.controller == "human":
			server.intent.jump_held = server.intent.jump_held
		return
	var jump: bool = _bot_serve.jump
	# Take off so the body peaks as the ball falls to about 2.9 m.
	if jump and not server.body.airborne and ball.velocity.y < 0.0 and ball.time_to_height(2.9) <= 0.45:
		if server.body.spend_jump(0.85):
			server.body.velocity.y = TUNING.pick(TUNING.get_section("atleta").pulo, 1.0) * float(_bot_serve.get("jump_scale", 1.0)) * 0.85
			server.body.airborne = true
			server.body.velocity.z = -side(server.team) * 2.4
	var reach_ok: bool = server.body.can_reach(ball.position, true, false)
	var ready: bool = (jump and server.body.airborne and ball.velocity.y < 0.0) or (not jump and ball.velocity.y < 0.0 and ball.position.y < 1.6)
	if reach_ok and ready and _closing_in(server, true, false):
		return  # strike where the falling toss comes closest to the hand
	if reach_ok and ready:
		var stick := Vector2(0, -1.0 if _bot_serve.floater else 0.0)
		if not server.body.airborne and jump:
			return
		_serve_touch(server, float(_bot_serve.power), _bot_serve.target, stick)

func _own_side(team: int, target: Vector3) -> Vector3:
	target.z = side(team) * clampf(side(team) * target.z, 0.35, half_length + 1.0)
	target.x = clampf(target.x, -half_width - 1.0, half_width + 1.0)
	return target

func _opp_side(team: int, target: Vector3) -> Vector3:
	if side(team) * target.z > 0.0:
		target.z = -side(team) * 5.0
	return target

# --- Bots --------------------------------------------------------------------

func _world(team: int) -> Dictionary:
	var members: Array = []
	var opponents: Array = []
	var attackers: Array = []
	for s in seats:
		var entry := {"id": s.id, "body": s.body, "traits": s.traits, "home": s.home, "human": s.controller != "bot"}
		if s.team == team:
			members.append(entry)
		else:
			opponents.append(entry)
			if s.body.airborne and absf(s.body.position.z) < 4.0:
				attackers.append(s.body.position)
	return {"members": members, "opponents": opponents, "ball": ball, "touches": referee.touches,
		"touch_team": referee.touch_team, "last_toucher": referee.last_toucher, "half_width": half_width,
		"half_length": half_length, "net_height": net_height, "clock": referee.clock, "attackers": attackers,
		"serving": phase == Phase.SERVE_PREP or phase == Phase.TOSSED,
		"rival_spike": referee.last_kind == KIND.SPIKE and referee.last_team != team and not referee.serve_in_air}

func _bot_brains(dt: float) -> void:
	for team in 2:
		bots[team].tick(dt, _world(team))

func _bot_intent(s: Seat) -> void:
	if phase == Phase.SERVE_PREP or phase == Phase.TOSSED:
		s.intent.sprint = false
		s.intent.jump_held = false
		s.intent.dive = false
		s.intent.block_held = false
		s.intent.aim = Vector3(s.body.position.x, 1.5, -side(s.team) * 4.0)
		if s.id == referee.server_of(referee.serving_team):
			s.intent.move = Vector2.ZERO
		else:
			s.intent.move = s.body.arrival_move(s.home)
		return
	var brain = bots[s.team]
	var plan = brain.plans.get(s.id)
	var target: Vector3 = s.home if plan == null else plan.spot
	var to := Vector3(target.x - s.body.position.x, 0, target.z - s.body.position.z)
	s.intent.move = s.body.arrival_move(target)
	s.intent.sprint = plan != null and plan.sprint and to.length() > 1.4
	s.intent.aim = ball.position
	s.intent.jump_held = false
	s.intent.dive = false
	s.intent.dive_to = Vector3.INF
	s.intent.block_held = false
	if plan == null:
		return
	# Dives toward where the ball comes down (not where it is now), timed to
	# meet it there (volley_bot.dive_now).
	# One dive per ball and team: when a teammate (bot or player) is already
	# diving for it, the others run in to support instead of diving too.
	if plan.dive and s.body.is_free() and not s.body.airborne and not _team_dived(s):
		var dive_values: Dictionary = TUNING.get_section("bots").mergulho_defesa
		var dive_to := _dive_target(s)
		var ball_time: float = ball.time_to_height(float(dive_values.altura))
		if dive_to != Vector3.INF and ball_time != INF:
			var dive_gap := Vector2(dive_to.x - s.body.position.x, dive_to.z - s.body.position.z).length()
			if dive_gap > 1.0 and BOT.dive_now(dive_values, dive_gap, ball_time):
				s.intent.dive_to = dive_to
				s.intent.dive = true
				_dive_claimed[s.team] = true
	# A block goes up a beat after the rival hitter (its rise speed down to
	# plan.block_vy), so the hands are high as the spike crosses; a ball
	# already crossing is chased late, as before.
	var hitter_up := false
	if plan.block:
		for rival in seats:
			if rival.team != s.team and rival.body.airborne and absf(rival.body.position.z) < 4.0 \
					and rival.body.velocity.y <= plan.block_vy:
				hitter_up = true
	if plan.block and (hitter_up or (absf(ball.position.z) < 3.5 and ball.velocity.z * side(s.team) > 0.0 and ball.position.y > net_height)):
		_bot_jump(s, float(TUNING.get_section("bots").bloqueio_pulo))
		# One press per jump: the block starts on it and lasts to the landing.
		s.intent.block_held = s.body.airborne
	# A blocking bot keeps its arms up for the whole jump.
	if plan.block and s.body.airborne:
		s.intent.block_held = true

func _bot_jump(s: Seat, charge: float) -> bool:
	if s.body.airborne or not s.body.is_free():
		return false
	if not s.body.spend_jump(charge):
		return false
	var jump: Array = TUNING.get_section("atleta").pulo
	s.body.velocity.y = TUNING.pick(jump, charge * float(bots[s.team]._diff.pulo))
	s.body.airborne = true
	s.body.used_touch_this_jump = false
	return true

func _bot_touches() -> void:
	if phase != Phase.LIVE:
		return
	for s in seats:
		if s.controller != "bot" or not s.body.is_free() or _ball_reserved(s):
			continue
		var brain = bots[s.team]
		var my_side := REFEREE.team_of_side(ball.position.z) == s.team
		if not my_side:
			continue
		var touch_number := (referee.touches + 1) if referee.touch_team == s.team else 1
		if s.id == brain.attacker and touch_number == 3 and not s.body.airborne and s.body.is_free():
			_bot_attack_jump(s, brain)
		# The third touch is the attacker's; a teammate only saves a ball that
		# is about to drop.
		var save := touch_number == 3 and ball.velocity.y < 0.0 and ball.position.y < 1.3
		if s.id != brain.receiver and s.id != brain.attacker and not save:
			continue
		if referee.last_toucher == s.id and referee.touch_team == s.team:
			continue
		var attacking: bool = s.body.airborne
		if not s.body.can_reach(ball.position, attacking, true):
			continue
		# A patient attacker waits for the top of the jump (perfect spike),
		# unless the ball is about to leave its reach.
		if attacking and touch_number == 3 and brain.wait_apex and absf(s.body.velocity.y) >= float(TUNING.get_section("toque").perfeito_vy):
			var later := ball.position + ball.velocity * (2.0 * DT)
			var body_later: Vector3 = s.body.position
			s.body.position += s.body.velocity * (2.0 * DT)
			var keeps: bool = s.body.can_reach(later, true, false)
			s.body.position = body_later
			if keeps:
				continue
		# Played where the ball comes closest to the hands, not at the edge of
		# the reach (the animation then meets it).
		if _closing_in(s, attacking, true):
			continue
		var choice: Dictionary = brain.touch_choice(touch_number, {"id": s.id, "traits": s.traits, "body": s.body}, _world(s.team))
		var kind := int(choice.kind)
		if kind == KIND.SPIKE and not s.body.airborne:
			kind = KIND.BUMP
			choice.target = _opp_side(s.team, choice.target)
		var opts: Dictionary = choice.get("options", {})
		_do_touch(s, kind, float(choice.power), choice.target, opts)
		return

# --- Blocks and deflections ----------------------------------------------------

func _blocks() -> void:
	if phase != Phase.LIVE or ball.frozen:
		return
	var b: Dictionary = TUNING.get_section("bloqueio")
	for s in seats:
		if not s.body.block_live() or s.body.block_cooldown > 0.0 or _ball_reserved(s):
			continue
		var toward := ball.velocity.z * side(s.team) > 0.0
		var on_side := REFEREE.team_of_side(ball.position.z) == s.team or (absf(ball.position.z) <= float(b.disputa) and ball.position.y > net_height)
		if not toward or not on_side or ball.position.y - ball.radius() < net_height - 0.05:
			continue
		var center: Vector3 = s.body.block_center(-side(s.team))
		var offset := ball.position - center
		# Reach (height, Saltador, Muralha) widens the block.
		if offset.length() > float(b.raio) * s.attr.mult("alcance", "bloqueio") + ball.radius():
			continue
		if referee.last_team == s.team:
			continue
		_block_contact(s, offset)
		return

func _block_contact(s: Seat, offset: Vector3) -> void:
	var b: Dictionary = TUNING.get_section("bloqueio")
	var incoming := ball.velocity
	var attacker := seat_by_id(referee.last_toucher)
	var was_spike := referee.last_kind == KIND.SPIKE
	var facing := Vector3(0, 0, -side(s.team))
	var flat_dir := Vector3(incoming.x, 0, incoming.z).normalized()
	var alignment := (-flat_dir).dot(facing)
	var power := ball.last_power
	var live: float = s.body.block_time - float(b.ativa)
	var center: Vector3 = s.body.block_center(-side(s.team))
	s.body.block_cooldown = float(b.intervalo)
	s.body.end_block()
	s.contact = {"at": ball.position, "kind": KIND.BLOCK, "clock": referee.clock}
	# A very hard spike (impacto.muito_forte) always breaks the block and
	# flattens the blocker, whatever the block timing.
	var crushing := was_spike and FLIGHT.trail_for(KIND.SPIKE, power) == FLIGHT.Trail.HUGE
	if crushing or (was_spike and CONTACT.block_breaks(power, alignment, live, attacker.body.approach_speed if attacker != null else 0.0)):
		ball.power_through()
		var push: Array = TUNING.get_section("impacto").get("derruba", [2.8, 3.6]) if crushing else [2.2, 2.4]
		s.body.knock(Vector3(-incoming.x * 0.15, float(push[0]), side(s.team) * float(push[1])), BODY.knock_time(), true)
		referee.on_touch(s.id, s.team, KIND.BLOCK)
		if crushing:
			fx.text(ball.position + Vector3.UP * 0.5, "derrubou o bloqueio!", _trail_tint(FLIGHT.Trail.HUGE), 48)
			fx.impact(ball.position, _trail_tint(FLIGHT.Trail.HUGE), 1.5)
			fx.shake(0.55)
		else:
			fx.text(ball.position + Vector3.UP * 0.5, "bloqueio quebrado!", VISUAL.CORAL, 44)
			fx.burst(ball.position, VISUAL.MINT, 18, 1.4)
			fx.shake(0.4)
		if s.id == local_id:
			Haptics.pulse(Haptics.Kind.KNOCKDOWN)
		_hitstop = maxf(_hitstop, 0.1 if crushing else 0.05)
		view.crowd("gasp")
		return
	# Late blocks scatter the aim (base game: radius late × atraso_espalha).
	var late := clampf((live - float(b.janela)) / float(b.quebra_atraso), 0.0, 1.0)
	var aim := _block_aim(s)
	if late > 0.0:
		var angle := rng.randf_range(0.0, TAU)
		aim += Vector3(cos(angle), 0.0, sin(angle)) * late * float(b.atraso_espalha)
	var style := ball.block_deflect(center, aim, late, referee.last_kind)
	if style == "stuff":
		fx.text(ball.position + Vector3.UP * 0.4, "toco", VISUAL.YELLOW, 42)
		fx.ring(ball.position, 1.0, VISUAL.YELLOW, 0.35, -1.0)
		fx.shake(0.28)
		_hitstop = maxf(_hitstop, 0.045)
	if s.id == local_id:
		Haptics.pulse(Haptics.Kind.BLOCK)
	referee.on_touch(s.id, s.team, KIND.BLOCK)
	mark_spike(s, ball.position)
	s.action = "block_hit"
	s.action_time = 0.0
	view.contact_sound(KIND.BLOCK, clampf(incoming.length() / 30.0, 0.3, 1.0))
	_block_follow_until = referee.clock + float(b.segue)

## Where a block sends the ball: the human's aim (kept on the other side),
## a bot's open spot 1.5–3.8 m past the net (base game block assist).
func _block_aim(s: Seat) -> Vector3:
	if s.controller == "bot":
		return Vector3(rng.randf_range(-half_width + 0.8, half_width - 0.8), 0.0, -side(s.team) * rng.randf_range(1.5, 3.8))
	var aim := _opp_side(s.team, s.intent.aim)
	aim.y = 0.0
	return aim

## Ball dropping onto an idle grounded player's feet deflects (carom).
func _caroms() -> void:
	if phase != Phase.LIVE or ball.velocity.y >= 0.0 or ball.position.y > 0.55:
		return
	for s in seats:
		if s.body.airborne or not s.body.is_free() or s.body.velocity.length() > 0.5 or _ball_reserved(s):
			continue
		var feet: Vector3 = s.body.position
		if Vector2(ball.position.x - feet.x, ball.position.z - feet.z).length() > 0.6:
			continue
		if referee.last_toucher == s.id:
			continue
		var speed := ball.velocity.length()
		var keep := minf(speed * 0.45, 6.5)
		var angle := rng.randf_range(-0.6, 0.6)
		var dir := Vector3(ball.velocity.x, 0, ball.velocity.z).normalized().rotated(Vector3.UP, angle)
		ball.velocity = dir * keep + Vector3.UP * minf(3.0 + 0.25 * speed, 7.0)
		ball.trail = FLIGHT.Trail.PASS
		if referee.check_touch(s.id, s.team, KIND.CAROM, false, team_size == 1) == "":
			referee.on_touch(s.id, s.team, KIND.CAROM)
		if speed >= 11.0:
			s.body.knock(Vector3.ZERO, BODY.knock_time())
		fx.shake(0.3)
		return

func _line_faults() -> void:
	if phase != Phase.LIVE:
		return
	for s in seats:
		if not s.body.airborne and s.body.down <= 0.0 and referee.line_fault(s.team, s.body.position):
			referee.fault(s.team, "invasão")
			return

# --- Dive (right button on the ground) -----------------------------------------

## Where a dive should go: toward the ball's predicted point at 0.35 m when
## the ball is coming to this athlete's side, else toward the aim (INF).
func _dive_target(s: Seat) -> Vector3:
	if ball.frozen or phase != Phase.LIVE:
		return Vector3.INF
	var coming := REFEREE.team_of_side(ball.position.z) == s.team or ball.velocity.z * side(s.team) > 0.5
	if not coming:
		return Vector3.INF
	var spot := ball.predict_at_height(0.35)
	return Vector3(spot.x, 0.0, spot.z)

## Whether a teammate of [param s] already dived for the ball in play: one
## claimed it this ball (_dive_claimed, cleared on every touch) or is in a
## dive now (a person's right click counts too).
func _team_dived(s: Seat) -> bool:
	if _dive_claimed[s.team]:
		return true
	for other in seats:
		if other != s and other.team == s.team and other.body.diving > 0.0:
			_dive_claimed[s.team] = true
			return true
	return false

## A diving athlete plays the ball automatically when it enters the dive
## reach (a capsule ahead of the body): a bump toward the mouse for humans,
## toward the brain's choice for bots, with receive quality at most 0.35.
func _dive_receives() -> void:
	if phase != Phase.LIVE or ball.frozen:
		return
	var reach: Array = TUNING.get_section("mergulho").alcance
	for s in seats:
		if (s.body.diving <= 0.0 and s.body.down <= 0.0) or s.body.airborne or REFEREE.team_of_side(ball.position.z) != s.team or _ball_reserved(s):
			continue
		if referee.last_toucher == s.id and referee.touch_team == s.team:
			continue
		if s.body.diving <= 0.0 and s.body.on_back:
			continue
		var base: Vector3 = s.body.position + Vector3.UP * 0.4
		var tip: Vector3 = base + s.body.facing * float(reach[0])
		var closest := Geometry3D.get_closest_point_to_segment(ball.position, base, tip)
		if ball.position.distance_to(closest) > float(reach[1]) or ball.position.y > 2.0:
			continue
		var target: Vector3 = s.intent.aim
		if s.controller == "bot":
			var touch_number := (referee.touches + 1) if referee.touch_team == s.team else 1
			target = bots[s.team].touch_choice(mini(touch_number, 2), {"id": s.id, "traits": s.traits, "body": s.body}, _world(s.team)).target
		s.action = "dive"
		_do_touch(s, KIND.BUMP, 0.35, target, {"dive": true})
		return

## Takes off so the attacker reaches the top of a full jump as the set gets
## to its hand: the jump starts when the ball is one rise-time away from the
## hit height, and the run-up carries the body under the hit point.
func _bot_attack_jump(s: Seat, brain) -> void:
	var speed: float = brain.jump_speed()
	var rise: Vector2 = s.body.jump_rise(speed)
	var hit_h: float = brain.attack_height(s.body, ball)
	if hit_h < float(TUNING.get_section("toque").ataque_altura) + 0.4:
		return  # too low to attack: it will be played from the ground
	var t_hit: float = ball.time_to_height(hit_h)
	if t_hit == INF or t_hit > rise.x + DT:
		return
	var at: Vector3 = ball.predict_at_height(hit_h)
	var flat := Vector3(at.x - s.body.position.x, 0.0, at.z - s.body.position.z)
	# Meet the ball a little in front of the chest, on the own side.
	flat -= flat.normalized() * 0.25 if flat.length() > 0.25 else flat
	var air_time := maxf(t_hit, 0.15)
	if flat.length() > s.body.max_speed() * 1.3 * air_time + 0.6:
		return  # cannot get there: let it drop to a save
	if not _bot_jump(s, 1.0):
		return
	var run := flat / air_time
	s.body.velocity.x = run.x
	s.body.velocity.z = run.z
	s.body.approach_speed = run.length()
	# The run-up carries the body, but the attacker faces the net.
	s.body.facing = Vector3(0.0, 0.0, -side(s.team))

# --- Serve toss -----------------------------------------------------------------

## The charged toss of [param server] at [param charge]: rises at
## lerp(saque.lancamento) and drifts so it comes back down to hand height
## over the aimed point (at most saque.deriva_alcance away, never closer
## than saque.deriva_rede to the net). Returns {up, drift}.
func toss_plan(server: Seat, charge: float) -> Dictionary:
	var s: Dictionary = TUNING.get_section("saque")
	var up: float = TUNING.pick(s.lancamento, clampf(charge, 0.0, 1.0))
	var air: float = 2.0 * up / ball.gravity()
	var start := ball.position
	var land := Vector3(server.intent.aim.x, start.y, server.intent.aim.z)
	if side(server.team) * land.z < float(s.deriva_rede):
		land.z = side(server.team) * float(s.deriva_rede)
	var travel := Vector3(land.x - start.x, 0.0, land.z - start.z).limit_length(float(s.deriva_alcance))
	return {"up": up, "drift": travel / air}

## Points of the toss arc for [param charge], from the hand down to the
## floor, for the serve trail.
func toss_preview(server: Seat, charge: float) -> PackedVector3Array:
	var plan := toss_plan(server, charge)
	var g := ball.gravity()
	var start := ball.position
	var velocity := Vector3(plan.drift.x, float(plan.up), plan.drift.z)
	var points := PackedVector3Array()
	var t := 0.0
	while t < 6.0:
		var at := start + velocity * t + Vector3.DOWN * (0.5 * g * t * t)
		if at.y <= ball.radius():
			at.y = ball.radius()
			points.append(at)
			break
		points.append(at)
		t += 0.04
	return points
