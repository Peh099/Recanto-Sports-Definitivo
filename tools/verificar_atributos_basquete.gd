extends SceneTree
## QA of the athlete card in basketball (game/core/atributos_atleta.gd).
## Plays two local 1x1 matches with the player's athlete saved as
##   1) tall Saltador with Muralha and Mão quente,
##   2) short Velocista with Arranque,
## and checks the card reaches the game: jump takeoff, run speed, block arm,
## the friend bot Luis with his own card, and two baskets of the player switching on
## EM CHAMAS. Saves screenshots (presentation card, EM CHAMAS). The saved
## inventory is restored after (also on a timeout).
##
##   godot --path . --resolution 1600x900 -s res://tools/verificar_atributos_basquete.gd -- <pasta-de-saida>

const SAVE := "user://atleta_inventario.cfg"
const BACKUP := "user://atleta_inventario.verifica_atributos.cfg"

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
	root.get_node("GameConfig").set_meta("basketball_settings", {"teams": [0, 1], "duration": 180,
		"scene": "res://game/basketball/basketball.tscn", "size": 1, "bots": ["Automático", "Luis"],
		"home": 1, "away": 1, "network": "", "address": "", "practice": false})
	change_scene_to_file("res://game/basketball/basketball.tscn")
	await _wait(1.7)
	_shot(name + "_apresentacao")
	await _wait(4.4)
	return current_scene

func _run() -> void:
	LOOK = load("res://game/avatar/avatar_look.gd")
	var run_base: float = load("res://game/basketball/basketball.gd").RUN_SPEED
	# 1) Tall jumper.
	_athlete(0.9, 0.2, {"estilo": "saltador", "especialidades": ["muralha", "mao_quente"]})
	var court := await _match("basquete_alto")
	var me: int = court.local_slot
	print("alto: ", court.athlete_attrs[me].base)
	_check(court._jump_with_support(me) > 7.1 * 1.03, "alto/saltador: impulso do pulo %.2f > 7.1" % court._jump_with_support(me))
	_check(court._run_speed(me, 0.0, true, false) < run_base, "alto/saltador: corrida %.2f < %.2f" % [court._run_speed(me, 0.0, true, false), run_base])
	_check(court._attr(me, "alcance", "bloqueio") > court._attr(me, "alcance"), "muralha: braço do toco maior que o alcance normal")
	# The rival is Luis: his card is the same in every sport (bots_amigos.gd).
	var bot_style := String(court.athlete_attrs[1 - me].ficha.get("estilo", ""))
	_check(bot_style == "saltador", "bot amigo Luis com o estilo dele: %s" % bot_style)
	_check(court.athlete_attrs[1 - me].base.alcance > 5.0, "Luis alto: alcance %.2f > 5" % court.athlete_attrs[1 - me].base.alcance)
	for i in 2:
		court.shot_shooter = me
		court._attributes_on_basket(court._team(me))
	await _wait(0.6)
	_shot("basquete_alto_em_chamas")
	_check(court.athlete_attrs[me].on_fire(), "mão quente: EM CHAMAS depois de 2 cestas")
	# 2) Short speedster.
	_athlete(-0.9, -0.4, {"estilo": "velocista", "especialidades": ["arranque"]})
	court = await _match("basquete_baixo")
	me = court.local_slot
	print("baixo: ", court.athlete_attrs[me].base)
	_check(court._run_speed(me, 0.0, true, false) > run_base * 1.1, "baixo/velocista: corrida %.2f > %.2f" % [court._run_speed(me, 0.0, true, false), run_base * 1.1])
	_check(court._jump_with_support(me) < 7.1, "baixo/velocista: pulo %.2f < 7.1" % court._jump_with_support(me))
	_check(court._stamina_cost(me) < 1.0, "baixo/velocista: gasta menos estamina %.3f" % court._stamina_cost(me))
	_restore()
	print("VERIFICA_ATRIBUTOS_BASQUETE_%s" % ("FALHOU" if _failed else "OK"))
	quit(1 if _failed else 0)

func _restore() -> void:
	load("res://tools/save_seguro.gd").restore(BACKUP)

## The real save comes back however the tool ends.
func _finalize() -> void:
	_restore()
