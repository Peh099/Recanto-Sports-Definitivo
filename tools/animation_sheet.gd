extends "res://tools/animation_viewer.gd"
## Renders contact sheets (6 phases x front/side) per clip to SHEET_OUT or the temp folder.
## Run: Godot --path . res://tools/animation_sheet.tscn -- [clip ...]

const PHASES := 6
const CELL := Vector2i(240, 320)
const VIEWS := [0.28, 1.9]

func _ready() -> void:
	super()
	_capture.call_deferred()

func _capture() -> void:
	container.stretch = false
	view.size = CELL
	view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	playing = false
	var out := OS.get_environment("SHEET_OUT")
	if out.is_empty():
		out = OS.get_temp_dir().path_join("anim_sheets")
	DirAccess.make_dir_recursive_absolute(out)
	var wanted := OS.get_cmdline_user_args()
	var names := MOTION.names()
	for name in names:
		if not wanted.is_empty() and not wanted.has(name):
			continue
		_select(name)
		var sheet := Image.create(CELL.x * PHASES, CELL.y * VIEWS.size(), false, Image.FORMAT_RGB8)
		for row in VIEWS.size():
			angle = VIEWS[row]
			distance = 3.1
			_update_camera()
			for column in PHASES:
				time = clip_length * float(column) / float(PHASES)
				_pose(0.0)
				await RenderingServer.frame_post_draw
				await RenderingServer.frame_post_draw
				var image := view.get_texture().get_image()
				image.convert(Image.FORMAT_RGB8)
				sheet.blit_rect(image, Rect2i(Vector2i.ZERO, CELL), Vector2i(column * CELL.x, row * CELL.y))
		sheet.save_png(out.path_join(name + ".png"))
	print("SHEETS_DONE ", out)
	get_tree().quit()
