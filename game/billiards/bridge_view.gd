extends Node3D
## Local first-person view of the bridge hand and cue.
## Uses the same sculpted, articulated 3-bone skinned FP_VIEW_ARM as first-person
## basketball, posed in a realistic open bridge cradling the cue shaft in the
## thumb-index V-groove while the cue slides independently.
const T := preload("res://game/billiards/table.gd")
const P := preload("res://game/billiards/physics.gd")
const FP_VIEW_ARM := preload("res://game/avatar/fp_view_arm.gd")
const AVATAR_LOOK := preload("res://game/avatar/avatar_look.gd")

const HAND_SCALE := 0.78
const WRIST_OFFSET := 0.070
## Saddle point between the left thumb and index knuckle in _hand_node space
## (unscaled FP_VIEW_ARM units: -X is screen-right/thumb side, +Y is toward
## fingertips, -Z is dorsal/upward).
const V_GROOVE_LOCAL := Vector3(-0.048, 0.014, -0.025)
const CUE_SHAFT_RADIUS := 0.0075

var palm := Node3D.new()
var shaft: Node3D
var distance := 0.28
var skin := StandardMaterial3D.new()

var _hand_rig: Node3D
var _hand_node: Node3D
var _fp_arm: FP_VIEW_ARM
var _last_wrist_key := ""

func setup(cue: Node3D, look: Dictionary = {}) -> void:
	shaft = cue.duplicate() as Node3D
	add_child(shaft)
	add_child(palm)
	skin.roughness = 0.72

	_hand_rig = Node3D.new()
	_hand_rig.name = "BridgeHandRig"
	_hand_rig.scale = Vector3.ONE * HAND_SCALE
	palm.add_child(_hand_rig)

	_hand_node = Node3D.new()
	_hand_node.name = "BridgeHandNode"
	_hand_rig.add_child(_hand_node)

	var wrist_info := _extract_wrist_accessory(look)
	_last_wrist_key = String(wrist_info.key)

	_fp_arm = FP_VIEW_ARM.new()
	_fp_arm.name = "BridgeFPArm"
	_hand_rig.add_child(_fp_arm)
	_fp_arm.setup(-1.0, WRIST_OFFSET, skin, _hand_node, String(wrist_info.part), wrist_info.colors)
	_fp_arm.pose_billiards_bridge(0.0, 0.0)
	hide()

static func _extract_wrist_accessory(look: Dictionary) -> Dictionary:
	if look.is_empty():
		return {"key": "", "part": "", "colors": []}
	var cleaned: Dictionary = AVATAR_LOOK.clean(look)
	var wrist_item := String(cleaned.get("equipped", {}).get("pulsos", ""))
	if wrist_item.is_empty():
		return {"key": "", "part": "", "colors": []}
	var item_def: Dictionary = AVATAR_LOOK.CATALOG.get(wrist_item, {})
	return {
		"key": wrist_item,
		"part": String(item_def.get("part", wrist_item)),
		"colors": item_def.get("colors", [Color("#30354b")]),
	}

static func clearance(at: Vector3) -> float:
	return minf(P.HALF.x - absf(at.x), P.HALF.y - absf(at.z))

static func surface(at: Vector3) -> float:
	return T.H + 0.060 * (1.0 - smoothstep(0.14, 0.24, clearance(at)))

static func _near_pocket(at: Vector3, margin: float) -> bool:
	var p2 := Vector2(at.x, at.z)
	for pocket: Vector2 in P.POCKETS:
		if p2.distance_to(pocket) < margin:
			return true
	return false

func pose(white: Vector3, flat: Vector3, strike: Vector3, pull: float, tint: Color, dt: float, solids: Array, look: Dictionary = {}) -> void:
	skin.albedo_color = tint
	if not look.is_empty() and _fp_arm != null:
		var wrist_info := _extract_wrist_accessory(look)
		var key := String(wrist_info.key)
		if key != _last_wrist_key:
			_last_wrist_key = key
			_fp_arm.set_wrist_accessory(String(wrist_info.part), wrist_info.colors)

	shaft.basis = Basis.looking_at(strike, Vector3.UP, true)
	shaft.position = white - flat * P.R + Vector3.UP * 0.003 - strike * pull
	palm.basis = Basis.looking_at(flat, Vector3.UP)

	var goal := 0.22
	var fallback := 0.22
	var has_fallback := false
	for i in 12:
		var trial := 0.30 - i * 0.01
		var sample := white - flat * trial
		if clearance(sample) < -0.135:
			continue
		var blocked := false
		for ball in solids:
			if sample.distance_to(ball.c) < 0.145:
				blocked = true
				break
		if blocked:
			continue
		if not has_fallback:
			fallback = trial
			has_fallback = true
		if _near_pocket(sample, 0.095):
			continue
		goal = trial
		break
	if goal == 0.22 and has_fallback:
		goal = fallback

	distance = move_toward(distance, goal, dt * 1.8) if visible else goal
	var base := white - flat * distance
	base.y = surface(base)
	if _near_pocket(base, 0.115):
		base.y = maxf(base.y, T.H + 0.056)
	palm.position = base

	if _fp_arm != null:
		var along := maxf(0.0, distance - P.R)
		var cue_y := white.y + 0.003 - strike.y * along
		var cue_local_y := clampf(cue_y - base.y, 0.014, 0.095)
		var arch := smoothstep(0.028, 0.070, cue_local_y)

		# Left hand open-bridge basis in palm local space:
		# Base flat left hand: +X = screen-left, +Y = forward (-Z), +Z = palm down (-Y).
		var flat_left := Basis(Vector3(-1.0, 0.0, 0.0), Vector3(0.0, 0.0, -1.0), Vector3(0.0, -1.0, 0.0))
		# Ergonomic open-bridge orientation: slight inward yaw toward cue line,
		# upward arch at the knuckles, and gentle pronation so the pinky side
		# settles toward the cloth while the thumb-index V rises under the cue.
		var yaw := Basis(Vector3.UP, -0.20)
		var pitch := Basis(Vector3.RIGHT, lerpf(0.18, 0.34, arch))
		var roll := Basis(Vector3.FORWARD, 0.08)
		var hand_basis := (yaw * pitch * roll * flat_left).orthonormalized()

		# Position the wrist so the thumb-index V-groove lands directly under
		# the cue shaft centerline (zero clipping, zero sideways detachment).
		var target_v := Vector3(0.0, (cue_local_y - CUE_SHAFT_RADIUS) / HAND_SCALE, 0.0)
		var v_from_wrist := hand_basis * (Vector3(0.0, WRIST_OFFSET, 0.0) + V_GROOVE_LOCAL)
		var wrist := target_v - v_from_wrist
		wrist.y = maxf(wrist.y, 0.012 / HAND_SCALE)

		# Keep forearm and upper arm at natural 1:1 anatomical rest length
		# (0.35 in hand_rig space) so the arm never looks stretched from higher angles.
		var elbow := wrist + Vector3(-0.21, 0.04 + 0.03 * arch, 0.27).normalized() * 0.35
		var shoulder := elbow + Vector3(-0.14, 0.19, 0.26).normalized() * 0.35

		var pose_dt := dt if visible else 0.0
		_fp_arm.pose_billiards_bridge(arch, pose_dt)
		_fp_arm.update_pose(shoulder, elbow, wrist, hand_basis, true, 0.0, pose_dt)
	show()
