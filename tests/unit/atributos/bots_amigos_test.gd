extends GdUnitTestSuite
## The friends' bots carry the same athlete card in every sport
## (game/core/bots_amigos.gd).

const FRIENDS := preload("res://game/core/bots_amigos.gd")
const ATTR := preload("res://game/core/atributos_atleta.gd")
const VOLLEYBALL := preload("res://game/volleyball/catalog.gd")
const FUTEBOL := preload("res://game/soccer/regras_futebol.gd")

func test_every_friend_of_the_catalog_has_a_known_style() -> void:
	var styles: Dictionary = ATTR.tuning().get("estilos", {})
	for name in VOLLEYBALL.BOTS:
		assert_bool(FRIENDS.is_friend(name)).override_failure_message(name).is_true()
		assert_bool(styles.has(FRIENDS.card(name).estilo)).override_failure_message(name).is_true()

func test_futebol_uses_the_same_styles() -> void:
	for name in FRIENDS.STYLES:
		assert_str(String(FUTEBOL.BOTS[name])).is_equal(FRIENDS.STYLES[name])

func test_friend_card_has_no_specialties_like_every_bot() -> void:
	assert_bool(FRIENDS.card("Luis").has("especialidades")).is_false()
	assert_str(FRIENDS.card("Ninguém").estilo).is_equal("equilibrado")

func test_tall_luis_saltador_reaches_more_than_short_anderson() -> void:
	# Arrange / Act: body from the catalog (Luis tall, Anderson short) + style.
	var luis := FRIENDS.stats("Luis")
	var anderson := FRIENDS.stats("Anderson")
	# Assert
	assert_float(luis.alcance).is_greater(anderson.alcance)
	assert_float(anderson.velocidade).is_greater(luis.velocidade)
