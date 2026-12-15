extends GdUnitTestSuite
## The billiards arm rounding (game/billiards/arm_taper.gd) on clothing.
const MOTION := preload("res://game/billiards/motion.gd")
const LOOK := preload("res://game/avatar/avatar_look.gd")
const TAPER := preload("res://game/billiards/arm_taper.gd")
## A sleeve is rounded about the arm, keeping its own room over the skin: no
## vertex of it moves farther than this (mesh units; the skin itself moves
## up to 0.094 where the old hand is drawn in to the wrist).
const MAX_SLEEVE_SHIFT := 0.08

func test_moletom_arredondado_nao_estica_a_manga_longe_do_braco() -> void:
	# Arrange: a shooter in the hoodie (its sleeve covers the whole arm).
	var holder: Node3D = auto_free(Node3D.new())
	add_child(holder)
	var shooter := MOTION.new()
	var look := LOOK.clean({"equipped": {"camisa": "top_hoodie"}})
	# Act
	shooter.build(holder, look, 0)
	# Assert: the rounded hoodie keeps every vertex near where it was made.
	var hoodie: MeshInstance3D = null
	for mesh: MeshInstance3D in holder.find_children("Item__top_hoodie", "MeshInstance3D", true, false):
		hoodie = mesh
	assert_object(hoodie).is_not_null()
	var original: ArrayMesh = null
	for key: String in TAPER._cache:
		if TAPER._cache[key] == hoodie.mesh:
			original = instance_from_id(int(key.split(":")[0])) as ArrayMesh
	assert_object(original).is_not_null()
	var before: PackedVector3Array = original.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
	var after: PackedVector3Array = hoodie.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
	var worst := 0.0
	for v in before.size():
		worst = maxf(worst, before[v].distance_to(after[v]))
	assert_float(worst).is_less(MAX_SLEEVE_SHIFT)
