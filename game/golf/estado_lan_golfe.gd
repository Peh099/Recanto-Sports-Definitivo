extends RefCounted
## The golf round on LAN as data (game/golf/lan_golfe.gd): what the host
## sends ~20 times a second (pack) and how a guest shows it (apply), and the
## guest's held stick, made safe (clean_input). Golf is turn based, so the
## state is small: whose turn, the aim, the club, the meter, the wind, the
## course clock (where the things passing are) and each golfer's ball, score
## and pose; in the Golfe Caos also the card, the boxes taken and each
## golfer's energy, item and fuse (design/gdd/golfe-caos.md).

## Presses a guest may send (teclas_esportes.gd "golfe"; ver_campo stays on
## the guest's own screen).
const PRESSES := ["tacada", "taco_proximo", "taco_anterior", "especial", "item", "dropar"]
const CHAOS := preload("res://game/golf/caos_golfe.gd")
const STATES := ["inicio", "mira", "forca", "precisao", "bot", "tacada", "voo", "resultado", "fim_buraco", "fim", "corrida"]
## A golfer's own swing step in a race (golfe.gd Golfer.race_phase).
const RACE_PHASES := ["", "espera", "mira", "forca", "precisao", "tacada", "voo", "empurrada"]
const BALL_STATES := ["parada", "voo", "rolando", "buraco", "agua", "fora"]

## The host's round now.
static func pack(court: Node) -> Dictionary:
	var golfers: Array = []
	var swing_targets := {}
	for g in court.golfers:
		if g.anim in ["golfe_swing", "golfe_putt"] and g.swing_target.is_finite():
			swing_targets[golfers.size()] = g.swing_target
		golfers.append([g.ball.pos, g.ball.vel, String(g.ball.state), String(g.ball.lie), g.strokes, g.scores.duplicate(),
			g.holed, g.club, g.anim, g.anim_t, g.node.position, g.node.rotation.y, g.node.visible, g.bot])
	var data := {
		"state": court.state, "current": court.current, "hole": court.hole_index, "aim": court.aim,
		"mark": court.mark, "power": court.power_mark, "wind": court.wind, "golfers": golfers,
		"clock": court.COURSE.clock,
	}
	if not swing_targets.is_empty():
		data["swing_targets"] = swing_targets
	if court.race:
		var racers: Array = []
		for g in court.golfers:
			racers.append([g.race_phase, g.race_aim, g.race_mark, g.race_power, g.points.duplicate(), g.race_place])
		data["race"] = {"golfers": racers, "left": court._race_left if court._race_left < INF else -1.0}
	if court.chaos:
		var rows: Array = []
		for g in court.golfers:
			rows.append([g.energy, g.armed, g.item, g.item_armed, g.fuse, g.bombed, g.shot_item, g.shield])
		data["chaos"] = {"card": court.chaos_card, "boxes": court.boxes_taken(), "golfers": rows}
	return data

## Shows the host's [param data] on a guest's [param court]; anything not
## well formed is ignored.
static func apply(court: Node, data: Dictionary) -> void:
	if not _valid(data, court.golfers.size()):
		return
	var previous_state: String = court.state
	var previous_phase: String = court._phase()
	var previous_current: int = court.current
	var previous_hole: int = court.hole_index
	var previous_aim: Vector3 = court.aim
	var previous_club: int = court.golfers[court.current].club if court.current >= 0 else -1
	var hole := clampi(int(data.hole), 0, court.round_holes - 1)
	court.wind = data.wind
	# The host's card before the hole is built (the guest draws none); a new
	# card on the same hole only changes its look.
	var chaos: Dictionary = _chaos(data, court)
	var card_changed := false
	if not chaos.is_empty() and String(chaos.card) != court.chaos_card:
		court.chaos_card = String(chaos.card)
		card_changed = true
	if hole != court.hole_index:
		court._start_hole(hole)
	elif card_changed:
		court._apply_card_look()
	court.state = String(data.state)
	court.current = clampi(int(data.current), -1, court.golfers.size() - 1)
	court.aim = (data.aim as Vector3).normalized() if (data.aim as Vector3).length() > 0.01 else court.aim
	# The guest's own swing meter runs on its screen; the host's value is
	# taken when the swing step changes.
	var own_swing: bool = court.current >= 0 and court.golfers[court.current].own and court.state in ["forca", "precisao"]
	if not (own_swing and court.state == previous_state and court.current == previous_current):
		court.mark = clampf(float(data.mark), -1.0, 1.0)
	court.power_mark = clampf(float(data.power), 0.0, 1.0)
	# The things passing on the course: where the host has them (the guest's
	# clock runs between states; only a real drift is corrected).
	var clock: Variant = data.get("clock")
	if clock is float and is_finite(clock) and absf(float(clock) - court.COURSE.clock) > 0.2:
		court.COURSE.clock = float(clock)
	var rows: Array = data.golfers
	var swing_targets: Variant = data.get("swing_targets")
	for i in rows.size():
		var row: Array = rows[i]
		var g = court.golfers[i]
		g.ball.pos = row[0]
		g.ball.vel = row[1]
		g.ball.state = String(row[2])
		g.ball.lie = String(row[3])
		g.strokes = int(row[4])
		g.scores = (row[5] as Array).map(func(v): return int(v))
		g.holed = bool(row[6])
		g.club = int(row[7])
		var anim := String(row[8])
		# The pose clock runs here too: only a new clip or a big drift resets it.
		if anim != g.anim or absf(float(row[9]) - g.anim_t) > 0.25:
			g.anim_t = float(row[9])
		g.anim = anim
		var target: Variant = swing_targets.get(i) if swing_targets is Dictionary else null
		g.swing_target = target if target is Vector3 and target.is_finite() else Vector3.INF
		g.node.position = row[10]
		g.node.rotation.y = float(row[11])
		g.node.visible = bool(row[12])
		if bool(row[13]) and g.person:
			# A person who left: the host's bot plays that ball now.
			g.person = false
			g.bot = true
	_apply_race(court, data, own_swing)
	if not chaos.is_empty():
		var extra: Array = chaos.golfers
		for i in extra.size():
			var row: Array = extra[i]
			var g = court.golfers[i]
			g.energy = clampf(float(row[0]), 0.0, 1.0)
			g.armed = bool(row[1])
			g.item = String(row[2]) if String(row[2]) in CHAOS.ITEMS else ""
			g.item_armed = bool(row[3])
			g.fuse = int(row[4])
			g.bombed = bool(row[5])
			g.shot_item = String(row[6]) if String(row[6]) in CHAOS.ITEMS else ""
			g.shield = bool(row[7]) if row.size() > 7 else false
		court.show_boxes_taken(chaos.boxes)
	court.guest_changed(previous_state, previous_current, previous_hole, previous_aim, previous_club, previous_phase)

## The race part of [param data] (each golfer's own swing, points and
## place): on the guest it follows its own golfer, its meter running here.
static func _apply_race(court: Node, data: Dictionary, own_swing: bool) -> void:
	if not court.race or not (data.get("race") is Dictionary):
		return
	var race: Dictionary = data.race
	var rows: Variant = race.get("golfers")
	if not (rows is Array and (rows as Array).size() == court.golfers.size()):
		return
	for row in rows:
		if not (row is Array and (row as Array).size() == 6 and row[0] is String and String(row[0]) in RACE_PHASES and row[1] is Vector3 and row[4] is Array):
			return
	var mine := -1
	for i in court.golfers.size():
		var g = court.golfers[i]
		var row: Array = rows[i]
		var keep_meter: bool = g.own and String(row[0]) == g.race_phase and g.race_phase in ["forca", "precisao"]
		g.race_phase = String(row[0])
		if (row[1] as Vector3).length() > 0.01:
			g.race_aim = (row[1] as Vector3).normalized()
		if not keep_meter:
			g.race_mark = clampf(float(row[2]), -1.0, 1.0)
		g.race_power = clampf(float(row[3]), 0.0, 1.0)
		g.points = (row[4] as Array).map(func(v): return int(v))
		g.race_place = int(row[5])
		if g.own:
			mine = i
	var left := float(race.get("left", -1.0))
	court._race_left = left if left >= 0.0 else INF
	if mine >= 0 and court.state == "corrida":
		# This screen follows its own golfer, whatever the host's "current".
		court.current = mine
		court.aim = court.golfers[mine].race_aim
		court.mark = court.golfers[mine].race_mark
		court.power_mark = court.golfers[mine].race_power

## The Golfe Caos part of [param data], when well formed (else {}).
static func _chaos(data: Dictionary, court: Node) -> Dictionary:
	if not court.chaos or not (data.get("chaos") is Dictionary):
		return {}
	var chaos: Dictionary = data.chaos
	if not (chaos.get("card") is String and (String(chaos.card) in CHAOS.CARDS or String(chaos.card) == "")):
		return {}
	if not (chaos.get("boxes") is Array and chaos.get("golfers") is Array and (chaos.golfers as Array).size() == court.golfers.size()):
		return {}
	for row in chaos.golfers:
		if not (row is Array and (row as Array).size() >= 7 and row[2] is String and row[6] is String):
			return {}
	return chaos

static func _valid(data: Dictionary, count: int) -> bool:
	if not (data.get("state") is String and String(data.state) in STATES):
		return false
	if not (data.get("aim") is Vector3 and data.get("wind") is Vector3 and data.get("golfers") is Array):
		return false
	if not (data.get("current") is int and data.get("hole") is int):
		return false
	var rows: Array = data.golfers
	if rows.size() != count:
		return false
	for row in rows:
		if not (row is Array and (row as Array).size() == 14):
			return false
		if not (row[0] is Vector3 and row[1] is Vector3 and row[2] is String and String(row[2]) in BALL_STATES):
			return false
		if not (row[5] is Array and row[10] is Vector3 and row[8] is String):
			return false
		var pos: Vector3 = row[0]
		if not (pos.is_finite() and (row[10] as Vector3).is_finite()):
			return false
	return true

## A guest's held input, safe to use: {axis: Vector2 within the unit circle}.
static func clean_input(data: Variant) -> Dictionary:
	var raw: Dictionary = data if data is Dictionary else {}
	var axis: Variant = raw.get("axis", Vector2.ZERO)
	var clean: Vector2 = axis if axis is Vector2 and (axis as Vector2).is_finite() else Vector2.ZERO
	return {"axis": clean.limit_length(1.0)}
