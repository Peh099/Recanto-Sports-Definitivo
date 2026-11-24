extends SceneTree
## QA of the athlete card in tennis (game/core/atributos_atleta.gd).
## Plays two local singles matches with the player's athlete saved as
##   1) tall Saltador with Canhão and Mão quente,
##   2) short Técnico with Arranque and Defensor nato,
## and checks the card reaches the game: run speed, racket reach, serve pace,
## aim margin and block window, CPU with its own style, two points of the
## player switching on EM CHAMAS, and the match still playing for a few
## seconds. Saves screenshots. The saved inventory is restored after
## (tools/save_seguro.gd).
##
##   godot --path . --resolution 1600x900 -s res://tools/verificar_atributos_tenis.gd -- <pasta-de-saida>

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
	var config := root.get_node("GameConfig")
	var bots: Array[Dictionary] = []
	for slot in range(4):
		bots.append(config.bot_character(slot % 2, slot).to_dict())
	config.set_meta("tennis_entry", {"kind": "local", "team": 0, "count": 2, "length": 0, "simple": 0,
		"difficulty": 1, "local_two": false, "fill_bots": true, "bots": bots})
	change_scene_to_file("res://game/tennis/tennis.tscn")
	await _wait(1.7)
	_shot(name + "_apresentacao")
	await _wait(4.4)
	return current_scene

func _run() -> void:
	LOOK = load("res://game/avatar/avatar_look.gd")
	# 1) Tall jumper with a cannon serve.
	_athlete(0.9, 0.2, {"estilo": "saltador", "especialidades": ["canhao", "mao_quente"]})
	var court := await _match("tenis_alto")
	var me: int = court.local_primary_slot
	print("alto: ", court.athlete_attrs[me].base)
	_check(court._attr(me, "alcance") > 1.05, "alto/saltador: alcance da raquete ×%.3f" % court._attr(me, "alcance"))
	_check(court._attr(me, "velocidade") < 1.0, "alto/saltador: deslocamento ×%.3f" % court._attr(me, "velocidade"))
	_check(court._attr(me, "forca", "saque") > court._attr(me, "forca"), "canhão: saque ×%.3f > golpe ×%.3f" % [court._attr(me, "forca", "saque"), court._attr(me, "forca")])
	var cpu_style := String(court.athlete_attrs[1 - me].ficha.get("estilo", ""))
	_check(cpu_style != "" and cpu_style != "equilibrado", "CPU com estilo próprio: %s" % cpu_style)
	for i in 2:
		court.last_hit = court._team(me)
		court.last_hitter = me
		court._attributes_on_point(court._team(me))
	await _wait(0.6)
	_shot("tenis_alto_em_chamas")
	_check(court.athlete_attrs[me].on_fire(), "mão quente: EM CHAMAS depois de 2 pontos")
	var clock_before: float = court.time
	await _wait(3.0)
	_check(court.time > clock_before + 1.0, "a partida segue rodando (relógio %.1f → %.1f)" % [clock_before, court.time])
	# 2) Short technician.
	_athlete(-0.9, -0.4, {"estilo": "tecnico", "especialidades": ["arranque", "defensor_nato"]})
	court = await _match("tenis_baixo")
	me = court.local_primary_slot
	print("baixo: ", court.athlete_attrs[me].base)
	_check(court._attr(me, "velocidade") > 1.05, "baixo/técnico: deslocamento ×%.3f > 1.05" % court._attr(me, "velocidade"))
	_check(court._attr(me, "alcance") < 1.0, "baixo/técnico: alcance da raquete ×%.3f < 1.0" % court._attr(me, "alcance"))
	_check(court._attr(me, "tecnica", "recepcao") > court._attr(me, "tecnica"), "defensor nato: janela do bloqueio perfeito maior")
	_check(court._attr(me, "tecnica") > 1.05, "baixo/técnico: mira mais perto das linhas ×%.3f" % court._attr(me, "tecnica"))
	_restore()
	print("VERIFICA_ATRIBUTOS_TENIS_%s" % ("FALHOU" if _failed else "OK"))
	quit(1 if _failed else 0)

func _restore() -> void:
	load("res://tools/save_seguro.gd").restore(BACKUP)

## The real save comes back however the tool ends.
func _finalize() -> void:
	_restore()
