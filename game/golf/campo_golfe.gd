extends RefCounted
## The golf course "Morro do Recanto" (game/golf/golfe.gd): nine holes on
## a hill above the city, original to Recanto Sports. Each hole is data —
## the path of its fairway (tee first, the pin last), widths, the green and
## its slope, bunkers, a lake, heights along the path — and these functions
## turn it into the ground the ball plays on (height, normal, lie) and the
## meshes the player sees.
##
## Coordinates of a hole: meters, x to the right of the tee, z forward is
## negative (Vector2(x, z) in the data), y up. The ground query is the
## Callable bola_golfe.gd expects: lie "tee" | "fairway" | "rough" |
## "bunker" | "green" | "agua" | "fora".

const VISUAL := preload("res://game/ui/recanto/recanto_theme.gd")
## Mesh cell (m) and how far the ground is drawn past the rough.
const CELL := 2.5
const MARGIN := 34.0
const TEE_RADIUS := 4.5

const HOLES := [
	{
		"name": "Mirante", "par": 3,
		"path": [Vector2(0, 0), Vector2(0, -146)], "heights": [8.0, 0.0],
		"fairway_half": 11.0, "fairway_from": 0.62, "corridor_half": 34.0,
		"green_radius": 13.0, "green_slope": Vector2(0.035, 0.02),
		"bunkers": [[Vector2(-14, -138), 5.0], [Vector2(15, -152), 4.5]],
		"lake": [Vector2(2, -80), Vector2(26, 17)],
	},
	{
		"name": "Ladeira", "par": 4,
		"path": [Vector2(0, 0), Vector2(0, -178), Vector2(-56, -282)], "heights": [4.0, 0.0, 3.5],
		"fairway_half": 14.0, "fairway_from": 0.18, "corridor_half": 40.0,
		"green_radius": 14.0, "green_slope": Vector2(-0.03, 0.03),
		"bunkers": [[Vector2(15, -182), 7.0], [Vector2(-64, -266), 5.0], [Vector2(-42, -293), 4.0]],
		"lake": [],
	},
	{
		"name": "Terraços", "par": 5,
		"path": [Vector2(0, 0), Vector2(24, -192), Vector2(-6, -332), Vector2(10, -442)], "heights": [10.0, 6.0, 2.5, 0.0],
		"fairway_half": 14.0, "fairway_from": 0.12, "corridor_half": 42.0,
		"green_radius": 15.0, "green_slope": Vector2(0.02, -0.04),
		"bunkers": [[Vector2(-12, -206), 6.0], [Vector2(20, -426), 5.0], [Vector2(-8, -455), 4.0]],
		"lake": [Vector2(36, -296), Vector2(17, 40)],
	},
	{
		"name": "Varanda", "par": 4,
		"path": [Vector2(0, 0), Vector2(10, -150), Vector2(42, -296)], "heights": [6.0, 2.0, 0.0],
		"fairway_half": 14.0, "fairway_from": 0.2, "corridor_half": 38.0,
		"green_radius": 13.0, "green_slope": Vector2(-0.025, -0.02),
		"bunkers": [[Vector2(-6, -160), 6.0], [Vector2(30, -288), 4.5], [Vector2(54, -305), 4.0]],
		"lake": [],
	},
	{
		"name": "Caixa d'Água", "par": 3,
		"path": [Vector2(0, 0), Vector2(-8, -172)], "heights": [2.0, 6.0],
		"fairway_half": 12.0, "fairway_from": 0.55, "corridor_half": 32.0,
		"green_radius": 12.0, "green_slope": Vector2(0.02, 0.03),
		"bunkers": [[Vector2(-20, -168), 4.5], [Vector2(4, -184), 4.5], [Vector2(-14, -150), 4.0]],
		"lake": [],
	},
	{
		"name": "Beco", "par": 4,
		"path": [Vector2(0, 0), Vector2(0, -200), Vector2(-70, -320)], "heights": [5.0, 1.0, 2.0],
		"fairway_half": 14.0, "fairway_from": 0.16, "corridor_half": 40.0,
		"green_radius": 13.0, "green_slope": Vector2(0.03, 0.015),
		"bunkers": [[Vector2(16, -206), 6.0], [Vector2(-80, -308), 4.5]],
		"lake": [Vector2(-42, -214), Vector2(16, 13)],
	},
	{
		"name": "Laje", "par": 5,
		"path": [Vector2(0, 0), Vector2(-20, -200), Vector2(20, -360), Vector2(0, -490)], "heights": [12.0, 7.0, 4.0, 1.0],
		"fairway_half": 14.0, "fairway_from": 0.1, "corridor_half": 42.0,
		"green_radius": 15.0, "green_slope": Vector2(-0.02, 0.035),
		"bunkers": [[Vector2(-36, -212), 6.0], [Vector2(36, -350), 6.0], [Vector2(-14, -478), 4.5], [Vector2(12, -500), 4.0]],
		"lake": [],
	},
	{
		"name": "Ribanceira", "par": 3,
		"path": [Vector2(0, 0), Vector2(6, -118)], "heights": [9.0, 0.0],
		"fairway_half": 10.0, "fairway_from": 0.78, "corridor_half": 30.0,
		"green_radius": 12.0, "green_slope": Vector2(-0.03, 0.025),
		"bunkers": [[Vector2(-6, -126), 4.0], [Vector2(18, -112), 4.0]],
		"lake": [Vector2(3, -60), Vector2(18, 22)],
	},
	{
		"name": "Volta pra Casa", "par": 4,
		"path": [Vector2(0, 0), Vector2(-30, -180), Vector2(-10, -360)], "heights": [4.0, 2.0, 0.0],
		"fairway_half": 14.0, "fairway_from": 0.16, "corridor_half": 40.0,
		"green_radius": 14.0, "green_slope": Vector2(0.025, -0.03),
		"bunkers": [[Vector2(-46, -186), 6.0], [Vector2(0, -350), 4.5], [Vector2(-22, -372), 4.5]],
		"lake": [Vector2(14, -252), Vector2(14, 30)],
	},
]

static func count() -> int:
	return HOLES.size()

static func hole(index: int) -> Dictionary:
	return HOLES[clampi(index, 0, HOLES.size() - 1)]

static func tee(h: Dictionary) -> Vector3:
	var p: Vector2 = h.path[0]
	return Vector3(p.x, height(h, p.x, p.y), p.y)

static func pin(h: Dictionary) -> Vector3:
	var p: Vector2 = h.path[h.path.size() - 1]
	return Vector3(p.x, height(h, p.x, p.y), p.y)

## Length of the hole along its path (m).
static func length(h: Dictionary) -> float:
	var total := 0.0
	for i in range(1, h.path.size()):
		total += (h.path[i] - h.path[i - 1]).length()
	return total


# ---------------------------------------------------------------- ground ---
## Nearest point of the path to (x, z): {d: distance, t: 0 tee .. 1 pin}.
static func along(h: Dictionary, x: float, z: float) -> Dictionary:
	var p := Vector2(x, z)
	var best := INF
	var best_t := 0.0
	var walked := 0.0
	var total := length(h)
	for i in range(1, h.path.size()):
		var a: Vector2 = h.path[i - 1]
		var b: Vector2 = h.path[i]
		var seg := b - a
		var u := clampf((p - a).dot(seg) / maxf(seg.length_squared(), 0.001), 0.0, 1.0)
		var d := p.distance_to(a + seg * u)
		if d < best:
			best = d
			best_t = (walked + seg.length() * u) / maxf(total, 0.001)
		walked += seg.length()
	return {"d": best, "t": best_t}

## Height of the path at [param t] (smooth between the data's heights).
static func _path_height(h: Dictionary, t: float) -> float:
	var hs: Array = h.heights
	var f := clampf(t, 0.0, 1.0) * (hs.size() - 1)
	var i := mini(int(f), hs.size() - 2)
	return lerpf(float(hs[i]), float(hs[i + 1]), smoothstep(0.0, 1.0, f - i))

static func _lake_value(h: Dictionary, x: float, z: float) -> float:
	if (h.lake as Array).is_empty():
		return INF
	var c: Vector2 = h.lake[0]
	var r: Vector2 = h.lake[1]
	return pow((x - c.x) / r.x, 2) + pow((z - c.y) / r.y, 2)

## Height of the ground at (x, z).
static func height(h: Dictionary, x: float, z: float) -> float:
	var where := along(h, x, z)
	var y := _path_height(h, where.t)
	# Gentle swells, and the hill rising past the rough (the "morro").
	y += 0.7 * sin(x * 0.045 + 1.3) * cos(z * 0.037)
	y += maxf(0.0, float(where.d) - float(h.corridor_half) * 0.7) * 0.16
	# The tee box is flat.
	var tee_p: Vector2 = h.path[0]
	var tee_w := 1.0 - smoothstep(TEE_RADIUS, TEE_RADIUS + 4.0, Vector2(x, z).distance_to(tee_p))
	y = lerpf(y, float(h.heights[0]), tee_w)
	# The green: a tilted plane, blended into the ground around it.
	var pin_p: Vector2 = h.path[h.path.size() - 1]
	var to_pin := Vector2(x, z) - pin_p
	var green_w := 1.0 - smoothstep(float(h.green_radius), float(h.green_radius) + 5.0, to_pin.length())
	var green_y := float(h.heights[h.heights.size() - 1]) + (h.green_slope as Vector2).dot(to_pin)
	y = lerpf(y, green_y, green_w)
	# Bunkers sink, the lake is a bowl.
	for b in h.bunkers:
		var d := Vector2(x, z).distance_to(b[0])
		y -= 0.45 * (1.0 - smoothstep(float(b[1]) - 1.5, float(b[1]) + 0.5, d))
	var lake := _lake_value(h, x, z)
	if lake < 1.6:
		y -= 1.4 * (1.0 - smoothstep(0.6, 1.6, lake))
	return y

## Ground normal at (x, z) (from the height's slope).
static func normal(h: Dictionary, x: float, z: float) -> Vector3:
	var e := 0.25
	var dx := height(h, x + e, z) - height(h, x - e, z)
	var dz := height(h, x, z + e) - height(h, x, z - e)
	return Vector3(-dx, 2.0 * e, -dz).normalized()

## Water level of the lake (the ball under it is in the water).
static func water_level(h: Dictionary) -> float:
	if (h.lake as Array).is_empty():
		return -INF
	var c: Vector2 = h.lake[0]
	return _path_height(h, along(h, c.x, c.y).t) - 0.35

## What the ground is at (x, z).
static func lie(h: Dictionary, x: float, z: float) -> String:
	var p := Vector2(x, z)
	if p.distance_to(h.path[h.path.size() - 1]) <= float(h.green_radius):
		return "green"
	for b in h.bunkers:
		if p.distance_to(b[0]) <= float(b[1]):
			return "bunker"
	if _lake_value(h, x, z) < 1.0:
		return "agua"
	if p.distance_to(h.path[0]) <= TEE_RADIUS:
		return "tee"
	var where := along(h, x, z)
	if float(where.d) <= float(h.fairway_half) and float(where.t) >= float(h.fairway_from):
		return "fairway"
	if float(where.d) <= float(h.corridor_half):
		return "rough"
	return "fora"

## The ground as the ball asks for it: {h, n, lie}.
static func query(h: Dictionary, x: float, z: float) -> Dictionary:
	return {"h": height(h, x, z), "n": normal(h, x, z), "lie": lie(h, x, z)}

## Downhill direction and steepness of the green at (x, z) (for the grid).
static func slope(h: Dictionary, x: float, z: float) -> Vector2:
	var n := normal(h, x, z)
	return Vector2(n.x, n.z)


# ---------------------------------------------------------------- meshes ---
const COLORS := {
	"tee": Color("#7fc35a"), "fairway": Color("#6dbb4e"), "fairway_b": Color("#62ad45"),
	"rough": Color("#3f8a3a"), "fora": Color("#2f6b33"), "bunker": Color("#e8d29a"),
	"green": Color("#8bd16a"), "agua": Color("#2c6f86"),
}

## Builds hole [param index] under [param parent]: ground, water, trees,
## tee markers, the flag and the city in the distance. Returns the node.
static func build(parent: Node3D, index: int) -> Node3D:
	var h := hole(index)
	var root := Node3D.new()
	root.name = "Buraco%d" % (index + 1)
	parent.add_child(root)
	root.add_child(_ground(h))
	var water := _water(h)
	if water != null:
		root.add_child(water)
	_trees(root, h)
	_tee_markers(root, h)
	_flag(root, h)
	_city(root, h)
	return root

static func _bounds(h: Dictionary) -> Rect2:
	var rect := Rect2(h.path[0], Vector2.ZERO)
	for p in h.path:
		rect = rect.expand(p)
	return rect.grow(float(h.corridor_half) + MARGIN)

static func _ground(h: Dictionary) -> MeshInstance3D:
	var rect := _bounds(h)
	var nx := int(rect.size.x / CELL) + 1
	var nz := int(rect.size.y / CELL) + 1
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var points := PackedVector3Array()
	var colors := PackedColorArray()
	var total := length(h)
	for j in nz + 1:
		for i in nx + 1:
			var x := rect.position.x + i * CELL
			var z := rect.position.y + j * CELL
			points.append(Vector3(x, height(h, x, z), z))
			var kind := lie(h, x, z)
			if kind == "fairway":
				# Mowing stripes across the fairway, every 12 m along it.
				kind = "fairway" if int(float(along(h, x, z).t) * total / 12.0) % 2 == 0 else "fairway_b"
			colors.append(COLORS.get(kind, COLORS.rough))
	for j in nz:
		for i in nx:
			var a := j * (nx + 1) + i
			# Clockwise seen from above: the face up is the front one.
			for k in [a, a + 1, a + nx + 1, a + 1, a + nx + 2, a + nx + 1]:
				st.set_color(colors[k])
				st.add_vertex(points[k])
	st.generate_normals()
	var mesh := MeshInstance3D.new()
	mesh.name = "Gramado"
	mesh.mesh = st.commit()
	var material := StandardMaterial3D.new()
	material.vertex_color_use_as_albedo = true
	material.vertex_color_is_srgb = true   # the COLORS table is in sRGB
	material.roughness = 0.92
	mesh.material_override = material
	return mesh

static func _water(h: Dictionary) -> MeshInstance3D:
	if (h.lake as Array).is_empty():
		return null
	var c: Vector2 = h.lake[0]
	var r: Vector2 = h.lake[1]
	var disc := CylinderMesh.new()
	disc.top_radius = 1.0
	disc.bottom_radius = 1.0
	disc.height = 0.05
	disc.radial_segments = 48
	var mesh := MeshInstance3D.new()
	mesh.name = "Lago"
	mesh.mesh = disc
	mesh.scale = Vector3(r.x, 1.0, r.y)
	mesh.position = Vector3(c.x, water_level(h), c.y)
	var material := StandardMaterial3D.new()
	material.albedo_color = Color("#3a8fb0", 0.86)
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.roughness = 0.08
	material.metallic_specular = 0.9
	mesh.material_override = material
	return mesh

## Trees along both sides of the rough, every ~16 m (always the same).
static func _trees(root: Node3D, h: Dictionary) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(h.name)
	var trunk_material := StandardMaterial3D.new()
	trunk_material.albedo_color = Color("#6b4a2f")
	var leaf_materials: Array = []
	for tone in ["#2f7d43", "#3b8f3f", "#28683a"]:
		var m := StandardMaterial3D.new()
		m.albedo_color = Color(tone)
		m.roughness = 0.9
		leaf_materials.append(m)
	for i in range(1, h.path.size()):
		var a: Vector2 = h.path[i - 1]
		var b: Vector2 = h.path[i]
		var dir := (b - a).normalized()
		var side := Vector2(-dir.y, dir.x)
		var steps := int((b - a).length() / 16.0)
		for s in steps:
			for sign in [-1.0, 1.0]:
				var out := float(h.corridor_half) + rng.randf_range(3.0, 14.0)
				var p: Vector2 = a + dir * (s * 16.0 + rng.randf_range(0.0, 8.0)) + side * float(sign) * out
				if lie(h, p.x, p.y) != "fora":
					continue
				var tree := Node3D.new()
				tree.position = Vector3(p.x, height(h, p.x, p.y), p.y)
				var size := rng.randf_range(0.8, 1.3)
				tree.scale = Vector3.ONE * size
				var trunk := MeshInstance3D.new()
				var cyl := CylinderMesh.new()
				cyl.top_radius = 0.22
				cyl.bottom_radius = 0.3
				cyl.height = 2.4
				trunk.mesh = cyl
				trunk.position.y = 1.2
				trunk.material_override = trunk_material
				tree.add_child(trunk)
				for k in 2:
					var crown := MeshInstance3D.new()
					var sphere := SphereMesh.new()
					sphere.radius = 2.0 - k * 0.5
					sphere.height = sphere.radius * 1.8
					crown.mesh = sphere
					crown.position.y = 3.0 + k * 1.5
					crown.material_override = leaf_materials[rng.randi() % leaf_materials.size()]
					tree.add_child(crown)
				root.add_child(tree)

static func _tee_markers(root: Node3D, h: Dictionary) -> void:
	var t := tee(h)
	var forward := Vector3((h.path[1] as Vector2).x - t.x, 0, (h.path[1] as Vector2).y - t.z).normalized()
	var right := forward.cross(Vector3.UP)
	for sign in [-1.0, 1.0]:
		var marker := MeshInstance3D.new()
		var ball := SphereMesh.new()
		ball.radius = 0.22
		ball.height = 0.44
		marker.mesh = ball
		marker.position = t + right * sign * 2.6 + Vector3.UP * 0.2
		var m := StandardMaterial3D.new()
		m.albedo_color = VISUAL.YELLOW
		marker.material_override = m
		root.add_child(marker)

static func _flag(root: Node3D, h: Dictionary) -> void:
	var p := pin(h)
	var flag := Node3D.new()
	flag.name = "Bandeira"
	flag.position = p
	root.add_child(flag)
	var cup := MeshInstance3D.new()
	var hole_disc := CylinderMesh.new()
	hole_disc.top_radius = 0.16
	hole_disc.bottom_radius = 0.16
	hole_disc.height = 0.02
	cup.mesh = hole_disc
	cup.position.y = 0.012
	var dark := StandardMaterial3D.new()
	dark.albedo_color = Color("#141414")
	cup.material_override = dark
	flag.add_child(cup)
	var pole := MeshInstance3D.new()
	var stick := CylinderMesh.new()
	stick.top_radius = 0.035
	stick.bottom_radius = 0.035
	stick.height = 2.6
	pole.mesh = stick
	pole.position.y = 1.3
	var white := StandardMaterial3D.new()
	white.albedo_color = Color("#f4f4f0")
	pole.material_override = white
	flag.add_child(pole)
	var cloth := MeshInstance3D.new()
	var quad := QuadMesh.new()
	quad.size = Vector2(0.9, 0.55)
	cloth.mesh = quad
	cloth.position = Vector3(0.45, 2.3, 0)
	var red := StandardMaterial3D.new()
	red.albedo_color = VISUAL.CORAL
	red.cull_mode = BaseMaterial3D.CULL_DISABLED
	cloth.material_override = red
	cloth.name = "Pano"
	flag.add_child(cloth)

## The city below the hill: rows of colored houses far around the hole.
static func _city(root: Node3D, h: Dictionary) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(String(h.name) + "cidade")
	var rect := _bounds(h)
	var centre := rect.get_center()
	var reach := rect.size.length() * 0.5 + 60.0
	var tones := ["#f2c46b", "#e98f6b", "#f4e6c8", "#7fb3c9", "#c98fb8", "#f0a35e", "#d9d0b8"]
	var materials: Array = []
	for tone in tones:
		var m := StandardMaterial3D.new()
		m.albedo_color = Color(tone)
		m.roughness = 0.85
		materials.append(m)
	for k in 140:
		var angle := rng.randf_range(0.0, TAU)
		var dist := reach + rng.randf_range(0.0, 140.0)
		var house := MeshInstance3D.new()
		var box := BoxMesh.new()
		box.size = Vector3(rng.randf_range(5, 10), rng.randf_range(4, 9), rng.randf_range(5, 10))
		house.mesh = box
		house.position = Vector3(centre.x + cos(angle) * dist, -12.0 + box.size.y * 0.5 + rng.randf_range(-4.0, 10.0), centre.y + sin(angle) * dist)
		house.rotation.y = rng.randf_range(0, TAU)
		house.material_override = materials[k % materials.size()]
		root.add_child(house)
