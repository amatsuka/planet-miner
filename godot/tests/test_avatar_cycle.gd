## Циклы мышью, как у игрока (AvatarCycleTests Unity): сцена main — gdUnit4 scene_runner без окна,
## мышь виртуальная. Время — сумма дельт кадров: тест идёт в реальном темпе.
extends GdUnitTestSuite

const Place := GameState.Place
const Block := DepthLevelDef.Block

var _runner: GdUnitSceneRunner
var _session: GameSession


func before_test() -> void:
	_runner = scene_runner("res://game/main.tscn")
	_session = _runner.scene()


# Готово когда (M2): к устью — переход сам — клеть до станции — бур, руда в рюкзак — подъём,
# переход сам — склад, ресурс прибавился. По пути — бюджет перехода M1: вниз ≤ 1.5 с, вверх ≤ 1.2 с,
# без потерянных тиков; в 2D здания не перекрываются и все в кадре.
func test_descend_drill_ascend_deposit() -> void:
	var state := _session.state
	var planet := _session.planet
	var a := state.avatar
	var transition: WorldTransition = _session.get_node("Transition")
	var mine: MineView = _session.get_node("Mine")
	var surface: SurfaceView = _session.get_node("Surface")
	var camera: Camera3D = _session.get_node("Camera")
	var mouth := planet.lift.position

	# Старт у устья не взведён: отойти и вернуться.
	if not await _hold(func() -> Vector3: return mouth + Vector3.FORWARD * 4, func() -> bool: return a.armed, 2):
		return
	if not await _hold(func() -> Vector3: return mouth, func() -> bool: return transition.playing, 2):
		return
	await _transit(transition, state, 1.5)
	assert_bool(transition.underground).is_true()
	assert_int(a.place).override_failure_message("клеть ждёт на верхней станции").is_equal(Place.CAGE)
	_assert_spaced(surface.buildings(), surface.scale.x) # 1 м в масштабе базы
	_assert_framed(camera, surface.buildings())

	# Курсор ниже — клеть едет; отпустил — доезжает до станции по ходу.
	var shaft := planet.shaft_left + planet.shaft_width / 2.0
	var step := planet.lift.building.stat("station_step", 1)
	if not await _hold(func() -> Vector3: return mine.to_world(Vector2(shaft, a.cage + 5)), func() -> bool: return a.cage > step / 2, 2):
		return
	var t := 0.0
	while a.cage_dir != 0:
		if t > 2:
			fail("клеть встаёт на станцию")
			return
		t += await _frame()
	assert_float(a.cage).is_equal(step)

	# За левой стенкой в ряду проёма — железо: вбок — выход и бур, руда в рюкзак, блок исчезает с вида.
	var ore := Vector2i(planet.shaft_left - 2, int(step) - 1)
	state.mine[state.cell(ore.x, ore.y)] = Block.IRON
	state.hp[state.cell(ore.x, ore.y)] = planet.level_at(ore.y).hp(Block.IRON)
	var iron := -1
	for o in planet.level_at(ore.y).ores:
		if o.block == Block.IRON:
			iron = planet.resources.find(o.resource)
	await _frame() # вид пересобрался с новым блоком
	var vertices := _vertices(mine)
	if not await _hold(func() -> Vector3: return mine.to_world(Vector2(ore.x - 4, ore.y + 0.5)), func() -> bool: return a.backpack[iron] > 0, 3):
		return
	assert_int(state.mine[state.cell(ore.x, ore.y)]).is_equal(Block.EMPTY)
	assert_float(a.battery).override_failure_message("бур сажает батарею").is_less(planet.avatar.battery)
	await _frame()
	assert_int(_vertices(mine)).override_failure_message("вид без разбитого блока") \
		.is_equal(vertices - PaletteMesh.cube[Mesh.ARRAY_VERTEX].size())

	# Назад в ствол — клеть; курсор выше — подъём до верхней станции, переход сам.
	if not await _hold(func() -> Vector3: return mine.to_world(Vector2(shaft, ore.y + 0.5)), func() -> bool: return a.place == Place.CAGE, 2):
		return
	if not await _hold(func() -> Vector3: return mine.to_world(Vector2(shaft, a.pos.y - 6)), func() -> bool: return a.place == Place.SURFACE, 4):
		return
	await _transit(transition, state, 1.2)
	assert_bool(transition.underground).is_false()

	# Упёрся в площадку склада — рюкзак сдан.
	var stored := state.storage[iron]
	var carried := a.backpack[iron]
	if not await _hold(func() -> Vector3: return planet.storage.position, func() -> bool: return state.storage[iron] > stored, 5):
		return
	assert_int(state.storage[iron]).is_equal(stored + carried)
	assert_int(a.backpack.reduce(func(s: int, n: int) -> int: return s + n, 0)).is_equal(0)


# Готово когда (M3): аватар у пустого участка → меню, кнопка → закладка 2 с → списание → таймер → здание
# на участке. Нажатие кнопки не ведёт аватара — иначе он ушёл бы с участка и закладка сбросилась бы.
func test_lay_and_build_on_empty_plot() -> void:
	var state := _session.state
	var planet := _session.planet
	var surface: SurfaceView = _session.get_node("Surface")
	var button: Button = _session.get_node("UI/BuildMenu/Button")
	var smelter := planet.plots.find(planet.smelter)
	var plot := planet.plots[smelter]
	assert_int(state.plots[smelter]).override_failure_message("плавильня на старте пуста").is_equal(0)
	assert_bool(button.is_visible_in_tree()).override_failure_message("у лифта меню нет").is_false()

	if not await _hold(func() -> Vector3: return plot.position, func() -> bool: return AvatarOnSurface.at(state, planet) == smelter, 5):
		return
	await _frame() # меню увидело участок и разложилось
	assert_bool(button.is_visible_in_tree()).override_failure_message("у участка — меню").is_true()
	assert_bool(button.disabled).override_failure_message("на плавильню 1 хватает стартовых ресурсов").is_false()

	var stored := state.storage.duplicate()
	var standing := state.avatar.pos
	await _click(button)
	assert_int(state.laying).override_failure_message("кнопка начала закладку").is_equal(smelter)
	assert_vector(state.avatar.pos).override_failure_message("нажатие над меню не ведёт аватара").is_equal(standing)

	# Дальше аватар стоит: ждём таймеры правил с ускорением раннера.
	_runner.set_time_factor(9)
	var level := plot.building.levels[0]
	if not await _wait(func() -> bool: return state.build[smelter] > 0, planet.lay_time + 0.1, "закладка"):
		return
	for r in level.cost:
		var i := planet.resources.find(r)
		assert_int(state.storage[i]).override_failure_message(r.id).is_equal(stored[i] - level.cost[r])

	var built := surface.buildings().size()
	if not await _wait(func() -> bool: return state.plots[smelter] > 0, level.build_time + 0.1, "стройка"):
		return
	_runner.set_time_factor(1)
	await _frame() # вид поставил здание
	assert_int(surface.buildings().size()).override_failure_message("здание на участке").is_equal(built + 1)


# Нажатие мышью по кнопке интерфейса: точка — в координатах окна, как у _screen.
func _click(button: Button) -> void:
	_runner.simulate_mouse_move(_session.get_viewport().get_final_transform() * button.get_global_rect().get_center())
	await _runner.simulate_frames(1)
	_runner.simulate_mouse_button_press(MOUSE_BUTTON_LEFT)
	await _runner.simulate_frames(1)
	_runner.simulate_mouse_button_release(MOUSE_BUTTON_LEFT)
	await _runner.simulate_frames(1)


# Кадры без ввода, пока не done; время — игровое (с ускорением раннера).
func _wait(done: Callable, seconds: float, what: String) -> bool:
	var t := 0.0
	while not done.call():
		if t >= seconds:
			fail("%s: не дождался за %.1f с" % [what, seconds])
			return false
		t += await _frame()
	return true


# Точка мира → координаты окна: без окна вьюпорт 1920×1080 растянут в окно поменьше, а мышь runner'а — в окне.
func _screen(world: Vector3) -> Vector2:
	var camera: Camera3D = _session.get_node("Camera")
	return _session.get_viewport().get_final_transform() * camera.unproject_position(world)


# Кадр сцены; его дельта, с.
func _frame() -> float:
	await _runner.simulate_frames(1)
	return _session.get_process_delta_time()


# Держит левую кнопку на точке мира, пока не done; точка пересчитывается в экран каждый кадр — камера едет.
func _hold(world: Callable, done: Callable, seconds: float) -> bool:
	_runner.simulate_mouse_move(_screen(world.call()))
	_runner.simulate_mouse_button_press(MOUSE_BUTTON_LEFT)
	var t := 0.0
	while not done.call():
		if t >= seconds:
			fail("не дождался за %.1f с" % seconds)
			return false
		_runner.simulate_mouse_move(_screen(world.call()))
		t += await _frame()
	_runner.simulate_mouse_button_release(MOUSE_BUTTON_LEFT)
	return true


func _transit(transition: WorldTransition, state: GameState, budget: float) -> void:
	assert_bool(transition.playing).override_failure_message("переход запустился сам").is_true()
	var seconds := 0.0
	var last := 0.0
	var tick := state.tick
	while transition.playing:
		last = await _frame()
		seconds += last
	assert_float(seconds).override_failure_message("длительность %.3f с" % seconds).is_less_equal(budget + last)
	assert_int(state.tick - tick).override_failure_message("тики за переход") \
		.is_between(int(seconds / Simulation.STEP) - 1, int(seconds / Simulation.STEP) + 1)


static func _vertices(mine: MineView) -> int:
	var n := 0
	for m in mine.find_children("*", "MeshInstance3D", true, false):
		var mesh: Mesh = m.mesh
		n += mesh.surface_get_array_len(0) if mesh.get_surface_count() > 0 else 0
	return n


static func _box(building: Node3D) -> AABB:
	var box: AABB
	for m in building.find_children("*", "MeshInstance3D", true, false):
		var b: AABB = m.global_transform * m.get_aabb()
		box = b if box.size == Vector3.ZERO else box.merge(b)
	return box


# Полоса 2D смотрит вдоль z: перекрытие — пересечение по x, зазор не меньше gap (GDD §2).
func _assert_spaced(buildings: Array[Node3D], gap: float) -> void:
	assert_int(buildings.size()).override_failure_message("на полосе есть здания").is_greater(1)
	buildings.sort_custom(func(p: Node3D, q: Node3D) -> bool: return _box(p).position.x < _box(q).position.x)
	for i in range(1, buildings.size()):
		var space := _box(buildings[i]).position.x - _box(buildings[i - 1]).end.x
		assert_float(space).override_failure_message("%s → %s" % [buildings[i - 1].name, buildings[i].name]) \
			.is_greater_equal(gap - 1e-3)


# Кадр 2D (GDD §2): полоса базы — верхняя четверть, все здания целиком в кадре. Экран — y вниз.
func _assert_framed(camera: Camera3D, buildings: Array[Node3D]) -> void:
	var frame := camera.get_viewport().get_visible_rect().size
	assert_float(camera.unproject_position(Vector3.ZERO).y / frame.y).override_failure_message("линия земли") \
		.is_equal_approx(0.25, 1e-3)
	for b in buildings:
		var box := _box(b)
		var low := camera.unproject_position(box.position)
		var high := camera.unproject_position(box.end)
		assert_float(low.x).override_failure_message(b.name).is_greater_equal(0)
		assert_float(high.x).override_failure_message(b.name).is_less_equal(frame.x)
		assert_float(high.y).override_failure_message(b.name).is_greater_equal(-1e-3 * frame.y)
