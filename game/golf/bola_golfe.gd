extends RefCounted
## The golf ball (game/golf/golfe.gd), pure: flight with drag, the lift of
## backspin, a sideways curve and the wind; then bounces and roll that
## depend on the ground (game/data/golfe.json "terrenos"), the slope of the
## ground (greens break), and the cup. The ground is a Callable(x, z) ->
## {h: height, n: normal, lie: "tee"|"fairway"|"rough"|"bunker"|"green"|
## "agua"|"fora"} (game/golf/campo_golfe.gd), so tests and the bots'
## planning run it on any ground.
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
var time := 0.0
## Where the ball first touched the ground (carry), and the distance.
var landed_at := Vector3.INF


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
	vel = velocity
	backspin = spin_back
	side = spin_side
	landing_keep = keep
	bounces = 0
	time = 0.0
	landed_at = Vector3.INF
	# A putt (no lift) starts rolling.
	state = "rolando" if velocity.y <= 0.01 else "voo"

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
		state = "parada"

func _fly(dt: float, wind: Vector3, ground: Callable, cup: Vector3) -> void:
	var speed := vel.length()
	var acc := Vector3(0.0, -_phys("gravidade"), 0.0)
	acc -= vel * _phys("arrasto") * speed
	acc += Vector3.UP * _phys("sustentacao") * backspin * speed
	var flat_vel := Vector3(vel.x, 0.0, vel.z)
	if flat_vel.length() > 0.5:
		var right := flat_vel.normalized().cross(Vector3.UP)
		acc += right * side * _phys("curva")
	acc += Vector3(wind.x, 0.0, wind.z) * float(tuning().get("vento", {}).get("efeito", 0.1))
	backspin *= exp(-dt * 0.25)
	vel += acc * dt
	pos += vel * dt
	var below: Dictionary = ground.call(pos.x, pos.z)
	if pos.y <= float(below.h):
		pos.y = float(below.h)
		_touch(below, cup)

## The ball meets the ground: water and out of bounds end the shot; else
## it bounces (the first landing keeps landing_keep of its run).
func _touch(below: Dictionary, cup: Vector3) -> void:
	lie = String(below.lie)
	if landed_at == Vector3.INF:
		landed_at = pos
	if lie in ["agua", "fora"]:
		state = lie
		vel = Vector3.ZERO
		return
	# Straight into the cup (a slam dunk).
	if Vector2(pos.x - cup.x, pos.z - cup.z).length() < _phys("buraco") and vel.length() < 9.0:
		_holed(cup)
		return
	var n: Vector3 = below.n
	var into := vel.dot(n)
	var ground_info: Dictionary = tuning().get("terrenos", {}).get(lie, {})
	var bounce := float(ground_info.get("quique", 0.2))
	var along := vel - n * into
	if bounces == 0:
		# Spin decides the run; sand and long grass grab the ball as it lands.
		along *= landing_keep * float(ground_info.get("retencao", 1.0))
	bounces += 1
	if -into < ROLL_BELOW / maxf(bounce, 0.05) * 0.5 or bounces > 6:
		vel = along
		state = "rolando"
	else:
		vel = along - n * into * bounce

func _roll(dt: float, ground: Callable, cup: Vector3) -> void:
	var here: Dictionary = ground.call(pos.x, pos.z)
	lie = String(here.lie)
	if lie in ["agua", "fora"]:
		state = lie
		vel = Vector3.ZERO
		return
	var n: Vector3 = here.n
	var gravity := Vector3(0.0, -_phys("gravidade"), 0.0)
	var downhill := (gravity - n * gravity.dot(n)) * _phys("inclinacao_green")
	var friction := float(tuning().get("terrenos", {}).get(lie, {}).get("atrito", 1.0))
	vel -= n * vel.dot(n)
	var speed := vel.length()
	if speed > 0.0001:
		var slowed := maxf(0.0, speed - friction * dt)
		vel = vel / speed * slowed
	vel += downhill * dt
	pos += vel * dt
	pos.y = float(ground.call(pos.x, pos.z).h)
	var to_cup := Vector2(pos.x - cup.x, pos.z - cup.z).length()
	if to_cup < _phys("buraco") and vel.length() < _phys("captura"):
		_holed(cup)
		return
	# At rest when slow and the slope cannot overcome the grass.
	if vel.length() < _phys("parada") and downhill.length() < friction * 0.9:
		vel = Vector3.ZERO
		state = "parada"

func _holed(cup: Vector3) -> void:
	pos = cup
	vel = Vector3.ZERO
	state = "buraco"

## Runs the whole shot; returns the ball (state, pos, landed_at). For the
## launch calibration and the bots' planning.
static func simulate(origin: Vector3, velocity: Vector3, spin_back: float, spin_side: float, keep: float,
		wind: Vector3, ground: Callable, cup: Vector3) -> RefCounted:
	var ball := new()
	ball.launch(origin, velocity, spin_back, spin_side, keep)
	while ball.moving():
		ball.step(DT, wind, ground, cup)
	return ball
