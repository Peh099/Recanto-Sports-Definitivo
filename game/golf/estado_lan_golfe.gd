extends RefCounted
## The golf round on LAN as data (game/golf/lan_golfe.gd): what the host
## sends ~20 times a second (pack) and how a guest shows it (apply), and the
## guest's held stick, made safe (clean_input). Golf is turn based, so the
## state is small: whose turn, the aim, the club, the meter, the wind, the
## course clock (where the things passing are) and each golfer's ball, score
## and pose.

## Presses a guest may send (teclas_esportes.gd "golfe"; ver_campo stays on
## the guest's own screen).
const PRESSES := ["tacada", "taco_proximo", "taco_anterior"]
const STATES := ["inicio", "mira", "forca", "precisao", "bot", "tacada", "voo", "resultado", "fim_buraco", "fim"]
const BALL_STATES := ["parada", "voo", "rolando", "buraco", "agua", "fora"]

## The host's round now.
static func pack(court: Node) -> Dictionary:
	var golfers: Array = []
	for g in court.golfers:
		golfers.append([g.ball.pos, g.ball.vel, String(g.ball.state), String(g.ball.lie), g.strokes, g.scores.duplicate(),
			g.holed, g.club, g.anim, g.anim_t, g.node.position, g.node.rotation.y, g.node.visible, g.bot])
	return {
		"state": court.state, "current": court.current, "hole": court.hole_index, "aim": court.aim,
		"mark": court.mark, "power": court.power_mark, "wind": court.wind, "golfers": golfers,
		"clock": court.COURSE.clock,
	}

## Shows the host's [param data] on a guest's [param court]; anything not
## well formed is ignored.
static func apply(court: Node, data: Dictionary) -> void:
	if not _valid(data, court.golfers.size()):
		return
	var previous_state: String = court.state
	var previous_current: int = court.current
	var previous_hole: int = court.hole_index
	var previous_aim: Vector3 = court.aim
	var previous_club: int = court.golfers[court.current].club if court.current >= 0 else -1
	var hole := clampi(int(data.hole), 0, court.round_holes - 1)
	court.wind = data.wind
	if hole != court.hole_index:
		court._start_hole(hole)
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
		g.node.position = row[10]
		g.node.rotation.y = float(row[11])
		g.node.visible = bool(row[12])
		if bool(row[13]) and g.person:
			# A person who left: the host's bot plays that ball now.
			g.person = false
			g.bot = true
	court.guest_changed(previous_state, previous_current, previous_hole, previous_aim, previous_club)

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
