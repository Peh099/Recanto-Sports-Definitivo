extends GdUnitTestSuite
## Integration tests for the sports' sounds: only basketball plays the
## recorded sounds (game/basketball/audio, game/sfx packs); volleyball,
## tennis, golf, football and pool play their own (game/audio/sfx, made by
## tools/audio/gerar_sfx.py); the opening film's voice lands where its name slams in.

const FILM := preload("res://game/ui/recanto/film_intro.gd")
## The scripts of each sport that is not basketball.
const SPORT_SCRIPTS := [
	"res://game/volleyball/match_view.gd",
	"res://game/tennis/tennis.gd",
	"res://game/golf/golfe.gd",
	"res://game/soccer/soccer.gd",
	"res://game/billiards/billiards.gd",
]
## Where recorded sounds live: basketball's own and the bought/free packs.
const RECORDED := ["res://game/basketball/audio/", "res://game/sfx/"]
const OWN_SOUNDS := "res://game/audio/sfx/"

func _sound_paths(source: String) -> Array:
	var found: Array = []
	var pattern := RegEx.create_from_string("res://[^\"]+\\.(wav|ogg|mp3)")
	for m in pattern.search_all(source):
		found.append(m.get_string())
	return found

func test_sports_other_than_basketball_play_no_recorded_sound() -> void:
	for path in SPORT_SCRIPTS:
		# Arrange
		var source := FileAccess.get_file_as_string(path)
		# Act
		var sounds := _sound_paths(source)
		# Assert: every sound is one of the game's own, and it exists.
		assert_array(sounds).override_failure_message("%s has no sounds" % path).is_not_empty()
		for sound in sounds:
			for recorded in RECORDED:
				assert_bool(String(sound).begins_with(recorded)) \
					.override_failure_message("%s plays a recorded sound: %s" % [path, sound]).is_false()
			assert_bool(String(sound).begins_with(OWN_SOUNDS)).override_failure_message(sound).is_true()
			assert_bool(ResourceLoader.exists(sound)).override_failure_message("missing " + sound).is_true()

func test_title_boom_sound_exists() -> void:
	# Assert
	assert_bool(ResourceLoader.exists(FILM.TITLE_BOOM)).is_true()
	assert_bool(ResourceLoader.exists(FILM.VIDEO)).is_true()

func test_name_slams_on_the_voice_after_the_film_ends() -> void:
	# Assert: the card comes in at the film's end, and there is time for the
	# logo's spin and the drop before the first "dan".
	assert_float(FILM.VOICE_HIT_AT - FILM.TITLE_AT).is_greater_equal(FILM.SLAM_LEAD)

func test_voice_in_the_film_mix_is_where_the_name_slams() -> void:
	# Arrange: the mix tool places the first "dan" at HIT_AT.
	var source := FileAccess.get_file_as_string("res://tools/cinema/mixar_intro_definitiva.py")
	var found := RegEx.create_from_string("(?m)^HIT_AT = ([0-9.]+)").search(source)
	# Assert
	assert_object(found).is_not_null()
	assert_float(found.get_string(1).to_float()).is_equal_approx(FILM.VOICE_HIT_AT, 0.001)

func test_title_card_comes_in_at_the_film_cut() -> void:
	# Arrange: the mix tool cuts the film on HOLD_FRAME (24 fps).
	var source := FileAccess.get_file_as_string("res://tools/cinema/mixar_intro_definitiva.py")
	var found := RegEx.create_from_string("(?m)^HOLD_FRAME = ([0-9]+)").search(source)
	# Assert: the card comes in on the cut, not on a later frame of the video.
	assert_object(found).is_not_null()
	assert_float(found.get_string(1).to_int() / 24.0).is_equal_approx(FILM.TITLE_AT, 0.001)
