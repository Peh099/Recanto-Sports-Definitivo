extends RefCounted
## Models of the bar's interactive objects (bar_life.gd): jukebox, lamp cord,
## bell, order corner, cap cup and what the athletes hold.

const T := preload("res://game/billiards/table.gd")
const ROOM := preload("res://game/billiards/bar_room.gd")
const V := preload("res://game/ui/recanto/recanto_theme.gd")
const COUNTER_Y := 0.7825
const BELL := Vector3(-4.82, COUNTER_Y, 0.95)
const ORDER := Vector3(-4.86, COUNTER_Y, 2.0)
const CUP := Vector3(-4.90, COUNTER_Y, -1.9)
const CORD := Vector3(-3.4, 0, -4.75)

static func glow(node: MeshInstance3D, tint: Color, energy := 1.6) -> StandardMaterial3D:
	var mat := T.material(tint)
	mat.emission_enabled = true
	mat.emission = tint
	mat.emission_energy_multiplier = energy
	node.material_override = mat
	return mat

static func text(parent: Node3D, value: String, at: Vector3, pixels: int, tint := Color.WHITE) -> Label3D:
	var label := Label3D.new()
	label.text = value
	label.font = V.DISPLAY
	label.font_size = pixels
	label.pixel_size = 0.0016
	label.outline_size = 8
	label.modulate = tint
	label.position = at
	parent.add_child(label)
	return label

## The jukebox: {node, tubes (materials), light, label}.
static func jukebox(parent: Node3D) -> Dictionary:
	var node := Node3D.new()
	node.name = "Jukebox"
	parent.add_child(node)
	node.position = ROOM.JUKEBOX
	node.rotation.y = PI
	T.box(node, Vector3(0, 0.06, 0), Vector3(0.90, 0.12, 0.58), ROOM.DARK)
	T.box(node, Vector3(0, 0.56, 0), Vector3(0.84, 0.90, 0.52), Color("#8c2f2a"))
	T.rod(node, Vector3(0, 1.0, -0.26), Vector3(0, 1.0, 0.26), 0.42, Color("#8c2f2a"))
	T.rod(node, Vector3(0, 1.0, 0.255), Vector3(0, 1.0, 0.272), 0.31, Color("#18323a"))
	T.box(node, Vector3(0, 0.36, 0.262), Vector3(0.56, 0.42, 0.02), ROOM.DARK)
	for i in 7:
		T.box(node, Vector3(-0.24 + i * 0.08, 0.36, 0.276), Vector3(0.022, 0.40, 0.012), ROOM.BRASS)
	var tubes: Array[StandardMaterial3D] = []
	for side in [-1, 1]:
		tubes.append(glow(T.rod(node, Vector3(side * 0.37, 0.16, 0.27), Vector3(side * 0.37, 1.0, 0.27), 0.028, Color.WHITE), Color("#ff9d3c")))
	for i in 9:
		var a := PI * i / 9.0
		var b := PI * (i + 1) / 9.0
		tubes.append(glow(T.rod(node, Vector3(cos(a) * 0.37, 1.0 + sin(a) * 0.37, 0.27), Vector3(cos(b) * 0.37, 1.0 + sin(b) * 0.37, 0.27), 0.028, Color.WHITE), Color("#49ffce")))
	T.box(node, Vector3(0, 0.70, 0.29), Vector3(0.58, 0.16, 0.09), ROOM.TRIM)
	for i in 6:
		glow(T.box(node, Vector3(-0.20 + i * 0.08, 0.70, 0.34), Vector3(0.05, 0.05, 0.02), Color.WHITE), [ROOM.BRASS, ROOM.MINT, ROOM.RED][i % 3], 0.7)
	text(node, "TOCA-DISCOS", Vector3(0, 1.16, 0.285), 44, ROOM.BRASS)
	var label := text(node, "", Vector3(0, 1.00, 0.285), 30, ROOM.CREAM)
	label.width = 350
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	var light := ROOM._light(node, Vector3(0, 0.9, 0.65), Color("#ff9d3c"))
	return {"node": node, "tubes": tubes, "light": light, "label": label}

static func cord(parent: Node3D) -> Node3D:
	var node := Node3D.new()
	node.name = "CordinhaLuz"
	parent.add_child(node)
	node.position = CORD + Vector3.UP * ROOM.CEILING_H
	T.rod(node, Vector3.ZERO, Vector3(0, 1.62 - ROOM.CEILING_H, 0), 0.006, ROOM.CREAM)
	T.rod(node, Vector3(0, 1.50 - ROOM.CEILING_H, 0), Vector3(0, 1.62 - ROOM.CEILING_H, 0), 0.030, ROOM.BRASS, 0.012)
	return node

static func counter(parent: Node3D) -> void:
	# The bell.
	T.rod(parent, BELL, BELL + Vector3.UP * 0.018, 0.062, ROOM.DARK)
	T.rod(parent, BELL + Vector3.UP * 0.018, BELL + Vector3.UP * 0.062, 0.055, ROOM.BRASS, 0.022)
	T.rod(parent, BELL + Vector3.UP * 0.062, BELL + Vector3.UP * 0.08, 0.009, ROOM.CREAM)
	# The order corner: a little menu board, cans and a snack tray.
	var board := T.box(parent, ORDER + Vector3(-0.10, 0.16, 0.30), Vector3(0.02, 0.30, 0.36), ROOM.DARK)
	var menu := text(board, "REFRI\nPETISCO", Vector3(0.013, 0, 0), 46, ROOM.CREAM)
	menu.rotation.y = PI / 2
	for i in 3:
		var tin := can(parent)
		tin.position = ORDER + Vector3(-0.04 + 0.07 * (i % 2), 0, -0.22 + i * 0.09)
	var tray := snack(parent)
	tray.position = ORDER + Vector3(0.05, 0, 0.09)
	# The cup of the cap game, on a paper ring.
	T.rod(parent, CUP, CUP + Vector3.UP * 0.002, 0.11, ROOM.RED)
	var cup := T.rod(parent, CUP + Vector3.UP * 0.002, CUP + Vector3.UP * 0.13, 0.052, Color(0.75, 0.92, 1.0, 0.42), 0.075)
	(cup.mesh as CylinderMesh).cap_top = false
	var glass := cup.material_override as StandardMaterial3D
	glass.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	glass.cull_mode = BaseMaterial3D.CULL_DISABLED

## A soda can, standing on its origin.
static func can(parent: Node3D) -> Node3D:
	var node := Node3D.new()
	parent.add_child(node)
	T.rod(node, Vector3.ZERO, Vector3(0, 0.006, 0), 0.026, Color("#c9ced3"), 0.032)
	T.rod(node, Vector3(0, 0.006, 0), Vector3(0, 0.104, 0), 0.032, Color("#1f9a6c"))
	T.rod(node, Vector3(0, 0.040, 0), Vector3(0, 0.072, 0), 0.0325, ROOM.CREAM)
	T.rod(node, Vector3(0, 0.104, 0), Vector3(0, 0.112, 0), 0.032, Color("#c9ced3"), 0.026)
	return node

## A paper cone of snacks, standing on its origin.
static func snack(parent: Node3D) -> Node3D:
	var node := Node3D.new()
	parent.add_child(node)
	T.rod(node, Vector3.ZERO, Vector3(0, 0.085, 0), 0.024, ROOM.CREAM, 0.045)
	for i in 6:
		var a := TAU * i / 6.0
		T.rod(node, Vector3(cos(a) * 0.020, 0.075, sin(a) * 0.020), Vector3(cos(a) * 0.030, 0.118, sin(a) * 0.030), 0.011, Color("#d98e32"), 0.009)
	return node

static func cap(parent: Node3D) -> Node3D:
	var node := Node3D.new()
	parent.add_child(node)
	T.rod(node, Vector3.ZERO, Vector3(0, 0.007, 0), 0.0165, ROOM.RED, 0.0145)
	return node
