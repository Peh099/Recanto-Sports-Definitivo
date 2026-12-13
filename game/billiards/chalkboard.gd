extends CanvasLayer

const T := preload("res://game/billiards/table.gd")
const SIZE := Vector2i(768,384)
const CENTER := Vector3(-2.85,1.35,5.72)
const FELT := Color("#143936")
const WHITE := Color("#fff9dc")
var pixels := Image.create_empty(SIZE.x,SIZE.y,false,Image.FORMAT_RGB8)
var texture: ImageTexture
var surface := TextureRect.new()
var last := Vector2i(-1,-1)
var erasing := false
var dirty := false
var game: Node

func _ready() -> void:
	game = get_parent()
	layer = 80
	hide()
	pixels.fill(FELT)
	texture = ImageTexture.create_from_image(pixels)
	T.box(game,CENTER,Vector3(2.58,1.38,0.08),Color("#97522b"))
	var face := Sprite3D.new()
	face.texture = texture
	face.pixel_size = 2.44 / SIZE.x
	face.rotation.y = PI
	face.position = CENTER + Vector3.FORWARD * 0.045
	game.add_child(face)
	T.box(game,CENTER+Vector3(0,-0.66,-0.09),Vector3(2.58,0.05,0.16),Color("#b07442"))
	T.box(game,CENTER+Vector3(0.75,-0.62,-0.11),Vector3(0.13,0.03,0.03),WHITE)
	T.box(game,CENTER+Vector3(-0.81,-0.595,-0.11),Vector3(0.23,0.08,0.09),Color("#302829"))
	var shade := ColorRect.new()
	shade.color = Color(0.03,0.05,0.09,0.88)
	add_child(shade)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var frame := VBoxContainer.new()
	shade.add_child(frame)
	frame.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	frame.set_anchor_and_offset(SIDE_LEFT,0.12,0)
	frame.set_anchor_and_offset(SIDE_RIGHT,0.88,0)
	frame.set_anchor_and_offset(SIDE_TOP,0.1,0)
	frame.set_anchor_and_offset(SIDE_BOTTOM,0.9,0)
	var area := AspectRatioContainer.new()
	area.ratio = 2.0
	area.size_flags_vertical = Control.SIZE_EXPAND_FILL
	frame.add_child(area)
	surface.texture = texture
	surface.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	area.add_child(surface)
	surface.gui_input.connect(_draw_input)
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	frame.add_child(row)
	var group := ButtonGroup.new()
	for title in ["Giz","Apagador","Devolver giz"]:
		var button := Button.new()
		button.text = title
		button.custom_minimum_size = Vector2(140,44)
		row.add_child(button)
		if title == "Devolver giz":
			button.pressed.connect(close)
		else:
			button.toggle_mode = true
			button.button_group = group
			button.button_pressed = title == "Giz"
			button.pressed.connect(func(): erasing = title == "Apagador")
	visibility_changed.connect(func(): last = Vector2i(-1,-1))

func nearby() -> bool:
	if not game.walking_free: return false
	var pos: Vector3 = game.actors[game._walk_slot()].root.position
	return absf(pos.x-CENTER.x)<1.65 and pos.z>4.15

func close() -> void:
	hide()
	last = Vector2i(-1,-1)

func _process(_dt: float) -> void:
	if dirty:
		texture.update(pixels)
		dirty = false
	if visible and (not nearby() or game.pause_menu.is_open()): close()

func _draw_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		if event.button_index != MOUSE_BUTTON_LEFT: return
		last = Vector2i(-1,-1)
		if not event.pressed: return
	elif event is InputEventMouseMotion:
		if last.x < 0 or not event.button_mask & MOUSE_BUTTON_MASK_LEFT: return
	else: return
	var point := Vector2i(event.position / surface.size * Vector2(SIZE)).clamp(Vector2i.ZERO,SIZE-Vector2i.ONE)
	if last.x < 0: last = point
	if game.host:
		_publish(last,point,erasing)
	else:
		_request.rpc_id(1,last,point,erasing)
	last = point

@rpc("any_peer","call_remote","reliable")
func _request(a: Vector2i,b: Vector2i,erase: bool) -> void:
	if not game.host: return
	var slot: int = game.peers.get(multiplayer.get_remote_sender_id(),-1)
	if not game.walkers.has(slot): return
	var pos: Vector3 = game.walkers[slot]
	if absf(pos.x-CENTER.x)>1.8 or pos.z<4.0: return
	var bounds := Rect2i(Vector2i.ZERO,SIZE)
	if bounds.has_point(a) and bounds.has_point(b): _publish(a,b,erase)

func _publish(a: Vector2i,b: Vector2i,erase: bool) -> void:
	_stroke(a,b,erase)
	if not game.network.is_empty(): _stroke.rpc(a,b,erase)

@rpc("authority","call_remote","reliable")
func _stroke(a: Vector2i,b: Vector2i,erase: bool) -> void:
	var count := maxi(1,ceili(Vector2(a).distance_to(Vector2(b))))
	var r := 13 if erase else 2
	for i in count+1:
		var p := Vector2i(Vector2(a).lerp(Vector2(b),float(i)/count))
		var rect := Rect2i(p-Vector2i.ONE*r,Vector2i.ONE*(2*r+1))
		pixels.fill_rect(rect.intersection(Rect2i(Vector2i.ZERO,SIZE)),FELT if erase else WHITE)
	dirty = true

func sync_to(peer: int) -> void:
	_restore.rpc_id(peer,pixels.save_png_to_buffer())

@rpc("authority","call_remote","reliable")
func _restore(data: PackedByteArray) -> void:
	if pixels.load_png_from_buffer(data)==OK: dirty = true
