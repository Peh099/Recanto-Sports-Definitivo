extends SceneTree
## Plays a 2 × 2 Basquete Caos match to 21 with bots (the player, slot 0,
## stands out of the way) and checks fase 1 (design/gdd/basquete-caos.md,
## critério 9): the match ends at 21, the bots use the four specials and the
## cards change. Prints the specials by kind and slot, the cards and the score.
##
##   godot4 --headless --fixed-fps 60 --path . -s res://tools/verificar_basquete_caos.gd -- [quadra] [segundos]
##
## quadra: basketball (default), jungle or space. --encher fills the bots'
## meters every 4 s (the player stands still, so one team is a bot short
## and earns little): it checks that the bots use all four specials. Without
## it, the run reports how fast the meters fill on their own.
## --eventos checks fase 2 instead (critérios 1–3): the court drew only its
## own four events, all of them, never two at once, nobody out of play over
## 1,2 s.

const PLAYER_AT := Vector3(6.0, 0, 0)

var _court: Node
var _frames := 0
var _time := 0.0
var _limit := 900.0

func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	var arena := String(args[0]) if args.size() > 0 else "basketball"
	if args.size() > 1 and args[1].is_valid_float():
		_limit = float(args[1])
	root.get_node("GameConfig").set_meta("basketball_settings", {"practice": false, "size": 2,
		"bots": ["Automático", "Automático", "Automático", "Automático"], "duration": 0, "network": "", "chaos": true})
	_court = load("res://game/basketball/%s.tscn" % arena).instantiate()
	root.add_child(_court)

func _physics_process(delta: float) -> bool:
	if _court == null or not _court.is_node_ready():
		return false
	_frames += 1
	if _frames < 10:
		return false
	if _court.chaos == null:
		print("verificar_basquete_caos: FALHOU · o Caos não ligou")
		quit(1)
		return true
	if _court.pause_menu != null and _court.pause_menu.is_open():
		_court.pause_menu.set_open(false)
	_time += delta
	var player: Node3D = _court.roster[0]
	player.position = Vector3(PLAYER_AT.x, player.position.y, PLAYER_AT.z)
	for i in _court.stamina.size():
		_court.stamina[i] = 1.0
	if "--encher" in OS.get_cmdline_user_args() and _frames % 240 == 0:
		for i in range(1, _court.roster.size()):
			_court.chaos.energy[i] = 1.0
	if "--depurar" in OS.get_cmdline_user_args() and _frames % 600 == 0:
		print("t=%.0f placar %s energia %s carta %s ativo %s" % [_time, _court.score, _court.chaos.energy, _court.chaos.card, _court.chaos.active.get("kind", 0)])
	if _court.finished or _time >= _limit:
		_report()
		return true
	return false

func _report() -> void:
	var stats: Dictionary = _court.chaos.stats
	var names := {1: "meteoro", 2: "teleguiado", 3: "ima", 4: "relampago"}
	var kinds := {}
	for kind in names:
		kinds[names[kind]] = int(stats.tipos.get(kind, 0))
	print("verificar_basquete_caos: placar %d × %d em %.0f s · fim %s" % [_court.score[0], _court.score[1], _time, _court.finished])
	print("verificar_basquete_caos: especiais por tipo %s · por vaga %s" % [kinds, stats.especiais])
	print("verificar_basquete_caos: cartas %s" % [stats.cartas])
	var events = _court.chaos.events
	if events != null:
		print("verificar_basquete_caos: eventos %s · fora de jogo no máximo %.2f s · sobrepostos %d" % [events.stats.eventos, events.stats.volta_max, events.stats.sobrepostos])
	# --encher: every special used (the full meters cancel each other, so the
	# match need not end); otherwise the match ends at 21.
	var ok: bool
	if "--eventos" in OS.get_cmdline_user_args():
		var rules = load("res://game/basketball/eventos_basquete.gd")
		var deck: Array = rules.deck(String(_court.arena_kind))
		var seen: Array = events.stats.eventos if events != null else []
		var cap: float = float(rules.tuning().get("volta_max", 2.5))
		ok = events != null and deck.all(func(k): return seen.has(k)) and seen.all(func(k): return deck.has(k)) \
			and float(events.stats.volta_max) <= cap + 0.001 and int(events.stats.sobrepostos) == 0
	elif "--encher" in OS.get_cmdline_user_args():
		ok = kinds.values().all(func(n): return n > 0)
	else:
		ok = stats.cartas.size() >= 2 and _court.finished and maxi(_court.score[0], _court.score[1]) >= 21
	print("verificar_basquete_caos: %s" % ("OK" if ok else "FALHOU"))
	quit(0 if ok else 1)
