extends GdUnitTestSuite
## Third-person billiards: once the shooter is down in the stance and nobody
## strokes, the body and both arms hold still (no sway, breath or idle-clip
## bob pumping the held arms; no grip hopping between neighbouring holds).

var game: Node3D

func before() -> void:
	var config := get_tree().root.get_node("GameConfig")
	config.set_meta("sinuca_settings", {"size": 1, "hotseat": true, "test_third_person": true})
	game = auto_free(load("res://game/billiards/billiards.tscn").instantiate())
	add_child(game)
	game.set_physics_process(false)
	game.set_process(false)

func after() -> void:
	get_tree().root.get_node("GameConfig").remove_meta("sinuca_settings")

## Settles the shooter on white ball [param white] (table units), shot at
## [param degrees], and returns the widest drift (m) of the elbows, wrists
## and hips over [param frames] more frames in the stance.
func _drift(white: Vector2, degrees: float, frames: int) -> float:
	var actor = game.actors[0]
	var rad := deg_to_rad(degrees)
	game.presenting = false
	game.test_third_person = true
	game.rules.turn = 0
	game.physics.balls[0].p = white
	game.shot_white = game._world(white)
	game.shot_direction = Vector2(cos(rad), sin(rad))
	game.stroke_time = -1.0
	actor.stance = 0.0
	for i in 420:
		game.state = "positioning"
		game._process(1.0 / 60)
	var sk: Skeleton3D = actor.animator.experimental_skeleton
	var bones := ["Forearm.L", "Hand.L", "Forearm.R", "Hand.R", "Hips"]
	var first := {}
	var widest := 0.0
	for frame in frames:
		game.state = "positioning"
		game._process(1.0 / 60)
		for bone in bones:
			var at: Vector3 = sk.global_transform * sk.get_bone_global_pose(sk.find_bone(bone)).origin
			if not first.has(bone):
				first[bone] = at
			widest = maxf(widest, at.distance_to(first[bone]))
	return widest

func test_tacador_parado_na_pose_nao_mexe_bracos_nem_quadril() -> void:
	# Arrange + Act: a straight shot along the short side, 4 s in the stance
	# (more than one sway, breath and idle-clip cycle).
	var drift := _drift(Vector2(0.55, 0.0), 180.0, 240)
	# Assert: nothing moves more than a millimetre.
	assert_float(drift).is_less(0.001)
