# Порт LiftAndStorageTests (Unity); лифта нет с M5.6 — устье. Мир Godot — z Unity с обратным знаком: где тест касается z,
# точка и ожидание зеркальны Unity.
extends GdUnitTestSuite

const Place := GameState.Place

var state: GameState
var sim: Simulation


func before_test() -> void:
	state = Mars.game()
	sim = Simulation.new(state, Mars.planet)


func mouth() -> Vector2:
	return Vector2(Mars.planet.mouth.x, Mars.planet.mouth.z)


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


# Отойти от устья, чтобы взвести его, и вернуться — аватар в шахте, в устье. Под приямком — порода:
# шахта по seed, а тесту нужно дно.
func in_mine() -> void:
	var planet := Mars.planet
	for x in range(planet.mouth_left, planet.mouth_left + planet.mouth_width):
		state.mine[state.cell(x, planet.pit_depth)] = DepthLevelDef.Block.ROCK
		state.hp[state.cell(x, planet.pit_depth)] = planet.level_at(planet.pit_depth).rock_hp
	run(0.6, Vector2(10, 0))
	run(1, Vector2.ZERO, mouth())
	assert_int(state.avatar.place).override_failure_message("вошёл в устье").is_equal(Place.MINE)


func test_mouth_enters_mine_only_after_avatar_left_it_and_avatar_falls_into_pit() -> void: # GDD §2: зона 2.5 м, приямок 2×2
	run(1, Vector2.ZERO, mouth() + Vector2(0.5, 0))
	assert_int(state.avatar.place).override_failure_message("после подъёма устье не взведено").is_equal(Place.SURFACE)

	before_test()
	in_mine()
	var planet := Mars.planet
	assert_vector(state.avatar.pos).override_failure_message("по центру устья у поверхности") \
		.is_equal(Vector2(planet.mouth_left + (planet.mouth_width - planet.avatar.size.x) / 2, 0))
	run(1, Vector2.ZERO)
	var pos := state.avatar.pos
	assert_array([state.avatar.stuck, state.avatar.face]).override_failure_message("упал и прилип к дну приямка") \
		.is_equal([true, Vector2i(0, -1)])
	assert_float(pos.y).is_equal_approx(planet.pit_depth - planet.avatar.size.y, 1e-4)
	run(1, Vector2.ZERO)
	assert_vector(state.avatar.pos).override_failure_message("без ввода стоит").is_equal(pos)


func test_pushes_off_pit_floor_out_of_mouth_to_base() -> void: # GDD §2, §8: наверх — вылетом из устья
	in_mine()
	run(1, Vector2.ZERO)
	run(1, Vector2(0, -10))
	assert_int(state.avatar.place).override_failure_message("вылез из устья — на базе").is_equal(Place.SURFACE)
	assert_vector(state.avatar.pos).is_equal(mouth())
	assert_bool(state.avatar.armed).is_false()


func test_battery_charges_on_surface_only() -> void: # GDD §8: 30 ед./с
	state.avatar.battery = 0
	run(1, Vector2.ZERO)
	assert_float(state.avatar.battery).override_failure_message("на базе").is_equal_approx(30.0, 0.01)
	run(10, Vector2.ZERO)
	assert_float(state.avatar.battery).override_failure_message("до полной батареи").is_equal(120.0)

	in_mine()
	state.avatar.battery = 0
	run(1, Vector2.ZERO)
	assert_float(state.avatar.battery).override_failure_message("в шахте не заряжает").is_equal(0.0)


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
