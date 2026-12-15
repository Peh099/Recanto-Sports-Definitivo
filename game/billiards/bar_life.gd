extends Node3D
## The bar's interactive objects while strolling round the pool room: jukebox,
## TV, lamps, chairs, counter (drinks, snacks, bell), the cap game, taunts,
## the dog and the photo wall. Walk up to one and use {giz} (and {recusar} for
## its second action).
##
## The rules are in bar_state.gd. The host decides (like the chalkboard): a
## guest asks with _ask, the host checks and the result reaches everyone in
## the match snapshot; what only happens once (sounds, gestures, a thrown cap)
## goes out as _effect.

## Where one stands to use the TV.
const TV_SPOT := Vector3(-4.7, 0, 0)
const STATE := preload("res://game/billiards/bar_state.gd")
const PROPS := preload("res://game/billiards/bar_props.gd")
const ROOM := preload("res://game/billiards/bar_room.gd")
const TV := preload("res://game/billiards/bar_tv.gd")
const DOG := preload("res://game/billiards/bar_dog.gd")
const PHOTOS := preload("res://game/billiards/bar_photos.gd")
const YOUTUBE := preload("res://game/billiards/bar_youtube.gd")
const T := preload("res://game/billiards/table.gd")
const KEYS := preload("res://game/core/teclas_esportes.gd")
const V := preload("res://game/ui/recanto/recanto_theme.gd")
const SFX := "res://game/audio/sfx/sinuca/bar_%s.wav"
## Who plays the cap game stands here and throws from this height.
const THROW_SPOT := Vector3(-3.30, 0, -1.9)
const THROW_FROM := Vector3(-3.35, 1.30, -1.9)
const THROW_EYE := Vector3(-3.0, 1.55, -1.9)
## Looking straight at the cup from THROW_EYE (walk_pitch), and the loft that
## drops a cap into it from there.
const THROW_PITCH := 0.353
const THROW_LOFT := 0.89
## The aim shows only the first stretch of the flight: the rest is for the
## player to judge.
const AIM_DOTS := 9
const AIM_STEP := 3
const TV_STEP := 1.0 / 20.0

var game: Node
var state := STATE.new()
var dog := DOG.new()
var photos := PHOTOS.new()
var youtube := YOUTUBE.new()
var environment: Environment
var sun: DirectionalLight3D
var screen := TV.new()
var _view := SubViewport.new()
var _tv_light: OmniLight3D
var _tv_wait := 0.0
var _juke := {}
var _cord: Node3D
var _cord_pull := 0.0
var _best: Label3D
var _lamps: Array = []
var _table_lights: Array = []
var _base := {}
var _prompt: Label
var _prompt_panel: Control
var _aim: MultiMeshInstance3D
var _clock := 0.0
var _heard_change := 0
var _heard_on := true
var _sat := false
var _throwing := false
var _cap_wait := 0.0
var _note := ""
var _note_left := 0.0
var _props := {}
var _taunted := {}
var _live_before := 0
var _state_before := ""
var _winner_before := -1
var _portrait_wait := -1.0

func setup(owner_game: Node, env: Environment, sunlight: DirectionalLight3D) -> void:
	game = owner_game
	environment = env
	sun = sunlight

func _ready() -> void:
	_juke = PROPS.jukebox(self)
	_cord = PROPS.cord(self)
	PROPS.counter(self)
	_best = PROPS.text(self, "", PROPS.CUP + Vector3(0.24, -0.16, 0), 44, ROOM.CREAM)
	_best.rotation.y = PI / 2
	dog.rng.randomize()
	add_child(dog)
	if DisplayServer.get_name() != "headless": photos.folder = AppData.path("sinuca_fotos")
	add_child(photos)
	youtube.name = "YouTube"
	youtube.bar = self
	youtube.game = game
	add_child(youtube)
	screen.game = game
	screen.size = TV.SIZE
	_view.size = TV.SIZE
	_view.render_target_update_mode = SubViewport.UPDATE_DISABLED
	_view.add_child(screen)
	add_child(_view)
	var face := MeshInstance3D.new()
	var quad := QuadMesh.new()
	quad.size = Vector2(2.02, 0.98)
	face.mesh = quad
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_texture = _view.get_texture()
	face.material_override = mat
	face.position = Vector3(-ROOM.HALF.x - 0.418, 1.55, 0)
	face.rotation.y = PI / 2
	add_child(face)
	for light: OmniLight3D in game.find_children("*", "OmniLight3D", true, false):
		if light.is_in_group("bar_luminaria"): _lamps.append(light)
		elif light.is_in_group("bar_mesa"): _table_lights.append(light)
		elif light.is_in_group("bar_tv"): _tv_light = light
	_base = {"ambient": environment.ambient_light_energy, "sky": environment.background_color, "sun": sun.light_energy,
		"lamp": (_lamps[0] as OmniLight3D).light_energy, "range": (_lamps[0] as OmniLight3D).omni_range, "table": (_table_lights[0] as OmniLight3D).light_energy}
	_aim = MultiMeshInstance3D.new()
	var dot := SphereMesh.new()
	dot.radius = 0.008
	dot.height = 0.016
	_aim.multimesh = MultiMesh.new()
	_aim.multimesh.transform_format = MultiMesh.TRANSFORM_3D
	_aim.multimesh.mesh = dot
	_aim.multimesh.instance_count = AIM_DOTS
	var dots := T.material(Color("#fff1bd"))
	dots.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_aim.material_override = dots
	add_child(_aim)
	var layer := CanvasLayer.new()
	add_child(layer)
	var root := Control.new()
	root.theme = V.build()
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(root)
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var column: VBoxContainer = preload("res://game/billiards/hud.gd").panel(root, Control.PRESET_CENTER_BOTTOM, Vector2(0, -56), 0, 0.72, 10)
	_prompt = V.label("", 20, V.CREAM, V.DISPLAY)
	_prompt.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	column.add_child(_prompt)
	_prompt_panel = column.get_parent()
	_prompt_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_prompt_panel.hide()

# ------------------------------------------------------------- what is near ---

## The objects in reach of whoever strolls: id -> floor spot.
func spots() -> Dictionary:
	var found := {"jukebox": Vector3(ROOM.JUKEBOX.x, 0, 5.1), "tv": TV_SPOT, "luz": PROPS.CORD,
		"sino": Vector3(-4.7, 0, PROPS.BELL.z), "pedido": Vector3(-4.7, 0, PROPS.ORDER.z),
		"tampinhas": Vector3(-4.7, 0, PROPS.CUP.z), "fotos": Vector3(4.6, 0, PHOTOS.SPOT.z),
		"cachorro": Vector3(dog.at.x, 0, dog.at.y)}
	for i in STATE.SEATS.size():
		if i not in state.seats.values(): found["cadeira%d" % i] = Vector3(3.3, 0, STATE.SEATS[i].z)
	return found

## The object to use from [param at] looking along [param forward]: the
## nearest within [param reach], those ahead first, none behind; "" for none.
static func pick(at: Vector3, forward: Vector3, places: Dictionary, reach: float) -> String:
	var best := ""
	var best_score := INF
	for id: String in places:
		var way: Vector3 = places[id] - at
		way.y = 0.0
		var gap := way.length()
		if gap > reach: continue
		var ahead := 1.0 if gap < 0.35 else way.normalized().dot(forward)
		if ahead < 0.1: continue
		var score := gap - ahead * 0.8
		if score < best_score:
			best_score = score
			best = id
	return best

## Metres from the local person to the TV's spot.
func tv_gap() -> float:
	var way: Vector3 = TV_SPOT - game.actors[_slot()].root.position
	return Vector2(way.x, way.z).length()

## Strolling within [param reach] of the TV, turned to it and with free hands.
func facing_tv(reach: float) -> bool:
	if not game.walking_free or busy() or state.seat_of(_slot()) >= 0 or state.caps.has(_slot()): return false
	var forward := Vector3(cos(game.walk_angle), 0, sin(game.walk_angle))
	return forward.x < -0.6 and pick(game.actors[_slot()].root.position, forward, {"tv": TV_SPOT}, reach) == "tv"

func _slot() -> int:
	return game._walk_slot()

func near() -> String:
	if not game.walking_free or busy() or state.seat_of(_slot()) >= 0: return ""
	var forward := Vector3(cos(game.walk_angle), 0, sin(game.walk_angle))
	return pick(game.actors[_slot()].root.position, forward, spots(), STATE.value("alcance_m", 1.15))

## What the prompt offers now: [[command, label], ...].
func offers() -> Array:
	if not game.walking_free: return []
	var slot := _slot()
	if youtube.watching: return [["giz", "Parar de assistir"], ["recusar", "Pôr outro vídeo"]]
	if photos.viewing >= 0:
		return [["giz", "Próxima foto"], ["recusar", "Fechar"]]
	if state.caps.has(slot):
		var round_now: Dictionary = state.caps[slot]
		if int(round_now.left) <= 0: return [["giz", "Outra rodada"], ["recusar", "Sair"]]
		return [["tacar", "Jogar tampinha (%d)" % int(round_now.left)], ["recusar", "Sair"]]
	var sip := []
	if state.items.has(slot):
		sip = [["recusar", "Beber um gole" if state.items[slot].kind == STATE.DRINK else "Comer um pouco"]]
	if state.seat_of(slot) >= 0: return [["giz", "Levantar"]] + sip
	var id := near()
	if id.begins_with("cadeira"): return [["giz", "Sentar"]] + sip
	match id:
		"jukebox": return [["giz", "Trocar a música" if state.juke_on else "Ligar com outra música"], ["recusar", "Desligar o som" if state.juke_on else "Ligar o som"]]
		"tv": return [["giz", "Assistir na TV" if _video_here() else "Mudar de canal"], ["recusar", "YouTube"]]
		"luz": return [["giz", "Puxar a cordinha"], ["recusar", "Mudar a cor"]]
		"sino": return [["giz", "Tocar o sino"]] + sip
		"pedido": return [["giz", "Pedir refrigerante"], ["recusar", "Pedir petisco"]]
		"tampinhas": return [["giz", "Jogar tampinha no copo"]] + sip
		"fotos": return ([["giz", "Ver as fotos"]] if not photos.photos.is_empty() else []) + sip
		"cachorro": return [["giz", "Fazer carinho"]] + sip
	if game.board.nearby(): return [["giz", "Pegar o giz da lousa"]] + sip
	return sip

## The photo album or the TV's menu is open, or the TV is being watched: no
## walking or looking around, and the mouse is free.
func busy() -> bool:
	return photos.viewing >= 0 or youtube.menu.visible or youtube.watching

## A video is on and this person may see it on the TV.
func _video_here() -> bool:
	return youtube.can_embed and youtube.accepted and state.tv == youtube.CHANNEL and not youtube.state.now.is_empty()

## Sitting or throwing caps: the feet stay where they are.
func holds_feet() -> bool:
	return state.seat_of(_slot()) >= 0 or state.caps.has(_slot())

# -------------------------------------------------------------------- input ---

## True when the event was used here.
func handle(event: InputEvent) -> bool:
	if not game.walking_free or game.pause_menu.is_open(): return false
	if youtube.menu.visible:
		if KEYS.is_pause(event): youtube.close_menu()
		return event is InputEventKey or event is InputEventJoypadButton
	if youtube.watching:
		if KEYS.is_pause(event) or KEYS.pressed("sinuca", "giz", event):
			youtube.leave_tv()
			return true
		if KEYS.pressed("sinuca", "recusar", event):
			youtube.open_menu()
			return true
		return false
	if photos.viewing >= 0 and KEYS.is_pause(event):
		photos.close()
		return true
	for taunt in [["aplaudir", "aplaudir"], ["bater_taco", "taco"]]:
		if KEYS.pressed("sinuca", taunt[0], event):
			if not state.caps.has(_slot()): ask(taunt[1])
			return true
	var main: bool = KEYS.pressed("sinuca", "giz", event)
	var second: bool = KEYS.pressed("sinuca", "recusar", event)
	var slot := _slot()
	if state.caps.has(slot):
		if main or KEYS.pressed("sinuca", "tacar", event):
			if int(state.caps[slot].left) <= 0: ask("tampinhas")
			elif _cap_wait <= 0.0:
				_cap_wait = 0.9
				ask("lancar", 0, throw_velocity(game.walk_angle, game.walk_pitch, _clock))
			return true
		if second: ask("largar_tampinhas")
		return second
	if not main and not second: return false
	if photos.viewing >= 0:
		if main: photos.advance()
		else: photos.close()
		return true
	if state.seat_of(slot) >= 0 and main:
		ask("levantar")
		return true
	var id := near()
	if main:
		if id.begins_with("cadeira"): ask("sentar", int(id.trim_prefix("cadeira")))
		else:
			match id:
				"jukebox": ask("musica")
				"tv":
					if _video_here(): youtube.watch_tv()
					else: ask("tv")
				"luz": ask("luz")
				"sino": ask("sino")
				"pedido": ask(STATE.DRINK)
				"tampinhas": ask("tampinhas")
				"cachorro": ask("carinho")
				"fotos":
					if not photos.photos.is_empty(): photos.advance()
				_: return false
		return true
	match id:
		"jukebox": ask("som")
		"luz": ask("cor")
		"pedido": ask(STATE.SNACK)
		"tv": youtube.open_menu()
		_:
			if not state.items.has(slot): return false
			ask("gole")
	return true

## The cap's velocity for a look ([param angle], [param pitch]), the hand
## swaying with [param time].
static func throw_velocity(angle: float, pitch: float, time: float) -> Vector3:
	var sway := STATE.value("tampinha_balanco", 0.045)
	var yaw := angle + sin(time * 1.9) * sway
	var loft := clampf(THROW_LOFT + (THROW_PITCH - pitch) * 0.8 + sin(time * 2.7 + 1.0) * sway * 2.0, 0.2, 1.25)
	return Vector3(cos(yaw) * cos(loft), sin(loft), sin(yaw) * cos(loft)) * STATE.value("tampinha_velocidade", 3.6)

# ------------------------------------------------------------------ network ---

func ask(action: String, arg := 0, velocity := Vector3.ZERO) -> void:
	if game.network.is_empty() or game.host: perform(_slot(), action, arg, velocity)
	elif game.local_slot >= 0: _ask.rpc_id(1, action, arg, velocity)

@rpc("any_peer", "call_remote", "reliable")
func _ask(action: String, arg: int, velocity: Vector3) -> void:
	if game.host: perform(int(game.peers.get(multiplayer.get_remote_sender_id(), -1)), action, arg, velocity)

## Where [param action] happens: the spot its athlete must stand by, INF for
## what is done anywhere.
func _place(action: String, arg: int) -> Vector3:
	var id: String = {"musica": "jukebox", "som": "jukebox", "tv": "tv", "luz": "luz", "cor": "luz", "sino": "sino",
		STATE.DRINK: "pedido", STATE.SNACK: "pedido", "tampinhas": "tampinhas", "carinho": "cachorro"}.get(action, "")
	if action == "sentar": id = "cadeira%d" % arg
	return spots().get(id, Vector3.ZERO) if not id.is_empty() else Vector3.INF

## Whether [param slot] strolls near enough to the place of [param action].
func within(slot: int, action: String, arg := 0) -> bool:
	if not game.walkers.has(slot): return false
	var place := _place(action, arg)
	var at: Vector3 = game.walkers[slot]
	# A little more reach than the walker's own: its spot arrives 10x a second.
	return not place.is_finite() or Vector2(at.x - place.x, at.z - place.z).length() <= STATE.value("alcance_m", 1.15) + 0.6

## Host (or a local match): does [param action] for [param slot] if it can.
func perform(slot: int, action: String, arg := 0, velocity := Vector3.ZERO) -> bool:
	if not game.walkers.has(slot): return false
	var at: Vector3 = game.walkers[slot]
	if action == "sentar" and (arg < 0 or arg >= STATE.SEATS.size()): return false
	if not state.caps.has(slot) and not within(slot, action, arg): return false
	if action in STATE.TAUNTS or action == "carinho":
		if _clock - float(_taunted.get(slot, -INF)) < STATE.value("provocacao_intervalo_s", 1.2): return false
		_taunted[slot] = _clock
		if action == "carinho": dog.pet(Vector2(at.x, at.z))
		elif action == "sino": dog.wake()
		_send(action, slot, Vector3.ZERO)
		return true
	if action == "lancar":
		if not velocity.is_finite() or absf(velocity.length() - STATE.value("tampinha_velocidade", 3.6)) > 0.05: return false
		var scored: bool = STATE.cap_flight(THROW_FROM, velocity, PROPS.CUP).scored
		var result := state.throw_cap(slot, scored, game.names[slot])
		if result.is_empty(): return false
		_send("recorde" if result.record and int(result.left) == 0 else "lancar", slot, velocity)
		return true
	if not state.act(slot, action, arg): return false
	_send(action, slot, Vector3.ZERO)
	return true

func _send(action: String, slot: int, data: Vector3) -> void:
	_effect(action, slot, data)
	if not game.network.is_empty(): _effect.rpc(action, slot, data)

## What is seen and heard once, on every computer.
@rpc("authority", "call_remote", "reliable")
func _effect(action: String, slot: int, data: Vector3) -> void:
	if slot < 0 or slot >= game.actors.size(): return
	var actor = game.actors[slot]
	var here: Vector3 = actor.root.global_position + Vector3.UP
	match action:
		"aplaudir":
			actor.start_gesture("aplaudir")
			_sound("palmas", here)
		"taco":
			actor.start_gesture("taco")
			_sound("taco", here)
		"sino": _sound("sino", PROPS.BELL)
		"musica", "som": _sound("botao", ROOM.JUKEBOX + Vector3.UP)
		"tv": _sound("botao", Vector3(-4.8, 1.5, 0))
		"luz", "cor":
			_cord_pull = 1.0
			_sound("luz", PROPS.CORD + Vector3.UP * 1.6)
		STATE.DRINK: _sound("lata", PROPS.ORDER)
		STATE.SNACK: _sound("petisco", PROPS.ORDER)
		"gole":
			actor.sip_time = 0.0
			_sound("petisco" if state.items.get(slot, {}).get("kind", "") == STATE.SNACK else "lata", here, -9.0)
		"carinho":
			_sound("latido", Vector3(dog.at.x, 0.4, dog.at.y))
			_hearts(Vector3(dog.at.x, 0.55, dog.at.y))
		"lancar", "recorde": _fly(data, action == "recorde", slot)

func _sound(kind: String, at: Vector3, louder := 0.0) -> void:
	if DisplayServer.get_name() == "headless": return
	var player := AudioStreamPlayer3D.new()
	player.stream = load(SFX % kind)
	player.bus = "sfx" if AudioServer.get_bus_index("sfx") >= 0 else "Master"
	player.unit_size = 4.0
	player.volume_db = -6.0 + louder
	# Whoever is lining up a shot hears the room further away.
	if not game.walking_free and game.state in ["aim", "positioning", "stroke"]:
		player.volume_db += STATE.value("volume_tacada_db", -10.0)
	add_child(player)
	player.global_position = at
	player.finished.connect(player.queue_free)
	player.play()

func _hearts(at: Vector3) -> void:
	for i in 3:
		var heart := PROPS.text(self, "♥", at + Vector3((i - 1) * 0.14, 0, 0), 60, V.CORAL)
		heart.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		var rise := heart.create_tween()
		rise.tween_property(heart, "position:y", at.y + 0.45 + i * 0.08, 1.1 + i * 0.15)
		rise.parallel().tween_property(heart, "modulate:a", 0.0, 0.4).set_delay(0.7)
		rise.tween_callback(heart.queue_free)

func _fly(velocity: Vector3, record: bool, slot: int) -> void:
	var flight := STATE.cap_flight(THROW_FROM, velocity, PROPS.CUP)
	var points: PackedVector3Array = flight.points
	var node := PROPS.cap(self)
	node.position = THROW_FROM
	var move := func(t: float):
		var i := mini(int(t), points.size() - 1)
		node.position = points[i].lerp(points[mini(i + 1, points.size() - 1)], t - i)
		node.rotation = Vector3(t * 0.35, t * 0.2, 0) if i < points.size() - 2 else Vector3.ZERO
	var tween := node.create_tween()
	tween.tween_method(move, 0.0, float(points.size() - 1), points.size() / 60.0)
	tween.tween_callback(func():
		_sound("copo" if flight.scored else "tampinha", node.global_position)
		if slot == _slot() and game.walking_free:
			_say("Recorde do salão!" if record else ("No copo!" if flight.scored else "Quase…")))
	tween.tween_interval(2.0)
	tween.tween_callback(node.queue_free)

func _say(text: String) -> void:
	_note = text
	_note_left = 1.3

func snapshot() -> Dictionary:
	var data := state.snapshot()
	data["dog"] = dog.snapshot()
	data["video"] = youtube.state.snapshot()
	return data

func apply(data: Dictionary) -> void:
	if data.is_empty(): return
	state.apply(data)
	dog.apply(data.get("dog", []))
	youtube.state.apply(data.get("video", {}))

# --------------------------------------------------------------- each frame ---

## Puts each athlete's chair, gesture and drink on its body; before the match
## moves them. Returns nothing: billiards.gd still owns the walking.
func dress(slot: int, walking: bool) -> void:
	var actor = game.actors[slot]
	var chair := state.seat_of(slot)
	if chair >= 0 and walking:
		actor.seat = STATE.SEATS[chair]
		actor.seat_yaw = STATE.seat_yaw(chair)
		actor.seat_exit = STATE.seat_exit(chair)
	else: actor.seat = Vector3.INF
	var kind := String(state.items.get(slot, {}).get("kind", ""))
	var shown: Dictionary = _props.get(slot, {})
	if String(shown.get("kind", "")) != kind:
		if shown.has("node"): shown.node.queue_free()
		shown = {}
		if not kind.is_empty(): shown = {"kind": kind, "node": PROPS.can(self) if kind == STATE.DRINK else PROPS.snack(self)}
		_props[slot] = shown
	if not shown.has("node"):
		actor.held_item = null
		return
	shown.node.visible = not (slot == _slot() and first_person())
	if walking: actor.held_item = shown.node
	else:
		# Back at the pool table: it waits on a little red table.
		actor.held_item = null
		shown.node.global_transform = Transform3D(Basis(), Vector3(3.74, 0.6785, (-1.58 if slot % 2 == 0 else 1.58) + (0.16 if slot > 1 else -0.16)))

## Where [param slot] walks to: its chair's side while it has one.
func walk_goal(slot: int, goal: Vector3) -> Vector3:
	var chair := state.seat_of(slot)
	return STATE.seat_exit(chair) if chair >= 0 and goal.is_finite() else goal

## Own body out of the way: the view is from the eyes, in a chair, throwing
## caps or in front of something to look at (the big head would cover it).
func first_person() -> bool:
	if not game.walking_free: return false
	return busy() or near() in ["tv", "jukebox", "fotos"] or state.caps.has(_slot()) or (state.seat_of(_slot()) >= 0 and game.actors[_slot()].seat_weight > 0.5)

## [eye, focus] of the seated or throwing view.
func view() -> Array:
	if youtube.watching:
		var window := Vector2(game.get_window().size)
		return youtube.tv_view(window.x / window.y)
	var look := Vector3(cos(game.walk_angle) * cos(game.walk_pitch), -sin(game.walk_pitch), sin(game.walk_angle) * cos(game.walk_pitch))
	# Standing: a step back from the eyes, so what it looks at fits the screen.
	var eye: Vector3 = game.actors[_slot()].root.global_position + Vector3.UP * 1.42 - Vector3(look.x, 0, look.z) * 0.7
	if near() == "jukebox": look.y -= 0.30
	if state.caps.has(_slot()): eye = THROW_EYE
	elif state.seat_of(_slot()) >= 0: eye = STATE.SEATS[state.seat_of(_slot())] + Vector3(-0.12, 1.12, 0)
	return [eye, eye + look]

func tick(dt: float) -> void:
	_clock += dt
	_cap_wait = maxf(0.0, _cap_wait - dt)
	if game.host:
		# Whoever no longer strolls (its turn, gone) leaves chair and caps.
		for slot in state.seats.keys() + state.caps.keys():
			if not game.walkers.has(slot): state.release(slot)
		var people: Array = []
		for actor in game.actors: people.append(Vector2(actor.root.position.x, actor.root.position.z))
		dog.think(dt, people)
	dog.draw(dt, not game.host)
	_follow_own()
	_tick_music()
	_tick_lights(dt)
	_tick_tv(dt)
	_tick_photos(dt)
	_tick_prompt(dt)
	_best.text = "RECORDE %d · %s" % [int(state.best.score), String(state.best.name)] if int(state.best.score) > 0 else "TAMPINHA NO COPO"

## The local walker's spot and view as it sits down, gets up or throws.
func _follow_own() -> void:
	var slot := _slot()
	var sat: bool = game.walking_free and state.seat_of(slot) >= 0
	var throwing: bool = game.walking_free and state.caps.has(slot)
	if sat: game.walk_target = STATE.seat_exit(state.seat_of(slot))
	if throwing: game.walk_target = THROW_SPOT
	if sat and not _sat:
		# Toward the pool table.
		game.walk_angle = PI
		game.walk_pitch = 0.16
	if throwing and not _throwing:
		game.walk_angle = PI
		game.walk_pitch = THROW_PITCH
	if sat != _sat or throwing != _throwing: game.camera_initialized = game.camera_initialized and not throwing and not _throwing
	_sat = sat
	_throwing = throwing
	if not game.walking_free and photos.viewing >= 0: photos.close()
	_aim.visible = throwing and int(state.caps[slot].left) > 0 and _cap_wait <= 0.0
	if _aim.visible:
		var points: PackedVector3Array = STATE.cap_flight(THROW_FROM, throw_velocity(game.walk_angle, game.walk_pitch, _clock), PROPS.CUP).points
		for i in AIM_DOTS:
			_aim.multimesh.set_instance_transform(i, Transform3D(Basis(), points[mini((i + 1) * AIM_STEP, points.size() - 1)]))

func _tick_music() -> void:
	var beat := 0.0
	# A video on this computer's TV takes the jukebox's place.
	var on: bool = state.juke_on and not youtube.sounding()
	if DisplayServer.get_name() != "headless":
		if on != _heard_on:
			if on: MusicManager.play("sinuca", 0.4)
			else: MusicManager.stop(0.4)
		if state.juke_change != _heard_change and on:
			if MusicManager.current() != "sinuca": MusicManager.play("sinuca", 0.2)
			MusicManager.play_index(state.juke_index)
		var bus := AudioServer.get_bus_index("music")
		if on and bus >= 0:
			beat = clampf(db_to_linear(AudioServer.get_bus_peak_volume_left_db(bus, 0)) * 1.6, 0.0, 1.0)
		var meta: Dictionary = MusicManager.current_track_meta() if MusicManager.current() == "sinuca" else {}
		_juke.label.text = String(meta.get("title", "")) if on else ("Pausa para a TV" if state.juke_on else "Desligada")
	_heard_on = on
	_heard_change = state.juke_change
	for i in _juke.tubes.size():
		var tube: StandardMaterial3D = _juke.tubes[i]
		tube.emission_energy_multiplier = 0.5 + 2.2 * beat * (0.6 + 0.4 * sin(_clock * 4.0 + i)) if on else 0.04
		tube.emission = Color.from_hsv(fposmod(0.08 + i * 0.07 + _clock * 0.05, 1.0), 0.7, 1.0)
	_juke.light.light_energy = 0.5 + 1.6 * beat if on else 0.0

func _tick_lights(dt: float) -> void:
	var ease := 1.0 - exp(-dt * 7.0)
	# Share of the daylight, the bar lamps and the table lights in each mode.
	var share: Array = [[1.0, 1.0, 1.0], [0.16, 0.0, 1.35], [0.34, 1.5, 0.7]][state.lights]
	environment.ambient_light_energy = lerpf(environment.ambient_light_energy, float(_base.ambient) * share[0], ease)
	environment.background_color = environment.background_color.lerp((_base.sky as Color) if state.lights == 0 else Color("#141d3d"), ease)
	sun.light_energy = lerpf(sun.light_energy, float(_base.sun) if state.lights == 0 else 0.03, ease)
	for lamp: OmniLight3D in _lamps:
		lamp.light_energy = lerpf(lamp.light_energy, float(_base.lamp) * share[1], ease)
		lamp.omni_range = lerpf(lamp.omni_range, float(_base.range) * (2.4 if state.lights == 2 else 1.0), ease)
		lamp.light_color = lamp.light_color.lerp(STATE.LAMP_COLORS[state.lamp_color], ease)
	for light: OmniLight3D in _table_lights:
		light.light_energy = lerpf(light.light_energy, float(_base.table) * share[2], ease)
	_cord_pull = maxf(0.0, _cord_pull - dt * 3.0)
	_cord.position.y = ROOM.CEILING_H - 0.09 * sin(PI * _cord_pull)

func _tick_tv(dt: float) -> void:
	screen.clock += dt
	screen.record(dt, game.physics.balls, game.state == "rolling")
	screen.channel = state.tv
	if _tv_light != null: _tv_light.light_energy = move_toward(_tv_light.light_energy, 0.0 if state.tv == STATE.TV_CHANNELS.size() - 1 else 1.65, dt * 4.0)
	_tv_wait -= dt
	if _tv_wait <= 0.0:
		_tv_wait = TV_STEP
		screen.queue_redraw()
		_view.render_target_update_mode = SubViewport.UPDATE_ONCE

func _live() -> int:
	var count := 0
	for ball in game.physics.balls: if ball.live and int(ball.id) > 0: count += 1
	return count

## Whether the one who shot or won plays on this computer.
func _mine(slot: int) -> bool:
	return slot == game.local_slot if not game.network.is_empty() else game._human(slot)

func _tick_photos(dt: float) -> void:
	var now: String = game.state
	if now == "stroke" and _state_before != "stroke": _live_before = _live()
	if _state_before == "rolling" and now != "rolling":
		var sunk := _live_before - _live()
		var shooter: int = game.rules.previous_actor if game.rules.previous_actor >= 0 else game.rules.turn
		if sunk >= int(STATE.value("foto_bolas_na_tacada", 2)) and game.rules.winner < 0 and _mine(shooter):
			photos.take(game.actors[shooter].root, "%d bolas de uma vez · %s" % [sunk, _today()])
	_state_before = now
	var winner: int = game.rules.winner
	if winner >= 0 and _winner_before < 0: _portrait_wait = 0.6
	_winner_before = winner
	if _portrait_wait >= 0.0:
		_portrait_wait -= dt
		if _portrait_wait < 0.0 and winner >= 0:
			for slot in game.actors.size():
				if slot % 2 == winner and _mine(slot):
					photos.take(game.actors[slot].root, "Vitória %d × %d · %s" % [game.rules.scores[winner], game.rules.scores[1 - winner], _today()])
					break

static func _today() -> String:
	var day := Time.get_date_dict_from_system()
	return "%02d/%02d" % [day.day, day.month]

func _tick_prompt(dt: float) -> void:
	_note_left = maxf(0.0, _note_left - dt)
	var parts: Array[String] = []
	if game.walking_free and not youtube.watching and not game.pause_menu.is_open() and not game.board.visible and not game.presenting:
		if _note_left > 0.0: parts.append(_note)
		for offer in offers(): parts.append(KEYS.fill("sinuca", "{%s}: %s" % offer))
		if state.caps.has(_slot()) and int(state.caps[_slot()].left) <= 0:
			parts.push_front("Você fez %d de %d" % [int(state.caps[_slot()].score), int(STATE.value("tampinhas_por_rodada", 5))])
	_prompt_panel.visible = not parts.is_empty()
	var text := "   ·   ".join(parts)
	if _prompt.text != text:
		_prompt.text = text
		_prompt_panel.reset_size()
