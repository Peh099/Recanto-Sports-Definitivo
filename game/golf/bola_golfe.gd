extends RefCounted
## The golf ball (game/golf/golfe.gd), pure: flight with drag, the lift of
## backspin, a sideways curve and the wind; then bounces and roll that
## depend on the ground (game/data/golfe.json "terrenos"), the slope of the
## ground (greens break), and the cup. The ground is a Callable(x, z) ->
## {h: height, n: normal, lie: "tee"|"fairway"|"rough"|"bunker"|"green"|
## "agua"|"fora"|"lama"} (game/golf/campo_golfe.gd), so tests and the bots'
## planning run it on any ground. Where an obstacle stands the ground also
## gives "solid" {c, r, top, v} (a tree or rock: the ball bounces off it;
## v, the velocity of something passing, is added to the ball),
## "push" (a boost strip: the rolling ball speeds up along it) or "ring"
## {low, high, push} (a wind arch: pushes the ball flying through it).
##
## Units: meters, seconds. state: "parada" (at rest), "voo", "rolando",
## "buraco" (holed), "agua", "fora" (out of bounds).

const DATA_PATH := "res://game/data/golfe.json"
const DT := 1.0 / 120.0
## Longest a shot is simulated (s): a ball still moving then stops.
const MAX_TIME := 40.0
## A bounce slower than this (m/s, into the ground) turns into a roll.
const ROLL_BELOW := 1.1

static var _tuning: Dictionary = {}

var pos := Vector3.ZERO
var vel := Vector3.ZERO
## Backspin (lift in flight); side: sideways acceleration (m/s², + = right
## of the travel direction: a fade / slice for a right-hander).
var backspin := 0.0
var side := 0.0
## Share of the along-ground speed kept at the first landing (spin: backspin
## stops the ball, topspin lets it run).
var landing_keep := 0.75
var state := "parada"
var lie := "tee"
var bounces := 0
## Obstacles the ball hit (trees, rocks), for sounds.
var hits := 0
var time := 0.0
## Where the ball first touched the ground (carry), and the distance.
var landed_at := Vector3.INF
## Golfe Caos (design/gdd/golfe-caos.md): this ball's physics multipliers
## for the hole's card {gravidade, atrito: {lie: mult}, inclinacao, quique,
## quique_max, retencao}, the items {foguete: launch speed mult, ima: {raio,
## puxao, captura} (pulled to the cup), fantasma: true (through every
## obstacle)}, the traffic {transito: {multiplica, sobe}} and extra cups
## {cups: [Vector3]} (the rooftop hole); empty: the plain game. [member sticky]: the Terremoto shot,
## the ball stops dead where it first touches the ground ([member stuck]
## then says it did).
var mods: Dictionary = {}
var sticky := false
var stuck := false
## Times a vehicle threw the ball (Golfe Caos traffic), for the message.
var run_over := 0
## Times this shot hit the flagstick (_pin), and how fast (m/s, along the
## ground) the last hit was: for the sound, the flag's wobble and the message.
var pin_hits := 0
var pin_speed := 0.0
## In flight: the highest anything reaches near where the ground was last
## asked ("ceiling" of the answer, if the ground gives one) and where that
## was; above it, within SKY_REACH, there is nothing to meet and the ground
## is not asked again. Rolling: the last answer and where it was given.
var _sky := Vector3(0.0, INF, 0.0)
var _here := {}
var _here_at := Vector3.INF
## How far (m) a ceiling holds around where it was given (campo_golfe.gd
## gives the highest of the cell and its neighbours: 8 m cells).
const SKY_REACH := 7.5
## Faster than this (m/s), something passing is a vehicle, not an animal.
const VEHICLE_SPEED := 2.0
## A ball this far (m) below a roof's top or less, over it, is on the roof
## (it came from above); lower, it meets the walls.
const ROOF_STEP := 0.6
## Rolling off a roof: a drop bigger than this (m) to the ground below and
## the ball falls (flies) instead of following the ground.
const ROOF_DROP := 0.5


static func tuning() -> Dictionary:
	if _tuning.is_empty():
		var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(DATA_PATH))
		_tuning = parsed if parsed is Dictionary else {}
	return _tuning

static func _phys(key: String) -> float:
	return float(tuning().get("fisica", {}).get(key, 0.0))

## Flat fairway everywhere (calibration and tests).
static func flat(_x: float, _z: float) -> Dictionary:
	return {"h": 0.0, "n": Vector3.UP, "lie": "fairway"}

func launch(origin: Vector3, velocity: Vector3, spin_back: float, spin_side: float, keep: float) -> void:
	pos = origin
	vel = velocity * float(mods.get("foguete", 1.0))
	backspin = spin_back
	side = spin_side
	landing_keep = keep
	bounces = 0
	hits = 0
	time = 0.0
	landed_at = Vector3.INF
	stuck = false
	run_over = 0
	pin_hits = 0
	pin_speed = 0.0
	_sky = Vector3(0.0, INF, 0.0)
	_here = {}
	_here_at = Vector3.INF
	# A putt (no lift) starts rolling.
	state = "rolando" if vel.y <= 0.01 else "voo"

func moving() -> bool:
	return state in ["voo", "rolando"]

## One step of [param dt] s. [param wind]: m/s (horizontal). [param cup]:
## the hole's position.
func step(dt: float, wind: Vector3, ground: Callable, cup: Vector3) -> void:
	if not moving():
		return
	time += dt
	if state == "voo":
		_fly(dt, wind, ground, cup)
	else:
		_roll(dt, ground, cup)
	if time > MAX_TIME and moving():
		var below := _surface(ground.call(pos.x, pos.z))
		pos.y = float(below.h)
		lie = String(below.lie)
		vel = Vector3.ZERO
		state = lie if lie in ["agua", "fora"] else "parada"

func _fly(dt: float, wind: Vector3, ground: Callable, cup: Vector3) -> void:
	var speed := vel.length()
	var acc := Vector3(0.0, -_gravity(), 0.0)
	acc -= vel * _phys("arrasto") * speed
	acc += Vector3.UP * _phys("sustentacao") * backspin * speed
	var flat_vel := Vector3(vel.x, 0.0, vel.z)
	if flat_vel.length() > 0.5:
		var right := flat_vel.normalized().cross(Vector3.UP)
		acc += right * side * _phys("curva")
	acc += Vector3(wind.x, 0.0, wind.z) * float(tuning().get("vento", {}).get("efeito", 0.1))
	backspin *= exp(-dt * 0.25)
	vel += acc * dt
	var from := pos
	pos += vel * dt
	_pin(cup, from)
	if pos.y > _sky.y and Vector2(pos.x - _sky.x, pos.z - _sky.z).length() < SKY_REACH:
		return
	var below: Dictionary = _surface(ground.call(pos.x, pos.z))
	_sky = Vector3(pos.x, float(below.get("ceiling", INF)), pos.z)
	if below.has("ring"):
		var ring: Dictionary = below.ring
		if pos.y > float(ring.low) and pos.y < float(ring.high):
			vel += (ring.push as Vector3) * dt
	if below.has("solid") and pos.y < float(below.solid.top) and not mods.has("fantasma"):
		_bounce_off(below.solid, true)
		below = _surface(ground.call(pos.x, pos.z))
	if pos.y <= float(below.h):
		pos.y = float(below.h)
		_touch(below, cup)

## The ball meets the ground: water and out of bounds end the shot; else
## it bounces (the first landing keeps landing_keep of its run).
func _touch(below: Dictionary, cup: Vector3) -> void:
	lie = String(below.lie)
	if landed_at == Vector3.INF:
		landed_at = pos
	if lie in ["agua", "fora", "lava", "abismo"]:
		state = "agua" if lie == "agua" else "fora"
		vel = Vector3.ZERO
		return
	# Straight into the cup (a slam dunk; a Terremoto ball drops at any speed).
	var cup_r_air := maxf(_phys("buraco"), float(tuning().get("fisica", {}).get("buraco_suave", 0.26)))
	var at_cup := Vector2(pos.x - cup.x, pos.z - cup.z).length() < cup_r_air
	if at_cup and (vel.length() < 10.5 or sticky):
		_holed(cup)
		return
	var other := _other_cup(INF if sticky else 10.5)
	if other.is_finite():
		_holed(other)
		return
	if sticky:
		vel = Vector3.ZERO
		state = "parada"
		stuck = true
		return
	var n: Vector3 = below.n
	var into := vel.dot(n)
	var ground_info: Dictionary = tuning().get("terrenos", {}).get(lie, {})
	var bounce := float(ground_info.get("quique", 0.2))
	if mods.has("quique"):
		bounce = minf(bounce * float(mods.quique), float(mods.get("quique_max", 0.8)))
	var along := vel - n * into
	if bounces == 0:
		# Spin decides the run; sand and long grass grab the ball as it lands.
		along *= landing_keep * float(mods.get("retencao", ground_info.get("retencao", 1.0)))
	bounces += 1
	if -into < ROLL_BELOW / maxf(bounce, 0.05) * 0.5 or bounces > 6:
		vel = along
		state = "rolando"
	else:
		vel = along - n * into * bounce

func _roll(dt: float, ground: Callable, cup: Vector3) -> void:
	# The ground where the last step left the ball was asked for already.
	var here: Dictionary = _here if pos == _here_at else _surface(ground.call(pos.x, pos.z))
	lie = String(here.lie)
	if lie in ["agua", "fora", "lava", "abismo"]:
		state = "agua" if lie == "agua" else "fora"
		vel = Vector3.ZERO
		return
	var n: Vector3 = here.n
	var gravity := Vector3(0.0, -_gravity(), 0.0)
	var downhill := (gravity - n * gravity.dot(n)) * _phys("inclinacao_green") * float(mods.get("inclinacao", 1.0))
	var friction := float(tuning().get("terrenos", {}).get(lie, {}).get("atrito", 1.0))
	# The ground's own grip still decides whether the ball can rest on a
	# slope; a card's slicker ground (ice) only makes it run farther.
	var grip := friction
	friction *= float(mods.get("atrito", {}).get(lie, 1.0))
	vel -= n * vel.dot(n)
	if here.has("solid") and not mods.has("fantasma"):
		_bounce_off(here.solid, false)
		if state == "voo":
			_here_at = Vector3.INF
			return
	# The magnet: near the cup the ball turns toward it and is nudged on
	# (a little more than the grass holds it back; not a sling).
	var magnet: Dictionary = mods.get("ima", {})
	var to_hole := Vector3(cup.x - pos.x, 0.0, cup.z - pos.z)
	if not magnet.is_empty() and to_hole.length() < float(magnet.get("raio", 12.0)) and to_hole.length() > 0.01:
		var toward := to_hole.normalized()
		var flat_speed := Vector2(vel.x, vel.z).length()
		if flat_speed > 0.01:
			var heading := Vector3(vel.x, 0.0, vel.z) / flat_speed
			heading = heading.slerp(toward, minf(1.0, float(magnet.get("guia", 3.0)) * dt)).normalized()
			vel = Vector3(heading.x * flat_speed, vel.y, heading.z * flat_speed)
		vel += toward * float(magnet.get("puxao", 0.8)) * dt
	if here.has("push"):
		vel += (here.push as Vector3) * dt
	# Cup-rim funnel physics: when a rolling ball nears the hole at putting speed,
	# the recessed lip gently pulls it toward the center and slows it over the rim
	# so close putts drop in instead of gliding straight past.
	var base_cap := float(tuning().get("fisica", {}).get("captura_green", 2.65)) if lie == "green" else _phys("captura")
	var cup_capture := base_cap * float(magnet.get("captura", 1.0))
	var funnel_r := float(tuning().get("fisica", {}).get("funil_raio", 0.72))
	var funnel_f := float(tuning().get("fisica", {}).get("funil_forca", 3.0))
	var dist_to_hole := to_hole.length()
	if lie == "green" and dist_to_hole > 0.005 and dist_to_hole < funnel_r and vel.length() < cup_capture * 0.98:
		var rim_w := 1.0 - dist_to_hole / funnel_r
		vel += to_hole.normalized() * funnel_f * rim_w * dt
		if dist_to_hole < float(tuning().get("fisica", {}).get("buraco_suave", 0.26)):
			vel *= maxf(0.0, 1.0 - 2.6 * dt)
	var speed := vel.length()
	if speed > 0.0001:
		var slowed := maxf(0.0, speed - friction * dt)
		vel = vel / speed * slowed
	vel += downhill * dt
	var from := pos
	pos += vel * dt
	# The flagstick first: a ball it slows down over the cup drops in below.
	_pin(cup, from)
	var was := lie
	_here = _surface(ground.call(pos.x, pos.z))
	# Off the edge of a roof: it falls.
	if was == "telhado" and pos.y - float(_here.h) > ROOF_DROP:
		state = "voo"
		_here = {}
		_here_at = Vector3.INF
		return
	pos.y = float(_here.h)
	_here_at = pos
	lie = String(_here.lie)
	if lie in ["agua", "fora", "lava", "abismo"]:
		state = "agua" if lie == "agua" else "fora"
		vel = Vector3.ZERO
		return
	# Sweep segment from -> pos against the cup so rolling balls never skip over it.
	var seg_closest := Geometry2D.get_closest_point_to_segment(Vector2(cup.x, cup.z), Vector2(from.x, from.z), Vector2(pos.x, pos.z))
	var to_cup := seg_closest.distance_to(Vector2(cup.x, cup.z))
	var soft_r := float(tuning().get("fisica", {}).get("buraco_suave", 0.26))
	var cap_r := soft_r if lie == "green" else _phys("buraco")
	var speed_now := vel.length()
	if to_cup < cap_r and speed_now < cup_capture:
		_holed(cup)
		return
	var other := _other_cup(cup_capture)
	if other.is_finite():
		_holed(other)
		return
	# At rest when slow and the slope cannot overcome the grass.
	if vel.length() < _phys("parada") and downhill.length() < grip * 0.9 and not here.has("push"):
		vel = Vector3.ZERO
		state = "parada"

## The ball meets a tree or rock (a standing cylinder): it bounces back off
## its side, slower, and is put just outside it.
func _bounce_off(solid: Dictionary, flying: bool) -> void:
	var c: Vector2 = solid.c
	var out := Vector2(pos.x - c.x, pos.z - c.y)
	var flat := Vector2(vel.x, vel.z)
	if out.length() < 0.01:
		out = -flat if flat.length() > 0.01 else Vector2(1, 0)
	out = out.normalized()
	if flat.dot(out) < 0.0:
		flat -= out * 2.0 * flat.dot(out)
	var keep := float(solid.get("rebound", tuning().get("obstaculos", {}).get("solido_quique", 0.35)))
	flat *= keep
	# Something moving (a cart, a bike) also carries the ball along with it.
	var carry: Variant = solid.get("v")
	var lift := vel.y * (keep if flying else 1.0)
	if carry is Vector2:
		flat += carry
		# Golfe Caos traffic: a vehicle (not an animal) throws the ball.
		var traffic: Dictionary = mods.get("transito", {})
		if not traffic.is_empty() and (carry as Vector2).length() > VEHICLE_SPEED:
			flat += (carry as Vector2) * (float(traffic.get("multiplica", 2.2)) - 1.0)
			lift = maxf(lift, float(traffic.get("sobe", 6.0)))
			run_over += 1
			state = "voo"
	vel = Vector3(flat.x, lift, flat.y)
	var edge := c + out * (float(solid.r) + 0.05)
	pos.x = edge.x
	pos.z = edge.y
	hits += 1

## The flagstick (game/data/golfe.json "bandeira"): a thin pole standing in
## the middle of the cup (and of every extra cup), up to its height. A ball
## meeting it keeps "atrito" of its speed along the pole and bounces back with
## "quique" of its speed into it, and is put just outside it. Nothing else
## decides: a ball the pole slows down over the cup drops in through the usual
## capture (rolling: slower than "captura"; flying: it falls along the pole
## and lands in the cup; one slower than "cai_voo" dies against it and slides
## down it), a firm hit bounces back out and a glancing one runs
## on. The pole is thinner than the cup, so a ball touching it is over the hole.
func _pin(cup: Vector3, from: Vector3) -> void:
	var pin: Dictionary = tuning().get("bandeira", {})
	if pin.is_empty():
		return
	var reach := float(pin.get("raio", 0.045)) + float(pin.get("bola_raio", 0.021))
	var cups: Array = [cup]
	cups.append_array(mods.get("cups", []))
	for at in cups:
		var c: Vector3 = at
		if not c.is_finite():
			continue
		# The whole step, not only where it ended: a fast ball moves more than
		# the pole is wide in one step (14 m/s: 12 cm) and would pass through.
		var start := Vector2(from.x - c.x, from.z - c.z)
		var travel := Vector2(pos.x - from.x, pos.z - from.z)
		var t := _first_touch(start, travel, reach)
		if t < 0.0:
			continue
		var touch := from.lerp(pos, t)
		if touch.y < c.y - 0.05 or touch.y > c.y + float(pin.get("altura", 3.6)):
			continue
		pos = touch
		var out := Vector2(pos.x - c.x, pos.z - c.z)
		var distance := out.length()
		var flat := Vector2(vel.x, vel.z)
		var normal := out / distance if distance > 0.0001 else (-flat.normalized() if flat.length() > 0.0001 else Vector2.RIGHT)
		var into := flat.dot(normal)
		if into < 0.0:
			pin_speed = flat.length()
			if state == "voo" and pin_speed < float(pin.get("cai_voo", 6.0)):
				# In the air and not too fast: it dies against the pole and
				# slides down it into the cup.
				flat = Vector2.ZERO
			else:
				var along := flat - normal * into
				flat = along * float(pin.get("atrito", 0.8)) - normal * into * float(pin.get("quique", 0.35))
			vel = Vector3(flat.x, vel.y, flat.y)
			pin_hits += 1
		pos.x = c.x + normal.x * reach
		pos.z = c.z + normal.y * reach
		return

## The first point (0 to 1 along [param travel], from [param start], both
## relative to the pole's axis) where the ball is [param reach] from the
## axis; 0 if it starts that close and moves in; -1 if this step never comes
## that close. A ball just put against the pole (after a hit) and moving away
## does not touch it again: else it would stick to it every step.
static func _first_touch(start: Vector2, travel: Vector2, reach: float) -> float:
	if start.length() < reach:
		return 0.0 if start.dot(travel) < 0.0 else -1.0
	var a := travel.length_squared()
	if a < 0.0000001:
		return -1.0
	var b := 2.0 * start.dot(travel)
	var c := start.length_squared() - reach * reach
	var disc := b * b - 4.0 * a * c
	if disc < 0.0:
		return -1.0
	var t := (-b - sqrt(disc)) / (2.0 * a)
	return t if t >= 0.0 and t <= 1.0 else -1.0

## The ground's answer as the ball meets it: over a roof (a "roof" solid)
## and no lower than ROOF_STEP under its top, the roof itself (flat, the
## "telhado" lie, no wall).
func _surface(answer: Dictionary) -> Dictionary:
	var solid: Variant = answer.get("solid")
	if not (solid is Dictionary and (solid as Dictionary).has("roof")):
		return answer
	var top := float(solid.top)
	if pos.y < top - ROOF_STEP:
		return answer
	var on_top := answer.duplicate()
	on_top.erase("solid")
	on_top.h = top
	on_top.n = Vector3.UP
	on_top.lie = "telhado"
	return on_top

## An extra cup (mods "cups") the ball is at, slower than [param fastest]
## (m/s); Vector3.INF when none.
func _other_cup(fastest: float) -> Vector3:
	for c in mods.get("cups", []):
		var at: Vector3 = c
		if Vector2(pos.x - at.x, pos.z - at.z).length() < _phys("buraco") and absf(pos.y - at.y) < 1.0 and vel.length() < fastest:
			return at
	return Vector3.INF

## Gravity on this ball (m/s²): the game's, times the card's.
func _gravity() -> float:
	return _phys("gravidade") * float(mods.get("gravidade", 1.0))

func _holed(cup: Vector3) -> void:
	pos = cup
	vel = Vector3.ZERO
	state = "buraco"

## Runs the whole shot; returns the ball (state, pos, landed_at). For the
## launch calibration and the bots' planning.
static func simulate(origin: Vector3, velocity: Vector3, spin_back: float, spin_side: float, keep: float,
		wind: Vector3, ground: Callable, cup: Vector3, with_mods := {}) -> RefCounted:
	var ball := new()
	ball.mods = with_mods
	ball.launch(origin, velocity, spin_back, spin_side, keep)
	while ball.moving():
		ball.step(DT, wind, ground, cup)
	return ball
