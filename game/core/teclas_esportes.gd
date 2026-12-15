extends RefCounted
## Keyboard and mouse commands of every sport, with the same standard on
## all of them and a key each player can change (menu CONTROLES).
##
## The standard: WASD move · Ctrl run · left mouse the main action (shoot,
## hit, kick, topspin) · right mouse the second one (pass, dive or block,
## slice) · Space jump · Shift a special move (vine, sideways, slide tackle,
## slow motion) · E grab, steal or set · Q protect or switch player.
##
## Each sport keeps its own list: changing "Correr" in futebol leaves
## basquete alone. A bind is {"t": "key", "c": physical keycode} or
## {"t": "mouse", "c": mouse button}. Choices are saved in user://teclas_esportes.cfg
## (Store); tests and QA tools swap in a Store without a file (use_store).
## Gamepads are not handled here.

const PATH := "user://teclas_esportes.cfg"
const SPORTS := {"basquete": "BASQUETE", "volei": "VÔLEI", "tenis": "TÊNIS", "futebol": "FUTEBOL", "golfe": "GOLFE"}
const MOVES := ["frente", "tras", "esquerda", "direita"]

## sport -> [[command, label, default key, default gamepad button], ...] in
## menu order. A gamepad bind is {"t": "joyb", "c": button} or {"t": "joya",
## "c": trigger axis}; {} = no button (moves use the left stick; tennis has
## its own gamepad setup, game/tennis/pad_controls.gd).
## The gamepad standard: left stick move · right stick camera/aim · X main
## action · B second action · A jump · RT run · LT special · Y grab/steal/set
## · LB protect/switch · Start pause (fixed) · Back camera.
const COMMANDS := {
	"basquete": [
		["frente", "Mover para frente", {"t": "key", "c": KEY_W}, {}],
		["tras", "Mover para trás", {"t": "key", "c": KEY_S}, {}],
		["esquerda", "Mover para a esquerda", {"t": "key", "c": KEY_A}, {}],
		["direita", "Mover para a direita", {"t": "key", "c": KEY_D}, {}],
		["correr", "Correr", {"t": "key", "c": KEY_CTRL}, {"t": "joya", "c": JOY_AXIS_TRIGGER_RIGHT}],
		["arremessar", "Arremessar", {"t": "mouse", "c": MOUSE_BUTTON_LEFT}, {"t": "joyb", "c": JOY_BUTTON_X}],
		["passar", "Passar ou enterrar", {"t": "mouse", "c": MOUSE_BUTTON_RIGHT}, {"t": "joyb", "c": JOY_BUTTON_B}],
		["pular", "Pular (segure para pular mais alto)", {"t": "key", "c": KEY_SPACE}, {"t": "joyb", "c": JOY_BUTTON_A}],
		["cipo", "Pegar o cipó (Selva)", {"t": "key", "c": KEY_SHIFT}, {"t": "joya", "c": JOY_AXIS_TRIGGER_LEFT}],
		["roubar", "Pegar, receber, roubar ou dar toco", {"t": "key", "c": KEY_E}, {"t": "joyb", "c": JOY_BUTTON_Y}],
		["proteger", "Proteger a bola ou marcar", {"t": "key", "c": KEY_Q}, {"t": "joyb", "c": JOY_BUTTON_LEFT_SHOULDER}],
		["cancelar", "Cancelar arremesso", {"t": "key", "c": KEY_X}, {"t": "joyb", "c": JOY_BUTTON_DPAD_LEFT}],
		["crossover", "Crossover (trocar a mão)", {"t": "key", "c": KEY_C}, {"t": "joyb", "c": JOY_BUTTON_RIGHT_SHOULDER}],
		["pesinho", "Pesinho", {"t": "key", "c": KEY_V}, {"t": "joyb", "c": JOY_BUTTON_DPAD_DOWN}],
		["especial1", "Especial 1 (Basquete Caos: Meteoro / Toco Ímã)", {"t": "key", "c": KEY_Z}, {"t": "joyb", "c": JOY_BUTTON_DPAD_UP}],
		["especial2", "Especial 2 (Basquete Caos: Teleguiado / Relâmpago)", {"t": "key", "c": KEY_R}, {"t": "joyb", "c": JOY_BUTTON_DPAD_RIGHT}],
	],
	"volei": [
		["frente", "Mover para frente", {"t": "key", "c": KEY_W}, {}],
		["tras", "Mover para trás", {"t": "key", "c": KEY_S}, {}],
		["esquerda", "Mover para a esquerda", {"t": "key", "c": KEY_A}, {}],
		["direita", "Mover para a direita", {"t": "key", "c": KEY_D}, {}],
		["correr", "Correr", {"t": "key", "c": KEY_CTRL}, {"t": "joya", "c": JOY_AXIS_TRIGGER_RIGHT}],
		["tocar", "Tocar (segure para carregar)", {"t": "mouse", "c": MOUSE_BUTTON_LEFT}, {"t": "joyb", "c": JOY_BUTTON_X}],
		["mergulhar", "Mergulhar ou bloquear", {"t": "mouse", "c": MOUSE_BUTTON_RIGHT}, {"t": "joyb", "c": JOY_BUTTON_B}],
		["pular", "Pular (segure)", {"t": "key", "c": KEY_SPACE}, {"t": "joyb", "c": JOY_BUTTON_A}],
		["lado", "Andar de lado", {"t": "key", "c": KEY_SHIFT}, {"t": "joya", "c": JOY_AXIS_TRIGGER_LEFT}],
		["levantar", "Levantar", {"t": "key", "c": KEY_E}, {"t": "joyb", "c": JOY_BUTTON_Y}],
		["saque", "Saque rápido", {"t": "key", "c": KEY_R}, {"t": "joyb", "c": JOY_BUTTON_RIGHT_SHOULDER}],
		["superataque", "Superataque (Modo Caos)", {"t": "key", "c": KEY_Z}, {"t": "joyb", "c": JOY_BUTTON_DPAD_UP}],
		["superdefesa", "Superdefesa (Modo Caos)", {"t": "key", "c": KEY_X}, {"t": "joyb", "c": JOY_BUTTON_DPAD_DOWN}],
		["camera", "Trocar câmera", {"t": "key", "c": KEY_C}, {"t": "joyb", "c": JOY_BUTTON_BACK}],
		["zoom", "Zoom da câmera", {"t": "key", "c": KEY_V}, {"t": "joyb", "c": JOY_BUTTON_RIGHT_STICK}],
	],
	"tenis": [
		["frente", "Mover para frente", {"t": "key", "c": KEY_W}, {}],
		["tras", "Mover para trás", {"t": "key", "c": KEY_S}, {}],
		["esquerda", "Mover para a esquerda", {"t": "key", "c": KEY_A}, {}],
		["direita", "Mover para a direita", {"t": "key", "c": KEY_D}, {}],
		["topspin", "Topspin", {"t": "mouse", "c": MOUSE_BUTTON_LEFT}, {}],
		["slice", "Slice", {"t": "mouse", "c": MOUSE_BUTTON_RIGHT}, {}],
		["flat", "Flat", {"t": "key", "c": KEY_L}, {}],
		["lob", "Lob", {"t": "key", "c": KEY_I}, {}],
		["curta", "Curta", {"t": "key", "c": KEY_O}, {}],
		["zone", "Zone", {"t": "key", "c": KEY_E}, {}],
		["especial", "Especial ou cancelar", {"t": "key", "c": KEY_Q}, {}],
		["rolada", "Rolada (trick)", {"t": "key", "c": KEY_SPACE}, {}],
		["lento", "Câmera lenta (Zone Speed)", {"t": "key", "c": KEY_SHIFT}, {}],
	],
	"sinuca": [
		["frente", "Aumentar força / mover branca", {"t":"key","c":KEY_W}, {}],
		["tras", "Reduzir força / mover branca", {"t":"key","c":KEY_S}, {}],
		["esquerda", "Ajustar mira à esquerda", {"t":"key","c":KEY_A}, {}],
		["direita", "Ajustar mira à direita", {"t":"key","c":KEY_D}, {}],
		["tacar", "Carregar e soltar tacada", {"t":"mouse","c":MOUSE_BUTTON_LEFT}, {"t":"joyb","c":JOY_BUTTON_X}],
		["giz", "Passar giz / usar objeto do bar", {"t":"key","c":KEY_E}, {"t":"joyb","c":JOY_BUTTON_Y}],
		["confirmar", "Confirmar branca no D", {"t":"key","c":KEY_SPACE}, {"t":"joyb","c":JOY_BUTTON_A}],
		["precisao", "Mira de precisão", {"t":"key","c":KEY_SHIFT}, {"t":"joya","c":JOY_AXIS_TRIGGER_LEFT}],
		["recusar", "Centralizar efeito / 2ª ação do bar", {"t":"key","c":KEY_Q}, {"t":"joyb","c":JOY_BUTTON_B}],
		["camera", "Trocar câmera", {"t":"key","c":KEY_C}, {"t":"joyb","c":JOY_BUTTON_BACK}],
		["andar", "Alternar caminhada livre", {"t":"key","c":KEY_F}, {"t":"joyb","c":JOY_BUTTON_LEFT_SHOULDER}],
		["aplaudir", "Aplaudir (andando pelo salão)", {"t":"key","c":KEY_1}, {"t":"joyb","c":JOY_BUTTON_DPAD_UP}],
		["bater_taco", "Bater o taco no chão (andando pelo salão)", {"t":"key","c":KEY_2}, {"t":"joyb","c":JOY_BUTTON_DPAD_DOWN}],
	],
	"futebol": [
		["frente", "Mover para frente", {"t": "key", "c": KEY_W}, {}],
		["tras", "Mover para trás", {"t": "key", "c": KEY_S}, {}],
		["esquerda", "Mover para a esquerda", {"t": "key", "c": KEY_A}, {}],
		["direita", "Mover para a direita", {"t": "key", "c": KEY_D}, {}],
		["correr", "Correr", {"t": "key", "c": KEY_CTRL}, {"t": "joya", "c": JOY_AXIS_TRIGGER_RIGHT}],
		["chutar", "Chutar (segure para carregar)", {"t": "mouse", "c": MOUSE_BUTTON_LEFT}, {"t": "joyb", "c": JOY_BUTTON_X}],
		["passar", "Passar", {"t": "mouse", "c": MOUSE_BUTTON_RIGHT}, {"t": "joyb", "c": JOY_BUTTON_B}],
		["carrinho", "Carrinho", {"t": "key", "c": KEY_SHIFT}, {"t": "joya", "c": JOY_AXIS_TRIGGER_LEFT}],
		["trocar", "Trocar de jogador", {"t": "key", "c": KEY_Q}, {"t": "joyb", "c": JOY_BUTTON_LEFT_SHOULDER}],
		["poder1", "Poder 1 (Futebol Caos)", {"t": "key", "c": KEY_1}, {"t": "joyb", "c": JOY_BUTTON_RIGHT_SHOULDER}],
		["poder2", "Poder 2 (Futebol Caos)", {"t": "key", "c": KEY_2}, {"t": "joyb", "c": JOY_BUTTON_Y}],
		["especial", "Especial (Futebol Caos: super chute no gol)", {"t": "key", "c": KEY_E}, {"t": "joyb", "c": JOY_BUTTON_DPAD_UP}],
	],
	# Golf: left/right aim, forward/back are the spin held during the swing.
	"golfe": [
		["frente", "Efeito para frente (topspin)", {"t": "key", "c": KEY_W}, {}],
		["tras", "Efeito para trás (backspin)", {"t": "key", "c": KEY_S}, {}],
		["esquerda", "Mirar à esquerda (no swing: curva)", {"t": "key", "c": KEY_A}, {}],
		["direita", "Mirar à direita (no swing: curva)", {"t": "key", "c": KEY_D}, {}],
		["tacada", "Tacada (3 toques: começa, força, precisão)", {"t": "mouse", "c": MOUSE_BUTTON_LEFT}, {"t": "joyb", "c": JOY_BUTTON_X}],
		["taco_anterior", "Taco anterior", {"t": "key", "c": KEY_Q}, {"t": "joyb", "c": JOY_BUTTON_LEFT_SHOULDER}],
		["taco_proximo", "Próximo taco", {"t": "key", "c": KEY_E}, {"t": "joyb", "c": JOY_BUTTON_RIGHT_SHOULDER}],
		["ver_campo", "Ver o campo", {"t": "key", "c": KEY_SPACE}, {"t": "joyb", "c": JOY_BUTTON_Y}],
		["correr", "Correr pelo mapa (pegar itens)", {"t": "key", "c": KEY_SHIFT}, {"t": "joya", "c": JOY_AXIS_TRIGGER_RIGHT}],
		["especial", "Especial (Golfe Caos: Terremoto)", {"t": "key", "c": KEY_R}, {"t": "joyb", "c": JOY_BUTTON_B}],
		["item", "Item (foguete, ímã, fantasma, canhão, escudo, raio, guerra)", {"t": "key", "c": KEY_F}, {"t": "joyb", "c": JOY_BUTTON_A}],
		["dropar", "Sair da água (volta com +1)", {"t": "key", "c": KEY_G}, {"t": "joyb", "c": JOY_BUTTON_DPAD_DOWN}],
	],
}

## Sports whose matches read the gamepad through this list (tennis keeps
## its own gamepad setup, game/tennis/pad_controls.gd).
const PAD_SPORTS := ["basquete", "volei", "futebol", "sinuca", "golfe"]
## Stick and trigger thresholds.
const STICK_DEAD := 0.25
const TRIGGER_DOWN := 0.4

## The player's choices (sport -> command -> bind) for the keyboard and the
## gamepad, with the file they live in. Tests and QA tools use a Store
## without a file: nothing is written.
class Store:
	var path := ""
	var binds := {}
	var pads := {}

	func save() -> void:
		if path.is_empty():
			return
		var file := ConfigFile.new()
		for sport in binds:
			file.set_value("teclas", sport, binds[sport])
		for sport in pads:
			file.set_value("controle", sport, pads[sport])
		file.save(path)

## A Store with the choices saved in [param path] (the standard keys and
## buttons where nothing is saved); an empty path never reads or writes a file.
static func make_store(path := "") -> Store:
	var result := Store.new()
	result.path = path
	var saved := ConfigFile.new()
	var ok := not path.is_empty() and saved.load(path) == OK
	for sport in COMMANDS:
		result.binds[sport] = merged(sport, saved.get_value("teclas", sport, {}) if ok else {})
		result.pads[sport] = merged_pad(sport, saved.get_value("controle", sport, {}) if ok else {})
	return result

static var _store: Store = null

## The choices in use (the player's file, loaded on first use).
static func store() -> Store:
	if _store == null:
		_store = make_store(PATH)
	return _store

## Replaces the choices in use, e.g. with make_store() (no file) in tests.
static func use_store(other: Store) -> void:
	_store = other


# ------------------------------------------------------------ pure helpers ---
## Default keys of [param sport]: command -> bind.
static func defaults(sport: String) -> Dictionary:
	var result := {}
	for entry in COMMANDS.get(sport, []):
		result[entry[0]] = (entry[2] as Dictionary).duplicate()
	return result

## Default gamepad buttons of [param sport]: command -> bind (commands
## without a button are left out).
static func pad_defaults(sport: String) -> Dictionary:
	var result := {}
	for entry in COMMANDS.get(sport, []):
		if entry.size() > 3 and not (entry[3] as Dictionary).is_empty():
			result[entry[0]] = (entry[3] as Dictionary).duplicate()
	return result

## Whether [param command] of [param sport] can be on a gamepad button.
static func pad_command(sport: String, command: String) -> bool:
	return sport in PAD_SPORTS and command not in MOVES

## Menu label of [param command] in [param sport].
static func command_label(sport: String, command: String) -> String:
	for entry in COMMANDS.get(sport, []):
		if entry[0] == command:
			return entry[1]
	return command

## A bind from a key press or mouse click; {} for anything that cannot be a
## command (Esc, the wheel, a release, a gamepad).
static func bind_from_event(event: InputEvent) -> Dictionary:
	if event is InputEventKey and event.pressed and not event.echo:
		var code: int = event.physical_keycode if event.physical_keycode != KEY_NONE else event.keycode
		if code in [KEY_NONE, KEY_ESCAPE]:
			return {}
		return {"t": "key", "c": code}
	if event is InputEventMouseButton and event.pressed:
		if event.button_index in [MOUSE_BUTTON_LEFT, MOUSE_BUTTON_RIGHT, MOUSE_BUTTON_MIDDLE, MOUSE_BUTTON_XBUTTON1, MOUSE_BUTTON_XBUTTON2]:
			return {"t": "mouse", "c": event.button_index}
	return {}

## A gamepad bind from a button press or a trigger pulled; {} for Start
## (always pause), the sticks and releases.
static func pad_bind_from_event(event: InputEvent) -> Dictionary:
	if event is InputEventJoypadButton and event.pressed:
		if event.button_index == JOY_BUTTON_START:
			return {}
		return {"t": "joyb", "c": event.button_index}
	if event is InputEventJoypadMotion and event.axis in [JOY_AXIS_TRIGGER_LEFT, JOY_AXIS_TRIGGER_RIGHT] and event.axis_value > 0.6:
		return {"t": "joya", "c": event.axis}
	return {}

static func same_bind(a: Dictionary, b: Dictionary) -> bool:
	return not a.is_empty() and String(a.get("t", "")) == String(b.get("t", "")) and int(a.get("c", -1)) == int(b.get("c", -1))

## [param binds] (command -> bind of one sport) with [param command] on
## [param bind]; a command that had that bind takes the old one (swap), so
## two commands never share a key or button.
static func with_bind(binds: Dictionary, command: String, bind: Dictionary) -> Dictionary:
	var result := binds.duplicate(true)
	var old: Dictionary = result.get(command, {})
	for other in result:
		if other != command and same_bind(result[other], bind):
			if old.is_empty():
				result.erase(other)
			else:
				result[other] = old.duplicate()
			break
	result[command] = bind.duplicate()
	return result

## The command a bind would take over from, "" if it is free.
static func taken_by(binds: Dictionary, command: String, bind: Dictionary) -> String:
	for other in binds:
		if other != command and same_bind(binds[other], bind):
			return other
	return ""

## Text of a bind as the player reads it: "Mouse esq.", "Ctrl", "Espaço",
## "E", or a gamepad button: "X", "RT", "LB", "↓".
static func label(bind: Dictionary) -> String:
	var code := int(bind.get("c", 0))
	match String(bind.get("t", "")):
		"mouse":
			return {MOUSE_BUTTON_LEFT: "Mouse esq.", MOUSE_BUTTON_RIGHT: "Mouse dir.", MOUSE_BUTTON_MIDDLE: "Mouse meio",
				MOUSE_BUTTON_XBUTTON1: "Mouse 4", MOUSE_BUTTON_XBUTTON2: "Mouse 5"}.get(code, "Mouse %d" % code)
		"joyb":
			return {JOY_BUTTON_A: "A", JOY_BUTTON_B: "B", JOY_BUTTON_X: "X", JOY_BUTTON_Y: "Y",
				JOY_BUTTON_LEFT_SHOULDER: "LB", JOY_BUTTON_RIGHT_SHOULDER: "RB", JOY_BUTTON_BACK: "Back",
				JOY_BUTTON_START: "Start", JOY_BUTTON_LEFT_STICK: "L3", JOY_BUTTON_RIGHT_STICK: "R3",
				JOY_BUTTON_DPAD_UP: "↑", JOY_BUTTON_DPAD_DOWN: "↓", JOY_BUTTON_DPAD_LEFT: "←",
				JOY_BUTTON_DPAD_RIGHT: "→", JOY_BUTTON_GUIDE: "Guide"}.get(code, "Botão %d" % code)
		"joya":
			return {JOY_AXIS_TRIGGER_LEFT: "LT", JOY_AXIS_TRIGGER_RIGHT: "RT"}.get(code, "Eixo %d" % code)
		"":
			return "—"
	var names := {KEY_SPACE: "Espaço", KEY_CTRL: "Ctrl", KEY_SHIFT: "Shift", KEY_ALT: "Alt", KEY_TAB: "Tab",
		KEY_ENTER: "Enter", KEY_BACKSPACE: "Backspace", KEY_UP: "Seta ↑", KEY_DOWN: "Seta ↓",
		KEY_LEFT: "Seta ←", KEY_RIGHT: "Seta →", KEY_CAPSLOCK: "Caps Lock"}
	if names.has(code):
		return names[code]
	var text := OS.get_keycode_string(code)
	return text if not text.is_empty() else "Tecla %d" % code

## Saved choices of one sport over its defaults (unknown or bad entries are
## dropped, so a damaged file never leaves a command without a key).
static func merged(sport: String, saved: Variant) -> Dictionary:
	var result := defaults(sport)
	if not saved is Dictionary:
		return result
	for command in result.keys():
		var bind: Variant = saved.get(command)
		if bind is Dictionary and String(bind.get("t", "")) in ["key", "mouse"] and (bind.get("c") is int or bind.get("c") is float):
			result = with_bind(result, command, {"t": String(bind.t), "c": int(bind.c)})
	return result

## Same as merged() for the gamepad buttons.
static func merged_pad(sport: String, saved: Variant) -> Dictionary:
	var result := pad_defaults(sport)
	if not saved is Dictionary:
		return result
	for command in saved:
		var bind: Variant = saved[command]
		if pad_command(sport, String(command)) and command_label(sport, String(command)) != String(command) \
				and bind is Dictionary and String(bind.get("t", "")) in ["joyb", "joya"] \
				and (bind.get("c") is int or bind.get("c") is float) and int(bind.c) != JOY_BUTTON_START:
			result = with_bind(result, String(command), {"t": String(bind.t), "c": int(bind.c)})
	return result


# ------------------------------------------------------------- the choices ---
## Every key of [param sport] in use: command -> bind.
static func binds(sport: String) -> Dictionary:
	return store().binds.get(sport, {})

static func bind(sport: String, command: String) -> Dictionary:
	return binds(sport).get(command, {})

## Every gamepad button of [param sport] in use: command -> bind.
static func pad_binds(sport: String) -> Dictionary:
	return store().pads.get(sport, {})

static func pad_bind(sport: String, command: String) -> Dictionary:
	return pad_binds(sport).get(command, {})

## Puts [param command] on [param new_bind] (swapping with the command that
## had it) and saves. Returns the command that was swapped, "" if none.
static func change(sport: String, command: String, new_bind: Dictionary) -> String:
	var current := store()
	var swapped := taken_by(current.binds[sport], command, new_bind)
	current.binds[sport] = with_bind(current.binds[sport], command, new_bind)
	current.save()
	return swapped

## Same as change() for a gamepad button.
static func change_pad(sport: String, command: String, new_bind: Dictionary) -> String:
	var current := store()
	var swapped := taken_by(current.pads[sport], command, new_bind)
	current.pads[sport] = with_bind(current.pads[sport], command, new_bind)
	current.save()
	return swapped

## Back to the standard keys and buttons of [param sport].
static func reset(sport: String) -> void:
	var current := store()
	current.binds[sport] = defaults(sport)
	current.pads[sport] = pad_defaults(sport)
	current.save()


# ------------------------------------------------------------- reading them ---
## Text of the key on [param command]: for hints, "Ctrl", "Mouse esq.".
static func key(sport: String, command: String) -> String:
	return label(bind(sport, command))

## Text of the gamepad button on [param command]: "X", "RT"; "—" if none.
static func pad_key(sport: String, command: String) -> String:
	return label(pad_bind(sport, command))

## The four move keys as one hint: "WASD" when they are the standard ones.
static func move_keys(sport: String) -> String:
	var parts: Array = MOVES.map(func(c): return key(sport, c))
	if parts == ["W", "S", "A", "D"]:
		return "WASD"
	return "/".join(parts)

## Whether the player is on the gamepad now (game/core/input_prompts.gd).
static func using_pad() -> bool:
	var loop := Engine.get_main_loop() as SceneTree
	var prompts := loop.root.get_node_or_null("InputPrompts") if loop != null else null
	return prompts != null and bool(prompts.call("using_gamepad"))

## [param text] with every {command} replaced by its key, {mover} by the
## move keys and {pausa} by Esc: "{correr} correr" -> "Ctrl correr". On the
## gamepad (and
## for sports that read it) the buttons are shown: "RT correr".
static func fill(sport: String, text: String) -> String:
	return fill_with(sport, text, using_pad() and sport in PAD_SPORTS)

static func fill_with(sport: String, text: String, pad: bool) -> String:
	var result := text.replace("{mover}", "Analógico esq." if pad else move_keys(sport))
	result = result.replace("{pausa}", "Start" if pad else "Esc")
	for command in binds(sport):
		var shown := key(sport, command)
		if pad and not pad_bind(sport, command).is_empty():
			shown = pad_key(sport, command)
		result = result.replace("{%s}" % command, shown)
	return result

## Gamepads to read: the connected ones, or device 0 when none is listed
## (nothing is pressed there without a pad; simulated input uses it).
static func _pads() -> Array:
	var pads: Array = Input.get_connected_joypads()
	return pads if not pads.is_empty() else [0]

## Whether a gamepad bind is held on any connected gamepad.
static func pad_held(b: Dictionary) -> bool:
	if b.is_empty():
		return false
	for device in _pads():
		if b.t == "joyb" and Input.is_joy_button_pressed(device, int(b.c)):
			return true
		if b.t == "joya" and Input.get_joy_axis(device, int(b.c)) > TRIGGER_DOWN:
			return true
	return false

## Whether the key, mouse button or gamepad button of [param command] is
## held now.
static func held(sport: String, command: String) -> bool:
	var b := bind(sport, command)
	var down := false
	if not b.is_empty():
		down = Input.is_mouse_button_pressed(int(b.c)) if b.t == "mouse" else Input.is_physical_key_pressed(int(b.c))
	return down or (sport in PAD_SPORTS and pad_held(pad_bind(sport, command)))

## The left stick of the first gamepad pushed past the dead zone (x right,
## y down), or zero.
static func stick(axis_x := JOY_AXIS_LEFT_X, axis_y := JOY_AXIS_LEFT_Y) -> Vector2:
	for device in _pads():
		var value := Vector2(Input.get_joy_axis(device, axis_x), Input.get_joy_axis(device, axis_y))
		if value.length() > STICK_DEAD:
			return value.limit_length(1.0)
	return Vector2.ZERO

## Move of [param sport] from its keys or the left stick: x right, y back
## (screen down).
static func move(sport: String) -> Vector2:
	var keys := Vector2(float(held(sport, "direita")) - float(held(sport, "esquerda")),
		float(held(sport, "tras")) - float(held(sport, "frente")))
	if sport in PAD_SPORTS:
		var pad := stick()
		if pad != Vector2.ZERO:
			return pad
	return keys

## Last value of each trigger (device, axis), so a pull counts once.
static var _triggers := {}

## Whether [param event] presses [param command]: its key, mouse button or
## gamepad button (no echo; a trigger counts when it is pulled past half).
static func pressed(sport: String, command: String, event: InputEvent) -> bool:
	if same_bind(bind_from_event(event), bind(sport, command)):
		return true
	if not sport in PAD_SPORTS:
		return false
	var b := pad_bind(sport, command)
	if b.is_empty():
		return false
	if event is InputEventJoypadButton and b.t == "joyb":
		return event.pressed and event.button_index == int(b.c)
	if event is InputEventJoypadMotion and b.t == "joya" and event.axis == int(b.c):
		var key_id := "%d:%d" % [event.device, event.axis]
		var before := float(_triggers.get(key_id, 0.0))
		_triggers[key_id] = event.axis_value
		return before <= 0.6 and event.axis_value > 0.6
	return false

## Whether [param event] is the key or button of [param command], pressed
## or released (echo excluded).
static func is_command(sport: String, command: String, event: InputEvent) -> bool:
	var b := bind(sport, command)
	if b.is_empty():
		return false
	if event is InputEventKey and not event.echo and b.t == "key":
		var code: int = event.physical_keycode if event.physical_keycode != KEY_NONE else event.keycode
		return code == int(b.c)
	if event is InputEventMouseButton and b.t == "mouse":
		return event.button_index == int(b.c)
	return false

## The pause of every match: Esc on the keyboard or Start on the gamepad
## (B no longer pauses: it is an action in play and "back" in menus).
static func is_pause(event: InputEvent) -> bool:
	if event is InputEventKey and event.pressed and not event.echo:
		return event.physical_keycode == KEY_ESCAPE or event.keycode == KEY_ESCAPE
	return event is InputEventJoypadButton and event.pressed and event.button_index == JOY_BUTTON_START
