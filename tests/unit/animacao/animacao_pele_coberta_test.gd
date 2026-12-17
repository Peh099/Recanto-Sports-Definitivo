extends GdUnitTestSuite
## The skin under the clothes is told how far each garment reaches, so it stays
## inside sleeves and shorts in any pose (avatar_look.gd _cover_skin).
const LOOK := preload("res://game/avatar/avatar_look.gd")

func _skin(equipped: Dictionary) -> ShaderMaterial:
	var holder: Node3D = auto_free(Node3D.new())
	add_child(holder)
	var avatar: Node3D = LOOK.attach(holder, LOOK.clean({"equipped": equipped}))
	var body := avatar.find_child("Corpo", true, false) as MeshInstance3D
	return body.get_surface_override_material(0) as ShaderMaterial

func test_jacket_covers_the_arm_past_the_elbow_but_not_the_hand() -> void:
	var skin := _skin({"camisa": "jacket_windbreaker"})
	assert_float(float(skin.get_shader_parameter("cover_arm"))).is_between(1.1, LOOK.SLEEVE_FULL)
	assert_float(float(skin.get_shader_parameter("cover_neck"))).is_equal_approx(LOOK.NECK_COAT, 0.0001)

func test_short_sleeves_leave_the_forearm_bare() -> void:
	var skin := _skin({"camisa": "top_tshirt"})
	assert_float(float(skin.get_shader_parameter("cover_arm"))).is_between(LOOK.SLEEVE_FROM, 0.9)

func test_tank_top_leaves_arms_and_shoulders_bare() -> void:
	var skin := _skin({})
	assert_float(float(skin.get_shader_parameter("cover_arm"))).is_equal(-1.0)
	assert_object(skin.get_shader_parameter("cover_neck")).is_null()

func test_long_pants_cover_more_leg_than_shorts() -> void:
	var shorts := float(_skin({}).get_shader_parameter("cover_leg"))
	var pants := float(_skin({"calça": "pants_jeans"}).get_shader_parameter("cover_leg"))
	assert_float(pants).is_less(shorts - 0.05)

func test_vest_counts_as_sleeveless() -> void:
	var skin := _skin({"camisa": "colete_tech_preto"})
	assert_float(float(skin.get_shader_parameter("cover_arm"))).is_equal(-1.0)
