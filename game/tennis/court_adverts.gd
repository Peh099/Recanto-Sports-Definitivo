extends Node3D
## The same pair of display textures is shared by every court board.
const LOGO := preload("res://game/stage/kits/draco_plane.png")
const PORTRAIT := preload("res://game/tennis/cartaz_cristalina.png")
const DISPLAY_SIZE := Vector2i(800, 144)
const HOLD_TIME := 5.0

var boards: Array[StandardMaterial3D] = []
var adverts: Array[ViewportTexture] = []
var elapsed := 0.0
var active_ad := 0

class Advert extends Control:
	var logo: Texture2D
	var title: PackedStringArray
	var background: Color
	var foreground: Color
	var accent: Color

	func _draw() -> void:
		draw_rect(Rect2(Vector2.ZERO, size), background)
		draw_rect(Rect2(Vector2.ZERO, Vector2(9, size.y)), accent)
		var image_rect := Rect2(30, 8, 134, 128)
		var fit := minf(image_rect.size.x / logo.get_width(), image_rect.size.y / logo.get_height())
		var image_size := logo.get_size() * fit
		draw_texture_rect(logo, Rect2(image_rect.get_center() - image_size * 0.5, image_size), false)
		var font := UiStyle.font(UiStyle.FONT_BLACK)
		for line in title.size():
			var y := size.y * 0.5 + 14 + (float(line) - (title.size() - 1) * 0.5) * 47
			draw_string(font, Vector2(180, y), title[line], HORIZONTAL_ALIGNMENT_LEFT, 610, 36, foreground)

func _ready() -> void:
	# The headless runner does not have a renderer for the display textures.
	if DisplayServer.get_name() == "headless": return
	adverts.append(_advert(LOGO, ["DRACO VOLANS"], Color("#182d49"), Color.WHITE, Color("#e4bf55")))
	adverts.append(_advert(PORTRAIT, ["PROCURA-SE FUNCIONARIO", "FANTASMA DE CRISTALINA"], Color("#ffe7a1"), Color("#241c14"), Color("#d95b36")))
	for side in [-1.0, 1.0]:
		for z in [-9.0, -3.0, 3.0, 9.0]:
			_board(Vector3(side * 7.83, 0.35, z), -side * PI * 0.5, Vector2(5.75, 0.64))
		for x in [-3.6, 3.6]:
			_board(Vector3(x, 0.55, side * 15.93), PI if side > 0.0 else 0.0, Vector2(6.85, 0.98))
	_show_adverts()

func _advert(texture: Texture2D, lines: PackedStringArray, background: Color, foreground: Color, accent: Color) -> ViewportTexture:
	var canvas := SubViewport.new()
	canvas.size = DISPLAY_SIZE
	canvas.disable_3d = true
	canvas.render_target_update_mode = SubViewport.UPDATE_ONCE
	add_child(canvas)
	var advert := Advert.new()
	advert.size = Vector2(DISPLAY_SIZE)
	advert.logo = texture
	advert.title = lines
	advert.background = background
	advert.foreground = foreground
	advert.accent = accent
	canvas.add_child(advert)
	return canvas.get_texture()

func _board(at: Vector3, angle: float, dimensions: Vector2) -> void:
	var surface := QuadMesh.new()
	surface.size = dimensions
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	var board := MeshInstance3D.new()
	board.mesh = surface
	board.material_override = material
	board.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	board.position = at
	board.rotation.y = angle
	add_child(board)
	boards.append(material)

func _process(delta: float) -> void:
	if boards.is_empty(): return
	elapsed += delta
	if elapsed < HOLD_TIME: return
	elapsed = fmod(elapsed, HOLD_TIME)
	active_ad = 1 - active_ad
	_show_adverts()

func _show_adverts() -> void:
	for i in boards.size():
		boards[i].albedo_texture = adverts[(i + active_ad) % adverts.size()]
