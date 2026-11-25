extends GdUnitTestSuite
## Golfe Corrida (design/gdd/golfe-caos.md, fase 3; game/golf/corrida_golfe.gd
## and the race in golfe.gd): points by the order into the cup, the round's
## ranking, everyone's balls in play at once and the deadline.

const RACE := preload("res://game/golf/corrida_golfe.gd")
const COURSE := preload("res://game/golf/campo_golfe.gd")
const GAME_SCENE := "res://game/golf/golfe.tscn"

func after_test() -> void:
	COURSE.use(0)
	COURSE.roof = false
	if Engine.get_main_loop().root.has_node("GameConfig"):
		GameConfig.set_meta("golfe_settings", {})

## A race round on the Morro against [param rivals], built in the tree.
func _race(rivals := ["Luis"], chaos := false) -> Node:
	GameConfig.set_meta("golfe_settings", {"rivals": rivals, "holes": 3, "course": 0, "chaos": chaos, "race": true})
	var game: Node = auto_free(load(GAME_SCENE).instantiate())
	add_child(game)
	game._race_begin()
	return game

func test_points_go_by_the_order_into_the_cup() -> void:
	assert_int(RACE.points_for(1)).is_equal(3)
	assert_int(RACE.points_for(2)).is_equal(2)
	assert_int(RACE.points_for(3)).is_equal(1)
	assert_int(RACE.points_for(4)).is_equal(0)
	assert_int(RACE.points_for(0)).is_equal(0)

func test_the_most_points_win_and_fewer_strokes_break_a_tie() -> void:
	# Arrange: B and C tie on points, C with fewer strokes.
	var points := [5, 9, 9, 2]
	var strokes := [14, 20, 18, 12]
	# Act
	var order := RACE.ranking(points, strokes)
	var place := RACE.places(points, strokes)
	# Assert
	assert_array(order).is_equal([2, 1, 0, 3])
	assert_array(place).is_equal([3, 2, 1, 4])

func test_everyone_gets_ready_at_once_when_the_race_starts() -> void:
	# Arrange / Act
	var game := _race(["Luis", "Hian"])
	# Assert
	assert_str(game.state).is_equal("corrida")
	for g in game.golfers:
		assert_str(g.race_phase).is_equal("espera")

func test_two_golfers_balls_fly_at_the_same_time() -> void:
	# Arrange: both swing their own shot, no turns.
	var game := _race()
	var you = game.golfers[0]
	var luis = game.golfers[1]
	for g in [you, luis]:
		g.race_phase = "voo"
		game._launch_ball(g, {"velocity": Vector3(0, 12, -25), "back": 0.0, "side": 0.0, "keep": 0.75, "wind": Vector3.ZERO})
	# Act
	game._race_balls(1.0 / 60.0)
	# Assert
	assert_bool(you.ball.moving()).is_true()
	assert_bool(luis.ball.moving()).is_true()
	assert_int(you.strokes).is_equal(1)
	assert_int(luis.strokes).is_equal(1)

func test_your_own_presses_swing_without_waiting_a_turn() -> void:
	# Arrange: your ball at rest and lined up while the rival is mid-swing.
	var game := _race()
	var you = game.golfers[0]
	var luis = game.golfers[1]
	game._race_ready(you)
	luis.race_phase = "precisao"
	# Act: the three presses.
	game._press_race(you, "tacada")
	you.race_mark = 0.8
	game._press_race(you, "tacada")
	you.race_mark = 0.0
	game._press_race(you, "tacada")
	# Assert
	assert_str(you.race_phase).is_equal("tacada")
	assert_float(you.race_power).is_equal_approx(0.8, 0.001)
	assert_str(luis.race_phase).is_equal("precisao")

func test_the_hole_ends_at_the_deadline_with_points_by_arrival() -> void:
	# Arrange: you are in first; the rival still out there.
	var game := _race(["Luis", "Hian"])
	var you = game.golfers[0]
	you.holed = true
	you.ball.state = "buraco"
	game._race_arrive(you)
	assert_float(game._race_left).is_equal(RACE.deadline())
	# Act: the clock runs out.
	game._race_left = 0.01
	game._race_frame(0.05)
	# Assert
	assert_str(game.state).is_equal("fim_buraco")
	assert_array(you.points).is_equal([3])
	assert_array(game.golfers[1].points).is_equal([0])
	assert_array(game.golfers[2].points).is_equal([0])

func test_on_lan_each_golfers_own_swing_and_points_reach_the_guest() -> void:
	# Arrange: the host's race, the rival mid-swing with a point.
	const STATE := preload("res://game/golf/estado_lan_golfe.gd")
	var host := _race()
	var rival = host.golfers[1]
	rival.race_phase = "forca"
	rival.race_aim = Vector3(1, 0, -1).normalized()
	rival.race_mark = 0.42
	rival.points = [3]
	var guest := _race()
	# Act
	STATE.apply(guest, STATE.pack(host))
	# Assert
	assert_str(guest.golfers[1].race_phase).is_equal("forca")
	assert_vector(guest.golfers[1].race_aim).is_equal_approx(rival.race_aim, Vector3.ONE * 0.001)
	assert_array(guest.golfers[1].points).is_equal([3])
	# This screen still follows its own golfer.
	assert_int(guest.current).is_equal(guest.golfers.find(guest.own_golfer()))
