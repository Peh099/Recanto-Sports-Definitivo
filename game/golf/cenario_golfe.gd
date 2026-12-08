extends RefCounted
## The land around a golf hole (game/golf/campo_golfe.gd build()): one
## continuous ground from the edge of the hole's own mesh out to the far
## mountains (no gap, no void under the horizon), and what stands on it.
##
## "morro": the course on a hilltop; past its ridge the land falls to a
## valley city (winding streets with houses climbing the slopes, a downtown of
## apartment towers, a church, a big water tank, a dirt football pitch) and
## rises again to forested mountains with antenna masts; kites over the
## houses. "orla": the course along a bay; a sand beach with umbrellas,
## kiosks and lifeguard posts, the boardwalk with its wave pattern, the
## seafront avenue and its towers, the town behind it on a street grid, the
## coastal mountains, islands, a lighthouse and boats; gulls. "centro":
## downtown on the flat, a square grid of streets around the hole (its own
## avenue running on) with blocks of towers and office buildings and a few
## parks, then forested mountains with antenna masts. All: forests, clouds
## drifting, birds circling.
##
## Everything is procedural (no image files) and seeded by the hole's name,
## so a hole always looks the same, for every player of a LAN match. Houses,
## trees and the rest are MultiMeshes of a few prototype meshes built once
## (spatial_env_golf_scenery.gdshader tints each instance). Nothing here is
## solid for the ball: it all stands outside the area of play.
##
## build() takes {theme, rect (the hole mesh's exact extent), cell, height
## Callable(x, z) -> float, look Callable(x, z) -> [tint, uv, uv2], wild
## Callable(x, z) -> bool (spots inside the hole for extra trees), lakes
## [[centre, radii, level]], seed String, noise Texture2D, road (a city
## hole's street: [Vector2 a, Vector2 b, half width] or empty)}.

const TERRAIN_SHADER := preload("res://game/golf/spatial_env_golf_terrain.gdshader")
const WATER_SHADER := preload("res://game/golf/spatial_env_golf_water.gdshader")
const LAVA_SHADER := preload("res://game/golf/spatial_env_golf_lava.gdshader")
const SCENERY_SHADER := preload("res://game/golf/spatial_env_golf_scenery.gdshader")

## How far the land is drawn past the hole (m) and the width of the band
## where it blends from the hole's own edge into the landscape.
const FAR := 1750.0
const NEAR := 70.0
## Sea level of the "orla" (m).
const SEA := -2.2
## The orla: how far (m) past the hole's ground the beach begins (on average,
## along the coast it swings 25 m either way), and how deep inland the sandy
## restinga runs behind it before the grass of the plain.
const COAST_GAP := 30.0
const RESTINGA := 150.0
## Size of the cells that remember what was built where (m).
const OCCUPY := 4.0
## Morro: town only on the low ground: no street, house or tower higher than this
## over the valley floor (m) nor farther than URBAN_REACH from the hole; the
## mountains above MOUNTAIN are woods.
const URBAN_TOP := 45.0
const URBAN_REACH := 720.0
const MOUNTAIN := 55.0
## Centro: how far out (m) the city's grid of blocks reaches, the size of a
## block (m, street to street) and the detailed towers' reach (past it,
## plainer office blocks).
const CITY_REACH := 850.0
const BLOCK := Vector2(87.5, 90.0)
const CITY_DETAIL := 300.0

const HOUSE_TINTS := ["#f2d16b", "#e8875f", "#7fb8d6", "#e9e1cf", "#c9a2d6", "#8fcf9a", "#f2a7b0",
	"#d4643f", "#b9b2a4", "#ffffff", "#6fa8a0", "#f4b860", "#a9c9e8"]
const FAVELA_TINTS := ["#b5653f", "#c47a52", "#a9a296", "#d9d2c3", "#e3b25a", "#7fb8d6", "#e8875f"]
const TOWER_TINTS := ["#f0ece3", "#dfd5c5", "#b9cedf", "#ead9c0", "#a6bac9", "#f4ebd7", "#95b2c4", "#e3c5a6", "#d2d9e2", "#e7cfc0"]
const LEAF_TINTS := ["#47823a", "#589444", "#3b7236", "#6aa24a", "#437d41", "#538a46"]
const BLOSSOM_TINTS := ["#f2c52c", "#df60a8", "#589444", "#47823a", "#6aa24a"]
const CANVAS_TINTS := ["#f2765f", "#58b6c9", "#f4d35e", "#f4f1e8", "#7cc26a", "#e86fa0", "#ff9f43"]

# The hole being dressed (set by build()).
static var _rect := Rect2()
static var _height: Callable
static var _theme := "morro"
static var _centre := Vector2.ZERO
static var _y0 := 0.0
static var _valley := 0.0
static var _lava_floor := -18.0
static var _sea_dir := Vector2(-1, 0)
static var _side := Vector2(0, 1)
static var _support := 0.0
static var _lakes: Array = []
static var _big := FastNoiseLite.new()
static var _small := FastNoiseLite.new()
static var _zone := FastNoiseLite.new()
static var _ridge := FastNoiseLite.new()
static var _occupied := {}
## Prototype meshes, built once.
static var _protos := {}
## The trees placed inside the hole's own ground, past its rough, by the
## last build() ([Vector2 where, size]): campo_golfe.gd makes them solid.
static var wild_spots: Array = []


# ------------------------------------------------------------------ build ---
## Dresses [param root] (the hole's node) with the land around it.
static func build(root: Node3D, info: Dictionary) -> void:
	_setup(info)
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(String(info.seed) + "cenario")
	var scenery := Node3D.new()
	scenery.name = "Cenario"
	root.add_child(scenery)
	var placed := {}
	var anim: Array = []
	if _theme == "orla":
		_coast(scenery, rng, placed, anim)
	elif _theme == "centro":
		_downtown(scenery, rng, placed, info)
	elif _theme not in ["vulcao", "abismo"]:
		_city(scenery, rng, placed, anim)
	if _theme != "vulcao":
		_forest(rng, placed, info)
	else:
		wild_spots.clear()
	_clouds(scenery, rng)
	_birds(scenery, rng, anim)
	for name in placed:
		scenery.add_child(_instances(name, placed[name]))
	scenery.add_child(_terrain(info))
	root.set_meta("cenario_anim", anim)

## Moves what moves in the scenery of [param root] (a hole built by
## campo_golfe.gd) to the course clock [param t]: kites sway, birds and gulls
## circle, boats bob, clouds drift.
static func animate(root: Node3D, t: float) -> void:
	var clouds := root.get_node_or_null("Cenario/Nuvens") as Node3D
	if clouds != null:
		clouds.rotation.y = t * 0.0035
	for item in root.get_meta("cenario_anim", []):
		var mm: MultiMesh = item.mm
		var data: Array = item.data
		for k in data.size():
			var d: Dictionary = data[k]
			var phase := float(d.phase)
			match String(item.kind):
				"pipa":
					var sway := sin(t * 0.8 + phase)
					var basis := Basis(Vector3.UP, float(d.yaw)) * Basis(Vector3.FORWARD, sway * 0.35) * Basis(Vector3.RIGHT, -0.5 + 0.15 * sin(t * 1.3 + phase))
					mm.set_instance_transform(k, Transform3D(basis.scaled(Vector3.ONE * float(d.size)), d.at + Vector3(sway * 2.5, 1.5 * sin(t * 0.6 + phase * 2.0), 0)))
				"ave":
					var a := t * float(d.speed) + phase
					var at: Vector3 = d.centre + Vector3(cos(a) * float(d.radius), 3.0 * sin(t * 0.7 + phase), sin(a) * float(d.radius))
					var flap := 1.0 + 0.7 * sin(t * 9.0 + phase * 3.0)
					var basis := Basis(Vector3.UP, -a + (PI if float(d.speed) > 0.0 else 0.0)).scaled(Vector3(float(d.size), float(d.size) * flap, float(d.size)))
					mm.set_instance_transform(k, Transform3D(basis, at))
				"barco":
					var basis := Basis(Vector3.UP, float(d.yaw)) * Basis(Vector3.FORWARD, 0.05 * sin(t * 1.1 + phase)) * Basis(Vector3.RIGHT, 0.03 * sin(t * 0.8 + phase))
					var drift: Vector3 = d.way * fmod(t * 1.2 + phase * 20.0, 120.0)
					mm.set_instance_transform(k, Transform3D(basis.scaled(Vector3.ONE * float(d.size)), d.at + drift + Vector3.UP * 0.18 * sin(t * 1.3 + phase)))

static func _setup(info: Dictionary) -> void:
	_rect = info.rect
	_height = info.height
	_theme = String(info.theme)
	_lakes = info.get("lakes", [])
	_centre = _rect.get_center()
	_occupied = {}
	var seed := hash(String(info.seed))
	for n in [_big, _small, _zone, _ridge]:
		(n as FastNoiseLite).seed = seed
	_big.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	_big.frequency = 0.0022
	_big.fractal_octaves = 4
	_small.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	_small.frequency = 0.02
	_small.fractal_octaves = 2
	_zone.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	_zone.frequency = 0.006
	_zone.fractal_octaves = 2
	_ridge.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	_ridge.frequency = 0.0035
	_ridge.fractal_type = FastNoiseLite.FRACTAL_RIDGED
	_ridge.fractal_octaves = 3
	_ridge.seed = seed + 7
	_zone.seed = seed + 13
	# The level of the hole's edge, all around, and the lowest ground inside the hole.
	var total := 0.0
	var min_y := INF
	var n := 0
	for k in 64:
		var p := _ring_point(0.0, k / 8.0)
		var hy := float(_height.call(p.x, p.y))
		total += hy
		min_y = minf(min_y, hy)
		n += 1
	for ix in 5:
		for iz in 5:
			var px := lerpf(_rect.position.x, _rect.end.x, float(ix) / 4.0)
			var pz := lerpf(_rect.position.y, _rect.end.y, float(iz) / 4.0)
			min_y = minf(min_y, float(_height.call(px, pz)))
	_y0 = total / n
	_valley = _y0 - 34.0
	_lava_floor = minf(min_y - 12.0, -14.0)
	# By the sea: the sea lies beyond the hole's biggest lake (or west).
	_sea_dir = Vector2(-1, 0)
	var biggest := 3000.0
	for lake in _lakes:
		var r: Vector2 = lake[1]
		if r.x * r.y * PI > biggest:
			biggest = r.x * r.y * PI
			var away: Vector2 = (lake[0] as Vector2) - _centre
			if away.length() > 1.0:
				_sea_dir = away.normalized()
	_side = Vector2(-_sea_dir.y, _sea_dir.x)
	_support = absf(_sea_dir.x) * _rect.size.x * 0.5 + absf(_sea_dir.y) * _rect.size.y * 0.5


# ----------------------------------------------------------------- ground ---
## Distance (m) from (x, z) to the hole's drawn ground (0 inside it).
static func _off(p: Vector2) -> float:
	return p.distance_to(_clamp(p))

static func _clamp(p: Vector2) -> Vector2:
	return Vector2(clampf(p.x, _rect.position.x, _rect.end.x), clampf(p.y, _rect.position.y, _rect.end.y))

## Height of the land at [param p]: the hole's own edge where it meets it,
## the landscape beyond.
static func ground(p: Vector2) -> float:
	var off := _off(p)
	var y := _land(p, off)
	if off < NEAR:
		var q := _clamp(p)
		var base := float(_height.call(q.x, q.y))
		y = lerpf(base + off * (0.0 if _theme == "centro" else 0.12), y, smoothstep(0.0, NEAR, off))
	return _lake_rim(p, y, off)

## The landscape itself (past the blend band).
static func _land(p: Vector2, off: float) -> float:
	var big := _big.get_noise_2d(p.x, p.y)
	var bumps := _small.get_noise_2d(p.x, p.y) * (1.2 + off * 0.01)
	if _theme == "vulcao":
		# Volcanic caldera: drops to a glowing magma basin well below the playable course, then rises into jagged crater rims.
		var basin := lerpf(_y0 + 1.0, _lava_floor - 4.0 + big * 6.0, smoothstep(35.0, 190.0, off))
		var rim := smoothstep(340.0, 920.0, off)
		return basin + rim * (220.0 + 140.0 * big + 180.0 * _ridge.get_noise_2d(p.x, p.y)) + bumps
	if _theme == "abismo":
		# Cliff island surrounded by deep ocean drops and far rocky sea stacks.
		var drop := lerpf(_y0, -28.0, smoothstep(25.0, 145.0, off))
		var lump := _zone.get_noise_2d(p.x * 0.5, p.y * 0.5)
		var stack := smoothstep(0.18, 0.52, lump) * 95.0 * smoothstep(260.0, 520.0, off)
		return maxf(drop, -28.0 + stack) + bumps * 0.5
	if _theme == "centro":
		# Flat downtown, then the mountains around it.
		var start := CITY_REACH + 80.0 + 150.0 * _zone.get_noise_2d(p.x * 0.3, p.y * 0.3)
		var mountains := smoothstep(start, start + 600.0, off)
		return _y0 + bumps * 0.4 * smoothstep(CITY_REACH - 200.0, CITY_REACH, off) + mountains * (130.0 + 110.0 * big + 120.0 * _ridge.get_noise_2d(p.x, p.y))
	if _theme == "orla":
		var u := _coast_u(p)
		# Behind the dunes the land is a low plain, then the coastal
		# mountains rise inland.
		var y := lerpf(_y0 + 2.0, 1.6 + big * 0.8, smoothstep(30.0, 150.0, off))
		var hills := smoothstep(380.0, 1050.0, -u)
		y += hills * (90.0 + 120.0 * big + 110.0 * _ridge.get_noise_2d(p.x, p.y)) + bumps * smoothstep(80.0, 300.0, -u)
		# The beach slopes into the sea; far out, islands.
		y = minf(y, 0.9 - 0.075 * u)
		y = maxf(y, -12.0)
		# Islands: rounded humps where the slow noise peaks, far out at sea.
		var lump := _zone.get_noise_2d(p.x * 0.6, p.y * 0.6)
		var island := (smoothstep(0.22, 0.5, lump) * 75.0 + maxf(0.0, lump - 0.45) * 160.0) * smoothstep(260.0, 480.0, u)
		return maxf(y, -12.0 + island)
	# The ridge of the hill, down to the valley, up to the mountains.
	var y := lerpf(_y0 + 4.0, _valley + big * 9.0, smoothstep(40.0, 230.0, off))
	var start := 420.0 + 180.0 * _zone.get_noise_2d(p.x * 0.3, p.y * 0.3)
	var rise := smoothstep(start, start + 650.0, off)
	y += rise * (130.0 + 110.0 * big + 120.0 * _ridge.get_noise_2d(p.x, p.y))
	y += smoothstep(200.0, 600.0, off) * 30.0 * (_ridge.get_noise_2d(p.x * 2.0, p.y * 2.0) - 0.3)
	return y + bumps

## Lakes of the hole that reach past its ground: there the land stays above
## their water, so the edge of a lake disc is never seen hanging in the air.
static func _lake_rim(p: Vector2, y: float, off: float) -> float:
	if off <= 0.0:
		return y
	var w := smoothstep(0.0, 10.0, off)
	for lake in _lakes:
		var c: Vector2 = lake[0]
		var r: Vector2 = lake[1]
		var level := float(lake[2])
		var v := pow((p.x - c.x) / r.x, 2) + pow((p.y - c.y) / r.y, 2)
		# Past the hole the ground stays above the water, so the lake's disc
		# never shows out there (it ends under the bank).
		if v < 2.2:
			y = lerpf(y, maxf(y, level + 0.4), w)
	return y

## Whether [param p] is in (or, scaled by [param grow], by) one of the
## hole's lakes.
static func _in_lake(p: Vector2, grow := 1.0) -> bool:
	for lake in _lakes:
		var c: Vector2 = lake[0]
		var r: Vector2 = lake[1]
		if pow((p.x - c.x) / r.x, 2) + pow((p.y - c.y) / r.y, 2) < grow:
			return true
	return false

## Across the coast (orla): < 0 inland, 0 at the waterline's top, > 0 at sea.
static func _coast_u(p: Vector2) -> float:
	var rel := p - _centre
	var s := rel.dot(_sea_dir) - _support
	var l := rel.dot(_side)
	var coast := COAST_GAP + 25.0 * _zone.get_noise_1d(l * 0.4) + 0.00008 * l * l
	return s - coast

## The point at coast coordinates (l along it, u across).
static func _coast_point(l: float, u: float) -> Vector2:
	var coast := COAST_GAP + 25.0 * _zone.get_noise_1d(l * 0.4) + 0.00008 * l * l
	return _centre + _sea_dir * (u + coast + _support) + _side * l

static func _slope(p: Vector2) -> float:
	var e := 4.0
	var dx := ground(p + Vector2(e, 0)) - ground(p - Vector2(e, 0))
	var dz := ground(p + Vector2(0, e)) - ground(p - Vector2(0, e))
	return Vector2(dx, dz).length() / (2.0 * e)

## A point [param off] m away from the hole's ground, at [param g] (0..8)
## around it: 4 straight sides and 4 rounded corners, clockwise from the
## top-left (the same g lines up on every ring).
static func _ring_point(off: float, g: float) -> Vector2:
	var seg := int(floorf(g)) % 8
	var f := g - floorf(g)
	var x0 := _rect.position.x
	var z0 := _rect.position.y
	var x1 := _rect.end.x
	var z1 := _rect.end.y
	match seg:
		0:
			return Vector2(lerpf(x0, x1, f), z0 - off)
		1:
			var a := -PI * 0.5 + f * PI * 0.5
			return Vector2(x1, z0) + Vector2(cos(a), sin(a)) * off
		2:
			return Vector2(x1 + off, lerpf(z0, z1, f))
		3:
			var a := f * PI * 0.5
			return Vector2(x1, z1) + Vector2(cos(a), sin(a)) * off
		4:
			return Vector2(lerpf(x1, x0, f), z1 + off)
		5:
			var a := PI * 0.5 + f * PI * 0.5
			return Vector2(x0, z1) + Vector2(cos(a), sin(a)) * off
		6:
			return Vector2(x0 - off, lerpf(z1, z0, f))
	var a := PI + f * PI * 0.5
	return Vector2(x0, z0) + Vector2(cos(a), sin(a)) * off

static func _segment_length(seg: int, off: float) -> float:
	if seg % 2 == 1:
		return off * PI * 0.5
	return _rect.size.x if seg % 4 == 0 else _rect.size.y

## A random point [param off] m away, evenly spread along the ring.
static func _random_ring_point(off: float, rng: RandomNumberGenerator) -> Vector2:
	var total := 0.0
	for seg in 8:
		total += _segment_length(seg, off)
	var pick := rng.randf() * total
	for seg in 8:
		var length := _segment_length(seg, off)
		if pick <= length or seg == 7:
			return _ring_point(off, seg + clampf(pick / maxf(length, 0.001), 0.0, 0.999))
		pick -= length
	return _ring_point(off, 0.0)

static func _cell(p: Vector2) -> Vector2i:
	return Vector2i(floori(p.x / OCCUPY), floori(p.y / OCCUPY))

## Whether a footprint of [param radius] m at [param p] is free; marks it
## taken (as [param what]) when [param take].
static func _free(p: Vector2, radius: float, take := "") -> bool:
	for cell in _cells(p, radius):
		if _occupied.has(cell):
			return false
	if take != "":
		_mark(p, radius, take)
	return true

static func _mark(p: Vector2, radius: float, what: String) -> void:
	for cell in _cells(p, radius):
		_occupied[cell] = what

## The cells whose centre lies within [param radius] m of [param p] (and
## the one under it).
static func _cells(p: Vector2, radius: float) -> Array:
	var cells: Array = [_cell(p)]
	var reach := ceili(radius / OCCUPY)
	var c := _cell(p)
	for i in range(-reach, reach + 1):
		for j in range(-reach, reach + 1):
			var cell := c + Vector2i(i, j)
			if (Vector2(cell) + Vector2(0.5, 0.5)).distance_to(p / OCCUPY) * OCCUPY <= radius:
				cells.append(cell)
	return cells


# ---------------------------------------------------------------- terrain ---
## The ground mesh: rings around the hole's ground, from its very edge (the
## same vertices as the hole's mesh, so they meet without a crack) out to
## FAR, each one zipped to the next.
static func _terrain(info: Dictionary) -> MeshInstance3D:
	var cell := float(info.cell)
	var look: Callable = info.look
	var offs: Array = []
	var off := 0.0
	while off < FAR:
		offs.append(off)
		off += clampf(3.0 + off * 0.08, 3.0, 45.0)
	offs.append(FAR)
	var points := PackedVector3Array()
	var colors := PackedColorArray()
	var uvs := PackedVector2Array()
	var uv2s := PackedVector2Array()
	var rings: Array = []
	for r in offs.size():
		var o := float(offs[r])
		var spacing := cell if r == 0 else clampf(4.0 + o * 0.05, 4.0, 34.0)
		var first := points.size()
		var gs := PackedFloat32Array()
		for seg in 8:
			var n := maxi(1, roundi(_segment_length(seg, o) / spacing))
			for j in n:
				var g := seg + float(j) / n
				var p := _ring_point(o, g)
				var y := ground(p)
				points.append(Vector3(p.x, y, p.y))
				gs.append(g)
				var paint := _paint(p, y, o)
				if o < 35.0:
					var q := _clamp(p)
					var edge: Array = look.call(q.x, q.y)
					var t := smoothstep(0.0, 35.0, o)
					paint = [(edge[0] as Color).lerp(paint[0], t), (edge[1] as Vector2).lerp(paint[1], t), lerpf(float(edge[2]), float(paint[2]), t)]
				colors.append(paint[0])
				uvs.append(paint[1])
				uv2s.append(Vector2(float(paint[2]), 0.0))
		rings.append({"first": first, "g": gs})
	var indices := PackedInt32Array()
	for r in rings.size() - 1:
		indices.append_array(_zip(rings[r], rings[r + 1], points))
	var normals := PackedVector3Array()
	normals.resize(points.size())
	for k in range(0, indices.size(), 3):
		var p0 := points[indices[k]]
		var face := (points[indices[k + 2]] - p0).cross(points[indices[k + 1]] - p0)
		for m in 3:
			normals[indices[k + m]] += face
	for k in normals.size():
		normals[k] = normals[k].normalized() if normals[k].length() > 0.0001 else Vector3.UP
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = points
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_COLOR] = colors
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	arrays[Mesh.ARRAY_TEX_UV2] = uv2s
	arrays[Mesh.ARRAY_INDEX] = indices
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	var node := MeshInstance3D.new()
	node.name = "Terreno"
	node.mesh = mesh
	var material := ShaderMaterial.new()
	material.shader = TERRAIN_SHADER
	material.set_shader_parameter("detail", info.noise)
	node.material_override = material
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if _theme in ["orla", "abismo"]:
		var sea := MeshInstance3D.new()
		sea.name = "Mar"
		var plane := PlaneMesh.new()
		plane.size = Vector2(4400, 4400)
		sea.mesh = plane
		sea.position = Vector3(_centre.x, SEA if _theme == "orla" else -10.0, _centre.y)
		var water := ShaderMaterial.new()
		water.shader = WATER_SHADER
		water.set_shader_parameter("detail", info.noise)
		water.set_shader_parameter("deep", Color("#144c6e") if _theme == "abismo" else Color("#1c6a8c"))
		sea.material_override = water
		sea.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		node.add_child(sea)
	elif _theme == "vulcao":
		var magma := MeshInstance3D.new()
		magma.name = "CaldeiraLava"
		var plane := PlaneMesh.new()
		plane.size = Vector2(4400, 4400)
		magma.mesh = plane
		magma.position = Vector3(_centre.x, _lava_floor, _centre.y)
		var lava_mat := ShaderMaterial.new()
		lava_mat.shader = LAVA_SHADER
		lava_mat.set_shader_parameter("detail", info.noise)
		magma.material_override = lava_mat
		magma.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		node.add_child(magma)
	return node

## Triangles between two rings (each closed, its points in order of g).
static func _zip(a: Dictionary, b: Dictionary, points: PackedVector3Array) -> PackedInt32Array:
	var indices := PackedInt32Array()
	var ga: PackedFloat32Array = a.g
	var gb: PackedFloat32Array = b.g
	var na := ga.size()
	var nb := gb.size()
	var fa := int(a.first)
	var fb := int(b.first)
	var i := 0
	var j := 0
	while i < na or j < nb:
		var next_a := ga[i + 1] if i + 1 < na else 8.0
		var next_b := gb[j + 1] if j + 1 < nb else 8.0
		var tri: Array
		if j >= nb or (i < na and next_a <= next_b):
			tri = [fa + i % na, fa + (i + 1) % na, fb + j % nb]
			i += 1
		else:
			tri = [fa + i % na, fb + (j + 1) % nb, fb + j % nb]
			j += 1
		# Front face up (clockwise seen from above).
		var p0 := points[tri[0]]
		if (points[tri[2]] - p0).cross(points[tri[1]] - p0).y < 0.0:
			tri = [tri[0], tri[2], tri[1]]
		indices.append_array(tri)
	return indices

## What the land at [param p] looks like: [tint (alpha: forest ground),
## Vector2(fine cut, sand), mud] for the terrain shader.
static func _paint(p: Vector2, y: float, off: float) -> Array:
	var zone := _zone.get_noise_2d(p.x * 2.0, p.y * 2.0)
	var built := _occupied.has(_cell(p))
	if _theme == "orla":
		var u := _coast_u(p)
		if y < SEA - 0.3:
			return [Color("#b9a77c"), Vector2(0.0, 1.0), 0.0]
		if (u > -38.0 and y < 4.0):
			# The beach.
			return [Color("#e8d6a6") if y > SEA + 0.4 else Color("#cdb98a"), Vector2(0.0, 1.0), 0.0]
		if built:
			return [Color("#b7ae9c"), Vector2(0.0, 0.6), 0.0]
		# Behind the beach: sandy restinga (pale sand with scrub patches)
		# fading into the plain's grass inland and up the hills.
		var dune := (1.0 - smoothstep(RESTINGA * 0.5, RESTINGA, -u)) * (1.0 - smoothstep(6.0, 18.0, y))
		var grass := Color("#86995f").lerp(Color("#5f7f4c"), smoothstep(-0.2, 0.5, zone))
		grass = grass.lerp(Color("#55704a"), smoothstep(60.0, 200.0, y))
		var sand := Color("#dccb9c").lerp(Color("#a9a868"), smoothstep(0.0, 0.45, zone))
		return [Color(grass.lerp(sand, dune), 1.0), Vector2(0.0, dune * 0.85), 0.0]
	if _theme == "vulcao":
		var rock := Color("#2a2220").lerp(Color("#473530"), smoothstep(-0.2, 0.5, zone))
		var ember := Color("#6b2a14")
		var glow_edge := 1.0 - smoothstep(_lava_floor, _lava_floor + 18.0, y)
		return [Color(rock.lerp(ember, glow_edge * 0.65), 1.0), Vector2.ZERO, 0.0]
	if _theme == "abismo":
		var cliff := Color("#4f524c").lerp(Color("#364538"), smoothstep(-0.2, 0.45, zone))
		var top_grass := Color("#4d8242")
		var lush := smoothstep(_y0 - 6.0, _y0 + 1.0, y)
		return [Color(cliff.lerp(top_grass, lush), 1.0), Vector2.ZERO, 0.0]
	if built:
		return [Color("#a49a86") if _theme != "centro" else Color("#aaa69d"), Vector2(0.0, 0.5 if _theme != "centro" else 0.2), 0.0]
	var green := Color("#5f8a48").lerp(Color("#3f6b38"), smoothstep(-0.25, 0.45, zone))
	# High and steep: bare rock showing.
	var high := smoothstep(_valley + 140.0, _valley + 260.0, y)
	green = green.lerp(Color("#77766a"), high * 0.55)
	return [Color(green, 1.0 - high * 0.5), Vector2.ZERO, 0.0]


# ---------------------------------------------------------- the morro city ---
static func _city(scenery: Node3D, rng: RandomNumberGenerator, placed: Dictionary, anim: Array) -> void:
	var asphalt: Array = []
	# Downtown: two clusters of towers in the valley.
	for k in 2:
		var hub := _random_ring_point(rng.randf_range(250.0, 380.0), rng)
		var turn := rng.randf_range(0.0, TAU)
		for i in range(-4, 5):
			for j in range(-4, 5):
				var p := hub + Vector2(i * 34.0, j * 34.0).rotated(turn) + Vector2(rng.randf_range(-4, 4), rng.randf_range(-4, 4))
				if p.distance_to(hub) > 150.0 or _off(p) < 150.0 or rng.randf() < 0.18:
					continue
				if not _free(p, 13.0, "torre"):
					continue
				var y := _foot(p, 8.0)
				if y > _valley + URBAN_TOP or _slope(p) > 0.35:
					continue
				var tall := 1.0 - p.distance_to(hub) / 220.0
				_put(placed, "torre%d" % rng.randi_range(0, 7), Transform3D(Basis(Vector3.UP, turn + PI * 0.5 * rng.randi_range(0, 3)).scaled(Vector3(1, rng.randf_range(0.75, 1.0) + tall * 0.35, 1)), Vector3(p.x, y, p.y)), _pick(TOWER_TINTS, rng))
	# Winding streets out from the hill, houses along them.
	var streets: Array = []
	for k in 8:
		var start := _random_ring_point(rng.randf_range(95.0, 130.0), rng)
		streets.append(_wander(start, rng, rng.randf_range(650.0, 1000.0)))
	for k in 10:
		var main: Array = streets[rng.randi_range(0, streets.size() - 1)]
		if main.size() < 10:
			continue
		var at: int = rng.randi_range(4, main.size() - 5)
		var way: Vector2 = (main[at + 1] - main[at]).normalized().orthogonal() * (1.0 if rng.randf() < 0.5 else -1.0)
		streets.append(_wander(main[at], rng, rng.randf_range(180.0, 380.0), way))
	for street in streets:
		for p in street:
			_mark(p, 5.0, "rua")
		asphalt.append(street)
	var houses := 0
	for street in streets:
		var walked := 0.0
		for i in range(1, street.size()):
			var a: Vector2 = street[i - 1]
			var b: Vector2 = street[i]
			var dir := (b - a).normalized()
			walked += a.distance_to(b)
			for side in [-1.0, 1.0]:
				for row in 3:
					if row > 0 and rng.randf() > (0.75 if row == 1 else 0.45):
						continue
					var p: Vector2 = a + dir * rng.randf_range(-2.0, 2.0) + dir.orthogonal() * side * (10.5 + row * 11.5)
					if _off(p) < 80.0 or not _free(p, 4.5, "casa"):
						continue
					var y := _foot(p, 4.5)
					if y > _valley + URBAN_TOP or _slope(p) > 0.5:
						continue
					var face := atan2(-dir.orthogonal().x * side, -dir.orthogonal().y * side)
					var favela := _slope(p) > 0.28 or row > 0
					if houses % 97 == 41 and row == 0:
						_put(placed, "igreja", Transform3D(Basis(Vector3.UP, face), Vector3(p.x, y, p.y)), Color("#f4efe4"))
						_mark(p, 14.0, "casa")
					else:
						var kind := "favela%d" % rng.randi_range(0, 5) if favela else "casa%d" % rng.randi_range(0, 7)
						_put(placed, kind, Transform3D(Basis(Vector3.UP, face + rng.randf_range(-0.08, 0.08)), Vector3(p.x, y, p.y)),
							_pick(FAVELA_TINTS if favela else HOUSE_TINTS, rng))
					houses += 1
	_ribbons(scenery, asphalt, 7.0, Color("#4b4c52"), Color("#bdb6a6"), "Ruas")
	# A dirt football pitch, a big water tank on a hilltop, antenna masts on
	# the mountains.
	for k in 40:
		var p := _random_ring_point(rng.randf_range(180.0, 420.0), rng)
		if _slope(p) < 0.12 and _free(p, 26.0, "campo"):
			_put(placed, "campinho", Transform3D(Basis(Vector3.UP, rng.randf_range(0, TAU)), Vector3(p.x, _foot(p, 20.0) + 0.1, p.y)), Color("#ffffff"))
			break
	var best := Vector3(0, -INF, 0)
	for k in 60:
		var p := _random_ring_point(rng.randf_range(260.0, 520.0), rng)
		var y := ground(p)
		if y > best.y and y < _valley + URBAN_TOP + 15.0 and _free(p, 8.0):
			best = Vector3(p.x, y, p.y)
	if best.y > -INF:
		_put(placed, "caixa_dagua", Transform3D(Basis(), best), Color("#e9eef2"))
		_mark(Vector2(best.x, best.z), 8.0, "torre")
	for m in 3:
		var top := Vector3(0, -INF, 0)
		for k in 50:
			var p := _random_ring_point(rng.randf_range(700.0, 1250.0), rng)
			var y := ground(p)
			if y > top.y:
				top = Vector3(p.x, y, p.y)
		_put(placed, "antena", Transform3D(Basis().scaled(Vector3.ONE * rng.randf_range(1.0, 1.4)), top - Vector3.UP * 1.0), Color("#ffffff"))
	# Kites over the houses.
	var kites: Array = []
	var spots: Array = placed.keys().filter(func(n: String) -> bool: return n.begins_with("casa") or n.begins_with("favela"))
	for k in 18:
		if spots.is_empty():
			break
		var list: Array = placed[spots[rng.randi_range(0, spots.size() - 1)]]
		var t: Transform3D = list[rng.randi_range(0, list.size() - 1)][0]
		kites.append({"at": t.origin + Vector3(rng.randf_range(-15, 15), rng.randf_range(28.0, 60.0), rng.randf_range(-15, 15)),
			"yaw": rng.randf_range(0, TAU), "phase": rng.randf_range(0, TAU), "size": rng.randf_range(2.2, 3.2), "tint": _pick(CANVAS_TINTS, rng)})
	_animated(scenery, "pipa", kites, anim)

# ------------------------------------------------------- the centro city ---
## Downtown around a city hole: a square grid of streets lined up with it (its
## own street running on as the avenue), each block ringed with buildings
## facing the streets (detailed towers near the hole, plain office blocks
## further out) or, now and then, a park; antenna masts on the mountains.
static func _downtown(scenery: Node3D, rng: RandomNumberGenerator, placed: Dictionary, info: Dictionary) -> void:
	var road: Array = info.get("road", [])
	var main_z := float((road[0] as Vector2).y) if not road.is_empty() else _centre.y
	var reach := CITY_REACH + maxf(_rect.size.x, _rect.size.y) * 0.5
	var streets: Array = []
	var avenue: Array = []
	var lines_x: Array = []
	var lines_z: Array = []
	var k := int(floorf((_centre.x - reach) / BLOCK.x))
	while k * BLOCK.x < _centre.x + reach:
		lines_x.append(k * BLOCK.x)
		k += 1
	k = int(floorf((_centre.y - reach - main_z) / BLOCK.y))
	while main_z + k * BLOCK.y < _centre.y + reach:
		lines_z.append(main_z + k * BLOCK.y)
		k += 1
	# The streets: runs of points every 10 m, cut where the hole is and
	# where the city ends.
	for vertical in [true, false]:
		for line in (lines_x if vertical else lines_z):
			var run: Array = []
			var t := -reach
			var main: bool = not vertical and absf(float(line) - main_z) < 1.0
			while t <= reach:
				var p := Vector2(float(line), _centre.y + t) if vertical else Vector2(_centre.x + t, float(line))
				var off := _off(p)
				if off < 2.0 or off > CITY_REACH + (250.0 if main else 0.0):
					if run.size() > 1:
						(avenue if main else streets).append(run)
					run = []
				else:
					run.append(p)
					_mark(p, 10.0 if main else 7.0, "rua")
				t += 10.0
			if run.size() > 1:
				(avenue if main else streets).append(run)
	_ribbons(scenery, streets, 9.0, Color("#4b4c52"), Color("#c9c2b2"), "Ruas")
	_ribbons(scenery, avenue, 16.0, Color("#47484e"), Color("#cfc8b8"), "Avenida")
	# The blocks.
	var towers := 0
	for i in lines_x.size() - 1:
		for j in lines_z.size() - 1:
			var c := Vector2(float(lines_x[i]) + BLOCK.x * 0.5, float(lines_z[j]) + BLOCK.y * 0.5)
			var off := _off(c)
			if off > CITY_REACH:
				continue
			if _zone.get_noise_2d(c.x * 1.7, c.y * 1.7) > 0.3 and off > 60.0:
				_park(c, rng, placed)
				continue
			for edge in [Vector2(1, 0), Vector2(-1, 0), Vector2(0, 1), Vector2(0, -1)]:
				var reach_edge := (BLOCK.x if edge.x != 0.0 else BLOCK.y) * 0.5
				var tangent := Vector2(-edge.y, edge.x)
				for t in [-26.0, 0.0, 26.0]:
					var near := _off(c) < CITY_DETAIL and towers < 700
					var depth := 16.0
					var p: Vector2 = c + edge * (reach_edge - 7.5 - depth * 0.5) + tangent * (t + rng.randf_range(-2.0, 2.0))
					if _off(p) < 14.0 or not _free(p, 8.5, "predio"):
						continue
					var yaw := atan2(edge.x, edge.y)
					var by_avenue := 1.0 + 0.5 * (1.0 - smoothstep(40.0, 200.0, absf(p.y - main_z)))
					var close := 1.0 - smoothstep(0.0, CITY_REACH, _off(p))
					if near:
						var kind := "torre%d" % rng.randi_range(0, 7) if rng.randf() < 0.75 else "predio%d" % rng.randi_range(0, 3)
						_put(placed, kind, Transform3D(Basis(Vector3.UP, yaw) * Basis.from_scale(Vector3(1, rng.randf_range(0.8, 1.2) * by_avenue, 1)), Vector3(p.x, _foot(p, 8.0), p.y)), _pick(TOWER_TINTS, rng))
						towers += 1
					else:
						var tall := clampi(int(close * 5.0 * by_avenue + rng.randf_range(-1.5, 1.5)), 0, 5)
						_put(placed, "bloco%d" % tall, Transform3D(Basis(Vector3.UP, yaw) * Basis.from_scale(Vector3(1, rng.randf_range(0.85, 1.15), 1)), Vector3(p.x, _foot(p, 8.0), p.y)), _pick(TOWER_TINTS, rng))
	# Antenna masts on the mountains.
	for m in 3:
		var top := Vector3(0, -INF, 0)
		for n in 50:
			var p := _random_ring_point(rng.randf_range(CITY_REACH + 400.0, 1500.0), rng)
			var y := ground(p)
			if y > top.y:
				top = Vector3(p.x, y, p.y)
		_put(placed, "antena", Transform3D(Basis().scaled(Vector3.ONE * rng.randf_range(1.0, 1.4)), top - Vector3.UP * 1.0), Color("#ffffff"))

## A park on the block at [param c]: lush trees and flowering Ipês around a lawn.
static func _park(c: Vector2, rng: RandomNumberGenerator, placed: Dictionary) -> void:
	for n in rng.randi_range(12, 20):
		var p := c + Vector2(rng.randf_range(-34.0, 34.0), rng.randf_range(-36.0, 36.0))
		if _off(p) < 8.0 or not _free(p, 3.0):
			continue
		var tint := _pick(BLOSSOM_TINTS, rng) if rng.randf() < 0.35 else _pick(LEAF_TINTS, rng)
		_put(placed, "arvore%d" % rng.randi_range(0, 1), Transform3D(Basis(Vector3.UP, rng.randf_range(0, TAU)).scaled(Vector3.ONE * rng.randf_range(0.95, 1.45)), Vector3(p.x, ground(p) - 0.2, p.y)), tint)

## A street: from [param start] it wanders on, mostly away from the hole,
## turning gently (points every 10 m).
static func _wander(start: Vector2, rng: RandomNumberGenerator, length: float, first := Vector2.ZERO) -> Array:
	var points: Array = [start]
	var heading := (start - _centre).normalized() if first == Vector2.ZERO else first
	var walked := 0.0
	var p := start
	var bend := rng.randf_range(-0.05, 0.05)
	while walked < length:
		heading = heading.rotated(bend + rng.randf_range(-0.12, 0.12))
		if rng.randf() < 0.06:
			bend = rng.randf_range(-0.06, 0.06)
		var next := p + heading * 10.0
		# Never back onto the course, nor too far out.
		if _off(next) < 90.0:
			heading = heading.lerp((next - _centre).normalized(), 0.5).normalized()
			next = p + heading * 10.0
		if _off(next) > URBAN_REACH or ground(next) > _valley + URBAN_TOP or _slope(next) > 0.45:
			break
		points.append(next)
		p = next
		walked += 10.0
	return points

## The height to stand a building on: the mean of its corners (its
## foundation reaches down to the lowest).
static func _foot(p: Vector2, half: float) -> float:
	var total := 0.0
	for c in [Vector2(-half, -half), Vector2(half, -half), Vector2(-half, half), Vector2(half, half)]:
		total += ground(p + c)
	return total * 0.25


# --------------------------------------------------------- the orla coast ---
static func _coast(scenery: Node3D, rng: RandomNumberGenerator, placed: Dictionary, anim: Array) -> void:
	var reach := 1100.0
	var lanes := {"calcadao": [], "avenida": []}
	for lane in [["calcadao", -44.0], ["avenida", -58.0]]:
		var run: Array = []
		var l := -reach
		while l <= reach:
			var p := _coast_point(l, float(lane[1]))
			if _off(p) < 60.0:
				if run.size() > 1:
					lanes[lane[0]].append(run)
				run = []
			else:
				run.append(p)
				_mark(p, 8.0, "rua")
			l += 6.0
		if run.size() > 1:
			lanes[lane[0]].append(run)
	_ribbons(scenery, lanes.avenida, 13.0, Color("#4b4c52"), Color("#d8d2c4"), "Avenida")
	_boardwalk(scenery, lanes.calcadao)
	# Seafront towers, then the town behind on a street grid.
	var l := -reach
	while l <= reach:
		for row in [[-82.0, 1.0], [-122.0, 0.85]]:
			var p := _coast_point(l + rng.randf_range(-4, 4), float(row[0]))
			if _off(p) > 80.0 and _free(p, 13.0, "torre"):
				var face := atan2(_sea_dir.x, _sea_dir.y)
				_put(placed, "torre%d" % rng.randi_range(0, 7), Transform3D(Basis(Vector3.UP, face).scaled(Vector3(1, rng.randf_range(0.8, 1.25) * float(row[1]), 1)), Vector3(p.x, _foot(p, 8.0), p.y)), _pick(TOWER_TINTS, rng))
		l += rng.randf_range(34.0, 44.0)
	var streets: Array = []
	for u in [-150.0, -215.0, -280.0, -345.0, -410.0]:
		var run: Array = []
		var s := -reach
		while s <= reach:
			var p := _coast_point(s, u)
			if _off(p) < 70.0 or ground(p) > 30.0:
				if run.size() > 1:
					streets.append(run)
				run = []
			else:
				run.append(p)
				_mark(p, 5.0, "rua")
			s += 10.0
		if run.size() > 1:
			streets.append(run)
	var s := -reach
	while s <= reach:
		var run: Array = []
		for u in range(-150, -420, -10):
			var p := _coast_point(s, float(u))
			if _off(p) < 70.0 or ground(p) > 30.0:
				if run.size() > 1:
					streets.append(run)
				run = []
			else:
				run.append(p)
				_mark(p, 5.0, "rua")
		if run.size() > 1:
			streets.append(run)
		s += 90.0
	_ribbons(scenery, streets, 7.0, Color("#4b4c52"), Color("#c9c2b2"), "Ruas")
	var count := 0
	for street in streets:
		for i in range(1, street.size(), 1):
			var a: Vector2 = street[i - 1]
			var b: Vector2 = street[i]
			var dir := (b - a).normalized()
			for side in [-1.0, 1.0]:
				if rng.randf() < 0.25 or count > 1100:
					continue
				var p: Vector2 = a + dir.orthogonal() * side * 10.5
				if _off(p) < 75.0 or not _free(p, 4.5, "casa"):
					continue
				var face := atan2(-dir.orthogonal().x * side, -dir.orthogonal().y * side)
				var kind := "casa%d" % rng.randi_range(0, 7)
				var tint := _pick(HOUSE_TINTS, rng)
				if rng.randf() < 0.12:
					kind = "predio%d" % rng.randi_range(0, 3)
					tint = _pick(TOWER_TINTS, rng)
				_put(placed, kind, Transform3D(Basis(Vector3.UP, face), Vector3(p.x, _foot(p, 4.5), p.y)), tint)
				count += 1
	# The beach: kiosks and palms by the boardwalk, umbrellas on the sand,
	# lifeguard posts.
	l = -reach
	while l <= reach:
		var p := _coast_point(l, -30.0)
		if _off(p) > 60.0:
			if fmod(l + reach, 72.0) < 18.0:
				_put(placed, "quiosque", Transform3D(Basis(Vector3.UP, atan2(_sea_dir.x, _sea_dir.y)), Vector3(p.x, ground(p), p.y)), _pick(CANVAS_TINTS, rng))
			var q := _coast_point(l, -51.0)
			_put(placed, "coqueiro", Transform3D(Basis(Vector3.UP, rng.randf_range(0, TAU)).scaled(Vector3.ONE * rng.randf_range(1.0, 1.3)), Vector3(q.x, ground(q), q.y)), _pick(LEAF_TINTS, rng))
			if fmod(l + reach, 252.0) < 18.0:
				var r := _coast_point(l, 8.0)
				_put(placed, "salva_vidas", Transform3D(Basis(Vector3.UP, atan2(_sea_dir.x, _sea_dir.y)), Vector3(r.x, ground(r), r.y)), Color("#ffffff"))
		l += 18.0
	for k in 320:
		var p := _coast_point(rng.randf_range(-reach, reach), rng.randf_range(-26.0, 22.0))
		if _off(p) < 50.0:
			continue
		_put(placed, "guarda_sol", Transform3D(Basis(Vector3.UP, rng.randf_range(0, TAU)).rotated(Vector3.RIGHT, rng.randf_range(-0.1, 0.1)), Vector3(p.x, ground(p), p.y)), _pick(CANVAS_TINTS, rng))
	# A lighthouse at the far end of the bay, and boats out at sea.
	var point := _coast_point(reach * (1.0 if rng.randf() < 0.5 else -1.0) * 0.75, -12.0)
	_put(placed, "farol", Transform3D(Basis(), Vector3(point.x, ground(point), point.y)), Color("#ffffff"))
	var boats: Array = []
	for k in 16:
		var p := _coast_point(rng.randf_range(-reach, reach), rng.randf_range(110.0, 900.0))
		if ground(p) > SEA - 1.0:
			continue
		var way := _side * (1.0 if rng.randf() < 0.5 else -1.0)
		boats.append({"at": Vector3(p.x, SEA, p.y), "yaw": atan2(way.x, way.y) + PI, "phase": rng.randf_range(0, TAU),
			"size": rng.randf_range(1.0, 1.6), "way": Vector3(way.x, 0, way.y), "tint": _pick(["#ffffff", "#f2765f", "#58b6c9", "#f4d35e"], rng),
			"kind": "veleiro" if rng.randf() < 0.6 else "lancha"})
	var sails: Array = boats.filter(func(b: Dictionary) -> bool: return b.kind == "veleiro")
	var motors: Array = boats.filter(func(b: Dictionary) -> bool: return b.kind == "lancha")
	_animated(scenery, "barco", sails, anim, "veleiro")
	_animated(scenery, "barco", motors, anim, "lancha")

## The boardwalk: light paving with a dark wave running along it.
static func _boardwalk(scenery: Node3D, runs: Array) -> void:
	var kit := Kit.new()
	for run in runs:
		for i in range(1, run.size()):
			var a: Vector2 = run[i - 1]
			var b: Vector2 = run[i]
			var across := (b - a).normalized().orthogonal()
			var ya := ground(a) + 0.35
			var yb := ground(b) + 0.35
			kit.strip(a, b, ya, yb, across, -4.5, 4.5, Color("#efe9dc"))
			# The wave: a dark band swinging from side to side.
			var wa := sin(i * 0.9) * 2.4
			var wb := sin((i + 1) * 0.9) * 2.4
			kit.strip_wave(a, b, ya + 0.02, yb + 0.02, across, wa, wb, 0.7, Color("#2d2f33"))
			for side in [-1.0, 1.0]:
				kit.skirt(a, b, ya, yb, across * side * 4.5, 1.2, Color("#cfc6b4"))
	scenery.add_child(kit.node("Calcadao"))

## Paved bands along [param lines] (each an Array of points): asphalt
## [param wide] m wide with a pale kerb, following the ground.
static func _ribbons(scenery: Node3D, lines: Array, wide: float, tarmac: Color, kerb: Color, name: String) -> void:
	var kit := Kit.new()
	for line in lines:
		for i in range(1, line.size()):
			var a: Vector2 = line[i - 1]
			var b: Vector2 = line[i]
			var across := (b - a).normalized().orthogonal()
			var ya := ground(a) + 0.4
			var yb := ground(b) + 0.4
			kit.strip(a, b, ya, yb, across, -wide * 0.5, wide * 0.5, tarmac)
			kit.strip(a, b, ya + 0.06, yb + 0.06, across, wide * 0.5, wide * 0.5 + 1.3, kerb)
			kit.strip(a, b, ya + 0.06, yb + 0.06, across, -wide * 0.5 - 1.3, -wide * 0.5, kerb)
			if i % 3 == 0 and wide > 6.0:
				kit.strip(a, a.lerp(b, 0.5), ya + 0.03, (ya + yb) * 0.5 + 0.03, across, -0.12, 0.12, Color("#e8e2cf"))
			for side in [-1.0, 1.0]:
				kit.skirt(a, b, ya + 0.06, yb + 0.06, across * side * (wide * 0.5 + 1.3), 1.6, Color("#8c8578"))
	scenery.add_child(kit.node(name))


# ------------------------------------------------------------ trees, sky ---
## Woods all around: thick where the zone noise says forest, thin elsewhere,
## never on streets or buildings; bigger far off (so they still read). Also
## the wild ground inside the hole's own area, past its rough.
static func _forest(rng: RandomNumberGenerator, placed: Dictionary, info: Dictionary) -> void:
	var orla := _theme == "orla"
	var count := 0
	# More trees on the morro (its mountains wooded); the orla as before.
	var tries := 10000 if orla else 15000
	var most := 2200 if orla else 3200
	var spread := 1.7 if orla else 1.4
	for k in tries:
		if count >= most:
			break
		var off := 6.0 + (FAR - 400.0) * pow(rng.randf(), spread)
		var p := _random_ring_point(off, rng)
		# Reject cheap spatial conflicts first before evaluating multi-octave ground noise.
		if _occupied.has(_cell(p)) or _in_lake(p, 2.2):
			continue
		if orla and _coast_u(p) > -60.0:
			continue
		var zone := _zone.get_noise_2d(p.x * 2.0, p.y * 2.0)
		var keep := 0.95 if zone > 0.1 else (0.25 if zone > -0.05 else 0.025)
		var y0 := ground(p)
		var rise := y0 - _valley
		if not orla and rise > MOUNTAIN:
			keep = maxf(keep, 0.8 - smoothstep(170.0, 260.0, rise) * 0.6)
		if off < 140.0:
			keep *= 0.55
		# Downtown: only the parks (planted with the blocks) and a few more.
		if _theme == "centro" and off < CITY_REACH:
			keep *= 0.06
		if rng.randf() > keep:
			continue
		var y := _settled(p, off, y0)
		if orla and y < 2.5:
			continue
		var size := rng.randf_range(0.9, 1.4) * (1.0 + off / 700.0)
		var tree_tint := _pick(BLOSSOM_TINTS, rng) if (not orla and rng.randf() < 0.08) else _pick(LEAF_TINTS, rng)
		_put(placed, _tree_kind(rng, orla, y), Transform3D(Basis(Vector3.UP, rng.randf_range(0, TAU)).scaled(Vector3.ONE * size), Vector3(p.x, y - 0.2, p.y)), tree_tint)
		count += 1
	# Inside the hole's ground, past the rough (not solid: out of play).
	var wild: Callable = info.wild
	wild_spots.clear()
	for k in int(_rect.get_area() / 160.0):
		var p := Vector2(rng.randf_range(_rect.position.x, _rect.end.x), rng.randf_range(_rect.position.y, _rect.end.y))
		if not wild.call(p.x, p.y):
			continue
		var y := float(_height.call(p.x, p.y))
		var size := rng.randf_range(0.8, 1.25)
		_put(placed, _tree_kind(rng, orla, y), Transform3D(Basis(Vector3.UP, rng.randf_range(0, TAU)).scaled(Vector3.ONE * size), Vector3(p.x, y - 0.1, p.y)), _pick(LEAF_TINTS, rng))
		wild_spots.append([p, size])

## The height a far thing stands at: where the coarse far ground mesh is
## (it cuts under sharp peaks), so it never floats above it.
static func _settled(p: Vector2, off: float, y_cached := NAN) -> float:
	var y := y_cached if is_finite(y_cached) else ground(p)
	if off < 200.0:
		return y
	var d := 2.0 + off * 0.045
	var around := (ground(p + Vector2(d, 0)) + ground(p - Vector2(d, 0)) + ground(p + Vector2(0, d)) + ground(p - Vector2(0, d))) * 0.25
	return minf(y, around)

static func _tree_kind(rng: RandomNumberGenerator, orla: bool, y: float) -> String:
	if orla:
		# Coconut palms on the low coast, leafy trees up the hills.
		return "coqueiro" if rng.randf() < (0.85 if y < 20.0 else 0.25) else "arvore%d" % rng.randi_range(0, 1)
	if y > _valley + 90.0 and rng.randf() < 0.45:
		return "pinheiro"
	return "arvore%d" % rng.randi_range(0, 1)

## Clouds high around the course; the node turns slowly (animate()).
static func _clouds(scenery: Node3D, rng: RandomNumberGenerator) -> void:
	var holder := Node3D.new()
	holder.name = "Nuvens"
	holder.position = Vector3(_centre.x, 0, _centre.y)
	scenery.add_child(holder)
	var list: Array = []
	for k in 26:
		var a := rng.randf_range(0, TAU)
		var d := rng.randf_range(250.0, 1500.0)
		list.append([Transform3D(Basis(Vector3.UP, rng.randf_range(0, TAU)).scaled(Vector3(1, rng.randf_range(0.7, 1.0), 1) * rng.randf_range(1.4, 2.6)),
			Vector3(cos(a) * d, rng.randf_range(170.0, 290.0), sin(a) * d)), Color("#ffffff")])
	for kind in 3:
		var mine: Array = []
		for k in list.size():
			if k % 3 == kind:
				mine.append(list[k])
		var node := _instances("nuvem%d" % kind, mine)
		var material := node.material_override as ShaderMaterial
		material.set_shader_parameter("self_light", 0.45)
		holder.add_child(node)

## Flocks circling (birds; gulls by the sea).
static func _birds(scenery: Node3D, rng: RandomNumberGenerator, anim: Array) -> void:
	var gull := _theme == "orla"
	var flock: Array = []
	for f in 4:
		var centre := _random_ring_point(rng.randf_range(60.0, 400.0), rng)
		var y := ground(centre) if not gull else 0.0
		var c := Vector3(centre.x, maxf(y, 0.0) + rng.randf_range(35.0, 70.0), centre.y)
		var speed := rng.randf_range(0.12, 0.2) * (1.0 if rng.randf() < 0.5 else -1.0)
		for k in rng.randi_range(5, 8):
			flock.append({"centre": c + Vector3(rng.randf_range(-6, 6), rng.randf_range(-4, 4), rng.randf_range(-6, 6)), "radius": rng.randf_range(30.0, 60.0),
				"speed": speed * rng.randf_range(0.9, 1.1), "phase": rng.randf_range(0, 0.6) + f * 2.0, "size": rng.randf_range(1.0, 1.4),
				"tint": "#ffffff" if gull else "#2a2b31"})
	_animated(scenery, "ave", flock, anim, "gaivota" if gull else "ave")


# --------------------------------------------------------------- instances ---
static func _pick(list: Array, rng: RandomNumberGenerator) -> Color:
	return Color(String(list[rng.randi_range(0, list.size() - 1)]))

static func _put(placed: Dictionary, kind: String, at: Transform3D, tint: Color) -> void:
	if not placed.has(kind):
		placed[kind] = []
	placed[kind].append([at, tint])

## One MultiMesh of prototype [param kind] for [param list] of [transform,
## tint].
static func _instances(kind: String, list: Array) -> MultiMeshInstance3D:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = true
	# White instance colours: on Compatibility (OpenGL) a MultiMesh without
	# them multiplies the vertex colour by zero (black walls and trees).
	mm.use_colors = true
	mm.mesh = _proto(kind)
	mm.instance_count = list.size()
	for k in list.size():
		mm.set_instance_transform(k, list[k][0])
		mm.set_instance_custom_data(k, list[k][1])
		mm.set_instance_color(k, Color.WHITE)
	var node := MultiMeshInstance3D.new()
	node.name = kind
	node.multimesh = mm
	var material := ShaderMaterial.new()
	material.shader = SCENERY_SHADER
	node.material_override = material
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return node

## Things that move (animate() places them every frame): kites, birds, boats.
static func _animated(scenery: Node3D, kind: String, data: Array, anim: Array, proto := "") -> void:
	if data.is_empty():
		return
	var list: Array = []
	for d in data:
		list.append([Transform3D(Basis(), d.get("at", d.get("centre", Vector3.ZERO))), Color(String(d.tint)) if d.tint is String else d.tint])
	var node := _instances(proto if proto != "" else kind, list)
	scenery.add_child(node)
	anim.append({"mm": node.multimesh, "kind": kind, "data": data})
	animate_one(anim[anim.size() - 1])

static func animate_one(item: Dictionary) -> void:
	var holder := Node3D.new()
	holder.set_meta("cenario_anim", [item])
	animate(holder, 0.0)
	holder.free()


# -------------------------------------------------------------- prototypes ---
static func _proto(kind: String) -> ArrayMesh:
	if _protos.has(kind):
		return _protos[kind]
	var kit := Kit.new()
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(kind)
	var number := int(kind.right(1)) if kind.right(1).is_valid_int() else 0
	if kind.begins_with("casa"):
		_house(kit, rng, number % 2 == 0, 2 if number % 3 == 2 else 1, false)
	elif kind.begins_with("favela"):
		_house(kit, rng, false, 1 + number % 3, true)
	elif kind.begins_with("torre"):
		_tower(kit, rng, 6 + number + rng.randi_range(0, 4), number % 3)
	elif kind.begins_with("predio"):
		_tower(kit, rng, 3 + number, number % 3)
	elif kind.begins_with("bloco"):
		_office(kit, [4, 6, 8, 11, 14, 18][number % 6], number % 2)
	elif kind.begins_with("arvore"):
		_round_tree(kit, rng)
	elif kind.begins_with("nuvem"):
		_cloud(kit, rng)
	else:
		match kind:
			"pinheiro": _pine(kit)
			"coqueiro": _palm(kit, rng)
			"igreja": _church(kit)
			"caixa_dagua": _water_tower(kit)
			"antena": _mast(kit)
			"campinho": _pitch(kit)
			"quiosque": _kiosk(kit)
			"guarda_sol": _umbrella(kit)
			"salva_vidas": _lifeguard(kit)
			"farol": _lighthouse(kit)
			"veleiro": _sailboat(kit)
			"lancha": _motorboat(kit)
			"pipa": _kite(kit)
			"ave": _bird(kit, Color("#2a2b31"))
			"gaivota": _bird(kit, Color("#f4f4f0"))
	_protos[kind] = kit.mesh()
	return _protos[kind]

const WALL := Color(1, 1, 1, 0)
const FRAME := Color("#f3efe6")
const GLASS := Color("#2e4058")
const CONCRETE := Color("#a7a196")
const DARK := Color("#3a3c42")
const ROOFS := ["#a94f37", "#b8603f", "#8f4a35", "#c77749", "#6d6a66"]
const DOORS := ["#5b3b2a", "#2f4f6f", "#7a2f2f", "#3f5f3a", "#e0d8c8"]

## A house: walls (tinted), windows with frames on every side, a door, a
## gable roof of tiles or a flat slab with a parapet and the blue water tank;
## sometimes a balcony, an awning, an air conditioner. Favela: raw brick or
## concrete, more floors, a half-built room on top, no gable.
static func _house(kit: Kit, rng: RandomNumberGenerator, tiled: bool, floors: int, favela: bool) -> void:
	var w := rng.randf_range(6.0, 8.5) if not favela else rng.randf_range(5.0, 7.0)
	var d := rng.randf_range(6.5, 9.0) if not favela else rng.randf_range(5.5, 7.5)
	var fh := 2.9
	var h := floors * fh
	kit.box(Vector3(0, -2.6, 0), Vector3(w, 5.8, d), CONCRETE.darkened(0.15))
	kit.box(Vector3(0, h * 0.5 + 0.15, 0), Vector3(w, h - 0.3, d), WALL)
	for f in range(1, floors):
		kit.box(Vector3(0, f * fh, 0), Vector3(w + 0.12, 0.18, d + 0.12), FRAME if not favela else CONCRETE)
	var door := Color(String(DOORS[rng.randi_range(0, DOORS.size() - 1)]))
	for f in floors:
		var y := f * fh
		# Front (+z): the door downstairs, windows across.
		var across := maxi(1, int((w - 1.2) / 2.3))
		for k in across:
			var x := -w * 0.5 + (k + 0.5) * w / across
			if f == 0 and k == int(across * 0.5):
				kit.panel(Vector3(x, y + 1.05, d * 0.5), Vector3.BACK, 1.25, 2.35, FRAME, 0.0, 0.03)
				kit.panel(Vector3(x, y + 1.05, d * 0.5), Vector3.BACK, 1.0, 2.1, door, 0.0, 0.05)
				if rng.randf() < 0.4:
					kit.box(Vector3(x, y + 2.45, d * 0.5 + 0.5), Vector3(1.8, 0.08, 1.0), Color(String(CANVAS_TINTS[rng.randi_range(0, CANVAS_TINTS.size() - 1)])))
				continue
			_window(kit, Vector3(x, y + 1.55, d * 0.5), Vector3.BACK, favela)
		for k in maxi(1, across - 1):
			_window(kit, Vector3(-w * 0.5 + (k + 0.5) * w / maxi(1, across - 1), y + 1.55, -d * 0.5), Vector3.FORWARD, favela)
		var sides := maxi(1, int((d - 1.5) / 2.8))
		for k in sides:
			var z := -d * 0.5 + (k + 0.5) * d / sides
			_window(kit, Vector3(w * 0.5, y + 1.55, z), Vector3.RIGHT, favela)
			_window(kit, Vector3(-w * 0.5, y + 1.55, z), Vector3.LEFT, favela)
	if floors > 1 and rng.randf() < 0.55:
		kit.box(Vector3(0, fh, d * 0.5 + 0.55), Vector3(w * 0.6, 0.16, 1.1), CONCRETE)
		kit.box(Vector3(0, fh + 0.5, d * 0.5 + 1.08), Vector3(w * 0.6, 0.9, 0.06), FRAME if rng.randf() < 0.5 else DARK)
	if rng.randf() < 0.5:
		kit.box(Vector3(w * 0.5 + 0.18, fh * (floors - 1) + 2.2, 0.8), Vector3(0.35, 0.5, 0.8), FRAME)
	if tiled:
		var roof := Color(String(ROOFS[rng.randi_range(0, 3)]))
		kit.gable(Vector3(0, h, 0), w + 0.7, d + 0.7, rng.randf_range(1.5, 2.2), roof, WALL)
		if rng.randf() < 0.3:
			kit.box(Vector3(w * 0.25, h + 1.6, -d * 0.15), Vector3(0.6, 1.6, 0.6), roof.darkened(0.2))
		return
	# Flat slab, parapet, the blue water tank.
	kit.box(Vector3(0, h + 0.1, 0), Vector3(w + 0.25, 0.22, d + 0.25), CONCRETE)
	for s in [-1.0, 1.0]:
		kit.box(Vector3(0, h + 0.45, s * d * 0.5), Vector3(w + 0.25, 0.5, 0.15), WALL)
		kit.box(Vector3(s * w * 0.5, h + 0.45, 0), Vector3(0.15, 0.5, d + 0.25), WALL)
	var tank := Vector3(rng.randf_range(-w, w) * 0.25, h + 0.2, rng.randf_range(-d, d) * 0.25)
	kit.cylinder(tank, 0.75, 1.0, 10, Color("#2f78c4"))
	kit.cylinder(tank + Vector3.UP * 1.0, 0.8, 0.12, 10, Color("#245f9e"))
	if favela and rng.randf() < 0.6:
		var room := Vector3(-tank.x, h + 0.2, -tank.z)
		kit.box(room + Vector3.UP * 1.2, Vector3(w * 0.45, 2.4, d * 0.45), Color("#b5653f"))
		kit.panel(room + Vector3(0, 1.4, d * 0.225), Vector3.BACK, 0.9, 0.9, GLASS, 1.0, 0.04)
		for k in 4:
			kit.box(room + Vector3(-w * 0.2 + k * w * 0.13, 2.9, 0), Vector3(0.12, 1.0, 0.12), CONCRETE)
	if rng.randf() < 0.35:
		kit.cylinder(Vector3(-w * 0.3, h + 0.2, d * 0.3), 0.04, 3.0, 4, DARK)

## A window on a wall facing [param normal]: frame, glass, sill (and, in a
## favela, sometimes bars).
static func _window(kit: Kit, at: Vector3, normal: Vector3, favela: bool) -> void:
	kit.panel(at, normal, 1.3, 1.45, FRAME if not favela else CONCRETE.lightened(0.2), 0.0, 0.03)
	kit.panel(at, normal, 1.0, 1.15, GLASS, 1.0, 0.05)
	kit.box(at + normal * 0.12 - Vector3.UP * 0.68, Vector3(1.4, 0.08, 1.4) * (Vector3.ONE - normal.abs()) + normal.abs() * 0.22, FRAME)

## An apartment tower of [param floors]: shops at street level, a ledge at
## every floor, windows on all sides (punched, ribbon or with balconies, by
## [param style]), and on the roof the lift room, the water tank and a mast.
static func _tower(kit: Kit, rng: RandomNumberGenerator, floors: int, style: int) -> void:
	var w := rng.randf_range(14.0, 19.0)
	var d := rng.randf_range(13.0, 17.0)
	var fh := 3.0
	var ground_h := 4.4
	var h := ground_h + (floors - 1) * fh
	kit.box(Vector3(0, -3.0, 0), Vector3(w, 6.4, d), CONCRETE.darkened(0.2))
	kit.box(Vector3(0, h * 0.5 + 0.2, 0), Vector3(w, h - 0.4, d), WALL)
	var ledge := FRAME if style != 1 else Color("#8f8a82")
	# Street level: shop windows and awnings.
	kit.box(Vector3(0, 0.25, 0), Vector3(w + 0.4, 0.5, d + 0.4), CONCRETE)
	var shops := maxi(2, int(w / 4.5))
	for k in shops:
		var x := -w * 0.5 + (k + 0.5) * w / shops
		kit.panel(Vector3(x, 2.0, d * 0.5), Vector3.BACK, w / shops - 0.8, 2.8, Color("#1f2a36"), 1.0, 0.04)
		kit.box(Vector3(x, 3.6, d * 0.5 + 0.7), Vector3(w / shops - 0.6, 0.1, 1.4), Color(String(CANVAS_TINTS[rng.randi_range(0, CANVAS_TINTS.size() - 1)])))
	for f in range(1, floors):
		var y := ground_h + (f - 1) * fh
		kit.box(Vector3(0, y, 0), Vector3(w + 0.3, 0.22, d + 0.3), ledge)
		for face in [[Vector3.BACK, w, d], [Vector3.FORWARD, w, d], [Vector3.RIGHT, d, w], [Vector3.LEFT, d, w]]:
			var normal: Vector3 = face[0]
			var span := float(face[1])
			var depth := float(face[2])
			var along := normal.cross(Vector3.UP)
			var centre := normal * depth * 0.5 + Vector3.UP * (y + 1.55)
			if style == 1:
				kit.panel(centre, normal, span - 1.2, 1.5, GLASS, 1.0, 0.04)
				continue
			var n := maxi(2, int(span / 3.3))
			for k in n:
				var at := centre + along * (-span * 0.5 + (k + 0.5) * span / n)
				kit.panel(at, normal, 2.0, 1.7, FRAME, 0.0, 0.03)
				kit.panel(at, normal, 1.7, 1.45, GLASS, 1.0, 0.05)
			if style == 2 and normal == Vector3.BACK:
				kit.box(Vector3(0, y + 0.05, d * 0.5 + 0.7), Vector3(w * 0.8, 0.16, 1.4), CONCRETE.lightened(0.2))
				kit.box(Vector3(0, y + 0.6, d * 0.5 + 1.38), Vector3(w * 0.8, 0.95, 0.05), Color("#bfd9e2", 1.0), 1.0)
	# Roof: parapet, lift room, tank, mast with its red light.
	kit.box(Vector3(0, h + 0.35, 0), Vector3(w + 0.3, 0.7, d + 0.3), ledge)
	kit.box(Vector3(w * 0.15, h + 1.8, 0), Vector3(w * 0.35, 2.8, d * 0.3), WALL)
	kit.box(Vector3(w * 0.15, h + 4.0, 0), Vector3(3.4, 1.6, 3.0), CONCRETE)
	kit.cylinder(Vector3(-w * 0.3, h + 0.6, -d * 0.25), 0.07, 6.0, 4, DARK)
	kit.box(Vector3(-w * 0.3, h + 6.7, -d * 0.25), Vector3(0.3, 0.3, 0.3), Color("#d9352b"))

## A plain office block of [param floors] (seen from afar: cheap): a ribbon
## of glass round every floor, or ([param style] 1) glass walls with a ledge
## at each floor; a parapet and a plant room on the roof.
static func _office(kit: Kit, floors: int, style: int) -> void:
	var w := 18.0
	var d := 16.0
	var fh := 3.2
	var h := floors * fh + 1.0
	kit.box(Vector3(0, -3.0, 0), Vector3(w, 6.4, d), CONCRETE.darkened(0.2))
	kit.box(Vector3(0, h * 0.5, 0), Vector3(w, h, d), WALL)
	for face in [[Vector3.BACK, w, d], [Vector3.FORWARD, w, d], [Vector3.RIGHT, d, w], [Vector3.LEFT, d, w]]:
		var normal: Vector3 = face[0]
		var span := float(face[1])
		var depth := float(face[2])
		if style == 1:
			kit.panel(normal * depth * 0.5 + Vector3.UP * (h * 0.5 + 0.6), normal, span - 1.4, h - 3.0, GLASS, 1.0, 0.04)
		else:
			for f in floors:
				kit.panel(normal * depth * 0.5 + Vector3.UP * (2.0 + f * fh), normal, span - 1.6, 1.5, GLASS, 1.0, 0.04)
		kit.panel(normal * depth * 0.5 + Vector3.UP * 1.4, normal, span - 2.0, 2.2, Color("#1f2a36"), 1.0, 0.06)
	if style == 1:
		for f in range(1, floors):
			kit.box(Vector3(0, 1.0 + f * fh, 0), Vector3(w + 0.25, 0.2, d + 0.25), FRAME)
	kit.box(Vector3(0, h + 0.3, 0), Vector3(w + 0.3, 0.6, d + 0.3), FRAME)
	kit.box(Vector3(w * 0.2, h + 1.4, -d * 0.1), Vector3(5.0, 2.2, 4.5), CONCRETE)

static func _church(kit: Kit) -> void:
	kit.box(Vector3(0, -2.5, 0), Vector3(11, 5.6, 22), CONCRETE.darkened(0.15))
	kit.box(Vector3(0, 4.0, 0), Vector3(10, 8.0, 20), WALL)
	kit.gable(Vector3(0, 8.0, 0), 10.8, 20.8, 4.0, Color("#a94f37"), WALL, true)
	# The bell tower at the front.
	kit.box(Vector3(0, 9.0, 11.5), Vector3(4.2, 18.0, 4.2), WALL)
	kit.box(Vector3(0, 18.2, 11.5), Vector3(4.6, 0.4, 4.6), FRAME)
	kit.cone(Vector3(0, 18.4, 11.5), 3.2, 5.0, 4, Color("#4f6f8f"))
	kit.box(Vector3(0, 24.4, 11.5), Vector3(0.18, 2.0, 0.18), Color("#d9b44a"))
	kit.box(Vector3(0, 24.8, 11.5), Vector3(1.0, 0.18, 0.18), Color("#d9b44a"))
	for side in [Vector3.BACK, Vector3.RIGHT, Vector3.LEFT]:
		kit.panel(Vector3(0, 15.0, 11.5) + side * 2.1, side, 1.4, 2.4, DARK, 0.0, 0.04)
	kit.panel(Vector3(0, 1.6, 13.6), Vector3.BACK, 2.0, 3.2, Color("#5b3b2a"), 0.0, 0.04)
	kit.panel(Vector3(0, 6.0, 13.6), Vector3.BACK, 1.6, 1.6, Color("#4f7fb0"), 1.0, 0.04)
	for z in [-6.0, -2.0, 2.0, 6.0]:
		for x in [-5.0, 5.0]:
			kit.panel(Vector3(x, 4.5, z), Vector3.RIGHT * signf(x), 1.0, 3.0, Color("#6f9fcf"), 1.0, 0.04)

static func _water_tower(kit: Kit) -> void:
	for x in [-3.0, 3.0]:
		for z in [-3.0, 3.0]:
			kit.box(Vector3(x * 0.85, 9.0, z * 0.85), Vector3(0.5, 18.0, 0.5), CONCRETE)
	kit.box(Vector3(0, 6.0, 0), Vector3(5.6, 0.3, 5.6), CONCRETE)
	kit.box(Vector3(0, 12.0, 0), Vector3(5.6, 0.3, 5.6), CONCRETE)
	kit.cylinder(Vector3(0, 18.0, 0), 5.0, 7.0, 16, WALL)
	kit.cylinder(Vector3(0, 21.5, 0), 5.05, 0.8, 16, Color("#2f78c4"))
	kit.cone(Vector3(0, 25.0, 0), 5.2, 2.0, 16, CONCRETE.lightened(0.15))
	kit.cylinder(Vector3(0, -1.0, 0), 4.5, 1.0, 12, CONCRETE.darkened(0.1))

## A telecom mast: red and white stages narrowing up, a platform, a light.
static func _mast(kit: Kit) -> void:
	var y := 0.0
	for k in 8:
		var side := 3.0 - k * 0.3
		kit.box(Vector3(0, y + 2.5, 0), Vector3(side, 5.0, side), Color("#d9352b") if k % 2 == 0 else Color("#f3f1ec"))
		y += 5.0
	kit.box(Vector3(0, y, 0), Vector3(3.2, 0.3, 3.2), DARK)
	kit.cylinder(Vector3(0, y, 0), 0.15, 8.0, 4, Color("#f3f1ec"))
	kit.box(Vector3(0, y + 8.2, 0), Vector3(0.5, 0.5, 0.5), Color("#ff4a3a"))
	kit.box(Vector3(2.5, 2.0, 0), Vector3(3.0, 4.0, 2.5), CONCRETE)

## A dirt football pitch: red earth, white lines, two goals.
static func _pitch(kit: Kit) -> void:
	kit.box(Vector3(0, -1.0, 0), Vector3(42, 2.2, 26), Color("#b9794d"))
	var line := Color("#f4f1e8")
	kit.box(Vector3(0, 0.12, 12), Vector3(38, 0.06, 0.25), line)
	kit.box(Vector3(0, 0.12, -12), Vector3(38, 0.06, 0.25), line)
	kit.box(Vector3(19, 0.12, 0), Vector3(0.25, 0.06, 24), line)
	kit.box(Vector3(-19, 0.12, 0), Vector3(0.25, 0.06, 24), line)
	kit.box(Vector3(0, 0.12, 0), Vector3(0.25, 0.06, 24), line)
	for k in 12:
		var a := k * TAU / 12.0
		kit.box(Vector3(cos(a) * 4.0, 0.12, sin(a) * 4.0), Vector3(0.25, 0.06, 2.1), line, 0.0, Basis(Vector3.UP, -a))
	for s in [-1.0, 1.0]:
		kit.box(Vector3(s * 19.0, 1.1, -2.5), Vector3(0.15, 2.2, 0.15), line)
		kit.box(Vector3(s * 19.0, 1.1, 2.5), Vector3(0.15, 2.2, 0.15), line)
		kit.box(Vector3(s * 19.0, 2.2, 0), Vector3(0.15, 0.15, 5.2), line)
		kit.box(Vector3(s * 14.0, 0.12, 0), Vector3(0.25, 0.06, 12), line)
		kit.box(Vector3(s * 16.5, 0.12, 6), Vector3(5.0, 0.06, 0.25), line)
		kit.box(Vector3(s * 16.5, 0.12, -6), Vector3(5.0, 0.06, 0.25), line)

static func _kiosk(kit: Kit) -> void:
	kit.box(Vector3(0, 0.6, 0), Vector3(3.4, 1.2, 2.6), WALL)
	kit.box(Vector3(0, 1.25, 0), Vector3(3.6, 0.1, 2.8), FRAME)
	for x in [-1.6, 1.6]:
		for z in [-1.2, 1.2]:
			kit.box(Vector3(x, 1.8, z), Vector3(0.12, 1.2, 0.12), Color("#8a6a48"))
	kit.cone(Vector3(0, 2.4, 0), 3.0, 1.4, 8, Color("#c9a66b"))
	for k in 4:
		var a := k * TAU / 4.0 + 0.4
		kit.box(Vector3(cos(a) * 3.0, 0.4, sin(a) * 3.0), Vector3(0.7, 0.8, 0.7), FRAME)
		kit.cylinder(Vector3(cos(a) * 3.0, 0.0, sin(a) * 3.0) + Vector3(0.5, 0, 0.5), 0.05, 2.2, 4, FRAME)
		kit.cone(Vector3(cos(a) * 3.0 + 0.5, 2.0, sin(a) * 3.0 + 0.5), 1.4, 0.5, 8, WALL)

static func _umbrella(kit: Kit) -> void:
	kit.cylinder(Vector3.ZERO, 0.04, 2.3, 4, FRAME)
	kit.cone(Vector3(0, 1.9, 0), 1.3, 0.6, 8, WALL)
	kit.box(Vector3(0.9, 0.2, 0.4), Vector3(0.6, 0.12, 1.6), Color("#f4f1e8"))
	kit.box(Vector3(-0.8, 0.05, 0.3), Vector3(0.9, 0.04, 1.7), Color("#e86f5a"))

static func _lifeguard(kit: Kit) -> void:
	for x in [-0.9, 0.9]:
		for z in [-0.9, 0.9]:
			kit.box(Vector3(x, 1.5, z), Vector3(0.14, 3.0, 0.14), FRAME)
	kit.box(Vector3(0, 3.6, 0), Vector3(2.4, 1.4, 2.4), Color("#f4f1e8"))
	kit.box(Vector3(0, 4.4, 0), Vector3(2.8, 0.2, 2.8), Color("#d9352b"))
	kit.panel(Vector3(0, 3.7, 1.2), Vector3.BACK, 1.8, 0.7, GLASS, 1.0, 0.04)
	kit.cylinder(Vector3(0, 4.5, 0), 0.04, 2.0, 4, FRAME)
	kit.box(Vector3(0.4, 6.1, 0), Vector3(0.8, 0.5, 0.02), Color("#d9352b"))

static func _lighthouse(kit: Kit) -> void:
	kit.box(Vector3(0, -1.5, 0), Vector3(14, 4.0, 14), Color("#8d8a7e"))
	kit.box(Vector3(5, 1.8, 0), Vector3(5, 3.6, 7), WALL)
	kit.gable(Vector3(5, 3.6, 0), 5.6, 7.6, 1.6, Color("#a94f37"), WALL)
	var y := 0.0
	for k in 6:
		var r := 3.0 - k * 0.25
		kit.cylinder(Vector3(0, y, 0), r, 4.0, 14, Color("#d9352b") if k % 2 == 0 else Color("#f6f4ee"))
		y += 4.0
	kit.cylinder(Vector3(0, y, 0), 2.3, 0.3, 14, DARK)
	kit.cylinder(Vector3(0, y + 0.3, 0), 1.3, 2.0, 10, Color("#fff1b8"), 1.0)
	kit.cone(Vector3(0, y + 2.3, 0), 1.6, 1.4, 10, Color("#2f3a46"))

static func _sailboat(kit: Kit) -> void:
	kit.box(Vector3(0, 0.35, 0), Vector3(2.2, 0.9, 7.0), WALL)
	kit.box(Vector3(0, 0.85, -0.5), Vector3(1.4, 0.5, 2.5), FRAME)
	kit.cylinder(Vector3(0, 0.8, 0.5), 0.07, 9.0, 4, FRAME)
	kit.sail(Vector3(0, 1.6, 0.6), Vector3(0, 9.6, 0.6), Vector3(0, 1.6, -2.8), Color("#f7f5ee"))
	kit.sail(Vector3(0, 1.6, 0.4), Vector3(0, 8.4, 0.4), Vector3(0, 1.4, 3.2), Color("#eeeae0"))

static func _motorboat(kit: Kit) -> void:
	kit.box(Vector3(0, 0.3, 0), Vector3(2.4, 0.9, 6.0), FRAME)
	kit.box(Vector3(0, 0.6, 0.0), Vector3(2.45, 0.3, 6.05), WALL)
	kit.box(Vector3(0, 1.3, -0.6), Vector3(1.8, 1.0, 2.2), FRAME)
	kit.panel(Vector3(0, 1.4, 0.5), Vector3.BACK, 1.6, 0.6, GLASS, 1.0, 0.04)

static func _kite(kit: Kit) -> void:
	kit.sail(Vector3(0, 1.0, 0), Vector3(0.6, 0.15, 0), Vector3(0, -0.9, 0), WALL)
	kit.sail(Vector3(0, 1.0, 0), Vector3(0, -0.9, 0), Vector3(-0.6, 0.15, 0), WALL)
	var at := Vector3(0, -0.9, 0)
	for k in 5:
		var next := at + Vector3(0.15 * sin(k * 1.7), -0.6, 0)
		kit.sail(at, next + Vector3(0.12, 0, 0), next - Vector3(0.12, 0, 0), Color("#f4f1e8") if k % 2 == 0 else Color("#e8475a"))
		at = next

static func _bird(kit: Kit, colour: Color) -> void:
	kit.sail(Vector3(0, 0, -0.2), Vector3(-0.9, 0.3, 0.1), Vector3(0, 0, 0.3), colour)
	kit.sail(Vector3(0, 0, -0.2), Vector3(0, 0, 0.3), Vector3(0.9, 0.3, 0.1), colour)

static func _round_tree(kit: Kit, rng: RandomNumberGenerator) -> void:
	var bark := Color("#6b5440")
	kit.cylinder(Vector3.ZERO, 0.28, 3.0, 6, bark)
	for k in rng.randi_range(2, 3):
		var at := Vector3(rng.randf_range(-0.6, 0.6), 3.4 + k * 1.0, rng.randf_range(-0.6, 0.6))
		var r := rng.randf_range(1.6, 2.2) - k * 0.3
		kit.blob(at, Vector3(r, r * 0.85, r), Color(1, 1, 1, 0), Color(0.78, 0.82, 0.76, 0), 8, 5)

static func _pine(kit: Kit) -> void:
	kit.cylinder(Vector3.ZERO, 0.25, 2.0, 6, Color("#6b5440"))
	for k in 3:
		kit.cone(Vector3(0, 1.6 + k * 1.6, 0), 2.4 - k * 0.6, 2.8, 8, Color(0.8, 0.9, 0.85, 0))

static func _palm(kit: Kit, rng: RandomNumberGenerator) -> void:
	var trunk := Color("#b9a079")
	var top := Vector3.ZERO
	for k in 5:
		var next := top + Vector3(0.18 + k * 0.05, 1.5, 0)
		kit.cylinder_between(top, next, 0.2 - k * 0.015, trunk)
		top = next
	for k in 8:
		var a := k * TAU / 8.0 + rng.randf_range(-0.2, 0.2)
		var out := Vector3(cos(a), 0, sin(a))
		var mid := top + out * 1.6 + Vector3.UP * 0.3
		var tip := top + out * 3.0 - Vector3.UP * 0.9
		var across := out.cross(Vector3.UP) * 0.35
		kit.sail(top, mid + across, mid - across, Color(0.95, 1, 0.9, 0))
		kit.sail(mid + across, tip, mid - across, Color(0.95, 1, 0.9, 0))
	kit.blob(top - Vector3.UP * 0.2, Vector3(0.45, 0.4, 0.45), Color("#7a5a32"), Color("#5e4426"), 6, 4)

static func _cloud(kit: Kit, rng: RandomNumberGenerator) -> void:
	for k in rng.randi_range(6, 9):
		var at := Vector3(rng.randf_range(-14, 14), rng.randf_range(0, 4), rng.randf_range(-7, 7))
		var r := rng.randf_range(5.0, 9.0)
		kit.blob(at, Vector3(r, r * 0.6, r * 0.85), Color("#ffffff"), Color("#d5dbe3"), 10, 6)


# --------------------------------------------------------------------- kit ---
## Builds a mesh from boxes, panels, cylinders, cones, blobs and strips (flat
## shading, vertex colours; UV.x is glass).
class Kit:
	var points := PackedVector3Array()
	var normals := PackedVector3Array()
	var colors := PackedColorArray()
	var uvs := PackedVector2Array()

	## A triangle whose front faces [param n] (Godot: clockwise seen from it).
	func tri(a: Vector3, b: Vector3, c: Vector3, n: Vector3, col: Color, glass := 0.0, na := Vector3.ZERO, nb := Vector3.ZERO, nc := Vector3.ZERO) -> void:
		if (c - a).cross(b - a).dot(n) < 0.0:
			var t := b
			b = c
			c = t
			var tn := nb
			nb = nc
			nc = tn
		points.append_array([a, b, c])
		if na == Vector3.ZERO:
			normals.append_array([n, n, n])
		else:
			normals.append_array([na, nb, nc])
		colors.append_array([col, col, col])
		uvs.append_array([Vector2(glass, 0), Vector2(glass, 0), Vector2(glass, 0)])

	func quad(a: Vector3, b: Vector3, c: Vector3, d: Vector3, n: Vector3, col: Color, glass := 0.0) -> void:
		tri(a, b, c, n, col, glass)
		tri(a, c, d, n, col, glass)

	## A box centred at [param at], optionally turned by [param turn].
	func box(at: Vector3, size: Vector3, col: Color, glass := 0.0, turn := Basis()) -> void:
		var h := size * 0.5
		for axis in 3:
			for s in [-1.0, 1.0]:
				var n := Vector3.ZERO
				n[axis] = s
				var u := Vector3.ZERO
				u[(axis + 1) % 3] = h[(axis + 1) % 3]
				var v := Vector3.ZERO
				v[(axis + 2) % 3] = h[(axis + 2) % 3]
				var c := n * h[axis]
				var nn := turn * n
				quad(at + turn * (c - u - v), at + turn * (c + u - v), at + turn * (c + u + v), at + turn * (c - u + v), nn, col, glass)

	## A flat rectangle on a wall facing [param n], [param out] m in front.
	func panel(at: Vector3, n: Vector3, w: float, h: float, col: Color, glass := 0.0, out := 0.03) -> void:
		var along := n.cross(Vector3.UP).normalized() * w * 0.5
		var up := Vector3.UP * h * 0.5
		var c := at + n * out
		quad(c - along - up, c + along - up, c + along + up, c - along + up, n, col, glass)

	## A thin triangle seen from both sides.
	func sail(a: Vector3, b: Vector3, c: Vector3, col: Color) -> void:
		var n := (c - a).cross(b - a).normalized()
		if n == Vector3.ZERO:
			return
		tri(a, b, c, n, col)
		tri(a, c, b, -n, col)

	func cylinder(base: Vector3, r: float, h: float, sides: int, col: Color, glass := 0.0) -> void:
		for k in sides:
			var a0 := k * TAU / sides
			var a1 := (k + 1) * TAU / sides
			var p0 := base + Vector3(cos(a0), 0, sin(a0)) * r
			var p1 := base + Vector3(cos(a1), 0, sin(a1)) * r
			var n := Vector3(cos((a0 + a1) * 0.5), 0, sin((a0 + a1) * 0.5))
			quad(p0, p1, p1 + Vector3.UP * h, p0 + Vector3.UP * h, n, col, glass)
			tri(base + Vector3.UP * h, p0 + Vector3.UP * h, p1 + Vector3.UP * h, Vector3.UP, col, glass)

	## A round post from [param a] to [param b].
	func cylinder_between(a: Vector3, b: Vector3, r: float, col: Color) -> void:
		var axis := (b - a).normalized()
		var side := axis.cross(Vector3.FORWARD).normalized()
		var other := axis.cross(side)
		for k in 6:
			var a0 := k * TAU / 6.0
			var a1 := (k + 1) * TAU / 6.0
			var d0 := side * cos(a0) + other * sin(a0)
			var d1 := side * cos(a1) + other * sin(a1)
			quad(a + d0 * r, a + d1 * r, b + d1 * r, b + d0 * r, (d0 + d1).normalized(), col)

	func cone(base: Vector3, r: float, h: float, sides: int, col: Color) -> void:
		var tip := base + Vector3.UP * h
		for k in sides:
			var a0 := k * TAU / sides + PI / sides
			var a1 := (k + 1) * TAU / sides + PI / sides
			var p0 := base + Vector3(cos(a0), 0, sin(a0)) * r
			var p1 := base + Vector3(cos(a1), 0, sin(a1)) * r
			var n := (p1 - p0).cross(tip - p0).normalized()
			var mid := Vector3(cos((a0 + a1) * 0.5), 0, sin((a0 + a1) * 0.5))
			if n.dot(mid) < 0.0:
				n = -n
			tri(p0, p1, tip, n, col)
			tri(p0, p1, base, Vector3.DOWN, col)

	## A gable roof over a [param w] x [param d] box top at [param at] (ridge
	## along x), its two triangular ends in [param wall].
	func gable(at: Vector3, w: float, d: float, h: float, roof: Color, wall: Color, along_z := false) -> void:
		var x := w * 0.5
		var z := d * 0.5
		if not along_z:
			var top := at + Vector3.UP * h
			quad(at + Vector3(-x, 0, z), at + Vector3(x, 0, z), top + Vector3(x, 0, 0), top + Vector3(-x, 0, 0), Vector3(0, z, h).normalized(), roof)
			quad(at + Vector3(-x, 0, -z), at + Vector3(x, 0, -z), top + Vector3(x, 0, 0), top + Vector3(-x, 0, 0), Vector3(0, z, -h).normalized(), roof)
			tri(at + Vector3(x - 0.35, 0, -z + 0.35), at + Vector3(x - 0.35, 0, z - 0.35), top + Vector3(x - 0.35, 0, 0), Vector3.RIGHT, wall)
			tri(at + Vector3(-x + 0.35, 0, -z + 0.35), at + Vector3(-x + 0.35, 0, z - 0.35), top + Vector3(-x + 0.35, 0, 0), Vector3.LEFT, wall)
			quad(at + Vector3(-x, 0, -z), at + Vector3(x, 0, -z), at + Vector3(x, 0, z), at + Vector3(-x, 0, z), Vector3.DOWN, roof.darkened(0.35))
			return
		var ridge := at + Vector3.UP * h
		quad(at + Vector3(x, 0, -z), at + Vector3(x, 0, z), ridge + Vector3(0, 0, z), ridge + Vector3(0, 0, -z), Vector3(x, h, 0).normalized(), roof)
		quad(at + Vector3(-x, 0, -z), at + Vector3(-x, 0, z), ridge + Vector3(0, 0, z), ridge + Vector3(0, 0, -z), Vector3(-x, h, 0).normalized(), roof)
		tri(at + Vector3(-x + 0.35, 0, z - 0.35), at + Vector3(x - 0.35, 0, z - 0.35), ridge + Vector3(0, 0, z - 0.35), Vector3.BACK, wall)
		tri(at + Vector3(-x + 0.35, 0, -z + 0.35), at + Vector3(x - 0.35, 0, -z + 0.35), ridge + Vector3(0, 0, -z + 0.35), Vector3.FORWARD, wall)

	## A smooth lumpy ball (tree crowns, clouds): [param top] colour above,
	## [param bottom] below.
	func blob(at: Vector3, radii: Vector3, top: Color, bottom: Color, sides: int, rings: int) -> void:
		var grid: Array = []
		for i in rings + 1:
			var row: Array = []
			var v := PI * i / rings
			for j in sides:
				var a := TAU * j / sides
				var dir := Vector3(sin(v) * cos(a), cos(v), sin(v) * sin(a))
				row.append([at + dir * radii, dir, bottom.lerp(top, 0.5 + 0.5 * dir.y)])
			grid.append(row)
		for i in rings:
			for j in sides:
				var a: Array = grid[i][j]
				var b: Array = grid[i][(j + 1) % sides]
				var c: Array = grid[i + 1][(j + 1) % sides]
				var d: Array = grid[i + 1][j]
				var n: Vector3 = (a[1] + b[1] + c[1] + d[1]).normalized()
				for t in [[a, b, c], [a, c, d]]:
					if (t[0][0] as Vector3).distance_to(t[1][0]) < 0.0001 or (t[0][0] as Vector3).distance_to(t[2][0]) < 0.0001 or (t[1][0] as Vector3).distance_to(t[2][0]) < 0.0001:
						continue
					var col: Color = t[0][2]
					col.a = top.a
					tri(t[0][0], t[1][0], t[2][0], n, col, 0.0, t[0][1], t[1][1], t[2][1])

	## A band on the ground from [param a] to [param b] (heights [param ya],
	## [param yb]), from [param from] to [param to] m across.
	func strip(a: Vector2, b: Vector2, ya: float, yb: float, across: Vector2, from: float, to: float, col: Color) -> void:
		var a0 := a + across * from
		var a1 := a + across * to
		var b0 := b + across * from
		var b1 := b + across * to
		quad(Vector3(a0.x, ya, a0.y), Vector3(a1.x, ya, a1.y), Vector3(b1.x, yb, b1.y), Vector3(b0.x, yb, b0.y), Vector3.UP, col)

	## A band whose centre moves across from [param wa] to [param wb].
	func strip_wave(a: Vector2, b: Vector2, ya: float, yb: float, across: Vector2, wa: float, wb: float, half: float, col: Color) -> void:
		var a0 := a + across * (wa - half)
		var a1 := a + across * (wa + half)
		var b0 := b + across * (wb - half)
		var b1 := b + across * (wb + half)
		quad(Vector3(a0.x, ya, a0.y), Vector3(a1.x, ya, a1.y), Vector3(b1.x, yb, b1.y), Vector3(b0.x, yb, b0.y), Vector3.UP, col)

	## A curtain hanging [param drop] m down the side of a band (hides the
	## gap where the ground dips under it).
	func skirt(a: Vector2, b: Vector2, ya: float, yb: float, side: Vector2, drop: float, col: Color) -> void:
		var pa := a + side
		var pb := b + side
		var n := Vector3(side.x, 0, side.y).normalized()
		quad(Vector3(pa.x, ya, pa.y), Vector3(pb.x, yb, pb.y), Vector3(pb.x, yb - drop, pb.y), Vector3(pa.x, ya - drop, pa.y), n, col)

	func mesh() -> ArrayMesh:
		var arrays := []
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX] = points
		arrays[Mesh.ARRAY_NORMAL] = normals
		arrays[Mesh.ARRAY_COLOR] = colors
		arrays[Mesh.ARRAY_TEX_UV] = uvs
		var m := ArrayMesh.new()
		if not points.is_empty():
			m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		return m

	## The mesh as a node (streets, the boardwalk): plain vertex colours.
	func node(name: String) -> MeshInstance3D:
		var mi := MeshInstance3D.new()
		mi.name = name
		mi.mesh = mesh()
		var material := StandardMaterial3D.new()
		material.vertex_color_use_as_albedo = true
		material.vertex_color_is_srgb = true
		material.roughness = 0.9
		mi.material_override = material
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		return mi
