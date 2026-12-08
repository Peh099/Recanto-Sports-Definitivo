extends RefCounted
## Golfe Corrida (design/gdd/golfe-caos.md, fase 3), the pure rules: everyone
## plays at once; the order of arrival in the cup gives the points of each
## hole; the most points win, fewer strokes break a tie. golfe.gd runs the
## race; numbers: game/data/golfe.json "corrida".

const BALL := preload("res://game/golf/bola_golfe.gd")

static func tuning() -> Dictionary:
	return BALL.tuning().get("corrida", {})

## Points for arriving [param place]-th (1 = first) in the cup.
static func points_for(place: int) -> int:
	var table: Array = tuning().get("pontos", [3, 2, 1, 0])
	if place < 1 or place > table.size():
		return 0
	return int(table[place - 1])

## Total time limit (s) for a hole in Race mode from the moment play begins.
static func hole_time_limit(par: int) -> float:
	var cfg := tuning()
	if par >= 5:
		return float(cfg.get("tempo_buraco_par5", 150.0))
	return float(cfg.get("tempo_buraco", 120.0))

## Seconds the others have to hole out once the first one did.
static func deadline() -> float:
	return float(tuning().get("prazo", 45.0))

## Respawn wait (s) when an athlete dies in Race mode (longer time penalty).
static func death_respawn() -> float:
	return float(tuning().get("morte_respawn", 5.0))

## A bot's wait (s) before its next shot, between the tuned bounds.
static func reaction(rng: RandomNumberGenerator) -> float:
	var span: Array = tuning().get("reacao", [0.8, 2.0])
	return rng.randf_range(float(span[0]), float(span[1]))

## A person's pause (s) after their ball stops before they can aim again.
static func pause() -> float:
	return float(tuning().get("pausa", 0.6))

## The order of the round (indexes of [param points] and [param strokes],
## best first): the most points, then the fewest strokes.
static func ranking(points: Array, strokes: Array) -> Array:
	var order: Array = range(points.size())
	order.sort_custom(func(a: int, b: int) -> bool:
		if int(points[a]) != int(points[b]):
			return int(points[a]) > int(points[b])
		return int(strokes[a]) < int(strokes[b]))
	return order

## The places of the round (1 for the best; equal points and strokes share).
static func places(points: Array, strokes: Array) -> Array:
	var result: Array = []
	for i in points.size():
		var place := 1
		for k in points.size():
			if int(points[k]) > int(points[i]) or (int(points[k]) == int(points[i]) and int(strokes[k]) < int(strokes[i])):
				place += 1
		result.append(place)
	return result
