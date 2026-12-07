extends SceneTree
## "SEIS ESPORTES" — the opening film, shot inside the games themselves.
##
## Each sport's real arena is opened, its HUD, name tags and aids hidden, and
## one highlight is staged with the game's own code (the same calls its QA
## tools use): the jump shot, the tennis groundstroke, the shot on goal,
## the pool break, the drive and, last, the spike. A film camera follows it and every
## frame is saved at 1920x1080, 30 per second of game time, to
## <saida>/<esporte>/0000.png... tools/cinema/render_intro_esportes.ps1 cuts
## them together with the sound into game/ui/boot/films/recanto_sports_intro.ogv.
##
## Needs a window (GPU), at least 1920x1080:
##   godot --path . --windowed --resolution 1920x1080 --fixed-fps 30 \
##     -s res://tools/cinema/intro_esportes.gd -- <saida> [esporte...]
## Sports: basquete tenis volei futebol sinuca golfe (none = all, in order).
## --ver-atleta: a preview, the player's athlete drawn in the frames (it is
## normally left out and drawn live over the film); the game's film track is
## not written.

const SIZE := Vector2i(1920, 1080)
## The film camera sees this far (m): the golf course's mountains reach past
## 2 km and would be cut by a nearer far plane as the camera turns.
const FILM_FAR := 4500.0
const FPS := 30.0
const DT := 1.0 / FPS
## Frames shot for the staged dunk (the live sports keep their buffer).
const SHOT_FRAMES := 84
## The jump shot: from this far from the rim (m), the set before the jump
## (s, the game's shot charge raising the ball), the jump's height (m), the
## ball's flight to the rim (s) and the slow motion of the jump (game time
## per film time; SHOT_SLOW_AFTER seconds of the flight stay slow too).
const SHOT_DISTANCE := 4.6
const SHOT_SET := 0.28
const SHOT_JUMP := 0.55
const SHOT_FLIGHT := 0.95
const SHOT_SLOW := 0.5
const SHOT_SLOW_AFTER := 0.0
## Football: the player's shot in slow motion, for this many film frames.
const KICK_SLOW := 0.4
const KICK_SLOW_FRAMES := 36
## Football: the other players are drawn at least this far (m, hips to hips,
## on the ground; room for an arm swung out) from the player's athlete: a
## marker glued to the striker went through him. Only the drawing moves, the
## match is left as it is.
const SOCCER_APART := 0.75
## Football: the rival keeper must stay in his goal through the whole cut:
## hips inside the posts by this margin (m) and within this reach of the
## goal line (m); he may dive for the ball inside the posts. A goal that
## breaks it is not used; the match goes on to the next, up to this many.
const KEEPER_POST_MARGIN := 0.1
const KEEPER_LINE_REACH := 3.0
const KEEPER_TRIES := 8
## Football: the shot that goes in is taken at least this far (m) from the
## goal it attacks.
const KICK_MIN_DISTANCE := 7.0
## Football: the player beat a sliding tackle with the game's feint at most
## this many frames before the shot (inside the cut: LEAD.futebol is 30).
const DRIBBLE_BEFORE_SHOT := 26
## Football: at least this many other players inside the camera's view
## at the shot (4 x 4: the play is busy, not a lone striker).
const PLAYERS_IN_SHOT := 3
## Football: the staged dribble (_stage_dribble): the player this far from
## the goal (m, min and max), a rival this far from the player (m), at most
## one every STAGE_GAP_FRAMES, the super dribble on for STAGE_GINGA_FRAMES.
const STAGE_FROM := Vector2(9.0, 15.0)
const STAGE_REACH := Vector2(0.9, 3.0)
const STAGE_GAP_FRAMES := 90
const STAGE_GINGA_FRAMES := 20
## Football: the staged shot, this many frames after the feint (min, max),
## with this power (0-1) at this corner (share of the goal's half width), the
## one away from the keeper.
const STAGE_SHOT_AFTER := Vector2i(8, 26)
const STAGE_SHOT_POWER := 1.0
const STAGE_SHOT_AIM := 0.95
## Football: the staged shot only from this close (m).
const STAGE_SHOT_RANGE := 13.0

## Football: nobody else stands near the line from the striker to the goal
## (closer than this, m, beyond this share of the way): the lane stays clear
## for the camera behind the striker.
const LANE_HALF_WIDTH := 1.6
const LANE_FROM := 0.12
## Football: from the shot on, no other player within this distance (m) of
## the striker (he would overlap the athlete drawn over the film); before
## it the beaten marker is part of the play.
const STRIKER_ROOM := 1.0
## Football: from the shot on, no other player inside the camera's view
## closer than this to the lens (m).
const CAMERA_ROOM := 3.0
## Tennis: the contact height (m) of a groundstroke, from the waist down
## to the knee and up to the chest.
const TENNIS_CONTACT := Vector2(0.45, 1.3)
## Tennis: the side camera stays within this distance of the centre line
## (m): inside the boards around the court.
const TENNIS_CAMERA_X := 5.9
## Pool: the game's own stance is filmed as it is. With the 1.45 arm the
## game holds the cue behind the shoulder, keeps the bridge hand on the cloth
## and the body out of the table (billiards/motion.gd, body_guard.gd); the
## film's old stretch (1.9), step back and re-reached hands, run after the
## body physics, sent the bridge arm into the back and the arms into the table.
## Frames of each sport in the film: four beats of eletrofunk_menu.ogg
## (124 BPM: 4 x 60/124 s = 1.935 s = 58 frames), so every cut is on the bar.
const CUT_FRAMES := 58
## How many of those frames come before each sport's key moment (the dunk,
## the stroke, the spike, the shot, the break, the drive).
const LEAD := {"basquete": 22, "tenis": 30, "volei": 30, "futebol": 30, "sinuca": 26, "golfe": 34}
## The volleyball spike closes the film: the title card is the beach spike.
const ORDER := ["basquete", "tenis", "futebol", "sinuca", "golfe", "volei"]
const BACKUP := "user://atleta_inventario.intro_esportes.cfg"
const MANIFEST := "manifesto.json"

## Runs [member step] after every other node's _process in the frame.
class Last extends Node:
	var step := Callable()
	func _ready() -> void:
		process_priority = 100000
		process_mode = Node.PROCESS_MODE_ALWAYS
	func _process(_delta: float) -> void:
		step.call()

var _out := ""
## Preview (--ver-atleta): the athlete stays visible in the frames.
var _show_hero := false
## What the live recorder prints every 2 s (the game's state, for tuning).
var _status := Callable()
var _camera: Camera3D
var _scene: Node
## Frame count of the sport being shot (the index of the frame being drawn).
var _frame_no := 0
## Sound cues of the sport being shot: [{q: absolute frame, som: kind}].
var _marks: Array = []
## Per sport: frames saved, where the film's cut starts, the cues in it.
var _manifest := {}

## The player's athlete is filmed apart, so the opening always shows the
## player's current look: in the frames it only casts its shadow, and for
## every frame the camera, the athlete's place and the pose of each bone
## of its rig are recorded. game/ui/recanto/intro_atleta.gd draws the
## player's avatar, as it is that day, over the film with that data.
const TRACK := "atleta.res"
const FILM_TRACK := "res://game/ui/boot/films/recanto_sports_intro_atleta.res"
## Floats per frame before the bones: camera transform (12), fov, avatar
## transform (12); then per bone: rotation (4), position (3), scale (3).
const HEAD_FLOATS := 25
const BONE_FLOATS := 10
var _hero: Node3D
var _hero_skeleton: Skeleton3D
var _hero_meshes: Array = []
var _bones := PackedStringArray()
## Poses of the frames kept so far, in step with the images.
var _track: Array[PackedFloat32Array] = []
## Each arena mesh's transform when the athlete was chosen (by instance id).
var _still := {}
## Scenery closer than this to the athlete's path (m) may hide it.
const OCCLUDER_REACH := 3.5
## Larger meshes (the ground of a golf course) are left out.
const OCCLUDER_MAX_SIZE := 40.0

## The scenery that can stand between the camera and the athlete (a pool
## table, a net, a goal, a hoop): meshes that never moved, near its path.
## intro_atleta.gd hides the athlete behind them.
func _occluders() -> Array:
	var path: Array[Vector3] = []
	for frame in range(0, _track.size(), 4):
		var data: PackedFloat32Array = _track[frame]
		if data.size() > 24:
			path.append(Vector3(data[22], data[23], data[24]))
	var found: Array = []
	for node in _scene.find_children("*", "MeshInstance3D", true, false):
		var mesh_node := node as MeshInstance3D
		if mesh_node.mesh == null or not mesh_node.is_visible_in_tree() or (_hero != null and _hero.is_ancestor_of(mesh_node)):
			continue
		var before: Variant = _still.get(mesh_node.get_instance_id())
		if not (before is Transform3D) or not (before as Transform3D).is_equal_approx(mesh_node.global_transform):
			continue
		var box := mesh_node.global_transform * mesh_node.mesh.get_aabb()
		if box.size.length() > OCCLUDER_MAX_SIZE:
			continue
		var near := false
		for point in path:
			var closest := point.clamp(box.position, box.end)
			if closest.distance_to(point + Vector3.UP * 0.9) < OCCLUDER_REACH:
				near = true
				break
		if near:
			found.append({"malha": mesh_node.mesh, "lugar": mesh_node.global_transform})
	return found

## The player's avatar inside [param holder] (the node carrying the
## "motion" meta: the avatar's root, as avatar_look.gd attaches it).
func _set_hero(holder: Node) -> void:
	var avatar: Node = holder if holder.has_meta("motion") else null
	if avatar == null:
		for node in holder.find_children("*", "Node3D", true, false):
			if node.has_meta("motion"):
				avatar = node
				break
	_hero = avatar as Node3D
	_hero_skeleton = avatar.get_meta("motion").experimental_skeleton if avatar != null else null
	_hero_meshes = _look_meshes(avatar) if avatar != null else []
	# Where every mesh of the arena is now: what has not moved by the end is
	# scenery, and may hide the athlete (_occluders()).
	_still.clear()
	for node in _scene.find_children("*", "MeshInstance3D", true, false):
		_still[node.get_instance_id()] = (node as Node3D).global_transform
	if _hero_skeleton != null and _bones.is_empty():
		for bone in _hero_skeleton.get_bone_count():
			_bones.append(_hero_skeleton.get_bone_name(bone))

## The meshes of [param avatar] that make up the look (body, hair, clothes,
## accessories), not what the game hangs on it (a racket in the hand): the
## ones a bare avatar of the same look also has, by their path. Only these
## are drawn live; the rest stays in the film.
func _look_meshes(avatar: Node3D) -> Array:
	var bare_parent := Node3D.new()
	root.add_child(bare_parent)
	var look_script: GDScript = load("res://game/avatar/avatar_look.gd")
	var bare: Node3D = look_script.attach(bare_parent, look_script.local_look())
	var paths := {}
	if bare != null:
		for node in bare.find_children("*", "GeometryInstance3D", true, false):
			paths[String(bare.get_path_to(node))] = true
	bare_parent.free()
	var found: Array = []
	for node in avatar.find_children("*", "GeometryInstance3D", true, false):
		if paths.has(String(avatar.get_path_to(node))):
			found.append(node)
	return found

## Where the player's athlete stands: under its rig's ankle, on the floor
## (a game's node may sit elsewhere: the first-person basketball player is
## at eye height, the tennis court is raised). [param fallback] when there
## is no rig.
func _hero_feet(fallback: Node3D) -> Vector3:
	var feet: Vector3 = _hero.global_position if _hero != null else fallback.global_position
	if _hero_skeleton != null:
		var ankle := _hero_skeleton.find_bone("Foot.L")
		if ankle >= 0:
			var at := _hero_skeleton.global_transform * _hero_skeleton.get_bone_global_pose(ankle).origin
			feet = Vector3(at.x, at.y - 0.1, at.z)
	return feet

static func _put(data: PackedFloat32Array, t: Transform3D) -> void:
	for axis in [t.basis.x, t.basis.y, t.basis.z, t.origin]:
		data.append_array([axis.x, axis.y, axis.z])

## The frame being drawn: the athlete only casts its shadow, its pose and
## the camera are returned (see HEAD_FLOATS).
func _sample_hero() -> PackedFloat32Array:
	var data := PackedFloat32Array()
	if _hero == null or _hero_skeleton == null:
		return data
	for mesh in _hero_meshes:
		if is_instance_valid(mesh) and not _show_hero:
			(mesh as GeometryInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
	var camera := root.get_camera_3d()
	_put(data, camera.global_transform)
	data.append(camera.fov)
	_put(data, _hero.global_transform)
	for name in _bones:
		var bone := _hero_skeleton.find_bone(name)
		var turn := _hero_skeleton.get_bone_pose_rotation(bone)
		var at := _hero_skeleton.get_bone_pose_position(bone)
		var size := _hero_skeleton.get_bone_pose_scale(bone)
		data.append_array([turn.x, turn.y, turn.z, turn.w, at.x, at.y, at.z, size.x, size.y, size.z])
	return data

## The arena's light, for the athlete drawn over the film: its strongest
## sun, and the camera's tonemapping.
func _light() -> Dictionary:
	var best: DirectionalLight3D
	for node in _scene.find_children("*", "DirectionalLight3D", true, false):
		var light := node as DirectionalLight3D
		if light.is_visible_in_tree() and (best == null or light.light_energy > best.light_energy):
			best = light
	var info := {"direcao": [-0.4, -0.8, -0.4], "cor": "fff3da", "energia": 1.0, "tom": 0, "exposicao": 1.0, "branco": 1.0}
	if best != null:
		var facing := -best.global_basis.z
		info.direcao = [facing.x, facing.y, facing.z]
		info.cor = best.light_color.to_html(false)
		info.energia = best.light_energy
	var world := root.get_world_3d()
	var env: Environment = world.environment if world != null else null
	if env == null and root.get_camera_3d() != null:
		env = root.get_camera_3d().environment
	if env != null:
		info.tom = int(env.tonemap_mode)
		info.exposicao = env.tonemap_exposure
		info.branco = env.tonemap_white
	return info

func _save_track(sport: String) -> void:
	var data := PackedFloat32Array()
	for frame in _track:
		data.append_array(frame)
	var track := Resource.new()
	track.set_meta("ossos", _bones)
	track.set_meta("passo", HEAD_FLOATS + BONE_FLOATS * _bones.size())
	track.set_meta("quadros", _track.size())
	track.set_meta("dados", data)
	track.set_meta("luz", _light())
	var occluders := _occluders()
	track.set_meta("oclusores", occluders)
	print("INTRO_ESPORTES %s: %d peças do cenário podem cobrir o atleta" % [sport, occluders.size()])
	ResourceSaver.save(track, _out.path_join(sport).path_join(TRACK))

## Joins the six sports' tracks along the film's cuts (the manifest's
## "corte", CUT_FRAMES each, in ORDER) into the game's FILM_TRACK.
## [param shot]: the sports filmed in this run; the others keep their part of
## the FILM_TRACK in the game (re-filming one sport changes only its cut).
func _compose_film_track(shot: Array = ORDER) -> void:
	var data := PackedFloat32Array()
	var lights: Array = []
	var occluders: Array = []
	var bones := PackedStringArray()
	var stride := 0
	var old: Resource = null
	if shot.size() < ORDER.size() and FileAccess.file_exists(FILM_TRACK):
		old = ResourceLoader.load(FILM_TRACK, "", ResourceLoader.CACHE_MODE_IGNORE)
	for index in ORDER.size():
		var sport: String = ORDER[index]
		var path := _out.path_join(sport).path_join(TRACK)
		if sport not in shot and old != null:
			if bones.is_empty():
				bones = old.get_meta("ossos")
				stride = int(old.get_meta("passo"))
			if old.get_meta("ossos") != bones or int(old.get_meta("passo")) != stride:
				print("INTRO_ESPORTES trilha do atleta: o rig mudou; filme todos os esportes de novo")
				return
			var kept: PackedFloat32Array = old.get_meta("dados")
			var at := index * CUT_FRAMES * stride
			data.append_array(kept.slice(at, at + CUT_FRAMES * stride))
			lights.append(old.get_meta("luzes")[index])
			occluders.append(old.get_meta("oclusores", [])[index] if index < old.get_meta("oclusores", []).size() else [])
			continue
		if not _manifest.has(sport) or not FileAccess.file_exists(path):
			print("INTRO_ESPORTES trilha do atleta incompleta: falta ", sport)
			return
		var track := ResourceLoader.load(path, "", ResourceLoader.CACHE_MODE_IGNORE)
		if not bones.is_empty() and (track.get_meta("ossos") != bones or int(track.get_meta("passo")) != stride):
			print("INTRO_ESPORTES trilha do atleta: o rig mudou; filme todos os esportes de novo")
			return
		if bones.is_empty():
			bones = track.get_meta("ossos")
			stride = int(track.get_meta("passo"))
		var frames: int = track.get_meta("quadros")
		var source: PackedFloat32Array = track.get_meta("dados")
		var start: int = _manifest[sport].corte
		for frame in CUT_FRAMES:
			var at := clampi(start + frame, 0, frames - 1) * stride
			data.append_array(source.slice(at, at + stride))
		lights.append(track.get_meta("luz"))
		occluders.append(track.get_meta("oclusores", []))
	var film := Resource.new()
	film.set_meta("oclusores", occluders)
	film.set_meta("ossos", bones)
	film.set_meta("passo", stride)
	film.set_meta("quadros", CUT_FRAMES * ORDER.size())
	film.set_meta("fps", FPS)
	film.set_meta("corte", CUT_FRAMES)
	film.set_meta("dados", data)
	film.set_meta("luzes", lights)
	ResourceSaver.save(film, FILM_TRACK, ResourceSaver.FLAG_COMPRESS)
	print("INTRO_ESPORTES trilha do atleta: ", FILM_TRACK)

## Notes a sound cue on the frame being drawn ([param key]: the moment the
## cut is built around).
func _mark(kind: String, key := false) -> void:
	_marks.append({"q": _frame_no, "som": kind, "chave": key})

func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	_out = args[0] if args.size() > 0 else OS.get_environment("TEMP").path_join("recanto_intro_esportes")
	var wanted: Array = []
	for i in range(1, args.size()):
		if args[i] == "--ver-atleta":
			_show_hero = true
		else:
			wanted.append(args[i])
	if wanted.is_empty():
		wanted = ORDER.duplicate()
	load("res://tools/save_seguro.gd").protect(self, BACKUP, 3000.0)
	_best_picture()
	_run.call_deferred(wanted)

## The film is shot at the game's highest quality whatever the player chose:
## the High preset (sun shadows, reflections, bloom, grass, hair, floor
## sunlight, dome) and 8x MSAA, in memory only: the settings file is never
## written (GameConfig only saves when asked), and a window larger than
## 1080p (the desktop's scale) is reduced to 1920x1080 on saving.
func _best_picture() -> void:
	var config := root.get_node("GameConfig")
	config.apply_quality(2)
	config.msaa = Viewport.MSAA_8X
	config.apply_msaa()
	config.apply_render_scale()
	root.use_debanding = true
	# Crisp, soft-edged sun shadows (a bigger atlas, the softest filter).
	RenderingServer.directional_shadow_atlas_set_size(8192, true)
	RenderingServer.directional_soft_shadow_filter_set_quality(RenderingServer.SHADOW_QUALITY_SOFT_HIGH)
	RenderingServer.positional_soft_shadow_filter_set_quality(RenderingServer.SHADOW_QUALITY_SOFT_HIGH)

func _run(sports: Array) -> void:
	var window_size := root.get_texture().get_size()
	print("INTRO_ESPORTES janela=", window_size)
	var path := _out.path_join(MANIFEST)
	if FileAccess.file_exists(path):
		var old: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
		_manifest = old if old is Dictionary else {}
	for sport in sports:
		DirAccess.make_dir_recursive_absolute(_out.path_join(sport))
		_frame_no = 0
		_marks.clear()
		_track.clear()
		_hero = null
		var ok: bool = await call("_" + sport)
		if ok:
			_note(sport)
			_save_track(sport)
		print("INTRO_ESPORTES %s %s %s" % [sport, "OK" if ok else "FALHOU", _manifest.get(sport, {})])
		var file := FileAccess.open(path, FileAccess.WRITE)
		file.store_string(JSON.stringify(_manifest, "\t"))
		file.close()
		if is_instance_valid(_scene):
			_scene.queue_free()
		_scene = null
		_camera = null
		await process_frame
		await process_frame
	if not _show_hero:
		_compose_film_track(sports)
	load("res://tools/save_seguro.gd").restore(BACKUP)
	quit()

## Writes [param sport]'s entry of the manifest: the frames on disk, the
## first frame of its cut (LEAD frames before the key cue) and its cues,
## counted from the first frame on disk.
func _note(sport: String) -> void:
	var dir := _out.path_join(sport)
	var saved := 0
	while FileAccess.file_exists(dir.path_join("%04d.png" % saved)):
		saved += 1
	var first: int = _frame_no - saved  # absolute index of 0000.png
	var cues: Array = []
	var key := -1
	for mark in _marks:
		var at: int = int(mark.q) - first
		if at < 0 or at >= saved:
			continue
		cues.append({"q": at, "som": mark.som})
		if mark.chave and key < 0:
			key = at
	if key < 0:
		key = saved - (CUT_FRAMES - int(LEAD[sport]))
	var start := clampi(key - int(LEAD[sport]), 0, maxi(saved - CUT_FRAMES, 0))
	_manifest[sport] = {"quadros": saved, "corte": start, "chave": key, "sons": cues}

func _finalize() -> void:
	load("res://tools/save_seguro.gd").restore(BACKUP)

# --- shared ---------------------------------------------------------------

func _open(path: String) -> Node:
	_scene = load(path).instantiate()
	root.add_child(_scene)
	await process_frame
	await process_frame
	return _scene

## Hides what is not the arena or the play: HUD layers, 2D controls, name tags.
func _clean() -> void:
	for layer in root.find_children("*", "CanvasLayer", true, false):
		layer.visible = false
	for node in _scene.find_children("*", "", true, false):
		if node is Label3D:
			(node as Label3D).visible = false

## Hides the game's own aids by property name (a node or an array of them).
func _hide(game: Object, props: Array) -> void:
	for prop in props:
		var item: Variant = game.get(prop)
		for entry in (item if item is Array else [item]):
			if entry is Node3D:
				(entry as Node3D).visible = false

func _film_camera(fov := 40.0) -> Camera3D:
	_camera = Camera3D.new()
	_camera.fov = fov
	_camera.near = 0.05
	_camera.far = FILM_FAR
	_scene.add_child(_camera)
	_camera.make_current()
	return _camera

func _aim(eye: Vector3, target: Vector3, fov := -1.0) -> void:
	if fov > 0.0:
		_camera.fov = fov
	_camera.make_current()
	_camera.look_at_from_position(eye, target, Vector3.UP)

## Films a game that plays itself. Every frame [param frame_fn] places the
## camera and the last [param before] frames are kept in memory; once
## [param trigger] returns true the next [param after] frames are shot and
## all of them are written out, the highlight at frame [param before].
## Returns false if the trigger never fired within [param limit] seconds.
func _live(sport: String, trigger: Callable, frame_fn: Callable, before := 36, after := 40, limit := 90.0) -> bool:
	var buffer: Array[Image] = []
	var fired := -1
	var frames := 0
	# The camera and the hidden aids are set after every _process of the game
	# (which may move its own camera or show its markers again).
	var last := Last.new()
	var pose := [PackedFloat32Array()]
	last.step = func() -> void:
		frame_fn.call()
		pose[0] = _sample_hero()
	_scene.add_child(last)
	while frames < int(limit * FPS):
		frames += 1
		await RenderingServer.frame_post_draw
		buffer.append(root.get_texture().get_image())
		_track.append(pose[0])
		if frames % 60 == 0:
			print("  %s t=%.0fs %s" % [sport, frames / FPS, _status.call() if _status.is_valid() else ""])
		if fired < 0:
			if buffer.size() > before:
				buffer.pop_front()
				_track.pop_front()
			if buffer.size() >= before and trigger.call():
				fired = buffer.size()
		_frame_no += 1
		if fired >= 0 and buffer.size() >= fired + after:
			break
	last.queue_free()
	if fired < 0:
		return false
	for i in buffer.size():
		if buffer[i].get_size() != SIZE:
			buffer[i].resize(SIZE.x, SIZE.y, Image.INTERPOLATE_LANCZOS)
		buffer[i].save_png(_out.path_join(sport).path_join("%04d.png" % i))
	return true

## Saves the frame just drawn as <saida>/<sport>/<index>.png.
func _save(sport: String, index: int) -> void:
	await RenderingServer.frame_post_draw
	var image := root.get_texture().get_image()
	if image.get_size() != SIZE:
		image.resize(SIZE.x, SIZE.y, Image.INTERPOLATE_LANCZOS)
	image.save_png(_out.path_join(sport).path_join("%04d.png" % index))

# --- basquete: the dribble, the pull-up jump shot, the swish ---------------

func _basquete() -> bool:
	var config := root.get_node("GameConfig")
	config.set_meta("basketball_settings", {"practice": true, "size": 1, "teams": [0, 1], "bots": [], "duration": 0, "network": ""})
	var court = await _open("res://game/basketball/basketball.tscn")
	court.process_mode = Node.PROCESS_MODE_DISABLED
	court._set_developer_third_person(true)
	# The court's sun casts no shadow in the game (first person sees no
	# body); the film's third person does, so the athlete stands on the floor.
	for light in court.find_children("*", "DirectionalLight3D", true, false):
		var sun := light as DirectionalLight3D
		if sun.visible and sun.light_energy > 0.2 and not sun.shadow_enabled:
			sun.shadow_enabled = true
			sun.directional_shadow_max_distance = 40.0
			sun.shadow_blur = 1.5
	_clean()
	_film_camera(38.0)
	var rim: Vector3 = court._hoop(0)
	var toward := Vector3.BACK * signf(rim.z)  # from the player to the rim
	var side := toward.cross(Vector3.UP)
	var player: Node3D = court.roster[0]
	_set_hero(player)
	# From the top of the key, slightly off centre, to the elbow.
	var spot := rim - toward * SHOT_DISTANCE + side * 0.9
	spot.y = 0.0
	var start := spot - toward * 3.6 - side * 0.6
	player.position = start
	player.rotation.y = atan2(-toward.x, -toward.z)
	court.view_yaw = player.rotation.y
	court.owner_index = 0
	court.opening_tip = false
	court.jump_height = 0.0
	var sub := 4
	var dt := DT / sub
	var score_before: int = court.score[0]
	# Pre-roll, not filmed: the dribble is under way, ball in hand, when the
	# film starts (the first cycle of _step_dribble starts from the release).
	for s in 60:
		_dribble_step(court, player, Vector3.ZERO, 0.0, dt)
	# corrida: dribbling to the spot; preparo: feet set, the ball rises to the
	# set point (the game's shot charge); salto: the jump, the release at the
	# top; jogo: the game's own physics carries the ball to the rim.
	var phase := "corrida"
	var timer := 0.0
	var focus := Vector3.INF
	var ball_y: float = court.ball.global_position.y
	var falling := false
	for frame in SHOT_FRAMES:
		_frame_no = frame
		var scored_before: int = court.score[0]
		var slow := SHOT_SLOW if phase == "salto" or (phase == "jogo" and timer < SHOT_SLOW_AFTER) else 1.0
		dt = DT * slow / sub
		for s in sub:
			match phase:
				"corrida":
					var to_spot := Vector3(spot.x - player.position.x, 0.0, spot.z - player.position.z)
					_dribble_step(court, player, to_spot.normalized(), 4.6, dt)
					if to_spot.length() < 0.25:
						phase = "preparo"
						timer = 0.0
						court.shot_charge = 0.0
				"preparo":
					timer += dt
					court.shot_charge = timer
					_dribble_step(court, player, Vector3.ZERO, 0.0, dt)
					if timer >= SHOT_SET:
						phase = "salto"
						court.jump_height = 0.01
						court.jump_speed = sqrt(2.0 * court._jump_gravity() * SHOT_JUMP)
						_mark("salto")
				"salto":
					court.shot_charge += dt
					court._move(0, Vector3.ZERO, dt, 0.0)
					court._tick_jump(dt, false)
					var velocity: Vector3 = court.movement_velocity[0]
					velocity.y = court.jump_speed
					court._pose_athlete(0, velocity, dt)
					court._step_ball(dt)
					court._animate_hands(dt)
					court._update_court_hands(dt)
					if court.jump_speed <= 0.4:
						# The release at the top of the jump: the game's shot,
						# then the arc of a made basket (a bot's flight to the
						# rim), the ball leaving the shooting hand.
						var aim: Vector3 = (rim - court.ball.global_position).normalized()
						court._shoot(0, court.shot_charge, aim)
						court._begin_flight(court.ball.global_position, rim, SHOT_FLIGHT, "shot")
						court.shot_charge = -1.0
						phase = "jogo"
						timer = 0.0
						_mark("arremesso", true)
				"jogo":
					court._physics_process(dt)
					timer += dt
		var y: float = court.ball.global_position.y
		if falling and y > ball_y and ball_y < 0.6 and phase == "corrida":
			_mark("quique")
		falling = y < ball_y
		ball_y = y
		if court.score[0] > scored_before:
			_mark("cesta")
		_hide(court, ["possession_marker", "ball_trail"])
		# Behind the shooter's hand side: the whole athlete in front, the arc
		# of the ball up to the rim beyond, the favela behind the hoop.
		# (The first-person player's node is at eye height: the feet are
		# taken from the rig.)
		var feet := _hero_feet(player)
		var want := (feet + Vector3.UP * 0.6).lerp(rim, 0.22)
		if phase == "jogo":
			want = want.lerp(court.ball.global_position, 0.3)
		want.y = clampf(want.y, feet.y + 0.3, feet.y + 1.3)
		focus = want if focus == Vector3.INF else focus.lerp(want, 0.18)
		var eye := feet - toward * 4.8 + side * 1.8
		eye.y = feet.y + 1.25
		_aim(eye, focus, 52.0)
		_track.append(_sample_hero())
		await _save("basquete", frame)
	_frame_no = SHOT_FRAMES
	var scored: bool = court.score[0] > score_before or court.basket_display_left > 0.0
	print("BASQUETE fase=", phase, " placar=", court.score, " cesta=", scored)
	return scored

## One step of the third-person dribble, as _physics_process does it: the
## move, the pose, the ball on its dribble path and the hands following it.
func _dribble_step(court: Node, player: Node3D, direction: Vector3, speed: float, dt: float) -> void:
	court._move(0, direction, dt, speed)
	player.rotation.y = court.view_yaw
	court.rigs[0].rotation.y = PI
	court._pose_athlete(0, court.movement_velocity[0], dt)
	court._step_ball(dt)
	court._animate_hands(dt)
	court._update_court_hands(dt)

# --- tênis: a rally the computer plays, the player's drive ----------------

func _tenis() -> bool:
	var court = await _open("res://game/tennis/tennis.tscn")
	court.smoke = true  # every athlete played by the computer (--tennis-smoke)
	court._start_match()
	var me: int = court.local_primary_slot
	var hero: Node3D = court.athletes[me]
	_set_hero(hero)
	_film_camera(36.0)
	var seen := {"serial": -1, "hits": 0}
	var focus := [Vector3.INF]
	var eye_at := [Vector3.INF]
	var trigger := func() -> bool:
		var event: Dictionary = court.forehand_contact_event
		var serial := int(event.get("serial", -1))
		if serial != seen.serial and serial >= 0:
			seen.serial = serial
			# A groundstroke of the player's, the ball at the waist (no smash,
			# no high ball), once the rally is under way.
			var at: Vector3 = event.get("at", Vector3.INF)
			# A forehand (the ball on the right: the racket is in the right
			# hand, tennis.gd stroke_side), so the right arm swings in sight.
			var groundstroke: bool = not event.get("overhead", false) and at.y >= TENNIS_CONTACT.x and at.y <= TENNIS_CONTACT.y and float(event.get("side", 0.0)) > 0.0
			if int(event.get("actor", -1)) == me and court.state == "rally":
				seen.hits += 1
				var key: bool = seen.hits >= 2 and groundstroke
				_mark("raquetada", key)
				return key
			_mark("raquetada")
		return false
	var frame := func() -> void:
		_clean()
		_hide(court, ["shadow", "landing", "chance", "special_aura"])
		# From behind the player, over the shoulder and a step to the side:
		# the back and the swing at the waist in front, the net and the rival
		# beyond. Heights are taken from the athlete's feet (the court is
		# not at y = 0).
		var feet := _hero_feet(hero)
		var want := feet + Vector3.UP * 0.5 - Vector3(0, 0, court._side(me)) * 2.2
		focus[0] = want if focus[0] == Vector3.INF else (focus[0] as Vector3).lerp(want, 0.3)
		# One angle all along: always the same side of the player (the
		# racket side, +x), the camera easing after them, never cutting.
		var place := Vector3(clampf(feet.x + 1.3, -TENNIS_CAMERA_X, TENNIS_CAMERA_X), feet.y + 1.35, feet.z + court._side(me) * 3.8)
		eye_at[0] = place if eye_at[0] == Vector3.INF else (eye_at[0] as Vector3).lerp(place, 0.3)
		var eye: Vector3 = eye_at[0]
		_aim(eye, focus[0], 44.0)
	_status = func() -> String:
		return "estado=%s apresentando=%s toque=%s" % [court.state, court.presenting, court.forehand_contact_event]
	return await _live("tenis", trigger, frame, 34, 40, 120.0)

# --- vôlei: the beach at sunset, a rally the bots play, a spike -----------

func _volei() -> bool:
	root.get_node("GameConfig").set_meta("recanto_volleyball", {"map": 3, "team_size": 2, "points": 25})
	var game = await _open("res://game/volleyball/volleyball.tscn")
	# The player's seat plays itself too: the avatar stays on court.
	for seat in game.seats:
		if seat.controller == "human":
			seat.controller = "bot"
			seat.body.is_bot = true
	_film_camera(40.0)
	var spike := {"at": game._last_spike_time}
	var focus := [Vector3(0, 2.0, 0)]
	var me = game.seat_by_id(game.local_id)
	_set_hero(me.node)
	var arm := {"seen": game._last_spike_time, "after": -1}
	var trigger := func() -> bool:
		if not spike.has("done") and game._last_spike_time != spike.at and game._last_spike_time > -INF:
			spike.at = game._last_spike_time
			# Only the player's own spike: the rally goes on otherwise.
			if me.action == "spike" and game._last_spike_team == me.team:
				_mark("cortada", true)
				spike.done = true
		return spike.has("done")
	var frame := func() -> void:
		_clean()
		if game.replay.playing:
			game._end_replay()
		_hide(game.view, ["_marker", "_reticle", "_aim_marker"])
		# From the sideline, a little above the players: the jump, the hand,
		# the ball, the sea and the palms behind.
		var ball: Vector3 = game.ball_node.global_position
		var want := Vector3(ball.x * 0.4, clampf(ball.y * 0.8, 1.3, 2.8), ball.z * 0.75)
		focus[0] = (focus[0] as Vector3).lerp(want, 0.02 if spike.has("done") else 0.1)
		var at: Vector3 = focus[0]
		# On the sideline at the athlete's right: the right arm that spikes is
		# the near one, in front of the body (from the left sideline the near arm
		# was the left, and the spike read as left-handed).
		var facing := Vector3(_hero.global_basis.z.x, 0.0, _hero.global_basis.z.z) if _hero != null else Vector3.BACK
		var right_x := signf(facing.cross(Vector3.UP).x)
		var eye := Vector3(right_x * (game.half_width + 4.2), 2.3, at.z * 0.7 + signf(at.z + 0.01) * 1.8)
		_aim(eye, at, 36.0)
		_spike_arm(game, me, arm, ball)
	_status = func() -> String:
		return "fase=%s cortada=%s" % [game.phase, game._last_spike_time]
	return await _live("volei", trigger, frame, 40, 34, 300.0)

## The player's spike, struck from above with the RIGHT hand (model side
## -1, see titulo_still.gd): in the air with the ball close, the right hand
## rises over the top and back of the ball; at the game's contact
## (mark_spike) it is on top of it; then it follows through down and
## forward for SPIKE_FOLLOW frames. Only the drawn athlete changes (the
## film keeps the game's ball and shadow).
const SPIKE_FOLLOW := 9
const SPIKE_REACH := 1.5
const VOLLEY_R := 0.21

func _spike_arm(game: Node, me: Object, arm: Dictionary, ball: Vector3) -> void:
	if _hero == null:
		return
	var touch: GDScript = load("res://game/avatar/volley_touch.gd")
	var motion = _hero.get_meta("motion")
	var head: Vector3 = touch.head_center(motion)
	var forward := Vector3(_hero.global_basis.z.x, 0.0, _hero.global_basis.z.z).normalized()
	var right := forward.cross(Vector3.UP)
	if game._last_spike_time != arm.seen:
		arm.seen = game._last_spike_time
		if me.action == "spike":
			arm.after = 0
			arm.hit = ball
	var wrist := Vector3.INF
	if int(arm.after) >= 0 and int(arm.after) < SPIKE_FOLLOW:
		var t := float(arm.after) / float(SPIKE_FOLLOW - 1)
		var top: Vector3 = (arm.hit as Vector3) + Vector3.UP * (VOLLEY_R + 0.05)
		var through := head + forward * 0.45 + right * 0.12 + Vector3.DOWN * 0.55
		wrist = top.lerp(through, smoothstep(0.0, 1.0, t))
		arm.after = int(arm.after) + 1
	elif me.body.airborne and ball.distance_to(head) < SPIKE_REACH and ball.y > head.y - 0.35:
		# Over the top and a little behind the ball, ready to drive it down.
		wrist = ball + Vector3.UP * (VOLLEY_R + 0.12) - forward * 0.12
	if wrist == Vector3.INF:
		return
	var palm := (Vector3.DOWN * 0.9 + forward * 0.35).normalized()
	motion.stretch_limit = 1.12
	motion.reach_experimental_arm(-1, wrist, right * 0.6 - forward * 0.2, forward, palm)

# --- futebol: the computer plays both teams, the goal ---------------------

func _futebol() -> bool:
	# 4 x 4: a full pitch around the play.
	root.get_node("GameConfig").set_meta("futebol_settings", {"size": 4, "mode": "tempo", "duration": 1500})
	var court = await _open("res://game/soccer/soccer.tscn")
	court.autoplay = true
	var own = null
	var keeper = null
	for athlete in court.athletes:
		if athlete.own:
			own = athlete
			_set_hero(athlete.node)
	for athlete in court.athletes:
		if athlete.keeper and athlete.team != own.team:
			keeper = athlete
	_film_camera(36.0)
	var goal := {"chutes": 0, "gols": 0, "lento": 0, "finta": -100000, "fintando": false, "dribles": 0, "armado": -100000}
	var apart := {}
	var focus := [Vector3.INF]
	var eye_at := [Vector3.INF]
	# Frame by frame (absolute frame -> "" or why not): the rival keeper in
	# his goal, the shot's lane and the striker's room, the players in shot.
	var keeper_log := {}
	var lane_log := {}
	var crowd_log := {}
	var trigger := func() -> bool:
		var goals: int = court.score[0] + court.score[1]
		if goals > int(goal.gols) and not goal.has("done"):
			goal.gols = goals
			# Only the player's own goal: the match goes on otherwise.
			var kicker: int = court.last_kicker
			if kicker < 0 or not court.athletes[kicker].own or court.athletes[kicker].team != court.last_touch_team:
				return false
			# The cut is built around the shot that went in.
			var shot := -1
			for i in range(_marks.size() - 1, -1, -1):
				if _marks[i].som == "chute":
					shot = i
					break
			if shot < 0:
				return false
			var key: int = _marks[shot].q
			# The dribble: the player beat a sliding tackle just before.
			var since := key - int(goal.finta)
			if since < 0 or since > DRIBBLE_BEFORE_SHOT:
				print("  futebol: gol sem drible antes do chute; a partida segue")
				return false
			# From far enough out that the camera behind the striker frames the
			# whole goal, the keeper inside it.
			var out := float(_marks[shot].get("distancia", 0.0))
			if out < KICK_MIN_DISTANCE:
				print("  futebol: gol de perto demais (%.1f m); a partida segue" % out)
				return false
			var seen := int(crowd_log.get(key, 0))
			if seen < PLAYERS_IN_SHOT:
				print("  futebol: só %d jogadores em quadro no chute; a partida segue" % seen)
				return false
			if not _keeper_clean(keeper_log, key - int(LEAD.futebol), _frame_no) or not _keeper_clean(lane_log, key, _frame_no):
				print("  futebol: gol com o goleiro fora do gol ou alguém na frente; a partida segue")
				return false
			print("  futebol: drible %d quadros antes, chute de %.1f m, %d jogadores em quadro" % [since, out, seen])
			goal.done = true
			goal.chave = key
			_mark("gol")
			_marks[shot].chave = true
		return goal.has("done")
	var frame := func() -> void:
		if int(court.stats.chutes) > int(goal.chutes):
			goal.chutes = int(court.stats.chutes)
			_mark("chute")
			# How far from the goal it attacks the player was (m).
			_marks[-1].distancia = Vector2(own.node.global_position.x, own.node.global_position.z).distance_to(Vector2(court.HALF_LENGTH * court._side(own.team), 0.0))
			# The player's own shot plays in slow motion, the ball's whole
			# flight to the net.
			if court.last_kicker == own.index:
				goal.lento = KICK_SLOW_FRAMES
		_stage_dribble(court, own, goal)
		# The game's feint (fut_finta_*): the player escaped a sliding tackle.
		var feinting := String(own.anim).begins_with("fut_finta") and float(own.anim_t) > 0.0
		if feinting and not bool(goal.fintando):
			goal.finta = _frame_no
			goal.dribles = int(goal.dribles) + 1
			print("  futebol: finta (%d quadros depois do carrinho encenado)" % (_frame_no - int(goal.armado)))
		goal.fintando = feinting
		if int(goal.lento) > 0:
			goal.lento = int(goal.lento) - 1
		Engine.time_scale = KICK_SLOW if int(goal.lento) > 0 else 1.0
		_clean()
		_hide(court, ["ball_shadow", "_marker"])
		# Low, just behind the player, looking at the goal they attack: the
		# striker in the foreground, the ball flying away into the net past
		# the keeper, the stands behind.
		var hero: Vector3 = own.node.global_position
		var target := Vector3(court.HALF_LENGTH * court._side(own.team), 0.0, 0.0)
		var ahead := Vector3(target.x - hero.x, 0.0, target.z - hero.z).normalized()
		var right := ahead.cross(Vector3.UP)
		var want := hero.lerp(target, 0.4) + Vector3.UP * 0.9
		var place := hero - ahead * 3.6 + right * 1.1 + Vector3.UP * 1.05
		var rate := 0.05 if goal.has("done") else 0.14
		focus[0] = want if focus[0] == Vector3.INF else (focus[0] as Vector3).lerp(want, rate)
		eye_at[0] = place if eye_at[0] == Vector3.INF else (eye_at[0] as Vector3).lerp(place, rate)
		_aim(eye_at[0], focus[0], 40.0)
		_keep_apart(court, apart)
		keeper_log[_frame_no] = _keeper_in_goal(court, keeper)
		lane_log[_frame_no] = _lane_blocked(court, own, keeper)
		if String(lane_log[_frame_no]).is_empty():
			# Nobody walking into the lens (a face filling the side of the frame).
			for athlete in court.athletes:
				var body: Vector3 = (athlete.node as Node3D).global_position + Vector3.UP * 0.9
				if athlete != own and body.distance_to(_camera.global_position) < CAMERA_ROOM and _camera.is_position_in_frustum(body):
					lane_log[_frame_no] = "câmera %s %.1f m" % [(athlete.node as Node).name, body.distance_to(_camera.global_position)]
					break
		var seen := 0
		for athlete in court.athletes:
			if athlete != own and _camera.is_position_in_frustum((athlete.node as Node3D).global_position + Vector3.UP * 0.9):
				seen += 1
		crowd_log[_frame_no] = seen
	_status = func() -> String:
		return "estado=%s placar=%s chutes=%d dribles=%d" % [court.state, court.score, court.stats.chutes, goal.dribles]
	# A goal whose keeper leaves the posts, or someone steps in front, after
	# the ball goes in is shot again on the next goal (the frames are written over).
	var ok := false
	for attempt in KEEPER_TRIES:
		goal.erase("done")
		_track.clear()
		for mark in _marks:
			mark.chave = false
		ok = await _live("futebol", trigger, frame, 100, 30, 1500.0)
		if not ok:
			break
		var start := int(goal.chave) - int(LEAD.futebol)
		if _keeper_clean(keeper_log, start, start + CUT_FRAMES) and _keeper_clean(lane_log, int(goal.chave), start + CUT_FRAMES):
			break
		print("  futebol: o goleiro saiu das traves ou alguém entrou na frente depois do gol; outra tentativa")
		ok = false
	Engine.time_scale = 1.0
	print("INTRO_ESPORTES futebol: menor distância entre o atleta e outro jogador %.2f m (mínimo %.2f)" % [float(apart.get("menor", INF)), SOCCER_APART])
	return ok


## Stages the dribble with the game's own code: when the player carries the
## ball toward the goal they attack (STAGE_FROM metres out) and a rival
## outfield player is within reach, that rival slides in (soccer.gd _tackle)
## and the player keeps the ball with the game's super dribble (ginga: the
## feint plays and the tackler falls). Outside Futebol Caos ginga never runs
## out by itself, so it is switched off again right after. Just past the
## marker the player shoots at a corner (soccer.gd _shoot, with its wind-up
## and spread); whether it goes in, and the keeper, are left to the match.
func _stage_dribble(court: Node, own: Object, goal: Dictionary) -> void:
	var since := _frame_no - int(goal.armado)
	if float(own.ginga) > 0.0 and since > STAGE_GINGA_FRAMES:
		own.ginga = 0.0
	if goal.has("done") or int(court.owner_index) != int(own.index):
		return
	var at: Vector3 = (own.node as Node3D).global_position
	var target := Vector2(float(court.HALF_LENGTH) * float(court._side(own.team)), 0.0)
	var out := Vector2(at.x, at.z).distance_to(target)
	# Just past the marker: the shot, at a corner (soccer.gd _shoot, with its
	# wind-up and its own spread), once per staged dribble.
	var after := _frame_no - int(goal.finta)
	if int(goal.finta) >= int(goal.armado) and after >= STAGE_SHOT_AFTER.x and after <= STAGE_SHOT_AFTER.y \
			and int(goal.get("chute_encenado", -1)) != int(goal.armado) and (own.pending as Dictionary).is_empty() and out >= KICK_MIN_DISTANCE and out <= STAGE_SHOT_RANGE:
		goal.chute_encenado = int(goal.armado)
		print("  futebol: chute encenado de %.1f m, %d quadros depois da finta" % [out, after])
		# The far corner from the keeper, as a striker would.
		var side := 1.0 if randf() < 0.5 else -1.0
		for athlete in court.athletes:
			if athlete.keeper and athlete.team != own.team:
				var keeper_z: float = (athlete.node as Node3D).global_position.z
				if absf(keeper_z) > 0.05:
					side = -signf(keeper_z)
		court._shoot(own, STAGE_SHOT_POWER, STAGE_SHOT_AIM * side)
		return
	if since < STAGE_GAP_FRAMES:
		return
	if out < STAGE_FROM.x or out > STAGE_FROM.y:
		return
	for rival in court.athletes:
		if rival.team == own.team or rival.keeper or float(rival.tackle_cool) > 0.0 or float(rival.stun) > 0.0:
			continue
		var gap: Vector3 = at - (rival.node as Node3D).global_position
		gap.y = 0.0
		if gap.length() < STAGE_REACH.x or gap.length() > STAGE_REACH.y:
			continue
		rival.intent = gap.normalized()
		own.ginga = 1.0
		court._tackle(rival)
		goal.armado = _frame_no
		print("  futebol: carrinho encenado a %.1f m do gol" % out)
		return

## Why [param keeper] is not drawn in his goal this frame ("" when he is):
## hips between the posts and near the goal line. He may dive for the ball,
## as long as he stays inside the posts.
func _keeper_in_goal(court: Node, keeper: Object) -> String:
	if keeper == null:
		return ""
	var avatar := (keeper.node as Node3D).find_child("SportsAvatar", true, false) as Node3D
	var hips: Vector3 = (keeper.node as Node3D).global_position + Vector3.UP * 0.9
	if avatar != null and avatar.has_meta("motion"):
		hips = load("res://game/avatar/body_collider.gd").bone(avatar.get_meta("motion"), "Hips")
	if absf(hips.z) >= float(court.GOAL_HALF) - KEEPER_POST_MARGIN:
		return "trave z=%.2f" % hips.z
	if absf(hips.x) <= float(court.HALF_LENGTH) - KEEPER_LINE_REACH:
		return "longe da linha x=%.2f" % hips.x
	return ""

## Who stands in the way of the shot ("" when nobody): another outfield
## player close to the striker, or near the line from the striker to the
## goal, hiding the keeper and the ball's flight from the camera.
func _lane_blocked(court: Node, own: Object, keeper: Object) -> String:
	var from: Vector3 = (own.node as Node3D).global_position
	var goal := Vector3(float(court.HALF_LENGTH) * float(court._side(own.team)), 0.0, 0.0)
	var lane := Vector2(goal.x - from.x, goal.z - from.z)
	if lane.length() < 0.01:
		return ""
	for athlete in court.athletes:
		if athlete == own or athlete == keeper:
			continue
		var at: Vector3 = (athlete.node as Node3D).global_position
		var rel := Vector2(at.x - from.x, at.z - from.z)
		# Nobody glued to the striker either: he would fill the foreground
		# and overlap the athlete drawn over the film.
		if rel.length() < STRIKER_ROOM:
			return "colado %s %.1f m" % [(athlete.node as Node).name, rel.length()]
		var along := rel.dot(lane) / lane.length_squared()
		if along < LANE_FROM or along > 1.0:
			continue
		if absf(rel.cross(lane.normalized())) < LANE_HALF_WIDTH:
			return "bloqueio %s" % (athlete.node as Node).name
	return ""
## Whether every logged frame from [param from] up to [param to] had the
## keeper in his goal (frames not logged count as clean); prints why not.
func _keeper_clean(history: Dictionary, from: int, to: int) -> bool:
	var why := {}
	for at in range(from, to):
		var reason := String(history.get(at, ""))
		if not reason.is_empty():
			var kind := reason.get_slice(" ", 0)
			if not why.has(kind):
				why[kind] = "%s (quadro %d de %d)" % [reason, at - from, to - from]
	if not why.is_empty():
		print("    goleiro: ", why.values())
	return why.is_empty()

## Draws every other football athlete at least SOCCER_APART from the
## player's athlete: each one's avatar is shifted sideways, last frame's
## shift taken off first. [param apart] keeps the
## shifts by avatar.
func _keep_apart(court: Node, apart: Dictionary) -> void:
	if _hero == null or not _hero.has_meta("motion"):
		return
	var collider: GDScript = load("res://game/avatar/body_collider.gd")
	var hero_hips: Vector3 = collider.bone(_hero.get_meta("motion"), "Hips")
	for athlete in court.athletes:
		var node: Node3D = athlete.node
		var avatar := node.find_child("SportsAvatar", true, false) as Node3D
		if avatar == null or avatar == _hero or not avatar.has_meta("motion"):
			continue
		var key := avatar.get_instance_id()
		var was: Vector3 = apart.get(key, Vector3.ZERO)
		avatar.global_position -= was
		var away: Vector3 = collider.bone(avatar.get_meta("motion"), "Hips") - hero_hips
		away.y = 0.0
		var want := Vector3.ZERO
		if away.length() < SOCCER_APART:
			var out := away.normalized() if away.length() > 0.01 else node.global_basis.x.normalized()
			want = out * (SOCCER_APART - away.length())
		# Out at once as they close in (they close in gradually, so it never
		# pops); back in eased as they part.
		var now := want if want.length() >= was.length() else was.lerp(want, 0.3)
		avatar.global_position += now
		apart[key] = now
		var drawn: Vector3 = collider.bone(avatar.get_meta("motion"), "Hips") - hero_hips
		drawn.y = 0.0
		apart["menor"] = minf(float(apart.get("menor", INF)), drawn.length())

# --- sinuca: the player's break, the rack opening toward the lens ----------

func _sinuca() -> bool:
	root.get_node("GameConfig").set_meta("sinuca_settings", {"size": 1})
	var game = await _open("res://game/billiards/billiards.tscn")
	_film_camera(42.0)
	var surface: float = game.TABLE.H
	_set_hero(game.actors[0].root)
	var shot := {}
	var trigger := func() -> bool:
		if game.state == "rolling" and game.rules.turn == 0:  # the player's break
			if not shot.has("done"):
				_mark("quebra", true)
			shot.done = true
		return shot.has("done")
	var frame := func() -> void:
		_clean()
		_hide(game, ["aim_line", "ghost", "view_cue", "view_chalk"])
		var labels: Node = game.get_node_or_null("PocketLabels")
		if labels != null:
			labels.visible = false
		# First person hides the shooter's body and cue (the view cue stands
		# in for them): the film shows the player's own athlete with the cue
		# all along, and only them (the rival waits with the cue up, right
		# across the lens).
		for i in game.actors.size():
			var shooter: bool = i == game.rules.turn
			game.actors[i].root.visible = shooter
			game.actors[i].cue.visible = shooter
			if not shooter or game.state != "chalking":
				game.actors[i].chalk_mesh.visible = false
		# The game leaves the player's turn to the player: the computer
		# takes it here, with the game's own choice (the break first).
		if game.state == "aim" and game.rules.turn == 0 and not shot.has("done"):
			game._cpu(DT)
		# From the breaker's right, a little behind and above the table, at
		# 3/4: the athlete stands outside the head rail, both arms in
		# sight (the bridge hand on the cloth, the cue arm drawing back), the
		# cue pointing down the table at the rack. The camera eases toward
		# the rack as it breaks.
		var shooter: Vector3 = game.actors[0].root.global_position
		var down := Vector3(-shooter.x, 0.0, -shooter.z).normalized()  # toward the rack
		var side := down.cross(Vector3.UP)  # the breaker's right
		var push: float = clampf(float(game.state_time) / 1.2, 0.0, 1.0) if shot.has("done") else 0.0
		# Farther out than for the small athlete: the pool players are drawn
		# 1.5x (billiards/motion.gd ATHLETE_SCALE).
		var eye := shooter - down * 0.3 + side * 2.6 + Vector3.UP * (surface + 1.1)
		eye += down * push * 0.3
		var look := shooter + down * lerpf(0.8, 1.4, push) + Vector3.UP * (surface - 0.05)
		_aim(eye, look, 46.0)
	_status = func() -> String:
		return "estado=%s vez=%d" % [game.state, game.rules.turn]
	return await _live("sinuca", trigger, frame, 44, 32, 40.0)

# --- golfe: the player's drive from the first tee -------------------------

func _golfe() -> bool:
	root.get_node("GameConfig").set_meta("golfe_settings", {"course": 0, "holes": 3})
	var game = await _open("res://game/golf/golfe.tscn")
	game.autoplay = true
	for golfer in game.golfers:
		if golfer.own:
			_set_hero(golfer.node)
	_film_camera(40.0)
	var drive := {}
	var focus := [Vector3.INF]
	var trigger := func() -> bool:
		if game.state == "voo" and game.current >= 0 and game.golfers[game.current].own:
			if not drive.has("done"):
				_mark("tacada", true)
			drive.done = true
		return drive.has("done")
	var frame := func() -> void:
		_clean()
		_hide(game, ["_landing_marker", "_slope_grid"])
		for node in _scene.find_children("Facho", "Node3D", true, false):
			(node as Node3D).visible = false
		if game.current < 0 or game.hole_data.is_empty():
			return
		var g = game.golfers[game.current]
		# Only the golfer at the ball (the rival's ball waits on the same tee).
		for other in game.golfers:
			if other != g:
				for part in [other.node, other.ball_mesh, other.club_mesh]:
					if part is Node3D:
						(part as Node3D).visible = false
		var tee: Vector3 = g.node.global_position
		# The golfer stands side-on: the left (+X) toward the target, the
		# face (+Z) toward the ball (movimentos_golfe.gd).
		var basis: Basis = g.node.global_basis
		var forward := Vector3(basis.x.x, 0, basis.x.z).normalized()
		var face := Vector3(basis.z.x, 0, basis.z.z).normalized()
		# Face-on, three-quarters from behind the ball: the whole swing, the
		# fairway opening behind; then the frame follows the ball up.
		var want := tee + forward * 1.7 + Vector3.UP * 1.0
		if drive.has("done"):
			want += forward * 1.2 + Vector3.UP * 0.6  # the finish and the sky
		focus[0] = want if focus[0] == Vector3.INF else (focus[0] as Vector3).lerp(want, 0.05)
		var eye := tee + face * 3.6 - forward * 1.6 + Vector3.UP * 0.95
		_aim(eye, focus[0], 42.0)
	_status = func() -> String:
		return "estado=%s vez=%d" % [game.state, game.current]
	return await _live("golfe", trigger, frame, 44, 34, 90.0)

