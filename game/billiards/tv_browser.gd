extends CanvasLayer
## The web browser that shows YouTube's own player, opened on the project's
## page (github.com/Peh099/recanto-tv). The only file that knows the Godot WRY
## plugin: another browser only has to keep these functions and the signal, as
## tv_linux.gd does where the plugin does not work.
##
## The browser is a system window on top of the game, so nothing of the game
## can cover the player, as YouTube's rules ask. Nothing is downloaded.

## What the page says: {t: api | pronto | estado | tempo | erro | ...}.
signal told(message: Dictionary)

const LINUX := preload("res://game/billiards/tv_linux.gd")
const PAGE := "https://peh099.github.io/recanto-tv/"

var _web: Control
var _linux: Node
var _ready_page := false
var _waiting: Array[String] = []

## Whether this computer can show the player inside the game.
static func supported() -> bool:
	return LINUX.supported() or OS.get_name() == "Windows" and DisplayServer.get_name() != "headless" and ClassDB.class_exists("WebView")

## Opens the page in [param pixels] of the window.
func open(pixels: Rect2i) -> void:
	if LINUX.supported():
		_linux = LINUX.new()
		_linux.told.connect(func(message): told.emit(message))
		add_child(_linux)
		_linux.open_page(PAGE, pixels)
		return
	_web = ClassDB.instantiate("WebView")
	_web.set("full_window_size", false)
	_web.set("autoplay", true)
	_web.set("devtools", false)
	_web.set("focused_when_created", false)
	_web.set("forward_input_events", false)
	_web.set("data_directory", "user://tv_navegador")
	_web.set("url", PAGE)
	_web.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_web.connect("ipc_message", _on_message)
	place(pixels)
	add_child(_web)

## The plugin takes the node's position and size as window pixels, without the
## game's stretch, so this layer is laid out in pixels.
func place(pixels: Rect2i) -> void:
	if _linux != null: _linux.place(pixels)
	if _web == null or Rect2i(_web.position, _web.size) == pixels: return
	_web.position = pixels.position
	_web.size = pixels.size

func shown(on: bool) -> void:
	if _linux != null: _linux.shown(on)
	if _web != null and _web.visible != on: _web.visible = on

## Gives the keyboard back to the game.
func release_focus() -> void:
	if _web != null and _web.is_inside_tree(): _web.call("focus_parent")

## Erases the cookies and everything else YouTube kept on this computer.
func forget() -> void:
	if _web != null and _web.is_inside_tree(): _web.call("clear_all_browsing_data")

## Runs window.tv.[param command] with [param args] (numbers or text) there.
func send(command: String, args: Array = []) -> void:
	if _linux != null:
		_linux.send(command, args)
		return
	var script := "window.tv&&tv.%s(%s)" % [command, ",".join(args.map(func(value): return JSON.stringify(value)))]
	if _ready_page: _web.call("eval", script)
	else: _waiting.append(script)

func _on_message(text: String) -> void:
	var message: Variant = JSON.parse_string(text)
	if not message is Dictionary or not message.get("t") is String: return
	if message.t == "api":
		_ready_page = true
		for script in _waiting: _web.call("eval", script)
		_waiting.clear()
		release_focus()
	told.emit(message)
