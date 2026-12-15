extends RefCounted
## Rules of the bar TV's YouTube channel (bar_youtube.gd), without nodes: the
## room's queue, who watches, the vote to skip and where the video is now.
## Only video ids travel; each computer loads the video from YouTube itself.
## The host owns it; the guests receive snapshot() inside the match snapshot.

const STATE := preload("res://game/billiards/bar_state.gd")
## How a slot watches: in the game's panel, with that panel hidden or paused,
## or in its own web browser.
enum Watch { PANEL = 1, AWAY = 2, OUTSIDE = 3 }
const MAX_START := 86400.0

var queue: Array = []
## {id, by, start} on air; {} when there is none.
var now := {}
## Goes up whenever what is on air changes.
var change := 0
var clock := 0.0
var watching := {}
var votes := {}
## Goes up when a video was skipped because it does not play outside YouTube.
var failures := 0

## {id, start} of a YouTube link or bare video id; {} when it is neither.
static func parse_link(text: String) -> Dictionary:
	var value := text.strip_edges()
	if is_id(value): return {"id": value, "start": 0.0}
	var rx := RegEx.create_from_string("(?i)^(?:https?://)?(?:(?:www|m|music)\\.)?(?:youtu\\.be/|youtube(?:-nocookie)?\\.com/(?:shorts/|live/|embed/|watch\\?(?:[^#\\s]*&)?v=))([A-Za-z0-9_-]{11})(?![A-Za-z0-9_-])")
	var found := rx.search(value)
	if found == null: return {}
	var at := RegEx.create_from_string("[?&#](?:t|start)=(?:(\\d+)h)?(?:(\\d+)m)?(?:(\\d+)s?)?(?:&|#|$)").search(value)
	var start := 0.0
	if at != null: start = at.get_string(1).to_int() * 3600.0 + at.get_string(2).to_int() * 60.0 + at.get_string(3).to_int()
	return {"id": found.get_string(1), "start": clampf(start, 0.0, MAX_START)}

static func is_id(value: String) -> bool:
	return RegEx.create_from_string("^[A-Za-z0-9_-]{11}$").search(value) != null

## Puts a video on the queue; "" when it went in, or why not.
func add(slot: int, id: String, start: float) -> String:
	if not is_id(id) or not is_finite(start): return "Esse link não é de um vídeo do YouTube"
	if queue.size() >= int(STATE.value("video_fila_max", 8)): return "A fila da TV está cheia"
	var own := queue.filter(func(entry): return int(entry.by) == slot).size()
	if own >= int(STATE.value("video_por_pessoa", 3)): return "Você já tem %d vídeos na fila" % own
	queue.append({"id": id, "by": slot, "start": clampf(start, 0.0, MAX_START)})
	if now.is_empty(): advance()
	return ""

## The next of the queue goes on air (or nothing).
func advance() -> void:
	now = queue.pop_front() if not queue.is_empty() else {}
	clock = float(now.get("start", 0.0))
	votes.clear()
	change += 1

func watch(slot: int, how: int) -> void:
	if how in Watch.values(): watching[slot] = how
	else: leave(slot)

## The slot turned its TV off or left the room; its vote goes too.
func leave(slot: int) -> void:
	watching.erase(slot)
	votes.erase(slot)
	_count()

## Whoever is seeing the video now.
func audience() -> Array:
	return watching.keys().filter(func(slot): return watching[slot] != Watch.AWAY)

## The slot whose player tells the host where the video is; -1 for none.
func reporter() -> int:
	var seen := watching.keys().filter(func(slot): return watching[slot] == Watch.PANEL)
	return int(seen.min()) if not seen.is_empty() else -1

func votes_needed() -> int:
	return maxi(1, floori(audience().size() / 2.0) + 1)

## Only who has the TV on votes. True when the vote counted.
func vote(slot: int) -> bool:
	if now.is_empty() or slot not in audience() or votes.has(slot): return false
	votes[slot] = true
	_count()
	return true

func _count() -> void:
	if not now.is_empty() and not votes.is_empty() and votes.size() >= votes_needed(): advance()

## What the reporter's player says about video number [param of_change]:
## "tempo" (now at [param seconds]), "fim" or "erro". False when it is ignored.
func report(slot: int, kind: String, of_change: int, seconds := 0.0) -> bool:
	if now.is_empty() or of_change != change or slot != reporter(): return false
	match kind:
		"tempo":
			if not is_finite(seconds): return false
			clock = clampf(seconds, 0.0, MAX_START)
		"fim": advance()
		"erro":
			failures += 1
			advance()
		_: return false
	return true

## Moves the video's clock; it waits while nobody watches.
func tick(dt: float) -> void:
	if not now.is_empty() and not audience().is_empty(): clock += dt

func snapshot() -> Dictionary:
	return {"queue": queue, "now": now, "change": change, "clock": clock, "watching": watching, "votes": votes, "failures": failures}

func apply(data: Dictionary) -> void:
	queue = (data.get("queue", []) as Array).duplicate(true)
	now = (data.get("now", {}) as Dictionary).duplicate()
	if not is_id(String(now.get("id", ""))): now = {}
	change = int(data.get("change", 0))
	clock = float(data.get("clock", 0.0))
	watching = (data.get("watching", {}) as Dictionary).duplicate()
	votes = (data.get("votes", {}) as Dictionary).duplicate()
	failures = int(data.get("failures", 0))
