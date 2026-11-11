extends RefCounted
## SDL/Godot standard mapping, with per-device overrides for generic pads.
const DEFAULTS := [JOY_BUTTON_B, JOY_BUTTON_A, JOY_BUTTON_X, JOY_BUTTON_Y, -1, JOY_BUTTON_RIGHT_SHOULDER, JOY_BUTTON_LEFT_SHOULDER, JOY_BUTTON_RIGHT_STICK, -1]
var deadzone: float = 0.2
var axis_x := JOY_AXIS_LEFT_X
var axis_y := JOY_AXIS_LEFT_Y
var vibration := true
var config := ConfigFile.new()

func _init() -> void:
	config.load("user://tennis_controls.cfg")
	deadzone = clampf(float(config.get_value("general", "deadzone", 0.2)), 0.08, 0.5)
	axis_x = int(config.get_value("general", "axis_x", JOY_AXIS_LEFT_X))
	axis_y = int(config.get_value("general", "axis_y", JOY_AXIS_LEFT_Y))
	vibration = bool(config.get_value("general", "vibration", true))

func key(device: int) -> String:
	var guid := Input.get_joy_guid(device)
	return guid if not guid.is_empty() else Input.get_joy_name(device)

func binding(device: int, action: int) -> int:
	return binding_for_guid(key(device), action)

func binding_for_guid(guid: String, action: int) -> int:
	return int(config.get_value(guid, str(action), DEFAULTS[action]))

func action_for(device: int, button: int) -> int:
	if binding(device, 6) == button:
		return 6
	for action in range(8):
		if binding(device, action) == button:
			return action
	return -1

func slow_button_for_guid(guid: String) -> int:
	var button := binding_for_guid(guid, 8)
	return -1 if button in [binding_for_guid(guid, 5), binding_for_guid(guid, 6)] else button

func set_binding(device: int, action: int, button: int) -> void:
	set_binding_for_guid(key(device), action, button)
	save()

func set_binding_for_guid(guid: String, action: int, button: int) -> void:
	var old := binding_for_guid(guid, action)
	for other in range(9):
		if other != action and binding_for_guid(guid, other) == button:
			config.set_value(guid, str(other), old)
	config.set_value(guid, str(action), button)

func save() -> void:
	config.set_value("general", "deadzone", deadzone)
	config.set_value("general", "axis_x", axis_x)
	config.set_value("general", "axis_y", axis_y)
	config.set_value("general", "vibration", vibration)
	config.save("user://tennis_controls.cfg")

func reset(device: int) -> void:
	if config.has_section(key(device)):
		config.erase_section(key(device))
	save()

func analog(raw: Vector2) -> Vector2:
	var length := raw.length()
	if length <= deadzone:
		return Vector2.ZERO
	return raw.normalized() * clampf((length - deadzone) / (1.0 - deadzone), 0.0, 1.0)

func move(device: int) -> Vector2:
	return analog(Vector2(Input.get_joy_axis(device, axis_x), Input.get_joy_axis(device, axis_y)))

func label(device: int, button: int) -> String:
	if button < 0:
		return "não atribuído"
	var name := Input.get_joy_name(device).to_lower()
	var face := ["A", "B", "X", "Y"]
	if "playstation" in name or "dual" in name or "ps4" in name or "ps5" in name:
		face = ["Cruz", "Círculo", "Quadrado", "Triângulo"]
	elif "nintendo" in name or "switch" in name:
		face = ["B (baixo)", "A (direita)", "Y (esquerda)", "X (cima)"]
	if button <= 3:
		return face[button]
	return {JOY_BUTTON_LEFT_SHOULDER:"LB / L1 / L", JOY_BUTTON_RIGHT_SHOULDER:"RB / R1 / R", JOY_BUTTON_RIGHT_STICK:"Clique analógico direito", JOY_BUTTON_START:"Start / Options / +"}.get(button, "Botão %d" % button)

func rumble(device: int, strength: float = 0.2) -> void:
	if vibration and device >= 0:
		Input.start_joy_vibration(device, strength * 0.4, strength, 0.12)
