extends SceneTree
## Exploration with a simulated gamepad: walks the menus with the D-pad and A
## (and B to go back) and prints, at each step, which control has the focus.
## Diagnostic only: it fails nothing.
##
##   godot --path . --resolution 1600x900 -s res://tools/explorar_controle_menus.gd -- <pasta> <passos...>
## Steps: up down left right a b x y lb rb start, or "shot:<nome>", "wait".

var _out := ""

func _initialize() -> void:
	load("res://tools/janela_oculta.gd").hide_window()
	var args := OS.get_cmdline_user_args()
	_out = args[0] if args.size() > 0 else OS.get_environment("TEMP")
	DirAccess.make_dir_recursive_absolute(_out)
	_run.call_deferred(args.slice(1))

func _wait(seconds: float) -> void:
	await create_timer(seconds, true, false, true).timeout
	await RenderingServer.frame_post_draw

const BUTTONS := {"a": JOY_BUTTON_A, "b": JOY_BUTTON_B, "x": JOY_BUTTON_X, "y": JOY_BUTTON_Y,
	"up": JOY_BUTTON_DPAD_UP, "down": JOY_BUTTON_DPAD_DOWN, "left": JOY_BUTTON_DPAD_LEFT,
	"right": JOY_BUTTON_DPAD_RIGHT, "lb": JOY_BUTTON_LEFT_SHOULDER, "rb": JOY_BUTTON_RIGHT_SHOULDER,
	"start": JOY_BUTTON_START}

func _press(button: JoyButton) -> void:
	for down in [true, false]:
		var event := InputEventJoypadButton.new()
		event.device = 0
		event.button_index = button
		event.pressed = down
		Input.parse_input_event(event)
		await _wait(0.12)

func _focus_text() -> String:
	var focus := root.gui_get_focus_owner()
	if focus == null:
		return "<sem foco>"
	var text := ""
	if focus is Button:
		text = (focus as Button).text
	if text.is_empty():
		for label in focus.find_children("*", "Label", true, false):
			text = (label as Label).text
			break
	return "%s \"%s\" (%s)" % [focus.get_class(), text.replace("\n", " ").left(40), focus.name]

func _run(steps: Array) -> void:
	change_scene_to_file("res://game/ui/menu.tscn")
	await _wait(2.5)
	print("inicio: ", _focus_text())
	for step in steps:
		var s := String(step)
		if s.begins_with("shot:"):
			root.get_texture().get_image().save_png(_out.path_join(s.trim_prefix("shot:") + ".png"))
			continue
		if s == "wait":
			await _wait(1.0)
			continue
		await _press(BUTTONS[s])
		await _wait(0.5)
		print("%-6s -> %s" % [s, _focus_text()])
	quit(0)
