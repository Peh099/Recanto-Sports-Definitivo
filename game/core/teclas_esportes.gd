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
const SPORTS := {"basquete": "BASQUETE", "volei": "VÔLEI", "tenis": "TÊNIS", "futebol": "FUTEBOL"}
const MOVES := ["frente", "tras", "esquerda", "direita"]

## sport -> [[command, label, default bind], ...] in menu order.
const COMMANDS := {
	"basquete": [
		["frente", "Mover para frente", {"t": "key", "c": KEY_W}],
		["tras", "Mover para trás", {"t": "key", "c": KEY_S}],
		["esquerda", "Mover para a esquerda", {"t": "key", "c": KEY_A}],
		["direita", "Mover para a direita", {"t": "key", "c": KEY_D}],
		["correr", "Correr", {"t": "key", "c": KEY_CTRL}],
		["arremessar", "Arremessar", {"t": "mouse", "c": MOUSE_BUTTON_LEFT}],
		["passar", "Passar ou enterrar", {"t": "mouse", "c": MOUSE_BUTTON_RIGHT}],
		["pular", "Pular", {"t": "key", "c": KEY_SPACE}],
		["cipo", "Pegar o cipó (Selva)", {"t": "key", "c": KEY_SHIFT}],
		["roubar", "Pegar, receber, roubar ou dar toco", {"t": "key", "c": KEY_E}],
		["proteger", "Proteger a bola ou marcar", {"t": "key", "c": KEY_Q}],
		["cancelar", "Cancelar arremesso", {"t": "key", "c": KEY_X}],
		["crossover", "Crossover (trocar a mão)", {"t": "key", "c": KEY_C}],
		["pesinho", "Pesinho", {"t": "key", "c": KEY_V}],
	],
	"volei": [
		["frente", "Mover para frente", {"t": "key", "c": KEY_W}],
		["tras", "Mover para trás", {"t": "key", "c": KEY_S}],
		["esquerda", "Mover para a esquerda", {"t": "key", "c": KEY_A}],
		["direita", "Mover para a direita", {"t": "key", "c": KEY_D}],
		["correr", "Correr", {"t": "key", "c": KEY_CTRL}],
		["tocar", "Tocar (segure para carregar)", {"t": "mouse", "c": MOUSE_BUTTON_LEFT}],
		["mergulhar", "Mergulhar ou bloquear", {"t": "mouse", "c": MOUSE_BUTTON_RIGHT}],
		["pular", "Pular (segure)", {"t": "key", "c": KEY_SPACE}],
		["lado", "Andar de lado", {"t": "key", "c": KEY_SHIFT}],
		["levantar", "Levantar", {"t": "key", "c": KEY_E}],
		["saque", "Saque rápido", {"t": "key", "c": KEY_R}],
		["superataque", "Superataque (Modo Caos)", {"t": "key", "c": KEY_Z}],
		["superdefesa", "Superdefesa (Modo Caos)", {"t": "key", "c": KEY_X}],
		["camera", "Trocar câmera", {"t": "key", "c": KEY_C}],
		["zoom", "Zoom da câmera", {"t": "key", "c": KEY_V}],
	],
	"tenis": [
		["frente", "Mover para frente", {"t": "key", "c": KEY_W}],
		["tras", "Mover para trás", {"t": "key", "c": KEY_S}],
		["esquerda", "Mover para a esquerda", {"t": "key", "c": KEY_A}],
		["direita", "Mover para a direita", {"t": "key", "c": KEY_D}],
		["topspin", "Topspin", {"t": "mouse", "c": MOUSE_BUTTON_LEFT}],
		["slice", "Slice", {"t": "mouse", "c": MOUSE_BUTTON_RIGHT}],
		["flat", "Flat", {"t": "key", "c": KEY_L}],
		["lob", "Lob", {"t": "key", "c": KEY_I}],
		["curta", "Curta", {"t": "key", "c": KEY_O}],
		["zone", "Zone", {"t": "key", "c": KEY_E}],
		["especial", "Especial ou cancelar", {"t": "key", "c": KEY_Q}],
		["rolada", "Rolada (trick)", {"t": "key", "c": KEY_SPACE}],
		["lento", "Câmera lenta (Zone Speed)", {"t": "key", "c": KEY_SHIFT}],
	],
	"futebol": [
		["frente", "Mover para frente", {"t": "key", "c": KEY_W}],
		["tras", "Mover para trás", {"t": "key", "c": KEY_S}],
		["esquerda", "Mover para a esquerda", {"t": "key", "c": KEY_A}],
		["direita", "Mover para a direita", {"t": "key", "c": KEY_D}],
		["correr", "Correr", {"t": "key", "c": KEY_CTRL}],
		["chutar", "Chutar (segure para carregar)", {"t": "mouse", "c": MOUSE_BUTTON_LEFT}],
		["passar", "Passar", {"t": "mouse", "c": MOUSE_BUTTON_RIGHT}],
		["carrinho", "Carrinho", {"t": "key", "c": KEY_SHIFT}],
		["trocar", "Trocar de jogador", {"t": "key", "c": KEY_Q}],
	],
}

## The player's choices (sport -> command -> bind), with the file they live
## in. Tests and QA tools use a Store without a file: nothing is written.
class Store:
	var path := ""
	var binds := {}

	func save() -> void:
		if path.is_empty():
			return
		var file := ConfigFile.new()
		for sport in binds:
			file.set_value("teclas", sport, binds[sport])
		file.save(path)

## A Store with the choices saved in [param path] (the standard keys where
## nothing is saved); an empty path never reads or writes a file.
static func make_store(path := "") -> Store:
	var result := Store.new()
	result.path = path
	var saved := ConfigFile.new()
	var ok := not path.is_empty() and saved.load(path) == OK
	for sport in COMMANDS:
		result.binds[sport] = merged(sport, saved.get_value("teclas", sport, {}) if ok else {})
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
## Default binds of [param sport]: command -> bind.
static func defaults(sport: String) -> Dictionary:
	var result := {}
	for entry in COMMANDS.get(sport, []):
		result[entry[0]] = (entry[2] as Dictionary).duplicate()
	return result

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

static func same_bind(a: Dictionary, b: Dictionary) -> bool:
	return not a.is_empty() and String(a.get("t", "")) == String(b.get("t", "")) and int(a.get("c", -1)) == int(b.get("c", -1))

## [param binds] (command -> bind of one sport) with [param command] on
## [param bind]; a command that had that bind takes the old one (swap), so
## two commands never share a key.
static func with_bind(binds: Dictionary, command: String, bind: Dictionary) -> Dictionary:
	var result := binds.duplicate(true)
	var old: Dictionary = result.get(command, {})
	for other in result:
		if other != command and same_bind(result[other], bind):
			result[other] = old.duplicate()
	result[command] = bind.duplicate()
	return result

## The command a bind would take over from, "" if it is free.
static func taken_by(binds: Dictionary, command: String, bind: Dictionary) -> String:
	for other in binds:
		if other != command and same_bind(binds[other], bind):
			return other
	return ""

## Text of a bind as the player reads it: "Mouse esq.", "Ctrl", "Espaço", "E".
static func label(bind: Dictionary) -> String:
	var code := int(bind.get("c", 0))
	if bind.get("t", "") == "mouse":
		return {MOUSE_BUTTON_LEFT: "Mouse esq.", MOUSE_BUTTON_RIGHT: "Mouse dir.", MOUSE_BUTTON_MIDDLE: "Mouse meio",
			MOUSE_BUTTON_XBUTTON1: "Mouse 4", MOUSE_BUTTON_XBUTTON2: "Mouse 5"}.get(code, "Mouse %d" % code)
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


# ------------------------------------------------------------- the choices ---
## Every bind of [param sport] in use: command -> bind.
static func binds(sport: String) -> Dictionary:
	return store().binds.get(sport, {})

static func bind(sport: String, command: String) -> Dictionary:
	return binds(sport).get(command, {})

## Puts [param command] on [param new_bind] (swapping with the command that
## had it) and saves. Returns the command that was swapped, "" if none.
static func change(sport: String, command: String, new_bind: Dictionary) -> String:
	var current := store()
	var swapped := taken_by(current.binds[sport], command, new_bind)
	current.binds[sport] = with_bind(current.binds[sport], command, new_bind)
	current.save()
	return swapped

## Back to the standard keys of [param sport].
static func reset(sport: String) -> void:
	var current := store()
	current.binds[sport] = defaults(sport)
	current.save()


# ------------------------------------------------------------- reading them ---
## Text of the key on [param command]: for hints, "Ctrl", "Mouse esq.".
static func key(sport: String, command: String) -> String:
	return label(bind(sport, command))

## The four move keys as one hint: "WASD" when they are the standard ones.
static func move_keys(sport: String) -> String:
	var parts: Array = MOVES.map(func(c): return key(sport, c))
	if parts == ["W", "S", "A", "D"]:
		return "WASD"
	return "/".join(parts)

## [param text] with every {command} replaced by its key, and {mover} by
## the move keys: "{correr} correr" -> "Ctrl correr".
static func fill(sport: String, text: String) -> String:
	var result := text.replace("{mover}", move_keys(sport))
	for command in binds(sport):
		result = result.replace("{%s}" % command, key(sport, command))
	return result

## Whether the key or button of [param command] is held now.
static func held(sport: String, command: String) -> bool:
	var b := bind(sport, command)
	if b.is_empty():
		return false
	if b.t == "mouse":
		return Input.is_mouse_button_pressed(int(b.c))
	return Input.is_physical_key_pressed(int(b.c))

## Move of [param sport] from its keys: x right, y back (screen down).
static func move(sport: String) -> Vector2:
	return Vector2(float(held(sport, "direita")) - float(held(sport, "esquerda")),
		float(held(sport, "tras")) - float(held(sport, "frente")))

## Whether [param event] presses [param command] (no echo).
static func pressed(sport: String, command: String, event: InputEvent) -> bool:
	var b := bind_from_event(event)
	return same_bind(b, bind(sport, command))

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
