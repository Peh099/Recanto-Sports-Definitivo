extends RefCounted
## Render real event resources offscreen before the rally. Merely preloading
## shaders does not prepare their first particle/draw pipeline on the GPU.
const WARM_LAYER := 1 << 19

static func run(hazards: Node3D, width: float, length: float) -> void:
	hazards.weather.prepare(width, length)
	if DisplayServer.get_name() == "headless":
		return
	var tree := hazards.get_tree()
	var host := hazards.get_viewport()
	var main_camera := host.get_camera_3d()
	var old_mask := main_camera.cull_mask if main_camera != null else 0
	if main_camera != null:
		main_camera.cull_mask &= ~WARM_LAYER
	var viewport := SubViewport.new()
	viewport.size = Vector2i(96, 96)
	viewport.world_3d = hazards.get_world_3d()
	viewport.msaa_3d = host.msaa_3d
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	hazards.add_child(viewport)
	var camera := Camera3D.new()
	camera.cull_mask = WARM_LAYER
	viewport.add_child(camera)
	camera.position = Vector3(10, 12, 20)
	camera.look_at(Vector3(0, 4, 0))
	camera.make_current()
	var visibility := {}
	var layers := {}
	var emission := {}
	var processing := hazards.is_processing()
	var weather_processing: bool = hazards.weather.is_processing()
	hazards.set_process(false)
	hazards.weather.set_process(false)
	for node in hazards.find_children("*", "Node3D", true, false):
		if node == camera:
			continue
		visibility[node] = node.visible
		node.show()
		if node is GeometryInstance3D:
			layers[node] = node.layers
			node.layers = WARM_LAYER
		if node is GPUParticles3D:
			emission[node] = node.emitting
			node.restart()
			node.emitting = true
	# Allow simulation to produce particles and submit the actual draw calls.
	for frame in 12:
		await tree.process_frame
		await RenderingServer.frame_post_draw
	for node in emission:
		# Discard warmup particles instead of letting dust linger into kickoff.
		node.restart()
		node.emitting = emission[node]
	for node in layers:
		node.layers = layers[node]
	for node in visibility:
		node.visible = visibility[node]
	hazards.set_process(processing)
	hazards.weather.set_process(weather_processing)
	if main_camera != null:
		main_camera.cull_mask = old_mask
	viewport.queue_free()
