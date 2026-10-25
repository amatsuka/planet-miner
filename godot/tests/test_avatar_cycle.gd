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


# Готово когда (M2, M5.5, M5.6): к устью — переход сам — падает в приямок и прилипает к дну — бур вниз, руда
# в рюкзак — толчком наверх из устья, переход сам — склад, ресурс прибавился. По пути — бюджет перехода M1: вниз ≤ 1.5 с, вверх ≤ 1.2 с,
# без потерянных тиков; в 2D здания не перекрываются и все в кадре.
func test_descend_drill_ascend_deposit() -> void:
	var state := _session.state
	var planet := _session.planet
	var a := state.avatar
	var transition: WorldTransition = _session.get_node("Transition")
	var mine: MineView = _session.get_node("Mine")
	var surface: SurfaceView = _session.get_node("Surface")
	var camera: Camera3D = _session.get_node("Camera")
	var mouth := planet.mouth
	var left := planet.mouth_left
	_tunnel(planet.pit_depth, Block.IRON) # приямок, под ним — железо

	# Старт у устья не взведён: отойти и вернуться.
	if not await _hold(func() -> Vector3: return mouth + Vector3.FORWARD * 4, func() -> bool: return a.armed, 2):
		return
	if not await _hold(func() -> Vector3: return mouth, func() -> bool: return transition.playing, 2):
		return
	await _transit(transition, state, 1.5)
	assert_bool(transition.underground).is_true()
	assert_int(a.place).override_failure_message("в шахте, в устье").is_equal(Place.MINE)
	_assert_spaced(surface.buildings(), surface.scale.x) # 1 м в масштабе базы
	_assert_framed(camera, surface.buildings())
	if not await _wait(func() -> bool: return a.stuck, 1, "упал в приямок и прилип"):
		return
	assert_vector(a.face).override_failure_message("стоит на дне приямка").is_equal(Vector2i(0, -1))

	# Правая кнопка вниз — бур в дно приямка, руда в рюкзак, блок исчезает с вида.
	var ore := Vector2i(left, planet.pit_depth)
	var iron := -1
	for o in planet.level_at(ore.y).ores:
		if o.block == Block.IRON:
			iron = planet.resources.find(o.resource)
	await _frame() # вид пересобрался с новым блоком
	var vertices := _vertices(mine)
	if not await _hold(func() -> Vector3: return mine.to_world(Vector2(left + 1, a.pos.y + 5)), func() -> bool: return a.backpack[iron] > 0, 3, MOUSE_BUTTON_RIGHT):
		return
	assert_int([state.mine[state.cell(ore.x, ore.y)], state.mine[state.cell(ore.x + 1, ore.y)]].count(Block.EMPTY)).is_equal(1)
	assert_float(a.battery).override_failure_message("бур сажает батарею").is_less(planet.avatar.battery)
	await _frame()
	assert_int(_vertices(mine)).override_failure_message("вид без разбитого блока") \
		.is_equal(vertices - PaletteMesh.cube[Mesh.ARRAY_VERTEX].size())

	# Правая кнопка вверх — толчок с дна приямка, вылетает из устья, переход сам.
	if not await _hold(func() -> Vector3: return mine.to_world(Vector2(left + 1, a.pos.y - 6)), func() -> bool: return a.place == Place.SURFACE, 3, MOUSE_BUTTON_RIGHT):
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


# Готово когда (M5.5): спуск в тоннель под устьем, прорубленный аватаром, — левая кнопка на правую стенку у верха,
# крюк зацепился — колесо к себе, трос короче — рывок вверх из устья, переход сам, крюки убраны.
func test_fly_out_of_mouth_on_hook() -> void:
	var state := _session.state
	var planet := _session.planet
	var a := state.avatar
	var transition: WorldTransition = _session.get_node("Transition")
	var mine: MineView = _session.get_node("Mine")
	var mouth := planet.mouth
	_tunnel(8, Block.ROCK)
	if not await _hold(func() -> Vector3: return mouth + Vector3.FORWARD * 4, func() -> bool: return a.armed, 2):
		return
	if not await _hold(func() -> Vector3: return mouth, func() -> bool: return transition.playing, 2):
		return
	await _transit(transition, state, 1.5)
	if not await _wait(func() -> bool: return a.stuck and a.pos.y >= 6, 1, "упал на дно тоннеля"):
		return
	var wall := planet.mouth_left + planet.mouth_width

	var battery := a.battery
	var aim := func() -> Vector3: return mine.to_world(Vector2(wall + 0.5, -3)) # луч к курсору — в стенку у верха
	var hooked := func() -> bool: return a.hooks.any(func(h: GameState.Hook) -> bool: return h.stage == GameState.Hook.Stage.ON)
	_runner.simulate_mouse_move(_screen(aim.call()))
	_runner.simulate_mouse_button_press(MOUSE_BUTTON_LEFT)
	var t := 0.0
	while not hooked.call() and t < 1:
		_runner.simulate_mouse_move(_screen(aim.call()))
		t += await _frame()
	assert_bool(hooked.call()).override_failure_message("крюк зацепился").is_true()
	assert_float(a.battery).override_failure_message("выстрел — 0.5 ед.").is_equal_approx(battery - planet.avatar.hook_drain, 1e-4)
	assert_bool(a.stuck).override_failure_message("висит, не липнет").is_false()
	for i in 8:
		_runner.simulate_mouse_button_pressed(MOUSE_BUTTON_WHEEL_UP)
	t = 0.0
	while a.place != Place.SURFACE and t < 3:
		_runner.simulate_mouse_move(_screen(aim.call()))
		t += await _frame()
	_runner.simulate_mouse_button_release(MOUSE_BUTTON_LEFT)
	assert_int(a.place).override_failure_message("вылетел из устья на базу").is_equal(Place.SURFACE)
	await _transit(transition, state, 1.2)
	assert_array(a.hooks).override_failure_message("крюки убраны").is_empty()


# Готово когда (M5.5, телефон): на базе палец ведёт к себе, как мышь; в шахте палец слева — стик вбок: ползёт
# по дну тоннеля, а мышь, которую Godot сделал из этого касания, — не ЛКМ-крюк; палец справа — крюк к пальцу, висит;
# второй палец справа с «Двойным крюком» — второй крюк; стик вверх на тросе — трос короче; поднял палец — его крюк
# отцепился.
func test_phone_stick_and_hook_fingers() -> void:
	var state := _session.state
	var planet := _session.planet
	var a := state.avatar
	var transition: WorldTransition = _session.get_node("Transition")
	var mine: MineView = _session.get_node("Mine")
	var camera: Camera3D = _session.get_node("Camera")
	var mouth := planet.mouth
	_tunnel(8, Block.ROCK)
	for target: Array in [[mouth + Vector3.FORWARD * 4, func() -> bool: return a.armed],
			[mouth, func() -> bool: return transition.playing]]:
		var at := func() -> Vector2: return camera.unproject_position(target[0])
		_touch(0, at.call(), true)
		if not await _finger(0, at, target[1], 2):
			return
		_touch(0, at.call(), false)
	await _transit(transition, state, 1.5)
	if not await _wait(func() -> bool: return a.stuck and a.pos.y >= 6, 1, "упал на дно тоннеля"):
		return

	var size := _session.get_viewport().get_visible_rect().size
	var stick := Vector2(size.x * 0.2, size.y * 0.6)
	var reach := Vector2(0, size.y * AvatarInput.STICK_RADIUS)
	var battery := a.battery
	var wall := planet.mouth_left + planet.mouth_width
	_touch(0, stick, true)
	if not await _finger(0, func() -> Vector2: return stick + Vector2(reach.y, 0), func() -> bool: return a.pos.x >= wall - 0.85, 3):
		return
	_touch(0, stick + Vector2(reach.y, 0), false)
	assert_bool(a.stuck).override_failure_message("стик вбок — ползёт прилипшим").is_true()
	assert_array(a.hooks).override_failure_message("касание стика — не крюк").is_empty()
	assert_float(a.battery).override_failure_message("крюк не стрелял").is_equal(battery)

	state.researched[Mars.tech("double_hook")] = true
	var on := func() -> Array: return a.hooks.filter(func(h: GameState.Hook) -> bool: return h.stage == GameState.Hook.Stage.ON)
	var top := mine.to_world(Vector2(wall + 0.5, -3))
	_touch(1, camera.unproject_position(top), true)
	if not await _finger(1, func() -> Vector2: return camera.unproject_position(top), func() -> bool: return on.call().size() == 1, 1):
		return
	assert_bool(a.stuck).override_failure_message("палец справа — висит").is_false()
	var side := mine.to_world(Vector2(wall + 0.5, a.pos.y + planet.avatar.size.y / 2))
	_touch(2, camera.unproject_position(side), true)
	if not await _finger(2, func() -> Vector2: return camera.unproject_position(side), func() -> bool: return on.call().size() == 2, 1):
		return

	var rope := func() -> float: return on.call().reduce(func(s: float, h: GameState.Hook) -> float: return s + h.rope, 0.0)
	var slack: float = rope.call()
	_touch(0, stick, true)
	var t := 0.0
	while t < 0.3:
		_drag(0, stick - reach)
		t += await _frame()
	_touch(0, stick - reach, false)
	assert_float(rope.call()).override_failure_message("стик вверх — трос короче").is_less(slack)

	_touch(2, camera.unproject_position(side), false)
	if not await _wait(func() -> bool: return on.call().size() == 1, 0.5, "второй палец поднят — его крюк отцепился"):
		return
	assert_int(on.call()[0].button).override_failure_message("висит на первом пальце").is_equal(0)
	_touch(1, camera.unproject_position(top), false)
	await _wait(func() -> bool: return on.call().is_empty(), 0.5, "первый палец поднят — отцепился")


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
	assert_bool(button.is_visible_in_tree()).override_failure_message("у устья меню нет").is_false()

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


# Готово когда (M4): у лаборатории — окно дерева, карточка «Бур II», старт → цена списана, изучение
# идёт → бур берёт замок L2 — базальт под низом L1. Лаборатория построена сразу — стройку проверяет M3.
func test_research_drill2_and_drill_rock_lock() -> void:
	var state := _session.state
	var planet := _session.planet
	var a := state.avatar
	var transition: WorldTransition = _session.get_node("Transition")
	var mine: MineView = _session.get_node("Mine")
	var window: Control = _session.get_node("UI/Tech/TechWindow")
	var lab := planet.plots.find(planet.lab)
	var drill2 := Mars.tech("drill_2")
	state.plots[lab] = 1
	var depth := planet.depth_levels[0].chunk_rows * planet.chunk_height
	assert_int(state.drill_depth(planet)).override_failure_message("без Бура II базальт L2 не бурится").is_equal(depth)

	if not await _hold(func() -> Vector3: return planet.lab.position, func() -> bool: return AvatarOnSurface.at(state, planet) == lab, 5):
		return
	await _frame() # панель увидела лабораторию
	await _click(_session.get_node("UI/Tech/LabMenu/Button"))
	var card: Button
	for label: Label in window.find_children("Name", "Label", true, false):
		if label.text == str(Texts.tech_name("drill_2")):
			card = label.get_parent()
	await _click(card)
	await _frame() # деталь показала выбранную
	var stored := state.storage.duplicate()
	var start: Button = window.get_node("Detail/Start")
	await _click(start)
	assert_int(state.research).override_failure_message("старт кнопкой, без закладки: " + start.get_node("Label").text) \
		.is_equal(drill2)
	var cost := planet.techs[drill2].cost
	for r in cost:
		var i := planet.resources.find(r)
		assert_int(state.storage[i]).override_failure_message(r.id).is_equal(stored[i] - cost[r])

	_runner.set_time_factor(9)
	var seconds := Research.new(state, planet).seconds(drill2) / Power.of(state, planet).other_k
	if not await _wait(func() -> bool: return state.researched[drill2], seconds + 0.1, "изучение"):
		return
	_runner.set_time_factor(1)
	assert_int(state.drill_depth(planet)).override_failure_message("Бур II → L2").is_greater(depth)

	# Окно — крестом: оно закрывает пол-экрана, нажатие в нём аватара не ведёт.
	await _click(window.get_node("Close"))
	assert_bool(window.visible).override_failure_message("окно закрыто").is_false()

	# Вниз в устье; под низом L1 — замок L2. Устье на экране — под панелью лаборатории: сначала отойти
	# вверх по кадру, панели гаснут.
	if not await _hold(func() -> Vector3: return planet.lab.position + Vector3(-6, 0, -6), func() -> bool: return AvatarOnSurface.at(state, planet) < 0, 2):
		return
	if not await _hold(func() -> Vector3: return planet.mouth, func() -> bool: return transition.playing, 5):
		return
	await _transit(transition, state, 1.5)
	# Спуск — не предмет теста: аватар ставится в пустую клетку низа L1, под ним — базальт замка L2.
	var basalt := Vector2i(planet.mouth_left, depth)
	_put(Vector2i(basalt.x, depth - 1), Block.EMPTY)
	_put(basalt, Block.ROCK)
	a.pos = Vector2(basalt.x, depth - planet.avatar.size.y)
	a.vel = Vector2.ZERO
	a.stuck = false
	a.grab = true
	if not await _hold(func() -> Vector3: return mine.to_world(Vector2(basalt.x + 0.4, depth + 3)), func() -> bool: return state.mine[state.cell(basalt.x, basalt.y)] == Block.EMPTY, 3, MOUSE_BUTTON_RIGHT):
		return


# Готово когда (M4): у склада кнопка «Взять руду для плавильни» → рюкзак с железом → у плавильни руда
# во вход, сталь в рюкзак → на склад. Плавильня построена сразу — стройку проверяет M3.
func test_ore_to_smelter_steel_to_storage() -> void:
	var state := _session.state
	var planet := _session.planet
	var a := state.avatar
	var smelter := planet.plots.find(planet.smelter)
	var storage := planet.plots.find(planet.storage)
	state.plots[smelter] = 1
	var recipe := planet.recipes[state.lines[0].recipe]
	var ore := planet.resources.find(recipe.input)
	var steel := planet.resources.find(recipe.output)
	var buffer := int(planet.smelter.building.stat("input_buffer", 1))

	if not await _hold(func() -> Vector3: return planet.storage.position, func() -> bool: return AvatarOnSurface.at(state, planet) == storage, 5):
		return
	await _frame() # меню увидело склад
	var stored := state.storage[ore]
	await _click(_session.get_node("UI/Smelter/Fetch/Button"))
	assert_int(a.backpack[ore]).override_failure_message("руды — сколько примет вход линии").is_equal(buffer)
	assert_int(state.storage[ore]).is_equal(stored - buffer)

	if not await _hold(func() -> Vector3: return planet.smelter.position, func() -> bool: return AvatarOnSurface.at(state, planet) == smelter, 5):
		return
	assert_int(a.backpack[ore]).override_failure_message("руда сдана во вход").is_equal(0)
	assert_int(state.lines[0].input).is_equal(buffer)
	await _frame()
	assert_bool(_session.get_node("UI/Smelter/Lines").visible).override_failure_message("у плавильни — её меню").is_true()

	_runner.set_time_factor(9)
	var batch := recipe.time / (planet.smelter.building.stat("speed", 1) * Power.of(state, planet).other_k)
	if not await _wait(func() -> bool: return a.backpack[steel] > 0, batch + 0.1, "партия"):
		return
	_runner.set_time_factor(1)

	var carried := a.backpack[steel]
	if not await _hold(func() -> Vector3: return planet.storage.position, func() -> bool: return state.storage[steel] > 0, 5):
		return
	assert_int(state.storage[steel]).override_failure_message("сталь на складе").is_equal(carried)


# Готово когда (M5): у хаба — меню, «Собрать Mk I» → цена списана, сборка × K → дрон над базой; руда
# в ящиках у устья доходит до склада без аватара. Хаб построен сразу — стройку проверяет M3.
func test_assemble_cargo_drone_carries_crates_to_storage() -> void:
	var state := _session.state
	var planet := _session.planet
	var surface: SurfaceView = _session.get_node("Surface")
	var hub := planet.plots.find(planet.drone_hub)
	var cargo := -1
	for i in planet.units.size():
		if planet.units[i].type == UnitDef.Type.CARGO:
			cargo = i
	var mk1 := planet.units[cargo].mk[0]
	state.plots[hub] = 1

	if not await _hold(func() -> Vector3: return planet.drone_hub.position, func() -> bool: return AvatarOnSurface.at(state, planet) == hub, 5):
		return
	await _frame() # меню увидело хаб
	var stored := state.storage.duplicate()
	var build: Button
	var lift: Button
	for row in _session.get_node("UI/HubMenu/List").get_children():
		if row.visible and row.has_node("Build") and row.get_node("Name").text.begins_with(str(Texts.unit_name(planet.units[cargo].id))):
			build = row.get_node("Build")
		if row.visible and row.has_node("Build") and row.get_node("Name").text.begins_with(str(Texts.lift_drone)):
			lift = row.get_node("Build")
	assert_array([lift != null and lift.disabled, lift.text if lift else ""]).override_failure_message("строка подъёмного — ждёт «Дрон-шахтёр»") \
		.is_equal([true, str(Texts.need_tech).format([Texts.miner_drone])])
	await _click(build)
	assert_int(state.assembly).override_failure_message("кнопка начала сборку, без закладки").is_equal(cargo)
	for r in mk1.cost:
		var i := planet.resources.find(r)
		assert_int(state.storage[i]).override_failure_message(r.id).is_equal(stored[i] - mk1.cost[r])

	_runner.set_time_factor(9)
	var seconds := mk1.build_time / Power.of(state, planet).other_k
	if not await _wait(func() -> bool: return state.units.size() > 0, seconds + 0.1, "сборка"):
		return
	await _frame() # вид поставил дрона
	var drones := surface.get_children().filter(func(n: Node) -> bool: return n.has_node("Body/Crate"))
	assert_int(drones.size()).override_failure_message("дрон над базой").is_equal(1)

	# Руда в ящиках у устья: дрон возит её на склад.
	var iron := -1
	for o in planet.depth_levels[0].ores:
		if o.block == Block.IRON:
			iron = planet.resources.find(o.resource)
	var before := state.storage[iron]
	state.crates[iron] = 5
	if not await _wait(func() -> bool: return state.storage[iron] >= before + 5, 30, "руда из ящиков на складе"):
		return
	_runner.set_time_factor(1)
	assert_int(state.crates.reduce(func(s: int, n: int) -> int: return s + n, 0)).override_failure_message("ящики пусты").is_equal(0)


# Готово когда (M5.6, шаг 2): подъёмный в шахте — дрон там, где летит; с грузом под ним голубой луч-трос и кусок руды.
func test_lift_drone_in_mine_carries_ore_on_beam() -> void:
	var state := _session.state
	var planet := _session.planet
	var mine: MineView = _session.get_node("Mine")
	var unit := GameState.Unit.new()
	unit.def = planet.units.find(planet.units.filter(func(u: UnitDef) -> bool: return u.type == UnitDef.Type.LIFT)[0])
	unit.mk = 1
	unit.pos = LiftDrones.center(LiftDrones.mouth(planet))
	state.units.append(unit)
	await _frame() # первый кадр сцены — ещё без _process
	await _frame()
	var lifts := mine.get_children().filter(func(n: Node) -> bool: return n.has_node("Beam"))
	assert_int(lifts.size()).is_equal(1)
	var lift: Node3D = lifts[0]
	assert_vector(lift.position).override_failure_message("дрон в устье").is_equal(Vector3(unit.pos.x, -unit.pos.y, 0))
	assert_bool(lift.get_node("Beam").visible).override_failure_message("пустой — без луча").is_false()

	unit.trip.resource = planet.resources.find(planet.depth_levels[0].ores[0].resource)
	unit.trip.amount = 3
	unit.trip.loaded = true
	unit.cell = Vector2i(planet.mouth_left, planet.pit_depth - 1)
	for y in range(1, 10):
		unit.path.append(Vector2i(planet.mouth_left, y)) # летит ~3 с: сдать не успеет
	await _frame()
	var chunk: MeshInstance3D = lift.get_node("Chunk")
	assert_array([lift.get_node("Beam").visible, chunk.visible, chunk.mesh != null]).override_failure_message("с грузом — луч и кусок руды") \
		.is_equal([true, true, true])


# Готово когда (M5.6 шаг 3): в шахте Q и касание кнопки «Выбросить» выбрасывают рюкзак кучей на пол, касание
# кнопки — не стик; свою кучу аватар не подбирает, хоть стоит на ней; подъёмный дрон поднимает её в ящики у устья.
func test_drop_backpack_by_key_and_button_lift_drone_takes_pile() -> void:
	var state := _session.state
	var planet := _session.planet
	var a := state.avatar
	var input: AvatarInput = _session.get_node("Input")
	var drop: Button = _session.get_node("UI/Hud/Drop")
	var iron := Mars.resource("iron_ore")
	_tunnel(4, Block.ROCK)
	await _frame()
	await _frame()
	assert_bool(drop.visible).override_failure_message("на базе кнопки нет").is_false()
	AvatarInMine.enter(state, planet)
	if not await _wait(func() -> bool: return a.stuck and a.pos.y >= 3 and not _session.get_node("Transition").playing, 3,
			"упал на дно тоннеля"):
		return
	assert_bool(drop.visible).override_failure_message("в шахте кнопка есть").is_true()

	a.backpack[iron] = 7
	await _runner.simulate_key_pressed(KEY_Q)
	if not await _wait(func() -> bool: return a.backpack[iron] == 0, 0.5, "Q — рюкзак выброшен"):
		return
	a.backpack[iron] = 5
	var at := drop.get_global_rect().get_center()
	_touch(0, at, true)
	await _frame()
	assert_dict(input._touches).override_failure_message("касание кнопки — не стик").is_empty()
	_touch(0, at, false)
	if not await _wait(func() -> bool: return a.backpack[iron] == 0, 0.5, "касание кнопки — рюкзак выброшен"):
		return
	for t in 10:
		await _frame()
	var lying := func() -> int: return state.piles.reduce(func(n: int, p: GameState.Pile) -> int: return n + p.amount, 0)
	assert_array(state.piles.map(func(p: GameState.Pile) -> Array: return [p.cell.y, p.resource, p.dropped])) \
		.override_failure_message("две кучи на дне, свои").contains_exactly([[3, iron, true], [3, iron, true]])
	assert_int(lying.call()).override_failure_message("стоит на куче — не подобрал").is_equal(12)
	assert_int(a.backpack[iron]).is_equal(0)

	var unit := GameState.Unit.new()
	unit.def = planet.units.find(planet.units.filter(func(u: UnitDef) -> bool: return u.type == UnitDef.Type.LIFT)[0])
	unit.mk = 1
	unit.pos = LiftDrones.center(LiftDrones.mouth(planet))
	state.units.append(unit)
	var crates := state.crates[iron]
	_runner.set_time_factor(9)
	var lifted := await _wait(func() -> bool: return state.crates[iron] == crates + 12, 30, "подъёмный поднял кучу в ящики")
	_runner.set_time_factor(1)
	if lifted:
		assert_array(state.piles).is_empty()
		assert_int(a.backpack[iron]).override_failure_message("аватар так и не подобрал").is_equal(0)


# Тоннель под устьем шириной в устье до глубины depth: стенки по бокам — порода, дно — floor_ во всю ширину
# устья, под ним — порода. Шахта партии — по случайному seed, тесту нужен известный разрез.
func _tunnel(depth: int, floor_: int) -> void:
	var planet := _session.planet
	var left := planet.mouth_left
	for y in depth + 2:
		for x in range(left - 1, left + planet.mouth_width + 1):
			var wall := x < left or x >= left + planet.mouth_width
			_put(Vector2i(x, y), Block.ROCK if wall or y > depth else floor_ if y == depth else Block.EMPTY)


func _put(c: Vector2i, b: int) -> void:
	var state := _session.state
	state.mine[state.cell(c.x, c.y)] = b
	state.hp[state.cell(c.x, c.y)] = _session.planet.level_at(c.y).hp(b)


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


# Держит кнопку (на базе — левую, в шахте ход — правую) на точке мира, пока не done; точка пересчитывается
# в экран каждый кадр — камера едет.
func _hold(world: Callable, done: Callable, seconds: float, button := MOUSE_BUTTON_LEFT) -> bool:
	_runner.simulate_mouse_move(_screen(world.call()))
	_runner.simulate_mouse_button_press(button)
	var t := 0.0
	while not done.call():
		if t >= seconds:
			fail("не дождался за %.1f с" % seconds)
			return false
		_runner.simulate_mouse_move(_screen(world.call()))
		t += await _frame()
	_runner.simulate_mouse_button_release(button)
	return true


# Палец index лёг (pressed) или поднялся в точке вьюпорта. Через Input, как на телефоне: Godot сам делает
# из первого пальца мышь (`emulate_mouse_from_touch`); точка — в координатах окна, как у мыши.
func _touch(index: int, at: Vector2, pressed: bool) -> void:
	var event := InputEventScreenTouch.new()
	event.index = index
	event.position = _session.get_viewport().get_final_transform() * at
	event.pressed = pressed
	Input.parse_input_event(event)
	Input.flush_buffered_events()


func _drag(index: int, at: Vector2) -> void:
	var event := InputEventScreenDrag.new()
	event.index = index
	event.position = _session.get_viewport().get_final_transform() * at
	Input.parse_input_event(event)
	Input.flush_buffered_events()


# Ведёт лёгший палец index к точке вьюпорта, пока не done; точка пересчитывается каждый кадр — камера едет.
func _finger(index: int, at: Callable, done: Callable, seconds: float) -> bool:
	var t := 0.0
	while not done.call():
		if t >= seconds:
			fail("палец %d: не дождался за %.1f с" % [index, seconds])
			return false
		_drag(index, at.call())
		t += await _frame()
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
