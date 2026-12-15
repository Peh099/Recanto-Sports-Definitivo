extends Node
## The YouTube channel of the bar's TV: the menu to put a video on, the room's
## queue and the player's panel in the corner of the screen.
##
## The rules are in bar_video.gd and the browser in tv_browser.gd. Each person
## chooses whether to watch; only then does their computer talk to YouTube, and
## only after they agree to YouTube's terms and to the privacy policy.
## In front of the TV they may watch: the view squares up to the screen on the
## wall and the player fills it; walking off, it goes back to the corner.
## The player stays uncovered: where the game needs the whole screen (pause,
## commands, chalkboard, photos) or is minimized, the video stops.

const VIDEO := preload("res://game/billiards/bar_video.gd")
const BROWSER := preload("res://game/billiards/tv_browser.gd")
const STATE := preload("res://game/billiards/bar_state.gd")
const V := preload("res://game/ui/recanto/recanto_theme.gd")
const KEYS := preload("res://game/core/teclas_esportes.gd")
const CHANNEL := 4
## The player in the corner, out of the game's way: just over the 200x200 that
## YouTube demands of any player, in 16:9. Never make it smaller.
const PLAYER_MIN := Vector2(360, 203)
const MARGIN := 8.0
## The screen on the wall (bar_life.gd puts it there): centre and size.
const SCREEN := Vector3(-5.218, 1.55, 0)
const SCREEN_SIZE := Vector2(2.02, 0.98)
const TERMS := "https://www.youtube.com/t/terms"
const PRIVACY := "https://policies.google.com/privacy"
const OWN_PRIVACY := "https://peh099.github.io/recanto-tv/privacidade.html"
## Goes up when the privacy policy changes: everyone is asked again.
const CONSENT_VERSION := 1

var bar: Node
var game: Node
var state := VIDEO.new()
## 0 off, or VIDEO.Watch.PANEL / OUTSIDE: what this person chose.
var mode := 0
## Watching in front of the TV: the player is on the wall's screen.
var watching := false
var _wants_tv := 0.0
## Ready to go back to the TV by itself: not until who left it has walked off.
var _tv_armed := true
## Whether the walking keys were let go since the watching began.
var _feet_free := false
## Makes the browser; the checks put a stand-in here.
var make_browser := func(): return BROWSER.new()
var can_embed := BROWSER.supported()
var browser: Node
var menu: Control
## Agreed to the terms and to the privacy policy on this computer.
var accepted := false
## Where the agreement is kept; "" keeps nothing (the checks).
var consent_path := ""
## Whether the game's window is out of sight (without a display, Godot always
## says it is minimized).
var minimized := func(): return DisplayServer.get_name() != "headless" and game.get_window().mode == Window.MODE_MINIMIZED
var _consent: Control
var _controls: Control
var _field: LineEdit
var _status: Label
var _put: Button
var _watch: Button
var _skip: Button
var _outside: Button
var _frame: Panel
var _strip: Control
var _strip_label: Label
var _strip_skip: Button
var _note := ""
var _note_left := 0.0
var _on_screen := false
var _playing := false
var _loaded := -1
var _seen_change := 0
var _seen_failures := 0
var _silence := 0.0
var _answered := false
var _report_wait := 0.0
var _seek_wait := 0.0
var _back_wait := 0.0
var _volume := -1

func _init() -> void:
	# The panel must hide and stop when the pause freezes the match.
	process_mode = Node.PROCESS_MODE_ALWAYS

func _ready() -> void:
	var layer := CanvasLayer.new()
	add_child(layer)
	var root := Control.new()
	root.theme = V.build()
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(root)
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_frame = Panel.new()
	_frame.add_theme_stylebox_override("panel", V.surface(Color("#070b0d"), 4, 0))
	root.add_child(_frame)
	var wait := V.label("Abrindo o player do YouTube…", 15, V.MUTED)
	wait.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	wait.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_frame.add_child(wait)
	wait.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_frame.hide()
	var strip := PanelContainer.new()
	strip.add_theme_stylebox_override("panel", V.surface(Color(V.PANEL, 0.78), 8, 5))
	root.add_child(strip)
	_strip = strip
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 6)
	strip.add_child(row)
	_strip_label = V.label("", 13, V.CREAM)
	_strip_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_strip_label.clip_text = true
	row.add_child(_strip_label)
	_strip_skip = _button(row, "Pular", func(): ask("pular"))
	_button(row, "Fechar", func(): turn(0))
	_strip.hide()
	if DisplayServer.get_name() != "headless": consent_path = AppData.path("youtube_aceite.cfg")
	var kept := ConfigFile.new()
	if not consent_path.is_empty() and kept.load(consent_path) == OK:
		accepted = int(kept.get_value("aceite", "versao", 0)) == CONSENT_VERSION
	_build_menu(root)

func _button(parent: Node, title: String, callback: Callable) -> Button:
	var b: Button = game._button(parent, title, callback)
	b.add_theme_font_size_override("font_size", 13)
	b.focus_mode = Control.FOCUS_CLICK
	return b

func _build_menu(root: Control) -> void:
	# On the right: the player's panel is on the left and stays uncovered.
	var column: VBoxContainer = preload("res://game/billiards/hud.gd").panel(root, Control.PRESET_CENTER_RIGHT, Vector2(-24, 0), 420, 0.94, 16)
	menu = column.get_parent()
	menu.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	menu.grow_vertical = Control.GROW_DIRECTION_BOTH
	menu.offset_left = -444.0
	menu.offset_right = -24.0
	column.add_theme_constant_override("separation", 9)
	column.add_child(V.label("YOUTUBE NA TV DO BAR", 22, V.YELLOW, V.DISPLAY))
	_consent = VBoxContainer.new()
	_consent.add_theme_constant_override("separation", 9)
	column.add_child(_consent)
	var terms := V.label("Este recurso usa os Serviços de API do YouTube. Ao usar, você concorda com os Termos de Serviço do YouTube e com a Política de Privacidade do jogo. O YouTube e o Google recebem dados deste computador, como o endereço IP e cookies. Na TV, os vídeos da fila da sala começam sozinhos.", 14, V.CREAM)
	terms.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_consent.add_child(terms)
	_button(_consent, "Li e concordo", accept)
	_controls = VBoxContainer.new()
	_controls.add_theme_constant_override("separation", 9)
	column.add_child(_controls)
	_status = V.label("", 14, V.CREAM)
	_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_status.custom_minimum_size.y = 42
	_controls.add_child(_status)
	_field = LineEdit.new()
	_field.placeholder_text = "Cole um link ou escreva uma busca"
	_field.max_length = 300
	_field.text_submitted.connect(func(_text): submit())
	_field.text_changed.connect(func(_text): _refresh())
	_controls.add_child(_field)
	_put = _button(_controls, "", submit)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	_controls.add_child(row)
	_watch = _button(row, "", func(): turn(0 if mode != 0 else _wanted_mode()))
	_skip = _button(row, "", func(): ask("pular"))
	for b in [_watch, _skip]: b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var own := HBoxContainer.new()
	own.add_theme_constant_override("separation", 8)
	_controls.add_child(own)
	_outside = _button(own, "Ver no navegador", func(): turn(VIDEO.Watch.OUTSIDE))
	_button(own, "Retirar meu aceite", withdraw)
	for b in own.get_children(): (b as Control).size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var legal := V.label("Vídeos do YouTube. Em lives e gravações, músicas podem gerar bloqueio.", 12, V.MUTED)
	legal.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	column.add_child(legal)
	var links := HBoxContainer.new()
	links.add_theme_constant_override("separation", 8)
	column.add_child(links)
	for link in [["Termos do YouTube", TERMS], ["Privacidade do jogo", OWN_PRIVACY], ["Do Google", PRIVACY]]:
		_button(links, link[0], func(): OS.shell_open(link[1])).add_theme_font_size_override("font_size", 12)
	_button(column, "Voltar ao salão", close_menu)
	menu.hide()

# --------------------------------------------------------------------- menu ---

func open_menu() -> void:
	_field.text = ""
	menu.show()
	_refresh()
	if accepted: _field.grab_focus.call_deferred()

func close_menu() -> void:
	_field.release_focus()
	menu.hide()

## This person agrees: from here on the menu works on this computer.
func accept() -> void:
	accepted = true
	_keep_consent(CONSENT_VERSION)
	_refresh()
	_field.grab_focus.call_deferred()

## Takes the agreement back: the player closes and what YouTube left here goes.
func withdraw() -> void:
	accepted = false
	if browser != null: browser.forget()
	turn(0)
	_keep_consent(0)
	_refresh()

func _keep_consent(version: int) -> void:
	if consent_path.is_empty(): return
	var kept := ConfigFile.new()
	kept.set_value("aceite", "versao", version)
	kept.save(consent_path)

## The menu's field: a link goes on the queue, anything else is searched on
## YouTube in the person's own browser.
func submit() -> void:
	var text := _field.text.strip_edges()
	if text.is_empty() or not accepted: return
	var link := VIDEO.parse_link(text)
	if link.is_empty():
		OS.shell_open("https://www.youtube.com/results?search_query=" + text.uri_encode())
		say("Copie o link do vídeo e cole aqui")
		return
	_field.text = ""
	if mode == 0 and can_embed: turn(VIDEO.Watch.PANEL)
	if state.now.is_empty() and mode == VIDEO.Watch.PANEL:
		# The first video goes straight to the TV, once the host accepts it.
		_wants_tv = 3.0
		close_menu()
	ask("por", link.id, link.start)

## Squares the view up to the TV, with the player on its screen.
func watch_tv() -> void:
	if mode == 0 and can_embed: turn(VIDEO.Watch.PANEL)
	watching = mode == VIDEO.Watch.PANEL and not state.now.is_empty() and game.walking_free
	_wants_tv = 0.0
	_feet_free = false

func leave_tv() -> void:
	watching = false
	_wants_tv = 0.0
	_tv_armed = false

## Coming near the TV with a video on puts it back there; walking leaves it.
func _tick_tv_spot() -> void:
	if watching:
		if menu.visible or _covered(): return
		var still := KEYS.move("sinuca").length() < 0.2
		if still: _feet_free = true
		elif _feet_free: leave_tv()
		return
	var reach: float = STATE.value("video_volta_m", 1.6)
	if bar.tv_gap() > reach + 0.3: _tv_armed = true
	if _tv_armed and mode == VIDEO.Watch.PANEL and not state.now.is_empty() and not _covered() and bar.facing_tv(reach): watch_tv()

## [eye, focus] straight in front of the screen, which takes about 60%
## of the picture's height in [param aspect] (width / height).
static func tv_view(aspect: float) -> Array:
	var open := 2.0 * tan(deg_to_rad(30.0))
	var away := maxf(SCREEN_SIZE.y / (0.62 * open), SCREEN_SIZE.x / (0.9 * open * aspect))
	return [SCREEN + Vector3.RIGHT * away, SCREEN]

## The 16:9 picture on the wall's screen in window pixels; empty while the view
## is still moving there, under the menu or too small for YouTube's player.
func _tv_pixels() -> Rect2i:
	if not watching or menu.visible: return Rect2i()
	var window := Vector2(game.get_window().size)
	if game.camera.global_position.distance_to(tv_view(window.x / window.y)[0]) > 0.0005: return Rect2i()
	var half := Vector3(0, SCREEN_SIZE.y * 0.5, -SCREEN_SIZE.y * 8.0 / 9.0)
	var final: Transform2D = game.get_window().get_final_transform()
	var from: Vector2 = final * game.camera.unproject_position(SCREEN + half)
	var to: Vector2 = final * game.camera.unproject_position(SCREEN - half)
	var pixels := Rect2i(Rect2(from, Vector2.ZERO).expand(to))
	var least := PLAYER_MIN * _zoom()
	if pixels.size.x < least.x or pixels.size.y < least.y: return Rect2i()
	return pixels

func say(text: String) -> void:
	if not menu.visible and not _strip.visible: bar._say(text)
	_note = text
	_note_left = 4.0

func _wanted_mode() -> int:
	return VIDEO.Watch.PANEL if can_embed else VIDEO.Watch.OUTSIDE

## This person's choice: 0 turns the TV off, or how to watch.
func turn(how: int) -> void:
	if how != 0 and not accepted: return
	if how == VIDEO.Watch.OUTSIDE:
		if state.now.is_empty():
			say("Ponha um vídeo na fila primeiro")
			return
		OS.shell_open("https://www.youtube.com/watch?v=%s&t=%ds" % [state.now.id, int(state.clock)])
	mode = how
	if how != VIDEO.Watch.PANEL: _close_browser()
	_loaded = -1
	ask("ver", "", how)

func _close_browser() -> void:
	if browser != null: browser.queue_free()
	browser = null
	_on_screen = false
	_playing = false

## The jukebox is quiet while this person has a video on.
func sounding() -> bool:
	return mode != 0 and not state.now.is_empty()

## Where the player goes, in pixels of a window of [param window] size: the top
## left corner, as small as YouTube allows. [param zoom] is the system's display
## scale, which shrinks what the page sees of those pixels.
static func player_pixels(window: Vector2, zoom := 1.0) -> Rect2i:
	var width := maxf(minf(PLAYER_MIN.x * zoom, window.x - MARGIN * 2.0), 1.0)
	return Rect2i(Vector2i(Vector2(MARGIN, MARGIN)), Vector2i(Vector2(width, width * PLAYER_MIN.y / PLAYER_MIN.x).ceil()))

## Windows scales the page with the screen; on Linux tv_linux.py keeps it at 1.
func _zoom() -> float:
	if OS.get_name() != "Windows": return 1.0
	return maxf(1.0, DisplayServer.screen_get_dpi(game.get_window().current_screen) / 96.0)

## Something of the game needs the whole screen, or nobody sees it: YouTube does
## not allow a player that goes on in the background.
func _covered() -> bool:
	return minimized.call() or game.pause_menu.is_open() or game.presenting or game.board.visible or bar.photos.viewing >= 0 \
		or (game.painel != null and game.painel.is_open())

func _input(event: InputEvent) -> void:
	# The player is a window of its own: a click on the game takes the keyboard back.
	if browser != null and event is InputEventMouseButton and event.pressed: browser.release_focus()

# --------------------------------------------------------------- each frame ---

func _process(dt: float) -> void:
	tick(dt)

func tick(dt: float) -> void:
	if game.host:
		for slot in state.watching.keys():
			if not game.network.is_empty() and slot not in game.peers.values(): state.leave(slot)
		state.tick(dt)
	_note_left = maxf(0.0, _note_left - dt)
	if menu.visible and not game.walking_free: close_menu()
	if _wants_tv > 0.0:
		_wants_tv -= dt
		if not state.now.is_empty(): watch_tv()
	if watching and (not game.walking_free or mode != VIDEO.Watch.PANEL or state.now.is_empty()): leave_tv()
	_tick_tv_spot()
	if state.change != _seen_change: _changed()
	if state.failures != _seen_failures:
		_seen_failures = state.failures
		say("O dono desse vídeo não deixa tocar fora do YouTube")
	_tick_player(dt)
	_refresh()

func _changed() -> void:
	_seen_change = state.change
	_playing = false
	if state.now.is_empty():
		if browser != null: browser.send("parar")
	elif mode == 0: bar._say("%s pôs um vídeo na TV" % _name(int(state.now.by)))
	elif mode == VIDEO.Watch.OUTSIDE: say("Vídeo novo: abra de novo no navegador")

func _tick_player(dt: float) -> void:
	var wanted: bool = mode == VIDEO.Watch.PANEL and not state.now.is_empty()
	if wanted and browser == null:
		browser = make_browser.call()
		browser.told.connect(_told)
		add_child(browser)
		_answered = false
		_silence = 0.0
		_volume = -1
		browser.open(player_pixels(Vector2(game.get_window().size), _zoom()))
	var seen: bool = wanted and not _covered()
	if browser != null:
		_lay_out()
		browser.shown(seen)
		if not _answered:
			_silence += dt
			if _silence > STATE.value("video_espera_s", 15.0):
				_fail()
				return
	_frame.visible = seen
	_strip.visible = seen
	if seen != _on_screen:
		_on_screen = seen
		if browser != null and _loaded == state.change:
			browser.send("tocar" if seen else "pausar")
		if seen: _back()
		elif mode == VIDEO.Watch.PANEL: ask("ver", "", VIDEO.Watch.PANEL if state.now.is_empty() else VIDEO.Watch.AWAY)
	if not seen or browser == null: return
	if _loaded != state.change:
		_loaded = state.change
		_playing = false
		_seek_wait = STATE.value("video_acerto_s", 20.0)
		browser.send("carregar", [state.now.id, snappedf(state.clock, 0.1)])
	var loud := clampi(roundi(GameConfig.music_volume * 100.0), 0, 100)
	if loud != _volume and _playing:
		_volume = loud
		browser.send("volume", [loud])
	_seek_wait = maxf(0.0, _seek_wait - dt)
	_back_wait = maxf(0.0, _back_wait - dt)
	_report_wait -= dt
	if _playing and _report_wait <= 0.0:
		_report_wait = 2.0
		browser.send("tempo")

func _lay_out() -> void:
	var pixels := _tv_pixels()
	var on_wall := pixels.has_area()
	if not on_wall: pixels = player_pixels(Vector2(game.get_window().size), _zoom())
	browser.place(pixels)
	var spot: Rect2 = game.get_window().get_final_transform().affine_inverse() * Rect2(pixels)
	_frame.position = spot.position
	_frame.size = spot.size
	_strip.position = Vector2(spot.position.x, spot.end.y + 4.0)
	_strip.size = Vector2(spot.size.x, 0)
	if on_wall:
		_strip.size.x = minf(420.0, spot.size.x)
		_strip.position.x = spot.get_center().x - _strip.size.x * 0.5
		_strip.position.y += 10.0

## The browser did not answer (no WebView2, no internet): out of the way.
func _fail() -> void:
	can_embed = false
	turn(0)
	say("O player não abriu aqui. Use “Ver no navegador”")
	bar._say("O player do YouTube não abriu")

## Watching again: straight to where the others are, before telling the time.
func _back() -> void:
	var others: bool = state.audience().any(func(slot): return slot != _me())
	var away: bool = state.watching.get(_me(), 0) == VIDEO.Watch.AWAY
	ask("ver", "", VIDEO.Watch.PANEL)
	if away and others and _loaded == state.change and _back_wait <= 0.0:
		_back_wait = 2.0
		browser.send("ir", [snappedf(state.clock, 0.1)])

## Goes to where the room is, unless this player is the one that tells it.
func _catch_up(seconds: float) -> void:
	if absf(seconds - state.clock) > STATE.value("video_desvio_s", 5.0) and _seek_wait <= 0.0:
		_seek_wait = STATE.value("video_acerto_s", 20.0)
		browser.send("ir", [snappedf(state.clock, 0.1)])

func _told(message: Dictionary) -> void:
	_answered = true
	var seconds := float(message.get("s", 0.0)) if typeof(message.get("s", 0.0)) in [TYPE_FLOAT, TYPE_INT] else 0.0
	match message.t:
		"estado":
			var now := int(message.get("v", -1))
			_playing = now == 1
			if now == 0: ask("fim")
			# Their own pause in the player: the room goes on without them.
			elif now == 1 and _on_screen:
				_back()
				_volume = -1
			elif now == 2: ask("ver", "", VIDEO.Watch.AWAY)
		"tempo":
			if state.reporter() == _me(): ask("tempo", "", seconds)
			else: _catch_up(seconds)
		"erro":
			say("Esse vídeo não abriu no seu player")
			ask("erro")
		"autoplay_bloqueado": say("Clique no vídeo para começar")
		"sem_conexao": _fail()

# ------------------------------------------------------------------ network ---

func _me() -> int:
	return game.local_slot

## Asks the host for something of the TV (see _do).
func ask(kind: String, id := "", number := 0.0) -> void:
	var slot: int = game._walk_slot() if kind == "por" else _me()
	if game.network.is_empty() or game.host:
		var answer := _do(slot, kind, id, number, _loaded)
		if not answer.is_empty(): say(answer)
	elif _me() >= 0: _ask.rpc_id(1, kind, id, number, _loaded)

@rpc("any_peer", "call_remote", "reliable")
func _ask(kind: String, id: String, number: float, of_change: int) -> void:
	if not game.host: return
	var sender := multiplayer.get_remote_sender_id()
	var slot := int(game.peers.get(sender, -1))
	if slot < 0: return
	var answer := _do(slot, kind, id, number, of_change)
	if not answer.is_empty(): _answer.rpc_id(sender, answer)

@rpc("authority", "call_remote", "reliable")
func _answer(text: String) -> void:
	say(text)

## Host (or a local match): does it; returns what to tell who asked.
func _do(slot: int, kind: String, id: String, number: float, of_change: int) -> String:
	match kind:
		"por":
			if not bar.within(slot, "tv"): return "Chegue mais perto da TV"
			var refusal := state.add(slot, id, number)
			if refusal.is_empty(): bar.state.tv = CHANNEL
			return refusal
		"ver":
			if is_finite(number): state.watch(slot, int(number))
		"pular": state.vote(slot)
		"tempo", "fim", "erro": state.report(slot, kind, of_change, number)
	return ""

# -------------------------------------------------------------------- words ---

func _name(slot: int) -> String:
	return String(game.names[slot]) if slot >= 0 and slot < game.names.size() else "Alguém"

## One line about what is on, for the menu, the panel and the TV on the wall.
func summary() -> String:
	if state.now.is_empty(): return "YouTube · nenhum vídeo no ar"
	var line := "YouTube · pedido de %s" % _name(int(state.now.by))
	return line + (" · %d na fila" % state.queue.size() if not state.queue.is_empty() else "")

func _refresh() -> void:
	if not menu.visible and not _strip.visible: return
	_consent.visible = not accepted
	_controls.visible = accepted
	_outside.visible = can_embed and mode != VIDEO.Watch.OUTSIDE
	_outside.disabled = state.now.is_empty()
	var told_text := _note if _note_left > 0.0 else summary()
	_strip_label.text = told_text
	var can_vote: bool = not state.now.is_empty() and _me() in state.audience() and not state.votes.has(_me())
	var skip := "Pular" if state.votes_needed() < 2 else "Pular (%d/%d)" % [state.votes.size(), state.votes_needed()]
	for b: Button in [_skip, _strip_skip]:
		b.text = skip
		b.disabled = not can_vote
	_status.text = told_text
	var text := _field.text.strip_edges()
	_put.text = "Pôr na fila" if text.is_empty() or not VIDEO.parse_link(text).is_empty() else "Buscar no YouTube"
	_put.disabled = text.is_empty()
	_watch.text = "Desligar para mim" if mode != 0 else ("Assistir" if can_embed else "Ver no navegador")
	if mode == VIDEO.Watch.OUTSIDE: _watch.text = "Parei de ver"
