extends RefCounted
## Lightweight golf match configuration constants & normalizer for menus/launchers
## (avoids preloading the full 3D golfe.gd + all its audio/mesh dependencies at menu boot).

const FRIENDS := preload("res://game/core/bots_amigos.gd")
const COURSE := preload("res://game/golf/campo_golfe.gd")
const RANDOM := "Aleatório"
const ROUNDS := [3, 9]

static func normalize(settings: Dictionary) -> Dictionary:
	var rivals: Array = settings.get("rivals", [settings.get("rival", RANDOM)])
	var clean: Array = []
	for name in rivals.slice(0, 3):
		clean.append(String(name) if FRIENDS.is_friend(String(name)) else RANDOM)
	if clean.is_empty():
		clean.append(RANDOM)
	var holes := int(settings.get("holes", 3))
	var course := clampi(int(settings.get("course", 0)), 0, COURSE.course_count() - 1)
	var race := bool(settings.get("race", false))
	var chaos := bool(settings.get("chaos", false)) or race
	return {"rivals": clean, "holes": holes if holes in ROUNDS else 3, "course": course, "chaos": chaos,
		"race": race}
