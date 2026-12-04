extends SceneTree
## Renders one transparent 256x256 icon per shop item into
## game/avatar/loja/icones/<id>.png, used by game/avatar/loja_ui.gd.
##
## Each icon shows only the item's own part, worn on the base athlete in its
## rest pose and framed on the part (color kits show the jersey and shorts).
## Re-run after changing the catalog or tools/blender/itens_atleta.py:
##   godot --path . --windowed -s tools/render_icones_loja.gd [-- id id ...]
## (with ids, only those icons are rendered)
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
	# Optional: only the ids given after "--" (new items), else every item.
	var only: Array = Array(OS.get_cmdline_user_args())
	for id in look_script.CATALOG:
		if not only.is_empty() and id not in only:
			continue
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
	var parts: Array = [item.part] if item.has("part") else ([item.top, KIT_PARTS[1]] if item.has("top") else KIT_PARTS)
	var box := AABB()
	var first := true
	for node in avatar.find_children("*", "MeshInstance3D", true, false):
		var mesh := node as MeshInstance3D
		var piece := String(mesh.name).trim_prefix("Item__")
		mesh.visible = piece in parts
		if mesh.visible and item.slot == "meias":
			# The shoes are hidden here: show the whole sock (in the game the
			# part inside the shoe is cut; a low sock would show nothing).
			for surface in mesh.get_surface_override_material_count():
				var material := mesh.get_surface_override_material(surface) as ShaderMaterial
				if material != null:
					material.set_shader_parameter("sock_hidden_below", 0.0)
		if mesh.visible:
			var part_box := _part_box(mesh, item)
			box = part_box if first else box.merge(part_box)
			first = false
	var back: bool = item.slot in BACK_SLOTS
	var watch := String(item.get("part", "")).begins_with("watch")
	var yaw := PI + 0.55 if back else (-0.44 if watch else 0.55)
	var center := box.get_center()
	var radius := box.size.length() * 0.5
	var distance := radius / tan(deg_to_rad(camera.fov * 0.5)) * 1.05
	var elevation := 1.35 if watch else 0.35
	camera.position = center + Vector3(sin(yaw), elevation, cos(yaw)).normalized() * distance
	camera.look_at(center)
	for i in 4:
		await process_frame
	await RenderingServer.frame_post_draw
	var image := viewport.get_texture().get_image()
	image.save_png(ProjectSettings.globalize_path(OUT.path_join(id + ".png")))
	print("ICONE ", id)


## Bounds of a part as drawn; one side only for paired items (the watch sits
## on the left wrist, every other pair is framed on the right).
func _part_box(mesh: MeshInstance3D, item: Dictionary) -> AABB:
	var drawn := _drawn_transform(mesh, item)
	if not item.slot in PAIRED_SLOTS:
		return drawn * mesh.get_aabb()
	var side := -1.0 if String(item.get("part", "")).begins_with("watch") else 1.0
	var box := AABB()
	var first := true
	for surface in mesh.mesh.get_surface_count():
		for vertex in mesh.mesh.surface_get_arrays(surface)[Mesh.ARRAY_VERTEX]:
			if vertex.x * side <= 0.0:
				continue
			var point: Vector3 = drawn * vertex
			if first:
				box = AABB(point, Vector3.ZERO)
				first = false
			else:
				box = box.expand(point)
	return box if not first else drawn * mesh.get_aabb()

## Where the mesh's vertices are drawn: a mesh skinned whole to one bone (the
## rebuilt head items, the hair cuts) follows that bone's pose, so the head's
## scale and the neck's lift count; anything else, its node transform.
func _drawn_transform(mesh: MeshInstance3D, item: Dictionary = {}) -> Transform3D:
	var skeleton := mesh.get_node_or_null(mesh.skeleton) as Skeleton3D
	if mesh.skin == null or skeleton == null:
		return mesh.global_transform
	var bind_idx := -1
	if mesh.skin.get_bind_count() == 1:
		bind_idx = 0
	elif String(item.get("slot", "")) in ["cabeça", "rosto", "orelhas"]:
		for i in mesh.skin.get_bind_count():
			if mesh.skin.get_bind_name(i) == &"Head":
				bind_idx = i
				break
	if bind_idx < 0:
		return mesh.global_transform
	var bone := skeleton.find_bone(mesh.skin.get_bind_name(bind_idx))
	if bone < 0:
		return mesh.global_transform
	return skeleton.global_transform * skeleton.get_bone_global_pose(bone) * mesh.skin.get_bind_pose(bind_idx)
