extends SceneTree
## Third-person billiards hands: the shooter settled in the stance for several
## shot directions, photographed from the side, from behind and close on the
## grip hand. Prints grip/bridge metrics per case (SINUCA_MAOS lines).
##
##   tools/rodar_oculto.sh tools/captura_sinuca_maos.gd --fixed-fps 60 -- --output=res://production/qa/evidence/sinuca-maos-AAAA-MM-DD
const P := preload("res://game/billiards/physics.gd")
const TABLE := preload("res://game/billiards/table.gd")
var game: Node3D
var output := "res://production/qa/evidence/sinuca-maos"
var only := ""
## [white (table x, z), shot angle in degrees]: straight on both axes, diagonals
## into corners and the awkward ones where the shooter stands by a corner.
const CASES := [
	["reta-comprida", Vector2(0.0, 0.9), -90.0],
	["reta-lateral", Vector2(0.55, 0.0), 180.0],
	["diagonal-canto", Vector2(0.62, 1.30), -125.0],
	["diagonal-oposta", Vector2(-0.62, 1.30), -55.0],
	["canto-junto-tabela", Vector2(0.62, 1.34), -150.0],
	["meio-mesa-45", Vector2(0.20, 0.30), -45.0],
	["meio-mesa-135", Vector2(-0.20, -0.30), 135.0],
	["perto-tabela", Vector2(0.0, 1.25), -95.0],
]

func _initialize() -> void:
	load("res://tools/janela_oculta.gd").hide_window()
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--output="):
			output = arg.trim_prefix("--output=")
		elif arg.begins_with("--only="):
			only = arg.trim_prefix("--only=")
	_run.call_deferred()

func _tick(seconds: float) -> void:
	for i in ceili(seconds * 60):
		game._process(1.0 / 60)

func _shot(title: String) -> void:
	await process_frame
	await process_frame
	root.get_texture().get_image().save_png(output.path_join(title + ".png"))

func _run() -> void:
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
	for case in CASES:
		if not only.is_empty() and String(case[0]) != only:
			continue
		var w: Vector2 = case[1]
		var rad := deg_to_rad(float(case[2]))
		game.rules.turn = 0
		game.physics.balls[0].p = w
		game.shot_white = game._world(w)
		game.shot_direction = Vector2(cos(rad), sin(rad))
		game.state = "positioning"
		game.stroke_time = -1.0
		actor.stance = 0.0
		for i in 600:
			game.state = "positioning"
			game._process(1.0 / 60)
			if actor.stance >= 1.0 and i > 240:
				break
		_tick(0.5)
		var cue: Node3D = actor.cue
		var aim: Vector3 = actor.view_cue_aim(game.shot_white, Vector3(cos(rad), 0, sin(rad)), game._view_table_solids, 2.5, game._cue_ball_solids())
		var aim_free: Vector3 = actor.view_cue_aim(game.shot_white, Vector3(cos(rad), 0, sin(rad)), game._view_table_solids, 2.5, [])
		print("SINUCA_PITCH ", case[0], " com_bolas=", snappedf(rad_to_deg(asin(-aim.y)), 0.1), " sem_bolas=", snappedf(rad_to_deg(asin(-aim_free.y)), 0.1), " taco=", snappedf(rad_to_deg(asin(-cue.global_basis.z.normalized().y)), 0.1))
		var dir: Vector3 = cue.global_basis.z
		var flat := Vector3(dir.x, 0, dir.z).normalized()
		var side := flat.cross(Vector3.UP)
		var grip: Vector3 = actor.grip_metrics.get("target", cue.global_position)
		var bridge: Vector3 = actor.hand_point(actor.FREE_HAND, actor.HANDS.v_groove(actor.FREE_HAND))
		var shoulder: Vector3 = actor.animator.experimental_shoulder(actor.CUE_HAND)
		var wrist := actor.animator.experimental_skeleton.to_global(actor.animator.experimental_skeleton.get_bone_global_pose(actor.animator.experimental_skeleton.find_bone("Hand.L")).origin) as Vector3
		print("SINUCA_MAOS ", case[0], " grip_err=", snappedf(actor.last_grip_error, 0.001),
			" grip_behind_shoulder=", snappedf((grip - shoulder).dot(-flat), 0.001),
			" wrist_to_cue=", snappedf(Geometry3D.get_closest_point_to_segment(wrist, cue.global_position, cue.global_position - dir * 1.45).distance_to(wrist), 0.001),
			" bridge_to_cue=", snappedf(Geometry3D.get_closest_point_to_segment(bridge, cue.global_position, cue.global_position - dir * 1.45).distance_to(bridge), 0.001),
			" shoulder_lateral=", snappedf((shoulder - game.shot_white).dot(side), 0.001),
			" shoulder_back=", snappedf((shoulder - game.shot_white).dot(-flat), 0.001),
			" shoulder_h=", snappedf(shoulder.y, 0.001), " arm=", snappedf(actor.animator.experimental_arm_length(actor.CUE_HAND), 0.001),
			" root=", actor.root.position, " fig=", actor.figure.position)
		var cam: Camera3D = game.camera
		cam.projection = Camera3D.PROJECTION_PERSPECTIVE
		cam.fov = 50
		var mid := grip.lerp(bridge, 0.5)
		# Cue-hand side (the athlete's right: -side here for CUE_SIDE = +1).
		cam.look_at_from_position(mid + side * 1.7 + Vector3.UP * 0.25, mid)
		if OS.get_cmdline_user_args().has("--sem-fotos"): continue
		await _shot(String(case[0]) + "-lado")
		cam.look_at_from_position(grip - flat * 1.3 + Vector3.UP * 0.35 + side * 0.25, grip + flat * 0.4)
		await _shot(String(case[0]) + "-tras")
		cam.fov = 35
		cam.look_at_from_position(grip + side * 0.55 + Vector3.UP * 0.12 - flat * 0.15, grip)
		await _shot(String(case[0]) + "-pegada")
		cam.look_at_from_position(bridge - side * 0.30 + Vector3.UP * 0.22 + flat * 0.40, bridge)
		await _shot(String(case[0]) + "-ponte")
		# Close around the cue hand's wrist: from behind, above and the inside.
		var wrist_at: Vector3 = actor.hand_point(actor.CUE_HAND, Vector3(0, -0.07, 0))
		cam.look_at_from_position(wrist_at - flat * 0.45 + Vector3.UP * 0.12, wrist_at)
		await _shot(String(case[0]) + "-pulso-tras")
		cam.look_at_from_position(wrist_at + Vector3.UP * 0.45 + side * 0.05, wrist_at)
		await _shot(String(case[0]) + "-pulso-cima")
		cam.look_at_from_position(wrist_at - side * 0.40 + Vector3.DOWN * 0.10 + flat * 0.10, wrist_at)
		await _shot(String(case[0]) + "-pulso-dentro")
		# The cue arm's elbow, from behind and outside (where the bend shows).
		var skel: Skeleton3D = actor.animator.experimental_skeleton
		var elbow_at: Vector3 = skel.global_transform * skel.get_bone_global_pose(skel.find_bone("Forearm.L")).origin
		cam.look_at_from_position(elbow_at + side * 0.75 + flat * 0.15 + Vector3.UP * 0.08, elbow_at)
		await _shot(String(case[0]) + "-cotovelo")
		cam.look_at_from_position(elbow_at + side * 0.45 - flat * 0.55 + Vector3.UP * 0.20, elbow_at)
		await _shot(String(case[0]) + "-cotovelo-tras")
		# The feet in the sandals (skin of the same tone as the legs).
		var ankle: Vector3 = skel.global_transform * skel.get_bone_global_pose(skel.find_bone("Foot.R")).origin
		cam.look_at_from_position(ankle + side * 0.75 + flat * 0.35 + Vector3.UP * 0.35, ankle + Vector3.DOWN * 0.05)
		await _shot(String(case[0]) + "-pes")
		cam.look_at_from_position(ankle - flat * 0.70 + side * 0.20 + Vector3.UP * 0.30, ankle + Vector3.DOWN * 0.05)
		await _shot(String(case[0]) + "-pes-tras")
		cam.look_at_from_position(ankle + flat * 0.70 - side * 0.30 + Vector3.UP * 0.30, ankle + Vector3.DOWN * 0.05)
		await _shot(String(case[0]) + "-pes-frente")
	if only.is_empty() or only == "espera":
		# Waiting with the cue, then chalking it (state_time drives the twist).
		game.state = "aim"
		game.physics.balls[0].p = Vector2(0.0, 0.6)
		_tick(4.0)
		var cam: Camera3D = game.camera
		cam.fov = 40
		var basis: Basis = actor.root.global_basis.orthonormalized()
		var at: Vector3 = actor.root.global_position + Vector3.UP * 0.95
		cam.look_at_from_position(at + basis.z * 1.3 + basis.x * 0.25 + Vector3.UP * 0.1, at)
		await _shot("espera-frente")
		cam.look_at_from_position(at - basis.x * 1.1 + basis.z * 0.3, at - basis.x * 0.2)
		await _shot("espera-lado")
		game.state = "chalking"
		game.state_time = 0.0
		for i in 50:
			game.state = "chalking"
			game.state_time += 1.0 / 60
			game._process(1.0 / 60)
		basis = actor.root.global_basis.orthonormalized()
		at = actor.root.global_position + Vector3.UP * 1.1
		cam.look_at_from_position(at + basis.z * 1.1 + Vector3.UP * 0.1, at)
		await _shot("giz")
	quit(0)
