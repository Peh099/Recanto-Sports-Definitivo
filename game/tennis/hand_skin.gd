extends RefCounted
## Repair erroneous finger influences on this tennis avatar only. Original
## mesh resources and the other sports keep their existing skinning.
const MOTION := preload("res://game/avatar/athlete_motion.gd")
const CLOTH := ["Item__wristbands", "Item__sleeve_arm", "Item__top_hoodie", "Item__top_long"]
static var _cache := {}

static func apply(avatar: Node3D) -> int:
	var changed := 0
	for instance: MeshInstance3D in avatar.find_children("*", "MeshInstance3D", true, false):
		if instance.skin == null or not instance.mesh is ArrayMesh:
			continue
		var cloth := String(instance.name) in CLOTH
		var body := String(instance.name) in ["Corpo", "Item__gloves"]
		if not cloth and not body:
			continue
		if instance.mesh.get_meta("tennis_skin_repaired", false):
			changed += 1
			continue
		var key := "%s:%s" % [instance.mesh.get_instance_id(), instance.skin.get_instance_id()]
		if _cache.has(key):
			instance.mesh = _cache[key]
			changed += 1
			continue
		var result := _repair(instance, cloth)
		if result != null:
			_cache[key] = result
			instance.mesh = result
			changed += 1
	return changed

static func _repair(instance: MeshInstance3D, cloth: bool) -> ArrayMesh:
	var original := instance.mesh as ArrayMesh
	var skin := instance.skin
	var binds := {}
	for index in skin.get_bind_count():
		binds[String(skin.get_bind_name(index))] = index
	var surfaces: Array = original.get("_surfaces").duplicate(true)
	var changed := false
	for surface in original.get_surface_count():
		var arrays := original.surface_get_arrays(surface)
		if arrays.is_empty() or arrays[Mesh.ARRAY_VERTEX] == null:
			continue
		var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var data: Dictionary = surfaces[surface]
		var bytes: PackedByteArray = data.get("skin_data", PackedByteArray())
		if bytes.size() != vertices.size() * 16:
			continue
		for vertex in vertices.size():
			var weights := {}
			for slot in 4:
				var weight := bytes.decode_u16(vertex * 16 + 8 + slot * 2) / 65535.0
				if weight > 0.0:
					var bind := bytes.decode_u16(vertex * 16 + slot * 2)
					weights[bind] = float(weights.get(bind, 0.0)) + weight
			var touched := false
			for side in [1.0, -1.0]:
				var suffix := ".R" if side > 0.0 else ".L"
				if not (binds.has("Hand" + suffix) and binds.has("Forearm" + suffix)
						and binds.has("Fingers1" + suffix) and binds.has("Fingers2" + suffix)
						and binds.has("Thumb" + suffix)):
					continue
				var hand: int = binds["Hand" + suffix]
				var forearm: int = binds["Forearm" + suffix]
				var fingers := [int(binds["Fingers1" + suffix]), int(binds["Fingers2" + suffix]), int(binds["Thumb" + suffix])]
				var local: Vector3 = skin.get_bind_pose(hand) * vertices[vertex]
				var along := local.dot(MOTION._hand_axis(MOTION.HAND_FINGERS, side))
				if cloth:
					var restored := 0.0
					for finger in fingers:
						restored += float(weights.get(finger, 0.0))
						weights.erase(finger)
					if restored > 0.0:
						var distal := smoothstep(-0.012, 0.012, along)
						weights[hand] = float(weights.get(hand, 0.0)) + restored * distal
						weights[forearm] = float(weights.get(forearm, 0.0)) + restored * (1.0 - distal)
						touched = true
				else:
					# Fingers must not remain tethered to the forearm. Preserve
					# the proximal thumb mask: it needs anatomical editing, not
					# a blind cut through the wrist plane.
					var transfer := float(weights.get(forearm, 0.0)) * smoothstep(0.015, 0.035, along)
					var group := [hand] + fingers
					var total := 0.0
					for bind in group:
						total += float(weights.get(bind, 0.0))
					if transfer > 0.00001 and total > 0.001:
						for bind in group:
							weights[bind] = float(weights.get(bind, 0.0)) * (1.0 + transfer / total)
						weights[forearm] = float(weights[forearm]) - transfer
						touched = true
					# Keep the palm pad on the hand through the first crease.
					# Vertices on the back can follow the knuckle sooner; the
					# palm side stays attached farther down the finger so the
					# two sides do not collapse into the same crease.
					var mass := float(weights.get(hand, 0.0)) + float(weights.get(fingers[0], 0.0)) + float(weights.get(fingers[1], 0.0))
					var finger_mass := float(weights.get(fingers[0], 0.0)) + float(weights.get(fingers[1], 0.0))
					var knuckle_start := 0.010
					if mass > 0.00001 and (along > knuckle_start or finger_mass > 0.0):
						var depth := local.dot(MOTION._hand_axis(MOTION.HAND_BACK, side))
						var palm_side := 1.0 - smoothstep(0.001, 0.028, depth)
						# A wider transition spreads compression across the
						# palm and proximal finger instead of one mesh ring.
						var first := smoothstep(knuckle_start, 0.068, along - 0.006 * palm_side)
						var second := smoothstep(0.042, 0.085, along - 0.003 * palm_side)
						var distal := minf(first, second)
						weights[hand] = mass * (1.0 - first)
						weights[fingers[0]] = mass * (first - distal)
						weights[fingers[1]] = mass * distal
						touched = true
			if touched:
				_write(bytes, vertex, weights)
				changed = true
		data.skin_data = bytes
		surfaces[surface] = data
	if not changed:
		return null
	var repaired := original.duplicate() as ArrayMesh
	repaired.clear_surfaces()
	repaired.set("_surfaces", surfaces)
	repaired.set_meta("tennis_skin_repaired", true)
	return repaired

static func _write(bytes: PackedByteArray, vertex: int, weights: Dictionary) -> void:
	var pairs: Array = []
	for bind in weights:
		if float(weights[bind]) > 0.000001:
			pairs.append([bind, weights[bind]])
	pairs.sort_custom(func(a, b): return a[1] > b[1])
	pairs = pairs.slice(0, 4)
	var total := 0.0
	for pair in pairs:
		total += float(pair[1])
	var used := 0
	for slot in 4:
		var amount := roundi(float(pairs[slot][1]) / total * 65535.0) if slot < pairs.size() else 0
		bytes.encode_u16(vertex * 16 + slot * 2, int(pairs[slot][0]) if slot < pairs.size() else 0)
		bytes.encode_u16(vertex * 16 + 8 + slot * 2, amount)
		used += amount
	bytes.encode_u16(vertex * 16 + 8, bytes.decode_u16(vertex * 16 + 8) + 65535 - used)
