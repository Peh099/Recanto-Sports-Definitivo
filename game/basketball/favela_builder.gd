extends RefCounted
## Procedural Rio favela around the street basketball court, after the
## sunset key art (game/ui/recanto/basquete.png): colorful stacked brick and
## plaster houses with flat slabs, blue water tanks, antennas and rebar, green
## hills covered in houses, power wires, and Christ the Redeemer on a peak.
##
## All houses go into ONE ArrayMesh with vertex colors (one draw call). The
## arena is drawn unshaded, so light and distance haze are baked into the
## colors here to match the flat cartoon look of the rest of the court.

## Wall paints (plaster) seen in the key art; brick is kept apart so some
## floors stay unpainted.
const PAINTS := [Color("#f07a45"), Color("#f7ac3c"), Color("#e2564a"), Color("#f5cf5c"), Color("#d75f86"),
	Color("#5fb596"), Color("#ef935f"), Color("#f3dfbc"), Color("#7aa3d6"), Color("#e48a6a")]
const BRICK := Color("#b95a3e")
const SLAB := Color("#a39a92")
const WINDOW := Color("#2c2433")
const FRAME := Color("#f6ead6")
const DOORS := [Color("#5a3d34"), Color("#3d6fa8"), Color("#2f7a63")]
const TANK := Color("#3772b8")
const METAL := Color("#3b3540")
const HILL := Color("#4f7348")
const HILL_DARK := Color("#3f5f3d")
const ROCK := Color("#7b6a68")
const STONE := Color("#f1e8da")
const HAZE := Color("#b77d98")
const FLOOR := 2.5
## Light baked into the unshaded vertex colors.
const SUN := Vector3(0.45, 0.8, 0.4)

var st := SurfaceTool.new()
var rng: RandomNumberGenerator
var parent: Node3D
var houses := 0
## Spots kept free of hill houses (landmarks): [Vector2 center, radius].
var clearings: Array = []
## Every mound drawn, as [center, radii]; terrain() is built from them.
var mounds: Array = []
## Every placed house, as [floor position, basis, width, depth].
var seated: Array = []


## Builds everything under [param target]. Returns the builder, which keeps
## the terrain and the placed houses (for checks such as cut_houses()).
static func build(target: Node3D, seed_value := 4519) -> RefCounted:
	var builder := new()
	builder.parent = target
	builder.rng = RandomNumberGenerator.new()
	builder.rng.seed = seed_value
	builder._build()
	return builder


func _build() -> void:
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	# Every mound first, so houses are seated on the full terrain (where two
	# hills overlap, the higher one counts).
	var hills := [
		[Vector3(0, 0, -48), Vector3(50, 12, 20), 0.0],
		[Vector3(0, 0, 52), Vector3(48, 12, 22), PI],
		[Vector3(-52, 0, 0), Vector3(22, 11, 40), PI * 0.5],
		[Vector3(52, 0, 0), Vector3(22, 11, 40), -PI * 0.5],
	]
	for hill in hills:
		_mound(hill[0], hill[1], HILL)
	_corcovado(Vector3(-14, 0, -80))
	_sugarloaf(Vector3(-20, 0, 78))
	for hill in hills:
		_hill_houses(hill[0], hill[1], hill[2])
	# Rows of houses right behind the court fences, facing the court.
	for side in [-1.0, 1.0]:
		_row(Vector3(side * 17.5, 0, 0), Vector3.FORWARD, 40.0, -side * PI * 0.5, 2, 4)
		_row(Vector3(0, 0, side * 19.5), Vector3.RIGHT, 28.0, 0.0 if side < 0.0 else PI, 1, 2)
	_wires()
	var mesh := st.commit()
	var item := MeshInstance3D.new()
	item.name = "Favela"
	item.mesh = mesh
	var paint := StandardMaterial3D.new()
	paint.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	paint.vertex_color_use_as_albedo = true
	paint.vertex_color_is_srgb = true
	item.material_override = paint
	item.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(item)


# --- Geometry helpers --------------------------------------------------------

func _shade(color: Color, normal: Vector3, at: Vector3) -> Color:
	var light := 0.66 + 0.34 * maxf(normal.dot(SUN.normalized()), 0.0)
	var lit := Color(color.r * light, color.g * light, color.b * light)
	var far := smoothstep(34.0, 110.0, Vector2(at.x, at.z).length())
	return lit.lerp(HAZE, far * 0.35)

## Box with its own transform; colors are shaded per face.
func _box(xf: Transform3D, size: Vector3, color: Color) -> void:
	var h := size * 0.5
	var faces := [
		[Vector3.RIGHT, Vector3.UP, Vector3.BACK], [Vector3.LEFT, Vector3.UP, Vector3.FORWARD],
		[Vector3.UP, Vector3.BACK, Vector3.RIGHT], [Vector3.DOWN, Vector3.FORWARD, Vector3.RIGHT],
		[Vector3.BACK, Vector3.UP, Vector3.LEFT], [Vector3.FORWARD, Vector3.UP, Vector3.RIGHT],
	]
	var center := xf.origin
	for face in faces:
		var n: Vector3 = face[0]
		var u: Vector3 = face[1]
		var v: Vector3 = face[2]
		var c := n * h
		var du := u * h
		var dv := v * h
		var corners := [c - du - dv, c - du + dv, c + du + dv, c + du - dv]
		var world_n := (xf.basis * n).normalized()
		st.set_normal(world_n)
		st.set_color(_shade(color, world_n, center))
		for index in [0, 2, 1, 0, 3, 2]:
			st.add_vertex(xf * (corners[index] as Vector3))

func _cylinder(xf: Transform3D, radius: float, height: float, color: Color, sides := 10) -> void:
	var center := xf.origin
	for i in sides:
		var a0 := TAU * i / sides
		var a1 := TAU * (i + 1) / sides
		var p0 := Vector3(cos(a0) * radius, 0, sin(a0) * radius)
		var p1 := Vector3(cos(a1) * radius, 0, sin(a1) * radius)
		var up := Vector3.UP * height
		var n := (xf.basis * Vector3(cos((a0 + a1) * 0.5), 0, sin((a0 + a1) * 0.5))).normalized()
		st.set_normal(n)
		st.set_color(_shade(color, n, center))
		for p in [p0, p1 + up, p1, p0, p0 + up, p1 + up]:
			st.add_vertex(xf * (p as Vector3))
		var top := (xf.basis * Vector3.UP).normalized()
		st.set_normal(top)
		st.set_color(_shade(color.lightened(0.08), top, center))
		for p in [up, p0 + up, p1 + up]:
			st.add_vertex(xf * (p as Vector3))


# --- Houses -----------------------------------------------------------------

## Height steps between neighbors, so the slabs and floors of houses that
## touch never sit on the same plane (coplanar faces flicker).
const LIFTS := [0.0, 0.07, 0.14, 0.035, 0.105]

## One house: [param width] (x) and [param depth] (z), front faces local +z.
## [param footing] is how far a concrete base reaches below the ground floor,
## so houses on slopes stand on it instead of floating.
func _house(base: Transform3D, width: float, depth: float, floors: int, detail := true, footing := 0.3) -> void:
	houses += 1
	var lift: float = LIFTS[houses % LIFTS.size()]
	base = base * Transform3D(Basis(), Vector3(0, lift, 0))
	var reach := footing + lift
	_box(base * Transform3D(Basis(), Vector3(0, -reach * 0.5, 0)), Vector3(width - 0.04, reach, depth - 0.04), BRICK.darkened(0.12))
	var paint: Color = PAINTS[rng.randi() % PAINTS.size()]
	var brick_from := floors if rng.randf() < 0.6 else rng.randi_range(0, floors - 1)
	var w := width
	var d := depth
	var shift := 0.0
	for f in floors:
		var y := f * FLOOR
		var wall := BRICK if f >= brick_from else paint
		if f > 0 and rng.randf() < 0.5:
			# Upper floors are often a bit smaller or pushed sideways.
			w = clampf(w * rng.randf_range(0.78, 1.0), 2.4, width)
			shift = clampf(shift + rng.randf_range(-0.5, 0.5), -(width - w) * 0.5, (width - w) * 0.5)
		var floor_xf := base * Transform3D(Basis(), Vector3(shift, y, 0))
		_box(floor_xf * Transform3D(Basis(), Vector3(0, FLOOR * 0.5, 0)), Vector3(w, FLOOR, d), wall)
		if wall == BRICK and detail:
			# Mortar lines on brick floors.
			for k in 3:
				_box(floor_xf * Transform3D(Basis(), Vector3(0, 0.6 + k * 0.62, d * 0.5 + 0.01)), Vector3(w, 0.05, 0.02), BRICK.lightened(0.25))
		_box(floor_xf * Transform3D(Basis(), Vector3(0, FLOOR, 0)), Vector3(w + 0.25, 0.16, d + 0.25), SLAB)
		var windows := maxi(1, int(w / 1.7))
		for k in windows:
			var x := (k + 0.5) * w / windows - w * 0.5
			var is_door := f == 0 and k == 0 and detail
			var size := Vector2(0.78, 1.75) if is_door else Vector2(0.72, 0.78)
			var wy := size.y * 0.5 + 0.05 if is_door else 1.35
			var front := floor_xf * Transform3D(Basis(), Vector3(x, wy, d * 0.5))
			if detail:
				_box(front * Transform3D(Basis(), Vector3(0, 0, 0.02)), Vector3(size.x + 0.2, size.y + 0.2, 0.04), FRAME)
			var hole: Color = DOORS[rng.randi() % DOORS.size()] if is_door else WINDOW
			_box(front * Transform3D(Basis(), Vector3(0, 0, 0.05)), Vector3(size.x, size.y, 0.04), hole)
			if not is_door and detail and rng.randf() < 0.35:
				# Air conditioner box under some windows.
				_box(front * Transform3D(Basis(), Vector3(0.1, -0.62, 0.18)), Vector3(0.55, 0.32, 0.36), FRAME.darkened(0.12))
		if detail:
			for sx in [-1.0, 1.0]:
				if rng.randf() < 0.6:
					var side := floor_xf * Transform3D(Basis(Vector3.UP, sx * PI * 0.5), Vector3(sx * w * 0.5, 1.35, rng.randf_range(-d * 0.25, d * 0.25)))
					_box(side * Transform3D(Basis(), Vector3(0, 0, 0.03)), Vector3(0.65, 0.7, 0.05), WINDOW)
	# Roof: water tank, antenna, rebar waiting for the next floor.
	var roof := base * Transform3D(Basis(), Vector3(shift, floors * FLOOR + 0.08, 0))
	if rng.randf() < 0.75:
		var tank_at := Vector3(rng.randf_range(-w * 0.3, w * 0.3), 0, rng.randf_range(-d * 0.25, d * 0.15))
		_box(roof * Transform3D(Basis(), tank_at + Vector3(0, 0.12, 0)), Vector3(1.0, 0.24, 1.0), SLAB.darkened(0.15))
		_cylinder(roof * Transform3D(Basis(), tank_at + Vector3(0, 0.24, 0)), 0.48, 0.62, TANK)
	if rng.randf() < 0.45:
		var mast := roof * Transform3D(Basis(), Vector3(rng.randf_range(-w * 0.35, w * 0.35), 0.8, -d * 0.3))
		_box(mast, Vector3(0.06, 1.6, 0.06), METAL)
		for k in 3:
			_box(mast * Transform3D(Basis(), Vector3(0, 0.25 + k * 0.22, 0)), Vector3(0.9 - k * 0.2, 0.04, 0.04), METAL)
	if detail and rng.randf() < 0.35:
		for corner in [Vector3(-w, 0, -d), Vector3(w, 0, -d), Vector3(-w, 0, d), Vector3(w, 0, d)]:
			_box(roof * Transform3D(Basis(), corner * 0.45 + Vector3(0, 0.35, 0)), Vector3(0.05, 0.7, 0.05), Color("#6e4a3d"))
	if rng.randf() < 0.3:
		# Small roof room (laje extension) in another color.
		var extra: Color = PAINTS[rng.randi() % PAINTS.size()]
		_box(roof * Transform3D(Basis(), Vector3(w * 0.25, FLOOR * 0.4, -d * 0.2)), Vector3(w * 0.45, FLOOR * 0.8, d * 0.5), extra)

## Footprint sample points (unit square): corners, edge middles and center.
## The hills are convex, so the highest ground can be inside the footprint.
const FOOT_SAMPLES := [Vector3(-1, 0, -1), Vector3(0, 0, -1), Vector3(1, 0, -1), Vector3(-1, 0, 0), Vector3.ZERO,
	Vector3(1, 0, 0), Vector3(-1, 0, 1), Vector3(0, 0, 1), Vector3(1, 0, 1)]

## Lowest and highest terrain under a footprint centered at [param at].
func _footprint_ground(at: Vector3, turn: Basis, width: float, depth: float) -> Vector2:
	var low := INF
	var high := -INF
	for sample in FOOT_SAMPLES:
		var h := terrain(at + turn * ((sample as Vector3) * Vector3(width, 0, depth) * 0.5))
		low = minf(low, h)
		high = maxf(high, h)
	return Vector2(low, high)

## Places a house whose floor sits just under the highest ground of its
## footprint, with a brick base down to the lowest. Returns false if the
## ground is too steep for it.
func _seat_house(at: Vector3, turn: Basis, width: float, depth: float, floors: int, detail: bool, sink := 0.5) -> bool:
	var ground := _footprint_ground(at, turn, width, depth)
	if ground.y - ground.x > 3.6:
		return false
	var floor_y := maxf(ground.y - sink, 0.0)
	_house(Transform3D(turn, Vector3(at.x, floor_y, at.z)), width, depth, floors, detail, floor_y - ground.x + 0.9)
	seated.append([Vector3(at.x, floor_y, at.z), turn, width, depth])
	return true

## A packed row of houses along [param along], centered on [param center].
func _row(center: Vector3, along: Vector3, length: float, yaw: float, min_floors: int, max_floors: int) -> void:
	var t := -length * 0.5
	while t < length * 0.5:
		# The last house is cut to fit, so rows never run into the next row.
		var width := minf(rng.randf_range(3.8, 6.2), length * 0.5 - t)
		if width < 2.6:
			break
		var depth := rng.randf_range(5.0, 7.0)
		var at := center + along * (t + width * 0.5)
		# Push houses back by half their depth so all fronts line up on the alley.
		var back := Vector3(0, 0, -depth * 0.5).rotated(Vector3.UP, yaw)
		var turn := Basis(Vector3.UP, yaw + rng.randf_range(-0.04, 0.04))
		_seat_house(at + back, turn, width, depth, rng.randi_range(min_floors, max_floors), true, 0.0)
		t += width + rng.randf_range(0.05, 0.5)

## Terrain height at a world point: the highest of all mounds (axis-aligned
## half ellipsoids, exactly as _mound draws them), or 0 on flat ground.
func terrain(at: Vector3) -> float:
	var best := 0.0
	for mound in mounds:
		best = maxf(best, _mound_height(mound[0], mound[1], at))
	return best

func _mound_height(center: Vector3, radii: Vector3, at: Vector3) -> float:
	var k := 1.0 - pow((at.x - center.x) / radii.x, 2.0) - pow((at.z - center.z) / radii.z, 2.0)
	return radii.y * sqrt(k) if k > 0.0 else -1.0

## Houses on the side of a hill mound facing the court ([param yaw] turns
## local +z toward it). The mound must already be registered.
func _hill_houses(center: Vector3, radii: Vector3, yaw: float) -> void:
	var right := Vector3.RIGHT.rotated(Vector3.UP, yaw)
	var front := Vector3.BACK.rotated(Vector3.UP, yaw)
	# Half extents of the mound along the house rows and toward the court.
	var span_right := radii.x if absf(right.x) > 0.5 else radii.z
	var span_front := radii.x if absf(front.x) > 0.5 else radii.z
	var a := -span_right * 0.9
	while a < span_right * 0.9:
		var b := span_front * 0.95
		while b > -span_front * 0.1:
			var at := center + right * (a + rng.randf_range(-0.8, 0.8)) + front * (b + rng.randf_range(-0.5, 0.5))
			if _mound_height(center, radii, at) >= 0.0 and rng.randf() > 0.12 and not _cleared(at):
				var turn := Basis(Vector3.UP, yaw + rng.randf_range(-0.12, 0.12))
				_seat_house(at, turn, rng.randf_range(3.0, 4.4), rng.randf_range(2.8, 3.6), rng.randi_range(1, 3), false)
			b -= 3.1
		a += 4.4

## Count of houses the terrain cuts into: ground more than [param tolerance]
## above the floor anywhere under the house. Used by tests; 0 is the goal.
func cut_houses(tolerance := 0.6) -> int:
	var count := 0
	for house in seated:
		var ground := _footprint_ground(house[0], house[1], house[2], house[3])
		if ground.y > (house[0] as Vector3).y + tolerance:
			count += 1
	return count

func _mound(center: Vector3, radii: Vector3, color: Color) -> void:
	mounds.append([center, radii])
	var sphere := SphereMesh.new()
	sphere.radius = 1.0
	sphere.height = 2.0
	sphere.radial_segments = 28
	sphere.rings = 14
	var item := MeshInstance3D.new()
	item.mesh = sphere
	item.position = center
	item.scale = radii
	var paint := StandardMaterial3D.new()
	paint.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	var far := smoothstep(34.0, 110.0, Vector2(center.x, center.z).length())
	paint.albedo_color = color.lerp(HAZE, far * 0.35)
	item.material_override = paint
	item.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(item)


# --- Landmarks --------------------------------------------------------------

## Corcovado: a steep green peak with Christ the Redeemer on top.
func _corcovado(at: Vector3) -> void:
	# Shoulders of the mountain, then the steep green peak and its rocky top,
	# tall enough to rise above the favela hill seen from the court.
	_mound(at + Vector3(-16, 0, 4), Vector3(18, 26, 12), HILL_DARK)
	_mound(at + Vector3(13, 0, 2), Vector3(14, 20, 10), HILL_DARK.lightened(0.04))
	_mound(at, Vector3(12, 44, 10), HILL_DARK.darkened(0.05))
	_mound(at + Vector3(0, 33, 0), Vector3(7, 11.5, 6), ROCK)
	var stone := STONE.lerp(HAZE, 0.08)
	# Statue, built in units of S so its size is one knob.
	var s := 1.5
	var base := Transform3D(Basis(Vector3.UP, 0.12), at + Vector3(0, 43.8, 0))
	var part := func(offset: Vector3, size: Vector3, color: Color):
		_box(base * Transform3D(Basis(), offset * s), size * s, color)
	part.call(Vector3(0, 0.6, 0), Vector3(3.2, 1.2, 3.2), ROCK.lightened(0.15))
	part.call(Vector3(0, 1.9, 0), Vector3(2.1, 1.6, 2.1), stone.darkened(0.14))
	# Robe flaring to the feet, chest, arms wide open with hanging sleeves, head.
	for k in 6:
		var wide := lerpf(2.1, 1.35, k / 5.0)
		part.call(Vector3(0, 3.2 + k * 0.9, 0), Vector3(wide, 0.95, wide * 0.62), stone)
	part.call(Vector3(0, 8.3, 0), Vector3(10.2, 1.0, 0.85), stone)
	for sx in [-1.0, 1.0]:
		part.call(Vector3(sx * 3.2, 7.6, 0), Vector3(2.6, 0.9, 0.7), stone.darkened(0.06))
		part.call(Vector3(sx * 5.2, 8.1, 0), Vector3(0.55, 1.2, 0.7), stone)
	part.call(Vector3(0, 9.0, 0), Vector3(0.6, 0.5, 0.6), stone.darkened(0.08))
	part.call(Vector3(0, 9.75, 0), Vector3(1.1, 1.25, 1.1), stone)
	part.call(Vector3(0, 10.45, 0), Vector3(1.3, 0.3, 1.25), stone.darkened(0.1))

## Sugarloaf-style rock on the opposite end.
func _sugarloaf(at: Vector3) -> void:
	_mound(at, Vector3(10, 40, 11), ROCK)
	_mound(at + Vector3(16, 0, -2), Vector3(11, 26, 10), ROCK.darkened(0.08))
	_mound(at + Vector3(-4, 0, -4), Vector3(16, 14, 12), HILL_DARK)

## Power poles along the alleys with the tangle of wires ("gatos").
func _wires() -> void:
	for side in [-1.0, 1.0]:
		var poles: Array[Vector3] = []
		for i in 6:
			var z := -18.0 + i * 7.2
			var foot := Vector3(side * 13.6, 0, z)
			_box(Transform3D(Basis(), foot + Vector3(0, 3.6, 0)), Vector3(0.22, 7.2, 0.22), Color("#8a8079"))
			_box(Transform3D(Basis(), foot + Vector3(0, 6.6, 0)), Vector3(0.12, 0.12, 1.6), Color("#8a8079"))
			poles.append(foot + Vector3(0, 6.6, 0))
		for i in poles.size() - 1:
			for k in 3:
				var lift := Vector3(0, -k * 0.25, (k - 1) * 0.6)
				_wire(poles[i] + lift, poles[i + 1] + lift, 0.45 + k * 0.15)
			# Wires running to the houses.
			_wire(poles[i], Vector3(side * 17.6, 5.2 + rng.randf_range(-1.0, 1.0), poles[i].z + rng.randf_range(-2.0, 2.0)), 0.3)

func _wire(a: Vector3, b: Vector3, sag: float) -> void:
	var points := 5
	var previous := a
	for i in range(1, points + 1):
		var t := float(i) / points
		var p := a.lerp(b, t) + Vector3.DOWN * sag * 4.0 * t * (1.0 - t)
		var mid := (previous + p) * 0.5
		var length := previous.distance_to(p)
		var forward := (p - previous).normalized()
		var basis := Basis.looking_at(forward, Vector3.UP if absf(forward.y) < 0.95 else Vector3.RIGHT)
		_box(Transform3D(basis, mid), Vector3(0.035, 0.035, length), Color("#1e1a22"))
		previous = p

func _cleared(at: Vector3) -> bool:
	for spot in clearings:
		if Vector2(at.x, at.z).distance_to(spot[0]) < float(spot[1]):
			return true
	return false
