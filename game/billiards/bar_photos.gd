extends Node3D
## The photo wall: a portrait of each win and of the best shots of whoever
## plays on this computer, kept in the player's data folder. Every computer
## of a LAN room has its own wall.

const T := preload("res://game/billiards/table.gd")
const ROOM := preload("res://game/billiards/bar_room.gd")
const PROPS := preload("res://game/billiards/bar_props.gd")
const STATE := preload("res://game/billiards/bar_state.gd")
const V := preload("res://game/ui/recanto/recanto_theme.gd")
const SPOT := Vector3(4.78, 1.42, 4.4)
const SIZE := Vector2i(480, 320)
const COLUMNS := 4

## Where the pictures live; empty keeps them in memory only (tests).
var folder := ""
## Newest first: {"file": String, "text": String, "image": Texture2D}.
var photos: Array[Dictionary] = []
var viewing := -1
var _faces: Array[Sprite3D] = []
var _captions: Array[Label3D] = []
var _layer := CanvasLayer.new()
var _picture := TextureRect.new()
var _title: Label
var _taking := false

func _ready() -> void:
	name = "MuralFotos"
	position = SPOT
	rotation.y = -PI / 2
	PROPS.text(self, "FOTOS DO SALÃO", Vector3(0, 0.50, 0.012), 70, ROOM.BRASS)
	for i in int(STATE.value("fotos_max", 8)):
		var at := Vector3(-0.72 + (i % COLUMNS) * 0.48, 0.22 - floori(float(i) / COLUMNS) * 0.42, 0)
		T.box(self, at, Vector3(0.43, 0.31, 0.02), ROOM.TRIM)
		T.box(self, at + Vector3(0, 0, 0.008), Vector3(0.39, 0.27, 0.012), ROOM.DARK)
		var face := Sprite3D.new()
		face.pixel_size = 0.375 / SIZE.x
		face.position = at + Vector3(0, 0, 0.016)
		add_child(face)
		_faces.append(face)
		_captions.append(PROPS.text(self, "", at + Vector3(0, -0.185, 0.012), 24, ROOM.CREAM))
	_layer.layer = 79
	_layer.hide()
	add_child(_layer)
	var shade := ColorRect.new()
	shade.color = Color(0.03, 0.05, 0.09, 0.88)
	_layer.add_child(shade)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var column := VBoxContainer.new()
	column.alignment = BoxContainer.ALIGNMENT_CENTER
	shade.add_child(column)
	column.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_picture.custom_minimum_size = Vector2(0, 460)
	_picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_picture.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	column.add_child(_picture)
	_title = V.label("", 26, V.CREAM, V.DISPLAY)
	_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	column.add_child(_title)
	_load()
	_refresh()

## Opens the album, moves to the next picture, closes after the last one.
func advance() -> void:
	viewing += 1
	if viewing >= photos.size(): viewing = -1
	_layer.visible = viewing >= 0
	if viewing >= 0:
		_picture.texture = photos[viewing].image
		_title.text = "%s   ·   %d de %d" % [photos[viewing].text, viewing + 1, photos.size()]

func close() -> void:
	viewing = -1
	_layer.hide()

## Where a camera stands to photograph who is at [param athlete], facing
## [param forward]: in front, inside the room.
static func camera_spot(athlete: Vector3, forward: Vector3) -> Vector3:
	var at := athlete + forward.normalized() * 1.9 + Vector3.UP * 1.35
	at.x = clampf(at.x, -ROOM.HALF.x + 0.3, ROOM.HALF.x - 0.3)
	at.z = clampf(at.z, -ROOM.HALF.y + 0.3, ROOM.HALF.y - 0.3)
	return at

## Photographs [param athlete] (a root node) with its own camera, off screen.
func take(athlete: Node3D, text: String) -> void:
	if _taking or DisplayServer.get_name() == "headless": return
	_taking = true
	var view := SubViewport.new()
	view.size = SIZE
	view.world_3d = get_world_3d()
	view.render_target_update_mode = SubViewport.UPDATE_ONCE
	add_child(view)
	var lens := Camera3D.new()
	lens.fov = 56
	view.add_child(lens)
	lens.look_at_from_position(camera_spot(athlete.global_position, athlete.global_basis.z), athlete.global_position + Vector3.UP * 1.02)
	lens.current = true
	await RenderingServer.frame_post_draw
	var image := view.get_texture().get_image()
	view.queue_free()
	_taking = false
	if image != null and not image.is_empty(): add_photo(image, text)

func add_photo(image: Image, text: String) -> void:
	var file := "foto_%d.jpg" % int(Time.get_unix_time_from_system() * 1000.0)
	photos.push_front({"file": file, "text": text, "image": ImageTexture.create_from_image(image)})
	if not folder.is_empty():
		DirAccess.make_dir_recursive_absolute(folder)
		image.save_jpg(folder.path_join(file), 0.88)
	while photos.size() > _faces.size():
		var old: Dictionary = photos.pop_back()
		if not folder.is_empty(): DirAccess.remove_absolute(folder.path_join(String(old.file)))
	if not folder.is_empty():
		var list := photos.map(func(photo): return {"file": photo.file, "text": photo.text})
		AppData.write_safely(folder.path_join("fotos.json"), JSON.stringify(list))
	_refresh()

func _load() -> void:
	if folder.is_empty() or not FileAccess.file_exists(folder.path_join("fotos.json")): return
	var saved: Variant = JSON.parse_string(FileAccess.get_file_as_string(folder.path_join("fotos.json")))
	if not saved is Array: return
	for entry in saved:
		if not entry is Dictionary or photos.size() >= _faces.size(): continue
		# Only a plain file name of this folder.
		var file := String(entry.get("file", "")).get_file()
		if file.is_empty() or not FileAccess.file_exists(folder.path_join(file)): continue
		var image := Image.load_from_file(folder.path_join(file))
		if image != null and not image.is_empty():
			photos.append({"file": file, "text": String(entry.get("text", "")), "image": ImageTexture.create_from_image(image)})

func _refresh() -> void:
	for i in _faces.size():
		_faces[i].texture = photos[i].image if i < photos.size() else null
		if i < photos.size(): _faces[i].pixel_size = 0.375 / maxf(1.0, (photos[i].image as Texture2D).get_width())
		_captions[i].text = String(photos[i].text) if i < photos.size() else ""
