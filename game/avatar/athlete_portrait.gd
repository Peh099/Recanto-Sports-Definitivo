extends RefCounted

const LOOK := preload("res://game/avatar/avatar_look.gd")
static var cache := {}
static var busy := false

static func set_button_icon(button: Button, look: Dictionary) -> void:
	var texture := await render(look, button)
	if is_instance_valid(button) and texture != null:
		button.icon = texture
		button.expand_icon = true
		button.add_theme_constant_override("icon_max_width", 48)

static func render(source: Dictionary, host: Node) -> Texture2D:
	if source.is_empty() or DisplayServer.get_name() == "headless" or not is_instance_valid(host):
		return null
	var key := hash(source)
	if cache.has(key):
		return cache[key]
	# The host may not be in the tree yet (a card built before it is added).
	var tree := host.get_tree() if host.is_inside_tree() else Engine.get_main_loop() as SceneTree
	if tree == null:
		return null
	while busy:
		await tree.process_frame
		if not is_instance_valid(host):
			return null
		if cache.has(key):
			return cache[key]
	busy = true
	await tree.process_frame
	if not is_instance_valid(host):
		busy = false
		return null
	var viewport := SubViewport.new()
	viewport.size = Vector2i(128, 128)
	viewport.transparent_bg = true
	viewport.own_world_3d = true
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	tree.root.add_child(viewport)
	var world := WorldEnvironment.new()
	world.environment = Environment.new()
	world.environment.background_mode = Environment.BG_CLEAR_COLOR
	world.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	world.environment.ambient_light_color = Color.WHITE
	world.environment.ambient_light_energy = 0.85
	viewport.add_child(world)
	var light := DirectionalLight3D.new()
	light.rotation_degrees = Vector3(-40, -30, 0)
	light.light_energy = 1.3
	viewport.add_child(light)
	var holder := Node3D.new()
	viewport.add_child(holder)
	LOOK.attach(holder, LOOK.clean(source))
	var camera := Camera3D.new()
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.size = 0.9
	viewport.add_child(camera)
	camera.position = Vector3(0, 1.0, 5)
	camera.look_at(Vector3(0, 1.0, 0))
	camera.make_current()
	for frame in 3:
		await RenderingServer.frame_post_draw
	var image := viewport.get_texture().get_image()
	var texture: Texture2D
	if image != null and not image.is_empty():
		texture = ImageTexture.create_from_image(image)
		if cache.size() >= 64:
			cache.erase(cache.keys()[0])
		cache[key] = texture
	viewport.queue_free()
	busy = false
	return texture
