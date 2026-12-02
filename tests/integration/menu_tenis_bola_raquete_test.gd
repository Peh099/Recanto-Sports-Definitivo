extends GdUnitTestSuite
## Integration test for the forehand of the tennis page (game/ui/recanto/
## atleta_no_fundo.gd with poses_menu.gd): over whole loops the ball never
## goes through the racket (its head or its handle), and it does meet the
## strings at the hit.

const FIGURE := preload("res://game/ui/recanto/atleta_no_fundo.gd")
const POSES := preload("res://game/ui/recanto/poses_menu.gd")
const DT := 1.0 / 60.0
## Loops of the forehand to play.
const LOOPS := 3
## sports_props.tennis_racket in racket units: the head's ring (centre and
## outer radius, strings on z = 0) and the handle with its throat (a rod
## along y, radius HANDLE_RADIUS, from HANDLE_FROM to HANDLE_TO).
const HEAD_CENTRE_Y := 0.48
const HEAD_RADIUS := 0.325
const HANDLE_RADIUS := 0.04
const HANDLE_FROM := -0.11
const HANDLE_TO := 0.245
## How far off the strings (m) the ball may be at the hit.
const HIT_GAP := 0.02

func _play_loops(figure: Node) -> Dictionary:
	var through := []
	var closest_at_hit := INF
	var last_side := 0.0
	var steps := int(ceil(FIGURE.FOREHAND_PERIOD * LOOPS / DT))
	for i in steps:
		figure._process(DT)
		var racket: Node3D = figure.get("_prop")
		var ball: MeshInstance3D = figure.get("_tennis_ball")
		var actor: Node3D = figure.get("_actor")
		var u := fposmod(float(figure.get("_time")) / FIGURE.FOREHAND_PERIOD, 1.0)
		if absf(u - FIGURE.BALL_HIT) < 0.02:
			var live: Array = POSES.strings_hit(racket, actor, FIGURE.TENNIS_BALL_RADIUS)
			closest_at_hit = minf(closest_at_hit, (actor.to_local(ball.global_position) - live[0]).length())
		if not ball.visible:
			last_side = 0.0
			continue
		var scale := racket.global_basis.get_scale().x
		var local := racket.to_local(ball.global_position)
		var r := FIGURE.TENNIS_BALL_RADIUS / scale
		var in_ring := Vector2(local.x, local.y - HEAD_CENTRE_Y).length() < HEAD_RADIUS + r
		var in_head := in_ring and absf(local.z) < r
		var in_handle := Vector2(local.x, local.z).length() < HANDLE_RADIUS + r \
			and local.y > HANDLE_FROM - r and local.y < HANDLE_TO + r
		var side := signf(local.z) if in_ring else 0.0
		var crossed := last_side != 0.0 and side != 0.0 and side != last_side
		last_side = side
		if in_head or in_handle or crossed:
			through.append(snappedf(u, 0.001))
	return {"through": through, "closest_at_hit": closest_at_hit}

func test_the_ball_never_goes_through_the_racket_and_meets_the_strings() -> void:
	# Arrange
	var figure: Node = auto_free(FIGURE.new())
	add_child(figure)
	figure.show_sport("tenis")
	# Act
	var result := _play_loops(figure)
	# Assert
	assert_array(result.through).override_failure_message("ball through the racket at phases %s" % str(result.through)).is_empty()
	assert_float(float(result.closest_at_hit)).is_less(HIT_GAP)
