extends RefCounted
## Bar-style eight ball, partners alternate strokes in doubles.
var team_size := 1
var turn := 0
var next_partner := [0,0]
var groups := [-1,-1]
var scores := [0,0]
var breaking := true
## The cue ball has a fixed start/reset spot; this ruleset never exposes
## free ball-in-hand placement.
var ball_in_hand := false
var kitchen := false
var winner := -1
var message := "Saída • abra o triângulo"
var phase := "open"
var can_refuse := false
var previous_actor := 0
var called_ball := 1
var called_pocket := 0
var targets: Array[int] = []

func setup(size: int) -> void:
	team_size = clampi(size,1,2)

func group(id: int) -> int:
	return 0 if id in range(1,8) else (1 if id in range(9,16) else -1)

func lowest(balls: Array[Dictionary]) -> int:
	var legal := legal_targets(balls)
	return legal[0] if not legal.is_empty() else 8

func legal_targets(balls: Array[Dictionary]) -> Array[int]:
	var result: Array[int] = []
	for b in balls:
		if b.live and b.id > 0 and b.id != 8 and (groups[turn%2] < 0 or group(b.id) == groups[turn%2]): result.append(b.id)
	if result.is_empty(): result.append(8)
	return result

func begin(balls: Array[Dictionary], ball: int, pocket: int, _bank := false) -> bool:
	targets = legal_targets(balls)
	if winner >= 0: return false
	# Bar rules use the first real contact; no called ball or pocket.
	called_ball = 0
	called_pocket = -1
	previous_actor = turn
	ball_in_hand = false
	can_refuse = false
	return true

func refuse() -> bool:
	return false

func resolve(events: Array[Dictionary], balls: Array[Dictionary]) -> Dictionary:
	var team := turn%2
	var first := -1
	var pocketed: Array[int] = []
	var rails := {}
	var after_contact := false
	var scratch := false
	var off := false
	var eight_off := false
	for e in events:
		if e.type == "contact" and first < 0 and (e.a == 0 or e.b == 0): first = e.b if e.a == 0 else e.a
		if e.type == "rail" and first >= 0:
			after_contact = true
			if e.ball != 0: rails[e.ball] = true
		if e.type == "pocket":
			pocketed.append(e.ball)
			if e.ball == 0: scratch = true
		if e.type == "off":
			off = true
			if e.ball == 0: scratch = true
			if e.ball == 8: eight_off = true
	var foul := ""
	if scratch: foul = "Branca encaçapada ou fora da mesa"
	elif off: foul = "Bola fora da mesa"
	elif first < 0: foul = "Não tocou em nenhuma bola"
	elif not breaking and first not in targets: foul = "Primeiro contato em grupo incorreto"
	var object_potted := pocketed.any(func(id): return id > 0)
	var illegal_break := breaking and not object_potted and rails.size() < 4
	var respot: Array[int] = []
	if breaking and (8 in pocketed or eight_off): respot.append(8)
	if not breaking and (8 in pocketed or eight_off):
		winner = team if targets == [8] and foul.is_empty() and not eight_off else 1-team
		message = "Equipe %d venceu • bola 8" % (winner+1)
		return {"foul":foul,"respot":respot,"rerack":false,"reset_white":scratch,"winner":winner}
	var first_group := group(first)
	var potted_group := -1
	for id in pocketed:
		if group(id) >= 0:
			potted_group = group(id)
			break
	if foul.is_empty() and groups[team] < 0 and potted_group >= 0:
		groups[team] = potted_group
		groups[1-team] = 1-groups[team]
	var legal_first: bool = first_group < 0 or groups[team] < 0 or first_group == groups[team]
	if not breaking and first >= 0 and not legal_first: foul = "Primeiro contato na bola do adversário"
	var black_penalty := false
	# Bar rules: a wrong or missing first contact, or the cue ball pocketed
	# or off the table, costs the opponent's lowest ball.
	if not breaking and (first < 0 or not legal_first or scratch):
		var penalty := _lowest_opponent(balls,team)
		if penalty > 0 and penalty != 8: balls[penalty].live = false
		if penalty < 0:
			# With no colored ball left for the opponent, the foul reaches the
			# black: the fouling side loses immediately.
			black_penalty = true
			winner = 1-team
	var own_pocket := pocketed.any(func(id): return id > 0 and id != 8 and (groups[team] < 0 or group(id) == groups[team]))
	var keep: bool = foul.is_empty() and not illegal_break and ((breaking and object_potted) or (not breaking and own_pocket))
	var was_break := breaking
	breaking = illegal_break
	ball_in_hand = false
	kitchen = false
	var next_team := team if keep else 1-team
	if keep:
		# A successful pocket keeps the same player at the table, including doubles.
		turn = previous_actor
	else:
		# Passes rotate individual players in order: 0,1,2,3 (or 0,1 in singles).
		turn = (previous_actor + 1) % (team_size * 2)
	scores = [0,0]
	for b in balls:
		if not b.live and group(b.id) >= 0:
			for t in 2:
				if groups[t] == group(b.id): scores[t] += 1
	phase = "open" if groups[0] < 0 else "groups"
	var foul_message := "Falta • %s" % foul
	if black_penalty: foul_message += " • penalidade na preta"
	if scratch: foul_message += " • branca no ponto fixo"
	message = "Saída insuficiente • novo triângulo para a equipe %d" % (next_team+1) if illegal_break else (foul_message if not foul.is_empty() else ("Bola convertida • continua a equipe %d" % (team+1) if keep else "Vez da equipe %d" % (next_team+1)))
	return {"foul":foul,"respot":respot,"rerack":illegal_break,"reset_white":scratch or illegal_break,"winner":winner}

func _lowest_opponent(balls: Array[Dictionary], team: int) -> int:
	var wanted: int = 1-groups[team] if groups[team] >= 0 else -1
	var best := 99
	for b in balls:
		var id := int(b.id)
		if b.live and id > 0 and id != 8 and (wanted < 0 or group(id) == wanted) and id < best: best = id
	return -1 if best == 99 else best

func phase_label() -> String:
	if groups[turn%2] < 0: return "Mesa aberta • lisas ou listradas"
	return "Seu grupo: "+("lisas 1–7" if groups[turn%2] == 0 else "listradas 9–15")+" • bola 8 por último"

func snapshot() -> Dictionary:
	return {"team_size":team_size,"turn":turn,"next_partner":next_partner,"groups":groups,"scores":scores,"breaking":breaking,"ball_in_hand":ball_in_hand,"kitchen":kitchen,"winner":winner,"message":message,"phase":phase,"can_refuse":can_refuse,"previous_actor":previous_actor}

func apply(data: Dictionary) -> void:
	for key in snapshot():
		if data.has(key): set(key,data[key])
