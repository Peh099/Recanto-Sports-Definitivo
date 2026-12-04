extends SceneTree
## Upgrades game/avatar/atleta_corpo.scn to a 41-bone anatomical rig while
## preserving the chibi silhouette, materials, blend shapes, UVs, and all
## existing bone indices (0..36):
##   1. Adds UpperSpine (Spine -> UpperSpine -> Chest),
##      Neck (Chest -> Neck -> Head & NeckSupport),
##      Clavicle.L / Clavicle.R (Chest -> Clavicle -> UpperArm & ShoulderSupport).
##   2. Re-weights spine, neck, and clavicular transitions smoothly across all meshes.
##   3. Upgrades the 7 legacy meshes stuck at binds=20 (Item__gloves,
##      Item__shoes_high, Item__shoes_low, Item__kneepads, Item__leg_sleeve,
##      Item__sleeve_arm, Item__wristbands) analytically in O(V) so:
##        - gloves deform with Fingers1/2, Thumb, ForearmTwist, WristBlend
##        - shoes deform with Toes.L/.R at the metatarsal hinge
##        - sleeves/wristbands deform with UpperArmTwist, ForearmTwist, Clavicle
##        - kneepads/leg sleeves deform with KneeSupport
##      and 100% of meshes share all 41 binds.
##
## Run:
##   xvfb-run -a godot4 --path . --script tools/atualizar_rig_anatomico.gd

const MODEL := "res://game/avatar/atleta_corpo.scn"
const MOTION := preload("res://game/avatar/athlete_motion.gd")
const KNUCKLE := 0.040
const MIDDLE := 0.060
const F_BLEND := 0.006
const THUMB_ACROSS := 0.016
const THUMB_BLEND := 0.005
const THUMB_REACH := 0.032
const THUMB_WRIST := -0.045

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	var t0 := Time.get_ticks_msec()
	var packed: PackedScene = load(MODEL)
	var scene: Node3D = packed.instantiate()
	root.add_child(scene)
	await process_frame
	var rig: Skeleton3D = scene.find_children("*", "Skeleton3D", true, false)[0]
	if rig.find_bone("Clavicle.R") >= 0:
		print("ANATOMICAL_RIG: already upgraded (", rig.get_bone_count(), " bones)")
		quit(0)
		return

	var orig_global: Dictionary = {}
	for i in rig.get_bone_count():
		orig_global[rig.get_bone_name(i)] = rig.get_bone_global_rest(i)

	var spine_o: Vector3 = orig_global["Spine"].origin
	var chest_o: Vector3 = orig_global["Chest"].origin
	var head_o: Vector3 = orig_global["Head"].origin
	var uarm_l_o: Vector3 = orig_global["UpperArm.L"].origin
	var uarm_r_o: Vector3 = orig_global["UpperArm.R"].origin

	_add_bone_at(rig, "UpperSpine", "Spine", spine_o.lerp(chest_o, 0.50))
	_reparent_preserve_rest(rig, "Chest", "UpperSpine", orig_global["Chest"])

	_add_bone_at(rig, "Neck", "Chest", chest_o.lerp(head_o, 0.60))
	_reparent_preserve_rest(rig, "Head", "Neck", orig_global["Head"])
	if rig.find_bone("NeckSupport") >= 0:
		_reparent_preserve_rest(rig, "NeckSupport", "Neck", orig_global["NeckSupport"])

	for side in [".L", ".R"]:
		var arm_o: Vector3 = uarm_l_o if side == ".L" else uarm_r_o
		var clav_o := Vector3(arm_o.x * 0.28, lerpf(chest_o.y, arm_o.y, 0.72), lerpf(chest_o.z, arm_o.z, 0.5))
		_add_bone_at(rig, "Clavicle" + side, "Chest", clav_o)
		_reparent_preserve_rest(rig, "UpperArm" + side, "Clavicle" + side, orig_global["UpperArm" + side])
		if rig.find_bone("ShoulderSupport" + side) >= 0:
			_reparent_preserve_rest(rig, "ShoulderSupport" + side, "Clavicle" + side, orig_global["ShoulderSupport" + side])

	var max_drift := 0.0
	for bname: String in orig_global:
		var idx := rig.find_bone(bname)
		max_drift = maxf(max_drift, rig.get_bone_global_rest(idx).origin.distance_to((orig_global[bname] as Transform3D).origin))
	print("ANATOMICAL_RIG: added 4 bones -> total=", rig.get_bone_count(), " max_rest_drift_m=", max_drift)
	assert(max_drift < 0.0001, "Rest pose drifted!")

	var bone_pos := {}
	for i in rig.get_bone_count():
		bone_pos[rig.get_bone_name(i)] = rig.get_bone_global_rest(i).origin

	var meshes: Array = scene.find_children("*", "MeshInstance3D", true, false)
	var legacy_fixed := 0
	var total_upgraded := 0
	for m in meshes:
		var mi := m as MeshInstance3D
		if mi.skin == null or not (mi.mesh is ArrayMesh):
			continue
		var was_legacy := mi.skin.get_bind_count() < 30
		_upgrade_mesh(mi, rig, bone_pos, was_legacy)
		total_upgraded += 1
		if was_legacy:
			legacy_fixed += 1
			print("ANATOMICAL_RIG: fixed legacy binds=20 -> 41 on ", mi.name)
		assert(mi.skin.get_bind_count() == rig.get_bone_count(), "Bind mismatch on " + str(mi.name))

	var out := PackedScene.new()
	var err := out.pack(scene)
	assert(err == OK, "pack failed: " + error_string(err))
	err = ResourceSaver.save(out, MODEL, ResourceSaver.FLAG_COMPRESS)
	assert(err == OK, "save failed: " + error_string(err))
	print("ANATOMICAL_RIG_SAVED ok=true bones=", rig.get_bone_count(), " meshes=", total_upgraded, " legacy_fixed=", legacy_fixed, " ms=", Time.get_ticks_msec() - t0)
	scene.free()
	quit(0)

func _add_bone_at(rig: Skeleton3D, bone_name: String, parent_name: String, global_origin: Vector3) -> int:
	var idx := rig.add_bone(bone_name)
	var p := rig.find_bone(parent_name)
	rig.set_bone_parent(idx, p)
	var p_global := rig.get_bone_global_rest(p)
	rig.set_bone_rest(idx, Transform3D(Basis.IDENTITY, p_global.affine_inverse() * global_origin))
	rig.reset_bone_pose(idx)
	return idx

func _reparent_preserve_rest(rig: Skeleton3D, bone_name: String, new_parent_name: String, old_global: Transform3D) -> void:
	var idx := rig.find_bone(bone_name)
	var p := rig.find_bone(new_parent_name)
	rig.set_bone_parent(idx, p)
	rig.set_bone_rest(idx, rig.get_bone_global_rest(p).affine_inverse() * old_global)
	rig.reset_bone_pose(idx)

func _ensure_full_skin(mi: MeshInstance3D, rig: Skeleton3D) -> Dictionary:
	var old_skin := mi.skin
	var new_skin := Skin.new()
	var bind_map := {}
	var rel := rig.global_transform.affine_inverse() * mi.global_transform
	for i in old_skin.get_bind_count():
		var bname := String(old_skin.get_bind_name(i))
		if bname.is_empty():
			var bi := old_skin.get_bind_bone(i)
			if bi >= 0 and bi < rig.get_bone_count():
				bname = rig.get_bone_name(bi)
		var bidx := rig.find_bone(bname)
		var pose := rig.get_bone_global_rest(bidx).affine_inverse() * rel if bidx >= 0 else old_skin.get_bind_pose(i)
		new_skin.add_named_bind(bname, pose)
		bind_map[bname] = i
	for b in rig.get_bone_count():
		var bname := rig.get_bone_name(b)
		if not bind_map.has(bname):
			var idx := new_skin.get_bind_count()
			new_skin.add_named_bind(bname, rig.get_bone_global_rest(b).affine_inverse() * rel)
			bind_map[bname] = idx
	mi.skin = new_skin
	return bind_map

func _upgrade_mesh(mi: MeshInstance3D, rig: Skeleton3D, bone_pos: Dictionary, was_legacy: bool) -> void:
	var bind_map := _ensure_full_skin(mi, rig)
	var inv_bind := {}
	for bname in bind_map:
		inv_bind[bind_map[bname]] = bname
	var mesh := mi.mesh as ArrayMesh
	var surfaces: Array = mesh.get("_surfaces")
	var rel := rig.global_transform.affine_inverse() * mi.global_transform

	var spine_y: float = bone_pos["Spine"].y
	var usp_y: float = bone_pos["UpperSpine"].y
	var chest_y: float = bone_pos["Chest"].y
	var neck_y: float = bone_pos["Neck"].y
	var head_y: float = bone_pos["Head"].y

	for s in surfaces.size():
		var data: Dictionary = surfaces[s]
		var skin_data: PackedByteArray = data["skin_data"]
		var verts: PackedVector3Array = mesh.surface_get_arrays(s)[Mesh.ARRAY_VERTEX]
		if skin_data.size() != verts.size() * 16:
			continue
		for v in verts.size():
			var p: Vector3 = rel * verts[v]
			var inf := {}
			for k in 4:
				var w := skin_data.decode_u16(v * 16 + 8 + k * 2) / 65535.0
				if w > 0.0:
					var bi := skin_data.decode_u16(v * 16 + k * 2)
					var bn: String = inv_bind.get(bi, "")
					if not bn.is_empty():
						inf[bn] = float(inf.get(bn, 0.0)) + w

			# Legacy 20-bind meshes: analytically upgrade Toes, Fingers/Thumb, Twist, KneeSupport.
			if was_legacy:
				for side_f in [-1.0, 1.0]:
					var suffix := ".L" if side_f < 0.0 else ".R"
					# Shoes -> Toes metatarsal bend.
					var foot_w := float(inf.get("Foot" + suffix, 0.0))
					if foot_w > 0.01 and bone_pos.has("Toes" + suffix):
						var toe_o: Vector3 = bone_pos["Toes" + suffix]
						var toe_share := smoothstep(toe_o.z - 0.018, toe_o.z + 0.014, p.z)
						if toe_share > 0.01:
							inf["Foot" + suffix] = foot_w * (1.0 - toe_share)
							inf["Toes" + suffix] = float(inf.get("Toes" + suffix, 0.0)) + foot_w * toe_share
					# Kneepads / leg sleeves -> KneeSupport.
					var thigh_w := float(inf.get("Thigh" + suffix, 0.0))
					var shin_w := float(inf.get("Shin" + suffix, 0.0))
					if thigh_w + shin_w > 0.01 and bone_pos.has("KneeSupport" + suffix):
						var knee_o: Vector3 = bone_pos["KneeSupport" + suffix]
						var kband := exp(-pow((p.y - knee_o.y) / 0.032, 2.0)) * 0.45
						if kband > 0.02:
							inf["Thigh" + suffix] = thigh_w * (1.0 - kband)
							inf["Shin" + suffix] = shin_w * (1.0 - kband)
							inf["KneeSupport" + suffix] = float(inf.get("KneeSupport" + suffix, 0.0)) + (thigh_w + shin_w) * kband
					# Gloves / sleeves / wristbands -> Fingers, Thumb, ForearmTwist, UpperArmTwist.
					var hand_w := float(inf.get("Hand" + suffix, 0.0))
					var fore_w := float(inf.get("Forearm" + suffix, 0.0))
					if hand_w + fore_w > 0.01 and bone_pos.has("Hand" + suffix):
						var hand_bind_pose: Transform3D = mi.skin.get_bind_pose(bind_map["Hand" + suffix])
						var local := hand_bind_pose * verts[v]
						if side_f < 0.0:
							local.x = -local.x
						var along := local.dot(MOTION.HAND_FINGERS)
						var across := local.dot(MOTION.HAND_ACROSS)
						var thumb := smoothstep(THUMB_ACROSS - THUMB_BLEND, THUMB_ACROSS + THUMB_BLEND, across) \
							* (1.0 - smoothstep(THUMB_REACH - F_BLEND, THUMB_REACH + F_BLEND, along))
						var thumb_from_fore := thumb * smoothstep(THUMB_WRIST - F_BLEND, THUMB_WRIST + F_BLEND, along)
						var thumb_w := thumb * hand_w + thumb_from_fore * fore_w
						var rest_h := hand_w * (1.0 - thumb)
						var second := smoothstep(MIDDLE - F_BLEND, MIDDLE + F_BLEND, along)
						var first := smoothstep(KNUCKLE - F_BLEND, KNUCKLE + F_BLEND, along) * (1.0 - second)
						if thumb_w > 0.001 or rest_h * (first + second) > 0.001:
							inf["Hand" + suffix] = rest_h * (1.0 - first - second)
							if fore_w > 0.0:
								inf["Forearm" + suffix] = fore_w * (1.0 - thumb_from_fore)
							inf["Fingers1" + suffix] = float(inf.get("Fingers1" + suffix, 0.0)) + rest_h * first
							inf["Fingers2" + suffix] = float(inf.get("Fingers2" + suffix, 0.0)) + rest_h * second
							inf["Thumb" + suffix] = float(inf.get("Thumb" + suffix, 0.0)) + thumb_w
					fore_w = float(inf.get("Forearm" + suffix, 0.0))
					if fore_w > 0.01 and bone_pos.has("ForearmTwist" + suffix):
						var el_o: Vector3 = bone_pos["Forearm" + suffix]
						var wr_o: Vector3 = bone_pos["Hand" + suffix]
						var seg := wr_o - el_o
						var frac := clampf((p - el_o).dot(seg) / maxf(seg.length_squared(), 0.0001), 0.0, 1.0)
						var tw := frac * 0.65
						if tw > 0.02:
							inf["Forearm" + suffix] = fore_w * (1.0 - tw)
							inf["ForearmTwist" + suffix] = float(inf.get("ForearmTwist" + suffix, 0.0)) + fore_w * tw
					var ua_w := float(inf.get("UpperArm" + suffix, 0.0))
					if ua_w > 0.01 and bone_pos.has("UpperArmTwist" + suffix):
						var sh_o: Vector3 = bone_pos["UpperArm" + suffix]
						var el_o: Vector3 = bone_pos["Forearm" + suffix]
						var seg := el_o - sh_o
						var frac := clampf((p - sh_o).dot(seg) / maxf(seg.length_squared(), 0.0001), 0.0, 1.0)
						var tw := frac * 0.50
						if tw > 0.02:
							inf["UpperArm" + suffix] = ua_w * (1.0 - tw)
							inf["UpperArmTwist" + suffix] = float(inf.get("UpperArmTwist" + suffix, 0.0)) + ua_w * tw

			# Anatomical splits on ALL meshes: UpperSpine, Neck, Clavicle.L/.R.
			var sp_w := float(inf.get("Spine", 0.0))
			var ch_w := float(inf.get("Chest", 0.0))
			if sp_w + ch_w > 0.01:
				var band := exp(-pow((p.y - usp_y) / maxf((chest_y - spine_y) * 0.45, 0.02), 2.0)) * 0.58
				if band > 0.02:
					inf["Spine"] = sp_w * (1.0 - band)
					inf["Chest"] = ch_w * (1.0 - band)
					inf["UpperSpine"] = float(inf.get("UpperSpine", 0.0)) + (sp_w + ch_w) * band

			var head_w := float(inf.get("Head", 0.0))
			var ns_w := float(inf.get("NeckSupport", 0.0))
			ch_w = float(inf.get("Chest", 0.0))
			if head_w + ch_w + ns_w > 0.01 and p.y > chest_y - 0.01 and p.y < head_y + 0.035 and absf(p.x) < 0.085:
				var nband := exp(-pow((p.y - neck_y) / maxf((head_y - chest_y) * 0.42, 0.018), 2.0)) * 0.55
				if nband > 0.02:
					var take := 0.0
					if ch_w > 0.0:
						var tc := ch_w * nband
						inf["Chest"] = ch_w - tc
						take += tc
					if head_w > 0.0 and p.y < head_y + 0.015:
						var th := head_w * nband * 0.45
						inf["Head"] = head_w - th
						take += th
					if take > 0.001:
						inf["Neck"] = float(inf.get("Neck", 0.0)) + take

			for side in [".L", ".R"]:
				var sgn := -1.0 if side == ".L" else 1.0
				var clav_o: Vector3 = bone_pos["Clavicle" + side]
				var arm_o: Vector3 = bone_pos["UpperArm" + side]
				if p.x * sgn > 0.025 and p.y > chest_y - 0.04 and p.y < head_y + 0.01:
					var t_x := clampf((p.x * sgn - clav_o.x * sgn) / maxf(absf(arm_o.x - clav_o.x), 0.03), 0.0, 1.35)
					if t_x > 0.05 and t_x < 1.25:
						var cband := sin(clampf(t_x / 1.25, 0.0, 1.0) * PI) * 0.52
						var c_take := 0.0
						var cur_ch := float(inf.get("Chest", 0.0))
						if cur_ch > 0.0:
							var tc := cur_ch * cband
							inf["Chest"] = cur_ch - tc
							c_take += tc
						var cur_ss := float(inf.get("ShoulderSupport" + side, 0.0))
						if cur_ss > 0.0:
							var ts := cur_ss * cband * 0.45
							inf["ShoulderSupport" + side] = cur_ss - ts
							c_take += ts
						if c_take > 0.001:
							inf["Clavicle" + side] = float(inf.get("Clavicle" + side, 0.0)) + c_take

			_encode_vertex_weights(skin_data, v, inf, bind_map)
		data["skin_data"] = skin_data
		var aabbs: Array = data.get("bone_aabbs", [])
		var bounds: AABB = mesh.get_aabb().grow(0.06)
		while aabbs.size() < mi.skin.get_bind_count():
			aabbs.append(bounds)
		data["bone_aabbs"] = aabbs
		surfaces[s] = data
	_rebuild_mesh(mi, mesh, surfaces)

func _encode_vertex_weights(skin_data: PackedByteArray, vertex: int, inf: Dictionary, bind_map: Dictionary) -> void:
	var pairs := []
	for bn in inf:
		var w := float(inf[bn])
		if w > 0.0001 and bind_map.has(bn):
			pairs.append([int(bind_map[bn]), w])
	pairs.sort_custom(func(a, b): return a[1] > b[1])
	if pairs.size() > 4:
		pairs.resize(4)
	var total := 0.0
	for pair in pairs:
		total += pair[1]
	if total <= 0.0:
		return
	var used := 0
	for k in 4:
		var share := roundi(pairs[k][1] / total * 65535.0) if k < pairs.size() else 0
		used += share
		skin_data.encode_u16(vertex * 16 + k * 2, pairs[k][0] if k < pairs.size() else 0)
		skin_data.encode_u16(vertex * 16 + 8 + k * 2, share)
	skin_data.encode_u16(vertex * 16 + 8, skin_data.decode_u16(vertex * 16 + 8) + 65535 - used)

func _rebuild_mesh(mi: MeshInstance3D, mesh: ArrayMesh, surfaces: Array) -> void:
	var rebuilt := ArrayMesh.new()
	rebuilt.resource_name = mesh.resource_name
	rebuilt.set("_blend_shape_names", mesh.get("_blend_shape_names"))
	rebuilt.blend_shape_mode = mesh.blend_shape_mode
	rebuilt.custom_aabb = mesh.custom_aabb
	rebuilt.lightmap_size_hint = mesh.lightmap_size_hint
	for key in mesh.get_meta_list():
		rebuilt.set_meta(key, mesh.get_meta(key))
	rebuilt.set("_surfaces", surfaces)
	mi.mesh = rebuilt
