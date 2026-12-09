extends RefCounted
## Only data crosses the wire; never deserialize objects or execute client state.
const SEAT_FIELDS := ["team", "name", "controller", "hold", "hold_set", "holding_hit", "holding_set",
	"hit_used", "set_used", "energy", "action", "action_time", "contact"]

static func fields(object: Object) -> Array[String]:
	var result: Array[String] = []
	for property in object.get_property_list():
		if int(property.usage) & PROPERTY_USAGE_SCRIPT_VARIABLE and int(property.type) in [TYPE_BOOL, TYPE_INT,
			TYPE_FLOAT, TYPE_STRING, TYPE_VECTOR2, TYPE_VECTOR3, TYPE_ARRAY, TYPE_DICTIONARY]:
			# Configuration dictionaries never change during the match.
			if not String(property.name).begins_with("_") or int(property.type) == TYPE_FLOAT or int(property.type) == TYPE_INT:
				result.append(String(property.name))
	return result

static func pack_object(object: Object, keys: Array) -> Dictionary:
	var result := {}
	for key in keys:
		result[key] = object.get(key)
	return result

static func apply_object(object: Object, data: Dictionary, keys: Array) -> void:
	for key in keys:
		if data.has(key):
			object.set(key, data[key])

static func clean_input(data: Dictionary) -> Dictionary:
	var result := {}
	for key in ["move", "stick"]:
		var vector: Variant = data.get(key, Vector2.ZERO)
		result[key] = vector.limit_length(1.0) if vector is Vector2 and vector.is_finite() else Vector2.ZERO
	var aim: Variant = data.get("aim", Vector3.ZERO)
	result.aim = Vector3(clampf(aim.x, -25.0, 25.0), 0, clampf(aim.z, -30.0, 30.0)) if aim is Vector3 and aim.is_finite() else Vector3.ZERO
	for key in ["sprint", "strafe", "jump", "hit", "set", "block"]:
		result[key] = data.get(key, false) == true
	return result

## Script variables of each object script, computed once (fields()).
static var _field_cache := {}

static func cached_fields(object: Object) -> Array[String]:
	var script: Script = object.get_script()
	if not _field_cache.has(script):
		_field_cache[script] = fields(object)
	return _field_cache[script]

## [param object]'s values in [param keys] order: no field names on the wire
## (both ends run the same build, so the order is the same).
static func values(object: Object, keys: Array) -> Array:
	var out := []
	out.resize(keys.size())
	for i in keys.size():
		out[i] = object.get(keys[i])
	return out

static func apply_values(object: Object, data: Variant, keys: Array) -> void:
	if not data is Array or (data as Array).size() != keys.size():
		return
	for i in keys.size():
		object.set(keys[i], data[i])

## One frame of the match for the guests, compact: values only, and no
## hazard pieces (lan_session.gd sends those apart, only when they change).
static func pack(court: Node3D) -> Dictionary:
	var seats: Array = []
	for seat in court.seats:
		seats.append([values(seat, SEAT_FIELDS), values(seat.body, cached_fields(seat.body)),
			values(seat.intent, cached_fields(seat.intent)), seat.node.visible])
	var frame: Dictionary = court.replay.current() if court.replay.playing else {}
	if not frame.is_empty() and court.chaos != null:
		# The replayed hazards go apart, reliable and only what changed
		# (lan_session.gd _send_replay_chaos): all ~900 pieces made each
		# replay frame ~36 KB in 31 unreliable parts, and one lost part lost it.
		frame = frame.duplicate(true)
		frame.extra.erase("chaos")
	return {"phase": court.phase, "time": court.phase_time, "paused": court.paused,
		"ball": values(court.ball, cached_fields(court.ball)), "referee": values(court.referee, cached_fields(court.referee)),
		"seats": seats, "ball_visible": court.ball_node.visible,
		"replay": frame, "focus": court.replay.focus, "progress": court.replay.progress(), "speed": court.replay.speed()}

static func apply(court: Node3D, data: Dictionary) -> void:
	if data.get("seats", []).size() != court.seats.size():
		return
	court.phase = int(data.phase)
	court.phase_time = float(data.time)
	var pause_changed: bool = court.paused != bool(data.paused)
	court.paused = bool(data.paused)
	if pause_changed:
		court.view.set_paused(court.paused)
	# The pause overlay is local; a guest may still leave while everyone is paused.
	apply_values(court.ball, data.ball, cached_fields(court.ball))
	apply_values(court.referee, data.referee, cached_fields(court.referee))
	for i in court.seats.size():
		var seat = court.seats[i]
		var entry: Array = data.seats[i]
		apply_values(seat, entry[0], SEAT_FIELDS)
		seat.controller = "human" if i == court.local_id else ("bot" if entry[0][SEAT_FIELDS.find("controller")] == "bot" else "remote")
		apply_values(seat.body, entry[1], cached_fields(seat.body))
		apply_values(seat.intent, entry[2], cached_fields(seat.intent))
		seat.node.visible = bool(entry[3])
	court.ball_node.visible = bool(data.ball_visible)
	var was_playing: bool = court.replay.playing
	court.replay.network_frame = data.replay
	court.replay.network_progress = float(data.progress)
	court.replay._speed = float(data.speed)
	court.replay.focus = data.focus
	court.replay.playing = not data.replay.is_empty()
	if court.replay.playing != was_playing:
		if court.replay.playing:
			court.view.replay_started()
		else:
			court.view.replay_ended()
		# The Caos event pauses for the replay and goes on where it was,
		# as on the host (match.gd): nothing needs resending after it.
		if court.chaos != null:
			if court.replay.playing:
				court.chaos.begin_replay()
			else:
				court.chaos.end_replay()
	if court.phase == court.Phase.FINISHED and not court.view.get_meta("lan_finished", false):
		court.view.set_meta("lan_finished", true)
		var winner := 0 if int(court.referee.sets[0]) >= court.referee.sets_to_win else 1
		var progress := load("res://game/core/progresso_atleta.gd")
		var own: int = court.seat_by_id(court.local_id).team
		var reward: Dictionary = progress.finish_match(winner == own, {"sport": "volei", "mine": int(court.referee.sets[own]),
			"theirs": int(court.referee.sets[1 - own]), "unit": "sets"})
		court.view.finish(winner, reward)
