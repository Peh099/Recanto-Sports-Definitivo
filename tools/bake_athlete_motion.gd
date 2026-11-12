extends SceneTree
## Run with Godot --headless --path <project> --script tools/bake_athlete_motion.gd -- <source.glb>

const BONES := [
	"spine", "head", "arm_l", "forearm_l", "hand_l", "arm_r", "forearm_r", "hand_r",
	"thigh_l", "calf_l", "foot_l", "toe_l", "thigh_r", "calf_r", "foot_r", "toe_r",
]
const FPS := 30.0

func _initialize() -> void:
	_bake.call_deferred()

func _bake() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() != 1:
		push_error("Provide the original player_char.glb path.")
		quit(1)
		return
	var document := GLTFDocument.new()
	var state := GLTFState.new()
	if document.append_from_file(args[0], state) != OK:
		quit(1)
		return
	var original := document.generate_scene(state)
	root.add_child(original)
	var skeleton := original.find_children("*", "Skeleton3D", true, false)[0] as Skeleton3D
	var player := original.find_children("*", "AnimationPlayer", true, false)[0] as AnimationPlayer
	var indices: Array[int] = []
	var rest := PackedVector3Array()
	for bone in BONES:
		var index := skeleton.find_bone(bone)
		if index < 0:
			push_error("Missing bone " + bone)
			quit(1)
			return
		indices.append(index)
		rest.append(skeleton.get_bone_global_rest(index).origin)
	var clips := {}
	for name in player.get_animation_list():
		var animation := player.get_animation(name)
		if name == "RESET" or animation.length <= 0.02:
			continue
		var count := ceili(animation.length * FPS) + 1
		var frames := PackedVector3Array()
		frames.resize(count * BONES.size())
		player.play(name)
		for frame in range(count):
			player.seek(float(frame) / float(count - 1) * animation.length, true)
			skeleton.force_update_all_bone_transforms()
			var origin := skeleton.get_bone_global_pose(0).origin
			origin.y = 0.0
			for point in range(indices.size()):
				frames[frame * BONES.size() + point] = skeleton.get_bone_global_pose(indices[point]).origin - origin
		clips[name] = {"length": animation.length, "frames": frames}
	var resource := Resource.new()
	resource.set_meta("clips", clips)
	resource.set_meta("rest", rest)
	var result := ResourceSaver.save(resource, "res://game/avatar/movimentos_recanto.res", ResourceSaver.FLAG_COMPRESS)
	print("Exported ", clips.size(), " original clips")
	quit(result)
