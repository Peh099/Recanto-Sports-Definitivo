extends RefCounted
## The athletes' hands at the pool table, seen in third person. The avatar's
## own mitten hands (one bone for all four fingers, drawn oversized) are folded
## away inside the wrist and the sculpted, articulated FP_VIEW_ARM hand of the
## first-person bridge is drawn on each wrist instead: five fingers, a real cue
## grip (fingers and thumb around the cue) and a real open bridge.
##
## Hand frame (as FP_VIEW_ARM): +Y from the wrist toward the fingertips, +Z out
## of the palm, the thumb on +X for a right hand (fp side +1), -X for a left one.
## On the avatar rig ".L" (side -1) is the athlete's right arm, so the fp side
## of avatar side s is -s.
const FP_VIEW_ARM := preload("res://game/avatar/fp_view_arm.gd")
const AVATAR_LOOK := preload("res://game/avatar/avatar_look.gd")
const HAND_WEAR := preload("res://game/billiards/hand_wear.gd")
const ARM_TAPER := preload("res://game/billiards/arm_taper.gd")
## Hand size against the real-size FP_VIEW_ARM model: matches the avatar's
## forearm at the wrist (ATHLETE_SCALE 1.32 cartoon proportions).
const SCALE := 0.92
## From the wrist joint to the hand node (FP_VIEW_ARM units).
const WRIST_OFFSET := 0.070
## Bridge V-groove between thumb and index knuckle of the left hand, hand-node
## space (bridge_view.gd V_GROOVE_LOCAL); mirrored for a right hand.
const V_GROOVE := Vector3(-0.048, 0.014, -0.025)
## Middle of the palm surface, hand-node space.
const PALM := Vector3(0.0, -0.020, 0.022)
## Length of the thin forearm stub the hand comes out of the avatar's forearm
## with (FP_VIEW_ARM units): it starts hidden inside it (arm_taper.gd).
const STUB := 0.09

## Fallback skin when the avatar has no skin material of its own.
var skin := StandardMaterial3D.new()
var _rigs := {}
var _nodes := {}
var _arms := {}
var _grip_center := Vector3.ZERO

## The material the avatar [param model]'s skin is drawn with (its
## Recanto_Skin surface, spatial_athlete_face.gdshader: tone, roughness and
## the cartoon light with its ink contour), made fit for a hand: the shader
## reads the body's rest position from UV/UV2 (face, hairline, shoe lining,
## foot tuck), which the hand mesh does not have, so those are turned off.
## Null when the model has no such surface.
static func skin_material_of(model: Node) -> Material:
	for mesh: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
		if mesh.mesh == null:
			continue
		for surface in mesh.mesh.get_surface_count():
			var source := mesh.mesh.surface_get_material(surface)
			if source == null or not String(source.resource_name).begins_with("Recanto_Skin"):
				continue
			var drawn := mesh.get_active_material(surface)
			if drawn is ShaderMaterial:
				var hand := (drawn as ShaderMaterial).duplicate() as ShaderMaterial
				for off in [["lining_below", -1.0], ["foot_tuck_below", -1.0], ["foot_cut_below", -1.0], ["hair_cap", 0.0], ["blush_strength", 0.0]]:
					hand.set_shader_parameter(off[0], off[1])
				return hand
			if drawn is BaseMaterial3D:
				return drawn
	return null

static func fp_side(side: float) -> float:
	return -signf(side)

## Builds both hands under [param parent] (they follow its visibility; their
## transform is global).
## [param model] is the avatar: the hands take its own skin material
## (skin_material_of), [param tint] only when it has none. With its [param
## skeleton] (after arm_taper.gd) the wrist items clear its sleeves.
func build(parent: Node3D, look: Dictionary, tint: Color, model: Node = null, skeleton: Skeleton3D = null) -> void:
	skin.roughness = 0.76
	skin.albedo_color = tint
	var drawn := skin_material_of(model) if model != null else null
	var material: Material = drawn if drawn != null else skin
	var wrist := _glove(look)
	var watch := ARM_TAPER.watch_source(model, skeleton, String(wrist.part)) if skeleton != null else {}
	for side in [-1.0, 1.0]:
		var rig := Node3D.new()
		rig.name = "Mao3P" + (".R" if side > 0.0 else ".L")
		rig.top_level = true
		parent.add_child(rig)
		var node := Node3D.new()
		rig.add_child(node)
		var arm := FP_VIEW_ARM.new()
		arm.narrow_forearm = true
		rig.add_child(arm)
		arm.setup(fp_side(side), WRIST_OFFSET, material, node)
		var sleeve := PackedFloat32Array()
		if skeleton != null and not String(wrist.part).is_empty():
			sleeve = ARM_TAPER.cloth_radii(model, skeleton, ".R" if side > 0.0 else ".L")
			for i in sleeve.size():
				sleeve[i] /= SCALE
		HAND_WEAR.dress(arm, String(wrist.part), wrist.colors, fp_side(side), STUB, sleeve, watch)
		for mesh: MeshInstance3D in rig.find_children("*", "MeshInstance3D", true, false):
			mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		_rigs[side] = rig
		_nodes[side] = node
		_arms[side] = arm
	(_arms[-1.0] as FP_VIEW_ARM).pose_billiards_grip(1.0)
	_grip_center = (_arms[-1.0] as FP_VIEW_ARM).grip_center()
	_grip_center.x = 0.0

## The wrist item (glove, watch, wristband) is drawn on these hands
## (hand_wear.gd): the avatar's own one, made for its mitten hand, is hidden
## by arm_taper.gd.
static func _glove(look: Dictionary) -> Dictionary:
	if look.is_empty():
		return {"part": "", "colors": []}
	var item := String(AVATAR_LOOK.clean(look).get("equipped", {}).get("pulsos", ""))
	if item.is_empty():
		return {"part": "", "colors": []}
	var definition: Dictionary = AVATAR_LOOK.CATALOG.get(item, {})
	return {"part": String(definition.get("part", item)), "colors": definition.get("colors", [Color("#30354b")])}

func arm(side: float) -> FP_VIEW_ARM:
	return _arms[side]

## The point of the hand (hand-node space) where the cue's axis runs in the grip.
func grip_center() -> Vector3:
	return _grip_center

static func v_groove(side: float) -> Vector3:
	return Vector3(V_GROOVE.x * -fp_side(side), V_GROOVE.y, V_GROOVE.z)

## World offset from the wrist joint to [param local] (hand-node space) of a
## hand turned to [param basis].
static func from_wrist(basis: Basis, local: Vector3) -> Vector3:
	return basis * ((Vector3(0.0, WRIST_OFFSET, 0.0) + local) * SCALE)

## Hand basis holding a cue whose axis points along [param axis] (toward the
## tip) with the palm turned toward [param palm] (made square to the axis):
## the thumb side toward the tip, the fingers wrapping around the cue.
static func grip_basis(side: float, axis: Vector3, palm: Vector3) -> Basis:
	var along := axis.normalized()
	var normal := palm - along * palm.dot(along)
	if normal.length_squared() < 0.000001:
		normal = along.cross(Vector3.UP)
	normal = normal.normalized()
	var x := along * fp_side(side)
	return Basis(x, normal.cross(x), normal).orthonormalized()

## Open bridge (bridge_view.gd) for a cue along [param flat] (level shot
## direction), the hand tilted up by [param pitch] (radians; bridge_view uses
## 0.18 for a low cue to 0.34 for a high one, less flattens the hand).
static func bridge_basis(flat: Vector3, pitch_angle: float) -> Basis:
	var palm := Basis.looking_at(flat, Vector3.UP)
	var flat_left := Basis(Vector3(-1.0, 0.0, 0.0), Vector3(0.0, 0.0, -1.0), Vector3(0.0, -1.0, 0.0))
	var yaw := Basis(Vector3.UP, -0.20)
	var pitch := Basis(Vector3.RIGHT, pitch_angle)
	var roll := Basis(Vector3.FORWARD, 0.08)
	return (palm * (yaw * pitch * roll * flat_left)).orthonormalized()

## Hand basis with the fingers along [param fingers] and the palm toward
## [param palm] (e.g. a hand hanging by the side, or holding the chalk).
static func open_basis(fingers: Vector3, palm: Vector3) -> Basis:
	var y := fingers.normalized()
	var z := palm - y * palm.dot(y)
	if z.length_squared() < 0.000001:
		z = y.cross(Vector3.RIGHT)
	z = z.normalized()
	return Basis(y.cross(z), y, z).orthonormalized()

## Draws the [param side] hand on the avatar's wrist at [param wrist], turned to
## [param basis], its short forearm stub along the avatar's forearm (from
## [param elbow]).
func place(side: float, wrist: Vector3, elbow: Vector3, basis: Basis) -> void:
	var rig: Node3D = _rigs[side]
	rig.global_transform = Transform3D(Basis.IDENTITY.scaled(Vector3.ONE * SCALE), wrist)
	var elbow_local := (elbow - wrist) / SCALE
	(_arms[side] as FP_VIEW_ARM).update_pose(elbow_local * 2.0, elbow_local, Vector3.ZERO, basis.orthonormalized(), true, STUB, 0.0)
