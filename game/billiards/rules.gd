extends RefCounted
## Sinuca brasileira, seven colors. Doubles alternate partners every stroke.
var team_size := 1
var turn := 0
var next_partner := [0,0]
var scores := [0,0]
var breaking := true
var ball_in_hand := true
var winner := -1
var message := "Saída • branca no D • jogue na vermelha 1"
var phase := "choice"
var can_refuse := false
var previous_actor := 0
var called_ball := 1
var called_pocket := 0
var called_bank := false
var vez := 1

func setup(size: int) -> void:
	team_size = clampi(size,1,2)
	turn = 0
	next_partner = [0,0]
	scores = [0,0]
	breaking = true
	ball_in_hand = true
	winner = -1
	phase = "choice"
	can_refuse = false

func lowest(balls: Array[Dictionary]) -> int:
	for b in balls:
		if b.id > 0 and b.live: return b.id
	return 0

func legal_targets(balls: Array[Dictionary]) -> Array[int]:
	var result: Array[int] = []
	var next := lowest(balls)
	for b in balls:
		if b.id > 0 and b.live and (not (breaking or phase == "mandatory") or b.id == next): result.append(b.id)
	return result

func begin(balls: Array[Dictionary], ball: int, pocket: int, bank := false) -> bool:
	if ball not in legal_targets(balls) or pocket not in range(6) or winner >= 0: return false
	vez = lowest(balls)
	called_ball = ball
	called_pocket = pocket
	called_bank = bank
	ball_in_hand = false
	can_refuse = false
	previous_actor = turn
	return true

func refuse() -> bool:
	if not can_refuse or winner >= 0: return false
	turn = previous_actor
	can_refuse = false
	phase = "choice"
	message = "Jogada recusada • adversário volta à mesa"
	return true

func resolve(events: Array[Dictionary], balls: Array[Dictionary]) -> Dictionary:
	var team := turn%2
	var first := -1
	var pocketed: Array[int] = []
	var bank_before := false
	var called := false
	var scratch := false
	var off := false
	for e in events:
		if e.type == "rail" and e.ball == 0 and first < 0: bank_before = true
		if e.type == "contact" and first < 0 and (e.a == 0 or e.b == 0): first = e.b if e.a == 0 else e.a
		if e.type == "pocket":
			pocketed.append(e.ball)
			if e.ball == 0: scratch = true
			if e.ball == called_ball and e.pocket == called_pocket: called = true
		if e.type == "off":
			off = true
			pocketed.append(e.ball)
			if e.ball == 0: scratch = true
	var foul := ""
	if scratch: foul = "Branca encaçapada ou fora da mesa"
	elif off: foul = "Bola fora da mesa"
	elif first != called_ball: foul = "Primeiro contato em bola diferente da cantada"
	elif pocketed.size() > 1: foul = "Duas bolas na mesma tacada"
	elif not pocketed.is_empty() and not called: foul = "Bola ou caçapa diferente da cantada"
	elif bank_before and not called_bank: foul = "Tabela anterior ao contato não declarada"
	elif called_ball != vez and not called and phase != "free": foul = "Numerada não convertida • castigo"
	var respot: Array[int] = []
	var keep := false
	if not foul.is_empty():
		scores[1-team] += 7
		for id in pocketed:
			if id > 0 and id not in respot: respot.append(id)
	elif called:
		if breaking: respot.append(called_ball)
		else:
			scores[team] += called_ball
			keep = true
			if called_ball == vez and phase != "free": phase = "free"
			else:
				respot.append(called_ball)
				phase = "optional" if phase == "free" else "mandatory"
	if breaking and (not foul.is_empty() or called):
		ball_in_hand = true
		message = "Repetir saída • bola 1 deve ficar na mesa" if foul.is_empty() else "Falta na saída • +7 ao adversário • repetir"
		return {"respot":respot,"rerack":true,"foul":foul,"winner":winner}
	breaking = false
	ball_in_hand = scratch
	can_refuse = not foul.is_empty() or (called_ball != vez and not called)
	var available := lowest(balls)
	for id in respot:
		if available == 0 or id < available: available = id
	var lead: int = abs(scores[0]-scores[1])
	var limit: int = {5:46,6:27,7:7}.get(available,100000)
	if available == 0:
		if scores[0] == scores[1]:
			respot.append(7)
			ball_in_hand = true
			phase = "mandatory"
			message = "Empate • desempate na preta 7"
		else: winner = 0 if scores[0] > scores[1] else 1
	elif lead > limit and (not keep or not foul.is_empty() or lead >= limit+8): winner = 0 if scores[0] > scores[1] else 1
	next_partner[team] = (turn/2+1)%team_size
	var next_team := team if keep else 1-team
	turn = next_team+2*next_partner[next_team]
	if not keep: phase = "choice"
	if winner >= 0: message = "Equipe %d venceu • %d × %d" % [winner+1,scores[0],scores[1]]
	elif not foul.is_empty(): message = "Falta • %s • +7 à equipe %d" % [foul,2-team]
	elif available != 0: message = "Boa! +%d • %s" % [called_ball,phase_label()] if keep else "Vez da equipe %d • bola da vez %d" % [next_team+1,available]
	return {"foul":foul,"respot":respot,"rerack":false,"winner":winner}

func phase_label() -> String:
	return {"choice":"Da vez ou numerada com castigo","mandatory":"Obrigatório jogar na bola da vez","free":"Continuação livre • numerada sem castigo","optional":"Da vez ou outra numerada com castigo"}.get(phase,"")

func snapshot() -> Dictionary:
	return {"team_size":team_size,"turn":turn,"next_partner":next_partner,"scores":scores,"breaking":breaking,"ball_in_hand":ball_in_hand,"winner":winner,"message":message,"phase":phase,"can_refuse":can_refuse,"previous_actor":previous_actor}

func apply(data: Dictionary) -> void:
	for key in snapshot():
		if data.has(key): set(key,data[key])
