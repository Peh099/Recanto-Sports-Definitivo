extends GdUnitTestSuite
## Integration tests for the sports' sounds: only basketball plays the
## recorded sounds (game/basketball/audio, game/sfx packs); volleyball,
## tennis, golf, football and pool play their own (game/audio/sfx, made by
## tools/audio/gerar_sfx.py); the opening film's cues land on its plays and cuts.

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

func test_every_film_cue_sound_exists() -> void:
	# Act
	var cues := FILM.cue_times()
	# Assert
	for cue in cues:
		assert_bool(ResourceLoader.exists(String(cue[1]))).override_failure_message("missing " + String(cue[1])).is_true()
	assert_bool(ResourceLoader.exists(FILM.TITLE_BOOM)).is_true()

func test_film_cues_are_in_time_order_and_before_the_title() -> void:
	# Act
	var cues := FILM.cue_times()
	# Assert
	for i in range(1, cues.size()):
		assert_float(float(cues[i][0])).is_greater_equal(float(cues[i - 1][0]))
	assert_float(float(cues[-1][0])).is_less(FILM.TITLE_AT)

func test_a_whoosh_peaks_on_every_cut_between_sports() -> void:
	# Arrange
	var cues := FILM.cue_times()
	var peaks: Array = []
	for cue in cues:
		if String(cue[1]) == FILM.WHOOSH:
			peaks.append(float(cue[0]) + FILM.WHOOSH_PEAK)
	# Assert: one per cut (5 cuts between 6 sports), each on its cut.
	assert_int(peaks.size()).is_equal(FILM.SPORTS.size() - 1)
	for cut in range(1, FILM.SPORTS.size()):
		assert_float(float(peaks[cut - 1])).is_equal_approx(cut * FILM.CUT_FRAMES / FILM.FILM_FPS, 0.001)
