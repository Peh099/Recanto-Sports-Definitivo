extends GdUnitTestSuite
## Unit tests for the keyboard standard of every sport and changing keys
## (game/core/teclas_esportes.gd). Saving is off: no file is read or written.

const KEYS := preload("res://game/core/teclas_esportes.gd")
const LEFT := {"t": "mouse", "c": MOUSE_BUTTON_LEFT}
const RIGHT := {"t": "mouse", "c": MOUSE_BUTTON_RIGHT}

## The main and second action of each sport (left and right mouse).
const MAIN := {"basquete": ["arremessar", "passar"], "volei": ["tocar", "mergulhar"], "tenis": ["topspin", "slice"], "futebol": ["chutar", "passar"], "golfe": ["tacada"]}

func before_test() -> void:
	# Choices in memory only: the player's file is never read or written.
	KEYS.use_store(KEYS.make_store())

func after_test() -> void:
	KEYS.use_store(null)

func _key(code: int) -> Dictionary:
	return {"t": "key", "c": code}

func test_every_sport_moves_with_wasd_and_has_main_actions_on_the_mouse() -> void:
	for sport in KEYS.SPORTS:
		var d := KEYS.defaults(sport)
		assert_bool(KEYS.same_bind(d.frente, _key(KEY_W)) and KEYS.same_bind(d.tras, _key(KEY_S))).is_true()
		assert_bool(KEYS.same_bind(d.esquerda, _key(KEY_A)) and KEYS.same_bind(d.direita, _key(KEY_D))).is_true()
		assert_bool(KEYS.same_bind(d[MAIN[sport][0]], LEFT)).override_failure_message(sport + " principal").is_true()
		# Golf has one action (the swing): no second one on the right button.
		if MAIN[sport].size() > 1:
			assert_bool(KEYS.same_bind(d[MAIN[sport][1]], RIGHT)).override_failure_message(sport + " secundária").is_true()

func test_run_is_ctrl_and_shift_is_the_special_move_wherever_they_exist() -> void:
	for sport in ["basquete", "volei", "futebol"]:
		assert_bool(KEYS.same_bind(KEYS.defaults(sport).correr, _key(KEY_CTRL))).is_true()
	assert_bool(KEYS.same_bind(KEYS.defaults("futebol").carrinho, _key(KEY_SHIFT))).is_true()
	assert_bool(KEYS.same_bind(KEYS.defaults("volei").lado, _key(KEY_SHIFT))).is_true()
	assert_bool(KEYS.same_bind(KEYS.defaults("basquete").cipo, _key(KEY_SHIFT))).is_true()

func test_no_sport_has_two_commands_on_the_same_key_by_default() -> void:
	for sport in KEYS.SPORTS:
		var seen: Array = []
		for bind in KEYS.defaults(sport).values():
			var id := "%s:%d" % [bind.t, int(bind.c)]
			assert_bool(id in seen).override_failure_message("%s repete %s" % [sport, id]).is_false()
			seen.append(id)

func test_a_taken_key_swaps_the_two_commands() -> void:
	# Arrange: futebol standard, chutar on the left mouse, carrinho on Shift.
	var binds := KEYS.defaults("futebol")
	# Act: carrinho goes to the left mouse.
	var result := KEYS.with_bind(binds, "carrinho", LEFT)
	# Assert: chutar took Shift.
	assert_bool(KEYS.same_bind(result.carrinho, LEFT)).is_true()
	assert_bool(KEYS.same_bind(result.chutar, _key(KEY_SHIFT))).is_true()
	assert_str(KEYS.taken_by(binds, "carrinho", LEFT)).is_equal("chutar")

func test_changing_one_sport_leaves_the_others_alone() -> void:
	var swapped := KEYS.change("futebol", "correr", _key(KEY_F))
	assert_str(swapped).is_equal("")
	assert_str(KEYS.key("futebol", "correr")).is_equal("F")
	assert_str(KEYS.key("basquete", "correr")).is_equal("Ctrl")
	KEYS.reset("futebol")
	assert_str(KEYS.key("futebol", "correr")).is_equal("Ctrl")

func test_saved_choices_over_defaults_drop_damaged_entries() -> void:
	var saved := {"chutar": {"t": "key", "c": KEY_K}, "passar": "lixo", "voar": {"t": "key", "c": KEY_P}, "trocar": {"t": "joystick", "c": 3}}
	var result := KEYS.merged("futebol", saved)
	assert_bool(KEYS.same_bind(result.chutar, _key(KEY_K))).is_true()
	assert_bool(KEYS.same_bind(result.passar, RIGHT)).is_true()
	assert_bool(KEYS.same_bind(result.trocar, _key(KEY_Q))).is_true()
	assert_bool(result.has("voar")).is_false()

func test_keys_and_clicks_become_binds_but_escape_and_the_wheel_do_not() -> void:
	var key := InputEventKey.new()
	key.physical_keycode = KEY_G
	key.pressed = true
	assert_bool(KEYS.same_bind(KEYS.bind_from_event(key), _key(KEY_G))).is_true()
	var click := InputEventMouseButton.new()
	click.button_index = MOUSE_BUTTON_RIGHT
	click.pressed = true
	assert_bool(KEYS.same_bind(KEYS.bind_from_event(click), RIGHT)).is_true()
	var escape := InputEventKey.new()
	escape.physical_keycode = KEY_ESCAPE
	escape.pressed = true
	assert_bool(KEYS.bind_from_event(escape).is_empty()).is_true()
	var wheel := InputEventMouseButton.new()
	wheel.button_index = MOUSE_BUTTON_WHEEL_UP
	wheel.pressed = true
	assert_bool(KEYS.bind_from_event(wheel).is_empty()).is_true()

func test_hints_show_the_keys_in_use() -> void:
	assert_str(KEYS.fill("futebol", "{mover} mover · {chutar} chutar · {carrinho} carrinho")).is_equal("WASD mover · Mouse esq. chutar · Shift carrinho")
	KEYS.change("futebol", "carrinho", _key(KEY_SPACE))
	assert_str(KEYS.fill("futebol", "{carrinho} carrinho")).is_equal("Espaço carrinho")

func test_events_are_matched_to_their_command() -> void:
	var click := InputEventMouseButton.new()
	click.button_index = MOUSE_BUTTON_LEFT
	click.pressed = true
	assert_bool(KEYS.pressed("tenis", "topspin", click)).is_true()
	assert_bool(KEYS.pressed("tenis", "slice", click)).is_false()
	click.pressed = false
	assert_bool(KEYS.is_command("tenis", "topspin", click)).is_true()
