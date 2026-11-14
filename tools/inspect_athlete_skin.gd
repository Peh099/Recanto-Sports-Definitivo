extends SceneTree


func _initialize() -> void:
	call_deferred("_capture")

func _capture() -> void:
	var page = load("res://game/avatar/wardrobe.tscn").instantiate()
	root.add_child(page)
	page.distance = 2.65
	await process_frame
	for tone in [Color.WHITE, Color("#ac7250"), Color("#302018")]:
		page.data.look.skin = tone
		page.data.look.hair_style = 5
		page.data.look.equipped = {}
		page._apply_look()
		for angle in [0.45, 2.72]:
			page.angle = angle
			page.pitch = -0.37
			page._update_camera()
			await process_frame
			await process_frame
			await RenderingServer.frame_post_draw
			_save("%s-%s" % [tone.to_html(false), angle])
		page.avatar.set_meta("inspect_skin_base", true)
		page._apply_look()
		await process_frame
		await process_frame
		await RenderingServer.frame_post_draw
		_save("%s-base" % tone.to_html(false))
		page.avatar.remove_meta("inspect_skin_base")
	quit()

func _save(label: String) -> void:
	root.get_texture().get_image().save_png(OS.get_environment("TEMP") + "/recanto-corpo-" + label + ".png")
