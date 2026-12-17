extends Node3D
const PHYSICS := preload("res://game/billiards/physics.gd")
const RULES := preload("res://game/billiards/pool_rules.gd")
const TABLE := preload("res://game/billiards/table.gd")
const MOTION := preload("res://game/billiards/motion.gd")
const LOOK := preload("res://game/avatar/avatar_look.gd")
const FRIENDS := preload("res://game/volleyball/catalog.gd")
const FRIEND_BOTS := preload("res://game/core/bots_amigos.gd")
const ATTR := preload("res://game/core/atributos_atleta.gd")
const BOT_STYLES := ["equilibrado", "velocista", "potencia", "tecnico", "saltador", "defensor"]
const VISUAL := preload("res://game/ui/recanto/recanto_theme.gd")
const GROUP_LOADING := preload("res://game/net/group_loading.gd")
const ATHLETE_PHYSICS := preload("res://game/avatar/athlete_physics.gd")
const COLLIDER := preload("res://game/avatar/body_collider.gd")
const KEYS := preload("res://game/core/teclas_esportes.gd")
const ROOM := preload("res://game/billiards/bar_room.gd")
const PORT := 27648
## Visual resting tilt so the bold number medallions face cleanly toward both
## the first-person and top-down cameras without altering physics spin.
const BALL_DISPLAY_ROT := Quaternion(0.3826834, 0.0, 0.0, 0.9238795)
var physics := PHYSICS.new(true)
var rules := RULES.new()
var settings := {}
var balls: Array[Node3D] = []
var actors: Array[MOTION] = []
var actor_attrs: Array = []
var names: Array[String] = []
var chalk: Array[float] = []
var looks: Array[Dictionary] = []
var _shot_actor := 0
var state := "aim"
var state_time := 0.0
var _position_settled_time := 0.0
var stroke_time := -1.0
var shot_direction := Vector2.UP
var shot_power := 0.45
var shot_spin := Vector2.ZERO
var shot_white := Vector3.ZERO
var angle := -PI*0.5
var power := 0.42
var spin := Vector2.ZERO
var called := 1
var pocket := 0
var bank := false
var placement := PHYSICS.POOL_START
var charging := false
var aim_locked := false
var clock := 0.0
var stable := 0.0
var ai_wait := 0.0
var net_clock := 0.0
var local_slot := 0
var host := true
var network := ""
var peers := {1:0}
var steam_ready: Dictionary = {}
var steam_ready_button: Button
var steam_start_button: Button
var steam_portraits: HBoxContainer
var _steam_portrait_state := 0
var api: SceneMultiplayer
var last_requests := {}
var remote_state := {}
var reward_sent := false
var camera: Camera3D
var camera_mode := 0
## Test-only toggle: lets the local player view their own avatar in third person
## on their own turn and switch back and forth with first person.
var test_third_person := false
var test_orbit_yaw := 0.0
var test_orbit_pitch := 0.42
var test_orbit_dist := 2.40
var board := preload("res://game/billiards/chalkboard.gd").new()
## The bar's interactive objects (jukebox, chairs, dog, ...).
var bar := preload("res://game/billiards/bar_life.gd").new()
var walking_free := false
var _auto_walk_turn := false
var walk_target := Vector3.INF
var walk_sync_time := 0.0
var walk_camera_before := 0
var walk_angle := 0.0
var walk_pitch := 0.22
const WALK_MOUSE_SENSITIVITY := 0.006
const WALK_PITCH_MIN := -0.52
const WALK_PITCH_MAX := 0.98
var walkers := {}
var camera_now := Vector3.ZERO
var camera_initialized := false
var view_actor := -1
var view_pitch := 0.28
var bridge_view := preload("res://game/billiards/bridge_view.gd").new()
var view_cue: Node3D
var view_chalk: MeshInstance3D
var _view_table_solids: Array = []
var _cue_elevation := 0.0
var options_panel: Control
var footer_panel: Control
var power_panel: Control
var tacada_button: Button
var view_button: Button
var test_view_button: Button
var aim_line: MeshInstance3D
var ghost: MeshInstance3D
var score_label: Label
var turn_label: Label
var status_label: Label
var chalk_label: Label
## Command card of the bottom-left corner and its F1 sheet (painel_comandos.gd).
var painel: PainelComandos
## True while the pre-match presentation (versus_intro.gd) is on screen.
var presenting := false
var spin_label: Label
var spin_control: Control
var power_bar: ProgressBar
var chalk_bar: ProgressBar
var ball_picker: OptionButton
var pocket_picker: OptionButton
var bank_toggle: CheckButton
var chalk_button: Button
var shot_button: Button
var place_button: Button
var refuse_button: Button
var accept_break: Button
var repeat_break: Button
var result_panel: PanelContainer
var pause_menu: PauseMenu
var cue_audio: AudioStreamPlayer
var collision_audio: AudioStreamPlayer
var _collision_pool: Array[AudioStreamPlayer] = []
var _collision_cursor := 0
var last_event := 0
var last_shot_events: Array[Dictionary] = []
var paused := false
var power_preset := false
## Olympiad match (game/net/olimpiada_lan.gd, design/olimpiada.md):
## {name: this computer's olympiad id; host also seats: {id: slot} of
## the people, expected: ids of the guests to wait for}. The break waits for
## everyone (or OLIMP_WAIT seconds); a guest takes its slot by name; a missing
## person's slot is played by the CPU under their name.
var olimp: Dictionary = {}
var _olimp_wait := 0.0
const OLIMP_WAIT := 45.0
## True once the match is on (tools/verificar_olimpiada_lan.gd).
var started: bool:
	get: return state != "waiting" and local_slot >= 0

func _ready() -> void:
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	settings = GameConfig.get_meta("sinuca_settings",{}).duplicate(true)
	test_third_person = bool(settings.get("test_third_person", false))
	olimp = settings.get("olimpiada",{})
	network = String(settings.get("network",""))
	host = network != "join"
	# A group / olympiad host sits where the setup put it (either team).
	local_slot = (int(olimp.get("seats", {}).get(String(olimp.get("name", "")), 0)) if not olimp.is_empty() else 0) if host else -1
	peers = {1: maxi(local_slot, 0)}
	rules.setup(int(settings.get("size",1)))
	_build_room()
	_build_actors(rules.team_size*2)
	_build_ui()
	board.name = "Lousa"
	add_child(board)
	bar.name = "VidaDoBar"
	add_child(bar)
	_build_network()
	if not network.is_empty() and not olimp.is_empty():
		GROUP_LOADING.attach(self, "sinuca", func(): return started, _loading_text)
	_prepare_turn()
	if DisplayServer.get_name() != "headless": MusicManager.play("sinuca",0.6)
	# The presentation every sport opens with; on LAN the seats fill as
	# people join, so the room starts straight away.
	if network.is_empty(): _present_match()

func _build_room() -> void:
	TABLE.build(self,physics)
	_view_table_solids = MOTION.view_table_shapes(global_transform)
	for id in physics.balls.size(): balls.append(TABLE.ball(self,id,true))
	var env := WorldEnvironment.new()
	var e := Environment.new()
	e.background_mode = Environment.BG_COLOR
	e.background_color = ROOM.SKY
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color("#b2d1d1")
	e.ambient_light_energy = 0.58
	e.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.environment = e
	add_child(env)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-58,-32,0)
	sun.light_energy = 0.8
	sun.shadow_enabled = true
	add_child(sun)
	bar.setup(self, e, sun)
	camera = Camera3D.new()
	camera.fov = 60
	camera.near = 0.015
	add_child(camera)
	camera.current = true
	aim_line = MeshInstance3D.new()
	add_child(aim_line)
	ghost = MeshInstance3D.new()
	var sphere := SphereMesh.new()
	sphere.radius = PHYSICS.R
	sphere.height = PHYSICS.R*2
	ghost.mesh = sphere
	var gm := TABLE.material(Color(0.5,1,0.8,0.4))
	gm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	ghost.material_override = gm
	add_child(ghost)
	cue_audio = AudioStreamPlayer.new()
	cue_audio.stream = preload("res://game/audio/sfx/sinuca/taco.wav")
	cue_audio.volume_db = -15
	add_child(cue_audio)
	collision_audio = AudioStreamPlayer.new()
	collision_audio.stream = preload("res://game/audio/sfx/sinuca/bolas.wav")
	add_child(collision_audio)
	var bus_name := "sfx" if AudioServer.get_bus_index("sfx") >= 0 else "Master"
	cue_audio.bus = bus_name
	collision_audio.bus = bus_name
	for _i in 6:
		var p := AudioStreamPlayer.new()
		p.stream = collision_audio.stream
		p.bus = bus_name
		add_child(p)
		_collision_pool.append(p)

func _build_actors(count: int) -> void:
	for actor in actors:
		actor.cue.queue_free()
		actor.chalk_mesh.queue_free()
		actor.root.queue_free()
	actors.clear()
	actor_attrs.clear()
	chalk.clear()
	names.clear()
	looks.clear()
	var roster: Array = settings.get("roster",["Você","Luis","Hian","Edinho"])
	for i in count:
		var own := i == maxi(local_slot, 0)
		var title := String(roster[i]) if i < roster.size() else "Luis"
		var tint := VISUAL.CORAL if i%2 == 0 else VISUAL.MINT
		var look := LOOK.local_look() if own else (FRIENDS.bot_look(title,tint) if FRIENDS.BOTS.has(title) else LOOK.bot_look(i,tint))
		var actor := MOTION.new()
		actor.build(self,look,i)
		actors.append(actor)
		# Olympiad: everyone sees the same names (the host's id, not "Você").
		names.append(title if not own or not olimp.is_empty() else "Você")
		looks.append(look)
		chalk.append(0.55)
		actor_attrs.append(_make_actor_attr(i, title, look, own or bool(settings.get("hotseat", false))))
		var tag := Label3D.new()
		tag.name = "Name"
		tag.text = names[i]
		tag.pixel_size = 0.002
		tag.font_size = 48
		tag.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		tag.position.y = 1.32
		tag.modulate = tint
		tag.set_meta("base_tint", tint)
		actor.root.add_child(tag)
	add_child(bridge_view)
	bridge_view.setup(actors[0].cue, looks[0] if not looks.is_empty() else {})
	view_cue = actors[0].cue
	view_chalk = actors[0].chalk_mesh

# --- Athlete card (game/core/atributos_atleta.gd) ------------------------------

func _make_actor_attr(index: int, title: String, look: Dictionary, is_human: bool) -> ATTR.Live:
	var stats: Dictionary
	var card: Dictionary
	if is_human:
		card = look.get("ficha", {})
		stats = ATTR.of_look(look)
	elif FRIEND_BOTS.is_friend(title):
		card = FRIEND_BOTS.card(title)
		stats = FRIEND_BOTS.stats(title)
	else:
		card = {"estilo": BOT_STYLES[(index * 2 + 1) % BOT_STYLES.size()]}
		stats = ATTR.compute(float(look.get("height", 0.0)), float(look.get("weight", 0.0)), card)
	var live := ATTR.live(stats, card)
	live.triggered.connect(_on_attribute_trigger.bind(index))
	return live

func _attr(index: int, stat: String, context := "") -> float:
	return actor_attrs[index].mult(stat, context) if index >= 0 and index < actor_attrs.size() else 1.0

func _tick_attributes(dt: float) -> void:
	for i in mini(actor_attrs.size(), actors.size()):
		var live: ATTR.Live = actor_attrs[i]
		live.tick(dt)
		if i < chalk.size():
			live.set_stamina(chalk[i])
		actors[i].move_scale = live.mult("velocidade")
		var tag := actors[i].root.get_node_or_null("Name") as Label3D
		if tag != null:
			var base_tint: Color = tag.get_meta("base_tint", VISUAL.CORAL if i % 2 == 0 else VISUAL.MINT)
			tag.modulate = VISUAL.YELLOW if live.on_fire() else (VISUAL.MINT if live.comeback() else base_tint)

func _on_attribute_trigger(kind: String, index: int) -> void:
	var words := {"chamas": ["EM CHAMAS!", VISUAL.CORAL], "virada": ["VIRADA!", VISUAL.MINT], "decisivo": ["DECISIVO!", VISUAL.YELLOW]}
	var entry: Array = words.get(kind, [kind.to_upper(), VISUAL.CREAM])
	if index >= 0 and index < actors.size() and DisplayServer.get_name() != "headless":
		var pop := Label3D.new()
		pop.text = String(entry[0])
		pop.font = VISUAL.DISPLAY
		pop.font_size = 76
		pop.outline_size = 18
		pop.modulate = entry[1]
		pop.outline_modulate = VISUAL.NIGHT
		pop.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		pop.no_depth_test = true
		pop.position = Vector3.UP * 2.15
		actors[index].root.add_child(pop)
		var rise := pop.create_tween()
		rise.tween_property(pop, "position:y", 2.65, 1.5).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		rise.parallel().tween_property(pop, "modulate:a", 0.0, 0.45).set_delay(1.05)
		rise.tween_callback(pop.queue_free)
	if index == local_slot or (network.is_empty() and _human(index)):
		var specialty: String = {"chamas": "mao_quente", "virada": "resiliente", "decisivo": "decisivo"}.get(kind, kind)
		rules.message = "%s • %s" % [String(entry[0]).trim_suffix("!"), ATTR.specialty_name(specialty).to_upper()]

func _attributes_after_shot(shooter: int, verdict: Dictionary) -> void:
	var foul := String(verdict.get("foul", ""))
	var rerack := bool(verdict.get("rerack", false))
	var kept := foul.is_empty() and not rerack and rules.turn == shooter and rules.winner < 0
	var shooter_team := shooter % 2
	if kept or rules.winner == shooter_team:
		for i in actor_attrs.size():
			var live: ATTR.Live = actor_attrs[i]
			if i == shooter:
				live.scored()
			elif i % 2 == shooter_team:
				live.team_won_point()
			else:
				live.team_lost_point()
	elif not foul.is_empty() or (rules.winner >= 0 and rules.winner != shooter_team):
		for i in actor_attrs.size():
			var live: ATTR.Live = actor_attrs[i]
			if i % 2 == shooter_team:
				live.team_lost_point()
			else:
				live.team_won_point()
	var decisive := false
	for team in 2:
		if rules.groups[team] >= 0:
			var remaining := 0
			for b in physics.balls:
				if b.live and b.id > 0 and b.id != 8 and rules.group(b.id) == rules.groups[team]:
					remaining += 1
			if remaining == 0:
				decisive = true
	for live: ATTR.Live in actor_attrs:
		live.set_decisive(decisive)

func _column(parent: Node, anchor: int, offset: Vector2, width: float) -> VBoxContainer:
	var panel := PanelContainer.new()
	parent.add_child(panel)
	panel.set_anchors_and_offsets_preset(anchor)
	panel.position += offset
	panel.custom_minimum_size.x = width
	panel.add_theme_stylebox_override("panel",VISUAL.surface(Color(VISUAL.PANEL,0.96),14,16,VISUAL.LINE))
	var column := VBoxContainer.new()
	if anchor == Control.PRESET_TOP_RIGHT:
		panel.set_anchors_and_offsets_preset(Control.PRESET_RIGHT_WIDE)
		panel.offset_left = -width-18
		panel.offset_right = -18
		panel.offset_top = 16
		panel.offset_bottom = -16
		var scroll := ScrollContainer.new()
		scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
		panel.add_child(scroll)
		scroll.add_child(column)
		column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	else: panel.add_child(column)
	return column

func _button(parent: Node, title: String, callback: Callable) -> Button:
	var b := Button.new()
	b.text = title
	VISUAL.button(b,"secondary",VISUAL.MINT)
	b.add_theme_font_size_override("font_size",16)
	b.custom_minimum_size.y = 34
	b.pressed.connect(callback)
	parent.add_child(b)
	return b

func _controls_text() -> String:
	if InputPrompts.using_gamepad():
		return KEYS.fill("sinuca", "Analógico esq.: mirar  •  {andar}: caminhar / voltar à mira  •  {precisao}: ajuste fino\n{tacar}: segurar força e soltar para dar a tacada\n{giz}: passar giz  •  {camera}: trocar visão  •  {recusar}: centralizar efeito\nStart: pausar e trocar controles")
	return KEYS.fill("sinuca", "Arrastar botão dir. ou {esquerda}/{direita}: mirar  •  {andar}: caminhar / voltar à mira\n{mover}: andar no modo caminhada  •  {precisao}: precisão\nBotão esq.: travar/destravar mira  •  Espaço (segurar): força e tacada\n{giz}: passar giz  •  {camera}: visão superior  •  Roda do mouse: ajustar força\nEsc: pausar e trocar controles  •  F1: ver todos os comandos")

func _build_ui() -> void:
	preload("res://game/billiards/hud.gd").build(self)

func _human(actor: int) -> bool:
	return actor in peers.values() if not network.is_empty() else (bool(settings.get("hotseat",false)) or actor == 0)

func _my_turn() -> bool:
	return state == "aim" and rules.winner < 0 and (local_slot == rules.turn if not network.is_empty() else _human(rules.turn))

func _request_shot() -> void:
	if walking_free: return
	if not aim_locked or not _my_turn() or rules.ball_in_hand: return
	var max_spin := PHYSICS.max_spin_offset(_attr(rules.turn, "tecnica"))
	_command({"action":"shot","direction":Vector2.from_angle(angle),"power":power,"spin":spin.limit_length(max_spin),"ball":0,"pocket":-1,"bank":bank})

func _command(data: Dictionary) -> void:
	if not network.is_empty() and not host:
		if local_slot >= 0: request.rpc_id(1,data)
	else:
		_accept_command(rules.turn if network.is_empty() else local_slot,data)

func _accept_command(actor: int, data: Dictionary) -> bool:
	if data.get("action","") == "restart":
		if actor != 0 or rules.winner < 0: return false
		rules = RULES.new()
		rules.setup(actors.size()/2)
		physics.rack()
		state = "aim"
		reward_sent = false
		_prepare_turn()
		return true
	if state == "break_choice" and actor == rules.turn and data.get("action","") in ["break_accept","break_repeat"]:
		if data.action == "break_repeat":
			physics.rack()
			rules.turn = rules.previous_actor
			rules.breaking = true
			rules.ball_in_hand = false
		state = "aim"
		rules.message = "Saída bloqueada repetida" if data.action == "break_repeat" else "Mesa aceita • partida continua"
		_prepare_turn()
		return true
	if actor != rules.turn or state != "aim" or rules.winner >= 0 or physics.moving(): return false
	match data.get("action",""):
		"chalk":
			state = "chalking"
			state_time = 0
			return true
		"place":
			return false
		"refuse":
			if not rules.refuse(): return false
			_prepare_turn()
			return true
		"shot":
			if rules.ball_in_hand or not data.get("direction") is Vector2 or not data.get("spin") is Vector2: return false
			if not data.direction.is_finite() or not data.spin.is_finite() or data.direction.length_squared() < 0.5: return false
			if not (data.get("power") is float or data.get("power") is int) or not is_finite(data.power): return false
			if not rules.begin(physics.balls,int(data.get("ball",0)),int(data.get("pocket",-1)),bool(data.get("bank",false))): return false
			shot_direction = data.direction.normalized()
			shot_power = clampf(data.power,0.02,1)
			shot_spin = data.spin.limit_length(PHYSICS.max_spin_offset(_attr(actor, "tecnica")))
			angle = shot_direction.angle()
			shot_white = _world(physics.balls[0].p)
			state = "positioning"
			state_time = 0
			_position_settled_time = 0.0
			stroke_time = -1
			return true
	return false

func _physics_process(dt: float) -> void:
	if presenting: return
	if pause_menu != null and pause_menu.is_open() and network.is_empty(): return
	clock += dt
	if not host:
		_client_render(dt)
		return
	state_time += dt
	if stroke_time >= 0: stroke_time += dt
	_tick_attributes(dt)
	match state:
		"positioning":
			if actors[rules.turn].stance > 0.96:
				_position_settled_time += dt
				var hold_needed := 0.04 if _human(rules.turn) else 1.35
				if _position_settled_time >= hold_needed:
					state = "stroke"
					state_time = 0
					_position_settled_time = 0.0
					stroke_time = 0
			else:
				_position_settled_time = 0.0
		"chalking":
			if state_time >= 1.2:
				chalk[rules.turn] = 1.0
				state = "aim"
				ai_wait = 0.45
		"stroke":
			if stroke_time >= MOTION.STROKE_CONTACT:
				_shot_actor = rules.turn
				var forca_ctx := "saque" if rules.breaking or shot_power >= 0.8 else ""
				var tec_ctx := "recepcao" if shot_spin.length() > 0.25 or bank else ""
				var tec_mult := _attr(rules.turn, "tecnica", tec_ctx)
				if _view_table_solids.is_empty():
					_view_table_solids = MOTION.view_table_shapes(global_transform)
				var strike_vec := MOTION.view_cue_aim(shot_white, Vector3(shot_direction.x, 0.0, shot_direction.y), _view_table_solids, 2.5, _cue_ball_solids())
				var shot_elev := asin(clampf(-strike_vec.y, 0.0, 0.92))
				var mods := {
					"forca": _attr(rules.turn, "forca", forca_ctx),
					"tecnica": tec_mult,
					"chalk_cost": actor_attrs[rules.turn].stamina_cost() if rules.turn < actor_attrs.size() else 1.0,
					"elevation": shot_elev,
				}
				var strike_dir := shot_direction
				if _human(rules.turn):
					var scatter := PHYSICS.aim_scatter(tec_mult, shot_power)
					if scatter > 0.0001:
						strike_dir = strike_dir.rotated(randf_range(-scatter, scatter))
				var impact := physics.shoot(strike_dir,shot_power,shot_spin,chalk[rules.turn],mods)
				if impact.is_empty():
					state = "aim"
				else:
					chalk[rules.turn] = impact.chalk
					if impact.miscue: rules.message = "Escorregada da ponteira • giz insuficiente para esse efeito"
					state = "rolling"
					stable = 0
					last_event = 0
					cue_audio.play()
					if _human(rules.turn):
						Haptics.pulse(Haptics.Kind.MEDIUM if shot_power > 0.55 else Haptics.Kind.LIGHT, -1, clampf(shot_power, 0.4, 1.0))
		"rolling":
			physics.advance(dt)
			_play_contacts()
			stable = stable+dt if not physics.moving() else 0.0
			if stable >= 0.3: _resolve()
		"aim":
			if not _human(rules.turn): _cpu(dt)
		"waiting":
			if not olimp.is_empty() and network == "host":
				_olimp_wait += dt
				if _olimp_wait > OLIMP_WAIT: _olimp_start()
		"break_choice":
			if not _human(rules.turn): _accept_command(rules.turn,{"action":"break_repeat"})
	if not network.is_empty():
		net_clock += dt
		if net_clock >= 0.05:
			_snap.rpc(_snapshot())
			net_clock = 0

func _prepare_turn() -> void:
	walkers.erase(rules.turn)
	if walking_free and (_walk_slot() == rules.turn or rules.winner >= 0):
		_set_free_walk(false)
	ai_wait = 0.55
	stroke_time = -1
	charging = false
	power_preset = false
	aim_locked = false
	spin = Vector2.ZERO
	bank = false
	if bank_toggle != null: bank_toggle.set_pressed_no_signal(false)
	var targets := rules.legal_targets(physics.balls)
	called = targets[0] if not targets.is_empty() else 7
	placement = physics.balls[0].p if physics.balls[0].live else PHYSICS.POOL_START
	if rules.ball_in_hand and not physics.can_place(placement,rules.kitchen):
		for i in 100:
			var p := PHYSICS.D_CENTER+Vector2(sin(i*2.4),absf(cos(i*2.4)))*minf(0.20,0.012*i)
			if physics.can_place(p,rules.kitchen):
				placement = p
				break
	angle = (physics.balls[called].p-placement).angle()
	_refresh_targets()

func _refresh_targets() -> void:
	return

func _respot(id: int) -> void:
	var candidates: Array[Vector2] = [PHYSICS.FOOT_SPOT]
	for i in 150:
		candidates.append(PHYSICS.FOOT_SPOT+Vector2(0,i*PHYSICS.R*0.25))
		candidates.append(PHYSICS.FOOT_SPOT-Vector2(0,i*PHYSICS.R*0.25))
	for p in candidates:
		var blocked := absf(p.x) > PHYSICS.HALF.x-PHYSICS.R or absf(p.y) > PHYSICS.HALF.y-PHYSICS.R
		for b in physics.balls:
			if b.id != id and b.live and (b.p as Vector2).distance_to(p) < 2*PHYSICS.R+0.0001: blocked = true
		if not blocked:
			physics.balls[id].merge({"p":p,"v":Vector2.ZERO,"w":Vector3.ZERO,"live":true,"pocket":-1},true)
			return

func _resolve() -> void:
	last_shot_events = physics.events.duplicate(true)
	var verdict := rules.resolve(physics.events,physics.balls)
	if verdict.rerack: physics.rack()
	else:
		var respots: Array = verdict.respot
		respots.sort()
		respots.reverse()
		for id in respots: _respot(id)
	if bool(verdict.get("reset_white", false)):
		physics.reset_white()
	_attributes_after_shot(_shot_actor, verdict)
	state = "finished" if rules.winner >= 0 else "aim"
	_prepare_turn()
	if state == "finished": _reward()

func _cpu(dt: float) -> void:
	ai_wait -= dt
	if ai_wait > 0: return
	if rules.ball_in_hand:
		_accept_command(rules.turn,{"action":"place","p":placement})
		ai_wait = 0.35
		return
	if chalk[rules.turn] < 0.65:
		_accept_command(rules.turn,{"action":"chalk"})
		return
	var best := INF
	var selected := rules.legal_targets(physics.balls)[0]
	var selected_pocket := 0
	var target: Vector2 = physics.balls[selected].p
	var cue: Vector2 = physics.balls[0].p
	if rules.breaking:
		angle = cue.direction_to(PHYSICS.FOOT_SPOT).angle()
		_accept_command(rules.turn,{"action":"shot","direction":Vector2.from_angle(angle),"power":0.86,"spin":Vector2.ZERO,"ball":1,"pocket":0,"bank":false})
		return
	for id in rules.legal_targets(physics.balls):
		for hole in PHYSICS.POCKETS.size():
			var object: Vector2 = physics.balls[id].p
			var path: Vector2 = PHYSICS.POCKETS[hole]-object
			var ghost_point := object-path.normalized()*2*PHYSICS.R
			var score := cue.distance_to(ghost_point)+path.length()+4*(1-cue.direction_to(ghost_point).dot(path.normalized()))
			for other in physics.balls:
				if other.live and other.id not in [0,id]:
					if Geometry2D.get_closest_point_to_segment(other.p,cue,ghost_point).distance_to(other.p) < 2.05*PHYSICS.R: score += 12
					if Geometry2D.get_closest_point_to_segment(other.p,object,PHYSICS.POCKETS[hole]).distance_to(other.p) < 2.05*PHYSICS.R: score += 12
			if rules.breaking and score < 12: score += 1 # A controlled opening, never a pool-style smash.
			if score < best:
				best = score
				selected = id
				selected_pocket = hole
				target = ghost_point
	called = selected
	pocket = selected_pocket
	# Natural human-like angular variance for CPU shots, scaled by técnica.
	var spread := (0.018 if best <= 12 else 0.045) * ATTR.spread_scale(_attr(rules.turn, "tecnica"))
	angle = cue.direction_to(target).angle() + randf_range(-spread, spread)
	var force := clampf(0.19+cue.distance_to(target)*0.11+physics.balls[selected].p.distance_to(PHYSICS.POCKETS[pocket])*0.07,0.20,0.63)
	_accept_command(rules.turn,{"action":"shot","direction":Vector2.from_angle(angle),"power":force,"spin":Vector2.ZERO,"ball":called,"pocket":pocket,"bank":best>12})

func _walk_camera_active() -> bool:
	return walking_free and not board.visible and not bar.busy() and not pause_menu.is_open() and (painel == null or not painel.is_open()) and get_window().has_focus()

func _sync_walk_mouse() -> void:
	var mode := Input.MOUSE_MODE_CAPTURED if _walk_camera_active() else Input.MOUSE_MODE_VISIBLE
	if Input.mouse_mode != mode:
		Input.mouse_mode = mode

func _exit_tree() -> void:
	if walking_free:
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE

func _input(event: InputEvent) -> void:
	if event is InputEventMouseMotion and _walk_camera_active() and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		walk_angle += event.screen_relative.x * WALK_MOUSE_SENSITIVITY
		walk_pitch = clampf(walk_pitch + event.screen_relative.y * WALK_MOUSE_SENSITIVITY, WALK_PITCH_MIN, WALK_PITCH_MAX)
		get_viewport().set_input_as_handled()

func _unhandled_input(event: InputEvent) -> void:
	if presenting: return
	if board.visible:
		if KEYS.is_pause(event) or KEYS.pressed("sinuca","giz",event): board.close()
		get_viewport().set_input_as_handled()
		return
	if board.nearby() and not pause_menu.is_open() and KEYS.pressed("sinuca","giz",event):
		board.show()
		_sync_walk_mouse()
		get_viewport().set_input_as_handled()
		return
	if bar.handle(event):
		get_viewport().set_input_as_handled()
		return
	if charging and _my_turn() and not pause_menu.is_open():
		var cancel_charge: bool = KEYS.is_pause(event) \
			or (event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_RIGHT) \
			or (event is InputEventJoypadButton and event.pressed and event.button_index == JOY_BUTTON_B)
		if cancel_charge:
			charging = false
			power_preset = false
			get_viewport().set_input_as_handled()
			return
	if KEYS.is_pause(event) and rules.winner < 0:
		pause_menu.set_open(not pause_menu.is_open())
		get_viewport().set_input_as_handled()
		return
	if not pause_menu.is_open() and (_can_walk(_walk_slot()) or walking_free) and not charging and KEYS.pressed("sinuca", "andar", event):
		if _my_turn():
			_set_free_walk(not walking_free)
		get_viewport().set_input_as_handled()
		return
	if walking_free: return
	if _test_third_person_available() and not pause_menu.is_open() and event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_T:
		toggle_test_third_person()
		get_viewport().set_input_as_handled()
		return
	if KEYS.pressed("sinuca","camera",event): toggle_view()
	if test_third_person and camera_mode == 0 and not pause_menu.is_open():
		if event is InputEventMouseMotion and (event.button_mask & MOUSE_BUTTON_MASK_RIGHT) and not charging:
			test_orbit_yaw += event.relative.x * 0.006
			test_orbit_pitch = clampf(test_orbit_pitch + event.relative.y * 0.005, -0.08, 1.15)
			get_viewport().set_input_as_handled()
			return
		if event is InputEventMouseButton and event.pressed and not aim_locked and not charging:
			if event.button_index == MOUSE_BUTTON_WHEEL_UP:
				test_orbit_dist = clampf(test_orbit_dist - 0.18, 1.0, 4.2)
				get_viewport().set_input_as_handled()
				return
			if event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
				test_orbit_dist = clampf(test_orbit_dist + 0.18, 1.0, 4.2)
				get_viewport().set_input_as_handled()
				return
	if not _my_turn() or pause_menu.is_open(): return
	if camera_mode == 1:
		return
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
		if not rules.ball_in_hand and not charging:
			aim_locked = not aim_locked
			options_panel.visible = aim_locked
			return
	if event is InputEventKey and event.keycode == KEY_SPACE and not event.echo:
		if rules.ball_in_hand and event.pressed:
			_command({"action":"place","p":placement})
		elif event.pressed and not charging:
			aim_locked = true
			options_panel.visible = true
			charging = true
			if not power_preset:
				power = 0.02
		elif not event.pressed and charging:
			charging = false
			power_preset = false
			_request_shot()
		return
	if KEYS.pressed("sinuca","giz",event): _command({"action":"chalk"})
	if KEYS.pressed("sinuca","recusar",event): spin = Vector2.ZERO
	if KEYS.pressed("sinuca","confirmar",event) and rules.ball_in_hand: _command({"action":"place","p":placement})
	if KEYS.is_command("sinuca","tacar",event):
		if KEYS.pressed("sinuca","tacar",event):
			if rules.ball_in_hand: _command({"action":"place","p":placement})
			else:
				aim_locked = true
				options_panel.visible = true
				charging = true
				if not power_preset:
					power = 0.02
		elif charging:
			charging = false
			power_preset = false
			_request_shot()
	if event is InputEventMouseMotion:
		var world := _mouse_table(event.position)
		if rules.ball_in_hand: placement = world
		elif not charging and not aim_locked:
			if camera_mode == 1: angle = (world-(physics.balls[0].p as Vector2)).angle()
			elif event.button_mask & MOUSE_BUTTON_MASK_RIGHT:
				angle += event.relative.x*(0.0004 if KEYS.held("sinuca","precisao") else 0.003)
				view_pitch = clampf(view_pitch+event.relative.y*0.001,0.16,0.72)
	if event is InputEventMouseButton and event.pressed:
		if event.button_index == MOUSE_BUTTON_WHEEL_UP:
			power = minf(1,power+0.025)
			power_preset = true
		if event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			power = maxf(0.02,power-0.025)
			power_preset = true

func _mouse_table(pixel: Vector2) -> Vector2:
	var origin := camera.project_ray_origin(pixel)
	var ray := camera.project_ray_normal(pixel)
	if absf(ray.y) < 0.0001: return placement
	var hit := origin+ray*((TABLE.H+PHYSICS.R-origin.y)/ray.y)
	return Vector2(hit.x,hit.z)

func _world(p: Vector2) -> Vector3:
	return Vector3(p.x,TABLE.H+PHYSICS.R,p.y)

func _walk_slot() -> int:
	return rules.turn if network.is_empty() and settings.get("hotseat",false) else local_slot

func _can_walk(slot: int) -> bool:
	return slot >= 0 and slot < actors.size() and rules.winner < 0 and state != "waiting" and (slot != rules.turn or state == "aim")

func _set_free_walk(enabled: bool) -> void:
	walking_free = enabled
	_sync_walk_mouse()
	if enabled:
		walk_camera_before = camera_mode
		aim_locked = false
		options_panel.hide()
		walk_target = ROOM.nearest_walkable(actors[_walk_slot()].root.position)
		walk_angle = atan2(-walk_target.z, -walk_target.x)
		walk_pitch = 0.22
	else:
		walkers.erase(_walk_slot())
		walk_target = Vector3.INF
		camera_mode = walk_camera_before
	camera_initialized = false
	_send_walk_state()

## AABB with sliding: protects the table, side benches and room walls.
static func _walk_allowed(p: Vector3) -> bool:
	return ROOM.can_walk(p)

func _move_free_walk(input: Vector2, dt: float) -> void:
	var look_stick := KEYS.stick(JOY_AXIS_RIGHT_X, JOY_AXIS_RIGHT_Y)
	walk_angle += look_stick.x * dt * 2.5
	walk_pitch = clampf(walk_pitch + look_stick.y * dt * 1.8, WALK_PITCH_MIN, WALK_PITCH_MAX)
	var forward := Vector3(cos(walk_angle), 0.0, sin(walk_angle))
	var right := Vector3(-forward.z, 0.0, forward.x)
	var direction := right * input.x - forward * input.y
	var step := direction.limit_length(1.0) * dt * 1.8
	var x := walk_target + Vector3(step.x, 0, 0)
	if _walk_allowed(x): walk_target = x
	var z := walk_target + Vector3(0, 0, step.z)
	if _walk_allowed(z): walk_target = z
	walk_sync_time += dt
	if walk_sync_time >= 0.1:
		walk_sync_time = 0.0
		_send_walk_state()

func _send_walk_state() -> void:
	if walking_free: walkers[_walk_slot()] = walk_target
	if network.is_empty() or host or local_slot < 0: return
	_walk_request.rpc_id(1, walking_free, walk_target if walking_free else Vector3.ZERO)

@rpc("any_peer", "call_remote", "reliable")
func _walk_request(enabled: bool, position: Vector3) -> void:
	if not host or not peers.has(api.get_remote_sender_id()): return
	var slot := int(peers[api.get_remote_sender_id()])
	if not enabled:
		walkers.erase(slot)
		return
	if not _can_walk(slot) or not position.is_finite() or position.y != 0.0 or not _walk_allowed(position): return
	walkers[slot] = position

func _cue_ball_solids() -> Array:
	var solids: Array = []
	for ball in physics.balls:
		if int(ball.id) != 0 and bool(ball.live):
			solids.append(MOTION.COLLIDER.sphere(_world(ball.p), PHYSICS.R, "bola"))
	return solids

## Temporarily hide a waiting athlete only if they block the shot sightline.
static func _blocks_shot_view(actor_pos: Vector3, eye: Vector3, target: Vector3) -> bool:
	var a := Vector2(eye.x, eye.z)
	var b := Vector2(target.x, target.z)
	var p := Vector2(actor_pos.x, actor_pos.z)
	var axis := b - a
	if axis.length_squared() < 0.0001:
		return false
	var along := (p - a).dot(axis) / axis.length_squared()
	if along < 0.0 or along > 1.0:
		return false
	var height := lerpf(eye.y, target.y, along) - actor_pos.y
	return height > 0.0 and height < 1.8 and p.distance_to(a + axis * along) < 0.48

func _process(dt: float) -> void:
	if not is_instance_valid(pause_menu): return
	if walking_free: _sync_walk_mouse()
	if pause_menu.is_open() and network.is_empty(): return
	if walking_free and not _can_walk(_walk_slot()):
		_auto_walk_turn = false
		_set_free_walk(false)
	elif not presenting and not _my_turn() and _can_walk(_walk_slot()):
		if not walking_free:
			_auto_walk_turn = true
			_set_free_walk(true)
	elif _auto_walk_turn and _my_turn():
		_auto_walk_turn = false
		if walking_free:
			_set_free_walk(false)
	if _walk_camera_active():
		_move_free_walk(Vector2.ZERO if bar.holds_feet() else KEYS.move("sinuca"),dt)
		walkers[_walk_slot()] = walk_target
	elif not walking_free and _my_turn() and not pause_menu.is_open():
		var move := KEYS.move("sinuca")
		var pace := lerpf(1.0, _attr(rules.turn, "velocidade"), 0.7)
		var max_spin := PHYSICS.max_spin_offset(_attr(rules.turn, "tecnica"))
		if rules.ball_in_hand: placement += move*dt*0.35*pace
		else:
			angle += move.x*dt*(0.12 if KEYS.held("sinuca","precisao") else 0.8)*pace
			power = clampf(power-move.y*dt*0.3*pace,0.02,1)
		var english := KEYS.stick(JOY_AXIS_RIGHT_X,JOY_AXIS_RIGHT_Y)
		if not walking_free and english.length_squared() > 0.02: spin = (spin+Vector2(english.x,-english.y)*dt*0.5).limit_length(max_spin)
		if charging: power = minf(1,power+dt*0.55*pace)
	bar.tick(dt)
	for id in physics.balls.size():
		var b := physics.balls[id]
		balls[id].visible = b.live or b.get("falling", false)
		balls[id].position = _world(b.p)
		if not b.live: balls[id].position.y -= float(b.get("depth", 0.0))
		(balls[id].get_child(0) as Node3D).quaternion = (b.q as Quaternion) * BALL_DISPLAY_ROT
	var white := shot_white if state in ["positioning","stroke","rolling"] else _world(placement if rules.ball_in_hand else physics.balls[0].p)
	var d := Vector3(shot_direction.x,0,shot_direction.y) if state in ["positioning","stroke","rolling"] else Vector3(cos(angle),0,sin(angle))
	var back := -d
	var t := INF
	if absf(back.x) > 0.0001: t = minf(t,((1.025 if back.x > 0 else -1.025)-white.x)/back.x)
	if absf(back.z) > 0.0001: t = minf(t,((1.75 if back.z > 0 else -1.75)-white.z)/back.z)
	# Stand where the cue's line leaves the table (a diagonal shot from the
	# middle leaves it by a corner: standing beside it, at the nearest rail, the
	# arms could not reach the cue). Out of reach on foot (MOTION.LONG_INSIDE) the
	# shooter still stands there, with the rest and the cue's
	# extension (standing at the nearest rail instead put him off the line).
	var behind := white + back * t
	behind.y = 0
	var active_goal := MOTION.nearest(behind)
	var active_idx := rules.turn if rules.turn >= 0 and rules.turn < actors.size() else 0
	var actor_roots: Array = []
	var cue_ball_solids := _cue_ball_solids()
	for i in actors.size():
		var active := i == rules.turn and state in ["aim","positioning","stroke","chalking","rolling"]
		var lining_up := not presenting and state == "aim" and not rules.ball_in_hand and not walkers.has(i)
		var preparing := active and (lining_up or state in ["positioning","stroke"] or (state == "rolling" and stroke_time < 0.85))
		var goal: float = active_goal if preparing else actors[i].track
		var extra_lane := 0.0
		if not preparing and i != active_idx:
			# Smooth rail-native avoidance: yield an outer passing lane and slide along the
			# perimeter whenever the shooter is moving past or aiming in this sector (no post-update
			# teleporting that causes leg jitter against the table or each other).
			if state in ["aim", "positioning", "stroke", "rolling"]:
				var arc_to_shooter := absf(wrapf(actors[i].track - actors[active_idx].track, -MOTION.PERIMETER * 0.5, MOTION.PERIMETER * 0.5))
				var arc_to_goal := wrapf(actors[i].track - active_goal, -MOTION.PERIMETER * 0.5, MOTION.PERIMETER * 0.5)
				if state in ["aim", "positioning", "stroke"] and absf(arc_to_goal) < 1.30:
					var push_dir := 1.0 if arc_to_goal >= 0.0 else -1.0
					goal = fposmod(active_goal + push_dir * 1.65, MOTION.PERIMETER)
				# Extra radial clearance when the two athletes pass beside each other on the rail.
				extra_lane = 0.72 * (1.0 - smoothstep(0.35, 1.55, arc_to_shooter))
			# Also keep waiting players separated from each other in 2x2 doubles.
			for j in actors.size():
				if j == i or j == active_idx:
					continue
				var peer_arc := wrapf(actors[i].track - actors[j].track, -MOTION.PERIMETER * 0.5, MOTION.PERIMETER * 0.5)
				if absf(peer_arc) < 0.95 and i > j:
					var side_dir := 1.0 if peer_arc >= 0.0 else -1.0
					goal = fposmod(actors[j].track + side_dir * 1.10, MOTION.PERIMETER)
		var aim_pull := 0.04 + (power * 0.22 if active and charging else 0.0)
		if active and state == "positioning" and not _human(rules.turn) and actors[i].stance > 0.92:
			aim_pull = 0.08 + 0.055 * sin(_position_settled_time * TAU * 1.45)
		var strolling: bool = walkers.has(i) and _can_walk(i)
		bar.dress(i, strolling)
		actors[i].update(dt,goal,white if preparing else Vector3(0,TABLE.H,0),preparing,white,d,stroke_time if active else -1.0,state_time if active and state == "chalking" else 0,not preparing,extra_lane,cue_ball_solids,bar.walk_goal(i, walkers[i]) if strolling else Vector3.INF,aim_pull)
		actors[i].cue.show()
		actors[i].root.show()
		actors[i].root.get_node("Name").visible = i != active_idx or walking_free
		actor_roots.append(actors[i].root)
	# Register other athletes into each player's BodyGuard so held cues/arms never clip peers.
	ATHLETE_PHYSICS.sync_peer_guards(actor_roots, 3.4)
	_update_view(dt,_world(PHYSICS.POOL_START) if rules.ball_in_hand else white,d,t)
	if _local_shot():
		var shooter = actors[active_idx]
		shooter.root.hide()
		shooter.cue.hide()
		# After the follow-through hand and cue leave the cloth, backwards.
		var leaving := smoothstep(0.8, 1.4, stroke_time) if state == "rolling" else 0.0
		bridge_view.position = (Vector3.DOWN * 0.12 - d * 1.1) * leaving
		if leaving < 1.0 and (shooter.stance > 0.35 or state in ["stroke", "rolling"]):
			var pull := MOTION.cue_retraction(stroke_time, 0.04 + (power * 0.22 if charging else 0.0))
			var shooter_look: Dictionary = looks[active_idx] if active_idx < looks.size() else {}
			var view_elev := minf(_cue_elevation, 0.34)
			bridge_view.pose(white,d,d*cos(view_elev)+Vector3.DOWN*sin(view_elev),pull,shooter.skin_tint,dt,cue_ball_solids,shooter_look)
		else:
			bridge_view.hide()
	else:
		bridge_view.hide()
	if bar.first_person():
		actors[_walk_slot()].root.hide()
		actors[_walk_slot()].cue.hide()
	if bar.youtube.watching:
		# Nobody between the eyes and the TV: the player would be over them.
		for actor in actors:
			actor.root.hide()
			actor.cue.hide()
	if not walking_free and camera_mode == 0:
		for i in actors.size():
			if i != active_idx and _blocks_shot_view(actors[i].root.position,camera.position,white):
				actors[i].root.hide()
				actors[i].cue.hide()
	_draw_aim()
	_hud()

func _test_third_person_available() -> bool:
	return OS.is_debug_build() or bool(settings.get("test_third_person", false))

func toggle_test_third_person() -> void:
	if not _test_third_person_available():
		return
	test_third_person = not test_third_person
	if test_third_person:
		if camera_mode == 1:
			camera_mode = 0
		var dir := Vector3(cos(angle), 0.0, sin(angle))
		var offset := -dir * 1.65 + dir.cross(Vector3.UP) * (1.75 * MOTION.CUE_SIDE)
		test_orbit_yaw = atan2(offset.z, offset.x)
		test_orbit_pitch = 0.42
		test_orbit_dist = 2.40
	camera_initialized = false
	_refresh_test_view_button()

func _refresh_test_view_button() -> void:
	if test_view_button == null:
		return
	test_view_button.text = "Teste: 3ªP [T]" if test_third_person else "Teste: 1ªP [T]"
	VISUAL.button(test_view_button, "primary" if test_third_person else "secondary", VISUAL.YELLOW if test_third_person else VISUAL.MINT)
	preload("res://game/billiards/hud.gd")._compact_btn(test_view_button, 12, 26.0)

## This player's own shot seen from the eyes: from lining up until every ball
## has stopped and the rules pass the turn on.
func _local_shot() -> bool:
	return not test_third_person and not presenting and not walking_free and camera_mode == 0 and not rules.ball_in_hand and state in ["aim","positioning","stroke","rolling"] and (local_slot == rules.turn if not network.is_empty() else _human(rules.turn))

func toggle_view() -> void:
	camera_mode = 1-camera_mode
	camera_initialized = false
	if camera_mode == 1 and options_panel != null:
		options_panel.hide()

func _update_view(dt: float, white: Vector3, direction: Vector3, rail_distance := 0.9) -> void:
	if view_actor != rules.turn:
		camera_initialized = false
		view_actor = rules.turn
	if _view_table_solids.is_empty():
		_view_table_solids = MOTION.view_table_shapes(global_transform)
	var cue_strike := MOTION.view_cue_aim(white, direction, _view_table_solids, 2.5, _cue_ball_solids())
	var pitch_rad := asin(clampf(-cue_strike.y, 0.0, 0.92))
	_cue_elevation = pitch_rad
	var cam_back := rail_distance + 0.92
	var target: Vector3
	var focus: Vector3
	if walking_free:
		direction = Vector3(cos(walk_angle), 0.0, sin(walk_angle))
		var actor_pos: Vector3 = actors[_walk_slot()].root.global_position
		camera.projection = Camera3D.PROJECTION_PERSPECTIVE
		camera.fov = 60
		# Shorten the boom along its horizontal axis to keep the athlete centered near walls.
		var room := ROOM.HALF - Vector2(0.18, 0.18)
		var h_dir := direction * maxf(cos(walk_pitch), 0.25)
		var boom := 2.15
		if absf(h_dir.x) > 0.0001:
			boom = minf(boom, (room.x + signf(h_dir.x) * actor_pos.x) / absf(h_dir.x))
		if absf(h_dir.z) > 0.0001:
			boom = minf(boom, (room.y + signf(h_dir.z) * actor_pos.z) / absf(h_dir.z))
		var pivot := actor_pos + Vector3.UP * 1.28
		var cam_offset := -direction * (boom * cos(walk_pitch)) + Vector3.UP * (boom * sin(walk_pitch) + 0.35)
		target = pivot + cam_offset
		target.y = clampf(target.y, 0.38, ROOM.CEILING_H - 0.32)
		focus = pivot + direction * 0.95 - Vector3.UP * (sin(walk_pitch) * 0.72)
		# Over the jukebox, never inside it.
		if absf(target.x - ROOM.JUKEBOX.x) < ROOM.JUKEBOX_HALF.x + 0.1 and target.z > ROOM.JUKEBOX.z - ROOM.JUKEBOX_HALF.y - 0.1:
			target.y = maxf(target.y, 1.58)
		if bar.first_person():
			var seen: Array = bar.view()
			target = seen[0]
			focus = seen[1]
	elif camera_mode == 0:
		camera.projection = Camera3D.PROJECTION_PERSPECTIVE
		camera.fov = 60
		if _local_shot():
			var shooter: MOTION = actors[rules.turn]
			# Cap visual cue pitch elevation impact on the camera so corner-pocket
			# and rail shots keep the whole table and far pockets in view while
			# staying cleanly above the cue butt (never clipping the near plane).
			var elev_t := smoothstep(0.08, 0.55, pitch_rad)
			var cam_dist := lerpf(0.66, 0.88, elev_t)
			var cue_clear_h := minf(cam_dist * tan(minf(pitch_rad, 0.44)) + 0.16, 0.48)
			var aim_h := maxf(view_pitch + 0.09, cue_clear_h)
			var aim_target := white - direction * cam_dist + Vector3.UP * aim_h
			var aim_focus := white + direction * lerpf(0.18, 0.72, elev_t) + Vector3.UP * lerpf(0.0, 0.04, elev_t)
			if state == "rolling" and physics.balls[0].live:
				# The eyes stay over the shot and turn a little after the cue ball.
				aim_focus = aim_focus.lerp(_world(physics.balls[0].p), 0.35 * smoothstep(0.3, 1.1, stroke_time))
			var settle := 1.0 if state in ["stroke", "rolling"] else smoothstep(0.15, 0.92, shooter.stance)
			var walk_bob: float = shooter.animator.gait_bounce if shooter.animator != null else 0.0
			var eye_pos: Vector3 = shooter.root.global_position + Vector3.UP * (TABLE.H + 0.68 + walk_bob * 0.5) + shooter.root.global_basis.z * 0.10
			var eye_focus: Vector3 = white.lerp(shooter.root.global_position + shooter.root.global_basis.z * 1.4 + Vector3.UP * (TABLE.H + 0.10), 0.25)
			target = eye_pos.lerp(aim_target, settle)
			focus = eye_focus.lerp(aim_focus, settle)
		elif state == "rolling" and stroke_time >= 0.45:
			# Smoothly lift to follow the balls rolling across the table instead of freezing.
			var live_white := _world(physics.balls[0].p) if physics.balls[0].live else Vector3(0, TABLE.H, 0)
			target = white - direction * cam_back + Vector3.UP * (view_pitch + 1.05) - direction.cross(Vector3.UP) * 0.65
			focus = white.lerp(live_white, 0.55) + Vector3.UP * 0.025
		elif test_third_person:
			var player: Vector3 = actors[rules.turn].root.position
			focus = player + Vector3.UP * (TABLE.H + 0.16)
			var horiz := cos(test_orbit_pitch) * test_orbit_dist
			var offset := Vector3(cos(test_orbit_yaw) * horiz, sin(test_orbit_pitch) * test_orbit_dist, sin(test_orbit_yaw) * horiz)
			target = focus + offset
			target.x = clampf(target.x, -ROOM.HALF.x + 0.22, ROOM.HALF.x - 0.22)
			target.z = clampf(target.z, -ROOM.HALF.y + 0.22, ROOM.HALF.y - 0.22)
			target.y = clampf(target.y, 0.35, ROOM.CEILING_H - 0.25)
		else:
			var player: Vector3 = actors[rules.turn].root.position
			target = player - direction * 1.65 + Vector3.UP * (TABLE.H + 1.14) + direction.cross(Vector3.UP) * (1.75 * MOTION.CUE_SIDE)
			focus = (player + Vector3.UP * TABLE.H).lerp(white,0.28)
	else:
		camera.projection = Camera3D.PROJECTION_ORTHOGONAL
		camera.keep_aspect = Camera3D.KEEP_HEIGHT
		camera.size = 2.5
		target = Vector3(0,5,0.001)
		focus = Vector3(0,TABLE.H,0)
	if not camera_initialized:
		camera_now = target
		camera_initialized = true
	else: camera_now = camera_now.lerp(target,1-exp(-dt*12))
	camera.look_at_from_position(camera_now,focus,Vector3.UP if camera_mode == 0 or walking_free else Vector3.LEFT)
	get_node("PocketLabels").visible = camera_mode == 1 and not walking_free
	get_node("BarRoom/CeilingRibbons").visible = camera_mode == 0 or walking_free
	view_cue = actors[rules.turn].cue
	view_chalk = actors[rules.turn].chalk_mesh

func _draw_aim() -> void:
	var visible_aim := not walking_free and camera_mode == 0 and _my_turn() and not rules.ball_in_hand
	aim_line.visible = visible_aim
	ghost.visible = not walking_free and _my_turn() and rules.ball_in_hand
	ghost.position = _world(placement)
	ghost.material_override.albedo_color = Color(0.4,1,0.7,0.5) if physics.can_place(placement,rules.kitchen) else Color(1,0.2,0.2,0.5)
	if not visible_aim: return
	var start: Vector2 = physics.balls[0].p
	var d := Vector2.from_angle(angle)
	var reach_mult := _attr(rules.turn, "alcance", "bloqueio")
	var distance := PHYSICS.aim_guide_reach(reach_mult)
	if absf(d.x) > 0.0001: distance = minf(distance,((PHYSICS.HALF.x-PHYSICS.R if d.x > 0 else -PHYSICS.HALF.x+PHYSICS.R)-start.x)/d.x)
	if absf(d.y) > 0.0001: distance = minf(distance,((PHYSICS.HALF.y-PHYSICS.R if d.y > 0 else -PHYSICS.HALF.y+PHYSICS.R)-start.y)/d.y)
	var object := -1
	for b in physics.balls:
		if not b.live or b.id == 0: continue
		var offset: Vector2 = b.p-start
		var along := offset.dot(d)
		var cross := offset.length_squared()-along*along
		if along > 0 and cross < pow(2*PHYSICS.R,2):
			var hit := along-sqrt(pow(2*PHYSICS.R,2)-cross)
			if hit < distance:
				distance = maxf(0,hit)
				object = b.id
	if object >= 0:
		ghost.visible = true
		ghost.position = _world(start + d * distance)
		ghost.material_override.albedo_color = Color(1.0, 0.96, 0.72, 0.42)
	var mesh := ImmediateMesh.new()
	mesh.surface_begin(Mesh.PRIMITIVE_LINES)
	mesh.surface_add_vertex(_world(start))
	mesh.surface_add_vertex(_world(start+d*distance))
	if object >= 0:
		var at: Vector2 = physics.balls[object].p
		var normal := (at-(start+d*distance)).normalized()
		var guide_out := 0.18 * clampf(reach_mult * reach_mult, 0.65, 1.75)
		mesh.surface_add_vertex(_world(at))
		mesh.surface_add_vertex(_world(at+normal*guide_out))
	mesh.surface_end()
	aim_line.mesh = mesh
	var mat := TABLE.material(Color("#fff1bd"))
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	aim_line.material_override = mat

func _hud() -> void:
	if steam_portraits != null:
		_refresh_steam_portraits()
	var my_turn := _my_turn() and not walking_free
	score_label.text = "%02d × %02d" % [rules.scores[0], rules.scores[1]]
	var turn_name := names[rules.turn] if rules.turn < names.size() else "Jogador"
	turn_label.text = "%s • Eq. %d · %s" % [turn_name, rules.turn % 2 + 1, rules.phase_label()]
	var walk_msg := KEYS.fill("sinuca", "{mover}: andar · {andar}: voltar à partida") if _my_turn() else KEYS.fill("sinuca", "{mover}: andar pelo salão")
	var msg := walk_msg if walking_free else rules.message
	if steam_start_button != null:
		steam_start_button.visible = state == "waiting"
		steam_start_button.disabled = not _steam_can_start()
	if steam_ready_button != null:
		steam_ready_button.visible = state == "waiting" and local_slot > 0
	if network == "host":
		var connection_label := "Steam" if bool(settings.get("steam", false)) else "LAN • porta %d" % PORT
		msg += ("\n" if not msg.is_empty() else "") + "%s • %d/%d" % [connection_label, peers.size(), actors.size()]
	elif network == "join" and local_slot < 0: msg = rules.message if state == "waiting" else "Conectando à sala…"
	status_label.text = msg
	status_label.tooltip_text = msg
	status_label.visible = not msg.is_empty()
	var quality := chalk[rules.turn] if rules.turn < chalk.size() else 0.0
	chalk_label.text = "GIZ %d%%" % roundi(quality * 100) + (" · aplicando…" if state == "chalking" else "")
	chalk_bar.value = quality * 100
	chalk_button.text = "Giz · %d%%" % roundi(quality * 100)
	power_bar.value = power * 100
	var elev_deg := roundi(rad_to_deg(_cue_elevation))
	spin_label.text = "Lat %+.0f%% · Vert %+.0f%%" % [spin.x * 100, spin.y * 100] + (" · Taco %d° (curva)" % elev_deg if elev_deg >= 10 else "")
	if spin_control.hit_point != spin or spin_control.coverage != quality:
		spin_control.hit_point = spin
		spin_control.coverage = quality
		spin_control.queue_redraw()
	var choose_break := state == "break_choice" and (local_slot == rules.turn if not network.is_empty() else _human(rules.turn))
	if tacada_button != null:
		tacada_button.visible = my_turn
	if not my_turn and options_panel.visible:
		options_panel.hide()
	if footer_panel != null:
		footer_panel.visible = my_turn or choose_break
	shot_button.visible = my_turn and not rules.ball_in_hand
	chalk_button.visible = my_turn
	shot_button.disabled = not my_turn or rules.ball_in_hand or not aim_locked or camera_mode == 1
	chalk_button.disabled = not my_turn
	place_button.visible = my_turn and rules.ball_in_hand
	refuse_button.visible = my_turn and rules.can_refuse
	accept_break.visible = choose_break
	repeat_break.visible = choose_break
	view_button.text = ("3ª pessoa [C]" if test_third_person else "1ª pessoa [C]") if camera_mode == 1 else "Visão mesa [C]"
	if test_view_button != null:
		test_view_button.visible = _test_third_person_available() and not walking_free
	power_panel.visible = my_turn and (not options_panel.visible or charging)
	if painel != null: painel.set_rows(_command_rows())
	# The old result panel gave way to the shared end screen; a guest's closes
	# when the host racks again.
	result_panel.visible = false
	if rules.winner < 0:
		reward_sent = false
		if has_node("FimDePartida"):
			get_node("FimDePartida").queue_free()

func _play_contacts() -> void:
	if DisplayServer.get_name() == "headless":
		last_event = physics.events.size()
		return
	var played := 0
	for i in range(last_event, physics.events.size()):
		var ev: Dictionary = physics.events[i]
		var kind := String(ev.get("type", ""))
		if kind == "pocket":
			if played < 4:
				_play_pool_sfx(-11.0, randf_range(0.50, 0.60))
				played += 1
			if _human(rules.turn):
				Haptics.pulse(Haptics.Kind.LIGHT)
		elif kind == "rail":
			var spd := float(ev.get("speed", 0.0))
			if spd > 0.12 and played < 4:
				_play_pool_sfx(clampf(-25.0 + linear_to_db(spd), -35.0, -12.0), randf_range(0.62, 0.74))
				played += 1
		elif kind == "contact":
			var spd := float(ev.get("speed", 0.0))
			if spd > 0.08 and played < 4:
				_play_pool_sfx(clampf(-20.0 + linear_to_db(spd), -35.0, -8.0), randf_range(0.95, 1.12))
				played += 1
	last_event = physics.events.size()

func _play_pool_sfx(volume_db: float, pitch: float) -> void:
	if _collision_pool.is_empty():
		return
	var player: AudioStreamPlayer = _collision_pool[_collision_cursor % _collision_pool.size()]
	_collision_cursor += 1
	player.volume_db = volume_db
	player.pitch_scale = pitch
	player.play()

func _reward() -> void:
	if reward_sent or DisplayServer.get_name() == "headless": return
	reward_sent = true
	var hotseat := bool(settings.get("hotseat",false))
	var reward := {}
	if not hotseat:
		reward = preload("res://game/core/progresso_atleta.gd").finish_match(rules.winner == local_slot%2,{"sport":"sinuca","mode":"%dx%d" % [rules.team_size,rules.team_size],"score":"%d × %d" % [rules.scores[0],rules.scores[1]]})
	_show_end_screen(reward,hotseat)

## The end screen every sport shares (game/ui/recanto/fim_de_partida.gd).
## "Jogar de novo" racks again: locally as slot 0 (whoever's turn it was), on
## LAN only the host; a guest's screen closes when the host racks.
func _show_end_screen(reward: Dictionary, hotseat: bool) -> void:
	var again := Callable()
	if network.is_empty():
		again = func(): _accept_command(0,{"action":"restart"})
	elif host:
		again = func(): _command({"action":"restart"})
	var won := rules.winner == local_slot%2
	preload("res://game/ui/recanto/fim_de_partida.gd").show_end(self,{"sport":"sinuca",
		"outcome":"win" if won or hotseat else "loss",
		"score":"EQUIPE 1  %d × %d  EQUIPE 2" % [rules.scores[0],rules.scores[1]],
		"lines":["Equipe %d venceu" % (rules.winner+1)] if hotseat else [],
		"reward":reward,"again":again,"waiting":not network.is_empty() and not host,"back":_leave})

func _leave() -> void:
	get_tree().paused = false
	if api != null and api.multiplayer_peer != null: api.multiplayer_peer.close()
	GameConfig.set_meta("sinuca_return",true)
	GameConfig.goto_scene("res://game/ui/menu.tscn")

## The presentation every sport opens with (versus_intro.gd): both teams,
## each player's look, and a countdown; the table waits until it ends.
func _present_match() -> void:
	presenting = true
	var hotseat := bool(settings.get("hotseat",false))
	var sides := [{"label":"EQUIPE 1","color":VISUAL.CORAL,"athletes":[]},{"label":"EQUIPE 2","color":VISUAL.MINT,"athletes":[]}]
	for i in actors.size():
		var own := i == maxi(local_slot, 0) and not hotseat
		var tag := "VOCÊ" if own else ("P%d" % (i+1) if hotseat else "CPU")
		var live: ATTR.Live = actor_attrs[i] if i < actor_attrs.size() else null
		sides[i%2].athletes.append({"look":looks[i],"name":preload("res://game/ui/recanto/versus_intro.gd").player_name() if own else names[i],
			"tag":tag,"info":"NV %d" % int(preload("res://game/core/progresso_atleta.gd").snapshot().level) if own else "",
			"stats": live.base if live != null else {},
			"style": ATTR.style_name(String(live.ficha.get("estilo", ""))) if live != null else ""})
	var details: Array = ["Bola 8","%d × %d" % [rules.team_size,rules.team_size],"Revezando" if hotseat else "Contra bots"]
	var intro := preload("res://game/ui/recanto/versus_intro.gd").play(self,{"sport":"sinuca","details":details,"teams":sides,"skippable":true})
	await intro.finished
	presenting = false

## Commands of the moment on the card (painel_comandos.gd): the cue ball in
## hand, aiming, the aim locked, charging the stroke.
func _command_rows() -> Array:
	var view := ["camera","Visão superior" if camera_mode == 0 else ("Terceira pessoa" if test_third_person else "Primeira pessoa")]
	if not _my_turn() and not walking_free:
		return [view,["andar","Andar pelo salão"]] if _can_walk(_walk_slot()) else [view]
	if walking_free:
		if bar.youtube.watching:
			return bar.offers() + ([["andar", "Voltar à partida"]] if _my_turn() else [])
		if bar.holds_feet():
			return bar.offers() + [["mira", "Girar câmera"]]
		if _my_turn():
			return bar.offers() + [["mover", "Andar pelo salão"], ["mira", "Girar câmera"], ["aplaudir", "Aplaudir"], ["bater_taco", "Bater o taco"], ["andar", "Voltar à partida"]]
		return bar.offers() + [["mover", "Andar pelo salão"], ["mira", "Girar câmera"], ["aplaudir", "Aplaudir"], ["bater_taco", "Bater o taco"]]
	if charging:
		return [["tecla:Space","Solte para tacar"]]
	if aim_locked:
		var locked_rows := [["tecla:Space","(Segure) Carregar a força"],["tacar","Destravar a mira"],["roda","Ajustar a força"],
			["recusar","Centralizar o efeito"],["giz","Passar giz"]]
		if _test_third_person_available():
			locked_rows.append(["tecla:T","Teste: 1ª pessoa" if test_third_person else "Teste: 3ª pessoa"])
		return locked_rows
	var aim := ["mira","Mirar com o mouse"] if camera_mode == 1 else (["mouse:%d" % MOUSE_BUTTON_RIGHT,"(Segure e arraste) Girar câmera"] if test_third_person else ["mouse:%d" % MOUSE_BUTTON_RIGHT,"(Segure e arraste) Mirar"])
	var rows := [["andar","Andar pelo salão"],["tacar","Travar a mira"],aim,["precisao","(Segure) Mira de precisão"],["giz","Passar giz"],view]
	if _test_third_person_available():
		rows.append(["tecla:T","Teste: 1ª pessoa" if test_third_person else "Teste: 3ª pessoa"])
	return rows

## Tabs of the F1 sheet: aiming, the stroke, the cue ball in hand.
func _command_tabs() -> Array:
	return [
		{"title":"Mira","color":VISUAL.MINT,"items":[["tacar","Clique: travar / destravar"],["mouse:%d" % MOUSE_BUTTON_RIGHT,"Segure e arraste: mirar"],
			["andar","Caminhar pelo salão / voltar à mira"],["mover","Andar no modo caminhada"],["esquerda","Ajuste fino à esquerda"],["direita","Ajuste fino à direita"],["precisao","Segure: precisão"],["camera","Trocar câmera"],["esc","Pausa e controles"]]},
		{"title":"Tacada","color":VISUAL.YELLOW,"items":[["tecla:Space","Segure: força · solte: taca"],["roda","Ajustar a força"],
			["frente","Mais força"],["tras","Menos força"],["recusar","Centralizar efeito"],["giz","Passar giz"]]},
		{"title":"Salão","color":VISUAL.CORAL,"items":[["andar","Andar pelo salão / voltar à mira"],["giz","Usar o objeto à frente"],["recusar","2ª ação do objeto · gole · YouTube na TV"],
			["tacar","Jogar a tampinha"],["aplaudir","Aplaudir"],["bater_taco","Bater o taco no chão"]]},
	]

func _build_network() -> void:
	if network.is_empty(): return
	api = SceneMultiplayer.new()
	get_tree().set_multiplayer(api,get_path())
	var transport := preload("res://game/net/sport_transport.gd").open(self, settings, host, PORT, actors.size() - 1, 0, 6)
	var peer := transport.peer as MultiplayerPeer
	var error := int(transport.error)
	if error != OK:
		rules.message = "Não foi possível abrir a conexão: %s" % error_string(error)
		state = "waiting"
		return
	api.multiplayer_peer = peer
	if bool(settings.get("steam", false)):
		state = "waiting"
		rules.message = "Aguardando jogadores prontos." if host else "Conectando à mesa Steam…"
	if host and not olimp.is_empty():
		state = "waiting"
		rules.message = ("Grupo online" if olimp.get("group", false) else "Olimpíada") + " • entrando na partida; quem não chegar joga com a CPU"
		_olimp_opened.call_deferred()
	api.connected_to_server.connect(func(): _join.rpc_id(1,LOOK.local_look(),String(olimp.get("name",""))))
	api.connection_failed.connect(func(): rules.message = "Conexão falhou • confira IP, porta e firewall"; state = "waiting")
	api.server_disconnected.connect(func(): rules.message = "O anfitrião desconectou"; state = "waiting"; local_slot = -1)
	api.peer_disconnected.connect(func(id):
		walkers.erase(peers.get(id,-1))
		peers.erase(id)
		last_requests.erase(id)
		steam_ready.erase(id))

func _refresh_steam_portraits() -> void:
	var current := hash([names, looks])
	if current == _steam_portrait_state:
		return
	_steam_portrait_state = current
	for child in steam_portraits.get_children():
		steam_portraits.remove_child(child)
		child.queue_free()
	for index in mini(names.size(), looks.size()):
		var item := Button.new()
		item.text = names[index]
		item.disabled = true
		steam_portraits.add_child(item)
		preload("res://game/avatar/athlete_portrait.gd").set_button_icon(item, looks[index])

func _steam_can_start() -> bool:
	if not host or api == null or api.multiplayer_peer == null or state != "waiting" or peers.size() < 2:
		return false
	for id in peers:
		if id != 1 and not bool(steam_ready.get(id, false)):
			return false
	return true

func _start_steam_match() -> void:
	if not _steam_can_start():
		return
	Net.mark_sport_room_started()
	state = "aim"
	rules.message = ""
	_prepare_turn()

func _toggle_steam_ready() -> void:
	if local_slot > 0 and state == "waiting":
		_set_steam_ready.rpc_id(1, steam_ready_button.button_pressed)

@rpc("any_peer", "call_remote", "reliable")
func _set_steam_ready(value: bool) -> void:
	if not host or state != "waiting" or not bool(settings.get("steam", false)):
		return
	var sender := api.get_remote_sender_id()
	if peers.has(sender):
		steam_ready[sender] = value

## Olympiad host: the room is open, so the olympiad sends the others
## here; with nobody to wait for, the break is now.
func _olimp_opened() -> void:
	var room := get_tree().root.get_node_or_null("OlimpiadaLan")
	if room != null:
		room.call("sport_room_open","sinuca")
	_olimp_try_start()

## Olympiad host: the break once every expected guest is in.
func _olimp_try_start() -> void:
	if not host or olimp.is_empty() or state != "waiting": return
	for id in olimp.get("expected",[]):
		if int(olimp.seats.get(id,-1)) not in peers.values(): return
	_olimp_start()

func _olimp_start() -> void:
	state = "aim"
	ai_wait = 1.6
	rules.message = ""

@rpc("any_peer","call_remote","reliable")
func _join(look: Dictionary, wanted := "") -> void:
	if not host: return
	var sender := api.get_remote_sender_id()
	if peers.has(sender): return
	if bool(settings.get("steam", false)) and state != "waiting":
		api.multiplayer_peer.disconnect_peer(sender)
		return
	if not olimp.is_empty():
		# Olympiad: the slot the draw gave this person (also mid-match).
		var fixed := int(olimp.seats.get(wanted,-1))
		if fixed < 0 or fixed >= actors.size() or fixed in peers.values(): return
		peers[sender] = fixed
		looks[fixed] = LOOK.clean(look)
		names[fixed] = wanted
		if fixed < actor_attrs.size():
			actor_attrs[fixed] = _make_actor_attr(fixed, wanted, looks[fixed], true)
		if DisplayServer.get_name() != "headless": LOOK.apply(actors[fixed].root.get_node("SportsAvatar"),looks[fixed])
		_assign.rpc_id(sender,fixed,actors.size())
		_roster.rpc(names,looks)
		_snap.rpc_id(sender,_snapshot())
		board.sync_to(sender)
		_olimp_try_start()
		return
	for slot in range(1,actors.size()):
		if slot not in peers.values():
			peers[sender] = slot
			looks[slot] = LOOK.clean(look)
			names[slot] = "Jogador %d" % (slot+1)
			if slot < actor_attrs.size():
				actor_attrs[slot] = _make_actor_attr(slot, names[slot], looks[slot], true)
			if DisplayServer.get_name() != "headless": LOOK.apply(actors[slot].root.get_node("SportsAvatar"),looks[slot])
			_assign.rpc_id(sender,slot,actors.size())
			_roster.rpc(names,looks)
			_snap.rpc_id(sender,_snapshot())
			board.sync_to(sender)
			return

@rpc("authority","call_remote","reliable")
func _assign(slot: int, count: int) -> void:
	local_slot = slot
	if count != actors.size(): _build_actors(clampi(count,2,4))

@rpc("authority","call_remote","reliable")
func _roster(roster_names: Array, roster_looks: Array) -> void:
	if host: return
	names.assign(roster_names)
	for i in mini(actors.size(),roster_looks.size()):
		if looks[i] != roster_looks[i]:
			looks[i] = roster_looks[i]
			if i < actor_attrs.size():
				actor_attrs[i] = _make_actor_attr(i, names[i], looks[i], i == local_slot or not FRIEND_BOTS.is_friend(names[i]))
			if DisplayServer.get_name() != "headless": LOOK.apply(actors[i].root.get_node("SportsAvatar"),looks[i])
		(actors[i].root.get_node("Name") as Label3D).text = names[i]

@rpc("any_peer","call_remote","reliable")
func request(data: Dictionary) -> void:
	if not host: return
	var sender := api.get_remote_sender_id()
	if not peers.has(sender): return
	var now := Time.get_ticks_msec()
	if now-int(last_requests.get(sender,0)) < 80: return
	last_requests[sender] = now
	_accept_command(peers[sender],data)

func _snapshot() -> PackedByteArray:
	var data := {"rules":rules.snapshot(),"balls":physics.balls,"state":state,"time":state_time,"stroke":stroke_time,"direction":shot_direction,"white":shot_white,"chalk":chalk,"angle":angle,"called":called,"pocket":pocket,"walkers":walkers,"bar":bar.snapshot()}
	return var_to_bytes(data).compress(FileAccess.COMPRESSION_DEFLATE)

@rpc("authority","call_remote","unreliable_ordered")
func _snap(packet: PackedByteArray) -> void:
	if host: return
	var data: Dictionary = bytes_to_var(packet.decompress_dynamic(32768,FileAccess.COMPRESSION_DEFLATE))
	var old_turn := rules.turn
	var old_state := state
	rules.apply(data.rules)
	state = data.state
	state_time = data.time
	stroke_time = data.stroke
	shot_direction = data.direction
	shot_white = data.white
	chalk.assign(data.chalk)
	if old_turn != rules.turn or (old_state != "aim" and state == "aim"): _prepare_turn()
	walkers = data.get("walkers", {}).duplicate()
	walkers.erase(local_slot)
	if walking_free: walkers[local_slot] = walk_target
	bar.apply(data.get("bar", {}))
	remote_state = data
	for id in physics.balls.size():
		physics.balls[id].live = data.balls[id].live
		physics.balls[id].falling = data.balls[id].get("falling", false)
		if data.balls[id].live: physics.balls[id].depth = 0.0
		physics.balls[id].v = data.balls[id].v
		if state == "aim": physics.balls[id].p = data.balls[id].p
	if not _my_turn(): angle = data.angle
	if old_state != "rolling" and state == "rolling": cue_audio.play()
	if state == "finished": _reward()

func _client_render(dt: float) -> void:
	if remote_state.is_empty(): return
	var blend := 1-exp(-dt*30)
	for id in physics.balls.size():
		var source: Dictionary = remote_state.balls[id]
		physics.balls[id].p = (physics.balls[id].p as Vector2).lerp(source.p,blend)
		if physics.balls[id].falling:
			physics.balls[id].depth = lerpf(physics.balls[id].get("depth", 0.0), source.depth, blend)
		physics.balls[id].w = source.w
		physics.balls[id].q = (physics.balls[id].q as Quaternion).slerp(source.q,blend)
	state_time += dt
	if stroke_time >= 0: stroke_time += dt

## Group / olympiad loading screen's line: who is in, or what went wrong.
func _loading_text() -> String:
	var text := String(rules.message)
	if host and (text.begins_with("Grupo online") or text.begins_with("Olimpíada")):
		return "%d de %d jogadores conectados" % [peers.size(), maxi(1, (olimp.get("seats", {}) as Dictionary).size())]
	if not host and (text.is_empty() or local_slot < 0) and not ("falhou" in text or "desconectou" in text):
		return "Conectando à partida do líder…"
	return text
