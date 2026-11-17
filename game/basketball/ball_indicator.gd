extends Control
## Where the ball is, drawn over the court view while the local player does
## not have it:
##  - on screen: an arrow bobbing over the ball, pointing down at it;
##  - off screen or behind the camera: an arrow on a ring around the middle
##    of the screen, pointing the way to turn, with the distance in meters.
## Both are see-through (OPACITY), so they never hide the play.
## The court calls show() each frame; placement() holds the math (testable).

const YELLOW := Color("#ffd447")
const NIGHT := Color("#1d1f2b")
## How opaque the arrows and the distance are (0..1).
const OPACITY := 0.55
## Ring around the middle of the screen the arrow rides on, as a share of
## the screen height (x, y radii), and the arrow's size (share of height).
const RING := Vector2(0.30, 0.22)
const ARROW := 0.09
## A ball this far inside the screen edges (share of height) counts as seen.
const EDGE := 0.06

var _mode := ""
var _at := Vector2.ZERO
var _direction := Vector2.ZERO
var _ball_radius := 0.0
var _distance := 0.0
var _time := 0.0

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_preset(Control.PRESET_FULL_RECT)

## Where to draw for a ball at [param local] in camera space (x right, y up,
## -z ahead), [param projected] its point on a screen of [param screen]
## pixels. Returns {"mode": "marker" | "arrow", "at": Vector2 (marker: the
## ball on screen; arrow: the arrow's tip), "direction": Vector2 (unit, screen,
## y down)}.
static func placement(screen: Vector2, local: Vector3, projected: Vector2) -> Dictionary:
	var margin := screen.y * EDGE
	var ahead := local.z < -0.05
	var inside := projected.x > margin and projected.x < screen.x - margin \
		and projected.y > margin and projected.y < screen.y - margin
	if ahead and inside:
		return {"mode": "marker", "at": projected, "direction": Vector2.DOWN}
	var direction := Vector2(local.x, -local.y)
	if not ahead:
		# Behind the camera: the arrow leans down (turn around), to the side
		# the ball is on.
		direction.y = absf(direction.y) + Vector2(local.x, local.z).length() * 0.6
	if direction.length() < 0.001:
		direction = Vector2.DOWN
	direction = direction.normalized()
	var center := screen * 0.5
	var radii := Vector2(RING.x, RING.y) * screen.y
	# The point of the ellipse along the direction.
	var scale := 1.0 / sqrt(pow(direction.x / radii.x, 2.0) + pow(direction.y / radii.y, 2.0))
	return {"mode": "arrow", "at": center + direction * scale, "direction": direction}

## Updates the indicator for the ball at [param ball] (world) seen through
## [param camera], [param distance] meters from the player; hidden when not
## [param shown].
func show_ball(camera: Camera3D, ball: Vector3, ball_radius: float, distance: float, shown: bool, delta: float) -> void:
	visible = shown and camera != null
	if not visible:
		return
	_time += delta
	var local := camera.global_transform.affine_inverse() * ball
	var projected := camera.unproject_position(ball) if local.z < 0.0 else Vector2(-1.0, -1.0)
	var spot := placement(get_viewport_rect().size, local, projected)
	_mode = spot.mode
	_at = spot.at
	_direction = spot.direction
	_distance = distance
	_ball_radius = 0.0
	if _mode == "marker":
		var edge := camera.unproject_position(ball + camera.global_basis.y * ball_radius)
		_ball_radius = maxf(projected.distance_to(edge), 6.0)
	queue_redraw()

func _draw() -> void:
	var unit := get_viewport_rect().size.y
	if _mode == "marker":
		_draw_marker(unit)
	elif _mode == "arrow":
		_draw_arrow(unit)

func _draw_marker(unit: float) -> void:
	# Just an arrow over the ball, pointing down at it, bobbing a little.
	var size := unit * ARROW * 0.5
	var bob := sin(_time * 6.0) * size * 0.2
	var tip := _at + Vector2(0, -_ball_radius - size * 0.3 + bob)
	_triangle(tip, Vector2.DOWN, size)

func _draw_arrow(unit: float) -> void:
	var size := unit * ARROW
	_triangle(_at, _direction, size)
	# The distance, small, on the middle side of the arrow.
	var font := get_theme_default_font()
	var font_size := int(size * 0.36)
	var text := "%d m" % roundi(_distance)
	var width := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
	var middle := _at - _direction * (size * 1.25 + font_size * 0.6)
	var at := middle + Vector2(-width * 0.5, font_size * 0.35)
	draw_string_outline(font, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, int(size * 0.09), Color(NIGHT, OPACITY))
	draw_string(font, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, Color(YELLOW, OPACITY))

## A see-through arrow head with its tip at [param tip] pointing along [param way].
func _triangle(tip: Vector2, way: Vector2, size: float) -> void:
	var back := tip - way * size
	var across := Vector2(-way.y, way.x) * size * 0.62
	var points := PackedVector2Array([tip, back + across, back + way * size * 0.18, back - across])
	var outline := PackedVector2Array(points)
	outline.append(tip)
	draw_colored_polygon(points, Color(YELLOW, OPACITY))
	draw_polyline(outline, Color(NIGHT, OPACITY), size * 0.08, true)
