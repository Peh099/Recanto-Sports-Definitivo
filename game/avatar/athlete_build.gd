extends RefCounted
## The athlete's build: turns the sculpted chibi body into an athletic cartoon
## one (longer legs, broader chest and shoulders, slimmer head with the eyes
## near its middle, smaller feet) while the sculpt, the clothes and the rig
## stay the same files.
##
## Everything is a smooth map of the sculpt's rest space (skeleton units,
## x across, y up, z forward). arm_lengthen.gd bakes it into every skinned
## mesh and into the joints, so skin, clothes, hair, hats and beards move
## together and keep fitting each other. The map only moves points: UVs (the
## rest position the shaders read) are untouched.
##
## The project setting recanto/avatar/porte_atletico blends it in (0 = the
## chibi sculpt, 1 = the athletic build).

const SETTING := "recanto/avatar/porte_atletico"

## Vertical stretch along the body: [rest height, local stretch], linear
## between entries. The feet, the knees' creases and the neck keep their size.
const STRETCH := [[0.0, 1.0], [0.07, 1.0], [0.095, 1.46], [0.205, 1.46], [0.225, 1.3],
	[0.245, 1.46], [0.345, 1.46], [0.385, 1.05], [0.45, 1.05], [0.48, 1.14], [0.56, 1.14], [0.59, 1.0], [1.4, 1.0]]
## Width (x) and depth (z) of the trunk by rest height: [height, x, z].
const TRUNK := [[0.0, 1.0, 1.0], [0.34, 1.0, 1.0], [0.40, 1.0, 1.0], [0.47, 1.0, 1.0], [0.54, 1.19, 1.08],
	[0.60, 1.24, 1.10], [0.625, 1.15, 1.08], [0.66, 1.0, 1.0], [1.4, 1.0, 1.0]]
## Thickness of the legs about their own axis by rest height.
const LEG := [[0.0, 1.0], [0.075, 1.0], [0.10, 1.02], [0.165, 1.16], [0.225, 1.04], [0.29, 1.10], [0.335, 1.04], [0.36, 1.0], [1.4, 1.0]]
## Feet about the ankle, across and along.
const FOOT := 0.90
const FOOT_TOP := 0.075
## Head (rest space, about the head joint's axis): width by rest height and
## depth, and the height map that shortens the crown over the eyes.
const HEAD_WIDTH := [[0.0, 1.0], [0.63, 1.0], [0.70, 0.97], [0.80, 0.90], [0.95, 0.86], [1.4, 0.86]]
const HEAD_DEPTH := 0.92
const HEAD_STRETCH := [[0.0, 1.0], [0.64, 1.0], [0.68, 1.10], [0.78, 1.10], [0.86, 0.84], [1.0, 0.80], [1.4, 0.86]]
## Ears: how much of their size stays, sideways and in height, about the
## point where they leave the skull.
const EAR_ROOT := Vector3(0.165, 0.79, -0.01)
const EAR_OUT := 0.74
const EAR_TALL := 0.80
## Outer tops hang this much lower at the hem (skeleton units), eased out by
## HEM_TOP, so the longer trunk never shows a strip of belly over the pants.
const HEM_DROP := 0.036
const HEM_TOP := 0.50
const HEM_LOW := 0.42
## The tank top's straps were sculpted standing off the shoulder, hidden by the
## big chin: they settle this much onto the skin (skeleton units), eased in
## between these rest heights.
const STRAP_DROP := 0.009
## The shoulder rounds away in front and behind: the straps settle this much
## more there (full at STRAP_REACH from the shoulder's ridge, STRAP_RIDGE).
const STRAP_ROUND := 0.006
const STRAP_RIDGE := 0.02
const STRAP_REACH := 0.035
const STRAP_LOW := 0.605
const STRAP_TOP := 0.645
## Lower edge of the hoodie's neck ribbing in front: rest height at the middle
## and how fast it climbs sideways (per squared metre of x), following the neck.
const RIB_LOW := 0.651
const RIB_CURVE := 6.0
const RIB_RAMP := 0.015
## Joints the maps hang from (sculpt rest, skeleton units).
const HEAD_JOINT := Vector3(0.0, 0.625, 0.034)
const SHOULDER := Vector3(0.115, 0.598, 0.022)
const TRUNK_Z := 0.03
## Right arm of the sculpt and its thickness along the way from the shoulder
## (0) over the elbow (1) to the wrist (2): deltoid, biceps, forearm, wrist.
const ELBOW := Vector3(0.27, 0.502, 0.024)
const WRIST := Vector3(0.361, 0.416, 0.066)
const ARM := [[0.0, 1.0], [0.12, 1.14], [0.45, 1.16], [0.85, 1.0], [1.0, 1.0], [1.3, 1.16], [1.8, 0.96], [2.0, 1.0], [3.0, 1.0]]
## Centre line of a leg: [rest height, x, z].
const LEG_LINE := [[0.0, 0.106, 0.008], [0.075, 0.106, 0.008], [0.225, 0.083, 0.029], [0.365, 0.055, 0.042], [1.4, 0.055, 0.042]]

const ARM_BONES := ["UpperArm", "UpperArmTwist", "ShoulderSupport", "Forearm", "ForearmTwist",
	"ElbowBlend", "Hand", "WristBlend", "Fingers1", "Fingers2", "Thumb"]
const STEPS := 560
const TOP := 1.4

static var _body_heights := PackedFloat32Array()
static var _head_heights := PackedFloat32Array()

## How much of the athletic build is on (0..1).
static func amount() -> float:
	return clampf(float(ProjectSettings.get_setting(SETTING, 1.0)), 0.0, 1.0)

## Length of the legs relative to the sculpt (hip to ankle).
static func leg_scale() -> float:
	var grown := _height(_body_table(), 0.365) - _height(_body_table(), 0.075)
	return lerpf(1.0, grown / 0.29, amount())

## Which map a bone's skin follows: "head", "arm.L", "arm.R" or "body".
static func region(bone_name: String) -> String:
	if bone_name == "Head":
		return "head"
	for side in [".L", ".R"]:
		if bone_name.ends_with(side) and bone_name.trim_suffix(side) in ARM_BONES:
			return "arm" + side
	return "body"

## Displacement of the rest point [param from] (skeleton space) for skin that
## follows [param where] (see region()), at [param weight] of the build.
static func shift(where: String, from: Vector3, weight := 1.0) -> Vector3:
	var p := from
	match where:
		"arm.L":
			return _arm_shift(p * Vector3(-1, 1, 1)) * Vector3(-1, 1, 1) * weight
		"arm.R":
			return _arm_shift(p) * weight
		"head":
			var lift := _height(_body_table(), HEAD_JOINT.y) - HEAD_JOINT.y
			var ear := smoothstep(0.150, 0.185, absf(p.x)) * smoothstep(0.66, 0.70, p.y) * (1.0 - smoothstep(0.86, 0.90, p.y))
			p.x = lerpf(p.x, signf(p.x) * (EAR_ROOT.x + (absf(p.x) - EAR_ROOT.x) * EAR_OUT), ear)
			p.y = lerpf(p.y, EAR_ROOT.y + (p.y - EAR_ROOT.y) * EAR_TALL, ear)
			var moved := Vector3(p.x * _sample(HEAD_WIDTH, p.y, 1),
				_height(_head_table(), p.y) + lift,
				HEAD_JOINT.z + (p.z - HEAD_JOINT.z) * lerpf(1.0, HEAD_DEPTH, smoothstep(0.64, 0.75, p.y)))
			return (moved - from) * weight
	return _body_shift(p) * weight

## Extra drop of an outer top's cloth at rest height [param y].
static func hem_drop(y: float) -> float:
	return -HEM_DROP * (1.0 - smoothstep(HEM_LOW, HEM_TOP, y)) * amount()

## Drop of the tank top's straps at the rest point [param p].
static func strap_drop(p: Vector3) -> float:
	var rounding := STRAP_ROUND * clampf(absf(p.z - STRAP_RIDGE) / STRAP_REACH, 0.0, 1.0)
	return -(STRAP_DROP + rounding) * smoothstep(STRAP_LOW, STRAP_TOP, p.y) * amount()

## Most of the ribbing color the hoodie's front may show at the rest point
## [param p] (spatial_item_panels draws the edge at 0.5): a collar, not a bib.
static func rib_limit(p: Vector3) -> float:
	if amount() <= 0.0 or p.z < 0.03 or p.y < 0.55 or absf(p.x) > 0.09:
		return 1.0
	return clampf(0.5 + (p.y - RIB_LOW - RIB_CURVE * p.x * p.x) / RIB_RAMP, 0.0, 1.0)

## Where the rest point [param p] of the right arm lies along it: 0 at the
## shoulder, 1 at the elbow, 2 at the wrist, more past it.
static func along_arm(p: Vector3) -> float:
	var upper := ELBOW - SHOULDER
	var lower := WRIST - ELBOW
	var u := (p - SHOULDER).dot(upper) / upper.length_squared()
	var l := (p - ELBOW).dot(lower) / lower.length_squared()
	var off_upper := p.distance_to(SHOULDER + upper * clampf(u, 0.0, 1.0))
	var off_lower := p.distance_to(ELBOW + lower * clampf(l, 0.0, 1.0))
	return 1.0 + maxf(l, 0.0) if off_lower < off_upper else clampf(u, 0.0, 1.0)

## The arm rides on the shoulder, its muscles filled out about its own axis.
static func _arm_shift(p: Vector3) -> Vector3:
	var ride := _body_shift(SHOULDER)
	var on_upper := Geometry3D.get_closest_point_to_segment(p, SHOULDER, ELBOW)
	var on_lower := Geometry3D.get_closest_point_to_segment(p, ELBOW, WRIST)
	var near := on_upper
	var along := SHOULDER.distance_to(on_upper) / SHOULDER.distance_to(ELBOW)
	if p.distance_squared_to(on_lower) < p.distance_squared_to(on_upper):
		near = on_lower
		along = 1.0 + ELBOW.distance_to(on_lower) / ELBOW.distance_to(WRIST)
	return ride + (p - near) * (_sample(ARM, along, 1) - 1.0)

static func _body_shift(p: Vector3) -> Vector3:
	var side := signf(p.x)
	var moved := Vector3(p.x * _sample(TRUNK, p.y, 1), _height(_body_table(), p.y),
		TRUNK_Z + (p.z - TRUNK_Z) * _sample(TRUNK, p.y, 2))
	if p.y < 0.36:
		var x := side * _sample(LEG_LINE, p.y, 1)
		var z := _sample(LEG_LINE, p.y, 2)
		var thick := _sample(LEG, p.y, 1) * lerpf(FOOT, 1.0, smoothstep(FOOT_TOP - 0.02, FOOT_TOP + 0.03, p.y))
		# Between the thighs the two legs meet: fade so the middle never tears.
		var own := smoothstep(0.0, 0.03, absf(p.x))
		moved.x += (p.x - x) * (thick - 1.0) * own
		moved.z += (p.z - z) * (thick - 1.0)
	return moved - p

static func _sample(table: Array, at: float, column: int) -> float:
	for i in range(1, table.size()):
		if at <= table[i][0]:
			var from: Array = table[i - 1]
			var to: Array = table[i]
			return lerpf(from[column], to[column], smoothstep(0.0, 1.0, clampf((at - from[0]) / (to[0] - from[0]), 0.0, 1.0)))
	return table[-1][column]

static func _integrate(table: Array) -> PackedFloat32Array:
	var out := PackedFloat32Array([0.0])
	var step := TOP / STEPS
	for i in STEPS:
		out.append(out[i] + _sample(table, (i + 0.5) * step, 1) * step)
	return out

static func _height(table: PackedFloat32Array, y: float) -> float:
	if y <= 0.0:
		return y
	var at := y / TOP * STEPS
	var i := mini(floori(at), STEPS - 1)
	return lerpf(table[i], table[i + 1], at - i)

static func _body_table() -> PackedFloat32Array:
	if _body_heights.is_empty():
		_body_heights = _integrate(STRETCH)
	return _body_heights

static func _head_table() -> PackedFloat32Array:
	if _head_heights.is_empty():
		_head_heights = _integrate(HEAD_STRETCH)
	return _head_heights
