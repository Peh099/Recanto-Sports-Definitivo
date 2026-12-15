extends Node
## tv_browser.gd for Linux, where the Godot WRY plugin does not work: the
## system's own WebKitGTK (tv_linux.py, through python3) inside the game's
## window. Needs X11 (or XWayland, Godot's default) and the packages python3-gi
## and gir1.2-webkit2-4.1.

signal told(message: Dictionary)

const PYTHON := "/usr/bin/python3"
const HELPER := "res://game/billiards/tv_linux.py"
const TYPELIBS := ["/usr/lib/x86_64-linux-gnu/girepository-1.0", "/usr/lib64/girepository-1.0", "/usr/lib/girepository-1.0"]

var _pipe: FileAccess
var _pid := -1
var _heard := PackedByteArray()
var _ready_page := false
var _waiting: Array[String] = []
var _pixels := Rect2i()
var _shown := true

static func supported() -> bool:
	return OS.get_name() == "Linux" and DisplayServer.get_name() == "X11" and FileAccess.file_exists(PYTHON) \
		and TYPELIBS.any(func(folder): return FileAccess.file_exists(folder + "/WebKit2-4.1.typelib"))

## Opens [param page] in [param pixels] of the window.
func open_page(page: String, pixels: Rect2i) -> void:
	_pixels = pixels
	var window := DisplayServer.window_get_native_handle(DisplayServer.WINDOW_HANDLE, get_window().get_window_id())
	var args := ["-I", ProjectSettings.globalize_path(HELPER), str(window), page, str(pixels.position.x), str(pixels.position.y), str(pixels.size.x), str(pixels.size.y)]
	var started := OS.execute_with_pipe(PYTHON, args, false)
	if started.is_empty(): return
	_pipe = started.stdio
	_pid = started.pid

func place(pixels: Rect2i) -> void:
	if pixels == _pixels: return
	_pixels = pixels
	_order({"place": [pixels.position.x, pixels.position.y, pixels.size.x, pixels.size.y]})

func shown(on: bool) -> void:
	if on == _shown: return
	_shown = on
	_order({"shown": on})

## A click on the player never takes the keyboard from the game here.
func release_focus() -> void:
	pass

## Nothing is kept: closing the player erases it.
func forget() -> void:
	pass

func send(command: String, args: Array = []) -> void:
	var script := "window.tv&&tv.%s(%s)" % [command, ",".join(args.map(func(value): return JSON.stringify(value)))]
	if _ready_page: _order({"js": script})
	else: _waiting.append(script)

func _order(order: Dictionary) -> void:
	if _pipe == null: return
	_pipe.store_string(JSON.stringify(order) + "\n")
	_pipe.flush()

func _process(_dt: float) -> void:
	if _pid < 0: return
	if not OS.is_process_running(_pid):
		_pid = -1
		told.emit({"t": "sem_conexao"})
		return
	while true:
		var piece := _pipe.get_buffer(4096)
		if piece.is_empty(): break
		_heard.append_array(piece)
	while _heard.has(10):
		var end := _heard.find(10)
		var message: Variant = JSON.parse_string(_heard.slice(0, end).get_string_from_utf8())
		_heard = _heard.slice(end + 1)
		if not message is Dictionary or not message.get("t") is String: continue
		if message.t == "api":
			_ready_page = true
			for script in _waiting: _order({"js": script})
			_waiting.clear()
		told.emit(message)
		if _pid < 0: return

func _exit_tree() -> void:
	if _pipe != null: _pipe.close()
	if _pid >= 0: OS.kill(_pid)
	_pid = -1
