extends Node
## Volleyball presentation: HUD, broadcast camera, avatar placement and
## animation, landing marker, callouts, sounds, pause and end screens.
## Reads the match each frame (refresh()); never changes game state.

const VISUAL := preload("res://game/ui/recanto/recanto_theme.gd")
const TUNING := preload("res://game/volleyball/sim/tuning.gd")
const KIND := preload("res://game/volleyball/sim/flight.gd").Kind
const SOUND_HIT := preload("res://game/basketball/audio/pass.ogg")
const SOUND_HARD := preload("res://game/basketball/audio/score.ogg")
const SOUND_BOUNCE := preload("res://game/basketball/audio/bounce.ogg")
const SOUND_WHISTLE := preload("res://game/basketball/audio/steal.ogg")
const AIM := preload("res://game/volleyball/aim_marker.gd")
const CALLOUTS := ["Minha!", "Sua!", "Levanta!", "Pra cima!", "Cuidado!", "Boa!", "Um toque!"]

var match_node: Node3D
var _score: Label
var _sets: Label
var _status: Label
var _event: Label
var _combo: Label
var _stamina: ProgressBar
var _hints: Label
var _pause: PanelContainer
var _end: PanelContainer
var _end_title: Label
var _marker: MeshInstance3D
var _reticle: MeshInstance3D
var _audio: Array[AudioStreamPlayer] = []
var _event_left := 0.0
var _plates: Dictionary = {}
var _camera_focus := Vector3.ZERO
var _aim_marker: Node3D
var _charge: ProgressBar

func setup(owner_match: Node3D) -> void:
	match_node = owner_match
	for i in 4:
		var player := AudioStreamPlayer.new()
		add_child(player)
		_audio.append(player)
	_build_hud()
	_marker = _ring(Color("#fff3da"))
	_marker.visible = false
	_reticle = _ring(Color("#ffd45d"))
	_aim_marker = AIM.new()
	match_node.add_child(_aim_marker)
	for s in match_node.seats:
		var plate := Label3D.new()
		plate.text = s.name
		plate.font_size = 34
		plate.outline_size = 8
		plate.pixel_size = 0.006
		plate.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		plate.modulate = match_node.COLORS[s.team].lightened(0.3)
		plate.position.y = 2.25
		s.node.add_child(plate)
		_plates[s.id] = plate
	_camera_focus = Vector3.ZERO

func _ring(tint: Color) -> MeshInstance3D:
	var torus := TorusMesh.new()
	torus.inner_radius = 0.26
	torus.outer_radius = 0.31
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = tint
	var item := MeshInstance3D.new()
	item.mesh = torus
	item.material_override = mat
	match_node.add_child(item)
	return item

func _build_hud() -> void:
	var canvas := CanvasLayer.new()
	add_child(canvas)
	var ui := Control.new()
	ui.theme = VISUAL.build()
	ui.mouse_filter = Control.MOUSE_FILTER_IGNORE
	canvas.add_child(ui)
	ui.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var top := VBoxContainer.new()
	top.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ui.add_child(top)
	top.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	top.offset_left = -260
	top.offset_right = 260
	top.offset_top = 14
	_score = _label(top, "", 40, VISUAL.CREAM)
	_sets = _label(top, "", 18, VISUAL.MUTED)
	_status = _label(top, "", 20, VISUAL.YELLOW)
	_event = _label(top, "", 24, VISUAL.MINT)
	_combo = _label(ui, "", 30, VISUAL.YELLOW)
	_combo.set_anchors_and_offsets_preset(Control.PRESET_CENTER_LEFT)
	_combo.offset_left = 30
	_stamina = ProgressBar.new()
	VISUAL.meter(_stamina, VISUAL.MINT, 12)
	_stamina.custom_minimum_size.x = 220
	ui.add_child(_stamina)
	_stamina.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT)
	_stamina.offset_left = 26
	_stamina.offset_top = -44
	_stamina.offset_right = 246
	_stamina.offset_bottom = -30
	_charge = ProgressBar.new()
	VISUAL.meter(_charge, VISUAL.YELLOW, 10)
	_charge.custom_minimum_size.x = 160
	ui.add_child(_charge)
	_charge.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	_charge.offset_left = -80
	_charge.offset_right = 80
	_charge.offset_top = 60
	_charge.offset_bottom = 70
	_charge.max_value = 1.0
	_charge.hide()
	_hints = _label(ui, "WASD mover · mouse mirar · Espaço pular · botão esq. tocar (segure) · E levantar · botão dir. mergulho/bloqueio · R saque · Shift lado · Ctrl correr" + ("  ·  Z superataque · X superdefesa" if match_node.TABLE.venue(match_node.map_index).get("chaos", false) else ""), 14, VISUAL.CREAM)
	_hints.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	_hints.offset_top = -26
	_pause = _panel(ui, "VÔLEI", [["Continuar", func(): match_node.paused = false; set_paused(false)],
		["Voltar ao menu", func(): GameConfig.goto_scene("res://game/ui/menu.tscn")]])
	_end = _panel(ui, "", [["Voltar ao menu", func(): GameConfig.goto_scene("res://game/ui/menu.tscn")]])
	_end_title = _end.get_child(0).get_child(0) as Label

func _label(parent: Control, text: String, size: int, tint: Color) -> Label:
	var label := VISUAL.label(text, size, tint, VISUAL.DISPLAY)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.add_theme_color_override("font_outline_color", VISUAL.NIGHT)
	label.add_theme_constant_override("outline_size", 7)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(label)
	return label

func _panel(ui: Control, title: String, buttons: Array) -> PanelContainer:
	var panel := PanelContainer.new()
	ui.add_child(panel)
	panel.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	panel.offset_left = -170
	panel.offset_right = 170
	panel.offset_top = -110
	var box := VBoxContainer.new()
	panel.add_child(box)
	_label(box, title, 34, VISUAL.MINT)
	for entry in buttons:
		var button := Button.new()
		button.text = entry[0]
		VISUAL.button(button)
		button.pressed.connect(entry[1])
		box.add_child(button)
	panel.hide()
	return panel

func set_paused(on: bool) -> void:
	_pause.visible = on
	if on:
		(_pause.find_children("*", "Button", true, false)[0] as Button).grab_focus()

## Called every frame by the match.
func refresh() -> void:
	var m := match_node
	var dt := get_process_delta_time()
	m.ball_node.position = m.ball.position
	if not m.ball.frozen:
		m.ball_node.rotate_x(dt * 9.0)
	_place_athletes(dt)
	_update_camera(dt)
	var ref = m.referee
	_score.text = "%d  ×  %d" % [ref.score[0], ref.score[1]]
	_sets.text = "Sets %d × %d · %s" % [ref.sets[0], ref.sets[1], m.TABLE.venue(m.map_index).title]
	var serving: bool = m.phase == m.Phase.SERVE_PREP
	_status.text = ("Saque: %.0f s" % maxf(0.0, float(TUNING.get_section("saque").relogio) - m.phase_time)) if serving else ""
	_event_left -= dt
	if _event_left <= 0.0:
		_event.text = ""
	var me = m.seat_by_id(m.local_id)
	if me != null:
		_stamina.value = me.body.stamina
		_update_aim(me)
	var landing: Vector3 = m.ball.predict_at_height(m.ball.radius())
	_reticle.visible = not m.ball.frozen and m.phase == m.Phase.LIVE
	_reticle.position = Vector3(landing.x, 0.03, landing.z)
	_reticle.scale = Vector3.ONE * 1.6

func _place_athletes(dt: float) -> void:
	var m := match_node
	for s in m.seats:
		s.node.position = s.body.position
		s.node.visible = s.body.chaos_out <= 0.0 or s.body.position.y > -2.0
		var face: Vector3 = s.body.facing
		# Avatars from avatar_look face +Z in their own space.
		s.node.rotation.y = atan2(face.x, face.z)
		if s.motion == null:
			continue
		var clip := _clip_for(s)
		var once := clip in ["spike", "spike_light", "set", "set_air", "recieve", "serve", "block_hit", "dive", "land", "getup_front", "getup_back"]
		var phase_t := clampf(s.action_time / 0.6, 0.0, 1.0) if once else -1.0
		var grounded: bool = not s.body.airborne and s.body.position.y <= 0.01
		s.motion.animate(clip, dt, 1.0, not once, phase_t, grounded)

func _clip_for(s) -> String:
	var b = s.body
	if b.down > 0.0:
		return "getup_back" if b.on_back else "getup_front"
	if b.diving > 0.0:
		return "dive"
	if s.action != "" and s.action_time < 0.6:
		return s.action
	if b.airborne:
		if b.blocking:
			return "block"
		return "jump_rise" if b.velocity.y > 0.0 else "jump_fall"
	var speed := Vector2(b.velocity.x, b.velocity.z).length()
	if speed > b.max_speed() * 1.05:
		return "sprint"
	if speed > 0.4:
		return "jog"
	return "idle"

func _update_camera(dt: float) -> void:
	var m := match_node
	var me = m.seat_by_id(m.local_id)
	var home_side: float = m.side(me.team) if me != null else 1.0
	var focus := Vector3(m.ball.position.x * 0.35, 0.8, m.ball.position.z * 0.25)
	_camera_focus = _camera_focus.lerp(focus, 1.0 - exp(-3.0 * dt))
	var eye := _camera_focus + Vector3(0, 9.5, home_side * 15.5)
	m.camera.position = m.camera.position.lerp(eye, 1.0 - exp(-4.0 * dt)) if m.camera.position != Vector3.ZERO else eye
	m.camera.look_at(_camera_focus, Vector3.UP)

# --- Events from the match ------------------------------------------------------

func point(winner: int, reason: String) -> void:
	var tag := "PONTO " + ("CASA" if winner == 0 else "VISITANTE")
	if reason != "" and reason != "bola dentro":
		tag += " · " + reason
	_flash(tag, match_node.COLORS[winner])
	whistle()

func banner(text: String, tint: Color) -> void:
	_flash(text, tint)

func _flash(text: String, tint: Color) -> void:
	_event.text = text
	_event.add_theme_color_override("font_color", tint)
	_event_left = 2.2

func finish(winner: int) -> void:
	var me = match_node.seat_by_id(match_node.local_id)
	var won: bool = me != null and me.team == winner
	_end_title.text = "VITÓRIA!" if won else "FIM DE JOGO"
	_end.show()
	(_end.find_children("*", "Button", true, false)[0] as Button).grab_focus()

func land_marker(at: Vector3, landed_in: bool, after_block: bool) -> void:
	_marker.visible = true
	_marker.position = Vector3(at.x, 0.03, at.z)
	_marker.scale = Vector3.ONE * 1.4
	var text := "dentro" if landed_in else ("bloqueio para fora" if after_block else "fora")
	call_text(at + Vector3.UP * 0.6, text, Color("#87f6ee") if landed_in else Color("#ff8755"))
	_play(SOUND_BOUNCE, -4.0)

func call_text(at: Vector3, text: String, tint: Color) -> void:
	match_node.fx.text(at, text, tint, 40)

func combo(team: int, touches: int, kind: int) -> void:
	if kind == KIND.BLOCK or touches <= 0:
		return
	_combo.text = "%d / 3" % touches
	_combo.add_theme_color_override("font_color", match_node.COLORS[team])
	if touches == 3 and (kind == KIND.BUMP or kind == KIND.SET):
		_combo.text = "3 / 3 ✗"

func contact_sound(kind: int, power: float) -> void:
	var hard := kind == KIND.SPIKE and power > 0.7
	_play(SOUND_HARD if hard else SOUND_HIT, lerpf(-8.0, 0.0, clampf(power, 0.0, 1.0)), 0.8 if hard else 1.0)

func whistle() -> void:
	_play(SOUND_WHISTLE, -6.0, 1.6)

func crowd(_kind: String) -> void:
	pass

func callout(seat, index: int) -> void:
	var now := Time.get_ticks_msec() / 1000.0
	seat.callouts = seat.callouts.filter(func(t): return now - float(t) < 8.0)
	if seat.callouts.size() >= 4:
		return
	seat.callouts.append(now)
	match_node.fx.text(seat.body.position + Vector3.UP * 2.6, CALLOUTS[clampi(index, 0, CALLOUTS.size() - 1)], Color("#fff3da"), 36, 0.4, 1.3)

func _play(stream: AudioStream, volume_db: float, pitch := 1.0) -> void:
	if DisplayServer.get_name() == "headless":
		return
	for player in _audio:
		if not player.playing:
			player.stream = stream
			player.volume_db = volume_db
			player.pitch_scale = pitch
			player.play()
			return

## Aim ring under the mouse, serve zone and charge bar for the local player.
func _update_aim(me) -> void:
	var m := match_node
	var aim: Vector3 = m._aim
	var half_team: int = m.REFEREE.team_of_side(aim.z)
	var in_bounds: bool = m.referee.is_in(aim, 0.0)
	_aim_marker.aim_at(aim, m.COLORS[half_team], in_bounds)
	_aim_marker.visible = m.phase != m.Phase.DEAD and m.phase != m.Phase.FINISHED
	var serving: bool = m.phase == m.Phase.SERVE_PREP and m.referee.server_of(m.referee.serving_team) == me.id
	_aim_marker.serve_zone(serving, m.side(me.team), m.half_width, m.half_length, TUNING.get_section("saque"), m._in_serve_zone(me))
	if serving and me.holding_hit and m._in_serve_zone(me):
		_aim_marker.toss_trail(m.toss_preview(me, me.hold / float(TUNING.get_section("toque").carga_max)))
	else:
		_aim_marker.toss_trail(PackedVector3Array())
	var holding: bool = me.holding_hit or me.holding_set
	_charge.visible = holding
	if holding:
		var hold: float = me.hold if me.holding_hit else me.hold_set
		_charge.value = clampf(hold / float(TUNING.get_section("toque").carga_max), 0.0, 1.0)
