extends RefCounted
## Futebol plays as pure functions (no nodes): who Q switches to, the shot's
## spin after the kick, a person's turning run, lofted passes, the keeper's
## safe distribution, what team play and solo runs are worth, first-time
## strikes in the air and the pitches. game/soccer/soccer.gd plays them;
## tests/unit/futebol/futebol_jogadas_test.gd checks them. Numbers:
## game/data/futebol.json (troca, chute_efeito, passe, reposicao, coletivo,
## movimento, drible, aereo, mapas).

const TUNING := preload("res://game/soccer/ajustes_futebol.gd")

static func section(name: String) -> Dictionary:
	var value: Variant = TUNING.all().get(name, {})
	return value if value is Dictionary else {}

static func _flat(v: Vector3) -> Vector3:
	return Vector3(v.x, 0.0, v.z)

# ------------------------------------------------------------------ switch ---
## Which candidate Q switches to. [param mates]: [{index, position}] of the
## free outfield teammates other than the current one; [param ball];
## [param own_goal_x] (x of the goal the team defends). The one goal-side of
## the ball (between it and the own goal), nearest to it, wins; one already
## beaten (behind the ball) counts troca.atras m farther. -1 when empty.
static func switch_pick(mates: Array, ball: Vector3, own_goal_x: float) -> int:
	var behind_cost := float(section("troca").get("atras", 6.0))
	var toward_own := signf(own_goal_x - ball.x)
	var best := -1
	var best_score := INF
	for m in mates:
		var p: Vector3 = m.position
		var score := _flat(p).distance_to(_flat(ball))
		# Goal-side: nearer the own goal line than the ball is.
		if (p.x - ball.x) * toward_own < -0.3:
			score += behind_cost
		if score < best_score:
			best_score = score
			best = int(m.index)
	return best

# -------------------------------------------------------------- shot spin ---
## The spin (sideways m/s² as a world vector on x/z, and y = extra fall:
## > 0 dips, < 0 floats) a shot flying along [param flight] heads toward
## while the shooter holds [param move] (screen keys as x/z), at most
## chute_efeito.lado / topspin / backspin.
static func spin_target(move: Vector3, flight: Vector3) -> Vector3:
	var e := section("chute_efeito")
	var dir := _flat(flight).normalized()
	if dir == Vector3.ZERO or move.length() < 0.1:
		return Vector3.ZERO
	var across := dir.cross(Vector3.UP)
	var keys := _flat(move).limit_length(1.0)
	var side := keys.dot(across)
	var ahead := keys.dot(dir)
	var fall := ahead * (float(e.get("topspin", 7.0)) if ahead > 0.0 else float(e.get("backspin", 5.0)))
	var lateral := across * side * float(e.get("lado", 12.0))
	return Vector3(lateral.x, fall, lateral.z)

# --------------------------------------------------------------- movement ---
## A person's run direction after [param dt]: [param current] (the way the
## athlete is running, flat) turns toward [param wanted] (the keys) at
## movimento.giro (faster standing, slower sprinting at [param speed01]
## 0..1); a reversal past movimento.reverso brakes straight to it.
static func steer(current: Vector3, wanted: Vector3, speed01: float, dt: float) -> Vector3:
	if wanted.length() < 0.05:
		return Vector3.ZERO
	if current.length() < 0.05:
		return wanted
	var m := section("movimento")
	var rates: Array = m.get("giro", [13.0, 6.5])
	var rate := lerpf(float(rates[0]), float(rates[1]), clampf(speed01, 0.0, 1.0))
	var from := _flat(current).normalized()
	var to := _flat(wanted).normalized()
	var angle := from.signed_angle_to(to, Vector3.UP)
	if absf(angle) > float(m.get("reverso", 2.4)):
		return wanted
	var turn := clampf(angle, -rate * dt, rate * dt)
	return from.rotated(Vector3.UP, turn) * wanted.length()

## Odds factor of a slide tackle on a carrier at [param victim] facing
## [param facing] by a tackler at [param tackler]: carrinho.tras_chance when the
## tackler comes from behind (he sits within tras_cos of the carrier's back),
## else 1.
static func tackle_factor(victim: Vector3, facing: Vector3, tackler: Vector3) -> float:
	var c := section("carrinho")
	var back := _flat(victim) - _flat(tackler)
	if back.length() < 0.01 or _flat(facing).length() < 0.01:
		return 1.0
	var behind := back.normalized().dot(_flat(facing).normalized()) > float(c.get("tras_cos", 0.3))
	return float(c.get("tras_chance", 0.35)) if behind else 1.0

## Pace factor of a strike in the air charged to [param charge] (0..1) while
## the ball came: aereo.carga [empty, full].
static func air_power(charge: float) -> float:
	var span: Array = section("aereo").get("carga", [0.8, 1.15])
	return lerpf(float(span[0]), float(span[1]), clampf(charge, 0.0, 1.0))

# ----------------------------------------------------------------- passes ---
## How full the pass bar is after holding pass [param held] s: 1 at
## passe.alto_segurar_s, when the pass goes lofted.
static func pass_loft(held: float) -> float:
	var need := maxf(0.01, float(section("passe").get("alto_segurar_s", 0.22)))
	return clampf(held / need, 0.0, 1.0)

## Velocity of a lofted ball from [param from] landing at [param to] (flat)
## after topping [param apex] m, under [param gravity].
static func lofted_velocity(from: Vector3, to: Vector3, apex: float, gravity: float) -> Vector3:
	var top := maxf(apex, from.y + 0.3)
	var up := sqrt(2.0 * gravity * (top - from.y))
	var t_up := up / gravity
	var t_down := sqrt(2.0 * top / gravity)
	var flat := _flat(to) - _flat(from)
	return flat / (t_up + t_down) + Vector3.UP * up

## Flight time of [method lofted_velocity]'s ball.
static func lofted_time(from: Vector3, apex: float, gravity: float) -> float:
	var top := maxf(apex, from.y + 0.3)
	return sqrt(2.0 * gravity * (top - from.y)) / gravity + sqrt(2.0 * top / gravity)

## Closest a rival in [param rivals] (Vector3s) is to the path of a ground
## pass from [param from] to [param to] (m). The first [param skip] m of the
## path do not count (the marker at the passer's feet does not close it).
static func lane_gap(from: Vector3, to: Vector3, rivals: Array, skip := 1.5) -> float:
	var gap := INF
	var start := _flat(from)
	var path := _flat(to) - start
	if path.length() <= skip:
		return gap
	start += path.normalized() * skip
	for r in rivals:
		var closest := Geometry3D.get_closest_point_to_segment(_flat(r), start, _flat(to))
		gap = minf(gap, closest.distance_to(_flat(r)))
	return gap

## Nearest of [param rivals] to [param at] (m).
static func marked_by(at: Vector3, rivals: Array) -> float:
	var gap := INF
	for r in rivals:
		gap = minf(gap, _flat(r).distance_to(_flat(at)))
	return gap

## The keeper's distribution choice: [param options] [{index, target}] (where
## each mate gets the ball), [param rivals] Vector3s, [param forward] the x
## sign his team attacks (0: any way). Returns {index, lofted, safe, clear}.
## Only mates at least reposicao.frente_min m ahead of the ball and
## reposicao.perto_min m away count: never a ball back across the own goal,
## never a short one to a mate a rival is pressing. The mate with the widest
## free lane (reposicao.linha_livre) goes on the ground; a mate open behind
## a closed lane gets it lofted, as does a long one (reposicao.longe). Open
## means no rival within reposicao.marcado m plus marcado_por_m m per metre
## of the pass (rivals close in while it flies). safe is false when nobody
## qualifies (wait). [param timed_out]: nobody got free in time, so the
## least bad forward mate gets it (lofted over a closed lane); with no mate
## ahead at all, clear is true: a long ball up the field
## ([method clearance_target]).
static func keeper_choice(from: Vector3, options: Array, rivals: Array, timed_out := false, forward := 0.0) -> Dictionary:
	var r := section("reposicao")
	var free := float(r.get("linha_livre", 2.0))
	var open := float(r.get("marcado", 2.2))
	var per_m := float(r.get("marcado_por_m", 0.0))
	var far := float(r.get("longe", 15.0))
	var ahead_min := float(r.get("frente_min", 2.5))
	var near_min := float(r.get("perto_min", 4.0))
	var best := {"index": -1, "lofted": false, "safe": false, "clear": false}
	var best_value := -INF
	for o in options:
		var target: Vector3 = o.target
		var distance := _flat(target).distance_to(_flat(from))
		if forward != 0.0 and ((target.x - from.x) * signf(forward) < ahead_min or distance < near_min):
			continue
		var lane := lane_gap(from, target, rivals)
		var room := marked_by(target, rivals)
		var need := open + distance * per_m
		# A long ball goes in the air (a long one on the ground gets cut out).
		var lofted := (lane < free or distance > far) and room >= need
		var safe := (lane >= free and room >= need * 0.8 and distance <= far) or lofted
		if timed_out:
			lofted = lane < free or distance > far
			safe = true
		var value := minf(lane, 6.0) + minf(room, 8.0) * 1.4 + (4.0 if safe else 0.0) - (0.8 if lofted else 0.0) \
			- maxf(0.0, distance - 12.0) * 0.3
		if value > best_value:
			best_value = value
			best = {"index": int(o.index), "lofted": lofted, "safe": safe, "clear": false}
	if timed_out and int(best.index) < 0 and not options.is_empty():
		best = {"index": -1, "lofted": true, "safe": true, "clear": true}
	return best

## Where the keeper's long clearance comes down: reposicao.chutao m up the
## field from [param from] (x sign [param forward]), on the flank or middle
## (z at ±reposicao.chutao_lado m or 0) farthest from [param rivals].
static func clearance_target(from: Vector3, rivals: Array, forward: float, half_length: float) -> Vector3:
	var r := section("reposicao")
	var x := clampf(from.x + signf(forward) * float(r.get("chutao", 15.0)), -half_length + 2.0, half_length - 2.0)
	var side := float(r.get("chutao_lado", 6.5))
	var best := Vector3(x, 0, 0)
	var best_room := -INF
	for z in [-side, 0.0, side]:
		var spot := Vector3(x, 0, z)
		var room := marked_by(spot, rivals)
		if room > best_room:
			best_room = room
			best = spot
	return best

# -------------------------------------------------------------- team play ---
## Shot spread multiplier after [param passes] completed passes in a row
## (team play) by a carrier who has run [param solo] s alone with the ball.
static func shot_spread(passes: int, solo: float) -> float:
	var c := section("coletivo")
	var chain := mini(passes, int(c.get("max_passes", 4)))
	var tidy := maxf(0.35, 1.0 - float(c.get("bonus_por_passe", 0.14)) * chain)
	return tidy * (1.0 + solo_extra(solo) * 2.0)

## Keeper's reach multiplier against a shot after [param passes] passes in a
## row (a moved ball leaves him out of position) or a solo run.
static func keeper_reach(passes: int, solo: float) -> float:
	var c := section("coletivo")
	var chain := mini(passes, int(c.get("max_passes", 4)))
	var reach := maxf(float(c.get("goleiro_min", 0.75)), 1.0 - float(c.get("goleiro_por_passe", 0.06)) * chain) * (1.0 + solo_extra(solo) * 0.5)
	# Struck first time off a pass: the keeper is still moving across.
	if chain >= 1 and solo < float(c.get("primeira_s", 0.6)):
		reach *= float(c.get("primeira_goleiro", 0.85))
	return reach

## Shot pace multiplier after [param passes] passes in a row.
static func shot_pace(passes: int) -> float:
	var c := section("coletivo")
	return 1.0 + float(c.get("forca_por_passe", 0.05)) * mini(passes, int(c.get("max_passes", 4)))

## Extra tackle odds (0..solo_max) against a carrier alone for [param solo] s.
static func solo_extra(solo: float) -> float:
	var c := section("coletivo")
	var over := maxf(0.0, solo - float(c.get("solo_s", 2.5)))
	return minf(over * float(c.get("solo_por_s", 0.1)), float(c.get("solo_max", 0.3)))

## Pace multiplier of a carrier alone for [param solo] s.
static func solo_pace(solo: float) -> float:
	var c := section("coletivo")
	var low := float(c.get("solo_ritmo_min", 0.84))
	var worst := float(c.get("solo_max", 0.3))
	return lerpf(1.0, low, solo_extra(solo) / maxf(worst, 0.001))

# ------------------------------------------------------------------ in air ---
## Whether a ball at [param ball] can be struck first time by an athlete at
## [param body]: high enough to be in the air, low enough to reach, close.
static func air_strike(body: Vector3, ball: Vector3) -> bool:
	var a := section("aereo")
	var heights: Array = a.get("altura", [0.75, 2.5])
	if ball.y < float(heights[0]) or ball.y > float(heights[1]):
		return false
	return _flat(body).distance_to(_flat(ball)) <= float(a.get("alcance", 1.35))

## "cabeceio" for a ball at head height, else "voleio".
static func air_kind(ball_height: float) -> String:
	return "cabeceio" if ball_height >= float(section("aereo").get("cabeca_altura", 1.55)) else "voleio"

# ------------------------------------------------------------------ pitches ---
## Every pitch (futebol.json mapas).
static func maps() -> Array:
	var value: Variant = TUNING.all().get("mapas", [])
	return value if value is Array and not (value as Array).is_empty() else [{"nome": "Arena Recanto"}]

static func map_names() -> Array:
	return maps().map(func(m): return String(m.get("nome", "Campo")))

## Pitch [param index] (wrapped into range).
static func map(index: int) -> Dictionary:
	var all := maps()
	return all[clampi(index, 0, all.size() - 1)]

# ------------------------------------------------------------ pass target ---
## Who a pass aimed along [param direction] from [param from] goes to:
## [param mates] [{index, position}]. Within passe.cone of the aim, being
## in line weighs passe.peso_direcao against distance; with nobody in the
## cone, the best of all by the same score (a pass always finds a teammate).
## -1 only when [param mates] is empty.
static func pass_pick(from: Vector3, direction: Vector3, mates: Array) -> int:
	var p := section("passe")
	var dir := _flat(direction).normalized()
	var best := -1
	var best_value := -INF
	var any := -1
	var any_value := -INF
	for m in mates:
		var gap := _flat(m.position) - _flat(from)
		if gap.length() < 0.01:
			continue
		var line := gap.normalized().dot(dir) if dir != Vector3.ZERO else 0.0
		var value := line * float(p.get("peso_direcao", 8.0)) - gap.length() / 18.0
		if value > any_value:
			any_value = value
			any = int(m.index)
		if line >= float(p.get("cone", 0.5)) and value > best_value:
			best_value = value
			best = int(m.index)
	return best if best >= 0 else any

# ------------------------------------------------------------- possession ---
## Odds factor of a tackle on a carrier who got the ball [param held] s
## ago: posse.protecao_chance while under posse.protecao_s, else 1.
static func control_shield(held: float) -> float:
	var p := section("posse")
	return float(p.get("protecao_chance", 0.45)) if held < float(p.get("protecao_s", 0.7)) else 1.0

# ----------------------------------------------------------- feint combos ---
## The dribble combo for [param second] ("tackle", "shoot" or "pass")
## pressed within fintas.janela_s after a Shift cut along [param cut]:
## Shift again spins a sainha, or an elastico when [param keys] point back
## against the cut; shoot a chapeu; pass a caneta. "" for anything else.
static func feint_combo(second: String, keys: Vector3, cut: Vector3) -> String:
	match second:
		"tackle":
			if _flat(keys).length() > 0.5 and _flat(cut).length() > 0.1 \
					and _flat(keys).normalized().dot(_flat(cut).normalized()) < -0.3:
				return "elastico"
			return "sainha"
		"shoot":
			return "chapeu"
		"pass":
			return "caneta"
	return ""

## Odds that feint [param move] wrong-foots a marker: fintas.<move>.chance
## plus the técnica gap ([param carrier] - [param marker]) × peso_tecnica,
## between 0.15 and 0.9.
static func feint_odds(move: String, carrier: float, marker: float) -> float:
	var f := section("fintas")
	var m: Dictionary = f.get(move, {})
	return clampf(float(m.get("chance", 0.5)) + (carrier - marker) * float(f.get("peso_tecnica", 0.8)), 0.15, 0.9)

# --------------------------------------------------------------- bicicleta ---
## Whether a strike of a ball [param height] m up is a bicycle kick: within
## aereo.bicicleta_altura and either [param forced] (Shift held) or the
## striker's back to the goal ([param facing] against [param to_goal]
## under aereo.bicicleta_costas).
static func bicycle(height: float, facing: Vector3, to_goal: Vector3, forced: bool) -> bool:
	var air := section("aereo")
	var span: Array = air.get("bicicleta_altura", [1.0, 2.3])
	if height < float(span[0]) or height > float(span[1]):
		return false
	if forced:
		return true
	if _flat(facing).length() < 0.01 or _flat(to_goal).length() < 0.01:
		return false
	return _flat(facing).normalized().dot(_flat(to_goal).normalized()) < float(air.get("bicicleta_costas", -0.2))
