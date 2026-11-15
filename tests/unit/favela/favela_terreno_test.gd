extends SceneTree
## Unit tests for game/basketball/favela_builder.gd: houses must sit on the
## terrain made of all hill mounds, never cut by a hill nor left floating.
## Runs on its own (gdUnit4 is not installed):
##   godot --headless --path . -s res://tests/unit/favela/favela_terreno_test.gd
## Every method named test_* is run; the exit code is the number of failures.

const FAVELA := preload("res://game/basketball/favela_builder.gd")

var _failures := 0
var _ran := 0
var _current := ""

func _initialize() -> void:
	for method in get_method_list():
		var name: String = method.name
		if name.begins_with("test_"):
			_current = name
			_ran += 1
			if call(name) != true:
				_failures += 1
				printerr("FALHOU %s — o teste parou com erro de script" % name)
	print("%s: %d teste(s), %d falha(s)" % [get_script().resource_path.get_file(), _ran, _failures])
	quit(_failures)

func _expect(ok: bool, what: String) -> void:
	if not ok:
		_failures += 1
		printerr("FALHOU %s — %s" % [_current, what])

func _build(seed_value: int) -> RefCounted:
	var holder := Node3D.new()
	var builder := FAVELA.build(holder, seed_value)
	holder.free()
	return builder

func test_default_favela_has_no_cut_houses() -> bool:
	# Arrange / Act
	var builder := _build(4519)
	# Assert
	var cut: int = builder.call("cut_houses")
	_expect(cut == 0, "%d casa(s) cortada(s) pelo morro" % cut)
	return true

func test_other_seeds_have_no_cut_houses() -> bool:
	for seed_value in [1, 77, 2026]:
		var cut: int = _build(seed_value).call("cut_houses")
		_expect(cut == 0, "semente %d: %d casa(s) cortada(s)" % [seed_value, cut])
	return true

func test_houses_rest_on_terrain_without_floating() -> bool:
	var builder := _build(4519)
	var floating := 0
	for house in builder.get("seated"):
		var floor_at: Vector3 = house[0]
		# The brick base reaches 0.9 m under the lowest ground, so only a floor
		# above the highest ground of the footprint could look like floating.
		var ground: Vector2 = builder.call("_footprint_ground", floor_at, house[1], house[2], house[3])
		if floor_at.y > ground.y + 0.01:
			floating += 1
	_expect(floating == 0, "%d casa(s) acima do terreno" % floating)
	return true

func test_favela_keeps_enough_houses() -> bool:
	var count: int = _build(4519).get("houses")
	_expect(count >= 250, "só %d casas" % count)
	return true

func test_side_hills_do_not_reach_alley_rows() -> bool:
	# The side rows end about 24.5 m from the court center.
	var builder := _build(4519)
	for z in [-18.0, 0.0, 18.0]:
		for side in [-1.0, 1.0]:
			var h: float = builder.call("terrain", Vector3(side * 24.5, 0, z))
			_expect(h == 0.0, "morro com %.2f m atrás da fileira em x=%.1f z=%.1f" % [h, side * 24.5, z])
	return true
