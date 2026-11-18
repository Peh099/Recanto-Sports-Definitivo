extends GdUnitTestSuite

const FX := preload("res://game/volleyball/volley_fx.gd")

func test_replay_ignores_text_and_clears_live_messages() -> void:
	var fx := FX.new()
	add_child(fx)
	fx.text(Vector3.ZERO, "perfeito", Color.WHITE)
	assert_int(fx.get_child_count()).is_equal(1)
	fx.clear_feedback()
	assert_int(fx.get_child_count()).is_equal(0)
	fx.replay_active = true
	fx.text(Vector3.ZERO, "rápido", Color.WHITE)
	fx.effect_log = [{"t": 1.0, "name": "text", "args": [Vector3.ZERO, "toco", Color.WHITE]}]
	fx.replay(0.0, 2.0)
	assert_int(fx.get_child_count()).is_equal(0)
	fx.free()

func test_live_feedback_deduplicates_and_caps_messages() -> void:
	var fx := FX.new()
	add_child(fx)
	for message in ["perfeito", "rápido", "toco"]:
		fx._last_text_at = -10000
		fx.text(Vector3.ZERO, message, Color.WHITE)
	assert_int(fx.get_child_count()).is_equal(2)
	fx.text(Vector3.ZERO, "toco", Color.WHITE)
	assert_int(fx.get_child_count()).is_equal(2)
	fx.free()
