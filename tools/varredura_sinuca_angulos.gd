extends SceneTree
## Third-person billiards: turns the aim round the white ball as the mouse
## does (state "aim", the shooter following on foot), for several white ball
## spots, and measures at each angle once settled:
##   grip = the cue hand's grip centre to the cue (m), bridge = the bridge
##   V-groove to the cue (m), cross = deepest an arm (elbow to wrist and upper
##   arm past the shoulder) or the cue goes into the trunk (m, > 0 inside),
##   stance = how far down in the stance.
## Prints SINUCA_ANG lines; --fotos saves one picture per bad angle.
##
##   godot4 --headless --path . -s res://tools/varredura_sinuca_angulos.gd -- [--fotos] [--output=dir] [--passo=15] [--so=nome]
const COLLIDER := preload("res://game/avatar/body_collider.gd")
var game: Node3D
var output := "res://production/qa/evidence/sinuca-angulos"
var photos := false
var step_deg := 20.0
var only := ""
var only_angle := -1.0
## White ball spots (table units): middle, near each kind of rail and corner.
const SPOTS := [
	["centro", Vector2(0.0, 0.0)],
	["meio-lado", Vector2(0.45, 0.6)],
	["perto-canto", Vector2(0.55, 1.15)],
	["perto-tabela-longa", Vector2(0.62, -0.3)],
	["perto-tabela-curta", Vector2(-0.2, -1.30)],
]

func _initialize() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg == "--fotos":
			photos = true
		elif arg.begins_with("--output="):
			output = arg.trim_prefix("--output=")
		elif arg.begins_with("--passo="):
			step_deg = float(arg.trim_prefix("--passo="))
		elif arg.begins_with("--ang="):
			only_angle = float(arg.trim_prefix("--ang="))
		elif arg.begins_with("--so="):
			only = arg.trim_prefix("--so=")
	_run.call_deferred()

func _tick(frames: int) -> void:
	for i in frames:
		game.state = "aim"
		game._process(1.0 / 60)

func _on_cue(point: Vector3, cue: Node3D, length := 1.45) -> float:
	var dir: Vector3 = cue.global_basis.z
	return Geometry3D.get_closest_point_to_segment(point, cue.global_position, cue.global_position - dir * length).distance_to(point)

## Deepest (m, > 0 inside) any sample of [param points] pairs goes into the trunk.
func _into_trunk(actor, segments: Array) -> float:
	var trunk: Dictionary = COLLIDER.body_shapes(actor.animator)[1]
	var deepest := -INF
	for segment in segments:
		for i in 11:
			var p: Vector3 = (segment[0] as Vector3).lerp(segment[1], i / 10.0)
			deepest = maxf(deepest, -float(COLLIDER.gap_to(trunk, p)[0]))
	return deepest

func _run() -> void:
	if photos:
		DirAccess.make_dir_recursive_absolute(output)
		root.content_scale_size = Vector2i(1280, 720)
		root.size = Vector2i(1280, 720)
	var config := root.get_node("GameConfig")
	config.set_meta("sinuca_settings", {"size": 1, "hotseat": true, "test_third_person": true})
	game = load("res://game/billiards/billiards.tscn").instantiate()
	root.add_child(game)
	game.set_physics_process(false)
	game.set_process(false)
	await process_frame
	for layer in game.find_children("*", "CanvasLayer", true, false):
		layer.visible = false
	game.presenting = false
	game.test_third_person = true
	var actor = game.actors[0]
	for other in game.actors.slice(1):
		other.root.position = Vector3(3.5, 0, 3.5)
	var sk: Skeleton3D = actor.animator.experimental_skeleton
	var at := func(bone: String) -> Vector3: return sk.global_transform * sk.get_bone_global_pose(sk.find_bone(bone)).origin
	for spot in SPOTS:
		if not only.is_empty() and String(spot[0]) != only:
			continue
		game.rules.turn = 0
		game.rules.ball_in_hand = false
		game.physics.balls[0].p = spot[1]
		game.angle = 0.0
		_tick(360)
		var deg := 0.0
		while deg < 360.0 - 0.01:
			# Turn there as the mouse does: a little each frame, then settle.
			var target := deg_to_rad(deg)
			for i in 30:
				game.angle = lerp_angle(game.angle, target, (i + 1) / 30.0)
				_tick(1)
			_tick(150)
			if only_angle >= 0.0 and absf(deg - only_angle) > 0.01:
				deg += step_deg
				continue
			if only_angle >= 0.0:
				actor.set_meta("dbg", true)
				_tick(1)
				actor.remove_meta("dbg")
			var cue: Node3D = actor.cue
			var length: float = actor.CUE_LENGTH + actor.extension * actor.stance
			var grip: float = _on_cue(actor.hand_point(actor.CUE_HAND, actor.cue_hold_local), cue, length)
			var bridge: float = _on_cue(actor.hand_point(actor.FREE_HAND, actor.HANDS.v_groove(actor.FREE_HAND)), cue)
			var with_rest: bool = actor.rest.visible
			if with_rest:
				# The rest's notch under the cue, the hand on the rest's butt.
				var notch: Vector3 = actor.rest_points[0]
				var on_rest := _on_cue(notch, cue, length)
				var hand: Vector3 = actor.hand_point(actor.FREE_HAND, actor.hands.grip_center())
				bridge = maxf(on_rest, hand.distance_to(actor.rest_points[1]))
			var arms := []
			for suffix in [".L", ".R"]:
				var shoulder: Vector3 = at.call("UpperArm" + suffix)
				var elbow: Vector3 = at.call("Forearm" + suffix)
				var wrist: Vector3 = at.call("Hand" + suffix)
				arms.append([shoulder.lerp(elbow, 0.35), elbow])
				arms.append([elbow, wrist])
			var cross_arm := _into_trunk(actor, arms)
			var dir: Vector3 = cue.global_basis.z
			var cross_cue := _into_trunk(actor, [[cue.global_position - dir * 0.4, cue.global_position - dir * 1.4]])
			var white: Vector3 = game._world(game.physics.balls[0].p)
			var flat_dir := Vector3(dir.x, 0, dir.z).normalized()
			var cue_shoulder: Vector3 = actor.animator.experimental_shoulder(actor.CUE_HAND)
			var shoulder_back := (cue_shoulder - white).dot(-flat_dir)
			var shoulder_side := (cue_shoulder - white).dot(flat_dir.cross(Vector3.UP))
			var tip_gap := (cue.global_position - white).dot(flat_dir)
			var bad: bool = actor.stance > 0.9 and (grip > 0.03 or bridge > 0.03 or cross_arm > 0.0 or cross_cue > 0.0)
			print("SINUCA_ANG ", spot[0], " ang=", int(deg), " stance=", snappedf(actor.stance, 0.01),
				" grip=", snappedf(grip, 0.001), " bridge=", snappedf(bridge, 0.001),
				(" DESCANSO ext=%.2f" % actor.extension if with_rest else ""),
				" cross_arm=", snappedf(cross_arm, 0.001), " cross_cue=", snappedf(cross_cue, 0.001),
				" sh_back=", snappedf(shoulder_back, 0.01), " sh_side=", snappedf(shoulder_side, 0.01), " tip=", snappedf(tip_gap, 0.01),
				" track=", snappedf(actor.track, 0.01), " root=", actor.root.position.snappedf(0.01), " fig=", actor.figure.position.snappedf(0.01),
				(" RUIM" if bad else ""))
			if photos and (bad or only_angle >= 0.0):
				var cam: Camera3D = game.camera
				cam.projection = Camera3D.PROJECTION_PERSPECTIVE
				cam.fov = 50
				var flat := Vector3(dir.x, 0, dir.z).normalized()
				var mid: Vector3 = actor.root.global_position + Vector3.UP * 1.0
				cam.look_at_from_position(mid + flat * 0.3 - flat.cross(Vector3.UP) * 1.9 + Vector3.UP * 0.5, mid + flat * 0.4)
				await process_frame
				await process_frame
				root.get_texture().get_image().save_png(output.path_join("%s-%03d.png" % [spot[0], int(deg)]))
				if with_rest:
					# Close on the rest's head under the cue, from its side.
					var notch: Vector3 = actor.rest_points[0]
					cam.look_at_from_position(notch - flat * 0.25 - flat.cross(Vector3.UP) * 0.35 + Vector3.UP * 0.18, notch)
					await process_frame
					await process_frame
					root.get_texture().get_image().save_png(output.path_join("%s-%03d-descanso.png" % [spot[0], int(deg)]))
					var hold: Vector3 = actor.rest_points[1]
					cam.look_at_from_position(hold + flat * 0.45 + flat.cross(Vector3.UP) * 0.35 + Vector3.UP * 0.30, hold)
					await process_frame
					await process_frame
					root.get_texture().get_image().save_png(output.path_join("%s-%03d-mao-descanso.png" % [spot[0], int(deg)]))
				# Close on the cue hand (grip) from the side and from the front-side.
				var grip_at: Vector3 = actor.hand_point(actor.CUE_HAND, actor.cue_hold_local)
				var side_way: Vector3 = flat.cross(Vector3.UP) * actor.CUE_SIDE
				cam.look_at_from_position(grip_at + side_way * 0.55 + Vector3.UP * 0.08 + flat * 0.1, grip_at)
				await process_frame
				await process_frame
				root.get_texture().get_image().save_png(output.path_join("%s-%03d-pegada.png" % [spot[0], int(deg)]))
				cam.look_at_from_position(grip_at + side_way * 0.35 + flat * 0.40 + Vector3.UP * 0.12, grip_at)
				await process_frame
				await process_frame
				root.get_texture().get_image().save_png(output.path_join("%s-%03d-pegada-frente.png" % [spot[0], int(deg)]))
			deg += step_deg
	quit()
