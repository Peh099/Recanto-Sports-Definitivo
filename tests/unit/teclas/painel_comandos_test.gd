extends GdUnitTestSuite
## Unit tests for the command card (game/ui/painel_comandos.gd): what each
## row and callout points at, the key-cap text and the F1 keyboard layout.
## Choices live in memory only; the card is never added to the tree.

const KEYS := preload("res://game/core/teclas_esportes.gd")
const PAINEL := preload("res://game/ui/painel_comandos.gd")

var _card: PainelComandos

func before_test() -> void:
	KEYS.use_store(KEYS.make_store())
	_card = auto_free(PAINEL.new())
	_card.sport = "basquete"

func after_test() -> void:
	KEYS.use_store(null)

func test_a_command_points_at_its_key_and_follows_a_change() -> void:
	assert_dict(_card._bind_of("arremessar", false)).is_equal({"t": "mouse", "c": MOUSE_BUTTON_LEFT})
	KEYS.change("basquete", "arremessar", {"t": "key", "c": KEY_G})
	assert_dict(_card._bind_of("arremessar", false)).is_equal({"t": "key", "c": KEY_G})

func test_fixed_keys_and_mouse_buttons() -> void:
	assert_dict(_card._bind_of("tecla:F1", false)).is_equal({"t": "key", "c": KEY_F1})
	assert_dict(_card._bind_of("tecla:Space", false)).is_equal({"t": "key", "c": KEY_SPACE})
	assert_dict(_card._bind_of("mouse:2", false)).is_equal({"t": "mouse", "c": MOUSE_BUTTON_RIGHT})
	assert_dict(_card._bind_of("esc", false)).is_equal({"t": "key", "c": KEY_ESCAPE})

func test_tokens_and_the_gamepad() -> void:
	assert_dict(_card._bind_of("mover", false)).is_equal({"t": "mover"})
	assert_dict(_card._bind_of("roda", false)).is_equal({"t": "roda"})
	assert_dict(_card._bind_of("esc", true)).is_equal({"t": "joyb", "c": JOY_BUTTON_START})
	assert_dict(_card._bind_of("arremessar", true)).is_equal({"t": "joyb", "c": JOY_BUTTON_X})

func test_key_caps_read_the_same_on_any_system_language() -> void:
	assert_str(PAINEL._cap_text(KEY_SHIFT)).is_equal("SHIFT")
	assert_str(PAINEL._cap_text(KEY_SPACE)).is_equal("ESPAÇO")
	assert_str(PAINEL._cap_text(KEY_ESCAPE)).is_equal("ESC")
	assert_str(PAINEL._cap_text(KEY_E)).is_equal("E")

func test_default_tabs_list_every_command_but_the_moves() -> void:
	for sport in KEYS.COMMANDS:
		var items: Array = PAINEL.default_tabs(sport)[0].items
		assert_int(items.size()).override_failure_message(sport).is_equal(KEYS.COMMANDS[sport].size() - KEYS.MOVES.size() + 1)
		for item in items:
			assert_bool(String(item[0]) in KEYS.MOVES).override_failure_message(sport).is_false()

func test_every_default_key_has_a_place_on_the_drawn_keyboard() -> void:
	var board: Control = auto_free(PAINEL.Teclado.new())
	for sport in KEYS.COMMANDS:
		for entry in KEYS.COMMANDS[sport]:
			var bind: Dictionary = entry[2]
			if bind.t == "key":
				assert_bool(board._rects.has(int(bind.c))).override_failure_message("%s %s" % [sport, entry[0]]).is_true()

func test_callouts_never_overlap_on_one_level() -> void:
	var board: Control = auto_free(PAINEL.Teclado.new())
	var calls := []
	for code in [KEY_Q, KEY_W, KEY_E, KEY_R, KEY_1, KEY_2, KEY_ESCAPE]:
		calls.append([code, "UM RÓTULO BEM COMPRIDO", Color.WHITE])
	board.show_keys({}, calls)
	var rects: Array = board._calls.map(func(c): return c.rect)
	for i in rects.size():
		for j in range(i + 1, rects.size()):
			assert_bool((rects[i] as Rect2).intersects(rects[j])).is_false()
