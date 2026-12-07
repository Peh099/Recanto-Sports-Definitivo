extends GdUnitTestSuite
## Sport backgrounds and cards (docs/identidade-visual, "Fundos de quadra"):
## every sport has its arena shot from the game and the data to draw the
## player's avatar in it (game/data/fundos_esportes.json,
## game/ui/recanto/atleta_no_fundo.gd), and the charge meters keep the HUD's
## state colors (game/ui/recanto/medidor_arco.gd).

const FIGURE := preload("res://game/ui/recanto/atleta_no_fundo.gd")
const METER := preload("res://game/ui/recanto/medidor_arco.gd")
const VISUAL := preload("res://game/ui/recanto/recanto_theme.gd")
const CHOICES := preload("res://game/ui/recanto/choice_buttons.gd")
const SPORTS := ["basquete", "tenis", "volei", "futebol", "sinuca", "golfe"]
const OBJECTS := ["bola_basquete", "raquete", "bola_volei", "bola_futebol", "taco_sinuca", "taco_golfe"]

func _vec(value: Variant) -> Vector3:
	var a: Array = value
	return Vector3(float(a[0]), float(a[1]), float(a[2]))

func test_every_sport_has_its_arena_shot_from_the_game() -> void:
	for sport in SPORTS:
		# Act
		var art := FIGURE.background(sport)
		# Assert
		assert_object(art).override_failure_message("sem fundo: %s" % sport).is_not_null()
		assert_str(String(FIGURE.data()[sport].imagem)).contains("res://game/ui/recanto/fundos/")

func test_the_avatar_stands_in_front_of_the_camera_on_the_right_third() -> void:
	for sport in SPORTS:
		# Arrange
		var info: Dictionary = FIGURE.data()[sport]
		var camera := _vec(info.camera)
		var target := _vec(info.alvo)
		var stand := _vec(info.atleta)
		# Act
		var sight := Vector3(target.x - camera.x, 0, target.z - camera.z).normalized()
		var to_stand := Vector3(stand.x - camera.x, 0, stand.z - camera.z)
		var right := sight.cross(Vector3.UP)
		# Assert: ahead of the camera, about 3.3 m, to the right of the sight.
		assert_float(to_stand.dot(sight)).override_failure_message(sport).is_greater(2.0)
		assert_float(to_stand.length()).override_failure_message(sport).is_between(3.6, 4.4)
		assert_float(to_stand.dot(right)).override_failure_message(sport).is_greater(0.3)

func test_each_sport_has_its_own_object() -> void:
	var seen := {}
	for sport in SPORTS:
		var kind := String(FIGURE.data()[sport].objeto)
		assert_bool(kind in OBJECTS).override_failure_message("%s: %s" % [sport, kind]).is_true()
		seen[kind] = true
	assert_int(seen.size()).is_equal(SPORTS.size())

func test_the_meter_is_yellow_charging_mint_in_the_band_and_coral_past_it() -> void:
	# Arrange
	var meter: Control = auto_free(METER.new())
	# Act / Assert
	meter.display_arc(0.2, 0.4, 0.5)
	assert_object(meter.tint()).is_equal(VISUAL.YELLOW)
	meter.display_arc(0.45, 0.4, 0.5)
	assert_object(meter.tint()).is_equal(VISUAL.MINT)
	meter.display_arc(0.7, 0.4, 0.5)
	assert_object(meter.tint()).is_equal(VISUAL.CORAL)
	meter.display_bar(1.0)
	assert_object(meter.tint()).is_equal(VISUAL.MINT)

func test_button_preserves_taller_min_size_and_explicit_mint_border() -> void:
	for accent in [VISUAL.CORAL, VISUAL.MINT]:
		var card: Button = auto_free(Button.new())
		card.custom_minimum_size = Vector2(118, 158)
		VISUAL.button(card, "secondary", accent, false)
		assert_vector(card.custom_minimum_size).is_equal(Vector2(118, 158))
		var normal := card.get_theme_stylebox("normal") as StyleBoxFlat
		assert_object(normal).is_not_null()
		assert_object(normal.border_color).is_equal(Color(accent, 0.45))

func test_choice_options_each_use_a_distinct_color() -> void:
	var group: CHOICES.Options = auto_free(CHOICES.Options.new())
	group.configure(["Terraço Neon", "Jardim Murado", "Terminal Neon", "Praia do Pôr do Sol"], "")
	var fills: Array[Color] = []
	for i in 4:
		group.select(i)
		var normal := group.option(i).get_theme_stylebox("normal") as StyleBoxFlat
		assert_object(normal).is_not_null()
		assert_bool(normal.bg_color in fills).is_false()
		fills.append(normal.bg_color)
	assert_object(fills[0]).is_equal(VISUAL.MINT)
	assert_object(fills[1]).is_equal(VISUAL.CORAL)
