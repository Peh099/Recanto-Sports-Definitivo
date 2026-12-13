extends SceneTree
## Renders the menu art of every sport from the games themselves (the visual
## identity's "fundos de quadra", docs/identidade-visual): each game is
## opened, its HUD, name tags, athletes and loose props hidden, and the empty
## arena is shot from a low "postcard" camera, eye height, three-quarters on,
## the court and its scenery behind. The player's own avatar is drawn live
## over it in the menu (game/ui/recanto/atleta_no_fundo.gd) from the same
## camera, so this also writes game/data/fundos_esportes.json: per sport the
## image, the camera (position, target, fov), where the avatar stands, how it
## turns, what it holds and the scene's sun.
##
## Needs a window (GPU):
##   godot --path . --resolution 1920x1080 -s res://tools/captura_fundos_esportes.gd [-- esporte...]

const OUT_DIR := "res://game/ui/recanto/fundos"
const DATA := "res://game/data/fundos_esportes.json"
const BACKUP := "user://atleta_inventario.captura_fundos.cfg"
const FOV := 50.0
## Seconds each game runs before the shot (intro, arena build, settle).
const SETTLE_MS := 4500
## How far in front of the camera the avatar stands (m) and how far right of
## the line of sight (degrees): the right third of the frame.
const AVATAR_DISTANCE := 4.0
const AVATAR_RIGHT_DEG := 22.0
## The avatar turns this far from facing the camera (degrees): three-quarters.
const AVATAR_TURN_DEG := 32.0

## Per sport: the scene, the camera and its target (the game's own space;
## golfe works them out from the first tee), what the avatar holds, and the
## props of the game to hide (property names on the game's root).
const SPORTS := {
	"basquete": {"scene": "res://game/basketball/basketball.tscn", "camera": [4.6, 1.35, -2.4], "alvo": [-1.4, 2.1, -10.4],
		"objeto": "bola_basquete", "esconder": ["ball", "possession_marker"]},
	"tenis": {"scene": "res://game/tennis/tennis.tscn", "camera": [4.4, 1.4, 16.2], "alvo": [-1.6, 1.0, 0.0],
		"objeto": "raquete", "esconder": ["ball", "shadow", "landing", "chance", "special_aura", "rackets"]},
	"volei": {"scene": "res://game/volleyball/volleyball.tscn", "camera": [4.4, 1.35, 6.4], "alvo": [-1.2, 2.0, -2.0],
		"objeto": "bola_volei", "esconder": []},
	"futebol": {"scene": "res://game/soccer/soccer.tscn", "camera": [-3.0, 1.35, 8.2], "alvo": [10.0, 1.1, 0.0],
		"objeto": "bola_futebol", "esconder": ["ball", "ball_shadow", "_marker"]},
	"sinuca": {"scene": "res://game/billiards/billiards.tscn", "camera": [1.16, 1.68, 2.55], "alvo": [-0.18, 0.86, -0.1],
		"objeto": "taco_sinuca", "esconder": ["actors.cue", "bridge_view", "view_cue", "view_chalk", "aim_line", "ghost"]},
	"golfe": {"scene": "res://game/golf/golfe.tscn", "camera": [], "alvo": [],
		"objeto": "taco_golfe", "esconder": ["golfers.ball_mesh", "golfers.club_mesh", "_landing_marker", "_slope_grid"]},
}

var _queue: Array = []
var _scene: Node
var _start := 0
var _data := {}

func _initialize() -> void:
	load("res://tools/save_seguro.gd").protect(self, BACKUP, 300.0)
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT_DIR))
	var wanted := OS.get_cmdline_user_args()
	for sport in SPORTS:
		if wanted.is_empty() or sport in wanted:
			_queue.append(sport)
	if FileAccess.file_exists(DATA):
		var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(DATA))
		_data = parsed if parsed is Dictionary else {}

func _process(_delta: float) -> bool:
	if _scene == null:
		if _queue.is_empty():
			_save_data()
			load("res://tools/save_seguro.gd").restore(BACKUP)
			print("CAPTURA_FUNDOS_OK")
			return true
		_scene = load(SPORTS[_queue[0]].scene).instantiate()
		root.add_child(_scene)
		_start = Time.get_ticks_msec()
		return false
	_hide_extras()
	if Time.get_ticks_msec() - _start < SETTLE_MS:
		return false
	if not has_meta("framed"):
		set_meta("framed", true)
		_frame(_queue[0])
		return false
	if Time.get_ticks_msec() - _start < SETTLE_MS + 500:
		return false
	_shoot(_queue[0])
	remove_meta("framed")
	_scene.queue_free()
	_scene = null
	_queue.pop_front()
	return false

## HUD, name tags, athletes and the props they carry: only the arena stays.
func _hide_extras() -> void:
	for layer in root.get_children():
		if layer is CanvasLayer:
			layer.visible = false
	for node in _scene.find_children("*", "", true, false):
		# The golf flag's light column, a play aid, not scenery.
		if node is Node3D and String(node.name) == "Facho":
			(node as Node3D).visible = false
		if node is CanvasLayer or node is Label3D or (node is Node3D and node.has_meta("motion")):
			node.visible = false
		elif node is Control:
			node.visible = false
		# The athlete's own node too: the racket, club or cue it carries.
		if node is Node3D and node.has_meta("motion") and node.get_parent() != _scene and node.get_parent() is Node3D:
			(node.get_parent() as Node3D).visible = false
	for prop in SPORTS[_queue[0]].esconder:
		var path := String(prop).split(".")
		var item: Variant = _scene.get(path[0])
		var items: Array = item if item is Array else [item]
		for entry in items:
			var thing: Variant = entry.get(path[1]) if path.size() > 1 and entry is Object else entry
			if thing is Node3D:
				(thing as Node3D).visible = false

## Places the postcard camera and works out where the avatar stands.
func _frame(sport: String) -> void:
	var info: Dictionary = SPORTS[sport]
	var camera_at := _vec(info.camera)
	var target := _vec(info.alvo)
	if sport == "golfe":
		var tee: Vector3 = _scene.COURSE.tee(_scene.hole_data)
		var pin: Vector3 = _scene.COURSE.pin(_scene.hole_data)
		var forward := Vector3(pin.x - tee.x, 0, pin.z - tee.z).normalized()
		var right := forward.cross(Vector3.UP)
		# On the green, the flag in view: the putt (the golf every player knows).
		camera_at = pin - forward * 8.5 + right * 3.4
		camera_at.y = _scene.COURSE.height(_scene.hole_data, camera_at.x, camera_at.z) + 1.5
		target = pin + forward * 3.0 - right * 2.2 + Vector3.UP * 0.9
	var camera := Camera3D.new()
	camera.fov = FOV
	camera.near = 0.05
	camera.far = 900.0
	_scene.add_child(camera)
	camera.global_position = camera_at
	camera.look_at(target, Vector3.UP)
	camera.make_current()
	# Frozen from here: nothing moves or comes back into view.
	_scene.set_physics_process(false)
	_scene.set_process(false)
	var sight := Vector3(target.x - camera_at.x, 0, target.z - camera_at.z).normalized()
	var stand := camera_at + sight.rotated(Vector3.UP, -deg_to_rad(AVATAR_RIGHT_DEG)) * AVATAR_DISTANCE
	stand.y = 0.0
	if sport == "golfe":
		stand.y = _scene.COURSE.height(_scene.hole_data, stand.x, stand.z)
	var to_camera := Vector3(camera_at.x - stand.x, 0, camera_at.z - stand.z).normalized().rotated(Vector3.UP, deg_to_rad(AVATAR_TURN_DEG))
	var sun := _sun()
	_data[sport] = {
		"imagem": "%s/%s.png" % [OUT_DIR, sport],
		"camera": _arr(camera_at), "alvo": _arr(target), "fov": FOV,
		"atleta": _arr(stand), "giro": atan2(to_camera.x, to_camera.z),
		"objeto": info.objeto,
		"sol": sun,
	}

## The scene's sun (the first directional light), for the live avatar.
func _sun() -> Dictionary:
	for light in _scene.find_children("*", "DirectionalLight3D", true, false):
		var sun := light as DirectionalLight3D
		if sun.visible:
			var facing := -sun.global_basis.z
			return {"direcao": _arr(facing), "cor": sun.light_color.to_html(false), "energia": sun.light_energy}
	return {"direcao": [-0.4, -0.8, -0.4], "cor": "fff3da", "energia": 1.0}

func _shoot(sport: String) -> void:
	var image := root.get_texture().get_image()
	if image.get_size() != Vector2i(1920, 1080):
		image.resize(1920, 1080, Image.INTERPOLATE_LANCZOS)
	image.save_png(ProjectSettings.globalize_path("%s/%s.png" % [OUT_DIR, sport]))
	print("FUNDO %s" % sport)

func _save_data() -> void:
	var file := FileAccess.open(DATA, FileAccess.WRITE)
	file.store_string(JSON.stringify(_data, "\t", false))

func _vec(a: Array) -> Vector3:
	return Vector3(float(a[0]), float(a[1]), float(a[2])) if a.size() == 3 else Vector3.ZERO

func _arr(v: Vector3) -> Array:
	return [snappedf(v.x, 0.001), snappedf(v.y, 0.001), snappedf(v.z, 0.001)]

func _finalize() -> void:
	load("res://tools/save_seguro.gd").restore(BACKUP)
