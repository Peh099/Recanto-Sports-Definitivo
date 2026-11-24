extends SceneTree
## QA of the athlete card in futebol (game/core/atributos_atleta.gd), as the
## other sports' tools. Plays two local 4x4 matches with the player's athlete
## saved as
##   1) tall Saltador, sturdy (porte 0.6), with Muralha and Mão quente,
##   2) short Velocista, slim, with Arranque,
## and checks the card reaches the game: top speed, reach in the block
## (Muralha: tackles, cut passes and harder shots stopped), the strength of
## the body shielding the ball in a tackle, stamina spent, the friends' bots
## with their own style (game/core/bots_amigos.gd) and two goals of the player
## switching on EM CHAMAS. Screenshots of the presentation and EM CHAMAS.
## The saved inventory is restored after (also on a timeout).
##
##   godot --path . --resolution 1600x900 -s res://tools/verificar_atributos_futebol.gd -- <pasta-de-saida>

const BACKUP := "user://atleta_inventario.verifica_atributos_futebol.cfg"
const RULES := preload("res://game/soccer/regras_futebol.gd")
const TUNING := preload("res://game/soccer/ajustes_futebol.gd")
const FRIENDS := preload("res://game/core/bots_amigos.gd")

var _out := ""
var _failed := false
var LOOK: GDScript

func _initialize() -> void:
	load("res://tools/janela_oculta.gd").hide_window()
	var args := OS.get_cmdline_user_args()
	_out = args[0] if args.size() > 0 else OS.get_environment("TEMP")
	DirAccess.make_dir_recursive_absolute(_out)
	load("res://tools/save_seguro.gd").protect(self, BACKUP)
	_run.call_deferred()

func _wait(seconds: float) -> void:
	await create_timer(seconds).timeout
	await RenderingServer.frame_post_draw

func _shot(name: String) -> void:
	root.get_texture().get_image().save_png(_out.path_join(name + ".png"))

func _check(ok: bool, what: String) -> void:
	print(("OK     " if ok else "FALHOU ") + what)
	if not ok:
		_failed = true

func _athlete(height: float, weight: float, card: Dictionary) -> void:
	var data: Dictionary = LOOK.read_profile()
	data.look.height = height
	data.look.weight = weight
	data.look.ficha = card
	LOOK.save_profile(data)

func _match(name: String) -> Node:
	root.get_node("GameConfig").set_meta("futebol_settings", {"size": 4, "mode": "tempo", "duration": 300,
		"roster": [["Marcos", "Hian", "Você", "Luis"], ["Gilvam", "Anderson", "Edinho", "Pedro"]]})
	change_scene_to_file("res://game/soccer/soccer.tscn")
	await _wait(2.2)
	_shot(name + "_apresentacao")
	await _wait(4.4)
	return current_scene

## Chance an average rival tackle wins the ball from [param me], with
## [param me]'s strength, or with an average one when [param average_strength].
func _odds_against(me: Object, average_strength := false) -> float:
	return RULES.tackle_odds(1.0, me.attr.mult("tecnica"), 1.0 if average_strength else me.attr.mult("forca"), TUNING.all().disputa)

func _run() -> void:
	LOOK = load("res://game/avatar/avatar_look.gd")
	var sprint_base: float = TUNING.number("atletas", "arrancada")
	var stop_base: float = TUNING.number("disputa", "bola_forte")
	# 1) Tall, sturdy jumper.
	_athlete(0.9, 0.6, {"estilo": "saltador", "especialidades": ["muralha", "mao_quente"]})
	var court := await _match("futebol_alto")
	var me: Object = court.athletes[court.local_seat]
	print("alto: ", me.attr.base)
	_check(court._top_pace(me, true) < sprint_base, "alto/saltador: arrancada %.2f < %.2f" % [court._top_pace(me, true), sprint_base])
	_check(me.attr.mult("alcance", "bloqueio") > me.attr.mult("alcance") and me.attr.mult("alcance") > 1.0,
		"muralha: alcance no bloqueio %.3f > alcance %.3f > 1" % [me.attr.mult("alcance", "bloqueio"), me.attr.mult("alcance")])
	var stop := RULES.stop_pace(me.attr.mult("alcance", "bloqueio"), TUNING.all().disputa)
	_check(stop > stop_base * 1.15, "muralha: segura chute de %.1f m/s (padrão %.1f)" % [stop, stop_base])
	_check(_odds_against(me) < _odds_against(me, true), "porte forte protege a bola: carrinho ganha %.2f (com força média seria %.2f)" % [_odds_against(me), _odds_against(me, true)])
	var friends_ok := true
	for a in court.athletes:
		if not a.own:
			var expected := String(FRIENDS.card(a.name).estilo)
			friends_ok = friends_ok and String(a.attr.ficha.get("estilo", "")) == expected
	_check(friends_ok, "bots amigos com o estilo deles (Luis %s, Marcos %s)" % [court.athletes[3].attr.ficha.estilo, court.athletes[0].attr.ficha.estilo])
	_check(court.athletes[3].attr.base.alcance > court.athletes[5].attr.base.alcance, "Luis (alto) alcança mais que Anderson (baixo)")
	# Two goals of the player: Mão quente switches EM CHAMAS on.
	for i in 2:
		court.last_kicker = me.index
		court._in_net = 1.0
		court.ball.position = Vector3(court.HALF_LENGTH + 0.6, 0.3, 0.0)
		court._check_goal()
	await _wait(0.6)
	_shot("futebol_alto_em_chamas")
	_check(me.attr.on_fire(), "mão quente: EM CHAMAS depois de 2 gols")
	# 2) Short, slim speedster.
	_athlete(-0.9, -0.4, {"estilo": "velocista", "especialidades": ["arranque"]})
	court = await _match("futebol_baixo")
	me = court.athletes[court.local_seat]
	print("baixo: ", me.attr.base)
	_check(court._top_pace(me, true) > sprint_base * 1.1, "baixo/velocista: arrancada %.2f > %.2f" % [court._top_pace(me, true), sprint_base * 1.1])
	_check(me.attr.stamina_cost() < 1.0, "baixo/velocista: gasta menos estamina %.3f" % me.attr.stamina_cost())
	_check(me.attr.mult("alcance", "bloqueio") < 1.0, "baixo/velocista: alcance no bloqueio %.3f < 1" % me.attr.mult("alcance", "bloqueio"))
	_check(_odds_against(me) > _odds_against(me, true), "porte esguio protege menos a bola: carrinho ganha %.2f (com força média seria %.2f)" % [_odds_against(me), _odds_against(me, true)])
	_restore()
	print("VERIFICA_ATRIBUTOS_FUTEBOL_%s" % ("FALHOU" if _failed else "OK"))
	quit(1 if _failed else 0)

func _restore() -> void:
	load("res://tools/save_seguro.gd").restore(BACKUP)

## The real save comes back however the tool ends.
func _finalize() -> void:
	_restore()
