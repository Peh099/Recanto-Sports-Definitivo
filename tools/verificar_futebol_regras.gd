extends SceneTree
## QA of what must never happen in futebol (game/soccer/soccer.gd). Each
## case is set up in a real match and the physics is stepped frame by frame:
##   1. a slide tackle (by the player or a bot) never takes the ball out of
##      the keeper's hands;
##   2. bots do not press nor tackle a keeper holding the ball: they drop back;
##   3. the keeper never keeps the ball forever: it is out within 3.5 s even
##      with every teammate marked;
##   4. dribbling along the goal line never carries the ball behind it;
##   5. a shot from point-blank in the goal mouth is a goal;
##   6. the keeper never catches the ball with the hands out of the area,
##      nor leaves the area when pushed.
## Prints VERIFICAR_FUTEBOL_REGRAS_OK or _FALHOU (exit 0 / 1).
##
##   godot --headless --path . -s res://tools/verificar_futebol_regras.gd

const DT := 1.0 / 60.0
var _failures: Array[String] = []
var court: Node

func _initialize() -> void:
	_run.call_deferred()

func _check(ok: bool, what: String) -> void:
	print(("OK     " if ok else "FALHOU ") + what)
	if not ok:
		_failures.append(what)

func _wait(seconds: float) -> void:
	await create_timer(seconds).timeout

func _step(seconds: float, think := true) -> void:
	court.presenting = false
	court.state = "play"
	court.state_time = 5.0
	for i in int(seconds / DT):
		court._physics_process(DT)

## A fresh match: 4x4, the player at home, autoplay off (people do nothing).
func _fresh() -> void:
	root.get_node("GameConfig").set_meta("futebol_settings", {"size": 4, "mode": "tempo", "duration": 600})
	change_scene_to_file("res://game/soccer/soccer.tscn")
	await _wait(0.8)
	court = current_scene
	court.set_physics_process(false)
	court.presenting = false
	court.state = "play"
	court.match_seconds = 600.0

func _place(a: Object, at: Vector3, facing: Vector3) -> void:
	a.node.position = at
	a.velocity = Vector3.ZERO
	a.facing = facing.normalized()
	a.stun = 0.0
	a.tackle_t = 0.0
	a.tackle_cool = 0.0
	a.kick_cool = 0.0
	a.pending = {}

## Puts every athlete far from (x, z) except those given.
func _clear_around(keep: Array) -> void:
	var spot := 0
	for a in court.athletes:
		if a in keep:
			continue
		_place(a, Vector3(-2.0 + spot * 0.9, 0, -9.0), Vector3.RIGHT)
		spot += 1

func _run() -> void:
	await _case_tackle_keeper()
	await _case_bots_drop_back()
	await _case_keeper_lets_go()
	await _case_goal_line_dribble()
	await _case_point_blank()
	await _case_keeper_area()
	print("VERIFICAR_FUTEBOL_REGRAS_%s %s" % ["OK" if _failures.is_empty() else "FALHOU", _failures])
	quit(0 if _failures.is_empty() else 1)

func _keeper(team: int) -> Object:
	return court.athletes[team * court.team_size]

## x of the goal line [param team] defends, and the direction toward the pitch.
func _goal_x(team: int) -> float:
	return -court.HALF_LENGTH * court._side(team)

func _out(team: int) -> float:
	return court._side(team)

## A constant of soccer.gd, or [param fallback] where it does not exist.
func _const(name: String, fallback: float) -> float:
	return float(court.get_script().get_script_constant_map().get(name, fallback))

## 1. The player slides into the away keeper holding the ball.
func _case_tackle_keeper() -> void:
	await _fresh()
	var keeper: Object = _keeper(1)       # away keeper
	var me: Object = court.athletes[court.human_index]
	var g := _goal_x(1)
	var o := _out(1)
	_clear_around([keeper, me])
	_place(keeper, Vector3(g + o * 0.8, 0, 0), Vector3(o, 0, 0))
	court._grab(keeper)
	_place(me, Vector3(g + o * 2.1, 0, 0), Vector3(-o, 0, 0))
	me.intent = Vector3(-o, 0, 0)
	court._tackle(me)
	_step(0.6)
	_check(court.owner_index == keeper.index, "carrinho do jogador não tira a bola da mão do goleiro (dono: %d)" % court.owner_index)
	# A bot right next to the keeper, many tries.
	var bot: Object = court.athletes[2] if court.athletes[2] != me else court.athletes[3]
	_place(keeper, Vector3(g + o * 0.8, 0, 0), Vector3(o, 0, 0))
	court._grab(keeper)
	keeper.hold = -100.0   # keeps it the whole test
	var stolen := false
	for i in 40:
		_place(bot, Vector3(g + o * 2.0, 0, 0.2), Vector3(-o, 0, 0))
		bot.stamina = 1.0   # every try is a real tackle, straight at the keeper
		bot.intent = Vector3(-o, 0, 0)
		court._tackle(bot)
		for f in 20:
			keeper.hold = -100.0
			court._physics_process(DT)
			# Checked every frame: the keeper could catch a stolen ball back.
			if court.owner_index != keeper.index:
				stolen = true
		if stolen:
			break
	_check(not stolen, "40 carrinhos de bot colados não tiram a bola do goleiro")

## 2. Bots next to an opposing keeper holding the ball neither tackle nor stay on him.
func _case_bots_drop_back() -> void:
	await _fresh()
	var keeper: Object = _keeper(1)
	var g := _goal_x(1)
	var o := _out(1)
	_place(keeper, Vector3(g + o * 0.8, 0, 0), Vector3(o, 0, 0))
	court._grab(keeper)
	var home: Array = court.athletes.filter(func(a): return a.team == 0 and not a.keeper)
	for i in home.size():
		_place(home[i], Vector3(g + o * 2.2, 0, -1.0 + i * 1.0), Vector3(-o, 0, 0))
	court.autoplay = true
	var tackles := 0
	for f in int(0.9 / DT):
		keeper.hold = 0.0   # still holding
		court._physics_process(DT)
		for a in home:
			if a.tackle_t > 0.0:
				tackles += 1
	var nearest := INF
	for a in home:
		nearest = minf(nearest, Vector2(a.node.position.x, a.node.position.z).distance_to(Vector2(keeper.node.position.x, keeper.node.position.z)))
	_check(tackles == 0, "bots não dão carrinho no goleiro com a bola (%d quadros de carrinho)" % tackles)
	_check(nearest > 2.5, "bots se afastam do goleiro com a bola (mais perto: %.1f m)" % nearest)
	court.autoplay = false

## 3. The keeper holds the ball with every teammate marked: it is out in time.
func _case_keeper_lets_go() -> void:
	await _fresh()
	var keeper: Object = _keeper(0)       # home keeper
	_place(keeper, Vector3(_goal_x(0) + _out(0) * 0.8, 0, 0), Vector3(_out(0), 0, 0))
	court._grab(keeper)
	for mate in court.athletes:
		if mate.team == 0 and not mate.keeper:
			mate.human = false
	court.controllers.clear()
	court.autoplay = true
	var held := 0.0
	while court.owner_index == keeper.index and held < 6.0:
		# Mark every teammate tightly.
		var rivals: Array = court.athletes.filter(func(a): return a.team == 1 and not a.keeper)
		var mates: Array = court.athletes.filter(func(a): return a.team == 0 and not a.keeper)
		for i in mini(rivals.size(), mates.size()):
			rivals[i].node.position = mates[i].node.position + Vector3(0.6, 0, 0)
		court._physics_process(DT)
		held += DT
	_check(held < 3.5, "goleiro solta a bola em menos de 3,5 s mesmo com todos marcados (%.1f s)" % held)
	court.autoplay = false

## 4. Dribbling along the goal line: the ball stays in front of it.
func _case_goal_line_dribble() -> void:
	await _fresh()
	var me: Object = court.athletes[court.human_index]
	_clear_around([me])
	var line: float = court.HALF_LENGTH
	_place(me, Vector3(line - 0.5, 0, -4.0), Vector3(1, 0, 1))
	court._grab(me)
	var worst := -INF
	for f in int(1.5 / DT):
		me.intent = Vector3(1, 0, 0.6).normalized()
		me.facing = Vector3(1, 0, 0.3).normalized()
		court._physics_process(DT)
		worst = maxf(worst, court.ball.position.x)
	_check(worst <= line - court.BALL_R + 0.01, "driblando na linha de fundo a bola não passa da linha (x máx %.2f, linha %.2f)" % [worst, line])

## 5. A shot from right in front of the goal mouth goes in.
func _case_point_blank() -> void:
	await _fresh()
	var me: Object = court.athletes[court.human_index]
	var keeper: Object = _keeper(1)
	_clear_around([me])
	_place(keeper, Vector3(-9.0, 0, -9.0), Vector3.RIGHT)   # keeper away: an open goal
	var goal_x: float = court.HALF_LENGTH * court._side(me.team)
	_place(me, Vector3(goal_x - court._side(me.team) * 0.7, 0, 0.3), Vector3(court._side(me.team), 0, 0))
	court._grab(me)
	court._physics_process(DT)
	court._shoot(me, 0.6, 0.0)
	var before: int = court.score[me.team]
	for f in int(2.0 / DT):
		court._physics_process(DT)
		if court.score[me.team] > before:
			break
	_check(court.score[me.team] > before, "chute à queima-roupa na boca do gol vale gol (bola em x %.2f)" % court.ball.position.x)

## 6. The keeper and the area.
func _case_keeper_area() -> void:
	await _fresh()
	var keeper: Object = _keeper(1)       # away keeper
	var g := _goal_x(1)
	var o := _out(1)
	var edge: float = g + o * _const("AREA_DEPTH", 4.0)
	_clear_around([keeper])
	# A slow loose ball just out of the area, the keeper at the edge: no hands.
	_place(keeper, Vector3(edge - o * 0.1, 0, 0), Vector3(o, 0, 0))
	court.owner_index = -1
	court.ball.position = Vector3(edge + o * 0.6, court.BALL_R, 0)
	court.ball_velocity = Vector3.ZERO
	court.last_touch_team = 0
	court.autoplay = true
	var caught := false
	for f in int(1.0 / DT):
		court.ball.position = Vector3(edge + o * 0.6, court.BALL_R, 0)
		court.ball_velocity = Vector3.ZERO
		court._physics_process(DT)
		if court.owner_index == keeper.index:
			caught = true
	_check(not caught, "goleiro não pega com a mão a bola fora da área")
	# Pushed far out: back inside the area.
	_place(keeper, Vector3(g + o * 9.0, 0, 6.0), Vector3(o, 0, 0))
	court.ball.position = Vector3(-g * 0.3, court.BALL_R, 0)
	for f in int(0.2 / DT):
		court._physics_process(DT)
	var p: Vector3 = keeper.node.position
	_check(absf(p.x - g) <= _const("AREA_DEPTH", 4.0) + 0.01 and absf(p.z) <= _const("AREA_HALF", 4.5) + 0.01, "goleiro não fica fora da área (%.1f, %.1f; gol em %.0f)" % [p.x, p.z, g])
	court.autoplay = false
