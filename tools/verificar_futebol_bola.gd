extends SceneTree
## Regression check: the futebol ball never gets stuck where nobody can play it.
## Runs a local match with autoplay and puts the ball in the spots that used
## to trap it, then checks it comes back into play:
##   1) a hard shot wide of the goal (it used to pass the end wall and stay
##      between the goal line and the net, outside the mouth);
##   2) a slow ball resting on the goal line inside the mouth (not a goal yet,
##      out of every player's reach);
##   3) a dead ball in a corner;
##   4) a ball dropped behind the goal line beside the post.
##
##   godot --path . --resolution 1280x720 -s res://tools/verificar_futebol_bola.gd

const BACKUP := "user://atleta_inventario.verifica_bola.cfg"
var _failed := false
var court: Node

func _initialize() -> void:
	load("res://tools/janela_oculta.gd").hide_window()
	load("res://tools/save_seguro.gd").protect(self, BACKUP, 120.0)
	_run.call_deferred()

func _wait(seconds: float) -> void:
	await create_timer(seconds, true, false, true).timeout

func _check(ok: bool, what: String) -> void:
	print(("OK     " if ok else "FALHOU ") + what)
	if not ok:
		_failed = true

## In play: inside the pitch, or a goal was scored.
func _in_play() -> bool:
	var p: Vector3 = court.ball.position
	return court.state == "goal" or court.owner_index >= 0 or (absf(p.x) <= court.HALF_LENGTH - 0.15 and absf(p.z) <= court.HALF_WIDTH)

func _scenario(name: String, position: Vector3, velocity: Vector3, limit: float) -> void:
	court.state = "play"
	court.owner_index = -1
	court.ball.position = position
	court.ball_velocity = velocity
	var waited := 0.0
	while waited < limit and not (_in_play() and court.ball_velocity.length() < 30.0 and waited > 0.3):
		await _wait(0.1)
		waited += 0.1
	var p: Vector3 = court.ball.position
	_check(_in_play(), "%s: bola em jogo após %.1f s (x=%.2f z=%.2f, dono=%d, estado=%s)" % [name, waited, p.x, p.z, court.owner_index, court.state])
	await _wait(0.2)

func _run() -> void:
	root.get_node("GameConfig").set_meta("futebol_settings", {"duration": 600})
	change_scene_to_file("res://game/soccer/soccer.tscn")
	await _wait(1.0)
	court = current_scene
	# Let the pre-match presentation start and finish (it holds the match).
	var started := 0.0
	while not court.presenting and started < 3.0:
		await _wait(0.1)
		started += 0.1
	while court.presenting:
		await _wait(0.2)
	court.autoplay = true
	court.state = "play"
	await _wait(0.5)
	var L: float = court.HALF_LENGTH
	await _scenario("chute forte para fora (ao lado do gol)", Vector3(L - 0.3, 1.0, 5.0), Vector3(32.0, 2.0, 0.0), 4.0)
	var before: Array = court.score.duplicate()
	await _scenario("chute por cima do travessão", Vector3(L - 0.3, 2.8, 0.5), Vector3(30.0, 1.0, 0.0), 4.0)
	_check(court.score == before, "chute por cima do travessão não vale gol (placar %s)" % [court.score])
	if court.state == "goal":
		court.score = before
	await _scenario("bola parada na linha do gol", Vector3(L + 0.05, court.BALL_R, 0.8), Vector3.ZERO, 6.0)
	await _scenario("bola parada no canto", Vector3(L - 0.25, court.BALL_R, court.HALF_WIDTH - 0.25), Vector3.ZERO, 8.0)
	await _scenario("bola parada atrás da rede", Vector3(L + 1.2, court.BALL_R, court.GOAL_HALF + 0.8), Vector3.ZERO, 6.0)
	load("res://tools/save_seguro.gd").restore(BACKUP)
	print("VERIFICA_BOLA_%s" % ("FALHOU" if _failed else "OK"))
	quit(1 if _failed else 0)

func _finalize() -> void:
	load("res://tools/save_seguro.gd").restore(BACKUP)
