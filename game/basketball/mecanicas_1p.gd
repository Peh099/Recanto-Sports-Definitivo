extends RefCounted
## First-person basketball mechanics, as pure rules (no nodes): where the
## ball and the hands are drawn in the player's own view while dribbling,
## the charged jump, the window of shot power that reaches the rim from where
## the player stands and aims (the arc meter beside the rim), and whether a
## poke is aimed at the ball. basketball.gd plays them;
## tests/unit/quadra/basquete_mecanicas_1p_test.gd checks them.
## Numbers: game/data/mecanicas_basquete.json.

const TUNING_PATH := "res://game/data/mecanicas_basquete.json"
const ATTR := preload("res://game/core/atributos_atleta.gd")
static var _data: Dictionary = {}

static func tuning() -> Dictionary:
	if _data.is_empty():
		var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(TUNING_PATH))
		_data = parsed if parsed is Dictionary else {}
	return _data

static func _num(section: String, key: String, fallback: float) -> float:
	return float(tuning().get(section, {}).get(key, fallback))

static func _vec(section: String, key: String, fallback: Vector3) -> Vector3:
	var raw: Variant = tuning().get(section, {}).get(key, [])
	if raw is Array and (raw as Array).size() == 3:
		return Vector3(float(raw[0]), float(raw[1]), float(raw[2]))
	return fallback

# ---------------------------------------------------------- dribble view ---
## Where the dribbled ball is drawn in the player's own view (camera space)
## at [param bounce] (1 at the hand, 0 on the floor) on [param side] (-1..1,
## the hand; in between while crossing over): low on the hand's side of the
## screen at the top of the bounce, out below the screen on the floor.
static func view_dribble(bounce: float, side: float) -> Vector3:
	var top := _vec("drible_tela", "topo", Vector3(0.26, -0.33, -0.66))
	var floor := _vec("drible_tela", "chao", Vector3(0.31, -0.98, -0.70))
	var at := floor.lerp(top, clampf(bounce, 0.0, 1.0))
	at.x *= side
	return at

## Where the free hand guards on the other side while dribbling (camera space).
static func view_guard(side: float) -> Vector3:
	var guard := _vec("drible_tela", "protecao", Vector3(0.42, -0.50, -0.70))
	guard.x *= side
	return guard

## How fast the view eases into and out of the drawn dribble (1/s).
static func view_ease() -> float:
	return _num("drible_tela", "suavizar", 12.0)

## Keeps a hand's palm, wrist and fingertips strictly outside a ball of radius
## [param ball_radius] centered at [param ball] (plus [param clearance]), so the
## hand rides the outside of the ball during a dribble without ever penetrating.
static func keep_hand_outside_ball(palm: Vector3, grip_axis: Vector3, palm_normal: Vector3,
		ball: Vector3, ball_radius: float, clearance := 0.034, wrist_offset := 0.070, finger_reach := 0.094) -> Vector3:
	var safe_r := ball_radius + maxf(clearance, 0.0)
	var normal := -palm_normal.normalized() if palm_normal.length_squared() > 0.0001 else (palm - ball).normalized()
	if normal.length_squared() < 0.0001:
		normal = Vector3.UP
	var axis := grip_axis.normalized() if grip_axis.length_squared() > 0.0001 else Vector3.FORWARD
	var inward := palm_normal.normalized() if palm_normal.length_squared() > 0.0001 else -normal
	var out := palm
	var samples: Array[Vector3] = [
		Vector3.ZERO,
		-axis * wrist_offset,
		axis * (finger_reach * 0.55) + inward * 0.008,
		axis * finger_reach + inward * 0.016,
	]
	for offset in samples:
		var rel := (out + offset) - ball
		var dist := rel.length()
		if dist < safe_r:
			var push_dir := rel / dist if dist > 0.001 else normal
			var dir := (push_dir + normal).normalized()
			if dir.length_squared() < 0.001:
				dir = normal
			var b_dot := rel.dot(dir)
			var c_val := rel.length_squared() - safe_r * safe_r
			var disc := maxf(b_dot * b_dot - c_val, 0.0)
			var k := -b_dot + sqrt(disc)
			if k > 0.0:
				out += dir * k
	return out

## Where the ball is held in the view while charging a shot, by [param lift]
## (0 chest, 1 set point over the forehead), on the shooting [param side]:
## both hands on it, near the middle of the screen.
static func view_shot(lift: float, side: float) -> Vector3:
	var t := clampf(lift, 0.0, 1.0)
	var xs: Array = tuning().get("arremesso_tela", {}).get("x", [0.15, 0.19])
	var ys: Array = tuning().get("arremesso_tela", {}).get("y", [-0.46, -0.31])
	var zs: Array = tuning().get("arremesso_tela", {}).get("z", [-0.70, -0.68])
	return Vector3(side * lerpf(float(xs[0]), float(xs[1]), t), lerpf(float(ys[0]), float(ys[1]), t), lerpf(float(zs[0]), float(zs[1]), t))

# ----------------------------------------------------------- charged jump ---
## Seconds of holding the jump for the full jump.
static func jump_full_charge() -> float:
	return _num("pulo", "carga_cheia_s", 0.45)

## Takeoff speed multiplier after holding the jump [param seconds]: a tap
## jumps a little lower than before, a full charge higher.
static func jump_factor(seconds: float) -> float:
	var t := smoothstep(0.0, jump_full_charge(), maxf(seconds, 0.0))
	return lerpf(_num("pulo", "fator_toque", 0.95), _num("pulo", "fator_cheio", 1.10), t)

# ------------------------------------------------------------- shot window ---
## Signed miss (m) of a ball leaving [param from] at [param velocity] under
## [param gravity] against [param rim]: where it comes down through the rim's
## height, measured along the line toward the rim (+ long, - short). A ball
## that never rises to the rim falls short by the whole distance.
static func landing_error(from: Vector3, velocity: Vector3, rim: Vector3, gravity: float) -> float:
	var toward := Vector2(rim.x - from.x, rim.z - from.z)
	var distance := toward.length()
	var line := toward / distance if distance > 0.001 else Vector2(0, -1)
	# y(t) = from.y + vy t - g t² / 2 = rim.y, the later (descending) root.
	var a := 0.5 * gravity
	var b := -velocity.y
	var c := rim.y - from.y
	var disc := b * b - 4.0 * a * c
	if disc < 0.0:
		return -distance
	var t := (-b + sqrt(disc)) / (2.0 * a)
	if t <= 0.0:
		return -distance
	var travel := Vector2(velocity.x, velocity.z) * t
	return travel.dot(line) - distance

## Angle (degrees below level) at which a ball leaving [param from] at
## [param velocity] comes down through the rim's height; 0 when it never
## comes down there. A flat ball (low angle) clanks off the front rim even
## when its center would cross the middle: the ball is wider than the gap.
static func entry_angle(from: Vector3, velocity: Vector3, rim: Vector3, gravity: float) -> float:
	var a := 0.5 * gravity
	var b := -velocity.y
	var c := rim.y - from.y
	var disc := b * b - 4.0 * a * c
	if disc < 0.0:
		return 0.0
	var t := (-b + sqrt(disc)) / (2.0 * a)
	if t <= 0.0:
		return 0.0
	var falling := gravity * t - velocity.y
	return rad_to_deg(atan2(falling, Vector2(velocity.x, velocity.z).length()))

## Steepest-enough descent for a shot to drop through the rim (degrees).
static func min_entry_angle() -> float:
	return _num("faixa_arremesso", "angulo_entrada_min", 38.0)

## The span of shot power (0..1) that lands within [param slack] meters of
## the rim coming down steeply enough (min_entry_angle), for [param launch]
## (power -> launch velocity, as the game throws it) from [param from]:
## {lo, hi, best}, or {} when no power gets there.
static func shot_window(launch: Callable, from: Vector3, rim: Vector3, gravity: float, slack: float) -> Dictionary:
	var steps := int(_num("faixa_arremesso", "passos", 100.0))
	var lo := -1.0
	var hi := -1.0
	var best := -1.0
	var best_miss := INF
	var steep := min_entry_angle()
	for k in steps + 1:
		var power := float(k) / float(steps)
		var velocity: Vector3 = launch.call(power)
		if entry_angle(from, velocity, rim, gravity) < steep:
			continue
		var miss := absf(landing_error(from, velocity, rim, gravity))
		if miss < best_miss:
			best_miss = miss
			best = power
		if miss <= slack:
			lo = power if lo < 0.0 else lo
			hi = power
	if lo < 0.0:
		return {}
	return {"lo": lo, "hi": hi, "best": best}

## Meters a shot may land off the rim and still count in the window, wider
## with the shooter's técnica multiplier.
static func shot_slack(tecnica: float) -> float:
	return _num("faixa_arremesso", "folga_m", 0.2) * ATTR.precision_window(tecnica)

## Launch speed (m/s) of a jump shot at [param force] 0..1 for an athlete with
## força multiplier [param forca_mult]: stronger athletes launch faster and
## reach the rim from much farther out (range scales with speed²).
static func shot_launch_speed(force: float, forca_mult := 1.0) -> float:
	var f := clampf(force, 0.0, 1.0)
	var scale := ATTR.power_scale(forca_mult, 1.35)
	var lo := 6.2 * lerpf(1.0, scale, 0.25)
	var hi := 14.5 * scale
	return lerpf(lo, hi, f)

## Maximum execution dispersion ({angle: radians, speed: relative fraction})
## applied on a human shot release from [param distance] m: high técnica keeps
## the shot laser-true, while low técnica introduces real aim and power scatter.
static func shot_dispersion(tecnica_mult: float, distance: float) -> Dictionary:
	var spread := ATTR.spread_scale(tecnica_mult)
	var deficit := ATTR.skill_deficit(tecnica_mult)
	var dist_factor := clampf(distance / 6.0, 0.30, 1.85)
	return {
		"angle": (0.0035 * spread + deficit * 0.044) * dist_factor,
		"speed": (0.004 * spread + deficit * 0.055) * dist_factor,
	}

## The green band of the arc meter: the power that reaches the rim as aimed
## (shot_window's best) give or take half a band, wider with técnica.
## {best, lo, hi}, or {} when the aim reaches no rim at any power. A shot let
## go inside the band flies with the best power (snap_power): the timing
## counts, as long as the aim is good.
static func shot_zone(launch: Callable, from: Vector3, rim: Vector3, gravity: float, tecnica: float) -> Dictionary:
	var window := shot_window(launch, from, rim, gravity, shot_slack(tecnica))
	if window.is_empty():
		return {}
	var half := _num("faixa_arremesso", "meia_faixa", 0.06) * ATTR.precision_window(tecnica)
	var best := float(window.best)
	return {"best": best, "lo": maxf(0.0, best - half), "hi": minf(1.0, best + half)}

## [param power] as it flies: the zone's best when let go inside the zone.
static func snap_power(power: float, zone: Dictionary) -> float:
	if zone.is_empty() or power < float(zone.lo) or power > float(zone.hi):
		return power
	return float(zone.best)

# ------------------------------------------------------------------ poke ---
## Whether a poke from [param eye] looking along [param aim] is aimed at the
## ball at [param ball]: inside the poke's cone, or (up close, where a
## dribble sweeps across much of the view) the aim passing within the hand's
## reach of the ball.
static func poke_aimed(eye: Vector3, aim: Vector3, ball: Vector3) -> bool:
	var to_ball := ball - eye
	if to_ball.length() < 0.05 or aim.length() < 0.05:
		return true
	var look := aim.normalized()
	if rad_to_deg(look.angle_to(to_ball.normalized())) <= _num("roubo", "cone_graus", 15.0):
		return true
	var along := to_ball.dot(look)
	return along > 0.0 and (to_ball - look * along).length() <= _num("roubo", "raio_m", 0.35)

## How far above the aim a person's shot leaves (added to the aim before
## normalizing) at [param power] 0..1: the arc the game gives a shot aimed
## near the rim (mecanicas_basquete.json faixa_arremesso.elevacao).
static func shot_lift(power: float) -> float:
	var span: Array = tuning().get("faixa_arremesso", {}).get("elevacao", [1.25, 1.4])
	return lerpf(float(span[0]), float(span[1]), clampf(power, 0.0, 1.0))

# ------------------------------------------------------------------ ball ---
## The ball's weight (mecanicas_basquete.json "bola"): gravity in flight (m/s²).
static func ball_gravity() -> float:
	return _num("bola", "gravidade", 11.0)

## Share of the speed into a hoop part that a bounce off it keeps
## (mecanicas_basquete.json "bola" quique_<part>): [param part] is "aro" (the
## steel rim), "tabela" (the glass board) or "suporte" (post and arm).
static func hoop_bounce(part: String) -> float:
	var fallback: float = {"aro": 0.5, "tabela": 0.62, "suporte": 0.3}.get(part, 0.3)
	return _num("bola", "quique_" + part, fallback)

## Angular velocity (rad/s, world axis) of a ball moving at [param velocity]:
## [param kind] "shot" or "pass" spins it backward (the backspin of a shot
## off the fingertips), "roll" rolls it along the floor (radius
## [param radius]); anything else does not spin.
static func spin(velocity: Vector3, kind: String, radius: float) -> Vector3:
	var flat := Vector3(velocity.x, 0.0, velocity.z)
	if flat.length() < 0.05:
		return Vector3.ZERO
	match kind:
		"shot", "pass":
			var turns := _num("giro", "arremesso_voltas_s" if kind == "shot" else "passe_voltas_s", 2.0)
			return flat.cross(Vector3.UP).normalized() * turns * TAU
		"roll":
			return Vector3.UP.cross(flat) / maxf(radius, 0.01)
	return Vector3.ZERO

# ------------------------------------------------------------------ pass ---
## Pace (m/s) of a pass held [param seconds]: quick and flat, harder the
## longer it is held, and scaled by the passer's força multiplier.
static func pass_speed(seconds: float, forca_mult := 1.0) -> float:
	var span: Array = tuning().get("passe", {}).get("velocidade", [11.0, 16.0])
	return lerpf(float(span[0]), float(span[1]), clampf(seconds / _num("passe", "carga_cheia_s", 0.72), 0.0, 1.0)) * clampf(forca_mult, 0.7, 1.5)

# ----------------------------------------------------------------- trail ---
## How long a ball's trail lasts (s), and the least speed that leaves one.
static func trail_time() -> float:
	return _num("rastro", "duracao_s", 0.22)

static func trail_min_speed() -> float:
	return _num("rastro", "velocidade_min", 4.0)

# --------------------------------------------------------------- defense ---
## Where each hand of the defensive stance is drawn in the player's own view
## (camera space) on [param side]: both arms forward and wide, the open hands
## in the low corners of the screen.
static func view_defense(side: float) -> Vector3:
	var hand := _vec("defesa_tela", "mao", Vector3(0.42, -0.30, -0.66))
	hand.x *= side
	return hand

## How fast the view eases into and out of the stance (1/s).
static func defense_ease() -> float:
	return _num("defesa_tela", "suavizar", 10.0)
