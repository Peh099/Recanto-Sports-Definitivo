extends MeshInstance3D
## Visual vine that bends with the motion: a Verlet rope hanging from
## [member anchor], drawn as a tapered tube with a few leaves.
##
## Gameplay is unchanged: basketball.gd still swings a rigid pendulum and its
## tip is where athletes grab. The rope only follows that tip, pinned to it
## while someone hangs on and pulled by a soft spring when free, so the vine
## lags behind, bows, whips on release and wobbles before settling.
## The rope is a bit longer than the pendulum (slack) and has a loose tail
## below the grip, which is what lets it curve instead of staying straight.

const SEGMENTS := 18
const SUBSTEP := 1.0 / 120.0
const ITERATIONS := 14
## Extra length between anchor and grip, as a fraction of the pendulum length.
const SLACK := 0.025
## Loose end hanging below the grip point (meters).
const TAIL := 0.45
const GRAVITY := Vector3(0, -9.8, 0)
## Velocity kept per substep (air drag).
const DAMPING := 0.992
## Spring that pulls the grip point to the pendulum tip while nobody holds it.
const FREE_PULL := 0.18
## Weak pull of every point toward the straight anchor→tip line: keeps the
## vine from tangling and gives it a springy, plant-like stiffness.
const SHAPE_PULL := 0.012
const RADIUS_TOP := 0.065
const RADIUS_BOTTOM := 0.04
const SIDES := 7
const GREEN := Color("#86a756")
const GREEN_DARK := Color("#5f7f3c")
const LEAF := Color("#4f9a4a")
const LEAVES := [[0.22, 0.0], [0.41, 2.1], [0.58, 4.0], [0.77, 1.2], [0.9, 3.3]]

var anchor := Vector3.ZERO
var pendulum_length := 4.0
var points: PackedVector3Array
var previous: PackedVector3Array
var grip_index := 0
var _rest := 0.0
var _clock := 0.0
var _mesh := ImmediateMesh.new()


## Builds the rope hanging straight down from [param from].
func setup(from: Vector3, length: float) -> void:
	anchor = from
	pendulum_length = length
	var total := length * (1.0 + SLACK) + TAIL
	_rest = total / SEGMENTS
	grip_index = clampi(roundi(SEGMENTS * length * (1.0 + SLACK) / total), 1, SEGMENTS)
	points.resize(SEGMENTS + 1)
	previous.resize(SEGMENTS + 1)
	for i in SEGMENTS + 1:
		points[i] = from + Vector3.DOWN * _rest * i
		previous[i] = points[i]
	mesh = _mesh
	var paint := StandardMaterial3D.new()
	paint.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	paint.vertex_color_use_as_albedo = true
	paint.vertex_color_is_srgb = true
	paint.cull_mode = BaseMaterial3D.CULL_DISABLED
	material_override = paint
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_draw()


## Advances the rope. [param tip] is the pendulum tip (parent space) and
## [param held] whether an athlete is hanging from it.
func step(dt: float, tip: Vector3, held: bool) -> void:
	_clock += minf(dt, 0.1)
	while _clock >= SUBSTEP:
		_clock -= SUBSTEP
		_simulate(tip, held)
	_draw()


## Position of the grip point (where the hand holds), parent space.
func grip() -> Vector3:
	return points[grip_index]


func _simulate(tip: Vector3, held: bool) -> void:
	var dt2 := SUBSTEP * SUBSTEP
	for i in range(1, points.size()):
		var current := points[i]
		var velocity := (current - previous[i]) * DAMPING
		previous[i] = current
		points[i] = current + velocity + GRAVITY * dt2
	# Soft guidance toward the gameplay pendulum.
	if not held:
		points[grip_index] = points[grip_index].lerp(tip, FREE_PULL)
	for i in range(1, grip_index):
		var along := anchor.lerp(tip, float(i) / grip_index)
		points[i] = points[i].lerp(along, SHAPE_PULL)
	for _pass in ITERATIONS:
		points[0] = anchor
		if held:
			points[grip_index] = tip
		for i in SEGMENTS:
			var a := points[i]
			var b := points[i + 1]
			var gap := b - a
			var distance := gap.length()
			if distance < 0.0001:
				continue
			var fix := gap * ((distance - _rest) / distance)
			var a_locked := i == 0 or (held and i == grip_index)
			var b_locked := held and i + 1 == grip_index
			if a_locked and b_locked:
				continue
			elif a_locked:
				points[i + 1] = b - fix
			elif b_locked:
				points[i] = a + fix
			else:
				points[i] = a + fix * 0.5
				points[i + 1] = b - fix * 0.5
	points[0] = anchor
	if held:
		points[grip_index] = tip


func _draw() -> void:
	_mesh.clear_surfaces()
	_mesh.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
	# Ring frames by parallel transport, so the tube does not twist.
	var normal := Vector3.RIGHT
	var rings: Array = []
	for i in points.size():
		var tangent := (points[mini(i + 1, points.size() - 1)] - points[maxi(i - 1, 0)]).normalized()
		if tangent.is_zero_approx():
			tangent = Vector3.DOWN
		normal = (normal - tangent * normal.dot(tangent)).normalized()
		if normal.is_zero_approx():
			normal = tangent.cross(Vector3.FORWARD).normalized()
		var binormal := tangent.cross(normal)
		var radius := lerpf(RADIUS_TOP, RADIUS_BOTTOM, float(i) / SEGMENTS)
		if i == points.size() - 1:
			radius *= 0.5
		var ring: Array = []
		for s in SIDES:
			var a := TAU * s / SIDES
			ring.append(points[i] + (normal * cos(a) + binormal * sin(a)) * radius)
		rings.append([ring, normal, binormal, tangent])
	for i in points.size() - 1:
		var ring_a: Array = rings[i][0]
		var ring_b: Array = rings[i + 1][0]
		for s in SIDES:
			var t := (s + 1) % SIDES
			# Twisted two-tone stripes read as a woody liana.
			var tone := GREEN if (s + i) % 3 != 0 else GREEN_DARK
			var light := 0.82 + 0.18 * cos(TAU * s / SIDES - 0.6)
			_mesh.surface_set_color(Color(tone.r * light, tone.g * light, tone.b * light))
			for corner in [ring_a[s], ring_b[s], ring_b[t], ring_a[s], ring_b[t], ring_a[t]]:
				_mesh.surface_add_vertex(corner)
	# Leaves ride on the rope, so they swing and turn with it.
	for leaf in LEAVES:
		var index := clampi(roundi(float(leaf[0]) * SEGMENTS), 1, SEGMENTS - 1)
		var frame: Array = rings[index]
		var spin: float = leaf[1]
		var side: Vector3 = (frame[1] as Vector3) * cos(spin) + (frame[2] as Vector3) * sin(spin)
		var down: Vector3 = frame[3]
		var base: Vector3 = points[index] + side * 0.05
		var tip_point: Vector3 = base + side * 0.32 + down * 0.12
		var width: Vector3 = side.cross(down).normalized() * 0.09
		var middle: Vector3 = base.lerp(tip_point, 0.45)
		_mesh.surface_set_color(LEAF)
		for corner in [base, middle + width, tip_point, base, tip_point, middle - width]:
			_mesh.surface_add_vertex(corner)
	_mesh.surface_end()
