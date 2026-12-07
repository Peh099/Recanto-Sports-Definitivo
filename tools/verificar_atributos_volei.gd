extends SceneTree
## QA of the athlete card in volleyball (game/core/atributos_atleta.gd).
## Plays two local matches with the player's athlete saved as
##   1) tall Saltador with Muralha and Mão quente,
##   2) short Velocista with Arranque,
## and checks the card reaches the body (reach, block, speed), that two
## points of the player switch on EM CHAMAS (force up) and saves screenshots
## (presentation card, EM CHAMAS). The saved inventory is restored after.
##
##   godot --path . --resolution 1600x900 -s res://tools/verificar_atributos_volei.gd -- <pasta-de-saida>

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
	root.get_node("GameConfig").set_meta("recanto_volleyball", {"map": 1, "team_size": 2, "points": 7, "allies": [], "rivals": []})
	change_scene_to_file("res://game/volleyball/volleyball.tscn")
	await _wait(1.7)
	_shot(name + "_apresentacao")
	await _wait(4.4)
	return current_scene

func _run() -> void:
	LOOK = load("res://game/avatar/avatar_look.gd")
	# 1) Tall jumper.
	_athlete(0.9, 0.2, {"estilo": "saltador", "especialidades": ["muralha", "mao_quente"]})
	var court := await _match("alto")
	var me = court.seat_by_id(court.local_id)
	await _wait(0.3)
	print("alto: ", me.attr.base)
	_check(me.body.reach_scale > 1.05, "alto/saltador: alcance no corpo %.3f > 1.05" % me.body.reach_scale)
	_check(me.body.move_scale < 1.0, "alto/saltador: velocidade no corpo %.3f < 1.0" % me.body.move_scale)
	_check(me.attr.mult("alcance", "bloqueio") > me.attr.mult("alcance"), "muralha: bloqueio %.3f > alcance %.3f" % [me.attr.mult("alcance", "bloqueio"), me.attr.mult("alcance")])
	# The friends' bots: their style (game/core/bots_amigos.gd), catalog speed kept.
	var friends := preload("res://game/core/bots_amigos.gd")
	var friends_ok := true
	var seen := 0
	for seat in court.seats:
		if seat.controller == "bot" and friends.is_friend(seat.name):
			seen += 1
			friends_ok = friends_ok and String(seat.attr.ficha.get("estilo", "")) == String(friends.card(seat.name).estilo) \
				and is_equal_approx(seat.body.move_scale, float(seat.traits.get("speed", 1.0)))
	_check(seen > 0 and friends_ok, "bots amigos: estilo deles e velocidade do catálogo (%d bots)" % seen)
	var force_before: float = me.attr.mult("forca")
	for i in 2:
		court.referee.last_toucher = me.id
		court.referee.last_team = me.team
		court._attributes_on_point(me.team)
	await _wait(0.5)
	_shot("alto_em_chamas")
	_check(me.attr.on_fire(), "mão quente: EM CHAMAS depois de 2 pontos")
	_check(me.attr.mult("forca") > force_before, "em chamas: força %.3f > %.3f" % [me.attr.mult("forca"), force_before])
	# 2) Short speedster.
	_athlete(-0.9, -0.4, {"estilo": "velocista", "especialidades": ["arranque"]})
	court = await _match("baixo")
	me = court.seat_by_id(court.local_id)
	await _wait(0.3)
	print("baixo: ", me.attr.base)
	_check(me.body.move_scale > 1.1, "baixo/velocista: velocidade no corpo %.3f > 1.1" % me.body.move_scale)
	_check(me.body.reach_scale < 1.0, "baixo/velocista: alcance no corpo %.3f < 1.0" % me.body.reach_scale)
	_check(me.body.stamina_scale < 1.0, "baixo/velocista: gasta menos estamina %.3f" % me.body.stamina_scale)
	_restore()
	print("VERIFICA_ATRIBUTOS_VOLEI_%s" % ("FALHOU" if _failed else "OK"))
	quit(1 if _failed else 0)

func _restore() -> void:
	load("res://tools/save_seguro.gd").restore(BACKUP)

## The real save comes back however the tool ends.
func _finalize() -> void:
	_restore()
