extends Node
## Volleyball presentation: HUD, broadcast camera, avatar placement and
## animation, landing marker, callouts, sounds, pause and end screens.
## Reads the match each frame (refresh()); never changes game state.

const VISUAL := preload("res://game/ui/recanto/recanto_theme.gd")
const KEYS := preload("res://game/core/teclas_esportes.gd")
const TUNING := preload("res://game/volleyball/sim/tuning.gd")
const KIND := preload("res://game/volleyball/sim/flight.gd").Kind
## Volleyball's own sounds (tools/audio/gerar_sfx.py): a touch, a spike, the
## ball on the floor and the referee's whistle.
const SOUND_HIT := preload("res://game/audio/sfx/volei/toque.wav")
const SOUND_HARD := preload("res://game/audio/sfx/volei/cortada.wav")
const SOUND_BOUNCE := preload("res://game/audio/sfx/volei/quique.wav")
const SOUND_WHISTLE := preload("res://game/audio/sfx/comum/apito.wav")
const AIM := preload("res://game/volleyball/aim_marker.gd")
const TRAIL := preload("res://game/volleyball/ball_trail.gd")
const ANIMATOR := preload("res://game/volleyball/volley_animation.gd")
const ATHLETE_PHYSICS := preload("res://game/avatar/athlete_physics.gd")
const BODY_GUARD := preload("res://game/avatar/body_guard.gd")
const COLLIDER := preload("res://game/avatar/body_collider.gd")
const CALLOUTS := ["Minha!", "Sua!", "Levanta!", "Pra cima!", "Cuidado!", "Boa!", "Um toque!"]
## Camera modes (C cycles), as in the base game's camera rig: broadcast
## behind the own court, dynamic behind the player, TV side line, high fixed;
## then over the shoulder, chasing the ball and a low cinema corner. All face
## the net from the own side, so WASD (camera-relative) never flips.
const CAMERA_MODES := ["Transmissão", "Dinâmica", "Lateral", "Alta", "Ombro", "Perseguição", "Cinema"]
## Zoom presets (V cycles); the mouse wheel moves between the limits.
const ZOOM_PRESETS := [0.75, 1.0, 1.35]
const ZOOM_LIMITS := Vector2(0.55, 1.7)
const ZOOM_STEP := 0.08
const JUMP_TINT := VISUAL.MINT
const JUMP_FULL := VISUAL.YELLOW
const JUMP_BAM := VISUAL.CORAL
## Modo Caos special: the local player's meter sits in the HUD (over the
## stamina bar); over the others only a PRONTO tag, while the ball is in
## play. Nothing floats over the court in the replay, between points or
## while the match starts.
const SPECIAL_TINT := VISUAL.LAVENDER
const SPECIAL_READY := VISUAL.YELLOW
## Kept between matches of the session.
static var camera_mode := 0
static var camera_zoom := 1.0
static var _zoom_preset := 1

var match_node: Node3D
var _score: Label
var _sets: Label
var _status: Label
var _event: Label
var _combo: Label
var _stamina: ProgressBar
var _end: PanelContainer
var _end_title: Label
var _marker: MeshInstance3D
var _reticle: MeshInstance3D
var _audio: Array[AudioStreamPlayer] = []
var _event_left := 0.0
var _plates: Dictionary = {}
var _name_root: Control
var _camera_focus := Vector3.ZERO
var _aim_marker: Node3D
var _charge: ProgressBar
var _jump: ProgressBar
var _jump_fill: StyleBoxFlat
var _jump_label: Label
var _toast: Label
var _toast_left := 0.0
var _replay_tag: Label
var _chaos_venue := false
var _special: ProgressBar
var _special_fill: StyleBoxFlat
var _special_label: Label
var _camera_look := Vector3.ZERO
var _animator := ANIMATOR.new()
## Colored ribbon behind the ball (ball_trail.gd), live and in the replay.
var _trail: TRAIL
var _trail_prev := Vector3.INF
## Drawn ball = physics ball + this offset: on a touch the ball is drawn on
## the palms that met it, then eases back onto its real flight (BALL_SNAP_EASE s).
var ball_offset := Vector3.ZERO
var _contact_seen := {}
var last_snap := {}
const BALL_SNAP_EASE := 0.09

func setup(owner_match: Node3D) -> void:
	match_node = owner_match
	_chaos_venue = bool(match_node.chaos_mode)
	for i in 4:
		var player := AudioStreamPlayer.new()
		add_child(player)
		_audio.append(player)
	_build_hud()
	_marker = _ring(VISUAL.CREAM)
	_marker.visible = false
	_reticle = _ring(VISUAL.YELLOW)
	_aim_marker = AIM.new()
	match_node.add_child(_aim_marker)
	_trail = TRAIL.new()
	match_node.add_child(_trail)
	var name_canvas := CanvasLayer.new()
	name_canvas.layer = 1
	add_child(name_canvas)
	_name_root = Control.new()
	_name_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	name_canvas.add_child(_name_root)
	_name_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for s in match_node.seats:
		# A gentle camera fill only illuminates athletes, preserving venue lighting.
		for mesh in s.node.find_children("*", "GeometryInstance3D", true, false):
			(mesh as GeometryInstance3D).layers |= 2
		var plate := VISUAL.label(s.name, 16, VISUAL.CREAM, VISUAL.DISPLAY)
		plate.mouse_filter = Control.MOUSE_FILTER_IGNORE
		plate.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		var style := VISUAL.surface(Color(VISUAL.NIGHT, 0.94), 7, 4, match_node.COLORS[s.team])
		style.border_width_left = 3
		style.shadow_color = Color(0, 0, 0, 0.35)
		style.shadow_size = 3
		style.shadow_offset = Vector2(0, 2)
		plate.add_theme_stylebox_override("normal", style)
		_name_root.add_child(plate)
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

## HUD labels track the rendered head, retaining a readable pixel size at
## either end of the court. Keep cards apart and outside the scoreboard.
func _update_nameplates() -> void:
	var m := match_node
	var viewport_size := get_viewport().get_visible_rect().size
	var occupied: Array[Rect2] = []
	for s in m.seats:
		var plate: Label = _plates[s.id]
		var anchor: Vector3 = s.node.global_position + Vector3.UP * 1.8
		if s.motion != null and s.motion.experimental_skeleton != null:
			anchor = ANIMATOR.TOUCH.head_center(s.motion) + Vector3.UP * (ANIMATOR.TOUCH.head_radius() + 0.14)
		plate.visible = s.node.visible and not m.camera.is_position_behind(anchor)
		if not plate.visible:
			continue
		var point: Vector2 = m.camera.unproject_position(anchor)
		plate.visible = Rect2(Vector2.ZERO, viewport_size).has_point(point)
		if not plate.visible:
			continue
		var ready: bool = _chaos_venue and not m.replay.playing and m.phase in [m.Phase.LIVE, m.Phase.TOSSED] and s.energy >= 1.0
		plate.text = ("VOCÊ" if s.id == m.local_id else s.name) + (" · PRONTO" if ready else "")
		plate.size = plate.get_combined_minimum_size()
		var pos := card_position(point, plate.size, occupied, viewport_size)
		plate.position = pos
		occupied.append(Rect2(pos, plate.size))

static func card_position(point: Vector2, size: Vector2, occupied: Array[Rect2], viewport_size: Vector2) -> Vector2:
	var origin := point - Vector2(size.x * 0.5, size.y + 5)
	var pos := origin
	for row in 8:
		var vertical := 0.0 if row == 0 else ceilf(row * 0.5) * (1.0 if row % 2 == 0 else -1.0)
		for col in [0, 1, -1, 2, -2]:
			pos = origin + Vector2(float(col) * (size.x + 8), vertical * (size.y + 8))
			pos.x = clampf(pos.x, 8, maxf(8, viewport_size.x - size.x - 8))
			pos.y = clampf(pos.y, 142, maxf(142, viewport_size.y - size.y - 64))
			var blocked := false
			for rect in occupied:
				if Rect2(pos, size).grow(3).intersects(rect):
					blocked = true
			if not blocked:
				return pos
	return pos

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
	top.add_theme_constant_override("separation", 6)
	ui.add_child(top)
	top.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	top.offset_left = -260
	top.offset_right = 260
	top.offset_top = 12
	var board := VISUAL.hud_panel(VISUAL.LAVENDER, 8)
	board.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	top.add_child(board)
	var board_col := VBoxContainer.new()
	board_col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	board_col.add_theme_constant_override("separation", 2)
	board.add_child(board_col)
	var score_row := HBoxContainer.new()
	score_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	score_row.alignment = BoxContainer.ALIGNMENT_CENTER
	score_row.add_theme_constant_override("separation", 14)
	board_col.add_child(score_row)
	var home_lbl := VISUAL.label("CASA", 20, VISUAL.CORAL, VISUAL.DISPLAY)
	home_lbl.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	score_row.add_child(home_lbl)
	_score = _label(score_row, "", 36, VISUAL.CREAM)
	_score.add_theme_font_override("font", VISUAL.NUMBERS)
	_score.add_theme_constant_override("outline_size", 0)
	var away_lbl := VISUAL.label("VISITANTE", 20, VISUAL.MINT, VISUAL.DISPLAY)
	away_lbl.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	score_row.add_child(away_lbl)
	_sets = _label(board_col, "", 15, VISUAL.MUTED)
	_sets.add_theme_font_override("font", VISUAL.NUMBERS)
	_sets.add_theme_constant_override("outline_size", 0)
	_status = _label(top, "", 20, VISUAL.YELLOW)
	_event = _label(top, "", 24, VISUAL.MINT)
	_combo = _label(ui, "", 24, VISUAL.YELLOW)
	_combo.hide()
	_combo.add_theme_stylebox_override("normal", VISUAL.surface(Color(VISUAL.NIGHT, 0.90), 9, 8, VISUAL.LINE))
	_combo.add_theme_constant_override("outline_size", 0)
	_combo.set_anchors_and_offsets_preset(Control.PRESET_CENTER_LEFT)
	_combo.offset_left = 30
	var bottom_panel := VISUAL.hud_panel(VISUAL.LINE, 8)
	ui.add_child(bottom_panel)
	bottom_panel.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	bottom_panel.grow_vertical = Control.GROW_DIRECTION_BEGIN
	bottom_panel.offset_left = -132
	bottom_panel.offset_right = 132
	bottom_panel.offset_top = -14
	bottom_panel.offset_bottom = -14
	var bottom_col := VBoxContainer.new()
	bottom_col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bottom_col.add_theme_constant_override("separation", 4)
	bottom_panel.add_child(bottom_col)
	if _chaos_venue:
		_special_label = _label(bottom_col, "ESPECIAL", 14, VISUAL.CREAM)
		_special_label.add_theme_constant_override("outline_size", 0)
		_special = ProgressBar.new()
		_special_fill = VISUAL.meter(_special, SPECIAL_TINT, 10)
		_special.max_value = 1.0
		_special.custom_minimum_size.x = 228
		bottom_col.add_child(_special)
	var stam_lbl := VISUAL.label("ESTAMINA", 12, VISUAL.MUTED, VISUAL.DISPLAY)
	stam_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	bottom_col.add_child(stam_lbl)
	_stamina = ProgressBar.new()
	VISUAL.meter(_stamina, VISUAL.MINT, 10)
	_stamina.custom_minimum_size.x = 228
	bottom_col.add_child(_stamina)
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
	# Jump meter: fills while Space is held; gold when full, coral in the BAM window.
	_jump = ProgressBar.new()
	_jump_fill = VISUAL.meter(_jump, JUMP_TINT, 12)
	_jump.custom_minimum_size.x = 200
	_jump.max_value = 1.0
	ui.add_child(_jump)
	_jump.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	_jump.offset_left = -100
	_jump.offset_right = 100
	_jump.offset_top = 96
	_jump.offset_bottom = 108
	_jump.hide()
	_jump_label = _label(ui, "PULO", 16, VISUAL.CREAM)
	_jump_label.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	_jump_label.offset_left = -100
	_jump_label.offset_right = 100
	_jump_label.offset_top = 74
	_jump_label.offset_bottom = 94
	_jump_label.hide()
	_toast = _label(ui, "", 20, VISUAL.CREAM)
	_toast.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT)
	_toast.offset_left = -320
	_toast.offset_right = -24
	_toast.offset_top = -64
	_toast.offset_bottom = -36
	_toast.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_replay_tag = _label(ui, "REPLAY", 22, VISUAL.CREAM)
	_replay_tag.add_theme_stylebox_override("normal", VISUAL.surface(VISUAL.NIGHT, 10, 12, VISUAL.MINT))
	_replay_tag.add_theme_constant_override("outline_size", 0)
	_replay_tag.set_anchors_and_offsets_preset(Control.PRESET_TOP_LEFT)
	_replay_tag.offset_left = 28
	_replay_tag.offset_top = 22
	_replay_tag.offset_right = 300
	_replay_tag.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	_replay_tag.hide()
	_end = _panel(ui, "", [["Voltar ao menu", func(): GameConfig.goto_scene("res://game/ui/menu.tscn")]])
	_end_title = _end.get_child(0).get_child(0) as Label
	# A olympiad match is played once; its panel picks the next sport.
	if match_node.lan != null and match_node.lan.is_host() and not GameConfig.has_meta("olimpiada_em_partida"):
		var restart := Button.new()
		restart.text = "Nova partida LAN"
		VISUAL.button(restart)
		restart.pressed.connect(match_node.lan.restart_match)
		_end.get_child(0).add_child(restart)
		_end.get_child(0).move_child(restart, 1)

func _label(parent: Control, text: String, size: int, tint: Color) -> Label:
	var label := VISUAL.label(text, size, tint, VISUAL.DISPLAY)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.add_theme_color_override("font_outline_color", VISUAL.NIGHT)
	label.add_theme_constant_override("outline_size", 4)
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

func _network_event(kind: String, args: Array) -> void:
	if match_node.lan != null:
		match_node.lan.broadcast_event(kind, args)

## Shows the match's pause menu (match.gd pause_menu) while paused, also when
## another LAN player paused.
func set_paused(on: bool) -> void:
	var menu = match_node.get("pause_menu")
	if menu != null and menu.is_open() != on:
		menu.set_open(on)

## Called every frame by the match.
func refresh() -> void:
	var m := match_node
	var dt := get_process_delta_time()
	_toast_left -= dt
	_toast.visible = _toast_left > 0.0
	if m.replay.playing:
		_show_special(false)
		_show_replay(dt)
		return
	ball_offset *= exp(-dt / BALL_SNAP_EASE)
	_place_athletes(dt)
	_sync_volleyball_guards()
	var drawn: Vector3 = m.ball.position + ball_offset
	for s in m.seats:
		if s.motion != null and s.motion.experimental_skeleton != null and s.node.visible:
			drawn = ANIMATOR.TOUCH.clear_ball(s.motion, drawn, m.ball.radius(), s.body.facing)
	# Body clearance only applies to the current frame. Feeding this
	# displacement back into ball_offset makes the ball keep drifting
	# after it has already left the body.
	if not last_snap.is_empty():
		last_snap["rendered_offset"] = drawn.distance_to(m.ball.position)
	m.ball_node.position = drawn
	if not m.ball.frozen:
		m.ball_node.rotate_x(dt * 9.0)
	# The trail starts when the ball leaves the server's hand (or the toss).
	if m.ball.frozen or not m.ball_node.visible or m.phase in [m.Phase.SERVE_PREP, m.Phase.FINISHED]:
		_trail.clear()
	else:
		_trail.push(drawn, m.ball.velocity.length(), dt, m.camera, m.ball.trail)
	_update_camera(dt)
	_update_nameplates()
	var ref = m.referee
	_combo.visible = ref.touches > 0 and m.phase in [m.Phase.LIVE, m.Phase.TOSSED]
	_score.text = "%d  ×  %d" % [ref.score[0], ref.score[1]]
	_sets.text = "Sets %d × %d · %s%s" % [ref.sets[0], ref.sets[1], m.TABLE.venue(m.map_index).title, " · Caos" if m.chaos_mode else ""]
	var serving: bool = m.phase == m.Phase.SERVE_PREP
	_status.text = ("Saque: %.0f s" % maxf(0.0, float(TUNING.get_section("saque").relogio) - m.phase_time)) if serving else ""
	_event_left -= dt
	if _event_left <= 0.0:
		_event.text = ""
		_event.hide()
	var me = m.seat_by_id(m.local_id)
	if me != null:
		_stamina.value = me.body.stamina
		_update_aim(me)
	var landing: Vector3 = m.ball.predict_at_height(m.ball.radius())
	_reticle.visible = not m.ball.frozen and m.phase == m.Phase.LIVE
	_reticle.position = Vector3(landing.x, 0.03, landing.z)
	_reticle.scale = Vector3.ONE * 1.6
	_show_special(true)

## The Modo Caos special (seat energy, 0..1): the local player's HUD meter
## (hidden when [param live] is false: the replay) and the PRONTO tags of
## the others, shown only with the ball in play.
var _net_obs_cache: Array = []

func _sync_volleyball_guards() -> void:
	var m := match_node
	if _net_obs_cache.is_empty():
		var hw := float(m.half_width)
		var nh := float(m.net_height)
		# Net mesh + top tape + side posts: limbs and head never pass through the net.
		_net_obs_cache = [
			COLLIDER.box(Transform3D(Basis.IDENTITY, Vector3(0.0, nh * 0.5 + 0.35, 0.0)), Vector3(hw + 0.15, maxf(nh * 0.5 - 0.35, 0.45), 0.055), "rede"),
			COLLIDER.box(Transform3D(Basis.IDENTITY, Vector3(-hw - 0.25, nh * 0.55, 0.0)), Vector3(0.08, nh * 0.55, 0.08), "poste_rede"),
			COLLIDER.box(Transform3D(Basis.IDENTITY, Vector3(hw + 0.25, nh * 0.55, 0.0)), Vector3(0.08, nh * 0.55, 0.08), "poste_rede"),
		]
	var nodes: Array = []
	for s in m.seats:
		if s.node != null and is_instance_valid(s.node):
			nodes.append(s.node)
			var g := BODY_GUARD.of(s.node)
			if g != null and not g.has_meta("net_set"):
				g.set_obstacles("rede", _net_obs_cache)
				g.set_meta("net_set", true)
	ATHLETE_PHYSICS.sync_peer_guards(nodes, 2.2)

func _show_special(live: bool) -> void:
	var m := match_node
	if not _chaos_venue:
		return
	var me = m.seat_by_id(m.local_id)
	var hud: bool = live and me != null and m.phase != m.Phase.FINISHED
	_special.visible = hud
	_special_label.visible = hud
	if hud:
		var energy: float = clampf(me.energy, 0.0, 1.0)
		var ready := energy >= 1.0
		_special.value = energy
		_special_fill.bg_color = SPECIAL_READY if ready else SPECIAL_TINT
		_special_label.text = KEYS.fill("volei", "ESPECIAL · PRONTO  {superataque} / {superdefesa}") if ready else "ESPECIAL  %d%%" % roundi(energy * 100.0)
		_special_label.add_theme_color_override("font_color", SPECIAL_READY if ready else VISUAL.CREAM)

func _place_athletes(dt: float) -> void:
	var m := match_node
	var env := {}
	if m.chaos != null:
		var weather = m.chaos.hazards.weather
		if weather.kind == "wind" and weather.left > 0.0:
			env.wind = weather.direction
	for s in m.seats:
		s.node.position = s.body.position
		s.node.visible = s.body.chaos_out <= 0.0 or s.body.position.y > -2.0
		env.serve_toss = m.phase_time if m.phase == m.Phase.TOSSED and s.id == m.referee.server_of(m.referee.serving_team) else -1.0
		_animator.animate(s, dt, m.ball.position, m.referee.clock, m.ball.velocity, env)
		if m.phase == m.Phase.SERVE_PREP and s.id == m.referee.server_of(m.referee.serving_team) and s.motion != null:
			_animator.hold_serve(s.motion, s.node.global_basis.orthonormalized(), m.ball.position)
			ANIMATOR.TOUCH.keep_arms_out(s.motion, s.node.global_basis.orthonormalized())
		_snap_ball_to_hands(s)

## A new touch by seat [param s]: the drawn ball jumps onto the palms that
## met it (its hands are already there, see volley_animation._hands_at).
func _snap_ball_to_hands(s) -> void:
	var contact: Dictionary = s.contact
	if contact.is_empty() or float(_contact_seen.get(s.id, -INF)) == float(contact.clock):
		return
	_contact_seen[s.id] = float(contact.clock)
	if s.motion == null or s.motion.experimental_skeleton == null:
		return
	var safe_contact: Vector3 = ANIMATOR.TOUCH.clear_ball(s.motion, contact.at, match_node.ball.radius(), s.body.facing)
	_animator._contact_hands(s.motion, s.node.global_basis.orthonormalized(), safe_contact, contact)
	ANIMATOR.TOUCH.keep_arms_out(s.motion, s.node.global_basis.orthonormalized())
	var sides: Array = ANIMATOR.touch_sides(int(contact.kind))
	var impact: Vector3 = contact.at
	var out: Vector3 = safe_contact - ANIMATOR.TOUCH.head_center(s.motion)
	if int(contact.kind) == KIND.SPIKE or int(contact.kind) == KIND.DUMP:
		out = ANIMATOR.attack_direction(s.node.global_basis.orthonormalized())
	elif int(contact.kind) == KIND.BLOCK:
		out = ANIMATOR.block_direction(s.node.global_basis.orthonormalized())
	if out.length() < 0.01:
		out = Vector3.UP
	var on_hands: Vector3 = ANIMATOR.TOUCH.ball_on_palms(s.motion, sides, out, match_node.ball.radius(), impact)
	if bool(contact.get("serve", false)):
		# The serving hand was solved against this same center. Rebuilding the
		# center on a fixed palm axis can swing the ball across the head.
		on_hands = safe_contact
	var forearm_contact := int(contact.kind) in [KIND.BUMP, KIND.CAROM]
	var forearms: Array = arms_of(s) if forearm_contact else []
	if forearms.size() == 2:
		var left: Vector3 = (forearms[0].elbow as Vector3).lerp(forearms[0].wrist, 0.68)
		var right: Vector3 = (forearms[1].elbow as Vector3).lerp(forearms[1].wrist, 0.68)
		on_hands = left.lerp(right, 0.5) + Vector3.UP * (match_node.ball.radius() + 0.025)
	on_hands = ANIMATOR.TOUCH.clear_ball(s.motion, on_hands, match_node.ball.radius(), s.body.facing)
	# Apply the alignment relative to the impact position. The render
	# frame may arrive after the ball has already flown past that point.
	ball_offset = (on_hands - impact).limit_length(match_node.ball.radius())
	on_hands = impact + ball_offset
	# Record both the display offset and the actual ball surface gap.
	var gap := 0.0
	var physical_gap := INF
	for side in sides:
		var palm: Vector3 = s.motion.palm_surface(side)[0]
		gap = maxf(gap, absf(on_hands.distance_to(palm) - match_node.ball.radius()))
		physical_gap = minf(physical_gap, absf((contact.at as Vector3).distance_to(palm) - match_node.ball.radius()))
	if sides.size() == 2:
		# Held by one palm when the hands are apart: the nearer one counts.
		gap = minf(absf(on_hands.distance_to(s.motion.palm_surface(-1.0)[0]) - match_node.ball.radius()),
			absf(on_hands.distance_to(s.motion.palm_surface(1.0)[0]) - match_node.ball.radius())) if gap > 0.05 else gap
	if not forearms.is_empty():
		gap = INF
		physical_gap = INF
		for arm in forearms:
			var axis := Geometry3D.get_closest_point_to_segment(contact.at, arm.elbow, arm.wrist)
			physical_gap = minf(physical_gap, absf(axis.distance_to(contact.at) - match_node.ball.radius() - 0.025))
			var drawn_axis := Geometry3D.get_closest_point_to_segment(on_hands, arm.elbow, arm.wrist)
			gap = minf(gap, absf(drawn_axis.distance_to(on_hands) - match_node.ball.radius() - 0.025))
	last_snap = {"seat": s.id, "kind": int(contact.kind), "raw": ball_offset.length(),
		"serve": bool(contact.get("serve", false)),
		"serve_airborne": bool(contact.get("serve_airborne", false)),
		"physical_gap": physical_gap, "gap": gap, "clock": float(contact.clock),
		"travel_since_impact": impact.distance_to(match_node.ball.position)}

## The seat's arms as posed now (world): per side {side, wrist, elbow,
## fingers, palm}; the replay poses them again (_replay_arms).
func arms_of(s) -> Array:
	var arms: Array = []
	if s.motion == null or s.motion.experimental_skeleton == null:
		return arms
	var rig: Skeleton3D = s.motion.experimental_skeleton
	for side in [-1.0, 1.0]:
		var suffix := ".R" if side > 0.0 else ".L"
		var palm: Array = s.motion.palm_surface(side)
		arms.append({"side": side,
			"wrist": rig.to_global(rig.get_bone_global_pose(rig.find_bone("Hand" + suffix)).origin),
			"elbow": rig.to_global(rig.get_bone_global_pose(rig.find_bone("Forearm" + suffix)).origin),
			"fingers": palm[2], "palm": palm[1]})
	return arms

## Poses the arms recorded by arms_of() again, the elbow bending the same way.
func _replay_arms(motion, arms: Array) -> void:
	if motion == null or motion.experimental_skeleton == null:
		return
	motion.stretch_limit = ANIMATOR.REACH_STRETCH
	for arm in arms:
		var side: float = arm.side
		var shoulder: Vector3 = motion.experimental_shoulder(side)
		var pole: Vector3 = arm.elbow - (shoulder + arm.wrist) * 0.5
		motion.reach_experimental_arm(side, arm.wrist, pole, arm.fingers, arm.palm)

## Animation pose of a seat now: [clip, phase (−1 = by time), grounded].
## Also what the replay records.
func pose_of(s) -> Array:
	return _animator.pose(s)

func landing_support_of(s, pose: Array) -> float:
	if pose[0] != "land" or not pose[2]:
		return 0.0
	var velocity: Vector3 = s.body.velocity
	return ANIMATOR.landing_support(float(pose[1]), Vector2(velocity.x, velocity.z).length())

func _update_camera(dt: float) -> void:
	var m := match_node
	var me = m.seat_by_id(m.local_id)
	var home_side: float = m.side(me.team) if me != null else 1.0
	var bp: Vector3 = m.ball.position
	var player: Vector3 = me.body.position if me != null else Vector3.ZERO
	# Include the server beyond the baseline rather than cropping their feet.
	var broadcast_zoom := camera_zoom * (1.10 if m.phase in [m.Phase.SERVE_PREP, m.Phase.TOSSED] else 1.0)
	var focus: Vector3
	var eye: Vector3
	match camera_mode:
		1:  # Dynamic: behind the player, leaning toward the ball.
			var anchor := player.lerp(Vector3(bp.x, 0.0, bp.z), 0.3)
			focus = Vector3(anchor.x, clampf(lerpf(1.2, bp.y, 0.3), 0.8, 3.5), anchor.z - home_side * 1.5)
			eye = Vector3(anchor.x * 0.8, 0.0, anchor.z) + Vector3(0.0, 4.6, home_side * 7.4) * camera_zoom
		2:  # Side line, like a TV broadcast.
			focus = Vector3(0.0, 1.2, 0.0).lerp(Vector3(bp.x, clampf(bp.y, 0.5, 3.0), bp.z), 0.4)
			eye = Vector3(14.5 * camera_zoom + 2.0, 8.5 * camera_zoom, bp.z * 0.3)
		3:  # High and fixed behind the own court: the whole court in view.
			focus = Vector3(0.0, 0.6, -home_side * 1.0)
			eye = Vector3(0.0, 15.0 * camera_zoom, home_side * 17.0 * camera_zoom)
		4:  # Over the shoulder: low behind the player, always facing the net,
			# a little to the right so the body does not hide the ball.
			var ahead := Vector3(player.x, 1.5, player.z - home_side * 3.0)
			focus = ahead.lerp(Vector3(bp.x, clampf(bp.y, 0.8, 4.5), bp.z), 0.35)
			eye = player + Vector3(0.8 * home_side, 2.4, home_side * 4.2) * camera_zoom
			eye.y = maxf(eye.y, 1.6)
		5:  # Chase: rides behind the ball, facing the net from the own side
			# (the heading never flips, so the keys keep their direction).
			var landing: Vector3 = m.ball.predict_at_height(m.ball.radius()) if not m.ball.frozen else bp
			focus = Vector3(bp.x, clampf(bp.y, 0.6, 5.0), bp.z).lerp(Vector3(landing.x, 0.3, landing.z), 0.3)
			eye = Vector3(bp.x * 0.7, maxf(bp.y + 2.2, 3.2), bp.z + home_side * 6.5 * camera_zoom)
			# Never past the own side: the own team stays in the picture.
			eye.z = home_side * maxf(home_side * eye.z, 5.0)
		6:  # Cinema: low from the corner of the own court, wide and dramatic,
			# panning with the ball.
			focus = Vector3(0.0, 1.4, 0.0).lerp(Vector3(bp.x, clampf(bp.y, 0.6, 4.0), bp.z), 0.75)
			eye = Vector3(-(float(m.half_width) + 1.8), 1.3, home_side * (float(m.half_length) + 1.2)) * Vector3(camera_zoom, 1.0, camera_zoom)
		_:  # Broadcast behind the own court (the original volleyball camera).
			focus = Vector3(bp.x * 0.35, 0.8, bp.z * 0.25)
			eye = focus + Vector3(0, 8.3, home_side * 13.6) * broadcast_zoom
	# The chase and shoulder cameras keep up with fast balls and players.
	var follow: float = 6.0 if camera_mode in [4, 5] else 3.0
	_camera_focus = _camera_focus.lerp(focus, 1.0 - exp(-follow * dt))
	if camera_mode == 0:
		eye = _camera_focus + Vector3(0, 8.3, home_side * 13.6) * broadcast_zoom
	m.camera.position = m.camera.position.lerp(eye, 1.0 - exp(-(follow + 1.0) * dt)) if m.camera.position != Vector3.ZERO else eye
	m.camera.look_at(_camera_focus, Vector3.UP)

## Next camera mode (C).
func cycle_camera() -> void:
	camera_mode = (camera_mode + 1) % CAMERA_MODES.size()
	_show_toast("Câmera: " + String(CAMERA_MODES[camera_mode]))

## Next zoom preset (V).
func cycle_zoom() -> void:
	_zoom_preset = (_zoom_preset + 1) % ZOOM_PRESETS.size()
	camera_zoom = float(ZOOM_PRESETS[_zoom_preset])
	_show_toast("Zoom %d%%" % roundi(100.0 / camera_zoom))

## Mouse wheel: [param direction] −1 comes closer, +1 moves away.
func zoom(direction: float) -> void:
	camera_zoom = clampf(camera_zoom + direction * ZOOM_STEP, ZOOM_LIMITS.x, ZOOM_LIMITS.y)
	_show_toast("Zoom %d%%" % roundi(100.0 / camera_zoom))

func _show_toast(text: String) -> void:
	_toast.text = text
	_toast_left = 1.4

# --- Replay ----------------------------------------------------------------------

func replay_started() -> void:
	match_node.fx.replay_active = true
	match_node.fx.clear_feedback()
	_event.hide()
	_event_left = 0.0
	_event.text = ""
	_combo.hide()
	_toast.hide()
	_toast_left = 0.0
	_replay_tag.show()
	_stamina.hide()
	_reticle.visible = false
	_marker.visible = false
	_aim_marker.visible = false
	_charge.hide()
	_jump.hide()
	_jump_label.hide()
	_trail.clear()
	_trail_prev = Vector3.INF
	_camera_look = match_node.replay.focus

func replay_ended() -> void:
	match_node.fx.replay_active = false
	_trail.clear()
	_combo.show()
	_replay_tag.hide()
	_stamina.show()

## Draws the replay frame: ball and athletes from the recording, a slow
## orbit around the spike, and the REPLAY tag blinking.
func _show_replay(dt: float) -> void:
	var m := match_node
	var frame: Dictionary = m.replay.current()
	if frame.is_empty():
		return
	m.ball_node.position = frame.ball
	m.ball_node.rotate_x(dt * 9.0 * m.replay.speed())
	var extra: Dictionary = frame.get("extra", {})
	m.ball_node.visible = bool(extra.get("ball_visible", true))
	if m.chaos != null and extra.has("chaos"):
		m.chaos.show_network_snapshot(extra.lan_chaos) if extra.has("lan_chaos") else m.chaos.show_snapshot(extra.chaos)
	for i in m.seats.size():
		if i >= frame.seats.size():
			break
		var s = m.seats[i]
		var pose: Dictionary = frame.seats[i]
		s.node.position = pose.pos + (pose.get("offset", Vector3.ZERO) as Vector3)
		var face: Vector3 = pose.facing
		s.node.rotation.y = atan2(face.x, face.z)
		var tilt: Vector2 = pose.get("tilt", Vector2.ZERO)
		s.node.rotation.x = tilt.x
		s.node.rotation.z = tilt.y
		if s.motion != null:
			# The replay has no live stride: the clips carry the legs.
			s.motion.gait_weight = 0.0
			s.motion.gait_slide = 0.0
			s.motion.lean = 0.0
			var phase: float = pose.phase
			s.motion.animate(pose.clip, dt * m.replay.speed(), 1.0, phase < 0.0, phase, pose.grounded)
			ANIMATOR.plant_landing_feet(s.motion, s.node, pose.pos, face, float(pose.get("landing_support", 0.0)))
			_replay_arms(s.motion, pose.get("arms", []))
			ANIMATOR.TOUCH.keep_arms_out(s.motion, s.node.global_basis.orthonormalized())
	# Interpolation between two valid contacts must also clear the posed body.
	for s in m.seats:
		if s.motion != null and s.motion.experimental_skeleton != null and s.node.visible:
			m.ball_node.position = ANIMATOR.TOUCH.clear_ball(s.motion, m.ball_node.position, m.ball.radius(), s.body.facing)
	var center: Vector3 = m.replay.focus
	center.y = 1.4
	var angle := lerpf(-0.6, 0.6, m.replay.progress())
	var eye := center + Vector3(7.5, 2.6, 0.0).rotated(Vector3.UP, angle) * camera_zoom
	_camera_look = _camera_look.lerp(frame.ball, 1.0 - exp(-6.0 * dt))
	m.camera.position = m.camera.position.lerp(eye, 1.0 - exp(-5.0 * dt))
	m.camera.look_at(_camera_look.lerp(center, 0.35), Vector3.UP)
	_replay_tag.show()
	_update_nameplates()
	# Replay trail: the speed comes from the recorded positions (game time).
	if m.ball_node.visible:
		var step: float = dt * m.replay.speed()
		var speed: float = 0.0 if _trail_prev == Vector3.INF or step <= 0.0 else m.ball_node.position.distance_to(_trail_prev) / step
		_trail.push(m.ball_node.position, speed, dt, m.camera, int(extra.get("trail", 0)))
		_trail_prev = m.ball_node.position
	else:
		_trail.clear()
		_trail_prev = Vector3.INF

# --- Events from the match ------------------------------------------------------

func point(winner: int, reason: String) -> void:
	_network_event("point", [winner, reason])
	var tag := "PONTO " + ("CASA" if winner == 0 else "VISITANTE")
	if reason != "" and reason != "bola dentro":
		tag += " · " + reason
	_flash(tag, match_node.COLORS[winner])
	whistle(false)

func banner(text: String, tint: Color) -> void:
	_network_event("banner", [text, tint])
	_flash(text, tint)

func _flash(text: String, tint: Color) -> void:
	if match_node.replay.playing:
		return
	_event.show()
	_event.text = text
	_event.add_theme_color_override("font_color", VISUAL.CREAM)
	_event.add_theme_constant_override("outline_size", 0)
	_event.add_theme_stylebox_override("normal", VISUAL.surface(VISUAL.NIGHT, 10, 10, tint))
	_event_left = 2.2

## The end screen every sport shares (game/ui/recanto/fim_de_partida.gd), with
## the sets and [param reward] (progresso_atleta.finish_match's result).
func finish(winner: int, reward := {}) -> void:
	var me = match_node.seat_by_id(match_node.local_id)
	var won: bool = me != null and me.team == winner
	var sets: Array = match_node.referee.sets
	var lan = match_node.lan
	var again := Callable()
	if lan == null:
		again = func(): match_node.restart_local()
	elif lan.is_host():
		again = func(): lan.restart_match()
	preload("res://game/ui/recanto/fim_de_partida.gd").show_end(match_node, {"sport": "volei",
		"outcome": "win" if won else "loss", "score": "CASA  %d × %d  VISITANTE" % [int(sets[0]), int(sets[1])],
		"lines": ["placar em sets"], "reward": reward, "again": again, "waiting": lan != null and not lan.is_host(),
		"back": func():
			GameConfig.set_meta("volei_return", true)
			GameConfig.goto_scene("res://game/ui/menu.tscn")})

func land_marker(at: Vector3, landed_in: bool, after_block: bool) -> void:
	_network_event("land_marker", [at, landed_in, after_block])
	_marker.visible = true
	_marker.position = Vector3(at.x, 0.03, at.z)
	_marker.scale = Vector3.ONE * 1.4
	var text := "dentro" if landed_in else ("bloqueio para fora" if after_block else "fora")
	call_text(at + Vector3.UP * 0.6, text, VISUAL.MINT if landed_in else VISUAL.CORAL)
	_play(SOUND_BOUNCE, -4.0)

func call_text(at: Vector3, text: String, tint: Color) -> void:
	match_node.fx.text(at, text, tint, 40)

func combo(team: int, touches: int, kind: int) -> void:
	_network_event("combo", [team, touches, kind])
	if kind == KIND.BLOCK or touches <= 0:
		return
	_combo.text = "TOQUES  %d / 3" % touches
	_combo.add_theme_color_override("font_color", match_node.COLORS[team])
	if touches == 3 and (kind == KIND.BUMP or kind == KIND.SET):
		_combo.text = "TOQUES  3 / 3 ✗"

func contact_sound(kind: int, power: float) -> void:
	_network_event("contact_sound", [kind, power])
	var hard := kind == KIND.SPIKE and power > 0.7
	# A set is lighter than a pass; a soft spike is a lighter slap.
	var pitch := 1.12 if kind == KIND.SET else (0.92 if kind == KIND.SPIKE else 1.0)
	_play(SOUND_HARD if hard else SOUND_HIT, lerpf(-8.0, 0.0, clampf(power, 0.0, 1.0)), 1.0 if hard else pitch)

func whistle(notify := true) -> void:
	if notify:
		_network_event("whistle", [])
	_play(SOUND_WHISTLE, -6.0)

func crowd(_kind: String) -> void:
	pass

func callout(seat, index: int) -> void:
	var now := Time.get_ticks_msec() / 1000.0
	seat.callouts = seat.callouts.filter(func(t): return now - float(t) < 8.0)
	if seat.callouts.size() >= 4:
		return
	seat.callouts.append(now)
	_network_event("callout", [seat.id, index])
	match_node.fx.text(seat.body.position + Vector3.UP * 2.6, CALLOUTS[clampi(index, 0, CALLOUTS.size() - 1)], VISUAL.CREAM, 36, 0.4, 1.3)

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
	var meter: Dictionary = me.body.jump_meter()
	_jump.visible = meter.charging
	_jump_label.visible = meter.charging
	if meter.charging:
		_jump.value = float(meter.charge)
		_jump_fill.bg_color = JUMP_BAM if meter.bam else (JUMP_FULL if float(meter.charge) >= 1.0 else JUMP_TINT)
		_jump_label.text = "PULO · BAM!" if meter.bam else ("PULO · MÁXIMO" if float(meter.charge) >= 1.0 else "PULO")
	var holding: bool = me.holding_hit or me.holding_set
	_charge.visible = holding
	if holding:
		var hold: float = me.hold if me.holding_hit else me.hold_set
		_charge.value = clampf(hold / float(TUNING.get_section("toque").carga_max), 0.0, 1.0)


