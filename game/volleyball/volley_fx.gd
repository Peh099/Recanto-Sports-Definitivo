extends Node3D
## Volleyball feedback effects (design/gdd/volei-mecanicas.md §9 and
## volei-caos.md): floor rings, bursts, a big-spike flash, floor gust,
## speed lines, floating text, camera shake and slow motion.

const VISUAL := preload("res://game/ui/recanto/recanto_theme.gd")

var camera: Camera3D
var _shake := 0.0
var _camera_base := Transform3D.IDENTITY
var _slow_left := 0.0
## Effects log for the instant replay: {t: rally clock, name, args}, the last
## log_keep seconds; the replay calls them again at their time (replay()).
var effect_log: Array = []
var log_keep := 5.0
var logging := true
var replay_active := false
var _last_text_at := -10000
var _last_text := ""
## Rally clock source (the match's referee.clock); null = no log.
signal network_effect(kind: String, args: Array)

var clock: Callable

func _log(name: String, args: Array) -> void:
	if not logging or not clock.is_valid():
		return
	var wire_args := args.duplicate()
	if name == "spawn":
		wire_args[0] = (args[0] as Script).resource_path
	network_effect.emit(name, wire_args)
	var now: float = clock.call()
	effect_log.append({"t": now, "name": name, "args": args})
	while effect_log.size() > 0 and now - float(effect_log[0].t) > log_keep:
		effect_log.pop_front()

## Plays the logged effects with t in ([param from], [param to]] again
## (replay), without logging them.
func replay(from: float, to: float) -> void:
	logging = false
	for entry in effect_log:
		var t := float(entry.t)
		if t > from and t <= to and String(entry.name) != "text":
			callv(String(entry.name), entry.args)
	logging = true

## A one-off scene effect (e.g. the super attack crater): an instance of
## [param script] at [param at], logged for the replay.
func spawn(script: Script, at: Vector3) -> Node3D:
	_log("spawn", [script, at])
	var node: Node3D = script.new()
	add_child(node)
	node.position = at
	return node

## Expanding floor ring at [param at] (radius in metres).
func ring(at: Vector3, radius: float, tint: Color, seconds := 0.45, height := 0.03) -> void:
	_log("ring", [at, radius, tint, seconds, height])
	var torus := TorusMesh.new()
	torus.inner_radius = 0.9
	torus.outer_radius = 1.0
	torus.rings = 32
	torus.ring_segments = 6
	var item := _unshaded(torus, tint)
	item.position = Vector3(at.x, height, at.z) if height >= 0.0 else at
	item.scale = Vector3(radius * 0.3, 0.12, radius * 0.3)
	var grow := create_tween().set_parallel(true)
	grow.tween_property(item, "scale", Vector3(radius, 0.12, radius), seconds).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	grow.tween_property(item, "transparency", 1.0, seconds)
	grow.chain().tween_callback(item.queue_free)

## Ring held in place for [param seconds] (target markers).
func marker(at: Vector3, radius: float, tint: Color, seconds: float) -> MeshInstance3D:
	_log("marker", [at, radius, tint, seconds])
	var torus := TorusMesh.new()
	torus.inner_radius = 0.92
	torus.outer_radius = 1.0
	torus.rings = 40
	var item := _unshaded(torus, tint)
	item.position = Vector3(at.x, 0.04, at.z)
	item.scale = Vector3(radius, 0.1, radius)
	var pulse := create_tween()
	pulse.tween_interval(seconds)
	pulse.tween_callback(item.queue_free)
	return item

## Burst of small sparks.
func burst(at: Vector3, tint: Color, amount := 14, spread := 1.6) -> void:
	_log("burst", [at, tint, amount, spread])
	var speck := SphereMesh.new()
	speck.radius = 0.05
	speck.height = 0.1
	speck.radial_segments = 6
	speck.rings = 3
	for i in amount:
		var spark := _unshaded(speck, tint)
		spark.position = at
		var angle := TAU * i / amount
		var out := Vector3(cos(angle), 0.6 + (i % 3) * 0.3, sin(angle)) * spread * (0.6 + (i % 4) * 0.15)
		var fly := create_tween().set_parallel(true)
		fly.tween_property(spark, "position", at + out, 0.4).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		fly.tween_property(spark, "scale", Vector3.ONE * 0.1, 0.4)
		fly.chain().tween_callback(spark.queue_free)

## Bright flash streak along [param direction] for strong spikes.
func big_spike(at: Vector3, direction: Vector3, tint: Color) -> void:
	_log("big_spike", [at, direction, tint])
	var beam := CylinderMesh.new()
	beam.top_radius = 0.02
	beam.bottom_radius = 0.18
	beam.height = 3.2
	var item := _unshaded(beam, tint)
	item.position = at + direction.normalized() * 1.6
	if direction.length() > 0.01:
		item.look_at_from_position(item.position, at + direction * 10.0, Vector3.UP if absf(direction.normalized().y) < 0.95 else Vector3.RIGHT)
		item.rotate_object_local(Vector3.RIGHT, PI * 0.5)
	var fade := create_tween().set_parallel(true)
	fade.tween_property(item, "transparency", 1.0, 0.3)
	fade.tween_property(item, "scale", Vector3(0.3, 1.2, 0.3), 0.3)
	fade.chain().tween_callback(item.queue_free)
	burst(at, tint, 16, 1.2)

## Impact flash at the hand on a hard spike (volei.json impacto): a bright
## core in [param tint] that pops and fades while the match holds its brief
## hit-stop, with a white rim. [param strength] 1 = hard, 2 = very hard.
func impact(at: Vector3, tint: Color, strength := 1.0) -> void:
	_log("impact", [at, tint, strength])
	var size := 0.55 + 0.35 * strength
	for layer in 2:
		var ball := SphereMesh.new()
		ball.radius = 0.5
		ball.height = 1.0
		ball.radial_segments = 16
		ball.rings = 8
		var item := _unshaded(ball, VISUAL.CREAM if layer == 0 else tint)
		item.position = at
		item.scale = Vector3.ONE * (0.25 if layer == 0 else 0.4)
		var grow := size * (0.7 if layer == 0 else 1.25)
		var seconds := 0.16 + 0.06 * strength + 0.06 * layer
		var pop := create_tween().set_parallel(true)
		pop.tween_property(item, "scale", Vector3.ONE * grow, seconds).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT)
		pop.tween_property(item, "transparency", 1.0, seconds).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		pop.chain().tween_callback(item.queue_free)
	burst(at, tint, int(14 + 8 * strength), 1.0 + 0.5 * strength)

## Dust gust on the floor.
func floor_gust(at: Vector3, tint := VISUAL.CREAM) -> void:
	_log("floor_gust", [at, tint])
	for k in 3:
		ring(at, 1.2 + k * 0.6, Color(tint, 0.55), 0.5 + k * 0.1)

## Speed lines around a point (short streaks).
func speed_lines(at: Vector3, tint: Color) -> void:
	_log("speed_lines", [at, tint])
	var streak := BoxMesh.new()
	streak.size = Vector3(0.03, 0.03, 0.9)
	for i in 8:
		var item := _unshaded(streak, tint)
		var angle := TAU * i / 8.0
		item.position = at + Vector3(cos(angle), (i % 3) * 0.3, sin(angle)) * 0.8
		item.rotation.y = -angle
		var fade := create_tween().set_parallel(true)
		fade.tween_property(item, "position", item.position + Vector3(cos(angle), 0, sin(angle)) * 0.8, 0.3)
		fade.tween_property(item, "transparency", 1.0, 0.3)
		fade.chain().tween_callback(item.queue_free)

## Live messages must not linger into the slow-motion replay.
func clear_feedback() -> void:
	for child in get_children():
		if child is Label3D:
			child.hide()
			remove_child(child)
			child.queue_free()

## Floating text above [param at], capped and deduplicated for readability.
func text(at: Vector3, value: String, tint: Color, size := 46, rise := 0.9, seconds := 1.0) -> void:
	if replay_active:
		return
	var now := Time.get_ticks_msec()
	if now - _last_text_at < 350 or (value == _last_text and now - _last_text_at < 1000):
		return
	_last_text_at = now
	_last_text = value
	var active: Array = get_children().filter(func(child): return child is Label3D)
	while active.size() >= 2:
		var old: Node = active.pop_front()
		(old as Label3D).hide()
		remove_child(old)
		old.queue_free()
	var label := Label3D.new()
	label.text = value.to_upper()
	label.font_size = mini(size, 26)
	VISUAL.world_label(label, tint)
	label.outline_size = 5
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.no_depth_test = true
	label.fixed_size = true
	label.pixel_size = 0.0011
	label.position = at
	add_child(label)
	var float_up := create_tween().set_parallel(true)
	float_up.tween_property(label, "position", at + Vector3.UP * rise, seconds)
	float_up.tween_property(label, "modulate:a", 0.0, seconds * 0.4).set_delay(seconds * 0.6)
	float_up.chain().tween_callback(label.queue_free)

## Camera shake of [param strength] (0..1).
func shake(strength: float) -> void:
	_log("shake", [strength])
	_shake = maxf(_shake, strength)

## Slow motion for [param seconds] real time.
func slow_motion(seconds: float, scale := 0.35) -> void:
	_slow_left = seconds
	Engine.time_scale = scale

func _process(delta: float) -> void:
	if _slow_left > 0.0:
		_slow_left -= delta / maxf(Engine.time_scale, 0.05)
		if _slow_left <= 0.0:
			Engine.time_scale = 1.0
	if camera != null and _shake > 0.0:
		_shake = maxf(0.0, _shake - delta * 2.4)
		var jolt := Vector3(randf_range(-1, 1), randf_range(-1, 1), 0) * 0.12 * _shake * _shake
		camera.h_offset = jolt.x
		camera.v_offset = jolt.y

func _exit_tree() -> void:
	Engine.time_scale = 1.0

func _unshaded(mesh: Mesh, tint: Color) -> MeshInstance3D:
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = tint
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	var item := MeshInstance3D.new()
	item.mesh = mesh
	item.material_override = mat
	item.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(item)
	return item
