extends Control
## What the bar's TV shows (bar_state.gd TV_CHANNELS): the score, the last
## shot seen from above, an aquarium, the room's silly news or whose YouTube
## video is on (never the video: bar_youtube.gd shows it). Drawn in a small
## viewport whose picture is the screen on the wall.

const PHYSICS := preload("res://game/billiards/physics.gd")
const TABLE := preload("res://game/billiards/table.gd")
const V := preload("res://game/ui/recanto/recanto_theme.gd")
const SIZE := Vector2i(618, 300)
const RECORD_STEP := 1.0 / 30.0
const RECORD_MAX := 900
const NEWS := ["Previsão do tempo: chove bola na caçapa",
	"Giz em alta: cubinho azul vale ouro no salão",
	"Cachorro do bar segue invicto no cochilo",
	"Especialistas alertam: mirar ajuda a acertar",
	"Bola 8 pede respeito e sai por último"]

var game: Node
var channel := 0
var clock := 0.0
## The last finished shot and the one being recorded: one PackedVector2Array
## per frame with every ball (INF when it is off the table).
var replay: Array[PackedVector2Array] = []
var _recording: Array[PackedVector2Array] = []
var _record_wait := 0.0
var _was_rolling := false

## Records the balls while they roll; works on the host and on the guests.
func record(dt: float, balls: Array, rolling: bool) -> void:
	if rolling:
		if not _was_rolling:
			_recording = []
			_record_wait = 0.0
		_record_wait -= dt
		if _record_wait <= 0.0 and _recording.size() < RECORD_MAX:
			_record_wait += RECORD_STEP
			var frame := PackedVector2Array()
			for ball in balls:
				frame.append(ball.p if ball.live else Vector2.INF)
			_recording.append(frame)
	elif _was_rolling and _recording.size() > 1:
		replay = _recording
		_recording = []
	_was_rolling = rolling

func _text(value: String, at: Vector2, pixels: int, tint: Color, width := float(SIZE.x), face: Font = V.DISPLAY) -> void:
	draw_string(face, at, value, HORIZONTAL_ALIGNMENT_CENTER, width, pixels, tint)

func _draw() -> void:
	var full := Rect2(Vector2.ZERO, SIZE)
	match channel:
		0: _draw_score(full)
		1: _draw_replay(full)
		2: _draw_fish(full)
		3: _draw_news(full)
		4: _draw_youtube(full)
		_: draw_rect(full, Color("#070b0d"))

func _draw_score(full: Rect2) -> void:
	draw_rect(full, Color("#10252d"))
	if game == null: return
	_text("MESA DO RECANTO", Vector2(0, 46), 30, V.YELLOW)
	var half := SIZE.x * 0.5
	_text("EQUIPE 1", Vector2(0, 96), 28, V.CORAL, half)
	_text("EQUIPE 2", Vector2(half, 96), 28, V.MINT, half)
	_text(str(int(game.rules.scores[0])), Vector2(0, 205), 104, V.CREAM, half, V.NUMBERS)
	_text(str(int(game.rules.scores[1])), Vector2(half, 205), 104, V.CREAM, half, V.NUMBERS)
	var turn: int = game.rules.turn
	var line := "Equipe %d venceu!" % (game.rules.winner + 1) if game.rules.winner >= 0 else "Na tacada: %s" % (game.names[turn] if turn < game.names.size() else "")
	_text(line, Vector2(0, 268), 28, V.CREAM)

func _draw_replay(full: Rect2) -> void:
	draw_rect(full, Color("#4a2a1c"))
	var scale_px := (SIZE.x - 70.0) / (PHYSICS.HALF.y * 2.0)
	var center := Vector2(SIZE) * 0.5
	var half := Vector2(PHYSICS.HALF.y, PHYSICS.HALF.x) * scale_px
	draw_rect(Rect2(center - half, half * 2.0), Color("#1b7f63"))
	for hole: Vector2 in PHYSICS.POCKETS:
		draw_circle(center + Vector2(hole.y, hole.x) * scale_px, 13.0, Color("#0b0d0f"))
	if replay.is_empty():
		_text("Sem tacada para mostrar", center + Vector2(-center.x, 10), 30, V.CREAM)
		return
	# It plays, rests a second on the last picture and starts over.
	var length := replay.size() * RECORD_STEP
	var at := fmod(clock, length + 1.2)
	var frame := replay[mini(int(at / RECORD_STEP), replay.size() - 1)]
	for id in frame.size():
		if not frame[id].is_finite(): continue
		var spot := center + Vector2(frame[id].y, frame[id].x) * scale_px
		var tint: Color = TABLE.POOL_COLORS[id if id <= 8 else id - 8]
		draw_circle(spot, 9.5, V.CREAM if id > 8 else tint)
		if id > 8: draw_circle(spot, 6.0, tint)
	if fmod(clock, 1.0) < 0.6: draw_circle(Vector2(28, 22), 7.0, V.CORAL)
	draw_string(V.DISPLAY, Vector2(42, 31), "REPLAY", HORIZONTAL_ALIGNMENT_LEFT, -1, 24, V.CREAM)

func _draw_fish(full: Rect2) -> void:
	draw_rect(full, Color("#0d5f8a"))
	draw_rect(Rect2(0, 250, SIZE.x, 50), Color("#d9b877"))
	for i in 7:
		var x := 40.0 + i * 90.0
		for k in 5:
			draw_line(Vector2(x + sin(clock + i + k * 0.6) * 6.0, 255 - k * 20), Vector2(x + sin(clock + i + (k + 1) * 0.6) * 6.0, 235 - k * 20), Color("#2c9c5c"), 7.0)
	for i in 6:
		var way := 1.0 if i % 2 == 0 else -1.0
		var span := SIZE.x + 120.0
		var x := fposmod(clock * (34.0 + i * 9.0) * way + i * 137.0, span) - 60.0
		var at := Vector2(x, 45.0 + i * 33.0 + sin(clock * 1.7 + i) * 8.0)
		var tint: Color = [V.CORAL, V.YELLOW, V.MINT][i % 3]
		var wag := sin(clock * 9.0 + i) * 5.0
		draw_colored_polygon(PackedVector2Array([at - Vector2(16 * way, 0), at - Vector2(38 * way, 14 + wag), at - Vector2(38 * way, -14 + wag)]), tint)
		draw_set_transform(at, 0.0, Vector2(1.0, 0.6))
		draw_circle(Vector2.ZERO, 24.0, tint)
		draw_set_transform(Vector2.ZERO)
		draw_circle(at + Vector2(12 * way, -3), 4.0, Color.WHITE)
		draw_circle(at + Vector2(13 * way, -3), 2.0, Color.BLACK)
	for i in 12:
		draw_arc(Vector2(50.0 + i * 47.0 + sin(clock + i) * 5.0, fposmod(250.0 - clock * (25.0 + i * 3.0) - i * 40.0, 250.0)), 4.0, 0, TAU, 10, Color(1, 1, 1, 0.55), 1.5)

func _draw_news(full: Rect2) -> void:
	draw_rect(full, Color("#23386b"))
	for i in 5: draw_rect(Rect2(i * 130.0 + fmod(clock * 8.0, 130.0) - 130.0, 0, 60, 226), Color("#2b4580"))
	# The presenter: a cue ball with a tie.
	var head := Vector2(SIZE.x * 0.5, 112 + sin(clock * 2.0) * 3.0)
	draw_rect(Rect2(head + Vector2(-75, 58), Vector2(150, 70)), Color("#2a2431"))
	draw_colored_polygon(PackedVector2Array([head + Vector2(-9, 58), head + Vector2(9, 58), head + Vector2(14, 104), head + Vector2(0, 116), head + Vector2(-14, 104)]), V.CORAL)
	draw_circle(head, 62.0, V.CREAM)
	for side in [-1, 1]: draw_circle(head + Vector2(side * 21, -12), 7.0, Color("#202028"))
	draw_set_transform(head + Vector2(0, 22), 0.0, Vector2(1.0, 0.25 + 0.5 * absf(sin(clock * 8.0))))
	draw_circle(Vector2.ZERO, 15.0, Color("#8a2f35"))
	draw_set_transform(Vector2.ZERO)
	draw_string(V.DISPLAY, Vector2(18, 36), "JORNAL DO RECANTO", HORIZONTAL_ALIGNMENT_LEFT, -1, 25, V.YELLOW)
	draw_rect(Rect2(0, 232, SIZE.x, 68), V.CORAL)
	_text(NEWS[int(clock / 5.0) % NEWS.size()], Vector2(8, 274), 23, Color.WHITE, SIZE.x - 16.0)

func _draw_youtube(full: Rect2) -> void:
	draw_rect(full, Color("#16202b"))
	if game == null: return
	if game.bar.youtube.watching and not game.bar.youtube.menu.visible:
		# The player is in front of it: only the side bars show.
		draw_rect(full, Color.BLACK)
		return
	_text("TV DA GALERA", Vector2(0, 62), 36, V.YELLOW)
	var video = game.bar.youtube.state
	var waiting: bool = video.now.is_empty()
	for i in 9:
		var tall := 10.0 if waiting or video.audience().is_empty() else 22.0 + 52.0 * absf(sin(clock * (2.1 + i * 0.37) + i))
		draw_rect(Rect2(SIZE.x * 0.5 - 130.0 + i * 30.0, 172.0 - tall, 20.0, tall), [V.CORAL, V.YELLOW, V.MINT][i % 3])
	_text(game.bar.youtube.summary(), Vector2(10, 218), 26, V.CREAM, SIZE.x - 20.0)
	_text("Chegue perto para pôr um vídeo" if waiting else "Chegue perto para assistir", Vector2(0, 266), 22, V.MUTED)
