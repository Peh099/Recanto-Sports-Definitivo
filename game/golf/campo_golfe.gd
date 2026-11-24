extends RefCounted
## The golf courses of Recanto Sports (game/golf/golfe.gd), original:
## "Morro do Recanto" (9 holes on a hill above the city) and "Orla do
## Recanto" (6 holes by the sea, with a long par 6 around a corner). Each hole
## is data — the path of its fairway (tee first, the pin last), widths, the
## green and its slope, bunkers, lakes, heights along the path and its
## obstacles — and these functions turn it into the ground the ball plays on
## (height, normal, lie, obstacles) and the meshes the player sees.
##
## Coordinates of a hole: meters, x to the right of the tee, z forward is
## negative (Vector2(x, z) in the data), y up. The ground query is the
## Callable bola_golfe.gd expects: {h, n, lie} with lie "tee" | "fairway" |
## "rough" | "bunker" | "lama" | "green" | "agua" | "fora", plus, where an
## obstacle stands: "solid" {c, r, top} (trees and rocks: the ball bounces
## off), "push" Vector3 (a boost strip: the rolling ball speeds up along its
## arrow) and "ring" {low, high, push} (a wind arch: the ball flying through
## is pushed).
##
## Obstacles of a hole (all optional): rocks [[Vector2, radius, height]],
## trees [[Vector2, size]] (in the rough; the trees lining the hole are
## solid too), pads [[Vector2 centre, Vector2 direction, length, width]],
## rings [[Vector2 centre, height above ground, Vector2 direction, radius]],
## mud [[Vector2, radius]].

const VISUAL := preload("res://game/ui/recanto/recanto_theme.gd")
const TERRAIN_SHADER := preload("res://game/golf/spatial_env_golf_terrain.gdshader")
const WATER_SHADER := preload("res://game/golf/spatial_env_golf_water.gdshader")
const GRASS_SHADER := preload("res://game/golf/spatial_env_golf_grass.gdshader")
const TEX := "res://game/golf/texturas/"
## Mesh cell (m) and how far the ground is drawn past the rough.
const CELL := 2.0
const MARGIN := 40.0
const TEE_RADIUS := 4.5
## Width of the fringe drawn around a green (m, looks only).
const FRINGE := 1.8
## Spacing of the trees lining a hole (m) and of the out-of-bounds stakes.
const TREE_STEP := 15.0
const STAKE_STEP := 12.0
## Size of the obstacle lookup cells (m).
const GRID := 8.0
const PAD_PUSH_DEFAULT := 7.0
const RING_PUSH_DEFAULT := 55.0

const MORRO := [
	{
		"name": "Mirante", "par": 3,
		"path": [Vector2(0, 0), Vector2(0, -146)], "heights": [8.0, 0.0],
		"fairway_half": 11.0, "fairway_from": 0.62, "corridor_half": 34.0,
		"green_radius": 13.0, "green_slope": Vector2(0.035, 0.02),
		"bunkers": [[Vector2(-14, -138), 5.0], [Vector2(15, -152), 4.5]],
		"lakes": [[Vector2(2, -80), Vector2(26, 17)]],
		"rocks": [[Vector2(-27, -110), 1.6, 1.8]],
	},
	{
		"name": "Ladeira", "par": 4,
		"path": [Vector2(0, 0), Vector2(0, -178), Vector2(-56, -282)], "heights": [4.0, 0.0, 3.5],
		"fairway_half": 14.0, "fairway_from": 0.18, "corridor_half": 40.0,
		"green_radius": 14.0, "green_slope": Vector2(-0.03, 0.03),
		"bunkers": [[Vector2(15, -182), 7.0], [Vector2(-64, -266), 5.0], [Vector2(-42, -293), 4.0]],
		"lakes": [],
		"trees": [[Vector2(30, -200), 1.2], [Vector2(-22, -150), 1.0]],
		"pads": [[Vector2(0, -120), Vector2(0, -1), 18.0, 6.0]],
	},
	{
		"name": "Terraços", "par": 5,
		"path": [Vector2(0, 0), Vector2(24, -192), Vector2(-6, -332), Vector2(10, -442)], "heights": [10.0, 6.0, 2.5, 0.0],
		"fairway_half": 14.0, "fairway_from": 0.12, "corridor_half": 42.0,
		"green_radius": 15.0, "green_slope": Vector2(0.02, -0.04),
		"bunkers": [[Vector2(-12, -206), 6.0], [Vector2(20, -426), 5.0], [Vector2(-8, -455), 4.0]],
		"lakes": [[Vector2(36, -296), Vector2(17, 40)]],
		"rings": [[Vector2(14, -270), 7.0, Vector2(-0.2, -1), 6.0]],
		"mud": [[Vector2(-28, -110), 5.0]],
	},
	{
		"name": "Varanda", "par": 4,
		"path": [Vector2(0, 0), Vector2(10, -150), Vector2(42, -296)], "heights": [6.0, 2.0, 0.0],
		"fairway_half": 14.0, "fairway_from": 0.2, "corridor_half": 38.0,
		"green_radius": 13.0, "green_slope": Vector2(-0.025, -0.02),
		"bunkers": [[Vector2(-6, -160), 6.0], [Vector2(30, -288), 4.5], [Vector2(54, -305), 4.0]],
		"lakes": [],
		"rocks": [[Vector2(28, -140), 2.0, 2.2], [Vector2(-18, -232), 1.6, 1.6]],
	},
	{
		"name": "Caixa d'Água", "par": 3,
		"path": [Vector2(0, 0), Vector2(-8, -172)], "heights": [2.0, 6.0],
		"fairway_half": 12.0, "fairway_from": 0.55, "corridor_half": 32.0,
		"green_radius": 12.0, "green_slope": Vector2(0.02, 0.03),
		"bunkers": [[Vector2(-20, -168), 4.5], [Vector2(4, -184), 4.5], [Vector2(-14, -150), 4.0]],
		"lakes": [],
		"trees": [[Vector2(18, -120), 1.1]],
	},
	{
		"name": "Beco", "par": 4,
		"path": [Vector2(0, 0), Vector2(0, -200), Vector2(-70, -320)], "heights": [5.0, 1.0, 2.0],
		"fairway_half": 14.0, "fairway_from": 0.16, "corridor_half": 40.0,
		"green_radius": 13.0, "green_slope": Vector2(0.03, 0.015),
		"bunkers": [[Vector2(16, -206), 6.0], [Vector2(-80, -308), 4.5]],
		"lakes": [[Vector2(-42, -214), Vector2(16, 13)]],
		"mud": [[Vector2(24, -160), 5.0]],
		"pads": [[Vector2(-30, -256), Vector2(-0.5, -0.87), 16.0, 6.0]],
	},
	{
		"name": "Laje", "par": 5,
		"path": [Vector2(0, 0), Vector2(-20, -200), Vector2(20, -360), Vector2(0, -490)], "heights": [12.0, 7.0, 4.0, 1.0],
		"fairway_half": 14.0, "fairway_from": 0.1, "corridor_half": 42.0,
		"green_radius": 15.0, "green_slope": Vector2(-0.02, 0.035),
		"bunkers": [[Vector2(-36, -212), 6.0], [Vector2(36, -350), 6.0], [Vector2(-14, -478), 4.5], [Vector2(12, -500), 4.0]],
		"lakes": [],
		"rocks": [[Vector2(0, -290), 2.4, 2.6], [Vector2(-34, -150), 1.8, 1.8]],
		"pads": [[Vector2(10, -300), Vector2(0.24, -0.97), 20.0, 6.0]],
	},
	{
		"name": "Ribanceira", "par": 3,
		"path": [Vector2(0, 0), Vector2(6, -118)], "heights": [9.0, 0.0],
		"fairway_half": 10.0, "fairway_from": 0.78, "corridor_half": 30.0,
		"green_radius": 12.0, "green_slope": Vector2(-0.03, 0.025),
		"bunkers": [[Vector2(-6, -126), 4.0], [Vector2(18, -112), 4.0]],
		"lakes": [[Vector2(3, -60), Vector2(18, 22)]],
	},
	{
		"name": "Volta pra Casa", "par": 4,
		"path": [Vector2(0, 0), Vector2(-30, -180), Vector2(-10, -360)], "heights": [4.0, 2.0, 0.0],
		"fairway_half": 14.0, "fairway_from": 0.16, "corridor_half": 40.0,
		"green_radius": 14.0, "green_slope": Vector2(0.025, -0.03),
		"bunkers": [[Vector2(-46, -186), 6.0], [Vector2(0, -350), 4.5], [Vector2(-22, -372), 4.5]],
		"lakes": [[Vector2(14, -252), Vector2(14, 30)]],
		"trees": [[Vector2(-4, -110), 1.2]],
		"rings": [[Vector2(-16, -268), 6.0, Vector2(0.1, -1), 5.5]],
	},
]

const ORLA := [
	{
		"name": "Quiosque", "par": 4,
		"path": [Vector2(0, 0), Vector2(0, -150), Vector2(30, -300)], "heights": [2.0, 1.0, 1.5],
		"fairway_half": 14.0, "fairway_from": 0.18, "corridor_half": 38.0,
		"green_radius": 13.0, "green_slope": Vector2(0.025, 0.02),
		"bunkers": [[Vector2(-14, -160), 6.0], [Vector2(42, -292), 4.5], [Vector2(18, -310), 4.0]],
		"lakes": [[Vector2(110, -170), Vector2(60, 190)]],
		"trees": [[Vector2(-24, -90), 1.1], [Vector2(26, -60), 1.0]],
		"pads": [[Vector2(2, -105), Vector2(0, -1), 18.0, 6.0]],
	},
	{
		"name": "Duna", "par": 3,
		"path": [Vector2(0, 0), Vector2(10, -160)], "heights": [6.0, 1.0],
		"fairway_half": 11.0, "fairway_from": 0.6, "corridor_half": 32.0,
		"green_radius": 12.0, "green_slope": Vector2(-0.02, 0.03),
		"bunkers": [[Vector2(-6, -100), 7.0], [Vector2(16, -92), 6.0], [Vector2(-4, -168), 4.5], [Vector2(24, -158), 4.5]],
		"lakes": [[Vector2(-90, -80), Vector2(45, 120)]],
		"rocks": [[Vector2(-20, -130), 1.6, 1.6]],
	},
	{
		"name": "Píer", "par": 4,
		"path": [Vector2(0, 0), Vector2(0, -90), Vector2(-20, -270)], "heights": [3.0, 1.5, 2.0],
		"fairway_half": 13.0, "fairway_from": 0.12, "corridor_half": 38.0,
		"green_radius": 13.0, "green_slope": Vector2(0.03, -0.02),
		"bunkers": [[Vector2(-34, -262), 4.5], [Vector2(-6, -280), 4.0]],
		"lakes": [[Vector2(-8, -158), Vector2(34, 24)]],
		"rings": [[Vector2(-7, -150), 8.0, Vector2(-0.1, -1), 6.5]],
		"mud": [[Vector2(22, -104), 5.0]],
	},
	{
		# The long L: up the beach, a sharp left at the rocks, then home along
		# the sea. Cutting the corner is out of bounds; the pads reward the
		# second leg.
		"name": "Esquina", "par": 6,
		"path": [Vector2(0, 0), Vector2(0, -380), Vector2(-250, -380)], "heights": [3.0, 2.0, 0.5],
		"fairway_half": 15.0, "fairway_from": 0.08, "corridor_half": 40.0,
		"green_radius": 15.0, "green_slope": Vector2(0.03, 0.025),
		"bunkers": [[Vector2(18, -300), 6.0], [Vector2(-16, -396), 6.5], [Vector2(-238, -364), 4.5], [Vector2(-262, -396), 4.5]],
		"lakes": [[Vector2(-130, -450), Vector2(150, 30)]],
		"rocks": [[Vector2(-30, -350), 2.6, 3.0], [Vector2(-22, -330), 2.0, 2.4], [Vector2(28, -400), 2.2, 2.4]],
		"trees": [[Vector2(-28, -250), 1.2], [Vector2(-30, -290), 1.1], [Vector2(-60, -352), 1.2]],
		"pads": [[Vector2(-120, -380), Vector2(-1, 0), 22.0, 7.0]],
		"mud": [[Vector2(24, -200), 5.5], [Vector2(-170, -356), 5.0]],
	},
	{
		"name": "Coqueiral", "par": 4,
		"path": [Vector2(0, 0), Vector2(-20, -170), Vector2(10, -330)], "heights": [2.0, 1.0, 1.5],
		"fairway_half": 13.0, "fairway_from": 0.16, "corridor_half": 38.0,
		"green_radius": 13.0, "green_slope": Vector2(-0.025, -0.02),
		"bunkers": [[Vector2(-34, -180), 5.5], [Vector2(22, -322), 4.5]],
		"lakes": [],
		"trees": [[Vector2(-2, -150), 1.2], [Vector2(-30, -120), 1.0], [Vector2(0, -250), 1.1], [Vector2(22, -270), 1.0]],
		"mud": [[Vector2(-40, -230), 5.0]],
	},
	{
		"name": "Pôr do Sol", "par": 5,
		"path": [Vector2(0, 0), Vector2(30, -200), Vector2(0, -380), Vector2(20, -470)], "heights": [4.0, 2.0, 1.0, 0.5],
		"fairway_half": 14.0, "fairway_from": 0.1, "corridor_half": 40.0,
		"green_radius": 14.0, "green_slope": Vector2(0.02, 0.03),
		"bunkers": [[Vector2(48, -210), 6.0], [Vector2(8, -460), 4.5], [Vector2(34, -478), 4.0]],
		"lakes": [[Vector2(-90, -260), Vector2(50, 230)]],
		"rocks": [[Vector2(36, -330), 2.0, 2.0]],
		"pads": [[Vector2(18, -300), Vector2(-0.16, -0.99), 20.0, 6.0]],
		"rings": [[Vector2(6, -420), 7.0, Vector2(0.2, -1), 6.0]],
	},
]

## The courses: {id, name, theme, holes}.
const COURSES := [
	{"id": "morro", "name": "Morro do Recanto", "theme": "morro", "holes": MORRO},
	{"id": "orla", "name": "Orla do Recanto", "theme": "orla", "holes": ORLA},
]

## The course being played (use()); the functions below read its holes.
static var _course := 0
static var _grids := {}


static func course_count() -> int:
	return COURSES.size()

static func use(course_index: int) -> void:
	_course = clampi(course_index, 0, COURSES.size() - 1)

static func current_course() -> int:
	return _course

static func course_name(course_index := -1) -> String:
	return String(COURSES[_course if course_index < 0 else clampi(course_index, 0, COURSES.size() - 1)].name)

static func theme() -> String:
	return String(COURSES[_course].theme)

static func count() -> int:
	return (COURSES[_course].holes as Array).size()

static func hole(index: int) -> Dictionary:
	var holes: Array = COURSES[_course].holes
	return holes[clampi(index, 0, holes.size() - 1)]

## Par of the first [param holes] holes of the course.
static func par(holes := -1) -> int:
	var total := 0
	for i in (count() if holes < 0 else mini(holes, count())):
		total += int(hole(i).par)
	return total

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

static func _lakes(h: Dictionary) -> Array:
	return h.get("lakes", [])

## How deep inside the nearest lake (x, z) is: < 1 is water.
static func _lake_value(h: Dictionary, x: float, z: float) -> float:
	var best := INF
	for lake in _lakes(h):
		var c: Vector2 = lake[0]
		var r: Vector2 = lake[1]
		best = minf(best, pow((x - c.x) / r.x, 2) + pow((z - c.y) / r.y, 2))
	return best

## Height of the ground at (x, z).
static func height(h: Dictionary, x: float, z: float) -> float:
	var where := along(h, x, z)
	var y := _path_height(h, where.t)
	# Gentle swells, and the land rising past the rough (the hill, the dunes).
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
	# Bunkers sink, with a little lip; mud sits in a shallow dip.
	for b in h.bunkers:
		var d := Vector2(x, z).distance_to(b[0])
		y -= 0.45 * (1.0 - smoothstep(float(b[1]) - 1.5, float(b[1]) + 0.5, d))
		y += 0.12 * (1.0 - absf(d - float(b[1]) - 0.6) / 0.8) if absf(d - float(b[1]) - 0.6) < 0.8 else 0.0
	for m in h.get("mud", []):
		var d := Vector2(x, z).distance_to(m[0])
		y -= 0.15 * (1.0 - smoothstep(float(m[1]) - 1.0, float(m[1]) + 0.5, d))
	# Lakes are bowls.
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

## Water level of a lake (the first one if not given).
static func water_level(h: Dictionary, lake_index := 0) -> float:
	var lakes := _lakes(h)
	if lakes.is_empty():
		return -INF
	var c: Vector2 = lakes[clampi(lake_index, 0, lakes.size() - 1)][0]
	return _path_height(h, along(h, c.x, c.y).t) - 0.35

## What the ground is at (x, z).
static func lie(h: Dictionary, x: float, z: float) -> String:
	var p := Vector2(x, z)
	if p.distance_to(h.path[h.path.size() - 1]) <= float(h.green_radius):
		return "green"
	for b in h.bunkers:
		if p.distance_to(b[0]) <= float(b[1]):
			return "bunker"
	for m in h.get("mud", []):
		if p.distance_to(m[0]) <= float(m[1]):
			return "lama"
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

## The ground as the ball asks for it: {h, n, lie} and, where there is one,
## the obstacle (solid, push, ring) — see the header.
static func query(h: Dictionary, x: float, z: float) -> Dictionary:
	var result := {"h": height(h, x, z), "n": normal(h, x, z), "lie": lie(h, x, z)}
	var p := Vector2(x, z)
	var grid := _grid(h)
	for solid in grid.solids.get(_cell(p), []):
		if p.distance_to(solid.c) < float(solid.r):
			result["solid"] = {"c": solid.c, "r": solid.r, "top": float(result.h) + float(solid.top)}
			break
	for pad in grid.pads:
		var local: Vector2 = p - pad.c
		if absf(local.dot(pad.dir)) <= float(pad.length) * 0.5 and absf(local.dot(Vector2(-pad.dir.y, pad.dir.x))) <= float(pad.width) * 0.5:
			result["push"] = Vector3(pad.dir.x, 0.0, pad.dir.y) * float(pad.push)
			break
	for ring in grid.rings:
		var local: Vector2 = p - ring.c
		if absf(local.dot(ring.dir)) <= 1.5 and absf(local.dot(Vector2(-ring.dir.y, ring.dir.x))) <= float(ring.r):
			var mid := float(ring.y)
			result["ring"] = {"low": mid - float(ring.r), "high": mid + float(ring.r),
				"push": Vector3(ring.dir.x, 0.22, ring.dir.y).normalized() * float(ring.push)}
			break
	return result

## Downhill direction and steepness of the green at (x, z) (for the grid).
static func slope(h: Dictionary, x: float, z: float) -> Vector2:
	var n := normal(h, x, z)
	return Vector2(n.x, n.z)


# ------------------------------------------------------------- obstacles ---
static func _cell(p: Vector2) -> Vector2i:
	return Vector2i(floori(p.x / GRID), floori(p.y / GRID))

static func _tuning_push(key: String, fallback: float) -> float:
	var data: Variant = preload("res://game/golf/bola_golfe.gd").tuning().get("obstaculos", {})
	return float((data as Dictionary).get(key, fallback)) if data is Dictionary else fallback

## The hole's obstacles, ready for query(): solids in lookup cells, pads and
## rings with their pushes (built once per hole).
static func _grid(h: Dictionary) -> Dictionary:
	var key := "%s/%s" % [String(COURSES[_course].id), String(h.name)]
	if _grids.has(key):
		return _grids[key]
	var solids := {}
	var add := func(c: Vector2, r: float, top: float) -> void:
		var low := _cell(c - Vector2(r, r))
		var high := _cell(c + Vector2(r, r))
		for i in range(low.x, high.x + 1):
			for j in range(low.y, high.y + 1):
				var cell := Vector2i(i, j)
				if not solids.has(cell):
					solids[cell] = []
				solids[cell].append({"c": c, "r": r, "top": top})
	for rock in h.get("rocks", []):
		add.call(rock[0], float(rock[1]), float(rock[2]))
	for tree in all_trees(h):
		add.call(tree.p, 1.5 * float(tree.size), 5.6 * float(tree.size))
	var pads: Array = []
	for pad in h.get("pads", []):
		pads.append({"c": pad[0], "dir": (pad[1] as Vector2).normalized(), "length": pad[2], "width": pad[3],
			"push": _tuning_push("impulso", PAD_PUSH_DEFAULT)})
	var rings: Array = []
	for ring in h.get("rings", []):
		var c: Vector2 = ring[0]
		rings.append({"c": c, "y": height(h, c.x, c.y) + float(ring[1]), "dir": (ring[2] as Vector2).normalized(),
			"r": ring[3], "push": _tuning_push("arco", RING_PUSH_DEFAULT)})
	var grid := {"solids": solids, "pads": pads, "rings": rings}
	_grids[key] = grid
	return grid

## Every tree of the hole: the ones in its data (in the rough) and the
## ones lining it, past the rough (always the same): [{p, size, kind}].
static func all_trees(h: Dictionary) -> Array:
	var trees: Array = []
	for tree in h.get("trees", []):
		trees.append({"p": tree[0], "size": float(tree[1]), "kind": 0})
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(String(h.name))
	for i in range(1, h.path.size()):
		var a: Vector2 = h.path[i - 1]
		var b: Vector2 = h.path[i]
		var dir := (b - a).normalized()
		var side := Vector2(-dir.y, dir.x)
		var steps := int((b - a).length() / TREE_STEP)
		for s in steps:
			for sign in [-1.0, 1.0]:
				var out := float(h.corridor_half) + rng.randf_range(2.0, 12.0)
				var p: Vector2 = a + dir * (s * TREE_STEP + rng.randf_range(0.0, 7.0)) + side * float(sign) * out
				var size := rng.randf_range(0.8, 1.3)
				var kind := rng.randi() % 3
				if lie(h, p.x, p.y) != "fora":
					continue
				trees.append({"p": p, "size": size, "kind": kind})
	return trees


# ---------------------------------------------------------------- meshes ---
## sRGB tints of each ground kind (the terrain shader adds the grain).
const COLORS := {
	"tee": Color("#6aa84c"), "fairway": Color("#5fa244"), "fairway_b": Color("#54953c"),
	"rough": Color("#3f7a34"), "fora": Color("#2e5f2c"), "bunker": Color("#dcc690"),
	"green": Color("#78bf58"), "franja": Color("#66ac4a"), "lama": Color("#6b5236"), "agua": Color("#3d6f5c"),
}
## What the terrain shader blends per kind: [fine cut, sand, mud, wild]
## (spatial_env_golf_terrain.gdshader).
const SURFACES := {
	"tee": [0.55, 0.0, 0.0, 0.0], "fairway": [0.45, 0.0, 0.0, 0.0], "fairway_b": [0.45, 0.0, 0.0, 0.0],
	"rough": [0.0, 0.0, 0.0, 0.0], "fora": [0.0, 0.0, 0.0, 1.0], "bunker": [0.0, 1.0, 0.0, 0.0],
	"green": [1.0, 0.0, 0.0, 0.0], "franja": [0.7, 0.0, 0.0, 0.0], "lama": [0.0, 0.0, 1.0, 0.0], "agua": [0.0, 0.0, 0.7, 0.0],
}
const ORLA_COLORS := {"fora": Color("#8f9a5a"), "rough": Color("#4d8238")}

static func _color(kind: String) -> Color:
	if theme() == "orla" and ORLA_COLORS.has(kind):
		return ORLA_COLORS[kind]
	return COLORS.get(kind, COLORS.rough)

## Builds hole [param index] under [param parent]: ground, water, trees and
## rocks, grass tufts, the out-of-bounds line, obstacles, tee markers, the
## flag and the surroundings. Returns the node.
static func build(parent: Node3D, index: int) -> Node3D:
	var h := hole(index)
	var root := Node3D.new()
	root.name = "Buraco%d" % (index + 1)
	parent.add_child(root)
	root.add_child(_ground(h))
	_water(root, h)
	_trees(root, h)
	_rocks(root, h)
	_tufts(root, h)
	_boundary(root, h)
	_pads(root, h)
	_rings(root, h)
	_tee_markers(root, h)
	_flag(root, h)
	if theme() == "orla":
		_beach(root, h)
	else:
		_city(root, h)
	_hills(root, h)
	return root

static func _bounds(h: Dictionary) -> Rect2:
	var rect := Rect2(h.path[0], Vector2.ZERO)
	for p in h.path:
		rect = rect.expand(p)
	return rect.grow(float(h.corridor_half) + MARGIN)

## What a ground vertex shows: the lie, plus the mowing stripes and the
## fringe around the green.
static func _look_kind(h: Dictionary, x: float, z: float, total: float) -> String:
	var kind := lie(h, x, z)
	if kind == "fairway":
		# Mowing stripes across the fairway, every 12 m along it.
		return "fairway" if int(float(along(h, x, z).t) * total / 12.0) % 2 == 0 else "fairway_b"
	if kind in ["rough", "fairway"] and Vector2(x, z).distance_to(h.path[h.path.size() - 1]) <= float(h.green_radius) + FRINGE:
		return "franja"
	return kind

static func _ground(h: Dictionary) -> MeshInstance3D:
	var rect := _bounds(h)
	var nx := int(rect.size.x / CELL) + 1
	var nz := int(rect.size.y / CELL) + 1
	var points := PackedVector3Array()
	var colors := PackedColorArray()
	var codes := PackedVector2Array()
	var codes2 := PackedVector2Array()
	var total := length(h)
	for j in nz + 1:
		for i in nx + 1:
			var x := rect.position.x + i * CELL
			var z := rect.position.y + j * CELL
			points.append(Vector3(x, height(h, x, z), z))
			var kind := _look_kind(h, x, z, total)
			var surface: Array = SURFACES.get(kind, SURFACES.rough)
			var tint := _color(kind)
			tint.a = float(surface[3])
			colors.append(tint)
			codes.append(Vector2(float(surface[0]), float(surface[1])))
			codes2.append(Vector2(float(surface[2]), 0.0))
	var indices := PackedInt32Array()
	for j in nz:
		for i in nx:
			var a := j * (nx + 1) + i
			# Clockwise seen from above: the face up is the front one.
			indices.append_array([a, a + 1, a + nx + 1, a + 1, a + nx + 2, a + nx + 1])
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
	arrays[Mesh.ARRAY_TEX_UV] = codes
	arrays[Mesh.ARRAY_TEX_UV2] = codes2
	arrays[Mesh.ARRAY_INDEX] = indices
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	var node := MeshInstance3D.new()
	node.name = "Gramado"
	node.mesh = mesh
	var material := ShaderMaterial.new()
	material.shader = TERRAIN_SHADER
	material.set_shader_parameter("detail", _noise_texture())
	for pair in [["grass", "grama"], ["ground", "terra"], ["sand", "areia"], ["mud", "lama"]]:
		material.set_shader_parameter(pair[0] + "_color", load(TEX + pair[1] + "_cor.jpg"))
		material.set_shader_parameter(pair[0] + "_normal", load(TEX + pair[1] + "_normal.jpg"))
	node.material_override = material
	return node

static var _photos := {}

## A material from a CC0 photo set (game/golf/texturas/: albedo, normal,
## roughness), mapped from the world so any shape takes it without seams.
static func _textured(name: String, scale: float, tint := Color.WHITE) -> StandardMaterial3D:
	var key := "%s/%.2f/%s" % [name, scale, tint.to_html()]
	if _photos.has(key):
		return _photos[key]
	var m := StandardMaterial3D.new()
	m.albedo_texture = load(TEX + name + "_cor.jpg")
	m.albedo_color = tint
	m.normal_enabled = true
	m.normal_texture = load(TEX + name + "_normal.jpg")
	m.roughness_texture = load(TEX + name + "_aspereza.jpg")
	m.uv1_triplanar = true
	m.uv1_world_triplanar = true
	m.uv1_scale = Vector3.ONE * scale
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	_photos[key] = m
	return m

static var _noise: NoiseTexture2D

## A tileable grain shared by the ground and the water.
static func _noise_texture() -> NoiseTexture2D:
	if _noise == null:
		var noise := FastNoiseLite.new()
		noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
		noise.frequency = 0.02
		noise.fractal_octaves = 4
		_noise = NoiseTexture2D.new()
		_noise.width = 256
		_noise.height = 256
		_noise.seamless = true
		_noise.generate_mipmaps = true
		_noise.noise = noise
	return _noise

static func _water(root: Node3D, h: Dictionary) -> void:
	var lakes := _lakes(h)
	for k in lakes.size():
		var c: Vector2 = lakes[k][0]
		var r: Vector2 = lakes[k][1]
		var disc := CylinderMesh.new()
		disc.top_radius = 1.0
		disc.bottom_radius = 1.0
		disc.height = 0.05
		disc.radial_segments = 64
		var mesh := MeshInstance3D.new()
		mesh.name = "Lago%d" % k
		mesh.mesh = disc
		mesh.scale = Vector3(r.x, 1.0, r.y)
		mesh.position = Vector3(c.x, water_level(h, k), c.y)
		var material := ShaderMaterial.new()
		material.shader = WATER_SHADER
		material.set_shader_parameter("detail", _noise_texture())
		material.set_shader_parameter("deep", Color("#1f6f8f") if theme() == "orla" else Color("#245f74"))
		mesh.material_override = material
		mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(mesh)

static func _flat(tone: String, rough := 0.9) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(tone)
	m.roughness = rough
	return m

## Trees: round ones, pines and (by the sea) palms; solid for the ball.
static func _trees(root: Node3D, h: Dictionary) -> void:
	var trunk := _textured("casca", 0.9)
	# Leafy crowns: the leaf photo, tinted per tree.
	var leaves := [_textured("grama", 0.35, Color("#7fae6a")), _textured("grama", 0.35, Color("#8fbf6f")), _textured("grama", 0.35, Color("#6a9a5c"))]
	var pine := _textured("grama", 0.5, Color("#557a5c"))
	var palm := _textured("grama", 0.6, Color("#a3c77a"))
	var palm_trunk := _textured("casca", 1.2, Color("#d6c2a0"))
	var orla := theme() == "orla"
	for tree in all_trees(h):
		var p: Vector2 = tree.p
		var node := Node3D.new()
		node.position = Vector3(p.x, height(h, p.x, p.y), p.y)
		node.scale = Vector3.ONE * float(tree.size)
		node.rotation.y = fmod(p.x * 1.7 + p.y, TAU)
		var kind := int(tree.kind)
		if orla and kind != 1:
			_palm(node, palm_trunk, palm)
		elif kind == 1:
			_cylinder(node, trunk, 0.2, 0.28, 1.6, 0.8)
			for k in 3:
				var cone := MeshInstance3D.new()
				var shape := CylinderMesh.new()
				shape.top_radius = 0.0
				shape.bottom_radius = 2.0 - k * 0.5
				shape.height = 2.4
				cone.mesh = shape
				cone.position.y = 2.6 + k * 1.3
				cone.material_override = pine
				node.add_child(cone)
		else:
			_cylinder(node, trunk, 0.22, 0.3, 2.4, 1.2)
			for k in 3:
				var crown := MeshInstance3D.new()
				var sphere := SphereMesh.new()
				sphere.radius = 1.6 - k * 0.3
				sphere.height = sphere.radius * 1.7
				sphere.radial_segments = 16
				sphere.rings = 8
				crown.mesh = sphere
				crown.position = Vector3(0.5 * cos(k * 2.1), 3.0 + k * 1.1, 0.5 * sin(k * 2.1))
				crown.material_override = leaves[(k + int(p.x)) % leaves.size()]
				node.add_child(crown)
		root.add_child(node)

static func _cylinder(parent: Node3D, material: Material, top: float, bottom: float, tall: float, y: float) -> MeshInstance3D:
	var mesh := MeshInstance3D.new()
	var shape := CylinderMesh.new()
	shape.top_radius = top
	shape.bottom_radius = bottom
	shape.height = tall
	shape.radial_segments = 8
	mesh.mesh = shape
	mesh.position.y = y
	mesh.material_override = material
	parent.add_child(mesh)
	return mesh

static func _palm(node: Node3D, trunk: Material, leaf: Material) -> void:
	# A leaning trunk of a few pieces, a crown of long leaves.
	var top := Vector3.ZERO
	for k in 4:
		var piece := _cylinder(node, trunk, 0.17, 0.22, 1.4, 0.0)
		piece.position = top + Vector3(0.12 * k, 0.7, 0)
		piece.rotation.z = -0.08 * k
		top += Vector3(0.18 * k * 0.5, 1.35, 0)
	for k in 7:
		var blade := MeshInstance3D.new()
		var box := BoxMesh.new()
		box.size = Vector3(0.5, 0.06, 2.6)
		blade.mesh = box
		blade.material_override = leaf
		var angle := k * TAU / 7.0
		blade.position = top + Vector3(sin(angle), -0.2, cos(angle)) * 1.1
		blade.rotation = Vector3(0.45, angle, 0)
		node.add_child(blade)

static func _rocks(root: Node3D, h: Dictionary) -> void:
	var stone := _textured("pedra", 0.35)
	var dark := _textured("pedra", 0.5, Color("#cfcac2"))
	for rock in h.get("rocks", []):
		var c: Vector2 = rock[0]
		var r := float(rock[1])
		var tall := float(rock[2])
		var node := Node3D.new()
		node.position = Vector3(c.x, height(h, c.x, c.y) - 0.3, c.y)
		for k in 3:
			var piece := MeshInstance3D.new()
			var sphere := SphereMesh.new()
			sphere.radius = r * (1.0 - k * 0.22)
			sphere.height = tall * (1.5 - k * 0.3)
			sphere.radial_segments = 10
			sphere.rings = 6
			piece.mesh = sphere
			piece.position = Vector3(0.35 * r * cos(k * 2.3), sphere.height * 0.4, 0.35 * r * sin(k * 2.3))
			piece.rotation.y = k * 1.1
			piece.material_override = stone if k % 2 == 0 else dark
			node.add_child(piece)
		root.add_child(node)

## Tufts of tall grass (and a few flowers) on the rough and past it.
static func _tufts(root: Node3D, h: Dictionary) -> void:
	var rect := _bounds(h)
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(String(h.name) + "tufos")
	var blade := _clump_mesh()
	var grass := MultiMesh.new()
	grass.transform_format = MultiMesh.TRANSFORM_3D
	grass.use_custom_data = true
	grass.mesh = blade
	var spots: Array = []
	var flowers: Array = []
	var wanted := int(rect.get_area() / 7.0)
	for k in wanted:
		var x := rng.randf_range(rect.position.x, rect.end.x)
		var z := rng.randf_range(rect.position.y, rect.end.y)
		var kind := lie(h, x, z)
		# Mostly on the rough; thinner past it, where they would only speckle.
		if kind != "rough" and not (kind == "fora" and rng.randf() < 0.25):
			continue
		var size := rng.randf_range(0.7, 1.4)
		var t := Transform3D(Basis(Vector3.UP, rng.randf_range(0, TAU)).scaled(Vector3(size, size * rng.randf_range(0.8, 1.5), size)), Vector3(x, height(h, x, z) - 0.02, z))
		spots.append([t, _color(kind).lightened(rng.randf_range(0.0, 0.15))])
		if kind == "fora" and rng.randf() < 0.12:
			flowers.append(Vector3(x, height(h, x, z) + 0.3, z))
	grass.instance_count = spots.size()
	for k in spots.size():
		grass.set_instance_transform(k, spots[k][0])
		grass.set_instance_custom_data(k, spots[k][1])
	var node := MultiMeshInstance3D.new()
	node.name = "Tufos"
	node.multimesh = grass
	var material := ShaderMaterial.new()
	material.shader = GRASS_SHADER
	node.material_override = material
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(node)
	var petal := SphereMesh.new()
	petal.radius = 0.12
	petal.height = 0.2
	petal.radial_segments = 6
	petal.rings = 3
	var bloom := MultiMesh.new()
	bloom.transform_format = MultiMesh.TRANSFORM_3D
	bloom.use_colors = true
	bloom.mesh = petal
	bloom.instance_count = flowers.size()
	var tones := [Color("#f2d24b"), Color("#f08aa0"), Color("#f4f1e8"), Color("#b98ae0")]
	for k in flowers.size():
		bloom.set_instance_transform(k, Transform3D(Basis(), flowers[k]))
		bloom.set_instance_color(k, tones[k % tones.size()])
	var flower_node := MultiMeshInstance3D.new()
	flower_node.multimesh = bloom
	var petals := StandardMaterial3D.new()
	petals.vertex_color_use_as_albedo = true
	petals.vertex_color_is_srgb = true
	flower_node.material_override = petals
	root.add_child(flower_node)

static var _clump: ArrayMesh

## A clump of grass: a few thin, slightly bent blades around a centre (UV.y
## runs 0 at the root to 1 at the tip, for the wind shader).
static func _clump_mesh() -> ArrayMesh:
	if _clump != null:
		return _clump
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rng := RandomNumberGenerator.new()
	rng.seed = 17
	for k in 9:
		var angle := k * TAU / 9.0 + rng.randf_range(-0.3, 0.3)
		var out := Vector3(cos(angle), 0, sin(angle))
		var across := Vector3(-out.z, 0, out.x)
		var root := out * rng.randf_range(0.0, 0.08)
		var tall := rng.randf_range(0.22, 0.42)
		var lean := out * rng.randf_range(0.04, 0.12)
		var wide := 0.025
		var a := root - across * wide
		var b := root + across * wide
		var c := root + lean + Vector3.UP * tall
		for v in [[a, 0.0], [c, 1.0], [b, 0.0]]:
			st.set_uv(Vector2(0.5, v[1]))
			st.set_normal((across.cross(Vector3.UP) * -1.0 + Vector3.UP).normalized())
			st.add_vertex(v[0])
	_clump = st.commit()
	return _clump

## The edge of play: white stakes every few meters along the rough's edge
## and a low hedge just past them.
static func _boundary(root: Node3D, h: Dictionary) -> void:
	var stake := CylinderMesh.new()
	stake.top_radius = 0.05
	stake.bottom_radius = 0.06
	stake.height = 1.0
	stake.radial_segments = 6
	var hedge := BoxMesh.new()
	hedge.size = Vector3(1.0, 0.9, 1.0)
	var stakes: Array = []
	var bushes: Array = []
	var half := float(h.corridor_half)
	for i in range(1, h.path.size()):
		var a: Vector2 = h.path[i - 1]
		var b: Vector2 = h.path[i]
		var dir := (b - a).normalized()
		var side := Vector2(-dir.y, dir.x)
		var steps := int((b - a).length() / STAKE_STEP) + 1
		for s in steps:
			for sign in [-1.0, 1.0]:
				var p: Vector2 = a + dir * (s * STAKE_STEP) + side * float(sign) * (half + 0.4)
				# Only where this really is the edge (not inside another leg).
				if lie(h, p.x, p.y) != "fora" or float(along(h, p.x, p.y).d) > half + 2.0:
					continue
				stakes.append(Vector3(p.x, height(h, p.x, p.y) + 0.5, p.y))
				var q: Vector2 = p + side * float(sign) * 1.6
				bushes.append(Transform3D(Basis(Vector3.UP, atan2(dir.x, dir.y)).scaled(Vector3(1.4, 1.0, STAKE_STEP * 0.95)), Vector3(q.x, height(h, q.x, q.y) + 0.35, q.y)))
	var stake_mm := MultiMesh.new()
	stake_mm.transform_format = MultiMesh.TRANSFORM_3D
	stake_mm.mesh = stake
	stake_mm.instance_count = stakes.size()
	for k in stakes.size():
		stake_mm.set_instance_transform(k, Transform3D(Basis(), stakes[k]))
	var stake_node := MultiMeshInstance3D.new()
	stake_node.name = "Estacas"
	stake_node.multimesh = stake_mm
	stake_node.material_override = _flat("#f4f2ea", 0.6)
	root.add_child(stake_node)
	var hedge_mm := MultiMesh.new()
	hedge_mm.transform_format = MultiMesh.TRANSFORM_3D
	hedge_mm.mesh = hedge
	hedge_mm.instance_count = bushes.size()
	for k in bushes.size():
		hedge_mm.set_instance_transform(k, bushes[k])
	var hedge_node := MultiMeshInstance3D.new()
	hedge_node.name = "CercaViva"
	hedge_node.multimesh = hedge_mm
	hedge_node.material_override = _flat("#2c5a2e" if theme() == "morro" else "#6f7d45")
	root.add_child(hedge_node)

## Boost strips: yellow chevrons on the ground pointing along the push.
static func _pads(root: Node3D, h: Dictionary) -> void:
	var glow := StandardMaterial3D.new()
	glow.albedo_color = Color("#ffd23f")
	glow.emission_enabled = true
	glow.emission = Color("#ffb21f")
	glow.emission_energy_multiplier = 0.6
	var base := _flat("#3b4152", 0.8)
	for pad in h.get("pads", []):
		var c: Vector2 = pad[0]
		var dir: Vector2 = (pad[1] as Vector2).normalized()
		var long := float(pad[2])
		var wide := float(pad[3])
		var node := Node3D.new()
		node.position = Vector3(c.x, height(h, c.x, c.y) + 0.03, c.y)
		node.rotation.y = atan2(-dir.x, -dir.y)
		var plate := MeshInstance3D.new()
		var box := BoxMesh.new()
		box.size = Vector3(wide, 0.04, long)
		plate.mesh = box
		plate.material_override = base
		node.add_child(plate)
		var arrows := int(long / 3.0)
		for k in arrows:
			for sign in [-1.0, 1.0]:
				var bar := MeshInstance3D.new()
				var piece := BoxMesh.new()
				piece.size = Vector3(wide * 0.42, 0.05, 0.45)
				bar.mesh = piece
				bar.material_override = glow
				bar.position = Vector3(sign * wide * 0.18, 0.03, long * 0.5 - 1.5 - k * 3.0 + wide * 0.12)
				bar.rotation.y = -sign * 0.55
				node.add_child(bar)
		# Each strip follows the ground's height along it.
		node.position.y = height(h, c.x, c.y) + 0.03
		root.add_child(node)

## Wind arches: two posts and a hoop, with a soft glow inside it.
static func _rings(root: Node3D, h: Dictionary) -> void:
	var metal := _flat("#d9dde6", 0.35)
	var veil := StandardMaterial3D.new()
	veil.albedo_color = Color(0.65, 0.95, 1.0, 0.18)
	veil.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	veil.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	veil.cull_mode = BaseMaterial3D.CULL_DISABLED
	for ring in h.get("rings", []):
		var c: Vector2 = ring[0]
		var lift := float(ring[1])
		var dir: Vector2 = (ring[2] as Vector2).normalized()
		var r := float(ring[3])
		var ground := height(h, c.x, c.y)
		var node := Node3D.new()
		node.position = Vector3(c.x, ground, c.y)
		node.rotation.y = atan2(-dir.x, -dir.y)
		var hoop := MeshInstance3D.new()
		var torus := TorusMesh.new()
		torus.inner_radius = r - 0.35
		torus.outer_radius = r
		torus.rings = 48
		hoop.mesh = torus
		hoop.rotation.x = PI / 2.0
		hoop.position.y = lift
		hoop.material_override = metal
		node.add_child(hoop)
		var disc := MeshInstance3D.new()
		var fill := CylinderMesh.new()
		fill.top_radius = r - 0.35
		fill.bottom_radius = r - 0.35
		fill.height = 0.02
		disc.mesh = fill
		disc.rotation.x = PI / 2.0
		disc.position.y = lift
		disc.material_override = veil
		node.add_child(disc)
		for sign in [-1.0, 1.0]:
			var post := _cylinder(node, metal, 0.12, 0.15, lift, lift * 0.5)
			post.position.x = sign * r
		root.add_child(node)

static func _tee_markers(root: Node3D, h: Dictionary) -> void:
	var t := tee(h)
	var forward := Vector3((h.path[1] as Vector2).x - t.x, 0, (h.path[1] as Vector2).y - t.z).normalized()
	var right := forward.cross(Vector3.UP)
	var m := _flat("#ffd23f", 0.5)
	for sign in [-1.0, 1.0]:
		var marker := MeshInstance3D.new()
		var block := BoxMesh.new()
		block.size = Vector3(0.35, 0.3, 0.35)
		marker.mesh = block
		marker.position = t + right * sign * 2.8 + Vector3.UP * 0.15
		marker.material_override = m
		root.add_child(marker)

## The flag: a tall pole and cloth, a light column above the cup and a
## "BURACO" sign that shows through everything, so it reads from the tee.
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
	cup.material_override = _flat("#141414")
	flag.add_child(cup)
	var pole := _cylinder(flag, _flat("#f4f4f0", 0.4), 0.045, 0.045, 3.6, 1.8)
	pole.name = "Mastro"
	var cloth := MeshInstance3D.new()
	var quad := QuadMesh.new()
	quad.size = Vector2(1.4, 0.85)
	cloth.mesh = quad
	cloth.position = Vector3(0.7, 3.15, 0)
	var red := StandardMaterial3D.new()
	red.albedo_color = Color("#ff5a4f")
	red.emission_enabled = true
	red.emission = Color("#ff5a4f")
	red.emission_energy_multiplier = 0.35
	red.cull_mode = BaseMaterial3D.CULL_DISABLED
	cloth.material_override = red
	cloth.name = "Pano"
	flag.add_child(cloth)
	var beam := MeshInstance3D.new()
	var column := CylinderMesh.new()
	column.top_radius = 0.6
	column.bottom_radius = 0.25
	column.height = 26.0
	column.radial_segments = 12
	beam.mesh = column
	beam.position.y = 16.0
	var light := StandardMaterial3D.new()
	light.albedo_color = Color(1.0, 0.86, 0.35, 0.16)
	light.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	light.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	light.cull_mode = BaseMaterial3D.CULL_DISABLED
	beam.material_override = light
	beam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	beam.name = "Facho"
	flag.add_child(beam)
	var sign := Label3D.new()
	sign.name = "Placa"
	sign.text = "▼ BURACO"
	sign.font = VISUAL.DISPLAY
	sign.font_size = 22
	sign.outline_size = 6
	sign.modulate = Color("#ffe08a")
	sign.outline_modulate = Color("#14172b")
	sign.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	sign.no_depth_test = true
	sign.fixed_size = true
	sign.pixel_size = 0.0008
	sign.position.y = 4.6
	flag.add_child(sign)

## The city below the hill: houses with roofs and windows far around.
static func _city(root: Node3D, h: Dictionary) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(String(h.name) + "cidade")
	var rect := _bounds(h)
	var centre := rect.get_center()
	var reach := rect.size.length() * 0.5 + 50.0
	var walls: Array = []
	for tone in ["#e9c27a", "#d98c6a", "#efe2c6", "#86b2c4", "#c493b4", "#e8a463", "#d6ccb2"]:
		walls.append(_flat(tone, 0.85))
	var roof := _flat("#a4533d", 0.8)
	var window := _flat("#3a4660", 0.3)
	for k in 110:
		var angle := rng.randf_range(0.0, TAU)
		var dist := reach + rng.randf_range(0.0, 150.0)
		var size := Vector3(rng.randf_range(5, 10), rng.randf_range(4, 9), rng.randf_range(5, 10))
		var house := Node3D.new()
		house.position = Vector3(centre.x + cos(angle) * dist, -10.0 + rng.randf_range(-4.0, 10.0), centre.y + sin(angle) * dist)
		house.rotation.y = rng.randf_range(0, TAU)
		var body := MeshInstance3D.new()
		var box := BoxMesh.new()
		box.size = size
		body.mesh = box
		body.position.y = size.y * 0.5
		body.material_override = walls[k % walls.size()]
		house.add_child(body)
		var top := MeshInstance3D.new()
		var prism := PrismMesh.new()
		prism.size = Vector3(size.x + 0.6, 2.2, size.z + 0.6)
		top.mesh = prism
		top.position.y = size.y + 1.1
		top.material_override = roof
		house.add_child(top)
		var pane := MeshInstance3D.new()
		var glass := BoxMesh.new()
		glass.size = Vector3(size.x * 0.6, size.y * 0.35, 0.1)
		pane.mesh = glass
		pane.position = Vector3(0, size.y * 0.55, size.z * 0.5 + 0.05)
		pane.material_override = window
		house.add_child(pane)
		root.add_child(house)

## By the sea: a wide sand beach, the open sea beyond and beach kiosks.
static func _beach(root: Node3D, h: Dictionary) -> void:
	var rect := _bounds(h)
	var centre := rect.get_center()
	var sea := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(3000, 3000)
	plane.subdivide_width = 4
	plane.subdivide_depth = 4
	sea.mesh = plane
	sea.position = Vector3(centre.x, -2.2, centre.y)
	var water := ShaderMaterial.new()
	water.shader = WATER_SHADER
	water.set_shader_parameter("detail", _noise_texture())
	water.set_shader_parameter("deep", Color("#1c6a8c"))
	sea.material_override = water
	sea.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(sea)
	var sand := MeshInstance3D.new()
	var ring := CylinderMesh.new()
	ring.top_radius = rect.size.length() * 0.5 + 40.0
	ring.bottom_radius = ring.top_radius + 30.0
	ring.height = 3.0
	ring.radial_segments = 48
	sand.mesh = ring
	sand.position = Vector3(centre.x, -2.6, centre.y)
	sand.material_override = _flat("#e6d3a3", 1.0)
	root.add_child(sand)
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(String(h.name) + "quiosques")
	var canvas := [_flat("#f2765f"), _flat("#58b6c9"), _flat("#f4d35e"), _flat("#f4f1e8")]
	var wood := _flat("#a07a52")
	for k in 26:
		var angle := rng.randf_range(0.0, TAU)
		var dist := ring.top_radius + rng.randf_range(4.0, 24.0)
		var kiosk := Node3D.new()
		kiosk.position = Vector3(centre.x + cos(angle) * dist, -1.0, centre.y + sin(angle) * dist)
		_cylinder(kiosk, wood, 0.12, 0.12, 2.6, 1.3)
		var top := MeshInstance3D.new()
		var cone := CylinderMesh.new()
		cone.top_radius = 0.0
		cone.bottom_radius = 2.2
		cone.height = 0.9
		top.mesh = cone
		top.position.y = 2.9
		top.material_override = canvas[k % canvas.size()]
		kiosk.add_child(top)
		root.add_child(kiosk)

## Low, far hills all around, so the horizon is land and not the void.
static func _hills(root: Node3D, h: Dictionary) -> void:
	var rect := _bounds(h)
	var centre := rect.get_center()
	var reach := rect.size.length() * 0.5 + (330.0 if theme() == "morro" else 420.0)
	var tones := [_flat("#4f7a48", 1.0), _flat("#5d8650", 1.0), _flat("#456c44", 1.0)] if theme() == "morro" \
		else [_flat("#6f8a5a", 1.0), _flat("#7e9563", 1.0)]
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(String(h.name) + "morros")
	for k in 18:
		var angle := k * TAU / 18.0 + rng.randf_range(-0.1, 0.1)
		if theme() == "orla" and k % 3 == 0:
			continue   # gaps open to the sea
		var hill := MeshInstance3D.new()
		var dome := SphereMesh.new()
		dome.radius = rng.randf_range(90.0, 160.0)
		dome.height = dome.radius * rng.randf_range(0.5, 0.8)
		dome.radial_segments = 16
		dome.rings = 6
		hill.mesh = dome
		hill.position = Vector3(centre.x + cos(angle) * reach, -dome.height * 0.3, centre.y + sin(angle) * reach)
		hill.material_override = tones[k % tones.size()]
		hill.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(hill)
