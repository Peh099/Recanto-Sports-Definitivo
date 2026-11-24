extends GdUnitTestSuite
## Unit tests for the gamepad standard of every sport and changing buttons
## (game/core/teclas_esportes.gd). Choices live in memory only.

const KEYS := preload("res://game/core/teclas_esportes.gd")
const MAIN := {"basquete": ["arremessar", "passar"], "volei": ["tocar", "mergulhar"], "futebol": ["chutar", "passar"], "sinuca": ["tacar", "recusar"], "golfe": ["tacada"]}

func before_test() -> void:
	KEYS.use_store(KEYS.make_store())

func after_test() -> void:
	KEYS.use_store(null)

func _b(button: int) -> Dictionary:
	return {"t": "joyb", "c": button}

func _t(axis: int) -> Dictionary:
	return {"t": "joya", "c": axis}

func test_main_action_is_x_second_is_b_and_run_is_rt_in_every_pad_sport() -> void:
	for sport in KEYS.PAD_SPORTS:
		var pad := KEYS.pad_defaults(sport)
		assert_bool(KEYS.same_bind(pad[MAIN[sport][0]], _b(JOY_BUTTON_X))).override_failure_message(sport).is_true()
		# Golf: one action (the swing), no running.
		if MAIN[sport].size() > 1:
			assert_bool(KEYS.same_bind(pad[MAIN[sport][1]], _b(JOY_BUTTON_B))).override_failure_message(sport).is_true()
		if sport == "sinuca":
			assert_bool(KEYS.same_bind(pad.precisao, _t(JOY_AXIS_TRIGGER_LEFT))).is_true()
			assert_bool(KEYS.same_bind(pad.giz, _b(JOY_BUTTON_Y))).is_true()
			assert_bool(KEYS.same_bind(pad.confirmar, _b(JOY_BUTTON_A))).is_true()
		elif sport != "golfe":
			assert_bool(KEYS.same_bind(pad.correr, _t(JOY_AXIS_TRIGGER_RIGHT))).override_failure_message(sport).is_true()

func test_jump_is_a_and_the_special_move_is_lt() -> void:
	assert_bool(KEYS.same_bind(KEYS.pad_defaults("basquete").pular, _b(JOY_BUTTON_A))).is_true()
	assert_bool(KEYS.same_bind(KEYS.pad_defaults("volei").pular, _b(JOY_BUTTON_A))).is_true()
	assert_bool(KEYS.same_bind(KEYS.pad_defaults("basquete").cipo, _t(JOY_AXIS_TRIGGER_LEFT))).is_true()
	assert_bool(KEYS.same_bind(KEYS.pad_defaults("volei").lado, _t(JOY_AXIS_TRIGGER_LEFT))).is_true()
	assert_bool(KEYS.same_bind(KEYS.pad_defaults("futebol").carrinho, _t(JOY_AXIS_TRIGGER_LEFT))).is_true()

func test_no_sport_has_two_commands_on_one_button_and_start_is_free() -> void:
	for sport in KEYS.PAD_SPORTS:
		var seen: Array = []
		for bind in KEYS.pad_defaults(sport).values():
			var id := "%s:%d" % [bind.t, int(bind.c)]
			assert_bool(id in seen).override_failure_message("%s repete %s" % [sport, id]).is_false()
			assert_bool(KEYS.same_bind(bind, _b(JOY_BUTTON_START))).is_false()
			seen.append(id)

func test_moves_and_tennis_have_no_gamepad_button() -> void:
	assert_bool(KEYS.pad_command("futebol", "frente")).is_false()
	assert_bool(KEYS.pad_command("tenis", "topspin")).is_false()
	assert_bool(KEYS.pad_defaults("tenis").is_empty()).is_true()

func test_a_taken_button_swaps_the_two_commands() -> void:
	# Act: futebol carrinho goes to X (chutar's button).
	var swapped := KEYS.change_pad("futebol", "carrinho", _b(JOY_BUTTON_X))
	# Assert
	assert_str(swapped).is_equal("chutar")
	assert_str(KEYS.pad_key("futebol", "carrinho")).is_equal("X")
	assert_str(KEYS.pad_key("futebol", "chutar")).is_equal("LT")
	assert_str(KEYS.pad_key("basquete", "arremessar")).is_equal("X")

func test_reset_brings_back_keys_and_buttons() -> void:
	KEYS.change_pad("volei", "levantar", _b(JOY_BUTTON_RIGHT_STICK))
	KEYS.change("volei", "levantar", {"t": "key", "c": KEY_G})
	KEYS.reset("volei")
	assert_str(KEYS.pad_key("volei", "levantar")).is_equal("Y")
	assert_str(KEYS.key("volei", "levantar")).is_equal("E")

func test_start_and_damaged_saved_buttons_are_dropped() -> void:
	var saved := {"chutar": _b(JOY_BUTTON_START), "passar": {"t": "joyb", "c": "lixo"}, "frente": _b(JOY_BUTTON_Y), "trocar": _b(JOY_BUTTON_RIGHT_SHOULDER)}
	var pad := KEYS.merged_pad("futebol", saved)
	assert_str(KEYS.label(pad.chutar)).is_equal("X")
	assert_str(KEYS.label(pad.passar)).is_equal("B")
	assert_bool(pad.has("frente")).is_false()
	assert_str(KEYS.label(pad.trocar)).is_equal("RB")

func test_start_cannot_be_bound_and_a_trigger_pull_can() -> void:
	var start := InputEventJoypadButton.new()
	start.button_index = JOY_BUTTON_START
	start.pressed = true
	assert_bool(KEYS.pad_bind_from_event(start).is_empty()).is_true()
	var trigger := InputEventJoypadMotion.new()
	trigger.axis = JOY_AXIS_TRIGGER_LEFT
	trigger.axis_value = 0.9
	assert_bool(KEYS.same_bind(KEYS.pad_bind_from_event(trigger), _t(JOY_AXIS_TRIGGER_LEFT))).is_true()

func test_pause_is_esc_or_start_and_not_b() -> void:
	var start := InputEventJoypadButton.new()
	start.button_index = JOY_BUTTON_START
	start.pressed = true
	var b := InputEventJoypadButton.new()
	b.button_index = JOY_BUTTON_B
	b.pressed = true
	var esc := InputEventKey.new()
	esc.physical_keycode = KEY_ESCAPE
	esc.pressed = true
	assert_bool(KEYS.is_pause(start)).is_true()
	assert_bool(KEYS.is_pause(esc)).is_true()
	assert_bool(KEYS.is_pause(b)).is_false()

func test_gamepad_hints_show_buttons() -> void:
	assert_str(KEYS.fill_with("futebol", "{mover} mover · {chutar} chutar · {correr} correr", true)).is_equal("Analógico esq. mover · X chutar · RT correr")
	assert_str(KEYS.fill_with("futebol", "{chutar} chutar", false)).is_equal("Mouse esq. chutar")

func test_gamepad_press_events_match_their_command() -> void:
	var x := InputEventJoypadButton.new()
	x.button_index = JOY_BUTTON_X
	x.pressed = true
	assert_bool(KEYS.pressed("volei", "tocar", x)).is_true()
	assert_bool(KEYS.pressed("volei", "levantar", x)).is_false()
	# Tennis keeps its own gamepad setup.
	assert_bool(KEYS.pressed("tenis", "topspin", x)).is_false()
