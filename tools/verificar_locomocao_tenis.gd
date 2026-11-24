extends SceneTree
## Long-body review: starts, stops, reversals, diagonals and full game speed,
## both sides, 60/120Hz. --capture saves front/side/back and renders movement.
const MOTION := preload("res://game/avatar/athlete_motion.gd")
const CASES := [
	["caminhada", Vector3(0, 0, 1), 0.85],
	["corrida-maxima", Vector3(0, 0, 1), 6.3],
	["lateral-direita", Vector3(1, 0, 0), 6.3],
	["lateral-esquerda", Vector3(-1, 0, 0), 6.3],
	["recuo", Vector3(0, 0, -1), 4.0],
	["diagonal", Vector3(0.70710678, 0, 0.70710678), 6.3],
]
var court: Node3D
var checks := 0
var failures := {}
var metrics := {"knee_min": 180.0, "knee_max": 0.0, "ankle_max": 0.0, "ankle_height_min": 100.0, "sole_height_min": 100.0, "length_error_max": 0.0, "rotation_step_max": 0.0, "support_slip_max_m_s": 0.0}
var capture := false
var output := "res://.scratch/tennis-body-review"
var camera: Camera3D
var caption: Label

func _initialize() -> void:
	load("res://tools/janela_oculta.gd").hide_window()
	var args := OS.get_cmdline_user_args()
	capture = "--capture" in args
	if "--capture-output" in args:
		output = args[args.find("--capture-output") + 1]
	_run.call_deferred()

func _check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures[label] = int(failures.get(label, 0)) + 1

func _run() -> void:
	court = load("res://game/tennis/tennis.tscn").instantiate()
	root.add_child(court)
	court.set_physics_process(false)
	court.set_process_input(false)
	court._start_match()
	court.state = "rally"
	for layer in court.find_children("*", "CanvasLayer", true, false):
		layer.hide()
	for tag in court.actor_tags: tag.hide()
	court.ball.hide()
	if capture:
		DirAccess.make_dir_recursive_absolute(output)
		camera = Camera3D.new()
		camera.fov = 32.0
		root.add_child(camera)
		camera.current = true
		var layer := CanvasLayer.new()
		root.add_child(layer)
		caption = Label.new()
		caption.position = Vector2(24, 20)
		caption.add_theme_font_size_override("font_size", 22)
		layer.add_child(caption)
	await process_frame
	for hz: int in [60, 120]:
		if capture and hz == 60: continue
		var dt := 1.0 / hz
		for actor: int in [0, 1]:
			if capture and actor == 1: continue
			var player: Node3D = court.athletes[actor]
			var motion := MOTION.from_rig(court.rigs[actor]) as MOTION
			var skeleton := motion.experimental_skeleton
			for entry: Array in CASES:
				var name: String = entry[0]
				player.position = Vector3(0, 0, 8 if actor == 0 else -8)
				court._update_racket(actor, 0.0)
				var previous := {}
				var previous_feet := {}
				for frame in range(hz * 3):
					var t := float(frame) / hz
					var rate := 1.0
					if t < 0.25: rate = smoothstep(0.0, 0.25, t)
					elif t < 0.85: rate = 1.0
					elif t < 1.1: rate = 1.0 - smoothstep(0.85, 1.1, t)
					elif t < 1.35: rate = 0.0
					elif t < 1.6: rate = -smoothstep(1.35, 1.6, t)
					elif t < 2.25: rate = -1.0
					elif t < 2.5: rate = -1.0 + smoothstep(2.25, 2.5, t)
					else: rate = 0.0
					var local_velocity: Vector3 = entry[1] * float(entry[2]) * rate
					var velocity := player.global_basis * local_velocity
					player.position += velocity * dt
					court.motion[actor] = Vector2(velocity.x, velocity.z)
					var before := player.transform
					court._update_racket(actor, dt)
					_check(player.transform.is_equal_approx(before), "gameplay root unchanged")
					if name.begins_with("lateral-") and frame == roundi(hz * 0.7):
						_check(absf(court.rigs[actor].rotation.y) < 0.01, "reference shuffle stays facing the court")
					for side in [1.0, -1.0]:
						var suffix := ".R" if side > 0.0 else ".L"
						var joints: Array[Vector3] = []
						for kind: String in ["Thigh", "Shin", "Foot"]:
							var bone := skeleton.find_bone(kind + suffix)
							var rest := skeleton.get_bone_rest(bone)
							_check(skeleton.get_bone_pose_position(bone).is_equal_approx(rest.origin), "no translated leg joints")
							_check(skeleton.get_bone_pose_scale(bone).is_equal_approx(rest.basis.get_scale()), "no scaled leg bones")
							joints.append(skeleton.get_bone_global_pose(bone).origin)
							var rotation := skeleton.get_bone_pose_rotation(bone)
							var key := kind + suffix
							if previous.has(key):
								var old: Quaternion = previous[key]
								var step := rad_to_deg(old.angle_to(rotation))
								metrics.rotation_step_max = maxf(metrics.rotation_step_max, step)
								var limit := 1800.0 # Continuous fast recovery, not a second filter on planted feet.
								_check(step <= limit * dt + 0.03, "continuous leg rotations at %dHz" % hz)
							previous[key] = rotation
						for link in range(2):
							var next_name := ("Shin" if link == 0 else "Foot") + suffix
							var length := skeleton.get_bone_rest(skeleton.find_bone(next_name)).origin.length()
							var error := absf(joints[link].distance_to(joints[link + 1]) - length)
							metrics.length_error_max = maxf(metrics.length_error_max, error)
							_check(error < 0.00001, "constant segment lengths")
						var knee := rad_to_deg(joints[0].direction_to(joints[1]).angle_to(joints[1].direction_to(joints[2])))
						metrics.knee_min = minf(metrics.knee_min, knee)
						metrics.knee_max = maxf(metrics.knee_max, knee)
						_check(knee >= 5.0 and knee <= 135.1, "knee flexion limits")
						var line := Geometry3D.get_closest_point_to_segment(joints[1], joints[0], joints[2])
						var bend := skeleton.global_basis * (joints[1] - line)
						_check(bend.dot(court.rigs[actor].global_basis.z) >= -0.002, "knee bends forward in the body's travel frame")
						var ankle := rad_to_deg(skeleton.get_bone_pose_rotation(skeleton.find_bone("Foot" + suffix)).get_angle())
						metrics.ankle_max = maxf(metrics.ankle_max, ankle)
						_check(ankle <= 70.01, "ankle bend limits")
						var foot: Vector3 = court.rigs[actor].to_local(skeleton.to_global(joints[2]))
						metrics.ankle_height_min = minf(metrics.ankle_height_min, foot.y)
						_check(foot.x * side >= 0.02, "feet remain on own side")
						_check(foot.y >= 0.075, "ankle stays above floor")
						var body = court.tennis_visuals[actor].body
						var sole_height: float = body.sole_height(skeleton, player, side)
						metrics.sole_height_min = minf(metrics.sole_height_min, sole_height)
						_check(sole_height >= -0.001, "final shoe sole above floor")
						var world_foot := skeleton.to_global(joints[2])
						if previous_feet.has(side) and body.feet[side].planted and body.moving_weight > 0.5:
							var displacement: Vector3 = world_foot - previous_feet[side]
							displacement.y = 0.0
							metrics.support_slip_max_m_s = maxf(metrics.support_slip_max_m_s, displacement.length() / dt)
						previous_feet[side] = world_foot
					if capture:
						var view := "frente" if t < 1.0 else ("lado" if t < 2.0 else "costas")
						var offset := Vector3(0.25, 0.95, 3.2) if view == "frente" else (Vector3(3.0, 0.9, 0.1) if view == "lado" else Vector3(-0.2, 0.95, -3.2))
						camera.look_at_from_position(player.global_position + player.global_basis * offset, player.global_position + Vector3.UP * 0.65)
						caption.text = "%s | %s | %.1f m/s | tenis" % [name, view, velocity.length()]
						await process_frame
						if frame in [roundi(hz * 0.70), roundi(hz * 1.80), roundi(hz * 2.30)]:
							await RenderingServer.frame_post_draw
							_check(root.get_texture().get_image().save_png(output.path_join("%s-%s.png" % [name, view])) == OK, "saved body review")
	var report := {"checks": checks, "failures": failures, "metrics": metrics}
	if capture:
		var file := FileAccess.open(output.path_join("resultados.json"), FileAccess.WRITE)
		file.store_string(JSON.stringify(report, "\t"))
	print("TENNIS_BODY_VERIFY ", JSON.stringify(report))
	quit(0 if failures.is_empty() else 1)
