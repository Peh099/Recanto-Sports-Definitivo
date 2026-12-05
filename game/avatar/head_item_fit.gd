extends RefCounted
## Adapts rigid head, face and ear accessories (earrings, glasses) so they track
## the athlete's facial physiognomy sliders (Rosto_Largo, Rosto_Fino,
## Orelha_Grande, Orelha_Pequena, Nariz) in lockstep with Corpo's shape keys.
##
## Each fitted ArrayMesh is built once and cached globally; Godot evaluates the
## blend shapes on the GPU alongside Head-bone skinning with zero per-frame cost.

const SHAPE_NAMES: Array[StringName] = [
	&"Rosto_Largo",
	&"Rosto_Fino",
	&"Orelha_Grande",
	&"Orelha_Pequena",
	&"Nariz",
]

const EAR_PARTS := ["earrings", "earrings_hoop"]
const CLASSIC_GLASSES := ["glasses_round", "glasses_square", "glasses_aviator"]
const WRAP_GLASSES := ["glasses_sport", "glasses_cyber"]

## True when [param part] receives physiognomy blend shapes.
static func supports(part: String) -> bool:
	return part in EAR_PARTS or part in CLASSIC_GLASSES or part in WRAP_GLASSES


## Returns a cached-ready ArrayMesh with physiognomy blend shapes baked onto
## every surface, or [param source] unchanged for parts that do not need fitting.
static func fitted_mesh(part: String, source: Mesh) -> Mesh:
	if source == null or not supports(part):
		return source
	var out := ArrayMesh.new()
	out.blend_shape_mode = Mesh.BLEND_SHAPE_MODE_NORMALIZED
	for shape_name in SHAPE_NAMES:
		out.add_blend_shape(shape_name)
	for s in source.get_surface_count():
		var arrays := source.surface_get_arrays(s)
		var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var n := verts.size()
		var base_verts := PackedVector3Array()
		base_verts.resize(n)
		var targets: Array[PackedVector3Array] = []
		for _k in SHAPE_NAMES.size():
			var tv := PackedVector3Array()
			tv.resize(n)
			targets.append(tv)
		for i in n:
			var p := _base_corrected(part, verts[i])
			base_verts[i] = p
			var deltas := _vertex_deltas(part, p)
			for k in SHAPE_NAMES.size():
				targets[k][i] = p + deltas[k]
		var new_arrays := arrays.duplicate()
		new_arrays[Mesh.ARRAY_VERTEX] = base_verts
		var bs_arrays: Array = []
		for k in SHAPE_NAMES.size():
			var bs := []
			bs.resize(Mesh.ARRAY_MAX)
			bs[Mesh.ARRAY_VERTEX] = targets[k]
			if arrays[Mesh.ARRAY_NORMAL] != null:
				bs[Mesh.ARRAY_NORMAL] = arrays[Mesh.ARRAY_NORMAL]
			if arrays[Mesh.ARRAY_TANGENT] != null:
				bs[Mesh.ARRAY_TANGENT] = arrays[Mesh.ARRAY_TANGENT]
			bs_arrays.append(bs)
		out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, new_arrays, bs_arrays)
		var mat := source.surface_get_material(s)
		if mat != null:
			out.surface_set_material(s, mat)
	return out


## Drives the physiognomy blend shapes on [param mesh_inst] from [param look].
static func apply_shapes(mesh_inst: MeshInstance3D, look: Dictionary) -> void:
	if mesh_inst == null or mesh_inst.mesh == null or mesh_inst.mesh.get_blend_shape_count() == 0:
		return
	var face := float(look.get("face", 0.0))
	var ears := float(look.get("ears", 0.0))
	var nose := maxf(0.0, float(look.get("nose_size", 0.0)))
	_set_bs(mesh_inst, &"Rosto_Largo", maxf(0.0, face))
	_set_bs(mesh_inst, &"Rosto_Fino", maxf(0.0, -face))
	_set_bs(mesh_inst, &"Orelha_Grande", maxf(0.0, ears))
	_set_bs(mesh_inst, &"Orelha_Pequena", maxf(0.0, -ears))
	_set_bs(mesh_inst, &"Nariz", nose)


static func _set_bs(mesh_inst: MeshInstance3D, shape_name: StringName, weight: float) -> void:
	var idx := mesh_inst.find_blend_shape_by_name(shape_name)
	if idx >= 0:
		mesh_inst.set_blend_shape_value(idx, weight)


static func _smooth(a: float, b: float, x: float) -> float:
	var t := clampf((x - a) / (b - a), 0.0, 1.0)
	return t * t * (3.0 - 2.0 * t)


## Corrects small rest-pose floating gaps on the default earlobe attachments
## (Corpo earlobe sits around x = ±0.226, y = 0.747, z = -0.018 in skeleton space).
static func _base_corrected(part: String, v: Vector3) -> Vector3:
	var s := 1.0 if v.x >= 0.0 else -1.0
	match part:
		"earrings_hoop":
			# Lift the top of the hoop into the fleshy earlobe so it never floats at default.
			return v + Vector3(-s * 0.003, 0.0185, -0.005)
		"earrings":
			# Seat the diamond stud flush against the earlobe surface.
			return v + Vector3(-s * 0.004, 0.020, -0.006)
	return v


## Per-vertex displacement for [Rosto_Largo, Rosto_Fino, Orelha_Grande, Orelha_Pequena, Nariz].
static func _vertex_deltas(part: String, p: Vector3) -> Array[Vector3]:
	var s := 1.0 if p.x >= 0.0 else -1.0
	if part in EAR_PARTS:
		# Rigidly track Corpo's exact earlobe anchor on each side, plus gentle
		# uniform scale around the lobe pierce point so hoops stay circular.
		var pivot := Vector3(s * 0.224, 0.747, -0.017)
		var rel := p - pivot
		var d_rl := Vector3(s * 0.0085, 0.0, 0.0002)
		var d_rf := Vector3(-s * 0.0085, 0.0, 0.0)
		var d_og := Vector3(s * 0.0125, -0.0255, 0.0013) + rel * 0.08
		var d_op := Vector3(-s * 0.0100, 0.0205, -0.0010) - rel * 0.10
		return [d_rl, d_rf, d_og, d_op, Vector3.ZERO]

	# Glasses: front lenses clear wide cheeks and larger noses; rear temple arms
	# follow the ear-top anchor smoothly as ears grow or shrink.
	var temple_w := _smooth(0.085, -0.025, p.z)
	var front_w := 1.0 - temple_w
	var side_w := _smooth(0.07, 0.20, absf(p.x))
	var cheek_w := _smooth(0.84, 0.73, p.y)
	var nose_push := 0.0135 if part in CLASSIC_GLASSES else 0.0075

	var d_rl := Vector3(s * 0.0085 * side_w, 0.0, 0.0065 * front_w * cheek_w)
	var d_rf := Vector3(-s * 0.0065 * side_w * temple_w, 0.0, 0.0)
	var d_og := Vector3(s * 0.0165, 0.0105, 0.0015) * temple_w
	var d_op := Vector3(-s * 0.0125, -0.0075, -0.0012) * temple_w
	var d_nz := Vector3(0.0, 0.0, nose_push * (0.45 + 0.55 * front_w))
	return [d_rl, d_rf, d_og, d_op, d_nz]
