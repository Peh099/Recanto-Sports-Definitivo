extends Node3D
## Futebol Caos, what it looks like (game/soccer/caos_futebol.gd has the
## rules): the power boxes on the pitch, a burned athlete gone black and
## smoking, the ice around a frozen ball, the fire trail of a super shot or
## the special, and a ring at the feet of whoever runs fast or dribbles.
## soccer.gd owns one of these and tells it what is happening every frame,
## on the LAN host and on the guests alike.

const VISUAL := preload("res://game/ui/recanto/recanto_theme.gd")
const CHAOS := preload("res://game/soccer/caos_futebol.gd")

## Color of each power (boxes, rings, HUD).
const COLORS := {
	"gelo": Color("#7fe3ff"),
	"fogo": Color("#ff6a2b"),
	"raio": Color("#ffd45d"),
	"ginga": Color("#c9a6ff"),
	"luvas": Color("#7ff0b6"),
	"trave": Color("#ff8fd0"),
}
const SPECIAL_COLOR := Color("#ffb3f0")
## The icon of each power (boxes on the pitch, HUD): a lightning bolt for
## speed, a snowflake for the freeze, a flame for the super shot, a ball
## with a zigzag for the dribble, a keeper's glove for the giant hands.
const ICONS := {
	"raio": preload("res://game/soccer/icones_caos/raio.svg"),
	"gelo": preload("res://game/soccer/icones_caos/gelo.svg"),
	"fogo": preload("res://game/soccer/icones_caos/fogo.svg"),
	"ginga": preload("res://game/soccer/icones_caos/ginga.svg"),
	"luvas": preload("res://game/soccer/icones_caos/luvas.svg"),
	"trave": preload("res://game/soccer/icones_caos/trave.svg"),
}
## Size of a box's icon on the pitch (m per icon pixel: 128 px ≈ 1.1 m).
const ICON_PIXEL := 0.0086
## Height of the floating icon above the grass (m).
const ICON_HEIGHT := 0.85

## Box nodes by box id.
var _boxes: Dictionary = {}
var _spin := 0.0
var _burn_paint: StandardMaterial3D
## Burned athletes' nodes -> their smoke.
var _burned: Dictionary = {}
## Burned meshes -> the material they had before.
var _before_burn: Dictionary = {}
## Athlete node -> its ring at the feet.
var _rings: Dictionary = {}
var _ice: MeshInstance3D
var _fire: CPUParticles3D
var _fire_paint: StandardMaterial3D
var _ball: Node3D

## Follows [param ball] (the match's ball mesh).
func setup(ball: Node3D) -> void:
	_ball = ball
	_burn_paint = StandardMaterial3D.new()
	_burn_paint.albedo_color = Color(0.025, 0.022, 0.022)
	_burn_paint.roughness = 1.0
	_burn_paint.emission_enabled = true
	_burn_paint.emission = Color(0.35, 0.08, 0.0)
	_burn_paint.emission_energy_multiplier = 0.12
	var shell := SphereMesh.new()
	shell.radius = 0.42
	shell.height = 0.84
	_ice = MeshInstance3D.new()
	_ice.mesh = shell
	var frost := StandardMaterial3D.new()
	frost.albedo_color = Color(0.6, 0.92, 1.0, 0.45)
	frost.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	frost.emission_enabled = true
	frost.emission = COLORS.gelo
	frost.emission_energy_multiplier = 0.8
	frost.roughness = 0.1
	_ice.material_override = frost
	_ice.visible = false
	add_child(_ice)
	_fire = CPUParticles3D.new()
	_fire.amount = 90
	_fire.lifetime = 0.45
	_fire.local_coords = false
	_fire.emitting = false
	_fire.direction = Vector3.UP
	_fire.spread = 180.0
	_fire.initial_velocity_min = 0.3
	_fire.initial_velocity_max = 1.2
	_fire.gravity = Vector3(0, 1.5, 0)
	_fire.scale_amount_min = 0.6
	_fire.scale_amount_max = 1.4
	var flame := SphereMesh.new()
	flame.radius = 0.12
	flame.height = 0.24
	flame.radial_segments = 6
	flame.rings = 3
	_fire.mesh = flame
	_fire_paint = StandardMaterial3D.new()
	_fire_paint.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_fire_paint.albedo_color = COLORS.fogo
	_fire_paint.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_fire.material_override = _fire_paint
	var fade := Gradient.new()
	fade.set_color(0, Color(1, 1, 1, 1))
	fade.set_color(1, Color(1, 1, 1, 0))
	_fire.color_ramp = fade
	add_child(_fire)

# ----------------------------------------------------------------- boxes ---
## Shows exactly the boxes in [param boxes] ({id: [power, Vector3]}).
func show_boxes(boxes: Dictionary) -> void:
	for id in _boxes.keys():
		if not boxes.has(id):
			(_boxes[id] as Node3D).queue_free()
			_boxes.erase(id)
	for id in boxes:
		if not _boxes.has(id):
			_boxes[id] = _make_box(String(boxes[id][0]))
			add_child(_boxes[id])
		(_boxes[id] as Node3D).position = boxes[id][1]

func _make_box(power: String) -> Node3D:
	var root := Node3D.new()
	# Only the power's icon, floating and always facing the camera, with a
	# soft shadow on the grass to show where it lies.
	var disc := CylinderMesh.new()
	disc.top_radius = 0.32
	disc.bottom_radius = 0.32
	disc.height = 0.01
	var shadow := MeshInstance3D.new()
	shadow.mesh = disc
	shadow.position = Vector3.UP * 0.012
	var shade := StandardMaterial3D.new()
	shade.albedo_color = Color(0, 0, 0, 0.3)
	shade.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	shade.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	shadow.material_override = shade
	root.add_child(shadow)
	var icon := Sprite3D.new()
	icon.name = "Icone"
	icon.texture = ICONS.get(power)
	icon.pixel_size = ICON_PIXEL
	icon.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	icon.shaded = false
	icon.alpha_cut = SpriteBase3D.ALPHA_CUT_DISABLED
	icon.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	icon.render_priority = 1
	icon.position = Vector3.UP * ICON_HEIGHT
	root.add_child(icon)
	return root

# ------------------------------------------------------------- athletes ---
## A burned athlete is black and smokes; [param on] false brings the look back.
func set_burned(body: Node3D, on: bool) -> void:
	if on == _burned.has(body):
		return
	for mesh in body.find_children("*", "MeshInstance3D", true, false):
		var piece := mesh as MeshInstance3D
		if on:
			_before_burn[piece] = piece.material_override
			piece.material_override = _burn_paint
		elif _before_burn.has(piece):
			piece.material_override = _before_burn[piece]
			_before_burn.erase(piece)
	if on:
		var smoke := CPUParticles3D.new()
		smoke.amount = 26
		smoke.lifetime = 1.4
		smoke.position = Vector3.UP * 1.2
		smoke.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
		smoke.emission_sphere_radius = 0.35
		smoke.direction = Vector3.UP
		smoke.spread = 25.0
		smoke.gravity = Vector3(0, 1.2, 0)
		smoke.initial_velocity_min = 0.4
		smoke.initial_velocity_max = 0.9
		smoke.scale_amount_min = 0.8
		smoke.scale_amount_max = 1.8
		var puff := SphereMesh.new()
		puff.radius = 0.14
		puff.height = 0.28
		puff.radial_segments = 6
		puff.rings = 3
		smoke.mesh = puff
		var grey := StandardMaterial3D.new()
		grey.albedo_color = Color(0.25, 0.25, 0.27, 0.55)
		grey.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		grey.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		smoke.material_override = grey
		body.add_child(smoke)
		_burned[body] = smoke
	else:
		(_burned[body] as Node).queue_free()
		_burned.erase(body)

## The ring at the feet of [param body]: the color of the power running on
## it ("raio", "ginga", "fogo" armed) or none ("").
func set_ring(body: Node3D, power: String) -> void:
	var ring: MeshInstance3D = _rings.get(body)
	if ring == null:
		var torus := TorusMesh.new()
		torus.inner_radius = 0.7
		torus.outer_radius = 0.82
		ring = MeshInstance3D.new()
		ring.mesh = torus
		ring.scale = Vector3(1, 0.05, 1)
		ring.position = Vector3.UP * 0.04
		var paint := StandardMaterial3D.new()
		paint.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		ring.material_override = paint
		body.add_child(ring)
		_rings[body] = ring
	ring.visible = power != ""
	if power != "":
		(ring.material_override as StandardMaterial3D).albedo_color = COLORS.get(power, VISUAL.CREAM)

# ------------------------------------------------------------------ ball ---
## The ball as the chaos has it: [param frozen] in ice, [param fire] a
## CHAOS.FIRE_* trail.
func show_ball(frozen: bool, fire: int) -> void:
	if _ball == null:
		return
	_ice.visible = frozen
	_ice.position = _ball.position
	_fire.emitting = fire != CHAOS.FIRE_NONE
	_fire.position = _ball.position
	_fire_paint.albedo_color = SPECIAL_COLOR if fire == CHAOS.FIRE_SPECIAL else COLORS.fogo

func _process(dt: float) -> void:
	_spin += dt
	for id in _boxes:
		var box: Node3D = _boxes[id]
		var bob := sin(_spin * 3.0 + float(hash(id) % 7))
		var icon := box.get_node("Icone") as Node3D
		icon.position.y = ICON_HEIGHT + bob * 0.12
		icon.scale = Vector3.ONE * (1.0 + 0.06 * sin(_spin * 5.0))
