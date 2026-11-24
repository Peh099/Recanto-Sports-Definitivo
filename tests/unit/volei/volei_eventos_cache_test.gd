extends GdUnitTestSuite
const WEATHER := preload("res://game/volleyball/venues/chaos_weather.gd")
const HAZARDS := preload("res://game/volleyball/venues/chaos_hazards.gd")

func test_weather_reuses_nodes_and_clears_expired_effects() -> void:
	var weather := WEATHER.new()
	add_child(weather)
	weather.prepare(4.5, 9.0)
	var count := weather.get_child_count()
	for event in ["rain", "wind", "tornado", "spikes"]:
		for side in [-1.0, 1.0]:
			weather.start(event, side, 4.5, 9.0)
			var id := weather._effect.get_instance_id()
			weather._process(7.0)
			assert_str(weather.kind).is_empty()
			assert_bool(weather._effect.visible).is_false()
			for system in weather._systems:
				assert_bool(system.emitting).is_false()
			weather.start(event, side, 4.5, 9.0)
			assert_int(weather._effect.get_instance_id()).is_equal(id)
			assert_int(weather.get_child_count()).is_equal(count)
			weather.stop()
	weather.free()

func test_wave_and_lightning_reuse_the_prepared_meshes() -> void:
	var hazards := HAZARDS.new()
	add_child(hazards)
	var mesh := hazards._wave_body.mesh
	hazards.start_wave(1.0, 4.5, 9.0)
	assert_object(hazards._wave_body.mesh).is_same(mesh)
	hazards.start_wave(-1.0, 4.5, 9.0)
	assert_object(hazards._wave_body.mesh).is_same(mesh)
	var weather = hazards.weather
	weather.prepare(4.5, 9.0)
	weather.start("rain", 1.0, 4.5, 9.0)
	var bolts: Array = weather._bolts.duplicate()
	for beat in [1, 2, 3]:
		weather._elapsed = beat * weather.LIGHTNING_EVERY + 0.01
		weather._update_rain(1.0)
		assert_object(weather._bolt.mesh).is_same(bolts[beat])
	hazards.free()
