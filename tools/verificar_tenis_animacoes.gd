extends SceneTree
## Exercise the real tennis scene, both teams, doubles and every visual action.
## Add -- --capture to retain rendered evidence (run without --headless).
## godot --path . -s res://tools/verificar_tenis_animacoes.gd -- --capture

const MOTION := preload("res://game/avatar/athlete_motion.gd")
const TENNIS_VISUAL := preload("res://game/tennis/athlete_visual.gd")
const OUTPUT := "res://production/qa/evidence/tenis-personagens"
const CASES := ["pronto", "corrida", "lateral", "recuo", "forehand-carga", "forehand",
	"backhand-carga", "backhand", "saque-preparo", "saque-contato", "saque-final", "trick", "especial"]
var checks := 0
var failures: Array[String] = []
var court: Node3D
var _camera: Camera3D
var _capture := false
var _hands := false
var _sequence := false
var _output := OUTPUT

func _initialize() -> void:
	load("res://tools/janela_oculta.gd").hide_window()
	_capture = "--capture" in OS.get_cmdline_user_args()
	_hands = "--capture-hands" in OS.get_cmdline_user_args()
	_sequence = "--capture-sequence" in OS.get_cmdline_user_args()
	_capture = _capture or _hands or _sequence
	if _hands:
		_output = OUTPUT.path_join("pegada-antes" if "--before" in OS.get_cmdline_user_args() else "pegada-depois")
	var args := OS.get_cmdline_user_args()
	if "--capture-output" in args:
		_output = args[args.find("--capture-output") + 1]
	_run.call_deferred()

func _check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures.append(label)
		printerr("TENNIS_ANIMATION_FAIL ", label)

func _run() -> void:
	court = load("res://game/tennis/tennis.tscn").instantiate()
	root.add_child(court)
	court.set_physics_process(false)
	court.set_process_input(false)
	court.smoke = true
	court._start_match()
	court._prepare_players(4)
	court._reset_point()
	court.state = "rally"
	await process_frame
	court.smoke = false
	for layer in court.find_children("*", "CanvasLayer", true, false):
		layer.visible = false
	for tag in court.actor_tags:
		tag.hide()
	if _hands:
		court.ball.hide() # Diagnostic close-ups: the ball must not hide the grip.
	if _capture:
		DirAccess.make_dir_recursive_absolute(_output)
		_camera = Camera3D.new()
		_camera.fov = 35.0
		root.add_child(_camera)
		_camera.current = true
	if "--forehand-moving" in OS.get_cmdline_user_args():
		await _capture_forehand_sequence(true)
		print("TENNIS_MOVING_FOREHAND ", JSON.stringify({"checks": checks, "failures": failures}))
		quit(0 if failures.is_empty() else 1)
		return
	if "--smash-only" in OS.get_cmdline_user_args():
		var args := OS.get_cmdline_user_args()
		var body_option := args.find("--smash-body")
		if body_option >= 0:
			if args.size() <= body_option + 2 or not args[body_option + 1].is_valid_float() or not args[body_option + 2].is_valid_float():
				printerr("--smash-body requires height and weight in [-1, 1]")
				quit(2)
				return
			var appearance := {"height": float(args[body_option + 1]), "weight": float(args[body_option + 2])}
			if absf(appearance.height) > 1.0 or absf(appearance.weight) > 1.0:
				printerr("--smash-body values must be in [-1, 1]")
				quit(2)
				return
			var avatar_look := load("res://game/avatar/avatar_look.gd")
			for actor in [0, 1]:
				avatar_look.replace(court.rigs[actor], appearance)
				court._set_arm_look(actor, appearance)
		await _verify_smash()
		quit(0 if failures.is_empty() else 1)
		return
	# Actor root, racket grip and bone constraints are checked in each pose,
	# including movement while charging/returning, on both sides of the net.
	for actor in range(4):
		var model: Node3D = court.rigs[actor].get_node_or_null("SportsAvatar")
		_check(model != null and model.has_meta("reference_model"), "existing skinned model %d" % actor)
		var motion := MOTION.from_rig(court.rigs[actor]) as MOTION
		_check(motion != null and motion.has_finger_bones(1.0), "real fingers %d" % actor)
		if motion == null or motion.experimental_skeleton == null:
			continue
		for pose: String in CASES:
			var clearance := INF
			var previous_rotations := {}
			court.state = "rally"
			court.zone_owner = -1
			court.swing_time[actor] = 0.0
			court.serve_pose[actor] = 0.0
			court.trick_left[actor] = 0.0
			court.charging[actor] = false
			court.held[actor] = false
			court.athletes[actor].position.y = 0.0
			court.server = actor
			court.serve_pending = false
			court._update_racket(actor, 0.0)
			for frame in range(60):
				var player: Node3D = court.athletes[actor]
				var moving := pose in ["corrida", "lateral", "recuo", "forehand-carga", "backhand-carga"]
				var velocity := Vector3.ZERO
				if moving:
					velocity = player.basis * (Vector3.RIGHT * 3.0 if pose == "lateral" else Vector3(0, 0, -2.0 if pose == "recuo" else 3.0))
					player.position += velocity / 120.0
				court.motion[actor] = Vector2(velocity.x, velocity.z)
				var backhand := pose.begins_with("backhand")
				court.stroke_side[actor] = -1.0 if backhand else 1.0
				court.ball.position = player.to_global(Vector3(-0.6 if backhand else 0.6, 1.0, 0.4))
				if pose.ends_with("carga"):
					court.charging[actor] = true
					court.held[actor] = true
				elif pose in ["forehand", "backhand"]:
					court.swing_time[actor] = maxf(0.0, 0.21 - maxf(0.0, float(frame - 20) / 120.0)) if frame >= 20 else 0.0
				elif pose == "saque-preparo":
					court.state = "toss"
					court.toss = minf(0.6, float(frame) / 100.0)
				elif pose == "saque-contato":
					court.serve_pose[actor] = 0.38
				elif pose == "saque-final":
					court.serve_pose[actor] = 0.12
				elif pose == "trick":
					court.trick_left[actor] = 0.15
				elif pose == "especial":
					court.zone_owner = actor
					court.zone_phase = "intro"
					player.position.y = 0.6
				var before := player.transform
				var ball_before: Vector3 = court.ball.position
				court._update_racket(actor, 1.0 / 120.0)
				_check(player.transform.is_equal_approx(before) and court.ball.position == ball_before, "visual preserves gameplay %d %s %d" % [actor, pose, frame])
				var surface := motion.palm_surface(TENNIS_VISUAL.RACKET_SIDE)
				var palm_error: Vector3 = court.rackets[actor].global_position - (surface[0] as Vector3)
				_check(palm_error.is_finite() and palm_error.length() < 0.030 and palm_error.dot(surface[1]) > 0.0,
					"racket remains in the palm envelope %d %s %d" % [actor, pose, frame])
				var skeleton := motion.experimental_skeleton
				for body_name in ["Hips", "Chest"]:
					var body_bone := skeleton.find_bone(body_name)
					var body_rotation := skeleton.get_bone_pose_rotation(body_bone)
					if previous_rotations.has(body_bone):
						_check(rad_to_deg(previous_rotations[body_bone].angle_to(body_rotation)) <= 4.52,
							"continuous weight transfer %d %s %s" % [actor, pose, body_name])
					previous_rotations[body_bone] = body_rotation
				for suffix: String in [".R", ".L"]:
					_check(motion.wrist_bend(1.0 if suffix == ".R" else -1.0) <= TENNIS_VISUAL.WRIST_LIMIT + 0.01, "anatomical wrist bend %d %s %s" % [actor, pose, suffix])
					for entry in [["UpperArm", 520.0], ["Forearm", 420.0], ["Hand", 220.0]]:
						var bone := skeleton.find_bone(String(entry[0]) + suffix)
						var turned := skeleton.get_bone_pose_rotation(bone)
						if previous_rotations.has(bone):
							var previous: Quaternion = previous_rotations[bone]
							_check(rad_to_deg(previous.angle_to(turned)) <= float(entry[1]) / 120.0 + 0.02,
								"continuous arm rotation %d %s %s%d" % [actor, pose, suffix, bone])
						previous_rotations[bone] = turned
				var head_pose := skeleton.global_transform * skeleton.get_bone_global_pose(skeleton.find_bone("Head"))
				var head_center := head_pose.origin + head_pose.basis.y.normalized() * 0.22
				for rim in range(16):
					var angle := TAU * rim / 16.0
					var center: Vector3 = court.rackets[actor].get_meta("head_center")
					var radii: Vector2 = court.rackets[actor].get_meta("head_radius")
					var at: Vector3 = court.rackets[actor].to_global(center + Vector3(cos(angle) * (radii.x + 0.012), sin(angle) * (radii.y + 0.012), 0))
					clearance = minf(clearance, at.distance_to(head_center) - 0.25)
				var valid := true
				for bone in range(skeleton.get_bone_count()):
					var transform := skeleton.get_bone_global_pose(bone)
					valid = valid and transform.origin.is_finite() and transform.basis.is_finite()
				_check(valid, "finite skeleton %d %s %d" % [actor, pose, frame])
				if _capture and not _sequence and actor == 1:
					_camera.look_at_from_position(player.global_position + player.global_basis * Vector3(2.4, 1.3, 3.0), player.global_position + Vector3.UP * 0.75)
					if _hands:
						var grip_at: Vector3 = motion.palm_surface(TENNIS_VISUAL.RACKET_SIDE)[0]
						_camera.fov = 28.0
						_camera.look_at_from_position(grip_at + player.global_basis * Vector3(0.40, 0.20, 0.60), grip_at)
					await process_frame
					if frame in [30, 59]:
						await RenderingServer.frame_post_draw
						_check(root.get_texture().get_image().save_png(_output.path_join("%s-%02d.png" % [pose, frame])) == OK, "saved close-up %s %d" % [pose, frame])
						if _hands and frame == 59 and pose in ["pronto", "forehand-carga", "backhand-carga", "saque-contato"]:
							var palm_frame := motion.palm_surface(TENNIS_VISUAL.RACKET_SIDE)
							var center: Vector3 = palm_frame[0]
							var normal: Vector3 = palm_frame[1]
							var fingers: Vector3 = palm_frame[2]
							var across := fingers.cross(-normal).normalized()
							var views := {"palma": normal, "dorso": -normal,
								"polegar": across + normal * 0.35, "dedos": fingers + normal * 0.35}
							for view in views:
								var offset := (views[view] as Vector3).normalized() * 0.76
								_camera.look_at_from_position(center + offset, center)
								await process_frame
								await RenderingServer.frame_post_draw
								_check(root.get_texture().get_image().save_png(_output.path_join("%s-%s.png" % [pose, view])) == OK, "saved hand detail %s %s" % [pose, view])
			for hand in court.palms[actor]:
				_check(not hand.visible, "no duplicate hands %d %s" % [actor, pose])
			_check(clearance >= 0.0, "racket clears head %d %s (%.3f m)" % [actor, pose, clearance])
	# Local roster can shrink and grow without leaving mismatched controllers.
	court._prepare_players(2)
	_check(court.tennis_visuals.size() == 2, "singles visual roster")
	court._prepare_players(4)
	court._reset_point()
	_check(court.tennis_visuals.size() == 4, "doubles visual roster")
	await _verify_forehand_contact()
	await _verify_smash()
	_verify_defense_input()
	await _verify_serve_hold()
	if _sequence:
		await _capture_forehand_sequence()
	print("TENNIS_ANIMATION_VERIFY ", JSON.stringify({"checks": checks, "failures": failures, "poses": CASES.size(), "players": 4}))
	quit(0 if failures.is_empty() else 1)

func _verify_defense_input() -> void:
	# Exercise the match's actual right-stick handler and movement timer,
	# rather than injecting a laboratory animation state.
	court.simple = false
	court.state = "rally"
	court.zone_owner = -1
	for actor in [0, 1]:
		for direction in [Vector2.RIGHT, Vector2.LEFT, Vector2.UP, Vector2.DOWN]:
			court.last_hit = 1 - court._team(actor)
			court.athletes[actor].position = Vector3(0, 0, court._side(actor) * 6.0)
			court.ball.position = Vector3(30, 1, 0)
			court.velocity = Vector3.ZERO
			court.energy[actor] = 100.0
			court.trick_cooldown[actor] = 0.0
			court._update_racket(actor, 0.0)
			court._stick_trick(actor, Vector2.ZERO)
			court._stick_trick(actor, direction)
			_check(court.trick_left[actor] > 0.0, "right stick starts the match defense")
			var peak_angle := 0.0
			var frames := ceili((float(court.trick_duration[actor]) + 0.65) * 120.0)
			for frame in frames:
				court._advance_trick(actor, 1.0 / 120.0)
				var physical: Transform3D = court.athletes[actor].transform
				var ball_before: Vector3 = court.ball.position
				court._update_racket(actor, 1.0 / 120.0)
				_check(court.athletes[actor].transform.is_equal_approx(physical) and court.ball.position == ball_before, "match roll preserves player and ball physics")
				peak_angle = maxf(peak_angle, court.tennis_visuals[actor].roll_angle)
				if court.tennis_visuals[actor].roll_active:
					_check(court.tennis_visuals[actor].roll_clearance >= 0.006, "match roll clears the court")
			_check(peak_angle > TAU - 0.01, "right-stick defense uses the complete ground roll in the match")
			_check(not court.tennis_visuals[actor].roll_active, "match defense recovers after rolling")

func _verify_serve_hold() -> void:
	for actor in [0, 1]:
		court.server = actor
		court._reset_point()
		var animator := MOTION.from_rig(court.rigs[actor]) as MOTION
		for frame in 90:
			court._update_racket(actor, 1.0 / 120.0)
			var palm := animator.palm_surface(TENNIS_VISUAL.FREE_SIDE)
			var center: Vector3 = palm[0] + palm[1] * court.R
			_check(court.ball.position.distance_to(center) < 0.0001, "waiting serve ball touches the actual free palm on both court sides")
		var skeleton := animator.experimental_skeleton
		var calibrated: float = court._calibrated_serve_toss_height()
		var hip := skeleton.find_bone("Hips")
		var hip_position := skeleton.get_bone_pose_position(hip)
		skeleton.set_bone_pose_position(hip, hip_position + Vector3.UP * 0.08)
		_check(is_equal_approx(court._calibrated_serve_toss_height(), calibrated), "toss calibration is independent of the animated hip")
		skeleton.set_bone_pose_position(hip, hip_position)
		var right_foot: Vector3 = court.athletes[actor].to_local(skeleton.global_transform * skeleton.get_bone_global_pose(skeleton.find_bone("Foot.R")).origin)
		var left_foot: Vector3 = court.athletes[actor].to_local(skeleton.global_transform * skeleton.get_bone_global_pose(skeleton.find_bone("Foot.L")).origin)
		_check(right_foot.z - left_foot.z > 0.08, "serve starts with a stable staggered base")
		_check(not court.tennis_visuals[actor].support_active, "serving hand holds ball instead of racket throat")
		court.lan.target_positions = court.athletes.map(func(player): return player.position)
		court.lan.target_ball = court.ball.position + Vector3.UP * 0.5
		court.lan.render_client(1.0 / 60.0)
		var client_palm := animator.palm_surface(TENNIS_VISUAL.FREE_SIDE)
		_check(court.ball.position.distance_to(client_palm[0] + client_palm[1] * court.R) < 0.0001, "LAN interpolation cannot detach waiting ball from hand")
		var held: Vector3 = court.ball.position
		court._press(actor, 0)
		_check(court.state == "toss" and court.ball.position.distance_to(held) < 0.0001, "toss begins without teleporting the held ball")
		_check(court._toss_position(0.0).distance_to(held) < 0.0001, "toss trajectory starts at the actual hand")
		_check(court._toss_position(1.0 / 120.0).distance_to(held) < 0.10, "first released ball frame is continuous")
		var peak: Vector3 = court.athletes[actor].position + Vector3(court.TOSS_LATERAL * court._side(actor), court.serve_toss_height + 0.5 * court.TOSS_SPEED * court.TOSS_PEAK, -court._side(actor) * 0.3)
		_check(court._toss_position(court.TOSS_PEAK).distance_to(peak) < 0.0001, "held-ball release preserves serve apex and ideal timing")
		_check(peak.y >= 1.40 and peak.y <= 1.65, "toss apex fits the athlete and racket %d (%.5f m)" % [actor, peak.y])
		_check(court._toss_position(1.16 + court.SERVE_CONTACT).y > court.R,
			"last accepted serve remains above the court")
		court.toss = 0.20
		court.ball.position = court._toss_position(court.toss)
		var released: Vector3 = court.ball.position
		court._update_racket(actor, 1.0 / 120.0)
		_check(court.ball.position.is_equal_approx(released), "released ball no longer follows hand")
		var snapshot: Dictionary = court._lan_snapshot()
		var origin: Vector3 = court.serve_toss_origin
		var toss_height: float = court.serve_toss_height
		court.serve_toss_valid = false
		court._apply_lan_snapshot(snapshot)
		_check(court.serve_toss_valid and court.serve_toss_origin.is_equal_approx(origin), "LAN preserves hand release origin")
		_check(is_equal_approx(court.serve_toss_height, toss_height), "LAN preserves calibrated toss height")
		# Trace the authored service motion at physics cadence, including the
		# instant when the match releases the ball. This uses the real rig and
		# racket rather than comparing against the authored hand target.
		court.serve_pending = false
		var last_head := Vector3.INF
		var max_head_step := 0.0
		var max_head_frame := -1
		# A jump is a step much larger than the one before. The authored swing
		# starts at frame 78 with a change of 0.042 m on the 0.31 m arm (the old
		# limit was 0.08 m per step); the 1.45 arm reaches a higher contact, so
		# the same swing is faster: 0.053 m change, 0.10 m step.
		var last_step := -1.0
		var max_step_change := 0.0
		for frame in range(89):
			court.toss = court.TOSS_PEAK + court.SERVE_CONTACT if frame == 85 else frame / 120.0
			if frame == 72:
				court.serve_pending = true
				court.serve_hit_at = court.toss + court.SERVE_CONTACT
			court.ball.position = court._toss_position(court.toss)
			court._update_racket(actor, 1.0 / 120.0)
			var head: Vector3 = court.rackets[actor].to_global(court.rackets[actor].get_meta("head_center", Vector3.ZERO))
			if last_head.is_finite():
				var head_step := head.distance_to(last_head)
				if last_step >= 0.0 and frame != 85:
					max_step_change = maxf(max_step_change, absf(head_step - last_step))
				last_step = head_step
				if head_step > max_head_step:
					max_head_step = head_step
					max_head_frame = frame
			last_head = head
			if frame in [76, 78, 80, 82] and _capture and actor == 0:
				var view_center: Vector3 = court.athletes[actor].global_position + Vector3.UP * 1.0
				_camera.look_at_from_position(view_center + court.athletes[actor].global_basis * Vector3(2.8, 0.55, 0.55), view_center)
				await process_frame
				await RenderingServer.frame_post_draw
				_check(root.get_texture().get_image().save_png(_output.path_join("saque-sequencia-%03d.png" % frame)) == OK,
					"saved serve swing frame")
			if frame in [84, 85]:
				var gap := TENNIS_VISUAL.forehand_string_gap(court.rackets[actor], court.ball.position, true)
				if frame == 85:
					_check(gap < INF and absf(gap - court.R) < 0.012, "serve contacts strings at the physics event, actor %d, apex %.4f, gap %.4f" % [actor, peak.y, gap])
				print("SERVE_STRING_GAP actor=", actor, " frame=", frame, " gap=", gap, " radius=", court.R)
			if frame == 85 and _capture and actor == 0:
				var player: Node3D = court.athletes[actor]
				var center: Vector3 = player.global_position + Vector3.UP * 1.0
				_camera.look_at_from_position(center + player.global_basis * Vector3(2.8, 0.55, 0.55), center)
				await process_frame
				await RenderingServer.frame_post_draw
				_check(root.get_texture().get_image().save_png(_output.path_join("saque-impacto-real.png")) == OK,
					"saved continuous serve impact")
		_check(max_head_step < 0.12 and max_step_change < 0.06, "serve racket head has no abrupt position jump (step %.3f m at frame %d, change %.3f m)" % [max_head_step, max_head_frame, max_step_change])
		print("SERVE_HEAD_STEP actor=", actor, " frame=", max_head_frame, " max=", max_head_step)
		if _capture and actor == 0:
			var player: Node3D = court.athletes[actor]
			var center: Vector3 = player.global_position + Vector3.UP * 1.0
			_camera.look_at_from_position(center + player.global_basis * Vector3(2.8, 0.55, 0.55), center)
			for instant: float in [0.0, 0.30, court.TOSS_PEAK, court.TOSS_PEAK + court.SERVE_CONTACT]:
				court.toss = instant
				court.serve_pending = instant > court.TOSS_PEAK
				court.serve_hit_at = court.TOSS_PEAK + court.SERVE_CONTACT
				court.ball.position = court._toss_position(instant)
				court._update_racket(actor, 1.0 / 120.0)
				await process_frame
				await RenderingServer.frame_post_draw
				_check(root.get_texture().get_image().save_png(_output.path_join("saque-lancamento-%03d.png" % roundi(instant * 100))) == OK,
					"saved serve trajectory")


func _verify_forehand_contact() -> void:
	court.ball.show()
	var offsets := {"baixa": Vector3(0.55, 0.55, 0.39), "media": Vector3(0.56, 0.91, 0.43),
		"alta": Vector3(0.53, 1.30, 0.43), "perto": Vector3(0.40, 0.79, 0.30),
		"estendida": Vector3(0.75, 0.97, 0.43)}
	for actor in [0, 1]:
		for side in [1.0, -1.0]:
			for sample in offsets:
				court._reset_point()
				court.zone_owner = -1
				court.state = "rally"
				court.crossed = true
				court.service_flight = false
				court.last_hit = 1 - court._team(actor)
				court.incoming_kind = 0
				court.incoming_power = 0.2
				court.charging[actor] = true
				court.held[actor] = true
				court.shot_kind[actor] = 0
				var player: Node3D = court.athletes[actor]
				# side > 0 is the forehand: the ball on the racket hand's side (-X for
				# the right-handed athlete, TENNIS_VISUAL.RACKET_SIDE), which is the
				# court's stroke side the game reads from the ball.
				var lateral: float = side * TENNIS_VISUAL.RACKET_SIDE
				var contact_at: Vector3 = player.to_global(Vector3((minf(offsets[sample].x, 0.55) if side < 0.0 else offsets[sample].x) * lateral, offsets[sample].y, offsets[sample].z))
				court.ball.global_position = contact_at
				court.velocity = Vector3(0.0, -0.2, court._side(actor) * 15.0)
				var incoming: Vector3 = court.velocity
				for frame in 12:
					court._update_racket(actor, 1.0 / 120.0)
				var serial: int = court.smoke_hits
				court._try_hit(actor)
				var hit: bool = court.smoke_hits == serial + 1 and court.velocity.dot(incoming) < 0.0
				_check(hit and court.ball.global_position.is_equal_approx(contact_at), "forehand changes velocity exactly once at the same world point")
				var gap := TENNIS_VISUAL.forehand_string_gap(court.rackets[actor], contact_at, true)
				print("FOREHAND_CONTACT ", actor, " ", sample, " gap=", gap, " radius=", court.R)
				_check(absf(gap - court.R) <= 0.025, "rally string contact %d %s %.0f" % [actor, sample, side])
				var snapshot: Dictionary = court._lan_snapshot()
				_check(snapshot.forehand_contact.get("serial", -1) == court.smoke_hits
					and snapshot.forehand_contact.get("at", Vector3.INF).is_equal_approx(contact_at)
				and float(snapshot.forehand_contact.get("side", 0.0)) == lateral, "LAN snapshot carries the authoritative contact")
				court.forehand_contact_event.clear()
				court._apply_lan_snapshot(snapshot)
				_check(float(court.forehand_contact_event.get("side", 0.0)) == lateral,
					"LAN restores the stroke side for the remote pose")
				if _capture and not _sequence and actor == 0:
					for view: String in ["frente", "lado"]:
						var direction := Vector3(0.0, 0.18, 1.7) if view == "frente" else Vector3(1.7, 0.18, 0.0)
						_camera.look_at_from_position(contact_at + player.global_basis * direction, contact_at.lerp(player.global_position + Vector3.UP * 0.9, 0.35))
						await process_frame
						await RenderingServer.frame_post_draw
						_check(root.get_texture().get_image().save_png(_output.path_join("impacto-%s-%s-%s.png" % ["forehand" if side > 0 else "backhand", sample, view])) == OK, "saved real forehand contact")

func _verify_smash() -> void:
	const DT := 1.0 / 120.0
	var inside := 0
	var outside := 0
	var measure_cpu := "--cpu" in OS.get_cmdline_user_args()
	var preparation := PackedFloat64Array()
	var charge := PackedFloat64Array()
	var impact := PackedFloat64Array()
	var samples := {
		"central": Vector3(0.32, 1.68, 0.30),
		"alto": Vector3(0.32, 1.78, 0.30),
		"lateral": Vector3(0.46, 1.68, 0.30),
		"frente": Vector3(0.32, 1.68, 0.44),
		"perto": Vector3(0.22, 1.68, 0.24),
	}
	for actor in [0, 1]:
		for sample in samples:
			court._reset_point()
			court.state = "rally"
			court.crossed = true
			court.last_hit = 1 - court._team(actor)
			court.chance_owner = court._team(actor)
			var player: Node3D = court.athletes[actor]
			court.chance_position = player.position
			# Authored toward the racket hand (+X was the left hand's side).
			var contact := player.to_global(samples[sample] * Vector3(TENNIS_VISUAL.RACKET_SIDE, 1, 1))
			court.ball.global_position = contact
			court.velocity = Vector3(0, -2, court._side(actor) * 10.0)
			for frame in 24:
				court._update_racket(actor, DT)
			var early_gap := TENNIS_VISUAL.forehand_string_gap(court.rackets[actor], contact)
			_check(early_gap < 0.36, "smash preparation raises the racket before the player charges")
			court.charging[actor] = true
			court.held[actor] = true
			court.shot_kind[actor] = 2
			for frame in 12:
				_timed_racket(actor, DT, measure_cpu, charge)
			var full_preparation := TENNIS_VISUAL.forehand_string_gap(court.rackets[actor], contact)
			_check(full_preparation < 0.36, "charged smash preparation on court side %d (%s): %.1f mm from the strings" %
				[actor, sample, full_preparation * 1000.0])
			print("SMASH_PREPARATION actor=", actor, " sample=", sample, " before_input=", early_gap, " full=", full_preparation)
			var serial: int = court.smoke_hits
			court._try_hit(actor)
			_check(court.smoke_hits == serial + 1 and court.serve_pose[actor] > 0.37
				and court.velocity.z * court._side(actor) < 0.0, "high chance ball triggers a smash")
			var event: Dictionary = court._lan_snapshot().forehand_contact
			_check(event.get("overhead", false) and event.get("at", Vector3.INF).is_equal_approx(contact)
				and court.ball.global_position.is_equal_approx(contact), "smash sends the physical contact point to LAN")
			_timed_racket(actor, DT, measure_cpu, impact)
			var gap := TENNIS_VISUAL.forehand_string_gap(court.rackets[actor], contact, true)
			var nearest := TENNIS_VISUAL.forehand_string_gap(court.rackets[actor], contact)
			_check(absf(gap - court.R) <= 0.025, "smash contacts the string bed on court side %d (%s)" % [actor, sample])
			var racket: Node3D = court.rackets[actor]
			var strings_center: Vector3 = racket.get_meta("head_center")
			var outline: Vector2 = racket.get_meta("head_radius") - Vector2.ONE * 0.012
			var local_offset := racket.to_local(contact) - strings_center
			var radial := Vector2(local_offset.x / outline.x, local_offset.y / outline.y).length()
			if radial <= 1.0:
				inside += 1
			else:
				outside += 1
			print("SMASH_STRING_GAP actor=", actor, " sample=", sample, " gap=", gap, " nearest=", nearest, " radius=", court.R,
				" offset=", local_offset * racket.global_basis.get_scale(), " ellipse_ratio=", radial)
			var motion := MOTION.from_rig(court.rigs[actor]) as MOTION
			var body = court.tennis_visuals[actor].body
			print("SMASH_REACH actor=", actor, " sample=", sample,
				" shoulder_to_ball=", motion.experimental_shoulder(1.0).distance_to(contact),
				" upper_and_forearm=", motion.experimental_arm_length(1.0))
			var left: float = body.sole_height(motion.experimental_skeleton, player, -1.0)
			var right: float = body.sole_height(motion.experimental_skeleton, player, 1.0)
			_check(minf(left, right) >= -0.005 and minf(left, right) <= 0.020,
				"smash retains foot support on court side %d (%s)" % [actor, sample])
			print("SMASH_SOLE actor=", actor, " sample=", sample, " left=", left, " right=", right)
			if _capture:
				var center := player.global_position + Vector3.UP * 1.0
				for view in ["frente", "lado"]:
					var direction := Vector3(0.0, 0.15, 3.2) if view == "frente" else Vector3(3.2, 0.15, 0.0)
					_camera.look_at_from_position(center + player.global_basis * direction, center)
					await process_frame
					await RenderingServer.frame_post_draw
					_check(root.get_texture().get_image().save_png(_output.path_join("smash-impacto-%d-%s-%s.png" % [actor, sample, view])) == OK,
						"saved smash contact frame")
	print("SMASH_CONTACT_COVERAGE inside=", inside, " outside=", outside)
	if measure_cpu:
		_report_smash_cpu("preparacao", preparation)
		_report_smash_cpu("carga", charge)
		_report_smash_cpu("impacto", impact)

func _timed_racket(actor: int, dt: float, measure_cpu: bool, values: PackedFloat64Array) -> void:
	var start := Time.get_ticks_usec() if measure_cpu else 0
	court._update_racket(actor, dt)
	if measure_cpu:
		values.push_back(float(Time.get_ticks_usec() - start))

func _report_smash_cpu(stage: String, values: PackedFloat64Array) -> void:
	values.sort()
	var total := 0.0
	for value in values:
		total += value
	print("TENIS_CPU %s · %d amostras · média %.3f ms · p95 %.3f ms" % [
		stage, values.size(), total / values.size() / 1000.0, values[int(values.size() * 0.95)] / 1000.0])

func _capture_forehand_sequence(moving := false) -> void:
	const DT := 1.0 / 120.0
	const APPROACH_TICKS := 24
	var actor := 0
	var player: Node3D = court.athletes[actor]
	for view: String in ["frente", "lado"]:
		court._reset_point()
		court.state = "rally"
		court.crossed = true
		court.service_flight = false
		court.last_hit = 1 - court._team(actor)
		court.incoming_kind = 0
		court.incoming_power = 0.2
		court.charging[actor] = true
		court.held[actor] = true
		court.shot_kind[actor] = 0
		court.motion[actor] = Vector2.ZERO
		var local_point := Vector3(0.56, 0.91, 0.43)
		var start := player.global_position
		var lateral := player.global_basis.x.normalized()
		var travel := 0.35 if moving else 0.0
		var contact_at := player.to_global(local_point) + lateral * travel
		var approach_time := APPROACH_TICKS * DT
		var end_velocity := Vector3(0.0, -0.8, court._side(actor) * 9.0)
		var start_velocity: Vector3 = end_velocity + Vector3.UP * court.G * approach_time
		court.velocity = start_velocity
		court.ball.global_position = contact_at - start_velocity * approach_time + Vector3.UP * (0.5 * court.G * approach_time * approach_time)
		var camera_offset := Vector3(-0.3, 0.55, 3.4) if view == "frente" else Vector3(3.6, 0.55, 0.10)
		var center := player.global_position + lateral * travel * 0.5 + Vector3.UP * 0.83
		_camera.fov = 32.0
		_camera.look_at_from_position(center + player.global_basis * camera_offset, center)
		court._update_racket(actor, 0.0)
		var serial: int = court.smoke_hits
		var preview_seen := false
		for tick in range(97 if moving else 73):
			if moving:
				var approach := smoothstep(0.0, float(APPROACH_TICKS), float(tick))
				var recovery := smoothstep(32.0, 96.0, float(tick))
				var old := player.global_position
				player.global_position = start + lateral * travel * (approach - recovery)
				var velocity := (player.global_position - old) / DT
				court.motion[actor] = Vector2(velocity.x, velocity.z)
				court.rigs[actor].drive(velocity.length(), true, 0.0, court._athlete_animation(actor))
			if tick > 0:
				court.time += DT
				court._step_ball(DT)
			preview_seen = preview_seen or not court._forehand_anticipation(actor).is_empty()
			court.swing_time[actor] = maxf(0.0, court.swing_time[actor] - DT)
			court._update_racket(actor, DT)
			if tick == APPROACH_TICKS:
				court._try_hit(actor)
				_check(court.smoke_hits == serial + 1 and court.ball.global_position.distance_to(contact_at) < 0.002,
					"sequence changes direction on its scheduled contact frame")
				var gap := TENNIS_VISUAL.forehand_string_gap(court.rackets[actor], court.ball.global_position, true)
				_check(absf(gap - court.R) <= 0.025, "sequence meets the string bed before follow-through")
				if moving:
					var motion := MOTION.from_rig(court.rigs[actor]) as MOTION
					var body = court.tennis_visuals[actor].body
					var left: float = body.sole_height(motion.experimental_skeleton, court.rigs[actor], -1.0)
					var right: float = body.sole_height(motion.experimental_skeleton, court.rigs[actor], 1.0)
					var support := minf(left, right)
					print("TENNIS_MOVING_SUPPORT %s %.3f m" % [view, support])
					_check(support >= -0.005 and support <= 0.020, "moving forehand keeps support at impact")
			if _capture and tick % 4 == 0:
				await process_frame
				await RenderingServer.frame_post_draw
				var path := _output.path_join("sequencia-%s-%03d.png" % [view, tick / 4])
				_check(root.get_texture().get_image().save_png(path) == OK, "saved sequence frame")
		if moving:
			_check(player.global_position.distance_to(start) < 0.01, "sequence recovers its lateral position")
		_check(preview_seen, "sequence previews the incoming ball before contact")
