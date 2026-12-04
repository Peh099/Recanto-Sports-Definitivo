extends RefCounted
## Unified athlete body physics & anti-clipping coordinator shared by all 6 sports.
## 1. 3D solid player-vs-player separation (respecting vertical height Y and
##    optional per-actor weight/mobility so athletes never walk or stand inside
##    each other, sliding tangentially instead).
## 2. Automatic mutual peer registration into BodyGuard ("peers") so no arm,
##    hand, racket, club, or cue can clip through another nearby athlete.

const COLLIDER := preload("res://game/avatar/body_collider.gd")
const BODY_GUARD := preload("res://game/avatar/body_guard.gd")
const MOTION := preload("res://game/avatar/athlete_motion.gd")

## Separates overlapping athletes in 3D.
## Each entry in [param actors] is a Dictionary:
##   "pos": Vector3 (required), "radius": float (default 0.42),
##   "height": float (default 1.5), "weight": float (0.0 = immovable, 1.0 = normal).
## Writes resolved positions back into entry["pos"] and returns true if any pair overlapped.
static func separate_3d(actors: Array, iterations := 2) -> bool:
	var n := actors.size()
	if n < 2:
		return false
	var moved := false
	for _it in iterations:
		var any := false
		for i in n:
			var a: Dictionary = actors[i]
			var pa: Vector3 = a.pos
			var ra := float(a.get("radius", 0.42))
			var ha := float(a.get("height", 1.5))
			var wa := float(a.get("weight", 1.0))
			for j in range(i + 1, n):
				var b: Dictionary = actors[j]
				var pb: Vector3 = b.pos
				var rb := float(b.get("radius", 0.42))
				var hb := float(b.get("height", 1.5))
				var wb := float(b.get("weight", 1.0))
				# Check vertical overlap first (allows jumping cleanly over a diving player).
				if pa.y >= pb.y + hb or pb.y >= pa.y + ha:
					continue
				var delta := Vector2(pb.x - pa.x, pb.z - pa.z)
				var min_d := ra + rb
				var d2 := delta.length_squared()
				if d2 >= min_d * min_d:
					continue
				var d := sqrt(d2)
				var normal := delta / d if d > 0.0005 else Vector2(1.0, 0.0).rotated(float(i * 7 + j) * 1.1)
				var overlap := min_d - d
				var w_sum := wa + wb
				if w_sum <= 0.0001:
					continue
				var sa := wa / w_sum
				var sb := wb / w_sum
				pa.x -= normal.x * overlap * sa
				pa.z -= normal.y * overlap * sa
				pb.x += normal.x * overlap * sb
				pb.z += normal.y * overlap * sb
				a.pos = pa
				b.pos = pb
				any = true
				moved = true
		if not any:
			break
	return moved

## Registers each nearby athlete's 3D body solids into every other athlete's
## BodyGuard under key "peers" so limbs and held props never pass through other players.
static func sync_peer_guards(nodes: Array, max_dist := 2.4) -> void:
	var n := nodes.size()
	if n < 2:
		return
	var guards: Array = []
	var motions: Array = []
	var positions: Array[Vector3] = []
	var shapes_cache: Array = []
	guards.resize(n)
	motions.resize(n)
	positions.resize(n)
	shapes_cache.resize(n)
	for i in n:
		var node := nodes[i] as Node3D
		if not is_instance_valid(node) or not node.is_visible_in_tree():
			continue
		var g := BODY_GUARD.of(node)
		if g == null:
			continue
		guards[i] = g
		motions[i] = g.motion
		positions[i] = node.global_position
	var max_d2 := max_dist * max_dist
	for i in n:
		var gi = guards[i]
		if gi == null:
			continue
		var peer_shapes: Array = []
		var pi := positions[i]
		for j in n:
			if i == j or motions[j] == null:
				continue
			if pi.distance_squared_to(positions[j]) > max_d2:
				continue
			if shapes_cache[j] == null:
				shapes_cache[j] = COLLIDER.body_shapes(motions[j])
			peer_shapes.append_array(shapes_cache[j])
		if peer_shapes.is_empty():
			gi.clear_obstacles("peers")
		else:
			gi.set_obstacles("peers", peer_shapes)
