extends RefCounted
## Volleyball tuning values from game/data/volei.json (cached on first use).
## Sections and keys are documented in design/gdd/volei-mecanicas.md.

const PATH := "res://game/data/volei.json"
static var _data: Dictionary = {}

## Whole tuning dictionary.
static func all() -> Dictionary:
	if _data.is_empty():
		var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(PATH))
		_data = parsed if parsed is Dictionary else {}
	return _data

## One section, e.g. get_section("bloqueio").
static func get_section(name: String) -> Dictionary:
	return all().get(name, {})

## Linear interpolation over a [low, high] pair from the JSON.
static func pick(pair: Array, t: float) -> float:
	return lerpf(float(pair[0]), float(pair[1]), t)
