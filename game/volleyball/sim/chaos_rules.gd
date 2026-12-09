extends Node3D
## Modo Caos rules (design/gdd/volei-caos.md): energy, the Z/X powers with
## the super attack flight, target catch, impact and counter, the event deck
## (plane, hole, ice, wave, rain, wind, tornado, spikes) and their effects on
## players and the ball. Visuals come from the user's venue files
## (venues/chaos_hazards.gd, chaos_weather.gd, chaos_super_impact.gd).

const VISUAL := preload("res://game/ui/recanto/recanto_theme.gd")

const TUNING := preload("res://game/volleyball/sim/tuning.gd")
const HAZARDS := preload("res://game/volleyball/venues/chaos_hazards.gd")
const IMPACT := preload("res://game/volleyball/venues/chaos_super_impact.gd")
const KIND := preload("res://game/volleyball/sim/flight.gd").Kind
const EVENTS := ["plane", "hole", "ice", "wave", "rain", "wind", "tornado", "spikes"]

var m: Node3D                     ## the match
var hazards: Node3D
var _c: Dictionary
var _deck: Array = []
var _wait := 3.0
var _hit_this_event: Dictionary = {}
var _carrying := false
## Super attack flight.
var flight_left := 0.0
var _flight_from := Vector3.ZERO
var _flight_to := Vector3.ZERO
var _flight_team := 0
var _flight_owner := -1
var _trail_next := 0.0
var _markers: Array = []
## Pending super attack requested on the ground (waits for the jump).
var _pending_super := {}
## Super defense / counter dash in progress: {seat, kind ("defesa" | "contra"),
## to (ball centre at the touch), from, stand (where the feet go), start and
## at (rally clock of the press and of the touch), mode ("dive" | "run" |
## "jump"), lift (jump height), touches and last (referee, to cancel it when
## someone else plays the ball first)}.
var _dash := {}
## Super attack wind-up: {seat, aim, left (s)}: the ball and the attacker
## hang in the air while the arm cocks (caos.preparo), then the flight.
var _windup := {}
var rng := RandomNumberGenerator.new()

func setup(owner_match: Node3D) -> void:
	m = owner_match
	_c = TUNING.get_section("caos")
	rng.seed = Time.get_ticks_usec()
	hazards = HAZARDS.new()
	add_child(hazards)
	_wait = float(_c.espera_inicial)

func blocks_rally() -> bool:
	return flight_left > 0.0 or not _windup.is_empty()

func on_new_rally() -> void:
	_end_dash()
	_windup = {}
	for seat in m.seats:
		seat.power_swing = {}
	flight_left = 0.0
	_pending_super.clear()
	_clear_markers()
	_carrying = false
	m.ball_node.visible = true

# --- Energy ------------------------------------------------------------------

func _gain(seat, amount: float) -> void:
	var deficit := maxi(0, int(m.referee.score[1 - seat.team]) - int(m.referee.score[seat.team]))
	var virada: Array = _c.virada
	amount *= 1.0 + minf(deficit * float(virada[0]), float(virada[1]))
	seat.energy = minf(1.0, seat.energy + amount)

## Clean touches charge energy (spec "Energia").
func on_touch(seat, kind: int, touch_number: int, from_power: bool) -> void:
	if from_power or not m.referee.served:
		return
	if _pending_attack_owner() >= 0 and m.seat_by_id(_pending_attack_owner()).team != seat.team:
		_gain(m.seat_by_id(_pending_attack_owner()), float(_c.ataque))
		_pending_attacker_id = -1
	match kind:
		KIND.BUMP:
			if touch_number == 1:
				_gain(seat, float(_c.recepcao))
		KIND.SET:
			_gain(seat, float(_c.levantamento))
		KIND.SPIKE, KIND.DUMP:
			_pending_attacker_id = seat.id

var _pending_attacker_id := -1
func _pending_attack_owner() -> int:
	return _pending_attacker_id

func on_cross() -> void:
	pass

func on_point(winner: int, reason: String) -> void:
	if _pending_attacker_id >= 0:
		var owner = m.seat_by_id(_pending_attacker_id)
		if owner.team == winner and reason in ["bola dentro", "bola fora"]:
			_gain(owner, float(_c.ataque))
	_pending_attacker_id = -1
	flight_left = 0.0
	_clear_markers()

# --- Powers ------------------------------------------------------------------

## Z (1) or X (2) pressed by [param seat], aiming at [param aim].
func request_power(seat, key: int, aim: Vector3) -> void:
	if m.phase != m.Phase.LIVE or not m.referee.served:
		return
	if not _dash.is_empty():
		return
	if key == 2 and flight_left > 0.0 and _flight_team != seat.team:
		if seat.body.is_free():
			_start_dash(seat, "contra")
		return
	if seat.energy < 1.0 or not seat.body.is_free():
		return
	if m.ball.frozen and flight_left <= 0.0:
		return
	if key == 1:
		if not seat.body.airborne:
			_pending_super = {"seat": seat.id, "aim": aim, "until": m.referee.clock + float(_c.espera_pulo)}
			return
		_super_attack(seat, aim)
	else:
		_super_defense(seat)

## Super defense (X): checks it may be played, then the athlete dashes to
## the ball (_start_dash) and plays it there (_super_defense_touch).
func _super_defense(seat) -> void:
	if hazards.plane_flying() and _carrying:
		return
	var ref = m.referee
	if ref.touch_team == seat.team and (ref.last_toucher == seat.id or ref.touches >= 3):
		return
	_start_dash(seat, "defesa")

func _super_attack(seat, aim: Vector3) -> bool:
	var chest: Vector3 = seat.body.chest() + Vector3.UP * 0.45
	if seat.body.position.y <= 0.08 or m.ball.position.distance_to(chest) > 2.0:
		return false
	seat.energy = 0.0
	m.ball.frozen = true
	m.ball.velocity = Vector3.ZERO
	var wind := float(_c.preparo)
	_windup = {"seat": seat.id, "aim": aim, "left": wind}
	seat.power_swing = {"from": m.referee.clock, "hit": m.referee.clock + wind, "at": m.ball.position}
	seat.action = "spike"
	seat.action_time = 0.0
	return true

## The wind-up is over: the ball leaves the hand on the super attack flight.
func _launch_super(seat, aim: Vector3) -> void:
	var side: float = m.side(seat.team)
	var hl: float = m.half_length
	var hw: float = m.half_width
	m.ball.frozen = true
	m.ball.velocity = Vector3.ZERO
	if side * m.ball.position.z < 0.2:
		m.ball.position.z = side * 0.2
	var depth := clampf(-side * aim.z, 0.9, hl - 0.55) if aim != Vector3.ZERO else 0.66 * hl
	_flight_from = m.ball.position
	_flight_to = Vector3(clampf(aim.x, -hw + 0.55, hw - 0.55), m.ball.radius(), -side * depth)
	_flight_team = seat.team
	_flight_owner = seat.id
	flight_left = float(_c.voo)
	_trail_next = 0.0
	m.referee.on_touch(seat.id, seat.team, KIND.SPIKE)
	m.mark_spike(seat, _flight_from)
	_markers.append(m.fx.marker(_flight_to, 1.35, VISUAL.CORAL, flight_left))
	_markers.append(m.fx.marker(_flight_to, 1.04, VISUAL.YELLOW, flight_left))
	m.fx.text(seat.body.position + Vector3.UP * 2.4, "SUPERATAQUE", VISUAL.CORAL, 52)
	for k in 3:
		m.fx.ring(seat.body.position + Vector3.UP * (0.3 + k * 0.5), 1.0 + k * 0.4, VISUAL.CORAL, 0.45, -1.0)
	m.fx.big_spike(_flight_from, _flight_to - _flight_from, VISUAL.CORAL)
	seat.contact = {"at": _flight_from, "kind": KIND.SPIKE, "clock": m.referee.clock}
	m.fx.shake(0.35)
	m.view._play(m.view.SOUND_HARD, -2.0, 0.8)

func _super_defense_touch(seat) -> void:
	var ref = m.referee
	var side: float = m.side(seat.team)
	var mate = _defense_mate(seat)
	var from: Vector3 = m.ball.position
	if absf(from.z) < 1.5 and from.y < m.net_height:
		from.y = m.net_height + 0.5
	m.ball.frozen = false
	if mate != null:
		m.ball.launch(KIND.SET, from, Vector3(mate.body.position.x, 0, mate.body.position.z), float(_c.defesa_set))
		ref.on_touch(seat.id, seat.team, KIND.SET)
	else:
		var pair: Array = _c.defesa_manchete
		m.ball.launch(KIND.BUMP, from, Vector3(0, 0, -side * float(pair[1]) * m.half_length), float(pair[0]))
		ref.on_touch(seat.id, seat.team, KIND.BUMP)
	m.fx.text(seat.body.position + Vector3.UP * 2.4, "SUPERDEFESA", VISUAL.LAVENDER, 52)
	m.fx.ring(from, 1.8, VISUAL.LAVENDER, 0.45, -1.0)
	m.fx.speed_lines(seat.body.position + Vector3.UP * 0.6, VISUAL.LAVENDER)
	seat.action = "set" if mate != null else "recieve"
	seat.action_time = 0.0
	seat.contact = {"at": from, "kind": KIND.SET if mate != null or _overhead(seat, from) else KIND.BUMP, "clock": m.referee.clock}

## True when a ball at [param at] is over [param seat]'s head: the hands
## meet it up there (a set's hands) instead of the forearms of a pass.
func _overhead(seat, at: Vector3) -> bool:
	return at.y - seat.body.position.y > float(_c.arrancada.acima_cabeca)

func _defense_mate(seat):
	var ref = m.referee
	if ref.touch_team == seat.team and ref.touches >= 2:
		return null
	if m.REFEREE.team_of_side(m.ball.position.z) != seat.team:
		return null
	var best = null
	var nearest := INF
	for s in m.team_seats(seat.team):
		if s.id == seat.id or not s.body.is_free():
			continue
		var d := absf(s.body.position.z)
		if d < nearest:
			nearest = d
			best = s
	return best

func _counter(seat) -> void:
	_start_dash(seat, "contra")

func _counter_touch(seat) -> void:
	flight_left = 0.0
	_clear_markers()
	m.ball.frozen = false
	m.ball.launch(KIND.BUMP, m.ball.position, Vector3(0, 0, -m.side(seat.team) * 0.56 * m.half_length), 0.3)
	m.referee.on_touch(seat.id, seat.team, KIND.BUMP)
	var high := _overhead(seat, m.ball.position)
	seat.action = "set" if high else "recieve"
	seat.action_time = 0.0
	seat.contact = {"at": m.ball.position, "kind": KIND.SET if high else KIND.BUMP, "clock": m.referee.clock}
	m.fx.text(seat.body.position + Vector3.UP * 2.4, "CONTRA!", VISUAL.LAVENDER, 50)

## Super attack ball with [param left] seconds of flight to go.
func _flight_point(left: float) -> Vector3:
	var total := float(_c.voo)
	var t := clampf(1.0 - left / total, 0.0, 1.0)
	var flat := _flight_from.lerp(_flight_to, t)
	var apex := maxf(_flight_from.y, m.net_height + float(_c.apice))
	var apex_t := float(_c.apice_t)
	var y: float
	if t <= apex_t:
		y = lerpf(_flight_from.y, apex, sin(t / apex_t * PI * 0.5))
	else:
		var d := (t - apex_t) / (1.0 - apex_t)
		y = lerpf(apex, _flight_to.y, pow(d, float(_c.queda)))
	return Vector3(flat.x, y, flat.z)

func _tick_flight(dt: float) -> void:
	flight_left -= dt
	m.ball.position = _flight_point(flight_left)
	var t := clampf(1.0 - flight_left / float(_c.voo), 0.0, 1.0)
	if t >= _trail_next:
		_trail_next += 0.11
		m.fx.ring(m.ball.position, 0.52, VISUAL.YELLOW, 0.2, -1.0)
	# Catch on the target: a human holding Shift in the last 0.22 s.
	if flight_left <= float(_c.defesa_janela):
		var radius: Array = _c.defesa_raio
		for s in m.seats:
			if s.team == _flight_team or s.controller == "bot" or not s.body.is_free() or not s.intent.strafe:
				continue
			var off: Vector3 = s.body.position - _flight_to
			if Vector2(off.x, off.z).length() <= float(radius[0]) and absf(off.y) <= float(radius[1]):
				flight_left = 0.0
				_clear_markers()
				m.ball.frozen = false
				m.ball.launch(KIND.BUMP, m.ball.position, Vector3(0, 0, m.side(s.team) * 2.0), 0.5)
				m.referee.on_touch(s.id, s.team, KIND.BUMP)
				s.action = "recieve"
				s.action_time = 0.0
				s.contact = {"at": m.ball.position, "kind": KIND.BUMP, "clock": m.referee.clock}
				m.fx.text(s.body.position + Vector3.UP * 2.3, "DEFESA NO ALVO", VISUAL.LAVENDER, 46)
				m.fx.ring(s.body.position, 1.0, VISUAL.LAVENDER, 0.4)
				return
	if flight_left <= 0.0:
		_impact()

func _impact() -> void:
	_clear_markers()
	var at := _flight_to
	m.ball_node.visible = false
	m.fx.spawn(IMPACT, Vector3(at.x, 0.02, at.z))
	m.fx.big_spike(at + Vector3.UP * 0.3, Vector3.DOWN, VISUAL.CORAL)
	m.fx.burst(at, VISUAL.CORAL, 24, 2.4)
	m.fx.floor_gust(at)
	m.fx.ring(at, 3.6, VISUAL.CORAL, 0.6)
	m.fx.ring(at, 2.65, VISUAL.CREAM, 0.5)
	m.fx.shake(0.95)
	m.view._play(m.view.SOUND_HARD, 0.0, 0.61)
	m.referee.award(_flight_team, "superataque")

func _clear_markers() -> void:
	for marker in _markers:
		if is_instance_valid(marker):
			marker.queue_free()
	_markers.clear()

# --- Dash to the ball (super defense, counter) ----------------------------------

## Ball centre [param ahead] seconds from now: the super attack flight while
## it flies, otherwise the free flight under gravity (no floor).
func _ball_at(ahead: float) -> Vector3:
	if flight_left > 0.0:
		return _flight_point(flight_left - ahead)
	return m.ball.position + m.ball.velocity * ahead + Vector3.DOWN * 0.5 * m.ball.gravity() * ahead * ahead

## Starts the dash of [param seat] to where the ball can be met (see
## _dash_time). False, and nothing spent, when the ball is out of reach:
## "fora de alcance" over the athlete.
func _start_dash(seat, kind: String) -> bool:
	var best := _dash_time(seat, kind)
	if best < 0.0:
		m.fx.text(seat.body.position + Vector3.UP * 2.3, "fora de alcance", VISUAL.MUTED, 34, 0.4, 0.8)
		return false
	_begin_dash(seat, kind, best)
	return true

## Seconds from now to the touch of a dash by [param seat]: the earliest
## point of the ball's path the athlete reaches at arrancada.velocidade
## (hands arrancada.alcance ahead of the body; a high ball also needs the
## jump's time), at most arrancada.max s ahead (a counter: until the flight
## ends), above arrancada.baixa and below arrancada.alta. Arriving at most
## arrancada.folga late still counts. −1 when there is none.
func _dash_time(seat, kind: String) -> float:
	var d: Dictionary = _c.arrancada
	var speed := float(d.velocidade)
	var reach := float(d.alcance)
	var limit := float(d.max) if kind == "defesa" else flight_left - 0.05
	var b = seat.body
	var best := -1.0
	var best_late := INF
	var t := 1.0 / 60.0
	while t <= limit:
		var p := _ball_at(t)
		if p.y < float(d.baixa):
			break
		if p.y <= float(d.alta):
			var need := maxf(0.0, Vector2(p.x - b.position.x, p.z - b.position.z).length() - reach)
			# A high ball also needs the time to jump up to it.
			var rise := 0.0 if p.y <= float(d.pulo) else float(d.pulo_tempo) * sqrt((p.y - float(d.pulo)) / maxf(float(d.alta) - float(d.pulo), 0.01))
			var late := maxf(need / speed, rise) - t
			if late <= 0.0:
				best = t
				best_late = INF
				break
			if late < best_late:
				best_late = late
				best = t
		t += 1.0 / 60.0
	if best < 0.0 or best_late > float(d.folga) and best_late != INF:
		return -1.0
	return best

func _begin_dash(seat, kind: String, best: float) -> void:
	var d: Dictionary = _c.arrancada
	var b = seat.body
	var to := _ball_at(best)
	var flat := Vector3(to.x - b.position.x, 0.0, to.z - b.position.z)
	var way := flat.normalized() if flat.length() > 0.01 else Vector3(b.facing.x, 0.0, b.facing.z).normalized()
	var stand: Vector3 = b.position + way * maxf(0.0, flat.length() - float(d.alcance))
	stand.y = 0.0
	var mode := "run"
	if to.y < float(d.mergulho):
		mode = "dive"
	elif to.y > float(d.pulo):
		mode = "jump"
	seat.energy = 0.0
	b.chaos_dash = true
	_dash = {"seat": seat.id, "kind": kind, "to": to, "from": b.position, "stand": stand, "way": way,
		"start": m.referee.clock, "at": m.referee.clock + best, "mode": mode,
		"lift": maxf(0.0, to.y - float(d.pulo)) if mode == "jump" else 0.0,
		"touches": m.referee.touches, "last": m.referee.last_toucher, "dived": false}
	m.fx.speed_lines(b.position + Vector3.UP * 0.6, VISUAL.LAVENDER)
	m.fx.ring(b.position, 1.0, VISUAL.LAVENDER, 0.35)

## Moves the dashing [param s] (from the match's body step): toward the
## stand point, a dive lands on the ball, a jump peaks at it. True when
## this seat is dashing (its own step is skipped).
func drive_dash(s, dt: float) -> bool:
	if not _windup.is_empty() and int(_windup.seat) == s.id:
		# Hang time: the attacker stays at the top while the arm cocks.
		s.body.velocity = Vector3.ZERO
		return true
	if _dash.is_empty() or int(_dash.seat) != s.id:
		return false
	var b = s.body
	var total := maxf(float(_dash.at) - float(_dash.start), 1.0 / 60.0)
	var u := clampf((m.referee.clock - float(_dash.start)) / total, 0.0, 1.0)
	var from: Vector3 = _dash.from
	var stand: Vector3 = _dash.stand
	var run := Vector2(stand.x - from.x, stand.z - from.z).length()
	var speed := float(_c.arrancada.velocidade)
	# Full speed until there (eased at the start), then planted for the touch.
	var covered := minf(run, speed * total * u)
	var go: Vector3 = _dash.way
	var at := from + go * covered
	at.y = from.y
	if _dash.mode == "jump":
		# Take-off late enough that the top of the jump meets the ball.
		var up := clampf((u - 0.35) / 0.65, 0.0, 1.0)
		at.y = float(_dash.lift) * sin(up * PI * 0.5)
		b.airborne = up > 0.0
	b.velocity = go * (speed if covered < run else 0.0)
	b.position = at
	b.face_toward(_dash.to)
	if _dash.mode == "dive" and not _dash.dived and (float(_dash.at) - m.referee.clock) <= float(_c.arrancada.mergulho_antes):
		_dash.dived = true
		b.chaos_dash = false
		b.start_dive(go, 0.0)
		b.chaos_dash = true
	return true

## Plays the dash's touch when the ball gets there; cancels it when someone
## else played the ball first.
func _tick_dash() -> void:
	if _dash.is_empty():
		return
	var seat = m.seat_by_id(int(_dash.seat))
	var ref = m.referee
	var played_by_other: bool = ref.touches != int(_dash.touches) or ref.last_toucher != int(_dash.last)
	if played_by_other or (_dash.kind == "contra" and flight_left <= 0.0) or (_dash.kind == "defesa" and m.ball.frozen):
		_end_dash()
		return
	if ref.clock < float(_dash.at):
		return
	var kind: String = _dash.kind
	_end_dash()
	if kind == "contra":
		_counter_touch(seat)
	else:
		_super_defense_touch(seat)

## Seat id the ball is reserved for (a dash on its way to it), or −1.
func reserved_by() -> int:
	return int(_dash.seat) if not _dash.is_empty() else -1

func _end_dash() -> void:
	if _dash.is_empty():
		return
	var seat = m.seat_by_id(int(_dash.seat))
	_dash = {}
	if seat == null:
		return
	var b = seat.body
	b.chaos_dash = false
	if b.position.y > 0.05:
		b.airborne = true
		b.velocity.y = 0.0
	if b.diving <= 0.0:
		b.velocity = Vector3(b.velocity.x, b.velocity.y, b.velocity.z) * 0.4

# --- Per tick ------------------------------------------------------------------

func tick(dt: float) -> void:
	if m.phase != m.Phase.LIVE:
		_end_dash()
		return
	_tick_dash()
	if not _windup.is_empty():
		_windup.left = float(_windup.left) - dt
		if float(_windup.left) <= 0.0:
			var attacker = m.seat_by_id(int(_windup.seat))
			var aim: Vector3 = _windup.aim
			_windup = {}
			_launch_super(attacker, aim)
		return
	if flight_left > 0.0:
		_tick_flight(dt)
		return
	if not _pending_super.is_empty():
		var seat = m.seat_by_id(int(_pending_super.seat))
		if seat.body.airborne:
			_super_attack(seat, _pending_super.aim)
			_pending_super.clear()
		elif m.referee.clock > float(_pending_super.until):
			_pending_super.clear()
	_bot_powers()
	_plane_carry()
	_effects(dt)
	_spikes_and_holes()
	var calm: bool = not hazards.other_disaster_active and not hazards.wave_active and hazards.weather.left <= 0.0
	for s in m.seats:
		if s.body.chaos_out > 0.0 or s.body.chaos_trapped > 0.0:
			calm = false
	if calm:
		_wait -= dt
		if _wait <= 0.0:
			_start_event()
			var range: Array = _c.espera
			_wait = rng.randf_range(float(range[0]), float(range[1]))

func _start_event() -> void:
	if _deck.is_empty():
		_deck = EVENTS.duplicate()
		_deck.shuffle()
	var event: String = _deck.pop_back()
	var side := 1.0 if rng.randf() < 0.5 else -1.0
	var center := Vector3(rng.randf_range(-0.35, 0.35) * m.half_width, 0.0, side * 0.52 * m.half_length)
	_hit_this_event.clear()
	if m.lan != null:
		m.lan.broadcast_event("hazard", [event, side, center])
	match event:
		"plane": hazards.flyby(side)
		"hole": hazards.open_hole(center)
		"ice": hazards.start_ice(center)
		"wave": hazards.start_wave(side, m.half_width, m.half_length)
		_: hazards.weather.start(event, side, m.half_width, m.half_length)

func _plane_carry() -> void:
	if not hazards.plane_flying():
		if _carrying:
			_carrying = false
			m.ball.frozen = false
			m.ball.velocity = Vector3(0, -2, 0)
		return
	if not _carrying and hazards.plane_catches(m.ball.position):
		_carrying = true
	if _carrying:
		m.ball.frozen = true
		m.ball.position = hazards.plane_carry_position()

func _effects(dt: float) -> void:
	var weather = hazards.weather
	if hazards.wave_active:
		var dir: float = hazards.wave_direction
		for s in m.seats:
			if not _hit_this_event.has(s.id) and hazards.wave_reaches(s.body.position + Vector3.UP * 0.5):
				_hit_this_event[s.id] = true
				# Swept off the feet, onto the back.
				s.body.knock(Vector3(0, 2.1, dir * 8.0), s.body.knock_time(), true)
		if not _hit_this_event.has("ball") and hazards.wave_reaches(m.ball.position) and not m.ball.frozen:
			_hit_this_event["ball"] = true
			m.ball.velocity = Vector3(0, 3.9, dir * 8.0)
	if weather.left > 0.0:
		match weather.kind:
			"wind":
				if not m.ball.frozen:
					m.ball.velocity.x += weather.direction * 5.5 * dt
			"tornado":
				var center: Vector3 = weather.tornado_position
				for s in m.seats:
					if not _hit_this_event.has(s.id) and Vector2(s.body.position.x - center.x, s.body.position.z - center.z).length() < 2.2:
						_hit_this_event[s.id] = true
						s.body.knock(Vector3(4, 4, weather.direction * 6.0), s.body.knock_time())
						s.body.spin = 16.0
				if not m.ball.frozen and m.ball.position.distance_to(center + Vector3.UP * 1.5) < 2.6:
					m.ball.velocity += Vector3(5, 10, weather.direction * 7.0) * dt

func _spikes_and_holes() -> void:
	for s in m.seats:
		var b = s.body
		if b.airborne or b.chaos_out > 0.0 or b.chaos_trapped > 0.0:
			continue
		if hazards.weather.on_spikes(b.position):
			b.chaos_trapped = float(_c.preso)
			b.velocity = Vector3.ZERO
			m.fx.text(b.position + Vector3.UP * 2.3, "Preso por 3 s", VISUAL.YELLOW, 40)
		elif hazards.hole_open and Vector2(b.position.x - hazards.hole_center.x, b.position.z - hazards.hole_center.z).length() < HAZARDS.HOLE_RADIUS:
			b.chaos_out = float(_c.fora)
			m.fx.text(b.position + Vector3.UP * 2.3, "Fora por 3 s", VISUAL.YELLOW, 40)
			_fall(s)

func _fall(s) -> void:
	var b = s.body
	var drop := create_tween()
	# Into the hole under gravity (ease in), arms up (volley_animation).
	drop.tween_method(func(y): b.position.y = y, 0.0, -2.5, 0.42).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	drop.tween_interval(float(_c.fora) - 0.42)
	drop.tween_callback(func():
		b.chaos_out = 0.0
		# Back in, dropping onto the baseline from a little height.
		b.position = Vector3(0, 0.6, m.side(s.team) * (m.half_length - 0.7))
		b.velocity = Vector3.ZERO
		b.airborne = true
		m.fx.ring(b.position, 1.1, VISUAL.YELLOW, 0.4))

## Ice and other slowdowns before the body steps.
func apply_slow(s) -> void:
	s.body.on_ice = hazards.on_ice(s.body.position)
	if s.body.chaos_out > 0.0:
		s.body.chaos_out = maxf(0.0, s.body.chaos_out)

func _bot_powers() -> void:
	for s in m.seats:
		if s.controller != "bot" or s.energy < 1.0 or not s.body.is_free():
			continue
		var my_side: bool = m.REFEREE.team_of_side(m.ball.position.z) == s.team
		if s.body.airborne and my_side and m.ball.position.y >= 2.0 and m.ball.position.distance_to(s.body.chest()) < 2.1:
			_super_attack(s, Vector3(rng.randf_range(-3, 3), 0, -m.side(s.team) * 6.0))
		elif m.referee.last_team != s.team and my_side and m.ball.velocity.y < 0.0 and m.ball.position.y < 1.35 \
				and _dash_time(s, "defesa") >= 0.0:
			_super_defense(s)

# --- Replay ----------------------------------------------------------------------

## The event's visible state for the replay: every piece of the plane, wave,
## hole, ice, rain, wind, tornado and spikes as [instance id, transform,
## visible]. Effects (texts, rings, craters) are logged by volley_fx instead.
func snapshot() -> Array:
	var pieces: Array = []
	for node in hazards.find_children("*", "Node3D", true, false):
		pieces.append([node.get_instance_id(), (node as Node3D).global_transform, (node as Node3D).visible])
	return pieces

var _live: Array = []

## Replay starts: the live event pauses (its timers and tweens) and its
## state is kept to come back to.
func begin_replay() -> void:
	if hazards.process_mode == Node.PROCESS_MODE_DISABLED:
		return  # already in a replay
	_live = snapshot()
	hazards.process_mode = Node.PROCESS_MODE_DISABLED

## Shows the event as it was in a recorded [param pieces] (snapshot());
## pieces made after that moment are hidden.
func show_snapshot(pieces: Array) -> void:
	var shown := {}
	for piece in pieces:
		var node := instance_from_id(int(piece[0])) as Node3D
		if node == null or not is_instance_valid(node):
			continue
		node.global_transform = piece[1]
		node.visible = piece[2]
		shown[int(piece[0])] = true
	for node in hazards.find_children("*", "Node3D", true, false):
		if not shown.has(node.get_instance_id()):
			(node as Node3D).visible = false

## Replay over: the live event comes back where it was and goes on.
func end_replay() -> void:
	if hazards.process_mode != Node.PROCESS_MODE_DISABLED:
		return  # no replay to end (an empty _live would hide every piece)
	show_snapshot(_live)
	_live.clear()
	hazards.process_mode = Node.PROCESS_MODE_INHERIT

## Local instance IDs cannot cross machines. Resolve the same visual through
## its child-index path; reliable hazard events construct the matching pieces.
func network_snapshot(recorded: Array = []) -> Array:
	var pieces: Array = []
	for piece in (snapshot() if recorded.is_empty() else recorded):
		var node := instance_from_id(int(piece[0])) as Node3D
		if node == null or not hazards.is_ancestor_of(node):
			continue
		var indices: Array = []
		var cursor: Node = node
		while cursor != hazards:
			indices.push_front(cursor.get_index())
			cursor = cursor.get_parent()
		pieces.append([indices, piece[1], piece[2]])
	return pieces

func show_network_snapshot(pieces: Array) -> void:
	for piece in pieces:
		var node: Node = hazards
		for index in piece[0]:
			if node == null or int(index) >= node.get_child_count():
				node = null
				break
			node = node.get_child(int(index))
		if node is Node3D:
			node.global_transform = piece[1]
			node.visible = piece[2]

## Live hazards for the network: every piece as [child-index path, local
## transform, visible]. Local transforms do not change for the pieces carried
## by a moving parent (the plane's parts), so few change from frame to frame.
func network_pieces() -> Array:
	var pieces: Array = []
	for node in hazards.find_children("*", "Node3D", true, false):
		var indices: Array = []
		var cursor: Node = node
		while cursor != hazards:
			indices.push_front(cursor.get_index())
			cursor = cursor.get_parent()
		pieces.append([indices, (node as Node3D).transform, (node as Node3D).visible])
	return pieces

## Guest: checks its pieces against the host's (network_pieces()). The
## guest animates every event itself from its start, a little later than the
## host, so a piece is put where the host has it only when it is clearly off
## (NET_FAR metres, or shown / hidden the other way) in two checks in a row:
## a check that is merely older than the local animation never pulls it back.
func show_network_pieces(pieces: Array) -> void:
	for piece in pieces:
		var node: Node = hazards
		for index in piece[0]:
			if node == null or int(index) >= node.get_child_count():
				node = null
				break
			node = node.get_child(int(index))
		if not node is Node3D:
			continue
		var body := node as Node3D
		var key := str(piece[0])
		var want: Transform3D = piece[1]
		var off := body.visible != bool(piece[2]) or body.transform.origin.distance_to(want.origin) > NET_FAR
		if not off:
			_net_off.erase(key)
			continue
		var count := int(_net_off.get(key, 0)) + 1
		if count >= 2:
			body.transform = want
			body.visible = bool(piece[2])
			_net_off.erase(key)
		else:
			_net_off[key] = count

## Guest: pieces found off in the last check (show_network_pieces).
var _net_off := {}
const NET_FAR := 1.0

func show_network_event(args: Array) -> void:
	var event := String(args[0])
	var side := float(args[1])
	var center: Vector3 = args[2]
	match event:
		"plane": hazards.flyby(side)
		"hole": hazards.open_hole(center)
		"ice": hazards.start_ice(center)
		"wave": hazards.start_wave(side, m.half_width, m.half_length)
		_: hazards.weather.start(event, side, m.half_width, m.half_length)
