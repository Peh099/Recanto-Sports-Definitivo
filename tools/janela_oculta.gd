extends RefCounted
## Keeps the window of the capture tools (tools/captura_*.gd, varredura_*.gd)
## from taking the keyboard focus, so it does not interrupt what you type.
##
## They need a real window to render their images: --headless does not draw,
## and a minimized window stops drawing too. GNOME also puts a window placed
## off screen back on it. To keep the window off your screen entirely, run the
## tools through tools/rodar_oculto.sh, which uses a virtual display (Xvfb)
## when it is installed.
##
## Call hide_window() first thing in a tool's _initialize().

static func hide_window() -> void:
	if DisplayServer.get_name() == "headless":
		return
	DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_NO_FOCUS, true)
