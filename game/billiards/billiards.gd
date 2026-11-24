extends Node3D
const PHYSICS := preload("res://game/billiards/physics.gd")
const RULES := preload("res://game/billiards/rules.gd")
const TABLE := preload("res://game/billiards/table.gd")
const MOTION := preload("res://game/billiards/motion.gd")
const LOOK := preload("res://game/avatar/avatar_look.gd")
const FRIENDS := preload("res://game/volleyball/catalog.gd")
const VISUAL := preload("res://game/ui/recanto/recanto_theme.gd")
const KEYS := preload("res://game/core/teclas_esportes.gd")
const PORT := 27648
var physics := PHYSICS.new()
var rules := RULES.new()
var settings := {}
var balls: Array[Node3D] = []
var actors: Array[MOTION] = []
var names: Array[String] = []
var chalk: Array[float] = []
var looks: Array[Dictionary] = []
var state := "aim"
var state_time := 0.0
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
var placement := PHYSICS.SPOTS[0]
var charging := false
var clock := 0.0
var stable := 0.0
var ai_wait := 0.0
var net_clock := 0.0
var local_slot := 0
var host := true
var network := ""
var peers := {1:0}
var api: SceneMultiplayer
var last_requests := {}
var remote_state := {}
var reward_sent := false
var camera: Camera3D
var camera_mode := 0
var camera_now := Vector3(2.8,4.4,4.1)
var aim_line: MeshInstance3D
var ghost: MeshInstance3D
var score_label: Label
var turn_label: Label
var status_label: Label
var chalk_label: Label
var controls_label: Label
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
var last_event := 0
var last_shot_events: Array[Dictionary] = []
var paused := false

func _ready() -> void:
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	settings = GameConfig.get_meta("sinuca_settings",{}).duplicate(true)
	network = String(settings.get("network",""))
	host = network != "join"
	local_slot = 0 if host else -1
	rules.setup(int(settings.get("size",1)))
	_build_room()
	_build_actors(rules.team_size*2)
	_build_ui()
	_build_network()
	_prepare_turn()
	if DisplayServer.get_name() != "headless": MusicManager.play("recanto_menu",0.6)

func _build_room() -> void:
	TABLE.build(self,physics)
	for id in 8: balls.append(TABLE.ball(self,id))
	var env := WorldEnvironment.new()
	var e := Environment.new()
	e.background_mode = Environment.BG_COLOR
	e.background_color = Color("#182b31")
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
	camera = Camera3D.new()
	camera.fov = 43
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
	cue_audio.stream = preload("res://game/billiards/sound.gd").impact(true)
	cue_audio.volume_db = -15
	add_child(cue_audio)
	collision_audio = AudioStreamPlayer.new()
	collision_audio.stream = preload("res://game/billiards/sound.gd").impact()
	add_child(collision_audio)

func _build_actors(count: int) -> void:
	for actor in actors:
		actor.cue.queue_free()
		actor.chalk_mesh.queue_free()
		actor.root.queue_free()
	actors.clear()
	chalk.clear()
	names.clear()
	looks.clear()
	var roster: Array = settings.get("roster",["Você","Luis","Hian","Edinho"])
	for i in count:
		var own := i == 0
		var title := String(roster[i]) if i < roster.size() else "Luis"
		var tint := VISUAL.CORAL if i%2 == 0 else VISUAL.MINT
		var look := LOOK.local_look() if own else (FRIENDS.bot_look(title,tint) if FRIENDS.BOTS.has(title) else LOOK.bot_look(i,tint))
		var actor := MOTION.new()
		actor.build(self,look,i)
		actors.append(actor)
		names.append("Você" if own else title)
		looks.append(look)
		chalk.append(0.55)
		var tag := Label3D.new()
		tag.name = "Name"
		tag.text = names[i]
		tag.pixel_size = 0.002
		tag.font_size = 48
		tag.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		tag.position.y = 1.9
		tag.modulate = tint
		actor.root.add_child(tag)

func _column(parent: Node, anchor: int, offset: Vector2, width: float) -> VBoxContainer:
	var panel := PanelContainer.new()
	parent.add_child(panel)
	panel.set_anchors_and_offsets_preset(anchor)
	panel.position += offset
	panel.custom_minimum_size.x = width
	panel.add_theme_stylebox_override("panel",VISUAL.surface(Color("#141e2bed"),16,16,Color("#3d655d")))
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

func _build_ui() -> void:
	var layer := CanvasLayer.new()
	add_child(layer)
	var root := Control.new()
	root.theme = VISUAL.build()
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(root)
	var top := _column(root,Control.PRESET_TOP_LEFT,Vector2(18,16),285)
	top.add_child(VISUAL.label("SINUCA BRASILEIRA",29,VISUAL.MINT,VISUAL.DISPLAY))
	score_label = VISUAL.label("",32,VISUAL.CREAM,VISUAL.NUMBERS)
	top.add_child(score_label)
	turn_label = VISUAL.label("",17)
	turn_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	top.add_child(turn_label)
	status_label = VISUAL.label("",15,VISUAL.MUTED)
	status_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	status_label.custom_minimum_size.x = 250
	top.add_child(status_label)
	var controls := _column(root,Control.PRESET_TOP_RIGHT,Vector2(-260,16),240)
	controls.add_child(VISUAL.label("SUA TACADA",24,VISUAL.YELLOW,VISUAL.DISPLAY))
	ball_picker = OptionButton.new()
	controls.add_child(VISUAL.label("Bola cantada",14,VISUAL.MUTED))
	controls.add_child(ball_picker)
	ball_picker.item_selected.connect(func(index): called = ball_picker.get_item_id(index))
	pocket_picker = OptionButton.new()
	for i in 6: pocket_picker.add_item("Caçapa %d" % (i+1))
	pocket_picker.item_selected.connect(func(index): pocket = index)
	controls.add_child(pocket_picker)
	bank_toggle = CheckButton.new()
	bank_toggle.text = "Via tabela"
	bank_toggle.tooltip_text = "Declare quando a branca tocar uma tabela antes da bola cantada."
	bank_toggle.toggled.connect(func(on): bank = on)
	controls.add_child(bank_toggle)
	spin_label = VISUAL.label("",15,VISUAL.MUTED)
	spin_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	controls.add_child(spin_label)
	spin_control = preload("res://game/billiards/spin_control.gd").new()
	spin_control.changed.connect(func(value):
		if _my_turn(): spin = value)
	controls.add_child(spin_control)
	var spin_row := HBoxContainer.new()
	controls.add_child(spin_row)
	_button(spin_row,"↶",func(): spin.x = clampf(spin.x-0.12,-0.7,0.7))
	_button(spin_row,"Centro",func(): spin = Vector2.ZERO)
	_button(spin_row,"↷",func(): spin.x = clampf(spin.x+0.12,-0.7,0.7))
	var vertical := HBoxContainer.new()
	controls.add_child(vertical)
	_button(vertical,"Puxar",func(): spin.y = clampf(spin.y-0.12,-0.7,0.7))
	_button(vertical,"Seguir",func(): spin.y = clampf(spin.y+0.12,-0.7,0.7))
	controls.add_child(VISUAL.label("FORÇA",13,VISUAL.MUTED,VISUAL.NUMBERS))
	power_bar = ProgressBar.new()
	power_bar.custom_minimum_size.y = 16
	power_bar.show_percentage = false
	controls.add_child(power_bar)
	var strength := HSlider.new()
	strength.min_value = 0.02
	strength.max_value = 1
	strength.step = 0.01
	strength.value = power
	strength.value_changed.connect(func(value): power = value)
	controls.add_child(strength)
	shot_button = _button(controls,"Dar tacada",_request_shot)
	chalk_label = VISUAL.label("",14,VISUAL.MUTED)
	chalk_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	controls.add_child(chalk_label)
	chalk_bar = ProgressBar.new()
	chalk_bar.custom_minimum_size.y = 12
	chalk_bar.show_percentage = false
	controls.add_child(chalk_bar)
	chalk_button = _button(controls,"Passar giz",func(): _command({"action":"chalk"}))
	place_button = _button(controls,"Confirmar branca no D",func(): _command({"action":"place","p":placement}))
	refuse_button = _button(controls,"Recusar jogada",func(): _command({"action":"refuse"}))
	accept_break = _button(controls,"Aceitar mesa após saída",func(): _command({"action":"break_accept"}))
	repeat_break = _button(controls,"Repetir saída bloqueada",func(): _command({"action":"break_repeat"}))
	_button(controls,"Câmera",func(): camera_mode = (camera_mode+1)%3)
	_button(controls,"Pausa / controles",func(): pause_menu.set_open(true))
	var footer := _column(root,Control.PRESET_BOTTOM_LEFT,Vector2(18,-140),660)
	var actions := HBoxContainer.new()
	footer.add_child(actions)
	shot_button.reparent(actions)
	chalk_button.reparent(actions)
	place_button.reparent(actions)
	controls_label = VISUAL.label("",14,VISUAL.MUTED)
	controls_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	controls_label.custom_minimum_size = Vector2(620,50)
	footer.add_child(controls_label)
	result_panel = PanelContainer.new()
	root.add_child(result_panel)
	result_panel.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	result_panel.position -= Vector2(180,95)
	var results := VBoxContainer.new()
	result_panel.add_child(results)
	results.add_child(VISUAL.label("FIM DA PARTIDA",38,VISUAL.YELLOW,VISUAL.DISPLAY))
	_button(results,"Jogar novamente",func(): _command({"action":"restart"}))
	_button(results,"Voltar aos esportes",_leave)
	result_panel.hide()
	pause_menu = preload("res://game/ui/pause_menu.tscn").instantiate()
	pause_menu.sports_style = true
	pause_menu.sport_label = "SINUCA"
	pause_menu.sport_color = VISUAL.MINT
	pause_menu.pauses_tree = network.is_empty()
	pause_menu.leave_override = _leave
	layer.add_child(pause_menu)
	pause_menu.set_key_sport("sinuca")

func _human(actor: int) -> bool:
	return actor in peers.values() if not network.is_empty() else (bool(settings.get("hotseat",false)) or actor == 0)

func _my_turn() -> bool:
	return state == "aim" and rules.winner < 0 and (local_slot == rules.turn if not network.is_empty() else _human(rules.turn))

func _request_shot() -> void:
	_command({"action":"shot","direction":Vector2.from_angle(angle),"power":power,"spin":spin.limit_length(0.72),"ball":called,"pocket":pocket,"bank":bank})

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
			rules.ball_in_hand = true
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
			if not rules.ball_in_hand or not data.get("p") is Vector2: return false
			if not physics.place(data.p,true): return false
			rules.ball_in_hand = false
			return true
		"refuse":
			if not rules.refuse(): return false
			_prepare_turn()
			return true
		"shot":
			if rules.ball_in_hand or not data.get("direction") is Vector2 or not data.get("spin") is Vector2: return false
			if not data.direction.is_finite() or not data.spin.is_finite() or data.direction.length_squared() < 0.5: return false
			if not (data.get("power") is float or data.get("power") is int) or not is_finite(data.power): return false
			if not data.get("ball") is int or not data.get("pocket") is int: return false
			if not rules.begin(physics.balls,data.ball,data.pocket,bool(data.get("bank",false))): return false
			shot_direction = data.direction.normalized()
			shot_power = clampf(data.power,0.02,1)
			shot_spin = data.spin.limit_length(0.72)
			angle = shot_direction.angle()
			shot_white = _world(physics.balls[0].p)
			state = "positioning"
			state_time = 0
			stroke_time = -1
			return true
	return false

func _physics_process(dt: float) -> void:
	if pause_menu != null and pause_menu.is_open() and network.is_empty(): return
	clock += dt
	if not host:
		_client_render(dt)
		return
	state_time += dt
	if stroke_time >= 0: stroke_time += dt
	match state:
		"positioning":
			if actors[rules.turn].stance > 0.96:
				state = "stroke"
				state_time = 0
				stroke_time = 0
		"chalking":
			if state_time >= 1.2:
				chalk[rules.turn] = 1.0
				state = "aim"
				ai_wait = 1.5
		"stroke":
			if state_time >= 0.22:
				var impact := physics.shoot(shot_direction,shot_power,shot_spin,chalk[rules.turn])
				if impact.is_empty():
					state = "aim"
				else:
					chalk[rules.turn] = impact.chalk
					if impact.miscue: rules.message = "Escorregada da ponteira • giz insuficiente para esse efeito"
					state = "rolling"
					stable = 0
					last_event = 0
					cue_audio.play()
		"rolling":
			physics.advance(dt)
			_play_contacts()
			stable = stable+dt if not physics.moving() else 0.0
			if stable >= 0.3: _resolve()
		"aim":
			if not _human(rules.turn): _cpu(dt)
		"break_choice":
			if not _human(rules.turn): _accept_command(rules.turn,{"action":"break_repeat"})
	if not network.is_empty():
		net_clock += dt
		if net_clock >= 0.05:
			_snap.rpc(_snapshot())
			net_clock = 0

func _prepare_turn() -> void:
	ai_wait = 1.6
	stroke_time = -1
	charging = false
	spin = Vector2.ZERO
	bank = false
	if bank_toggle != null: bank_toggle.set_pressed_no_signal(false)
	var targets := rules.legal_targets(physics.balls)
	called = targets[0] if not targets.is_empty() else 7
	placement = physics.balls[0].p if physics.balls[0].live else PHYSICS.SPOTS[0]
	if rules.ball_in_hand:
		for i in 100:
			var p := PHYSICS.D_CENTER+Vector2(sin(i*2.4),absf(cos(i*2.4)))*minf(0.20,0.012*i)
			if physics.can_place(p,true):
				placement = p
				break
	angle = (physics.balls[called].p-placement).angle()
	_refresh_targets()

func _refresh_targets() -> void:
	ball_picker.clear()
	for id in rules.legal_targets(physics.balls):
		ball_picker.add_item("%d • %s" % [id,["Branca","Vermelha","Amarela","Verde","Marrom","Azul","Rosa","Preta"][id]],id)
		if id == called: ball_picker.select(ball_picker.item_count-1)

func _respot(id: int) -> void:
	var candidates: Array[Vector2] = [PHYSICS.SPOTS[id]]
	for i in range(7,0,-1): candidates.append(PHYSICS.SPOTS[i])
	candidates.append(PHYSICS.D_CENTER+Vector2(0,PHYSICS.D_RADIUS))
	# If all marks are blocked, search the nearest free longitudinal point.
	for i in 100:
		candidates.append(PHYSICS.SPOTS[id]+Vector2(0,-i*PHYSICS.R*0.25))
		candidates.append(PHYSICS.SPOTS[id]+Vector2(0,i*PHYSICS.R*0.25))
	for p in candidates:
		var blocked := absf(p.x) > PHYSICS.HALF.x-PHYSICS.R or absf(p.y) > PHYSICS.HALF.y-PHYSICS.R
		for b in physics.balls:
			if b.id != id and b.live and (b.p as Vector2).distance_to(p) < 2*PHYSICS.R+0.0001: blocked = true
		if not blocked:
			physics.balls[id].merge({"p":p,"v":Vector2.ZERO,"w":Vector3.ZERO,"live":true,"pocket":-1},true)
			return

func _resolve() -> void:
	last_shot_events = physics.events.duplicate(true)
	var opening := rules.breaking
	var verdict := rules.resolve(physics.events,physics.balls)
	if verdict.rerack: physics.rack()
	else:
		var respots: Array = verdict.respot
		respots.sort()
		respots.reverse()
		for id in respots: _respot(id)
	state = "finished" if rules.winner >= 0 else "aim"
	if opening and not verdict.rerack and not _opening_clear():
		state = "break_choice"
		rules.message = "Saída encobriu um lado da bola 1 • oponente pode aceitar a mesa ou repetir"
	_prepare_turn()
	if state == "finished": _reward()

func _opening_clear() -> bool:
	var white: Vector2 = physics.balls[0].p
	var red: Vector2 = physics.balls[1].p
	var along := white.direction_to(red)
	var side := Vector2(-along.y,along.x)
	for edge in [-1,1]:
		var target: Vector2 = red+side*2*PHYSICS.R*edge
		for b in physics.balls:
			if b.live and b.id not in [0,1] and Geometry2D.get_closest_point_to_segment(b.p,white,target).distance_to(b.p) < 2*PHYSICS.R: return false
	return true

func _cpu(dt: float) -> void:
	ai_wait -= dt
	if ai_wait > 0: return
	if rules.ball_in_hand:
		_accept_command(rules.turn,{"action":"place","p":placement})
		ai_wait = 0.7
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
		var red: Vector2 = physics.balls[1].p
		var line := cue.direction_to(red)
		var thin := red+Vector2(-line.y,line.x)*PHYSICS.R*1.5
		angle = cue.direction_to(thin).angle()
		_accept_command(rules.turn,{"action":"shot","direction":Vector2.from_angle(angle),"power":0.22,"spin":Vector2.ZERO,"ball":1,"pocket":0,"bank":false})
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
	angle = cue.direction_to(target).angle()
	var force := clampf(0.19+cue.distance_to(target)*0.11+physics.balls[selected].p.distance_to(PHYSICS.POCKETS[pocket])*0.07,0.20,0.63)
	_accept_command(rules.turn,{"action":"shot","direction":Vector2.from_angle(angle),"power":force,"spin":Vector2.ZERO,"ball":called,"pocket":pocket,"bank":best>12})

func _unhandled_input(event: InputEvent) -> void:
	if KEYS.pressed("sinuca","camera",event): camera_mode = (camera_mode+1)%3
	if not _my_turn() or pause_menu.is_open(): return
	if KEYS.pressed("sinuca","giz",event): _command({"action":"chalk"})
	if KEYS.pressed("sinuca","recusar",event): _command({"action":"refuse"})
	if KEYS.pressed("sinuca","confirmar",event) and rules.ball_in_hand: _command({"action":"place","p":placement})
	if KEYS.is_command("sinuca","tacar",event):
		if KEYS.pressed("sinuca","tacar",event):
			if rules.ball_in_hand: _command({"action":"place","p":placement})
			else:
				charging = true
				power = 0.02
		elif charging:
			charging = false
			_request_shot()
	if event is InputEventMouseMotion:
		var world := _mouse_table(event.position)
		if rules.ball_in_hand: placement = world
		elif not charging: angle = (world-(physics.balls[0].p as Vector2)).angle()
	if event is InputEventMouseButton and event.pressed:
		if event.button_index == MOUSE_BUTTON_WHEEL_UP: power = minf(1,power+0.025)
		if event.button_index == MOUSE_BUTTON_WHEEL_DOWN: power = maxf(0.02,power-0.025)

func _mouse_table(pixel: Vector2) -> Vector2:
	var origin := camera.project_ray_origin(pixel)
	var ray := camera.project_ray_normal(pixel)
	if absf(ray.y) < 0.0001: return placement
	var hit := origin+ray*((TABLE.H+PHYSICS.R-origin.y)/ray.y)
	return Vector2(hit.x,hit.z)

func _world(p: Vector2) -> Vector3:
	return Vector3(p.x,TABLE.H+PHYSICS.R,p.y)

func _process(dt: float) -> void:
	if not is_instance_valid(pause_menu): return
	if pause_menu.is_open() and network.is_empty(): return
	if _my_turn() and not pause_menu.is_open():
		var move := KEYS.move("sinuca")
		if rules.ball_in_hand: placement += move*dt*0.35
		else:
			angle += move.x*dt*(0.12 if KEYS.held("sinuca","precisao") else 0.8)
			power = clampf(power-move.y*dt*0.3,0.02,1)
		var english := KEYS.stick(JOY_AXIS_RIGHT_X,JOY_AXIS_RIGHT_Y)
		if english.length_squared() > 0.02: spin = (spin+Vector2(english.x,-english.y)*dt*0.5).limit_length(0.72)
		if charging: power = minf(1,power+dt*0.55)
	for id in 8:
		var b := physics.balls[id]
		balls[id].visible = b.live
		balls[id].position = _world(b.p)
		(balls[id].get_child(0) as Node3D).quaternion = b.q
	var white := shot_white if state in ["positioning","stroke","rolling"] else _world(placement if rules.ball_in_hand else physics.balls[0].p)
	var d := Vector3(shot_direction.x,0,shot_direction.y) if state in ["positioning","stroke","rolling"] else Vector3(cos(angle),0,sin(angle))
	var back := -d
	var t := INF
	if absf(back.x) > 0.0001: t = minf(t,((0.95 if back.x > 0 else -0.95)-white.x)/back.x)
	if absf(back.z) > 0.0001: t = minf(t,((1.60 if back.z > 0 else -1.60)-white.z)/back.z)
	var behind := white+back*t
	behind.y = 0
	var active_goal := MOTION.nearest(behind)
	for i in actors.size():
		var active := i == rules.turn and state in ["aim","positioning","stroke","chalking","rolling"]
		var rest_goal := (active_goal+MOTION.PERIMETER*0.5+i*0.75) if not active else active_goal
		actors[i].update(dt,rest_goal,white,active and (state != "rolling" or stroke_time < 0.85),white,d,stroke_time if active and stroke_time >= 0 and stroke_time < 0.8 else 0,state_time if active and state == "chalking" else 0)
		actors[i].cue.visible = active
	var target_camera := Vector3(2.8,4.4,4.1)
	var focus := Vector3(0,0.6,0)
	if camera_mode == 1: target_camera = Vector3(0,5.4,0.01)
	elif camera_mode == 2:
		focus = white+d*0.5
		target_camera = white-d*1.7+Vector3.UP*1.05
	camera_now = camera_now.lerp(target_camera,1-exp(-dt*4))
	camera.look_at_from_position(camera_now,focus,Vector3.UP)
	_draw_aim()
	_hud()

func _draw_aim() -> void:
	var visible_aim := _my_turn() and not rules.ball_in_hand
	aim_line.visible = visible_aim
	ghost.visible = _my_turn() and rules.ball_in_hand
	ghost.position = _world(placement)
	ghost.material_override.albedo_color = Color(0.4,1,0.7,0.5) if physics.can_place(placement,true) else Color(1,0.2,0.2,0.5)
	if not visible_aim: return
	var start: Vector2 = physics.balls[0].p
	var d := Vector2.from_angle(angle)
	var distance := 2.8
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
	var mesh := ImmediateMesh.new()
	mesh.surface_begin(Mesh.PRIMITIVE_LINES)
	mesh.surface_add_vertex(_world(start))
	mesh.surface_add_vertex(_world(start+d*minf(distance,0.65)))
	if object >= 0 and distance < 0.65:
		var at: Vector2 = physics.balls[object].p
		var normal := (at-(start+d*distance)).normalized()
		mesh.surface_add_vertex(_world(at))
		mesh.surface_add_vertex(_world(at+normal*0.18))
	mesh.surface_end()
	aim_line.mesh = mesh
	var mat := TABLE.material(Color("#fff1bd"))
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	aim_line.material_override = mat

func _hud() -> void:
	score_label.text = "%02d  ×  %02d" % [rules.scores[0],rules.scores[1]]
	var turn_name := names[rules.turn] if rules.turn < names.size() else "Jogador"
	turn_label.text = "%s • equipe %d\nBola da vez: %d" % [turn_name,rules.turn%2+1,rules.lowest(physics.balls)]
	status_label.text = rules.message+"\n"+rules.phase_label()
	if network == "host": status_label.text += "\nLAN • porta %d • %d/%d pessoas" % [PORT,peers.size(),actors.size()]
	elif network == "join" and local_slot < 0: status_label.text = rules.message if state == "waiting" else "Conectando à sala…"
	var quality := chalk[rules.turn] if rules.turn < chalk.size() else 0.0
	chalk_label.text = "GIZ %d%% • %s" % [roundi(quality*100),"aplicando…" if state == "chalking" else "mais aderência para efeitos"]
	chalk_bar.value = quality*100
	chalk_button.text = "Passar giz • %d%%" % roundi(quality*100)
	power_bar.value = power*100
	spin_label.text = "Efeito: lateral %+.0f%% / vertical %+.0f%%" % [spin.x*100,spin.y*100]
	if spin_control.hit_point != spin or spin_control.coverage != quality:
		spin_control.hit_point = spin
		spin_control.coverage = quality
		spin_control.queue_redraw()
	shot_button.disabled = not _my_turn() or rules.ball_in_hand
	chalk_button.disabled = not _my_turn()
	place_button.visible = _my_turn() and rules.ball_in_hand
	refuse_button.visible = _my_turn() and rules.can_refuse
	var choose_break := state == "break_choice" and (local_slot == rules.turn if not network.is_empty() else _human(rules.turn))
	accept_break.visible = choose_break
	repeat_break.visible = choose_break
	ball_picker.disabled = not _my_turn()
	pocket_picker.disabled = not _my_turn()
	controls_label.text = KEYS.fill("sinuca","Mouse: mirar • {tacar}: segurar/soltar tacada • {giz}: giz\n{mover}: ajuste fino / colocar branca • {precisao}: precisão • {camera}: câmera • Esc: pausa")
	result_panel.visible = rules.winner >= 0

func _play_contacts() -> void:
	var volume := 0.0
	for i in range(last_event,physics.events.size()): volume = maxf(volume,float(physics.events[i].get("speed",0)))
	last_event = physics.events.size()
	if volume > 0.08 and not collision_audio.playing:
		collision_audio.volume_db = clampf(-20+linear_to_db(volume),-35,-8)
		collision_audio.pitch_scale = 1.6
		collision_audio.play()

func _reward() -> void:
	if reward_sent or bool(settings.get("hotseat",false)) or DisplayServer.get_name() == "headless": return
	reward_sent = true
	preload("res://game/core/progresso_atleta.gd").finish_match(rules.winner == local_slot%2,{"sport":"sinuca","mode":"%dx%d" % [rules.team_size,rules.team_size],"score":"%d × %d" % [rules.scores[0],rules.scores[1]]})

func _leave() -> void:
	get_tree().paused = false
	if api != null and api.multiplayer_peer != null: api.multiplayer_peer.close()
	GameConfig.set_meta("sinuca_return",true)
	GameConfig.goto_scene("res://game/ui/menu.tscn")

func _build_network() -> void:
	if network.is_empty(): return
	api = SceneMultiplayer.new()
	get_tree().set_multiplayer(api,get_path())
	var peer := ENetMultiplayerPeer.new()
	var error := peer.create_server(PORT,actors.size()-1) if host else peer.create_client(String(settings.get("address","127.0.0.1")),PORT)
	if error != OK:
		rules.message = "Não foi possível abrir a conexão: %s" % error_string(error)
		state = "waiting"
		return
	api.multiplayer_peer = peer
	api.connected_to_server.connect(func(): _join.rpc_id(1,LOOK.local_look()))
	api.connection_failed.connect(func(): rules.message = "Conexão falhou • confira IP, porta e firewall"; state = "waiting")
	api.server_disconnected.connect(func(): rules.message = "O anfitrião desconectou"; state = "waiting"; local_slot = -1)
	api.peer_disconnected.connect(func(id): peers.erase(id); last_requests.erase(id))

@rpc("any_peer","call_remote","reliable")
func _join(look: Dictionary) -> void:
	if not host: return
	var sender := api.get_remote_sender_id()
	if peers.has(sender): return
	for slot in range(1,actors.size()):
		if slot not in peers.values():
			peers[sender] = slot
			looks[slot] = LOOK.clean(look)
			names[slot] = "Jogador %d" % (slot+1)
			if DisplayServer.get_name() != "headless": LOOK.apply(actors[slot].root.get_node("SportsAvatar"),looks[slot])
			_assign.rpc_id(sender,slot,actors.size())
			_snap.rpc_id(sender,_snapshot())
			return

@rpc("authority","call_remote","reliable")
func _assign(slot: int, count: int) -> void:
	local_slot = slot
	if count != actors.size(): _build_actors(clampi(count,2,4))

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
	var data := {"rules":rules.snapshot(),"balls":physics.balls,"state":state,"time":state_time,"stroke":stroke_time,"direction":shot_direction,"white":shot_white,"chalk":chalk,"names":names,"looks":looks,"angle":angle,"called":called,"pocket":pocket}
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
	names.assign(data.names)
	for i in mini(actors.size(),data.looks.size()):
		if looks[i] != data.looks[i]:
			looks[i] = data.looks[i]
			if DisplayServer.get_name() != "headless": LOOK.apply(actors[i].root.get_node("SportsAvatar"),looks[i])
		(actors[i].root.get_node("Name") as Label3D).text = names[i]
	if old_turn != rules.turn or (old_state != "aim" and state == "aim"): _prepare_turn()
	remote_state = data
	for id in 8:
		physics.balls[id].live = data.balls[id].live
		physics.balls[id].v = data.balls[id].v
		if state == "aim": physics.balls[id].p = data.balls[id].p
	if not _my_turn(): angle = data.angle
	if old_state != "rolling" and state == "rolling": cue_audio.play()
	if state == "finished": _reward()

func _client_render(dt: float) -> void:
	if remote_state.is_empty(): return
	var blend := 1-exp(-dt*30)
	for id in 8:
		var source: Dictionary = remote_state.balls[id]
		physics.balls[id].p = (physics.balls[id].p as Vector2).lerp(source.p,blend)
		physics.balls[id].w = source.w
		physics.balls[id].q = (physics.balls[id].q as Quaternion).slerp(source.q,blend)
	state_time += dt
	if stroke_time >= 0: stroke_time += dt
