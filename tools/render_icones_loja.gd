extends SceneTree
## Renders one transparent 256x256 icon per shop item into
## game/avatar/loja/icones/<id>.png, used by game/avatar/loja_ui.gd.
##
## Each icon shows only the item's own part, worn on the base athlete in its
## rest pose and framed on the part (color kits show the jersey and shorts).
## Re-run after changing the catalog or tools/blender/itens_atleta.py:
##   godot --path . --windowed -s tools/render_icones_loja.gd
## (needs a window: the GPU renders the icons.)

const OUT := "res://game/avatar/loja/icones"
const SIZE := 256
const KIT_PARTS := ["top_tank", "bottom_shorts"]
const BACK_SLOTS := ["costas", "asas"]
## Items worn in pairs are framed on one side only, so the icon is not tiny.
const PAIRED_SLOTS := ["pulsos", "joelhos", "meias", "calçados", "orelhas"]

var look_script: GDScript
var viewport: SubViewport
var camera: Camera3D
var stage: Node3D


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	look_script = load("res://game/avatar/avatar_look.gd")
	DirAccess.make_dir_recursive_absolute(OUT)
	viewport = SubViewport.new()
	viewport.size = Vector2i(SIZE, SIZE)
	viewport.transparent_bg = true
	viewport.msaa_3d = Viewport.MSAA_4X
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	viewport.own_world_3d = true
	root.add_child(viewport)
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_CLEAR_COLOR
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color = Color(0.7, 0.72, 0.8)
	env.environment.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	viewport.add_child(env)
	for light in [[Vector3(-35, -30, 0), 1.3, Color.WHITE], [Vector3(-10, 150, 0), 0.7, Color("#9ad5ff")]]:
		var sun := DirectionalLight3D.new()
		sun.rotation_degrees = light[0]
		sun.light_energy = light[1]
		sun.light_color = light[2]
		viewport.add_child(sun)
	camera = Camera3D.new()
	camera.fov = 22
	viewport.add_child(camera)
	camera.current = true
	var count := 0
	for id in look_script.CATALOG:
		await _render(id)
		count += 1
	print("ICONES %d em %s" % [count, OUT])
	quit()


func _render(id: String) -> void:
	if stage != null:
		stage.free()
	stage = Node3D.new()
	viewport.add_child(stage)
	var item: Dictionary = look_script.CATALOG[id]
	var look := {"skin": Color("#b97950"), "hair_style": 2, "equipped": {item.slot: id}}
	var avatar: Node3D = look_script.attach(stage, look, true)
	var parts: Array = [item.part] if item.has("part") else KIT_PARTS
	var box := AABB()
	var first := true
	for node in avatar.find_children("*", "MeshInstance3D", true, false):
		var mesh := node as MeshInstance3D
		var piece := String(mesh.name).trim_prefix("Item__")
		mesh.visible = piece in parts
		if mesh.visible:
			var part_box := _part_box(mesh, item)
			box = part_box if first else box.merge(part_box)
			first = false
	var back: bool = item.slot in BACK_SLOTS
	var yaw := PI + 0.55 if back else 0.55
	var center := box.get_center()
	var radius := box.size.length() * 0.5
	var distance := radius / tan(deg_to_rad(camera.fov * 0.5)) * 1.05
	camera.position = center + Vector3(sin(yaw), 0.35, cos(yaw)).normalized() * distance
	camera.look_at(center)
	for i in 4:
		await process_frame
	await RenderingServer.frame_post_draw
	var image := viewport.get_texture().get_image()
	image.save_png(ProjectSettings.globalize_path(OUT.path_join(id + ".png")))
	print("ICONE ", id)


## Bounds of a part in the rest pose; one side only for paired items (the
## watch sits on the left wrist, every other pair is framed on the right).
func _part_box(mesh: MeshInstance3D, item: Dictionary) -> AABB:
	if not item.slot in PAIRED_SLOTS:
		return mesh.global_transform * mesh.get_aabb()
	var side := -1.0 if item.get("part", "") == "watch" else 1.0
	var box := AABB()
	var first := true
	for surface in mesh.mesh.get_surface_count():
		for vertex in mesh.mesh.surface_get_arrays(surface)[Mesh.ARRAY_VERTEX]:
			if vertex.x * side <= 0.0:
				continue
			var point: Vector3 = mesh.global_transform * vertex
			if first:
				box = AABB(point, Vector3.ZERO)
				first = false
			else:
				box = box.expand(point)
	return box if not first else mesh.global_transform * mesh.get_aabb()
