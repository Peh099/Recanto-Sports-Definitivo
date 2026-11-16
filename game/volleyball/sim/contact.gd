extends RefCounted
## Touch resolution (design/gdd/volei-mecanicas.md §3–§5): which kind of touch
## happens, receive quality, attack and serve power, and block outcomes.
## Static functions over plain values so each rule is unit-testable.

const TUNING := preload("res://game/volleyball/sim/tuning.gd")
const KIND := preload("res://game/volleyball/sim/flight.gd").Kind

## Touch kind chosen automatically (spec §4).
static func auto_kind(ball_on_my_side: bool, airborne: bool, ball_height: float, feet_height: float, set_pressed: bool) -> int:
	var t: Dictionary = TUNING.get_section("toque")
	if not ball_on_my_side:
		return KIND.BLOCK if airborne else -1
	if set_pressed:
		return KIND.SET
	if airborne:
		if ball_height - feet_height < float(t.chute):
			return KIND.BUMP  # kick: weak bump
		return KIND.SPIKE if ball_height >= float(t.ataque_altura) else KIND.DUMP
	return KIND.BUMP

## Receive quality = bump power (spec §4).
static func receive_quality(runner_speed: float, max_speed: float, ball_speed: float, strafing: bool, diving_or_down: bool) -> float:
	var t: Dictionary = TUNING.get_section("toque")
	var heat: Array = t.recepcao_calor
	var quality := 1.0 - float(t.recepcao_corrida) * (runner_speed / maxf(max_speed, 0.01))
	var penalty := float(heat[2]) * clampf(inverse_lerp(float(heat[0]), float(heat[1]), ball_speed), 0.0, 1.0)
	if strafing:
		penalty *= float(t.recepcao_lado)
	quality -= penalty
	if diving_or_down:
		quality = minf(quality, float(t.recepcao_mergulho))
	return clampf(quality, 0.05, 1.0)

## Run-up factor: maps approach speed [lo, hi] to [out_lo, out_hi].
static func approach_factor(speed: float, curve: Array, squared := false) -> float:
	var x := clampf(inverse_lerp(float(curve[0]), float(curve[1]), speed), 0.0, 1.0)
	if squared:
		x *= x
	return lerpf(float(curve[2]), float(curve[3]), x)

## Attack power (spec §4): hold × run-up, perfect at the apex, drive, combo.
## Returns [power, perfect].
static func spike_power(hold: float, approach_speed: float, vertical_speed: float, drive: bool, third_touch: bool) -> Array:
	var t: Dictionary = TUNING.get_section("toque")
	var perfect := absf(vertical_speed) < float(t.perfeito_vy)
	var power := 1.0 if perfect else minf(hold, 0.9) * approach_factor(approach_speed, t.ataque_corrida)
	if drive:
		power += float(t.empurrar)
	if third_touch:
		power *= float(TUNING.get_section("saque").combo)
	return [power, perfect]

## Jump-serve power: hold (cap 0.9) × squared run-up × combo.
static func serve_power(hold: float, approach_speed: float) -> float:
	var s: Dictionary = TUNING.get_section("saque")
	return minf(hold, 0.9) * approach_factor(approach_speed, s.corrida, true) * float(s.combo)

## Spike-lock window after a spike of [param speed].
static func spike_lock(speed: float) -> float:
	var lock: Array = TUNING.get_section("voo").trava_ataque
	return maxf(float(lock[0]), clampf((speed - float(lock[1])) * float(lock[2]), 0.0, float(lock[3])))

## Block-broken decision (spec §5). [param alignment] = dot of the spike
## direction and the blocker's facing toward the attacker (1 = head-on);
## [param live_time] = seconds since the block went live;
## [param attacker_approach] = attacker run-up speed.
static func block_breaks(power: float, alignment: float, live_time: float, attacker_approach: float) -> bool:
	var b: Dictionary = TUNING.get_section("bloqueio")
	if alignment < -0.1:
		return true
	if live_time <= float(b.janela):
		return false
	if power < float(b.quebra_potencia):
		return false
	var run_curve: Array = b.quebra_corrida
	var momentum := clampf(inverse_lerp(float(run_curve[0]), float(run_curve[1]), attacker_approach), 0.0, 1.0)
	var run := lerpf(float(run_curve[2]), 1.0, momentum)
	var late := (live_time - float(b.janela)) / float(b.quebra_atraso)
	var offline := 1.0 - alignment
	return (late + float(b.quebra_desvio) * offline) * run >= float(b.quebra_limite)

## Kind of normal deflection: "stuff", "tool" or "soft" (spec §5).
## [param offset] = ball position relative to the block centre.
static func block_style(offset: Vector3, incoming_kind: int, power: float) -> String:
	var tool: Array = TUNING.get_section("bloqueio").explorado
	if absf(offset.x) > float(tool[0]) or offset.y > float(tool[1]):
		return "tool"
	var soft: Array = TUNING.get_section("bloqueio").morta
	if incoming_kind == KIND.DUMP or (power >= float(soft[0]) and power <= float(soft[1])):
		return "soft"
	return "stuff"
