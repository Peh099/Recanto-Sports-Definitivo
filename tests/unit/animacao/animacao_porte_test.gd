extends GdUnitTestSuite
## Unit tests for the athletic build (game/avatar/athlete_build.gd): the body
## map keeps the feet on the floor and never folds, the joints move with the
## skin, and the athlete on court is no longer a chibi.

const BUILD := preload("res://game/avatar/athlete_build.gd")
const LOOK := preload("res://game/avatar/avatar_look.gd")
const ARM := preload("res://game/avatar/arm_lengthen.gd")
## Heads in the athlete's height: the chibi had 2.7, an athletic cartoon over 3.8.
const MIN_HEADS := 3.8
const CHIN := 0.64
const CROWN := 1.115

func _rig() -> Skeleton3D:
	var holder: Node3D = auto_free(Node3D.new())
	add_child(holder)
	return LOOK.attach(holder, {}).get_meta("motion").experimental_skeleton

func test_the_sole_stays_on_the_floor() -> void:
	assert_float(BUILD.shift("body", Vector3(0.106, 0.0, 0.1)).y).is_equal_approx(0.0, 0.0001)

func test_the_map_never_folds_the_body_or_the_head() -> void:
	for where in ["body", "head"]:
		var last := -INF
		for i in 111:
			var y := i * 0.01
			var now: float = y + BUILD.shift(where, Vector3(0.0, y, 0.03)).y
			assert_float(now).is_greater(last)
			last = now

func test_both_sides_move_alike() -> void:
	for where in [["body", "body"], ["head", "head"], ["arm.R", "arm.L"]]:
		var right := BUILD.shift(where[0], Vector3(0.12, 0.55, 0.02))
		var left := BUILD.shift(where[1], Vector3(-0.12, 0.55, 0.02))
		assert_vector(left).is_equal_approx(right * Vector3(-1, 1, 1), Vector3.ONE * 0.0001)

func test_no_weight_is_the_sculpt() -> void:
	assert_vector(BUILD.shift("body", Vector3(0.1, 0.5, 0.0), 0.0)).is_equal(Vector3.ZERO)

func test_joints_move_with_the_skin() -> void:
	var rig := _rig()
	for name in ["Hips", "Thigh.R", "Shin.L", "Foot.R", "Toes.L", "Head"]:
		var bone := rig.find_bone(name)
		var sculpt := ARM.sculpt_rest(rig, bone).origin
		assert_vector(rig.get_bone_global_rest(bone).origin).is_equal_approx(
			sculpt + BUILD.shift(BUILD.region(name), sculpt, BUILD.amount()), Vector3.ONE * 0.0005)

func test_the_athlete_is_not_a_chibi() -> void:
	var rig := _rig()
	await get_tree().process_frame
	var scale := rig.get_bone_pose_scale(rig.find_bone("Head")).y
	var chin := Vector3(0.0, CHIN, 0.1)
	var crown := Vector3(0.0, CROWN, 0.0)
	var head := ((crown + BUILD.shift("head", crown)) - (chin + BUILD.shift("head", chin))).y * scale
	var neck := rig.get_bone_global_rest(rig.find_bone("Head")).origin.y
	assert_float((neck + head) / head).is_greater(MIN_HEADS)

func test_changing_the_beard_keeps_it_on_the_new_face() -> void:
	# Arrange: a profile that tries one beard after another, as the wardrobe does.
	const LOOK := preload("res://game/avatar/avatar_look.gd")
	var holder: Node3D = auto_free(Node3D.new())
	add_child(holder)
	var changed: Node3D = LOOK.attach(holder, LOOK.clean({"beard": 2}))
	# Act
	LOOK.apply(changed, LOOK.clean({"beard": 6}))
	# Assert: same shape as an athlete who always had that beard.
	var other: Node3D = auto_free(Node3D.new())
	add_child(other)
	var fresh: Node3D = LOOK.attach(other, LOOK.clean({"beard": 6}))
	var got := (changed.find_child("BarbaFios", true, false) as MeshInstance3D).mesh.get_aabb()
	var wanted := (fresh.find_child("BarbaFios", true, false) as MeshInstance3D).mesh.get_aabb()
	assert_vector(got.position).is_equal_approx(wanted.position, Vector3.ONE * 0.0005)
	assert_vector(got.size).is_equal_approx(wanted.size, Vector3.ONE * 0.0005)
