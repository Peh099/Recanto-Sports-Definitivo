class_name TutorialDirector
extends Node












signal finished



var skipped: = false





const SECTIONS: = [
	{"name": "", "pages": [
		"Vamos aprender o básico de Recanto Sports!", 
		"Use o cursor para escolher a direção da bola em qualquer toque, seja uma manchete, um levantamento, uma cortada ou um bloqueio.", 
		"Os comandos básicos são {contact} para manchete, {set} para levantar, {dive} para mergulhar e {block} para bloquear.", 
		"Pule com {jump}. Você precisa estar no ar para cortar e bloquear.", 
		"O objetivo do vôlei é mandar a bola por cima da rede e fazê-la cair na quadra adversária, defendendo o seu lado.", 
	]}, 
	{"name": "movement", "objective": "movement", "mine": [], "far": [], 
		"prompt": "mova-se  {move}   corra  {sprint}", "inputs": [["move", "move"], ["sprint", "sprint"]], 
		"info": "correr gasta fôlego", 
		"pages": [
		"Corra com {sprint}. No teclado, você também pode tocar duas vezes em uma direção.", 
		"Correr gasta fôlego. Fique de olho na barra!", 
		"Passe por cada marcador.", 
	]}, 
	{"name": "camera", "objective": "tutorial_camera", "mine": [], "far": [], 
		"prompt": "câmera  {camera_toggle}   zoom  {camera_zoom}", "inputs": [["camera_toggle", "change camera"], ["camera_zoom", "zoom"]], 
		"pages": [
		"Pressione {camera_toggle} para mudar a câmera e {camera_zoom} para ajustar a distância. Com o mouse, você também pode usar a roda.", 
	]}, 
	{"name": "strafing", "objective": "strafing", "mine": [], "far": [], 
		"prompt": "mantenha a mira  {strafe}   segure", "inputs": [["move", "move"], ["strafe", "hold strafe"], ["@mouse", "aim"]], 
		"coach": "Mantenha o cursor no chão, dentro do círculo ao redor do parceiro, enquanto se movimenta.", 
		"pages": [
		"Segure {strafe} para manter o personagem virado para o cursor. Isso também ajuda a frear.", 
	]}, 
	{"name": "jumping", "objective": "jumping", "mine": [], "far": [0, 1], 
		"prompt": "salto  {jump}   segure para carregar", "inputs": [["move", "move"], ["jump", "jump"], ["@mouse", "aim"]], 
		"coach": "Parta de cada marcador e pule através do aro.", 
		"pages": [
		"Pressione {jump} para pular. Segure para carregar um salto mais alto.", 
		"Pratique os saltos passando pelos aros.", 
	]}, 
	{"name": "bumping", "objective": "receiving_1", "mine": [], "far": [0], "mark": "teammate", 
		"prompt": "manchete  {contact}", "inputs": [["move", "move"], ["@mouse", "aim at your teammate"], ["contact", "bump"]], 
		"coach": "Tente mandar algumas manchetes para o seu parceiro.", 
		"pages": [
		"A manchete costuma ser o primeiro toque. A bola segue para onde o cursor aponta.", 
		"Há três formas de fazer uma manchete:", 
		"Quando estiver perto, pressione {contact} para preparar a manchete.", 
		"Você também pode segurar {contact} na posição certa. Isso ajuda quando a latência online está alta.", 
		"Outra opção é pressionar {contact} no instante em que a bola estiver ao alcance.", 
	]}, 
	{"name": "diving", "objective": "tutorial_dive", "mine": [], "far": [0], "mark": "teammate", 
		"prompt": "mergulho  {dive}   no chão", "inputs": [["move", "move"], ["dive", "dive"], ["@mouse", "aim at your teammate"]], 
		"coach": "Mergulhe para alcançar a bola e mande-a ao parceiro.", 
		"pages": [
		"Quando correr não for suficiente para alcançar a bola, pressione {dive} para mergulhar.", 
		"Você mergulha em direção à queda da bola e usa o cursor para direcionar a manchete.", 
		"Mergulhar também gasta fôlego. Com a barra baixa, os mergulhos ficam mais curtos e fracos.", 
	]}, 
	{"name": "setting", "objective": "tutorial_set", "mine": [], "far": [0, 1, 2], "mark": "body", 
		"prompt": "levantamento  {set}", "inputs": [["@mouse", "aim at your spiker"], ["set", "set"]], 
		"coach": "Levante a bola para seu parceiro.", 
		"pages": [
		"Pressione {set} para levantar e preparar uma cortada com mais precisão.", 
		"Coloque o cursor no ponto em que você quer que a bola chegue.", 
	]}, 
	{"name": "spiking", "objective": "tutorial_spike", "mine": [], "far": [0, 1], "mark": "setter", 
		"prompt": "cortada  {contact} no ar", "inputs": [["jump", "jump"], ["@mouse", "aim"], ["contact", "spike"]], 
		"coach": "Pratique cortadas para o outro lado da rede.", 
		"pages": [
		"No ar, segure {contact} para carregar a cortada. O tempo de carga e a altura do toque definem o tipo de ataque.", 
		"Seu parceiro vai levantar. Mire onde você quer que a bola caia.", 
	]}, 
	{"name": "rally", "objective": "tutorial_rally", "mine": [], "far": [0], "mark": "teammate", 
		"prompt": "manchete  {contact}   depois pule {jump} e corte {contact}", "inputs": [["move", "move"], ["contact", "bump"], ["jump", "jump"], ["contact", "spike"]], 
		"coach": "Vamos praticar tudo junto.", 
		"pages": [
		"Agora você já conhece a sequência principal: manchete, levantamento e cortada!", 
		"Os três toques em sequência formam um combo e deixam a cortada mais potente.", 
	]}, 
	{"name": "blocking", "objective": "tutorial_block", "mine": [], "far": [], "mark": "hitters", 
		"prompt": "bloqueio  {block} no ar", "inputs": [["jump", "jump"], ["block", "block in the air"], ["@mouse", "aim"]], 
		"coach": "Observe o atacante e bloqueie a cortada.", 
		"pages": [
		"Para parar o ataque adversário, pressione {block} no ar.", 
		"Observe o atacante para evitar bloquear cedo ou tarde demais.", 
		"Na maioria das vezes, pule logo depois do atacante e levante as mãos.", 
	]}, 
	{"name": "serving", "objective": "serving_1", "mine": [0], "far": [0, 1], "mark": "zone", 
		"prompt": "saque  {contact}   segure para carregar o lançamento", "inputs": [["move", "move"], ["@mouse", "aim"], ["contact", "toss, hit"]], 
		"pages": [
		"Toda troca começa com um saque. O retângulo verde marca a área onde você deve lançar e bater na bola.", 
		"Segure {contact} para carregar o lançamento e solte para jogar a bola para cima. Mire no seu personagem para lançar na vertical ou mais longe para direcionar o lançamento.", 
		"Depois, você pode bater de pé ou saltar para atacar. Mire para o outro lado da quadra.", 
	]}, 
	{"name": "", "pages": [
		"Esse é o básico! Veja Como jogar para aprender sobre bolas com efeito, saques flutuantes e levantamentos rápidos.", 
		"Agora vamos juntar tudo em uma partida!", 
	]}, 
]



const FORMATION: = [
	Vector3(-3.6, 0.0, 2.2), 
	Vector3(3.6, 0.0, 2.2), 
	Vector3(0.0, 0.0, 6.0), 
]
const ARROW_SHADER: = preload("res://game/fx/waypoint_arrow.gdshader")
const MARK_COLOR: = Color("ffd33d")
const MARK_HEIGHT: = 2.5
const SERVE_ZONE: = Vector3(0.0, 0.0, -7.5)
const SERVE_ZONE_R: = 2.8
const SERVE_AREA: = preload("res://game/fx/serve_zone.gd")





const SECTION_ACTION: = {
	"bumping": ["bump", "contact", ""], 
	"diving": ["dive", "dive", "on the ground"], 
	"setting": ["set", "set", ""], 
	"jumping": ["jump", "jump", ""], 
	"spiking": ["spike", "contact", "in the air"], 
	"blocking": ["block", "block", "in the air"], 
}

var runner: DrillRunner = null
var overlay: Control = null
var section_starter: = Callable()
var section: = -1
var page: = 0
var playing: = false
var _extras: Array[Player] = []
var _fading: = false
var _on_progress: = Callable()
var _on_instruction: = Callable()
var _on_feedback: = Callable()
var _arrow: MeshInstance3D = null
var _mark: = ""
var _mouse_was_down: = false
var _bksp_was_down: = false
var _serve_area: MeshInstance3D = null
var _serve_miss_hold: = 0.0
var control_hud: Node = null

var sfx = null

const TUT_SFX_DB: = -8.0
var cam_rig = null



var _grace: = 0.0




func setup(drill_runner: DrillRunner, chrome: Control, starter: Callable) -> void :
	runner = drill_runner
	overlay = chrome
	section_starter = starter
	runner.completed.connect(_on_section_done)



	_on_progress = func(done: int, req: int):
		overlay.set_checks(done, req)
		if done > 0 and sfx != null:
			var bank: = "combo_tut_bonus" if done >= req else "combo_tut_%d" % clampi(done, 1, 8)
			sfx.play_2d(bank, TUT_SFX_DB)

		if SECTIONS[section].has("coach"):
			overlay.set_hint(String(SECTIONS[section].coach))




	_on_instruction = func(text: String):
		var nm: = String(SECTIONS[section].name)



		if nm == "movement" or nm == "serving" or SECTIONS[section].has("coach"):
			return
		overlay.set_hint(text)


	_on_feedback = func(text: String, positive: bool):
		if positive:
			overlay.flash(text, true)
			overlay.pulse_action()
		else:

			if text != "":
				overlay.set_hint(text)
			overlay.emphasize_hint()


			if String(SECTIONS[section].name) == "serving":
				_serve_miss_hold = 1.6
			if sfx != null:
				sfx.play_2d("combo_tut_fail", TUT_SFX_DB)
	runner.progress_changed.connect(_on_progress)
	runner.instruction_changed.connect(_on_instruction)
	runner.feedback.connect(_on_feedback)
	_ensure_nav_actions()




func _ensure_nav_actions() -> void :
	_add_nav_action("tut_restart", KEY_LEFT, JOY_BUTTON_DPAD_LEFT)
	_add_nav_action("tut_skip", KEY_RIGHT, JOY_BUTTON_DPAD_RIGHT)

func _add_nav_action(name: String, key: Key, pad: JoyButton) -> void :
	if InputMap.has_action(name):
		return
	InputMap.add_action(name)
	var k: = InputEventKey.new()
	k.physical_keycode = key
	InputMap.action_add_event(name, k)
	var j: = InputEventJoypadButton.new()
	j.button_index = pad
	InputMap.action_add_event(name, j)


func _restart_section() -> void :
	if _fading:
		return
	if runner != null:
		runner.cancel()
	_enter_section(section)

func _skip_section() -> void :
	if _fading:
		return
	skipped = true
	if runner != null:
		runner.cancel()
	if section + 1 < SECTIONS.size():
		_next_section()
	else:
		finished.emit()





func skip_to_end() -> void :
	if _fading:
		return
	skipped = true
	if runner != null:
		runner.cancel()
	playing = false
	_fading = true
	overlay.fade( func():
		_fading = false
		_enter_section(SECTIONS.size() - 1))

func begin() -> void :
	DrillObjective.practice_dress = true
	if runner != null:
		runner.sfx = sfx
	_enter_section(0)


func blocking_input() -> bool:
	return (overlay != null and overlay.box_visible()) or _fading or _grace > 0.0

func _enter_section(i: int) -> void :
	section = i
	page = 0
	playing = false
	var s: Dictionary = SECTIONS[i]
	_clear_extras()
	_clear_mark()
	overlay.set_section(String(s.name), s.get("inputs", []), String(s.get("info", "")))


	overlay.set_nav_visible(s.has("objective"))


	_action_cur = ["", "", ""]
	overlay.set_action_prompt("", "", "")
	overlay.set_playing(false)
	overlay.set_hint("")
	if s.has("objective"):

		section_starter.call(String(s.objective))
		_spawn_extras(s)
		_mark = String(s.get("mark", ""))
		if _mark == "zone":



			runner.add_column_marker(SERVE_ZONE, 2.5, MARK_COLOR)
			_serve_area = SERVE_AREA.new()
			runner.get_parent().add_child(_serve_area)
			_serve_area.setup(runner.ball.court_center_x, runner.ball.court_half_w, 
				runner.ball.court_half_l)
		elif _mark != "":
			_make_arrow()
	_show_page()

func _show_page() -> void :


	if cam_rig != null:
		cam_rig.input_frozen = true
	var s: Dictionary = SECTIONS[section]
	var pages: Array = s.pages


	var last_label: = "start" if s.has("objective") else "next"
	overlay.show_page(String(pages[page]), page, pages.size(), 
		page == pages.size() - 1, String(s.get("prompt", "")), last_label, page > 0)

func _advance_page() -> void :
	if _fading or not overlay.box_visible():
		return
	if overlay.typing():
		overlay.reveal_all()
		return
	var pages: Array = SECTIONS[section].pages
	if page + 1 < pages.size():
		page += 1
		_show_page()
		return
	overlay.hide_box()
	if cam_rig != null:
		cam_rig.input_frozen = false
	_grace = 0.35
	if SECTIONS[section].has("objective"):
		playing = true
		overlay.set_playing(true)
		if SECTIONS[section].has("coach"):
			overlay.set_hint(String(SECTIONS[section].coach))
	elif section + 1 < SECTIONS.size():
		_next_section()
	else:



		_fading = true
		overlay.fade( func(): finished.emit(), 0.6)

func _next_section() -> void :
	_fading = true
	overlay.fade( func():
		_fading = false
		_enter_section(section + 1))

func _on_section_done(_id: String, _ms: int) -> void :
	if not playing:
		return
	playing = false
	overlay.set_checks(overlay.checks_count())

	var t: = get_tree().create_timer(0.7)
	t.timeout.connect(_next_section)

func _process(delta: float) -> void :
	if _grace > 0.0:
		_grace = maxf(_grace - delta, 0.0)


	if control_hud != null and is_instance_valid(control_hud):
		control_hud.visible = not ((overlay != null and overlay.box_visible()) or _fading)



	if not _fading and section >= 0 and SECTIONS[section].has("objective"):
		if Input.is_action_just_pressed("tut_restart"):
			_restart_section()
			return
		if Input.is_action_just_pressed("tut_skip"):
			_skip_section()
			return
	if overlay == null or not overlay.box_visible() or _fading:
		return


	var click: = Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT)
	var click_edge: = click and not _mouse_was_down
	_mouse_was_down = click


	var bksp: = Input.is_key_pressed(KEY_BACKSPACE)
	var bksp_edge: = bksp and not _bksp_was_down
	_bksp_was_down = bksp
	if Input.is_action_just_pressed("ui_accept")\
	or Input.is_action_just_pressed("jump") or click_edge:
		UiStyle.sfx("press")
		_advance_page()
	elif Input.is_action_just_pressed("dive") or bksp_edge:
		_back_page()

func _back_page() -> void :
	if _fading or not overlay.box_visible() or page <= 0:
		return
	if overlay.typing():
		overlay.reveal_all()
		return
	UiStyle.sfx("press")
	page -= 1
	_show_page()

const NET_KEEP_Z: = 0.7

func _physics_process(delta: float) -> void :
	for body in _extras:
		if is_instance_valid(body):
			body.puppet_tick(delta)
	if _serve_miss_hold > 0.0:
		_serve_miss_hold -= delta
	_mark_tick()
	_confine_player()
	_action_tick()

var _action_cur: Array = ["", "", ""]




func _current_action() -> Array:
	var nm: = String(SECTIONS[section].name)
	if nm == "rally":
		var ph: = 0
		if runner != null and runner.objective != null:
			var v: Variant = runner.objective.get("rally_phase")
			if v != null:
				ph = int(v)
		if ph <= 0:
			return ["bump", "contact", ""]
		elif ph == 1:
			return ["jump", "jump", "then spike"]
		return ["spike", "contact", "in the air"]
	if nm == "serving":
		var tossing: = runner != null and runner.ball != null and runner.ball.serve_held
		if runner != null and runner.player != null and runner.player.serve_charge_ui:
			tossing = true
		if tossing:
			return ["toss", "contact", "hold to charge"]

		return ["spike", "contact", "in the air", "bump", "contact", "on the ground"]
	if nm == "camera":


		var zoom_ctx: = "" if InputPrompts.using_gamepad() else "or scroll"
		return ["camera", "camera_toggle", "change mode", "zoom", "camera_zoom", zoom_ctx]
	var a: Array = SECTION_ACTION.get(nm, ["", "", ""])
	return [String(a[0]), String(a[1]), String(a[2]) if a.size() > 2 else ""]

func _action_tick() -> void :
	if not playing or overlay == null:
		return
	var want: = _current_action()
	if want != _action_cur:
		_action_cur = want
		if want.size() >= 6:
			overlay.set_action_pair(String(want[0]), String(want[1]), String(want[2]), 
				String(want[3]), String(want[4]), String(want[5]))
		else:
			overlay.set_action_prompt(String(want[0]), String(want[1]), String(want[2]))

	var act: = String(want[1])
	if act != "" and InputMap.has_action(act) and Input.is_action_just_pressed(act):
		overlay.pulse_action()





func _confine_player() -> void :
	if runner == null or runner.player == null or not is_instance_valid(runner.player):
		return
	var p: Player = runner.player
	if p.global_position.z < NET_KEEP_Z:
		p.global_position.z = NET_KEEP_Z
		if p.velocity.z < 0.0:
			p.velocity.z = 0.0



func _make_arrow() -> void :
	_arrow = MeshInstance3D.new()
	var quad: = QuadMesh.new()
	quad.size = Vector2(0.7, 1.0)
	var mat: = ShaderMaterial.new()
	mat.shader = ARROW_SHADER
	mat.render_priority = 11
	mat.set_shader_parameter("tint", Color(MARK_COLOR.r, MARK_COLOR.g, MARK_COLOR.b, 1.0))
	mat.set_shader_parameter("edge", Color(MARK_COLOR.r, MARK_COLOR.g, MARK_COLOR.b, 0.94).darkened(0.88))
	quad.material = mat
	_arrow.mesh = quad
	_arrow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	runner.get_parent().add_child(_arrow)
	_arrow.visible = false

func _mark_tick() -> void :
	if _serve_area != null and runner.player != null:


		var p: = runner.player
		var half_l: float = runner.ball.court_half_l


		var depth: = p.global_position.z * float(p.team_side)
		var front: float = SERVE_AREA.ZONE_FRONT
		var back: float = front - SERVE_AREA.ZONE_DEPTH
		var side_m: float = SERVE_AREA.ZONE_SIDE
		var inside: bool = depth > half_l - front and depth < half_l - back and absf(p.global_position.x - runner.ball.court_center_x) < runner.ball.court_half_w + side_m and not Rules.serve_foot_fault(absf(p.global_position.z), half_l)
		_serve_area.tick(true, float(p.team_side), inside)





		if playing and overlay != null and _serve_miss_hold <= 0.0:
			overlay.set_hint("step inside the glowing box to serve" if not inside\
			else "toss the ball up, then send it over!")
	if _arrow == null or runner.objective == null:
		return
	var target = runner.objective.get(_mark)
	if target is Array:
		target = target[0] if not (target as Array).is_empty() else null
	if target == null or not is_instance_valid(target):
		_arrow.visible = false
		return
	_arrow.visible = true
	_arrow.global_position = (target as Node3D).global_position + Vector3.UP * MARK_HEIGHT


	var col: Color = MARK_COLOR
	if runner.aim_zone_live:
		col = DrillRunner.MARKER_GREEN if runner.aim_zone_lit else DrillRunner.MARKER_RED
	var amat: = (_arrow.mesh as QuadMesh).material as ShaderMaterial
	amat.set_shader_parameter("tint", Color(col.r, col.g, col.b, 1.0))
	amat.set_shader_parameter("edge", Color(col.r, col.g, col.b, 0.94).darkened(0.88))

func _clear_mark() -> void :
	_mark = ""
	if _arrow != null and is_instance_valid(_arrow):
		_arrow.queue_free()
	_arrow = null
	if _serve_area != null and is_instance_valid(_serve_area):
		_serve_area.queue_free()
	_serve_area = null



func _spawn_extras(s: Dictionary) -> void :
	var parent: = runner.get_parent()
	for i in s.get("mine", []):
		var b: = DrillObjective.make_puppet(parent, FORMATION[i], 1, 100 + i)
		_extras.append(b)
	for i in s.get("far", []):
		var spot: Vector3 = FORMATION[i]
		var b: = DrillObjective.make_puppet(parent, Vector3(spot.x, 0.0, - spot.z), -1, 200 + i)
		_extras.append(b)

func _clear_extras() -> void :
	for body in _extras:
		if is_instance_valid(body):
			body.queue_free()
	_extras.clear()

func teardown() -> void :
	DrillObjective.practice_dress = false
	if control_hud != null and is_instance_valid(control_hud):
		control_hud.visible = true
	_clear_extras()
	_clear_mark()
	if runner != null:
		if runner.completed.is_connected(_on_section_done):
			runner.completed.disconnect(_on_section_done)
		if _on_progress.is_valid() and runner.progress_changed.is_connected(_on_progress):
			runner.progress_changed.disconnect(_on_progress)
		if _on_instruction.is_valid() and runner.instruction_changed.is_connected(_on_instruction):
			runner.instruction_changed.disconnect(_on_instruction)
		if _on_feedback.is_valid() and runner.feedback.is_connected(_on_feedback):
			runner.feedback.disconnect(_on_feedback)
	if overlay != null and is_instance_valid(overlay):
		overlay.queue_free()
	overlay = null
