extends Node3D
## Basquete Caos in the match (design/gdd/basquete-caos.md, fase 1): the
## special meters, the four specials (Enterrada Meteoro, Teleguiado, Toco
## Ímã, Roubo Relâmpago) for people and bots, the chaos cards and their
## effects, the HUD (meter, card, big texts, "PRONTO") and the look of it all.
## The rules are caos_basquete.gd's; basketball.gd calls the hooks below.

const RULES := preload("res://game/basketball/caos_basquete.gd")
const CARD_VIEW := preload("res://game/basketball/carta_caos_basquete.gd")
const EVENTS := preload("res://game/basketball/eventos_basquete.gd")
const EVENTS_GAME := preload("res://game/basketball/eventos_basquete_jogo.gd")
const KEYS := preload("res://game/core/teclas_esportes.gd")
const VISUAL := preload("res://game/ui/recanto/recanto_theme.gd")

const SPECIAL_TINT := Color("#b9a4ff")
const COLORS := {RULES.METEORO: VISUAL.CORAL, RULES.TELEGUIADO: VISUAL.LAVENDER,
	RULES.IMA: VISUAL.MINT, RULES.RELAMPAGO: VISUAL.YELLOW}
const GOLD := Color("#ffc94a")
const CARD_HOLD := 1.45
const CARD_BIG := 0.80
const CARD_SMALL := 0.40

var court: Node3D
var rng := RandomNumberGenerator.new()
## Special meter by slot, 0 to 1.
var energy: Array[float] = []
var card := ""
var zone := Vector3.ZERO
## Baskets and seconds since the card changed; a due change waits for a
## dead ball (on_dead_ball).
var _card_baskets := 0
var _card_seconds := 0.0
var _card_pending := false
## Bola quente: how long the carrier has held it.
var hot_time := 0.0
var _hot_owner := -1
## The special in progress, if any: {kind, actor, ...}.
var active := {}
## A rival shot is in the air (for the rebound energy).
var _shot_pending := false
## The ball in flight came from a special: its basket gives no energy.
var _special_shot := false
## The last pass caught: {from, to, at} (for the assist).
var _assist := {}
var _clock := 0.0
var _keys_down := [false, false]
var _bot_wait: Dictionary = {}
## What happened (tools/verificar_basquete_caos.gd reads it): specials by
## slot and by kind, the cards in the order they came.
var stats := {"especiais": {}, "tipos": {}, "cartas": []}
## The court events (fase 2), or null on a court without a deck.
var events: EVENTS_GAME
## A LAN guest (fase 3): nothing is decided here; lan_state() from the
## host is drawn (apply_lan_state), and the keys ask the host for specials.
var mirror := false
## Seconds since the card came (the Cesta móvel swings with it).
var card_time := 0.0
## Big texts in order (a guest shows the ones it has not shown).
var _shout_serial := 0
var _shout_last := ["", "", 0.0]
var _shout_seen := 0
## Specials refused by slot (out of reach): a guest says so.
var denials := {}
var _rims_moved := false

# Look.
var _layer: CanvasLayer
var _meter: ProgressBar
var _meter_fill: StyleBoxFlat
var _meter_label: Label
var _meter_box: Control
var _card_view: Control
var _card_tween: Tween
var _card_deal_pending := false
var _card_dealt := ""
var _shout: Label
var _shout_left := 0.0
var _ready_tags: Array[Label3D] = []
var _zone_disc: MeshInstance3D
var _zone_ring: MeshInstance3D
var _trail: CPUParticles3D
var _trail_paint: StandardMaterial3D
var _smoke: CPUParticles3D
var _rings: Array = []

func setup(owner_court: Node3D) -> void:
	court = owner_court
	rng.seed = Time.get_ticks_usec()
	energy.resize(court.roster.size())
	energy.fill(0.0)
	for i in court.roster.size():
		stats.especiais[i] = 0
	_build_hud()
	_build_world()
	if not mirror:
		_set_card(RULES.draw_card(rng, ""), rng.randi() % 2)
	if not EVENTS.deck(String(court.arena_kind)).is_empty():
		events = EVENTS_GAME.new()
		events.name = "Eventos"
		events.mirror = mirror
		add_child(events)
		events.setup(court, self)

# --- Hooks from basketball.gd -------------------------------------------------

## True while athlete [param index] is taken over by a special (it neither
## steers nor acts by itself).
func busy(index: int) -> bool:
	if active.is_empty():
		return false
	if int(active.actor) == index:
		return true
	return false

## The carrier [param index] cannot be robbed: the Meteoro owns the ball.
func protects(index: int) -> bool:
	return not active.is_empty() and active.kind == RULES.METEORO and int(active.actor) == index

## The ball's share of gravity: the Lua card and the Gravidade zero event.
func gravity_scale() -> float:
	return RULES.gravity_scale(card) * (events.ball_gravity_scale() if events != null else 1.0)

## The athletes' share of gravity in a jump.
func jump_gravity_scale() -> float:
	return RULES.gravity_scale(card) * (events.jump_gravity_scale() if events != null else 1.0)

## Pace of athlete [param index] (a crater slows it).
func speed_scale(index: int) -> float:
	return events.speed_scale(index) if events != null else 1.0

## The floor's braking (the rain makes it slippery).
func braking_scale() -> float:
	return events.braking_scale() if events != null else 1.0

## A standing root blocks [param at].
func blocked(at: Vector3) -> bool:
	return events != null and events.blocked(at)

## Where the rim of [param team] is moved to (Cesta móvel, Aro em órbita).
func rim_offset(team: int) -> Vector3:
	var moved := RULES.card_rim_offset(card, card_time, team)
	return moved + events.rim_offset(team) if events != null else moved

## A dunk of [param index] normally worth [param normal] (the lucky vine's
## is 3; the Bola pesada adds one).
func dunk_value(index: int, normal: int) -> int:
	var value := events.dunk_value(index, normal) if events != null else normal
	return RULES.heavy_dunk_value(card, value)

## Where a pass to [param target] lands (the Bola pesada falls short).
func pass_target(from: Vector3, target: Vector3) -> Vector3:
	return RULES.heavy_pass_target(card, from, target)

## An animal of an event holds the ball.
func holds_ball() -> bool:
	return events != null and events.holds_ball()

func rim_scale() -> float:
	return RULES.rim_scale(card)

func floor_bounce(impact: float, up: float) -> float:
	return RULES.floor_bounce(card, impact, up) * (events.bounce_scale() if events != null else 1.0)

func rim_bounce_scale() -> float:
	return RULES.rim_bounce_scale(card)

## A shot of [param index] normally worth [param normal]: the zone may make it 5.
func shot_value(index: int, normal: int) -> int:
	return RULES.basket_value(RULES.heavy_shot_value(card, normal), court.roster[index].position, zone, card == "zona_dourada")

## A shot or dunk left a hand.
func on_shot() -> void:
	_shot_pending = true

## Athlete [param index] gets the ball (before basketball.gd's _take
## changes anything): rebounds and the assist's pass.
func on_take(index: int, restart: bool) -> void:
	if restart:
		_shot_pending = false
		return
	var kind := String(court.flight_kind)
	if kind == "pass" and index == int(court.pass_target) and int(court.pass_thrower) >= 0:
		_assist = {"from": int(court.pass_thrower), "to": index, "at": _clock}
	if _shot_pending and kind in ["loose", "swatted", "shot"] and not _special_shot:
		_gain(index, "rebote")
	_shot_pending = false
	_special_shot = false
	if int(court.owner_index) >= 0 and court._team(int(court.owner_index)) != court._team(index):
		_maybe_change_card()

## A basket of [param value] points for [param team] by [param shooter].
func on_basket(team: int, value: int, shooter: int) -> void:
	_shot_pending = false
	if not _special_shot and shooter >= 0 and court._team(shooter) == team:
		_gain(shooter, "cesta3" if value >= 3 else "cesta2")
		if not _assist.is_empty() and int(_assist.to) == shooter and _clock - float(_assist.at) <= float(RULES.tuning().get("assistencia_janela_s", 3.0)) \
				and int(_assist.from) != shooter and court._team(int(_assist.from)) == team:
			_gain(int(_assist.from), "assistencia")
	_assist = {}
	_special_shot = false
	_card_baskets += 1
	if RULES.card_due(_card_baskets, _card_seconds, court.timed_match):
		_card_pending = true
	if card == "zona_dourada":
		_place_zone(1 - team)

func on_steal(index: int) -> void:
	_gain(index, "roubo")

func on_block(index: int) -> void:
	if index >= 0:
		_gain(index, "toco")
	_shot_pending = true

## A dead ball (a new possession from the back): a due card changes here.
func on_dead_ball() -> void:
	_end_special()
	hot_time = 0.0
	_maybe_change_card()
	if events != null:
		events.on_dead_ball()

## Before basketball.gd steps the ball: true when a special moves it.
func drives_ball(dt: float) -> bool:
	if events != null and events.drives_ball(dt):
		return true
	if active.is_empty():
		return false
	match int(active.kind):
		RULES.METEORO:
			return true
		RULES.IMA:
			return _drive_magnet(dt)
		RULES.TELEGUIADO:
			return _drive_guided(dt)
	return false

## One play frame, after the athletes moved (basketball.gd _bots).
func tick(dt: float) -> void:
	_clock += dt
	card_time += dt
	if court.timed_match and not court.opening_tip:
		_card_seconds += dt
		if RULES.card_due(_card_baskets, _card_seconds, true):
			_card_pending = true
	_read_keys()
	_bots_use(dt)
	match int(active.get("kind", RULES.NONE)):
		RULES.METEORO:
			_tick_meteor(dt)
		RULES.RELAMPAGO:
			_tick_dash(dt)
	_tick_hot_ball(dt)
	if events != null:
		events.tick(dt)

## Every rendered frame: the HUD and the effects.
func _process(dt: float) -> void:
	if court == null:
		return
	if mirror:
		card_time += dt
		_clock += dt
		_read_keys()
	_place_rims()
	_update_hud(dt)
	_update_effects(dt)

# --- Energy -------------------------------------------------------------------

func _gain(index: int, kind: String) -> void:
	if index < 0 or index >= energy.size():
		return
	energy[index] = RULES.gain(energy[index], kind, RULES.deficit(court.score, court._team(index)))

# --- Using a special ----------------------------------------------------------

func _read_keys() -> void:
	var allowed: bool = not court.pause_menu.is_open() and not court.presenting
	for key in 2:
		var down: bool = allowed and KEYS.held("basquete", "especial%d" % (key + 1))
		if down and not _keys_down[key]:
			if mirror:
				# A guest asks the host, which decides (fase 3).
				if RULES.is_full(energy[court.local_slot]) and court.session != null:
					court.session.request_power(key + 1)
			else:
				request(court.local_slot, key + 1)
		_keys_down[key] = down

## Athlete [param index] asks for the special on [param key] (1 = Z, 2 = R).
## Returns whether it went.
func request(index: int, key: int) -> bool:
	if not RULES.is_full(energy[index]) or not _can_act(index):
		return false
	var kind := RULES.special_for(key, int(court.owner_index) == index)
	var went := false
	match kind:
		RULES.METEORO: went = _start_meteor(index)
		RULES.TELEGUIADO: went = _start_guided(index)
		RULES.IMA: went = _start_magnet(index)
		RULES.RELAMPAGO: went = _start_dash(index)
	if went:
		energy[index] = 0.0
		stats.especiais[index] = int(stats.especiais.get(index, 0)) + 1
		stats.tipos[kind] = int(stats.tipos.get(kind, 0)) + 1
		_shout_text(RULES.NAMES[kind], COLORS[kind])
	elif index == court.local_slot:
		_shout_text("fora de alcance", VISUAL.MUTED, 0.8)
	else:
		denials[index] = int(denials.get(index, 0)) + 1
	return went

func _can_act(index: int) -> bool:
	if court.finished or court.opening_tip or court.basket_display_left > 0.0 or court.flight_kind == "scored":
		return false
	if float(court.knock_time[index]) > 0.0 or court._riding_vine(index):
		return false
	# One special at a time; only the Toco Ímã answers a Meteoro.
	return active.is_empty() or (active.kind == RULES.METEORO and court._team(int(active.actor)) != court._team(index))

func _start_meteor(index: int) -> bool:
	var rim: Vector3 = court._hoop(court._team(index))
	if not RULES.meteor_in_range(court._flat_distance(court.roster[index].position, rim)):
		return false
	court.shot_charge = -1.0
	court.pass_charge = -1.0
	active = {"kind": RULES.METEORO, "actor": index, "left": RULES.meteor_windup(), "t": 0.0,
		"from": court.ball.position, "feet": court.roster[index].position, "rim": rim}
	_ring_at(Vector3(court.roster[index].position.x, 0.05, court.roster[index].position.z), VISUAL.CORAL, 1.6, 0.45)
	return true

func _tick_meteor(dt: float) -> void:
	var index := int(active.actor)
	var athlete: Node3D = court.roster[index]
	var rim: Vector3 = active.rim
	if float(active.left) > 0.0:
		# Wind-up: crouched where it stood, the ball glowing.
		active.left = float(active.left) - dt
		athlete.position = active.feet
		_hold_air(index, 0.0, 0.0)
		court.ball.position = athlete.to_global(Vector3(0.0, 0.95, -0.38))
		if float(active.left) <= 0.0:
			active.from = court.ball.position
			court._feel.trigger(0.10, 0.06, 0.0, Haptics.Kind.IMPACT, 1.0, false)
		return
	active.t = float(active.t) + dt / RULES.meteor_flight()
	var t := minf(float(active.t), 1.0)
	var point := RULES.meteor_point(active.from, rim, t)
	court.ball.position = point
	court.ball_velocity = Vector3.ZERO
	# The athlete flies under the ball, arm up, facing the rim.
	var flat := Vector3(rim.x - point.x, 0.0, rim.z - point.z)
	var behind := -flat.normalized() * 0.32 if flat.length() > 0.05 else Vector3.ZERO
	var feet := point + behind - Vector3.UP * 2.05
	feet.y = maxf(0.0, feet.y)
	athlete.position = feet
	if flat.length() > 0.05:
		athlete.rotation.y = atan2(-flat.x, -flat.z)
	_hold_air(index, feet.y, 0.0)
	if t >= 1.0:
		_finish_meteor(index, rim)

func _finish_meteor(index: int, rim: Vector3) -> void:
	var team: int = court._team(index)
	_end_special()
	court.shot_shooter = index
	court.shot_team = team
	court.shot_value = RULES.meteor_points()
	_special_shot = true
	court.owner_index = index
	court._launch_ball(rim + Vector3.UP * 0.30, Vector3.DOWN * 5.0, "shot")
	_hold_air(index, court.roster[index].position.y, -2.0)
	court._feel.trigger(0.26, 0.16, 0.06, Haptics.Kind.HEAVY, 1.0, false)
	_ring_at(Vector3(rim.x, 0.05, rim.z), VISUAL.CORAL, RULES.meteor_knock_radius() * 1.4, 0.6)
	_ring_at(rim, Color("#fff1ca"), 1.4, 0.4)
	for other in court.roster.size():
		if other != index and court._flat_distance(court.roster[other].position, rim) <= RULES.meteor_knock_radius():
			court.knock_time[other] = RULES.meteor_knock_time()

func _start_guided(index: int) -> bool:
	var rim: Vector3 = court._hoop(court._team(index))
	var from: Vector3 = court._held_position() if index == court.local_slot else court.ball.position
	var distance: float = court._flat_distance(from, rim)
	court.shot_shooter = index
	court.shot_team = court._team(index)
	court.shot_value = shot_value(index, 3 if court._is_three_point(court.roster[index].position, rim) else 2)
	var value := int(court.shot_value)
	court._begin_flight(from, rim + Vector3.UP * 0.8, clampf(0.9 + distance * 0.05, 0.9, 1.6), "shot")
	court.shot_value = value
	_special_shot = true
	_shot_pending = true
	active = {"kind": RULES.TELEGUIADO, "actor": index, "wait": RULES.guided_block_window(), "t": -1.0,
		"rim": rim, "time": RULES.guided_flight(distance), "side": 1.0 if rng.randf() < 0.5 else -1.0}
	return true

func _drive_guided(dt: float) -> bool:
	if float(active.wait) > 0.0:
		active.wait = float(active.wait) - dt
		if court.flight_kind != "shot" or int(court.owner_index) >= 0:
			# Blocked in the window (or caught): the special is lost.
			_end_special()
		return false
	if court.flight_kind != "shot" or int(court.owner_index) >= 0:
		_end_special()
		return false
	if float(active.t) < 0.0:
		active.t = 0.0
		active.from = court.ball.position
	var before: Vector3 = court.ball.position
	active.t = minf(1.0, float(active.t) + dt / float(active.time))
	court.ball.position = RULES.guided_point(active.from, active.rim, float(active.t), float(active.side))
	court.ball_velocity = (court.ball.position - before) / maxf(dt, 0.001)
	court.flight_time += dt
	if float(active.t) >= 1.0:
		# Over the rim: straight down through it, the physics scores it.
		court.ball_velocity = Vector3.DOWN * 4.0
		court.backstop_hit = false
		court.upward_rim_crossings = 0
		_end_special()
	return true

func _magnet_target(index: int) -> bool:
	var team: int = court._team(index)
	var chest: Vector3 = court.roster[index].position + Vector3.UP * 1.4
	if not active.is_empty() and active.kind == RULES.METEORO:
		return court._team(int(active.actor)) != team and float(active.left) <= 0.0 and RULES.magnet_reaches(chest, court.ball.position)
	return int(court.owner_index) < 0 and court.flight_kind == "shot" and int(court.shot_team) != team \
		and not court._ball_in_basket() and RULES.magnet_reaches(chest, court.ball.position)

func _start_magnet(index: int) -> bool:
	if not _magnet_target(index):
		return false
	var against_meteor: bool = not active.is_empty() and active.kind == RULES.METEORO
	if against_meteor:
		var flier := int(active.actor)
		active = {}
		court.knock_time[flier] = RULES.meteor_knock_time()
		_hold_air(flier, court.roster[flier].position.y, -1.0)
		court.owner_index = -1
		court.flight_kind = "swatted"
		_shout_text("TOCO NO METEORO!", VISUAL.MINT, 1.2)
	active = {"kind": RULES.IMA, "actor": index, "left": RULES.magnet_time(), "from": court.ball.position}
	_special_shot = false
	var takeoff := RULES.magnet_takeoff(6.8)
	if index == court.local_slot:
		court.jump_height = maxf(court.jump_height, 0.02)
		court.jump_speed = takeoff
	else:
		court.airtime[index] = 1.2
		court.air_speed[index] = takeoff
		court.roster[index].position.y = maxf(court.roster[index].position.y, 0.02)
	return true

func _drive_magnet(dt: float) -> bool:
	var index := int(active.actor)
	active.left = float(active.left) - dt
	var hand: Vector3 = court.roster[index].position + Vector3.UP * 2.1
	var share := clampf(1.0 - float(active.left) / RULES.magnet_time(), 0.0, 1.0)
	court.ball.position = (active.from as Vector3).lerp(hand, smoothstep(0.0, 1.0, share))
	court.ball_velocity = Vector3.ZERO
	if float(active.left) <= 0.0:
		_end_special()
		court.flight_kind = ""
		court._take(index, true)
		court.message = "Toco Ímã!"
		_ring_at(hand, VISUAL.MINT, 1.1, 0.35)
	return true

func _start_dash(index: int) -> bool:
	var carrier := int(court.owner_index)
	if carrier < 0 or court._team(carrier) == court._team(index):
		return false
	var busy_carrier: bool = protects(carrier) or (not active.is_empty() and int(active.actor) == carrier)
	var distance: float = court._flat_distance(court.roster[index].position, court.roster[carrier].position)
	if not RULES.dash_allowed(distance, busy_carrier):
		return false
	active = {"kind": RULES.RELAMPAGO, "actor": index, "carrier": carrier, "left": distance / RULES.dash_speed() + 0.35}
	return true

func _tick_dash(dt: float) -> void:
	var index := int(active.actor)
	var carrier := int(active.carrier)
	active.left = float(active.left) - dt
	if int(court.owner_index) != carrier or float(active.left) <= 0.0:
		_end_special()
		return
	var athlete: Node3D = court.roster[index]
	var goal: Vector3 = court.roster[carrier].position
	var to := Vector3(goal.x - athlete.position.x, 0.0, goal.z - athlete.position.z)
	if to.length() <= RULES.dash_arrive():
		_end_special()
		court._poke_flash(court.ball.global_position)
		court._take(index)
		court._begin_receive_carry()
		court.ball_gathered = false
		court.dribble_actor = -1
		court._basket_sound(court.STEAL_AUDIO)
		court.knock_time[carrier] = RULES.dash_stagger()
		court.message = "Roubo Relâmpago!"
		return
	var step := minf(to.length() - RULES.dash_arrive() * 0.8, RULES.dash_speed() * dt)
	athlete.position += to.normalized() * step
	athlete.rotation.y = atan2(-to.x, -to.z)
	court.movement_velocity[index] = to.normalized() * RULES.dash_speed()
	_hold_air(index, 0.0, 0.0)

## Holds athlete [param index] at [param height] (vertical speed
## [param speed]): the person's jump state or the bot's airtime.
func _hold_air(index: int, height: float, speed: float) -> void:
	court.roster[index].position.y = height
	if index == court.local_slot:
		court.jump_height = height
		court.jump_speed = speed
	else:
		court.airtime[index] = 1.0 if height > 0.0 else 0.0
		court.air_speed[index] = speed

func _end_special() -> void:
	if not active.is_empty() and int(active.kind) == RULES.METEORO and int(court.owner_index) == int(active.actor):
		# A Meteoro cut short (a dead ball) lets the athlete fall.
		_hold_air(int(active.actor), court.roster[int(active.actor)].position.y, -1.0)
	active = {}

# --- Bots ---------------------------------------------------------------------

func _bots_use(dt: float) -> void:
	for i in court.roster.size():
		if court._human_slot(i) or not RULES.is_full(energy[i]) or not _can_act(i):
			_bot_wait.erase(i)
			continue
		_bot_wait[i] = float(_bot_wait.get(i, 0.0)) + dt
		if float(_bot_wait[i]) < RULES.bot_delay("normal"):
			continue
		var kind := RULES.bot_special(_bot_sees(i))
		if kind == RULES.NONE:
			continue
		request(i, 1 if kind in [RULES.METEORO, RULES.IMA] else 2)
		_bot_wait.erase(i)

func _bot_sees(i: int) -> Dictionary:
	var team: int = court._team(i)
	var at: Vector3 = court.roster[i].position
	var rim: Vector3 = court._hoop(team)
	var see := {"has_ball": int(court.owner_index) == i, "rim_distance": court._flat_distance(at, rim)}
	var nearest := INF
	var lane_clear := true
	var lane := Vector2(rim.x - at.x, rim.z - at.z)
	for other in court.roster.size():
		if court._team(other) == team:
			continue
		var p: Vector3 = court.roster[other].position
		nearest = minf(nearest, court._flat_distance(p, at))
		var rel := Vector2(p.x - at.x, p.z - at.z)
		var along := clampf(rel.dot(lane) / maxf(lane.length_squared(), 0.001), 0.0, 1.0)
		if (rel - lane * along).length() < float(RULES.tuning().get("bots", {}).get("meteoro_corredor", 1.5)):
			lane_clear = false
	see.marked_by = nearest
	see.lane_clear = lane_clear
	see.shot_reachable = _magnet_target(i)
	var carrier := int(court.owner_index)
	if carrier >= 0 and court._team(carrier) != team:
		see.carrier_distance = court._flat_distance(court.roster[carrier].position, at)
		see.carrier_to_rim = court._flat_distance(court.roster[carrier].position, court._hoop(court._team(carrier)))
		see.carrier_busy = protects(carrier)
	return see

# --- Cards --------------------------------------------------------------------

func _maybe_change_card() -> void:
	if not _card_pending:
		return
	_set_card(RULES.draw_card(rng, card), -1)

## Puts [param next] in play; [param zone_team] places the Zona dourada in
## that team's attacking half (-1: the team with the ball, or a random one).
func _set_card(next: String, zone_team: int) -> void:
	card = next
	_card_pending = false
	_card_baskets = 0
	_card_seconds = 0.0
	hot_time = 0.0
	card_time = 0.0
	stats.cartas.append(card)
	if card == "zona_dourada":
		var team := zone_team
		if team < 0:
			team = court._team(int(court.owner_index)) if int(court.owner_index) >= 0 else rng.randi() % 2
		_place_zone(team)
	_card_deal_pending = true
	_show_card()

## The card's look: the rims' size and the golden zone.
func _show_card() -> void:
	court._rim_radius_changed()
	if _zone_disc != null:
		_zone_disc.visible = card == "zona_dourada"
		_zone_ring.visible = _zone_disc.visible
		_zone_disc.position = Vector3(zone.x, 0.012, zone.z)
		_zone_ring.position = Vector3(zone.x, 0.02, zone.z)

func _place_zone(team: int) -> void:
	# The rim's spot at rest (the Cesta móvel does not drag the zone along).
	var rim := Vector3(0, court.HOOP_Y, -10.6 if team == 0 else 10.6)
	zone = RULES.zone_spot(rng, rim, court.reach_limit() + Vector2(0.35, 0.35))
	_show_card()

## The rim meshes and their nets follow the gameplay rims (court._hoop).
func _place_rims() -> void:
	var moved := false
	for team in 2:
		moved = moved or not rim_offset(team).is_zero_approx()
	if not moved and not _rims_moved:
		return
	_rims_moved = moved
	for team in mini(2, court.rim_meshes.size()):
		var at: Vector3 = court._hoop(team)
		court.rim_meshes[team].position = at
		var net: MultiMeshInstance3D = court.hoop_nets[team]
		net.position = at
		(net.material_override as ShaderMaterial).set_shader_parameter("rim_center", net.global_position)

# --- LAN (fase 3) -------------------------------------------------------------

## What a guest needs to draw the Caos (basketball.gd lan_state, ~30 a
## second), packed in an array (the state packet is near the MTU): meters,
## card, card time, zone, Bola quente, special kind and actor, last big text
## [serial, text, colour, seconds], refusals by slot, the event (or []).
func lan_state() -> Array:
	var shout: Array = [_shout_serial, _shout_last[0], _shout_last[1], _shout_last[2]] if _shout_serial > 0 else [0]
	return [PackedFloat32Array(energy), RULES.card_list().find(card), card_time, zone, hot_time,
		int(active.get("kind", RULES.NONE)), int(active.get("actor", -1)), shout, denials,
		events.lan_state() if events != null else []]

## A guest draws the host's [param state] (lan_state).
func apply_lan_state(state: Array) -> void:
	if state.size() < 10:
		return
	var data := {"e": state[0], "card": String(RULES.card_list()[int(state[1])]) if int(state[1]) >= 0 else card,
		"ct": state[2], "z": state[3], "hot": state[4], "ak": state[5], "aa": state[6], "sh": state[7], "no": state[8]}
	var meters: Array = Array(data.e)
	if meters.size() == energy.size():
		energy.assign(meters)
	zone = data.get("z", zone)
	hot_time = float(data.get("hot", 0.0))
	card_time = float(data.get("ct", card_time))
	var next := String(data.get("card", card))
	if next != card:
		card = next
		stats.cartas.append(card)
		_card_deal_pending = true
		_show_card()
	elif _zone_disc != null and _zone_disc.visible:
		_show_card()
	var kind := int(data.get("ak", RULES.NONE))
	active = {} if kind == RULES.NONE else {"kind": kind, "actor": int(data.get("aa", -1)), "left": 0.0, "t": 0.0}
	if kind != RULES.NONE and int(active.actor) == court.local_slot and not stats.has("especial_visto"):
		stats["especial_visto"] = Time.get_ticks_msec()
	var shout: Array = data.get("sh", [])
	if shout.size() == 4 and int(shout[0]) != _shout_seen:
		_shout_seen = int(shout[0])
		if _shout_seen > 0:
			_shout_text(String(shout[1]), Color.html(String(shout[2])), float(shout[3]))
	var refused: Dictionary = data.get("no", {})
	if int(refused.get(court.local_slot, 0)) > int(denials.get(court.local_slot, 0)):
		_shout_text("fora de alcance", VISUAL.MUTED, 0.8)
	denials = refused
	if events != null and (state[9] as Array).size() > 0:
		events.apply_lan_state(state[9])

func _tick_hot_ball(dt: float) -> void:
	var carrier := int(court.owner_index)
	if carrier != _hot_owner:
		_hot_owner = carrier
		hot_time = 0.0
	if card != "bola_quente" or carrier < 0 or busy(carrier) or court.basket_display_left > 0.0:
		hot_time = 0.0 if carrier < 0 else hot_time
		return
	var guard: bool = court.protecting if carrier == court.local_slot else false
	var motion: Vector3 = court.movement_velocity[carrier]
	hot_time = RULES.hot_step(hot_time, dt, guard, Vector2(motion.x, motion.z).length())
	if hot_time >= RULES.hot_limit():
		hot_time = 0.0
		var team: int = court._team(carrier)
		court._reset_play(1 - team)
		court.message = "Bola quente! Queimou a mão: posse do adversário"
		_shout_text("QUEIMOU!", VISUAL.CORAL, 1.0)

# --- Look ---------------------------------------------------------------------

func _build_hud() -> void:
	_layer = CanvasLayer.new()
	_layer.layer = 3
	add_child(_layer)
	var meter_panel := VISUAL.hud_panel(SPECIAL_TINT, 10)
	_layer.add_child(meter_panel)
	meter_panel.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	meter_panel.offset_left = -150
	meter_panel.offset_right = 150
	meter_panel.offset_top = -112
	meter_panel.offset_bottom = -58
	_meter_box = meter_panel
	var column := VBoxContainer.new()
	column.mouse_filter = Control.MOUSE_FILTER_IGNORE
	column.add_theme_constant_override("separation", 4)
	meter_panel.add_child(column)
	_meter_label = VISUAL.label("ESPECIAL", 14, VISUAL.CREAM, VISUAL.DISPLAY)
	_meter_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	column.add_child(_meter_label)
	_meter = ProgressBar.new()
	_meter_fill = VISUAL.meter(_meter, SPECIAL_TINT, 10)
	_meter.max_value = 1.0
	_meter.show_percentage = false
	_meter.custom_minimum_size = Vector2(260, 10)
	column.add_child(_meter)
	_card_view = CARD_VIEW.new()
	_card_view.visible = false
	_layer.add_child(_card_view)
	_shout = VISUAL.label("", 46, VISUAL.CORAL, VISUAL.DISPLAY)
	_layer.add_child(_shout)
	_shout.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	_shout.offset_left = -480
	_shout.offset_right = 480
	_shout.offset_top = -170
	_shout.offset_bottom = -110
	_shout.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_shout.add_theme_constant_override("outline_size", 10)
	_shout.add_theme_color_override("font_outline_color", Color(0.05, 0.04, 0.1))
	_shout.hide()
	for i in court.roster.size():
		var tag := Label3D.new()
		tag.text = "PRONTO"
		tag.font_size = 30
		tag.outline_size = 8
		tag.modulate = VISUAL.YELLOW
		tag.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		tag.position.y = 2.38
		tag.no_depth_test = true
		tag.hide()
		court.roster[i].add_child(tag)
		_ready_tags.append(tag)

func _build_world() -> void:
	var disc := CylinderMesh.new()
	disc.top_radius = RULES.zone_radius()
	disc.bottom_radius = RULES.zone_radius()
	disc.height = 0.01
	disc.radial_segments = 48
	_zone_disc = MeshInstance3D.new()
	_zone_disc.mesh = disc
	var paint := StandardMaterial3D.new()
	paint.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	paint.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	paint.albedo_color = Color(GOLD, 0.30)
	_zone_disc.material_override = paint
	_zone_disc.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_zone_disc)
	_zone_ring = court._ring(Vector3.ZERO, RULES.zone_radius(), GOLD)
	_zone_ring.reparent(self)
	_zone_disc.hide()
	_zone_ring.hide()
	_trail = CPUParticles3D.new()
	_trail.amount = 70
	_trail.lifetime = 0.45
	_trail.local_coords = false
	_trail.gravity = Vector3(0, 1.2, 0)
	_trail.spread = 180.0
	_trail.initial_velocity_min = 0.2
	_trail.initial_velocity_max = 0.8
	_trail.scale_amount_min = 0.7
	_trail.scale_amount_max = 1.5
	var spark := SphereMesh.new()
	spark.radius = 0.06
	spark.height = 0.12
	spark.radial_segments = 6
	spark.rings = 3
	_trail.mesh = spark
	_trail_paint = StandardMaterial3D.new()
	_trail_paint.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_trail_paint.albedo_color = VISUAL.CORAL
	_trail.material_override = _trail_paint
	_trail.emitting = false
	add_child(_trail)
	_smoke = _trail.duplicate() as CPUParticles3D
	_smoke.amount = 26
	_smoke.lifetime = 0.9
	_smoke.gravity = Vector3(0, 1.6, 0)
	var puff := StandardMaterial3D.new()
	puff.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	puff.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	puff.albedo_color = Color(0.55, 0.55, 0.6, 0.55)
	_smoke.material_override = puff
	_smoke.emitting = false
	add_child(_smoke)

func _shout_text(text: String, color: Color, seconds := 1.1) -> void:
	_shout_serial += 1
	_shout_last = [text, color.to_html(), seconds]
	_shout.text = text
	_shout.add_theme_color_override("font_color", color)
	_shout_left = seconds
	_shout.show()

## A flat ring that grows to [param radius] and fades in [param seconds].
func _ring_at(at: Vector3, color: Color, radius: float, seconds: float) -> void:
	var ring: MeshInstance3D = court._ring(Vector3.ZERO, 1.0, color)
	ring.reparent(self)
	ring.global_position = at
	ring.scale = Vector3.ONE * 0.2
	_rings.append({"node": ring, "radius": radius, "left": seconds, "time": seconds})

func _card_tucked_position() -> Vector2:
	var dev_visible: bool = court.developer_camera_label != null and court.developer_camera_label.visible
	var corner := Vector2(18.0, 48.0 if dev_visible else 18.0)
	var pivot: Vector2 = CARD_VIEW.CARD_SIZE * 0.5
	return corner - pivot * (1.0 - CARD_SMALL)

## Deals the active chaos card: flips in large near the center, holds briefly,
## then shrinks to stay tucked in the top-left corner of the HUD.
func _deal_card() -> void:
	if _card_view == null or card.is_empty():
		return
	_card_deal_pending = false
	_card_dealt = card
	if _card_tween != null:
		_card_tween.kill()
	var view := get_viewport().get_visible_rect().size
	var pivot: Vector2 = CARD_VIEW.CARD_SIZE * 0.5
	_card_view.card = card
	_card_view.note = ""
	_card_view.urgent = false
	_card_view.visible = true
	_card_view.position = Vector2(view.x * 0.5 - pivot.x, view.y * 0.5 - pivot.y - 24.0)
	_card_view.scale = Vector2(0.02, 1.0)
	_card_view.modulate.a = 1.0
	var tucked := _card_tucked_position()
	_card_tween = create_tween()
	_card_tween.tween_property(_card_view, "scale", Vector2.ONE * CARD_BIG, 0.32).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_card_tween.tween_interval(CARD_HOLD)
	_card_tween.tween_property(_card_view, "position", tucked, 0.45).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	_card_tween.parallel().tween_property(_card_view, "scale", Vector2.ONE * CARD_SMALL, 0.45).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	court._basket_sound(court.BOUNCE_AUDIO, -6.0, 1.6)

func _update_hud(dt: float) -> void:
	var me: int = court.local_slot
	var mine := energy[me] if me < energy.size() else 0.0
	var full := RULES.is_full(mine)
	_meter.value = mine
	_meter_fill.bg_color = VISUAL.YELLOW if full else SPECIAL_TINT
	_meter_label.text = KEYS.fill("basquete", "ESPECIAL · PRONTO  {especial1} / {especial2}") if full else "ESPECIAL  %d%%" % roundi(mine * 100.0)
	_meter_label.add_theme_color_override("font_color", VISUAL.YELLOW if full else VISUAL.CREAM)
	_meter_box.visible = not court.finished and not court.presenting
	var show_card: bool = not court.finished and not court.presenting and not card.is_empty()
	if not show_card:
		if _card_tween != null and _card_tween.is_running():
			_card_tween.kill()
		if _card_view != null:
			_card_view.visible = false
	elif _card_deal_pending or _card_dealt != card:
		_deal_card()
	elif _card_view != null:
		_card_view.visible = true
		if _card_tween == null or not _card_tween.is_running():
			_card_view.position = _card_tucked_position()
			_card_view.scale = Vector2.ONE * CARD_SMALL
	if _card_view != null and show_card:
		var settled := _card_tween == null or not _card_tween.is_running()
		var burning: bool = settled and card == "bola_quente" and hot_time > 0.15
		_card_view.urgent = burning
		_card_view.note = "QUEIMA EM %.1f s" % maxf(0.0, RULES.hot_limit() - hot_time) if burning else ""
	_shout_left = maxf(0.0, _shout_left - dt)
	_shout.visible = _shout_left > 0.0
	_shout.modulate.a = clampf(_shout_left / 0.3, 0.0, 1.0)
	var live: bool = not court.finished and not court.presenting and not court.opening_tip
	for i in _ready_tags.size():
		_ready_tags[i].visible = live and i != me and RULES.is_full(energy[i])

func _update_effects(dt: float) -> void:
	var kind := int(active.get("kind", RULES.NONE))
	_trail.emitting = kind != RULES.NONE and kind != RULES.RELAMPAGO
	if kind == RULES.RELAMPAGO:
		_trail.emitting = true
		_trail.global_position = court.roster[int(active.actor)].global_position + Vector3.UP * 0.9
	elif _trail.emitting:
		_trail.global_position = court.ball.global_position
	if kind != RULES.NONE:
		_trail_paint.albedo_color = COLORS[kind]
		if int(active.get("actor", -1)) == court.local_slot and not court.developer_third_person:
			# In first person the trail would cover the view.
			_trail.emitting = false
	_smoke.emitting = card == "bola_quente" and hot_time >= RULES.hot_smoke()
	if _smoke.emitting:
		_smoke.global_position = court.ball.global_position
	if _zone_ring.visible:
		var pulse := 1.0 + 0.04 * sin(_clock * 5.0)
		_zone_ring.scale = Vector3(pulse, 1.0, pulse)
	for entry in _rings.duplicate():
		entry.left = float(entry.left) - dt
		var node: MeshInstance3D = entry.node
		var share := 1.0 - maxf(0.0, float(entry.left)) / float(entry.time)
		node.scale = Vector3.ONE * lerpf(0.2, float(entry.radius), share)
		node.transparency = share
		if float(entry.left) <= 0.0:
			node.queue_free()
			_rings.erase(entry)
