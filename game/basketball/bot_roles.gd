extends RefCounted
## Pure helpers of the basketball bots (game/basketball/bot_tactics.gd), with
## their values in game/data/bots_basquete.json:
##  - who takes a role (go for the ball, mark the carrier, cover a receiver)
##    with a margin for whoever already has it, so two bots at about the same
##    distance do not swap it every frame (and flick back and forth);
##  - how high a loose ball is met (a ball on the floor is scooped low);
##  - whether a bot faces where it throws (no shots or passes over the shoulder);
##  - how good a shot is and whether to take it (the 24 s clock lowers the bar);
##  - how far a bot's shot may miss its aim (distance, motion, pressure).

const TUNING_PATH := "res://game/data/bots_basquete.json"
static var _tuning := {}

## The bots' values (bots_basquete.json), read once.
static func tuning() -> Dictionary:
	if _tuning.is_empty():
		var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(TUNING_PATH))
		_tuning = parsed if parsed is Dictionary else {}
	return _tuning

## Index of the candidate that takes a role: the smallest gap, where
## [param holder] (who has the role now, -1 none) counts [param keep] meters
## closer. [param gaps] maps candidate index -> gap (m). -1 when empty.
static func pick(gaps: Dictionary, holder: int, keep: float) -> int:
	var best := -1
	var best_gap := INF
	for index in gaps:
		var gap: float = float(gaps[index]) - (keep if index == holder else 0.0)
		if gap < best_gap or (is_equal_approx(gap, best_gap) and int(index) < best):
			best_gap = gap
			best = int(index)
	return best

## Whether a defending bot takes the defensive stance (low, arms wide): only
## the one marking the ball handler ([param is_marker]) or one within
## postura_defesa_ate (m) of the ball ([param ball_gap]). Defenders farther
## off the play stay in a relaxed ready stance, arms down.
static func defensive_stance(values: Dictionary, is_marker: bool, ball_gap: float) -> bool:
	return is_marker or ball_gap <= float(values.get("postura_defesa_ate", 3.0))

## Height (m) at which an athlete meets a loose ball at [param ball_height]:
## the chest for a ball in the air, lower (bending) for one near the floor.
static func receive_height(values: Dictionary, ball_height: float) -> float:
	return clampf(ball_height, float(values.get("pegar_altura_min", 0.35)), float(values.get("pegar_altura_max", 0.88)))

## Radius (m) around its aim within which a bot's shot lands, from
## [param distance] to the rim (m), the bot's [param speed] (m/s) and the
## nearest opponent's [param gap] (m).
static func shot_spread(values: Dictionary, distance: float, speed: float, gap: float) -> float:
	var pressure := clampf(1.0 - gap / float(values.get("erro_pressao_ate", 1.5)), 0.0, 1.0)
	var spread := float(values.get("erro_base", 0.22)) + distance * float(values.get("erro_por_metro", 0.02)) \
		+ speed * float(values.get("erro_por_velocidade", 0.05)) + pressure * float(values.get("erro_pressao", 0.15))
	return minf(spread, float(values.get("erro_max", 0.9)))

## How good a shot is (0..1) from [param distance] to the rim (m), the
## nearest opponent's [param gap] (m) and [param clearance] (m, the closest
## opponent to the ball's line to the rim): close and open is best.
static func shot_quality(values: Dictionary, distance: float, gap: float, clearance: float) -> float:
	var near := float(values.get("arremesso_perto", 1.0))
	var far := float(values.get("arremesso_longe", 7.5))
	var reach := clampf(1.0 - (distance - near) / maxf(far - near, 0.01), 0.0, 1.0)
	var open_from := float(values.get("arremesso_livre_de", 0.6))
	var open := clampf((gap - open_from) / maxf(float(values.get("arremesso_livre_ate", 1.8)) - open_from, 0.01), 0.0, 1.0)
	var weight := float(values.get("arremesso_peso_distancia", 0.6))
	var quality := reach * weight + open * (1.0 - weight)
	if clearance < float(values.get("arremesso_linha_contestada", 0.5)):
		quality -= float(values.get("arremesso_contestado_perda", 0.2))
	return clampf(quality, 0.0, 1.0)

## The least shot quality a bot takes with [param clock] seconds left on the
## possession: choosy early, anything decent as time runs out.
static func shot_bar(values: Dictionary, clock: float) -> float:
	var relaxed := float(values.get("arremesso_relogio_folga", 15.0))
	var last := float(values.get("arremesso_relogio_fim", 3.0))
	var urgency := 1.0 - clampf((clock - last) / maxf(relaxed - last, 0.01), 0.0, 1.0)
	return lerpf(float(values.get("arremesso_exigencia", 0.62)), float(values.get("arremesso_exigencia_fim", 0.3)), urgency)

## True when a body facing [param ahead] (flat), its hips turned
## [param hip_turn] radians from that, faces [param to_point] (flat) within
## [param limit] radians, hips included: the chest and head point where the
## ball will go.
static func faces(ahead: Vector2, hip_turn: float, to_point: Vector2, limit: float) -> bool:
	if to_point.length() < 0.05:
		return true
	# The drawn body: the facing turned by the hips (a yaw to the left turns
	# the flat (x, z) forward clockwise).
	var body := ahead.rotated(-hip_turn)
	return absf(body.angle_to(to_point)) <= limit and absf(hip_turn) <= limit
