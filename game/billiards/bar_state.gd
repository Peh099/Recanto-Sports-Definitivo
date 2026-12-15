extends RefCounted
## Rules of the bar's interactive objects (bar_life.gd), without nodes: who
## sits where, who holds what, jukebox, TV, lamps and the bottle-cap game.
## The host owns it; the guests receive snapshot() inside the match snapshot.

const TUNING_PATH := "res://game/data/sinuca_bar.json"
const TV_CHANNELS := ["Placar", "Replay", "Aquário", "Jornal do Recanto", "YouTube", "Desligada"]
const LIGHT_MODES := ["Tudo aceso", "Só a mesa", "Penumbra"]
const LAMP_COLORS := [Color("#ffae51"), Color("#49ffce"), Color("#ff674b"), Color("#6fa8ff"), Color("#d58cff")]
const DRINK := "refrigerante"
const SNACK := "petisco"
const TAUNTS := ["aplaudir", "taco", "sino"]
## Where the chairs stand (bar_room.gd _chair), the way each one faces and the
## free spot beside it where its athlete gets up.
const SEATS := [Vector3(3.92, 0, -2.17), Vector3(3.92, 0, -0.99), Vector3(3.92, 0, 0.99), Vector3(3.92, 0, 2.17)]
const SEAT_EXIT_X := 2.95
static var _tuning := {}

var juke_on := true
## Goes up at each song change, so every computer notices it.
var juke_change := 0
var juke_index := 0
var lights := 0
var lamp_color := 0
var tv := 0
var seats := {}
var items := {}
var caps := {}
var best := {"name": "", "score": 0}

## The values of sinuca_bar.json, read once.
static func tuning() -> Dictionary:
	if _tuning.is_empty():
		var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(TUNING_PATH))
		_tuning = parsed if parsed is Dictionary else {}
	return _tuning

static func value(key: String, fallback: float) -> float:
	return float(tuning().get(key, fallback))

## The spot beside seat [param index] where one stands before and after.
static func seat_exit(index: int) -> Vector3:
	return Vector3(SEAT_EXIT_X, 0, SEATS[index].z)

## Yaw of who sits at [param index] (toward the little table).
static func seat_yaw(index: int) -> float:
	return 0.0 if index % 2 == 0 else PI

func seat_of(slot: int) -> int:
	return int(seats.get(slot, -1))

## Applies [param action] of [param slot]; false when it does not fit.
func act(slot: int, action: String, arg := 0) -> bool:
	match action:
		"musica":
			juke_on = true
			juke_index += 1
			juke_change += 1
		"som":
			juke_on = not juke_on
		"tv":
			tv = (tv + 1) % TV_CHANNELS.size()
		"luz":
			lights = (lights + 1) % LIGHT_MODES.size()
		"cor":
			lamp_color = (lamp_color + 1) % LAMP_COLORS.size()
		"sentar":
			if arg < 0 or arg >= SEATS.size() or arg in seats.values() or seats.has(slot): return false
			seats[slot] = arg
		"levantar":
			return seats.erase(slot)
		DRINK, SNACK:
			items[slot] = {"kind": action, "left": int(value("goles", 4))}
		"gole":
			if not items.has(slot): return false
			items[slot].left = int(items[slot].left) - 1
			if items[slot].left <= 0: items.erase(slot)
		"tampinhas":
			caps[slot] = {"left": int(value("tampinhas_por_rodada", 5)), "score": 0}
		"largar_tampinhas":
			return caps.erase(slot)
		_:
			return false
	return true

## Counts a thrown cap. Returns {} when the slot is not playing.
func throw_cap(slot: int, scored: bool, player: String) -> Dictionary:
	if not caps.has(slot) or int(caps[slot].left) <= 0: return {}
	caps[slot].left = int(caps[slot].left) - 1
	if scored: caps[slot].score = int(caps[slot].score) + 1
	var record := int(caps[slot].score) > int(best.score)
	if record: best = {"name": player, "score": int(caps[slot].score)}
	return {"left": caps[slot].left, "score": caps[slot].score, "record": record}

## The slot goes back to the table (its turn) or left the room.
func release(slot: int) -> void:
	seats.erase(slot)
	caps.erase(slot)

func snapshot() -> Dictionary:
	return {"on": juke_on, "change": juke_change, "song": juke_index, "lights": lights, "color": lamp_color,
		"tv": tv, "seats": seats, "items": items, "caps": caps, "best": best}

func apply(data: Dictionary) -> void:
	juke_on = bool(data.get("on", true))
	juke_change = int(data.get("change", 0))
	juke_index = int(data.get("song", 0))
	lights = clampi(int(data.get("lights", 0)), 0, LIGHT_MODES.size() - 1)
	lamp_color = clampi(int(data.get("color", 0)), 0, LAMP_COLORS.size() - 1)
	tv = clampi(int(data.get("tv", 0)), 0, TV_CHANNELS.size() - 1)
	seats = (data.get("seats", {}) as Dictionary).duplicate()
	items = (data.get("items", {}) as Dictionary).duplicate(true)
	caps = (data.get("caps", {}) as Dictionary).duplicate(true)
	best = (data.get("best", {"name": "", "score": 0}) as Dictionary).duplicate()

## Flight of a cap from [param origin] with [param velocity]: the points at
## 60 Hz and whether it fell into the cup standing at [param cup] (its base on
## the counter). It bounces off the counter, the rim and the back shelves; the
## same throw gives the same flight on every computer.
static func cap_flight(origin: Vector3, velocity: Vector3, cup: Vector3) -> Dictionary:
	var points := PackedVector3Array([origin])
	var at := origin
	var v := velocity
	var radius := value("copo_raio", 0.075)
	var rim := cup.y + value("copo_altura", 0.13)
	var dt := 1.0 / 60.0
	for i in 150:
		v.y -= value("tampinha_gravidade", 9.8) * dt
		var next := at + v * dt
		if at.y >= rim and next.y < rim and v.y < 0.0:
			var t := (at.y - rim) / maxf(at.y - next.y, 0.00001)
			var cross := at.lerp(next, t)
			var off := Vector2(cross.x - cup.x, cross.z - cup.z)
			if off.length() <= radius:
				points.append(cross)
				points.append(Vector3(cup.x, cup.y + 0.02, cup.z))
				return {"points": points, "scored": true}
			if off.length() <= radius + 0.025:
				# On the rim: it hops away from the cup.
				var out := off.normalized() * 0.7
				v = Vector3(out.x, 1.1, out.y)
				next = cross + Vector3.UP * 0.002
		# The counter (bar_room.gd _bar): its top and the shelves behind it.
		if next.x < -4.71 and at.y >= cup.y and next.y < cup.y and absf(next.z) < 2.95:
			next.y = cup.y
			v = Vector3(v.x * 0.55, -v.y * 0.42, v.z * 0.55)
		if next.x < -5.16:
			next.x = -5.16
			v.x = absf(v.x) * 0.35
		if next.y < 0.008:
			next.y = 0.008
			v = Vector3(v.x * 0.45, -v.y * 0.35, v.z * 0.45)
		at = next
		points.append(at)
		if v.length() < 0.16 and i > 20: break
	return {"points": points, "scored": false}
