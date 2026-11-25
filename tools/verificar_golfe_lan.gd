extends SceneTree
## QA of golfe on LAN (game/golf/LAN.md): run two Godot processes on this
## computer, the host and a guest, for a 3-hole round, host against guest.
## The host's own shots are played by the computer (autoplay); the guest
## plays its ball through the network like a person: turns the aim with the
## stick, then the three presses read off the meter it receives. The host
## checks the guest's aim and presses reached its golfer and that the round
## ends with every score; the guest checks the state keeps arriving, that it
## shot on every hole and that it sees the result.
##
##   godot --headless --path . -s res://tools/verificar_golfe_lan.gd -- --papel=anfitriao
##   godot --path . --resolution 1280x720 -s res://tools/verificar_golfe_lan.gd -- --papel=convidado [pasta-de-capturas]
##
## With --caos (both processes) the round is a Golfe Caos one
## (design/gdd/golfe-caos.md): each side prints the card of every hole (they
## must match), the guest checks it got a card on every hole and, holding an
## item on its turn, that arming it reaches the host and comes back.
##
## With --corrida (both processes) the round is a race (everyone at once):
## the guest plays its own swing whenever its ball is at rest, and the host
## checks the two balls were in the air together at least once.
##
## Prints VERIFICAR_GOLFE_LAN_OK or _FALHOU (exit code 0 / 1).

const BACKUP := "user://atleta_inventario.verificar_golfe_lan_%s.cfg"
const LIMIT := 420.0
var _role := ""
var _out := ""
var _chaos := false
var _race := false

func _initialize() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--papel="):
			_role = arg.trim_prefix("--papel=")
		elif arg == "--caos":
			_chaos = true
		elif arg == "--corrida":
			_race = true
		elif not arg.begins_with("--"):
			_out = arg
	if DisplayServer.get_name() != "headless":
		load("res://tools/janela_oculta.gd").hide_window()
	load("res://tools/save_seguro.gd").protect(self, BACKUP % _role, LIMIT + 20.0)
	_run.call_deferred()

func _wait(seconds: float) -> void:
	await create_timer(seconds, true, false, true).timeout

func _shot(name: String) -> void:
	if _out.is_empty() or DisplayServer.get_name() == "headless":
		return
	await RenderingServer.frame_post_draw
	DirAccess.make_dir_recursive_absolute(_out)
	root.get_texture().get_image().save_png(_out.path_join(name + ".png"))

func _end(ok: bool, why: String) -> void:
	print("VERIFICAR_GOLFE_LAN_%s %s: %s" % ["OK" if ok else "FALHOU", _role, why])
	load("res://tools/save_seguro.gd").restore(BACKUP % _role)
	quit(0 if ok else 1)

func _run() -> void:
	var config := root.get_node("GameConfig")
	if _role == "anfitriao":
		config.set_meta("golfe_settings", {"rivals": ["Luis"], "holes": 3, "chaos": _chaos, "race": _race})
		config.set_meta("golfe_lan", {"network": "host"})
	elif _role == "convidado":
		config.set_meta("golfe_lan", {"network": "join", "address": "127.0.0.1"})
		await _wait(1.5)
	else:
		_end(false, "use --papel=anfitriao ou --papel=convidado")
		return
	change_scene_to_file("res://game/golf/lan_golfe.tscn")
	await _wait(0.5)
	var session := current_scene
	if _role == "anfitriao":
		await _host(session)
	else:
		await _guest(session)

func _host(session: Node) -> void:
	# The guest joins seat 2 (index 1) and marks Pronto.
	var waited := 0.0
	while waited < 25.0 and not (session.players.size() == 2 and session.players.values().all(func(p): return p.ready)):
		await _wait(0.25)
		waited += 0.25
	if session.players.size() != 2:
		_end(false, "o convidado não entrou na sala")
		return
	session._host_start()
	# The guest builds the course too (textures, avatars): wait for its "loaded".
	waited = 0.0
	while waited < 20.0 and not session.started:
		await _wait(0.25)
		waited += 0.25
	var course: Node = session.course
	if course == null or not session.started:
		_end(false, "a rodada não começou")
		return
	course.autoplay = true
	var guest = course.golfers[1]
	if not guest.person or not course.golfers[0].own:
		_end(false, "vagas erradas: anfitrião %s, convidado pessoa=%s" % [course.golfers[0].own, guest.person])
		return
	# The guest's turn: its stick turns the aim here.
	var aim_before := Vector3.ZERO
	var turned := false
	var last_state := ""
	var card_hole := -1
	var together := false
	waited = 0.0
	while waited < LIMIT and course.state != "fim":
		if _race and course.golfers[0].ball.moving() and guest.ball.moving():
			if not together:
				print("CORRIDA_ANFITRIAO as duas bolas no ar juntas (buraco %d)" % [course.hole_index + 1])
			together = true
		if _race and course.state == "corrida" and guest.race_phase == "mira":
			if aim_before == Vector3.ZERO:
				aim_before = guest.race_aim
			elif guest.race_aim.angle_to(aim_before) > 0.02:
				turned = true
		elif _race:
			aim_before = Vector3.ZERO
		if _chaos and course.hole_index != card_hole:
			card_hole = course.hole_index
			print("CARTA_ANFITRIAO buraco %d: %s" % [card_hole + 1, course.chaos_card])
		if not _race and course.current == 1 and course.state == "mira":
			if aim_before == Vector3.ZERO:
				aim_before = course.aim
			elif course.aim.angle_to(aim_before) > 0.02:
				turned = true
		elif not _race and course.current != 1:
			aim_before = Vector3.ZERO
		if course.state != last_state:
			if course.current == 1 and course.state in ["tacada", "resultado"]:
				print("TACADA_CONVIDADO %s força %.2f precisão %s taco %s bola %s %s a %.0f m" % [course.state, course.power_mark, course.accuracy_mark,
					course.RULES.club(guest.club).nome, guest.ball.state, guest.ball.lie, course._distance(guest)])
			last_state = course.state
		await _wait(0.1)
		waited += 0.1
		if is_equal_approx(fmod(waited, 10.0), 0.0) or fmod(waited, 10.0) < 0.1:
			print("ANFITRIAO t=%.0f buraco %d estado %s vez %d tacadas %s" % [waited, course.hole_index + 1, course.state, course.current, course.golfers.map(func(g): return g.strokes)])
	if course.state != "fim":
		_end(false, "a rodada não terminou (buraco %d, estado %s)" % [course.hole_index + 1, course.state])
		return
	if not turned:
		_end(false, "o analógico do convidado não mexeu a mira")
		return
	for g in course.golfers:
		if g.scores.size() != 3:
			_end(false, "%s ficou sem o placar dos 3 buracos: %s" % [g.name, g.scores])
			return
	print("CARTAO anfitrião %s · convidado %s" % [course.golfers[0].scores, guest.scores])
	if _race:
		print("PONTOS anfitrião %s · convidado %s" % [course.golfers[0].points, guest.points])
		if not together:
			_end(false, "Corrida: as duas bolas nunca estiveram no ar juntas")
			return
	await _wait(2.0)
	_end(true, "rodada de 3 buracos com o convidado jogando pela rede")

func _guest(session: Node) -> void:
	var waited := 0.0
	while waited < 15.0 and not session.connected:
		await _wait(0.25)
		waited += 0.25
	await _wait(0.5)
	if not session.players.has(session.api.get_unique_id()):
		_end(false, "não entrou na sala")
		return
	session._toggle_ready()
	await _shot("golfe_lan_sala")
	waited = 0.0
	while waited < 30.0 and (session.course == null or not session.started):
		await _wait(0.25)
		waited += 0.25
	var course: Node = session.course
	if course == null:
		_end(false, "a rodada não começou")
		return
	var shot_holes := {}
	var step := ""
	var turn_left := 0.0
	var shots := 0
	var seen := ""
	var cards := {}
	var item_armed_seen := false
	var item_pressed := false
	waited = 0.0
	while waited < LIMIT and course.state != "fim":
		await _wait(0.05)
		waited += 0.05
		if _chaos and course.chaos_card != "" and not cards.has(course.hole_index):
			cards[course.hole_index] = course.chaos_card
			print("CARTA_CONVIDADO buraco %d: %s" % [course.hole_index + 1, course.chaos_card])
		if item_pressed and course.own_golfer().item_armed:
			item_armed_seen = true
		if not is_instance_valid(session.course):
			_end(false, "a sala caiu: %s" % session.status.text)
			return
		var mine: bool = course.current == session.local_seat
		var phase: String = course.state
		if course.race and course.state == "corrida":
			# The race: this guest's own swing, whenever its ball is at rest.
			phase = course.own_golfer().race_phase
			mine = not course.own_golfer().holed
		# A new turn starts when "mira" comes back (the state arrives a few
		# frames after a press, so a stale "mira" must not restart the swing).
		var entered: bool = phase != seen
		if entered and course.race:
			print("FASE_CONVIDADO %s marca %.2f" % [phase, course.mark])
		seen = phase
		if not mine:
			step = ""
			session.test_input = {}
			continue
		match phase:
			"mira":
				if entered and step not in ["", "virar"]:
					step = ""   # its turn again (still the farthest from the cup)
				# Golfe Caos: holding an item, arm it once (the host must take
				# the press and send it back armed).
				if _chaos and step == "" and not item_pressed and course.own_golfer().item != "":
					course.local_press("item")
					item_pressed = true
					print("CONVIDADO armou o item %s" % course.own_golfer().item)
				if step == "":
					# A small turn (the host checks it moved the aim) each way, so
					# the shot stays on line.
					step = "virar"
					turn_left = 0.12
					session.test_input = {"axis": Vector2(1 if shots % 2 == 0 else -1, 0)}
				elif step == "virar":
					turn_left -= 0.05
					if turn_left <= 0.0:
						session.test_input = {"axis": Vector2.ZERO}
						if shots == 0:
							await _shot("golfe_lan_mira")
						course.local_press("tacada")
						step = "forca"
			"forca":
				# Like a person: the power the distance asks for.
				if step == "forca" and course.mark >= _power_wanted(course):
					course.local_press("tacada")
					step = "precisao"
			"precisao":
				# The meter may top out before the power press: the host moves on.
				if step in ["forca", "precisao"] and course.mark <= 0.03:
					course.local_press("tacada")
					step = "bateu"
					shots += 1
					shot_holes[course.hole_index] = true
			"voo":
				if shots == 1 and step == "bateu":
					step = "voando"
					await _wait(0.5)
					await _shot("golfe_lan_voo")
		if session.snapshot_age > 3.0:
			_end(false, "o estado parou de chegar")
			return
	if course.state != "fim":
		_end(false, "a rodada não terminou (buraco %d)" % (course.hole_index + 1))
		return
	await _wait(1.0)
	await _shot("golfe_lan_resultado")
	if shot_holes.size() != 3:
		_end(false, "não bateu em todos os buracos: %s" % shot_holes.keys())
		return
	if not course._result.visible:
		_end(false, "o resultado não apareceu")
		return
	if _chaos:
		if not course.chaos or cards.size() != 3:
			_end(false, "Caos: modo %s, cartas vistas %s" % [course.chaos, cards])
			return
		if item_pressed and not item_armed_seen:
			_end(false, "Caos: o item armado pelo convidado não voltou do anfitrião")
			return
		print("CONVIDADO Caos: cartas %s · item %s" % [cards.values(), "armado pela rede" if item_armed_seen else "nenhum pego"])
	print("CONVIDADO %d tacadas pela rede · %d estados recebidos · placar %s" % [shots, session.snapshots_received, course.own_golfer().scores])
	_end(true, "jogou os 3 buracos pela rede")

## The share of the club's full shot that reaches the cup from the guest's
## ball (a little past it on the green).
func _power_wanted(course: Node) -> float:
	var g = course.golfers[course.current]
	var club: Dictionary = course.RULES.club(g.club)
	var reach := float(club.distancia) * float(course.RULES.lie_info(g.ball.lie).get("forca", 1.0))
	var distance: float = course._distance(g)
	if String(club.id) == course.RULES.PUTTER:
		distance += 0.5
	return clampf(distance / reach, 0.08, 0.97)

func _finalize() -> void:
	load("res://tools/save_seguro.gd").restore(BACKUP % _role)
