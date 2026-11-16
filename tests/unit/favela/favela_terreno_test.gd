extends GdUnitTestSuite
## Unit tests for game/basketball/favela_builder.gd: houses must sit on the
## terrain made of all hill mounds, never cut by a hill nor left floating.
## Runs with gdUnit4: see tests/README.md.

const FAVELA := preload("res://game/basketball/favela_builder.gd")


## Asserts [param ok], reporting [param what] when it fails.
func _expect(ok: bool, what: String) -> void:
	assert_bool(ok).override_failure_message(what).is_true()

func _build(seed_value: int) -> RefCounted:
	var holder := Node3D.new()
	var builder := FAVELA.build(holder, seed_value)
	holder.free()
	return builder

func test_default_favela_has_no_cut_houses() -> void:
	# Arrange / Act
	var builder := _build(4519)
	# Assert
	var cut: int = builder.call("cut_houses")
	_expect(cut == 0, "%d casa(s) cortada(s) pelo morro" % cut)

func test_other_seeds_have_no_cut_houses() -> void:
	for seed_value in [1, 77, 2026]:
		var cut: int = _build(seed_value).call("cut_houses")
		_expect(cut == 0, "semente %d: %d casa(s) cortada(s)" % [seed_value, cut])

func test_houses_rest_on_terrain_without_floating() -> void:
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

func test_favela_keeps_enough_houses() -> void:
	var count: int = _build(4519).get("houses")
	_expect(count >= 250, "só %d casas" % count)

func test_side_hills_do_not_reach_alley_rows() -> void:
	# The side rows end about 24.5 m from the court center.
	var builder := _build(4519)
	for z in [-18.0, 0.0, 18.0]:
		for side in [-1.0, 1.0]:
			var h: float = builder.call("terrain", Vector3(side * 24.5, 0, z))
			_expect(h == 0.0, "morro com %.2f m atrás da fileira em x=%.1f z=%.1f" % [h, side * 24.5, z])
