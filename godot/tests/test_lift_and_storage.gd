# Порт LiftAndStorageTests (Unity). Мир Godot — z Unity с обратным знаком: где тест касается z,
# точка и ожидание зеркальны Unity.
extends GdUnitTestSuite

const Place := GameState.Place

var state: GameState
var sim: Simulation


func before_test() -> void:
	state = Mars.game()
	sim = Simulation.new(state, Mars.planet)


func mouth() -> Vector2:
	return Mars.center(Mars.plot("lift"))


# Тики симуляции с курсором на смещении offset от центра аватара или в точке мира target —
# пока аватар не сменил мир: курсор задан в координатах прежнего.
func run(seconds: float, offset: Vector2, target: Variant = null) -> void:
	var place := state.avatar.place
	var i := 0
	while i < roundi(seconds * Simulation.RATE) and state.avatar.place == place:
		var a := state.avatar
		var center := a.pos if a.place == Place.SURFACE else a.pos + Mars.planet.avatar.size / 2
		sim.intent = AvatarIntent.new(offset != Vector2.ZERO or target != null, target if target != null else center + offset)
		sim.advance(Simulation.STEP)
		i += 1


# Отойти от устья, чтобы взвести его, и вернуться — аватар в клети на верхней станции.
func in_cage() -> void:
	run(0.6, Vector2(10, 0))
	run(1, Vector2.ZERO, mouth())
	assert_int(state.avatar.place).override_failure_message("сел у устья").is_equal(Place.CAGE)


func test_mouth_boards_only_after_avatar_left_it() -> void: # GDD §2: зона устья 2.5 м
	run(1, Vector2.ZERO, mouth() + Vector2(0.5, 0))
	assert_int(state.avatar.place).override_failure_message("после подъёма устье не взведено").is_equal(Place.SURFACE)

	before_test()
	in_cage()
	assert_array([state.avatar.cage, state.avatar.cage_dir]).override_failure_message("клеть стоит наверху до команды") \
		.is_equal([0.0, 0])


func test_cage_rides_at_speed_coasts_to_next_station_and_exits_sideways() -> void: # GDD §5: 6 м/с, станции каждые 10 м
	in_cage()
	run(1, Vector2(0, 10))
	assert_float(state.avatar.cage).override_failure_message("за секунду").is_equal_approx(6.0, 0.01)

	run(4.0 / 6 - Simulation.STEP, Vector2.ZERO)
	assert_int(state.avatar.cage_dir).override_failure_message("ещё едет").is_equal(1)
	run(2 * Simulation.STEP, Vector2.ZERO)
	assert_array([state.avatar.cage, state.avatar.cage_dir]).override_failure_message("отпустил — доехал до станции 10 м") \
		.is_equal([10.0, 0])

	run(Simulation.STEP, Vector2(-10, 0))
	assert_int(state.avatar.place).is_equal(Place.MINE)
	assert_vector(state.avatar.pos).override_failure_message("в проёме станции, на полу") \
		.is_equal_approx(Vector2(Mars.planet.shaft_left - 0.8, 10 - 0.9), Vector2.ONE * 1e-5)
	run(0.2, Vector2(-10, 0))
	assert_int(state.avatar.place).override_failure_message("идёт от ствола").is_equal(Place.MINE)


func test_cage_charges_only_standing_at_station() -> void: # GDD §5: 30 ед./с
	in_cage()
	state.avatar.battery = 0
	run(1, Vector2.ZERO)
	assert_float(state.avatar.battery).override_failure_message("у верхней станции").is_equal_approx(30.0, 0.01)

	run(1, Vector2(0, 10))
	assert_float(state.avatar.battery).override_failure_message("на ходу не заряжает").is_equal_approx(30.0, 0.01)

	run(10, Vector2.ZERO)
	assert_float(state.avatar.battery).override_failure_message("до полной батареи").is_equal(120.0)


func test_shaft_from_mine_boards_cage_that_rides_to_nearest_station_and_up_to_surface() -> void:
	var wall := Mars.planet.shaft_left - 1
	state.mine[state.cell(wall, 12)] = DepthLevelDef.Block.EMPTY # пробитая стенка ствола между станциями, пол — стенка ряда 13
	state.avatar.place = Place.MINE
	state.avatar.pos = Vector2(wall + 0.1, 13 - 0.9)
	run(0.2, Vector2(10, 0))
	assert_int(state.avatar.place).override_failure_message("зашёл в ствол — в клети").is_equal(Place.CAGE)

	run(1, Vector2.ZERO)
	assert_array([state.avatar.cage, state.avatar.cage_dir]).override_failure_message("с 13 м — до ближайшей станции 10 м") \
		.is_equal([10.0, 0])

	run(2, Vector2(0, -10))
	assert_int(state.avatar.place).override_failure_message("доехал до верхней станции — на базе").is_equal(Place.SURFACE)
	assert_vector(state.avatar.pos).is_equal(mouth())
	assert_bool(state.avatar.armed).is_false()


func test_storage_takes_backpack_up_to_capacity_on_touch() -> void: # GDD §4: 150 на ресурс, не влезшее — в рюкзаке
	var storage := Mars.planet.storage
	state.avatar.backpack[0] = 10 # Кам: склад уже 150 из 150
	state.avatar.backpack[1] = 20 # Fe: 90
	run(4, Vector2.ZERO, Mars.center(Mars.plot("storage")))

	# Устье со стороны +z склада (в Unity — −z): упёрся в его край +z.
	assert_float(state.avatar.pos.y).override_failure_message("упёрся в площадку") \
		.is_equal_approx(storage.position.z + storage.building.pad.y / 2 + 0.8, 0.001)
	assert_array(state.storage).is_equal([150, 110, 0, 0, 0, 0, 0])
	assert_array(state.avatar.backpack).is_equal([10, 0, 0, 0, 0, 0, 0])


func test_slides_along_pad_it_leans_on() -> void: # вплотную к площадке — не на ней: шаг вдоль края не перебрасывает за площадку
	var storage := Mars.center(Mars.plot("storage"))
	run(4, Vector2.ZERO, storage)
	var leaning := state.avatar.pos
	assert_float(leaning.x).override_failure_message("доехал вдоль края под курсор, а не в угол площадки") \
		.is_equal_approx(storage.x, 0.2)
	run(0.2, Vector2.ZERO, Vector2(leaning.x - 100, storage.y))
	assert_float(state.avatar.pos.x).override_failure_message("скользит влево").is_less(leaning.x)
	assert_float(state.avatar.pos.y).override_failure_message("прижат к краю площадки").is_equal_approx(leaning.y, 0.001)


func test_surface_walks_at_speed_until_base_edge() -> void: # GDD §8: поверхность 6 м/с
	state.avatar.pos = Vector2(20, -5) # справа от склада, впереди пусто до края (в Unity — z 5)
	run(1, Vector2.ZERO, Vector2(1000, -5))
	assert_float(state.avatar.pos.x).override_failure_message("за секунду").is_equal_approx(26.0, 0.01)
	run(10, Vector2.ZERO, Vector2(1000, -5))
	var edge := -INF
	for plot in Mars.planet.plots:
		edge = maxf(edge, plot.position.x + plot.building.pad.x / 2)
	assert_float(state.avatar.pos.x).is_equal_approx(edge + Mars.planet.base_margin - 0.8, 0.001)
