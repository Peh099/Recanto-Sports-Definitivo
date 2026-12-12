extends GdUnitTestSuite
## Volleyball trail color by touch and hard-spike impact (2026-12-12):
## flight.gd trail_for / Trail picks the trail style of each touch,
## ball_trail.gd tint_for maps it to rastro.cores, and the very hard spike
## (impacto.muito_forte) is the one that flattens a blocker (match.gd
## _block_contact). Values: game/data/volei.json rastro and impacto.

const FLIGHT := preload("res://game/volleyball/sim/flight.gd")
const TRAIL_RIBBON := preload("res://game/volleyball/ball_trail.gd")
const TUNING := preload("res://game/volleyball/sim/tuning.gd")
const KIND := preload("res://game/volleyball/sim/flight.gd").Kind
const TRAIL := preload("res://game/volleyball/sim/flight.gd").Trail
const FROM := Vector3(0.0, 3.0, 2.0)
const TARGET := Vector3(1.0, 0.0, -5.0)

func _hard() -> float:
	return float(TUNING.get_section("impacto").forte)

func _very_hard() -> float:
	return float(TUNING.get_section("impacto").muito_forte)

func test_each_touch_kind_has_its_own_trail() -> void:
	assert_int(FLIGHT.trail_for(KIND.BUMP, 0.8)).is_equal(TRAIL.PASS)
	assert_int(FLIGHT.trail_for(KIND.SET, 0.8)).is_equal(TRAIL.SET)
	assert_int(FLIGHT.trail_for(KIND.DUMP, 0.8)).is_equal(TRAIL.DUMP)
	assert_int(FLIGHT.trail_for(KIND.BLOCK, 0.8)).is_equal(TRAIL.BLOCK)
	assert_int(FLIGHT.trail_for(KIND.SPIKE, 0.5, {"floater": true})).is_equal(TRAIL.FLOAT)
	assert_int(FLIGHT.trail_for(KIND.SPIKE, 1.3, {"finesse": true})).is_equal(TRAIL.DUMP)

func test_spike_trail_steps_up_at_the_hard_and_very_hard_thresholds() -> void:
	# Boundaries: forte is exclusive, muito_forte inclusive.
	assert_int(FLIGHT.trail_for(KIND.SPIKE, _hard())).is_equal(TRAIL.SPIKE)
	assert_int(FLIGHT.trail_for(KIND.SPIKE, _hard() + 0.01)).is_equal(TRAIL.STRONG)
	assert_int(FLIGHT.trail_for(KIND.SPIKE, _very_hard() - 0.01)).is_equal(TRAIL.STRONG)
	assert_int(FLIGHT.trail_for(KIND.SPIKE, _very_hard())).is_equal(TRAIL.HUGE)

func test_driven_serve_follows_the_spike_rule() -> void:
	assert_int(FLIGHT.trail_for(KIND.SPIKE, 0.6, {"driven": true})).is_equal(TRAIL.SPIKE)
	assert_int(FLIGHT.trail_for(KIND.SPIKE, _very_hard() + 0.1, {"driven": true})).is_equal(TRAIL.HUGE)

func test_launch_and_block_set_the_ball_trail() -> void:
	var ball := FLIGHT.new()
	ball.launch(KIND.SPIKE, FROM, TARGET, _very_hard() + 0.05)
	assert_int(ball.trail).is_equal(TRAIL.HUGE)
	ball.launch(KIND.SET, FROM, Vector3(0.5, 0.0, 3.0), 0.5)
	assert_int(ball.trail).is_equal(TRAIL.SET)
	ball.launch(KIND.SPIKE, FROM, TARGET, 0.7)
	ball.block_deflect(FROM, Vector3(0.0, 0.0, 4.0), 0.0, KIND.SPIKE)
	assert_int(ball.trail).is_equal(TRAIL.BLOCK)

func test_every_trail_style_has_a_distinct_color() -> void:
	var colors: Array = TUNING.get_section("rastro").cores
	assert_int(colors.size()).is_equal(TRAIL.size())
	var seen := {}
	for style in TRAIL.values():
		seen[TRAIL_RIBBON.tint_for(style, colors).to_html(false)] = true
	assert_int(seen.size()).is_equal(TRAIL.size())

func test_unknown_style_falls_back_instead_of_failing() -> void:
	assert_object(TRAIL_RIBBON.tint_for(99, [])).is_equal(TRAIL_RIBBON.FALLBACK)
