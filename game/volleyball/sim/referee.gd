extends RefCounted
## Volleyball rules (design/gdd/volei-mecanicas.md §1, §3, §6): in/out calls,
## touch counting, faults, rally-point scoring, sets and rotation.
## Pure logic: the match reports touches, crossings and landings, and reads
## back the decisions. Teams are 0 (home, z > 0) and 1 (away, z < 0).

const TUNING := preload("res://game/volleyball/sim/tuning.gd")
const KIND := preload("res://game/volleyball/sim/flight.gd").Kind

signal point_scored(winner: int, reason: String)
signal set_won(winner: int)
signal match_won(winner: int)

var team_size := 3
var points_to_win := 7
var sets_to_win := 2
var score := [0, 0]
var sets := [0, 0]
## Team that serves the current rally.
var serving_team := 0
## Rotation order per team: list of athlete ids; the server is the last.
var rotation: Array = [[], []]
var first_serve := true
## Touches of the team that has the ball on its side.
var touches := 0
var touch_team := -1
var last_toucher := -1
var last_team := -1
var last_kind := -1
## Serve state: true until the serve crosses the net.
var serve_in_air := false
var served := false
var receiving_first_touch := false
var finished := false
var rally_over := false
## Team-mates locked out until this time (seconds of rally clock).
var team_lock_until := 0.0
var clock := 0.0

var _quadra: Dictionary
var _regras: Dictionary
var _rede: Dictionary

func _init() -> void:
	_quadra = TUNING.get_section("quadra")
	_regras = TUNING.get_section("regras")
	_rede = TUNING.get_section("rede")
	points_to_win = int(_regras.pontos)
	sets_to_win = int(_regras.sets_vencer)

static func side_of(team: int) -> float:
	return 1.0 if team == 0 else -1.0

static func team_of_side(z: float) -> int:
	return 0 if z > 0.0 else 1

## Ball call: IN when any part of the ball touches the court or the lines.
func is_in(at: Vector3, ball_radius: float) -> bool:
	var tape := float(_quadra.faixa)
	return absf(at.x) <= float(_quadra.meia_largura) + tape + ball_radius \
		and absf(at.z) <= float(_quadra.meia_profundidade) + tape + ball_radius

## Ball so far away the rally ends immediately.
func is_lost(at: Vector3) -> bool:
	return absf(at.x) > float(_quadra.meia_largura) + float(_quadra.fora_lado) \
		or absf(at.z) > float(_quadra.meia_profundidade) + float(_quadra.fora_fundo) \
		or at.y < float(_quadra.fora_baixo)

## Server of [param team]: the last slot of its rotation.
func server_of(team: int) -> int:
	var ring: Array = rotation[team]
	return int(ring[ring.size() - 1]) if not ring.is_empty() else -1

## Starts a new rally: rotates the serving side when it just won the serve.
func new_rally(rotate_serving_team: bool) -> void:
	if rotate_serving_team and not first_serve:
		var ring: Array = rotation[serving_team]
		if ring.size() > 1:
			ring.push_front(ring.pop_back())
	first_serve = false
	touches = 0
	touch_team = -1
	last_toucher = -1
	last_team = -1
	last_kind = -1
	serve_in_air = false
	served = false
	receiving_first_touch = false
	rally_over = false
	team_lock_until = 0.0
	clock = 0.0

## The server struck the ball: the serve is in the air.
func on_serve(server_id: int) -> void:
	served = true
	serve_in_air = true
	last_toucher = server_id
	last_team = serving_team
	touch_team = serving_team
	touches = 0

## Ball crossed the net onto [param new_team]'s side.
func on_cross(new_team: int) -> void:
	if serve_in_air:
		serve_in_air = false
		receiving_first_touch = true
	touches = 0
	touch_team = new_team

## Checks a touch before it happens. Returns "" when legal, else the fault.
func check_touch(athlete_id: int, team: int, kind: int, airborne_above_net: bool, solo: bool) -> String:
	if rally_over:
		return "rally"
	if serve_in_air and team == serving_team and athlete_id != last_toucher:
		return "saque (companheiro)"
	if receiving_first_touch and team != serving_team and touches == 0:
		if kind == KIND.SPIKE or kind == KIND.DUMP or (kind == KIND.BLOCK and airborne_above_net):
			return "ataque no saque"
	if kind == KIND.BLOCK:
		return ""
	if team == touch_team and athlete_id == last_toucher and last_kind != KIND.BLOCK and not solo:
		return "dois toques"
	if team == touch_team and touches >= 3:
		return "quatro toques"
	return ""

## Whether a teammate is still locked out after a touch.
func team_locked(athlete_id: int, team: int) -> bool:
	return team == last_team and athlete_id != last_toucher and clock < team_lock_until

## Records a legal touch. Blocks reset the count.
func on_touch(athlete_id: int, team: int, kind: int) -> void:
	if serve_in_air and team != serving_team:
		serve_in_air = false
	if team != touch_team:
		touch_team = team
		touches = 0
	if kind == KIND.BLOCK:
		touches = 0
	else:
		touches += 1
		receiving_first_touch = false
	last_toucher = athlete_id
	last_team = team
	last_kind = kind
	team_lock_until = clock + float(TUNING.get_section("toque").trava_time)

## Ball landed at [param at]. IN loses the side it fell on; OUT loses the
## last toucher's team.
func on_land(at: Vector3, ball_radius: float) -> void:
	if is_in(at, ball_radius):
		award(1 - team_of_side(at.z), "bola dentro")
	else:
		var loser := last_team if last_team >= 0 else serving_team
		award(1 - loser, "bola fora")

## A fault by [param team] gives the point to the other team.
func fault(team: int, reason: String) -> void:
	award(1 - team, reason)

## Gives the rally to [param winner] and handles sets and the match.
func award(winner: int, reason: String) -> void:
	if rally_over or finished:
		return
	rally_over = true
	score[winner] += 1
	var rotate := winner != serving_team
	serving_team = winner
	_rotate_pending = rotate
	point_scored.emit(winner, reason)
	if score[winner] >= points_to_win and score[winner] - score[1 - winner] >= int(_regras.vantagem):
		sets[winner] += 1
		set_won.emit(winner)
		if sets[winner] >= sets_to_win:
			finished = true
			match_won.emit(winner)
		else:
			score = [0, 0]
			# The loser of the set serves first in the next one.
			serving_team = 1 - winner
			_rotate_pending = false
			first_serve = true

## True when the next rally must rotate the serving team (it won the serve).
var _rotate_pending := false
func take_rotation() -> bool:
	var rotate := _rotate_pending
	_rotate_pending = false
	return rotate

## Front of the server's foot ahead of the body centre toward the court (m).
const SERVE_FOOT_MARGIN := 0.12

## Minimum |z| of the server's centre so the foot stays behind the endline.
func serve_line() -> float:
	return float(_quadra.meia_profundidade) + float(_quadra.faixa) + SERVE_FOOT_MARGIN

## Foot fault: any touch of the server's foot on the endline or inside the court.
func foot_fault(last_ground_z: float) -> bool:
	return absf(last_ground_z) <= serve_line()

## Centre-line fault for a grounded, upright player.
func line_fault(team: int, at: Vector3) -> bool:
	return absf(at.x) < float(_quadra.meia_largura) and side_of(team) * at.z < -float(_quadra.invasao)
