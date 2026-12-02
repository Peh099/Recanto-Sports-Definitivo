extends SceneTree
## Captura o atleta dos menus em 16 instantes (a cada 5 quadros, depois de
## 1 s): a tela de carregamento (sports_showcase.gd: drible, embaixadinha,
## saque, toques de vôlei) e a página de cada esporte (atleta_no_fundo.gd).
## Os movimentos comuns estão em game/ui/recanto/poses_menu.gd.
##
##   tools/rodar_oculto.sh tools/captura_poses_menu.gd <pasta-de-saida>
##
## Rode com tempo fixo para ver o movimento como no jogo
## (godot4 ... --fixed-fps 60 -s res://tools/captura_poses_menu.gd -- <pasta>).

var SHOWCASE: GDScript
var FIGURE: GDScript

var _out := ""
var _frame := 0
var _step := 0
var _node: Node = null
var _cases := [
	["carregamento_basquete", "showcase", ""],
	["carregamento_futebol", "showcase", "soccer"],
	["carregamento_tenis", "showcase", "tennis"],
	["carregamento_volei", "showcase", "volley"],
	["carregamento_sinuca", "showcase", "billiards"],
	["carregamento_golfe", "showcase", "golf"],
	["apresentacao_basquete", "figure", "basquete"],
	["apresentacao_futebol", "figure", "futebol"],
	["apresentacao_tenis", "figure", "tenis"],
	["apresentacao_volei", "figure", "volei"],
	["apresentacao_golfe", "figure", "golfe"],
	["apresentacao_sinuca", "figure", "sinuca"],
]
var _start := 0

func _initialize() -> void:
	load("res://tools/janela_oculta.gd").hide_window()
	var args := OS.get_cmdline_user_args()
	_out = args[0] if args.size() > 0 else "user://captura_poses_menu"
	SHOWCASE = load("res://game/ui/recanto/sports_showcase.gd")
	FIGURE = load("res://game/ui/recanto/atleta_no_fundo.gd")
	DirAccess.make_dir_recursive_absolute(_out)

func _begin(case: Array) -> void:
	if case[1] == "showcase":
		var cover = SHOWCASE.new()
		cover.tennis = case[2] == "tennis"
		cover.soccer = case[2] == "soccer"
		cover.volleyball = case[2] == "volley"
		cover.billiards = case[2] == "billiards"
		cover.golf = case[2] == "golf"
		_node = cover
		root.add_child(cover)
	else:
		var figure = FIGURE.new()
		root.add_child(figure)
		figure.show_sport(case[2])
		_node = figure
	_start = _frame

func _image() -> Image:
	if _node is SubViewport:
		return (_node as SubViewport).get_texture().get_image()
	return root.get_texture().get_image()

func _process(_d: float) -> bool:
	_frame += 1
	if _step >= _cases.size():
		return true
	var case: Array = _cases[_step]
	if _node == null:
		_begin(case)
		return false
	var f := _frame - _start
	if f >= 60 and (f - 60) % 5 == 0 and f <= 60 + 5 * 15:
		_image().save_png(_out.path_join("%s_%02d.png" % [case[0], (f - 60) / 5]))
	if f > 60 + 5 * 15:
		_node.queue_free()
		_node = null
		_step += 1
	return false
