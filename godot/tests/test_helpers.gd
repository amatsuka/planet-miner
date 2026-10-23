# Порт HelpersTests (Unity): помощники M5 (GDD §5, §6) — хаб, грузовая клеть, грузовые дроны, шахтёры.
extends GdUnitTestSuite

const Block := DepthLevelDef.Block
const Refusal := Hub.Refusal
const Spot := GameState.Spot
const NONE := Vector2i(-1, -1)

var mars := Mars.planet
var cargo := mars.units.find(mars.units.filter(func(u: UnitDef) -> bool: return u.id == "cargo_drone")[0])
var miner := mars.units.find(mars.units.filter(func(u: UnitDef) -> bool: return u.id == "miner_drone")[0])
var state: GameState
var sim: Simulation


func before_test() -> void:
	state = Mars.game()
	sim = Simulation.new(state, mars)


static func costs(cost: Dictionary) -> Dictionary:
	var named := {}
	for r: ResourceDef in cost:
		named[r.id] = cost[r]
	return named


# Хаб нужного уровня построен, аватар стоит у него.
func at_hub(level: int) -> void:
	var hub := Mars.plot("drone_hub")
	state.plots[hub] = level
	Mars.stand_at(state, hub)


func add(def: int, mk := 1, ore := "stone") -> GameState.Unit:
	var unit := GameState.Unit.new()
	unit.def = def
	unit.mk = mk
	unit.ore = Mars.resource(ore)
	unit.pos = Mars.center(Mars.plot("drone_hub"))
	state.units.append(unit)
	return unit


func test_hub_builds_one_unit_at_a_time_charged_on_start() -> void: # GDD §6: грузовой Mk I — 6 Кам, 6 Fe, 8 с
	at_hub(1)
	var stone := Mars.resource("stone")
	var iron := Mars.resource("iron_ore")
	var before := [state.storage[stone], state.storage[iron]]
	assert_bool(sim.hub.build(cargo, 1)).is_true()
	assert_array([state.storage[stone], state.storage[iron]]).override_failure_message("цена на старте") \
		.is_equal([before[0] - 6, before[1] - 6])
	assert_int(sim.hub.check(cargo, 1)).override_failure_message("один юнит за раз").is_equal(Refusal.BUSY)
	Mars.run(sim, 7.9)
	assert_array(state.units).is_empty()
	Mars.run(sim, 0.2)
	assert_int(state.units.size()).is_equal(1)
	assert_array([state.units[0].def, state.units[0].mk]).is_equal([cargo, 1])
	assert_int(sim.hub.check(cargo, 1)).is_equal(Refusal.NONE)


func test_hub_refuses_by_level_tech_model_and_slots() -> void: # GDD §6
	assert_int(sim.hub.check(cargo, 1)).is_equal(Refusal.HUB)
	state.plots[Mars.plot("drone_hub")] = 1
	assert_int(sim.hub.check(miner, 1)).override_failure_message("шахтёр — с T1 «Дрон-шахтёр»").is_equal(Refusal.TECH)
	assert_int(sim.hub.check(cargo, 2)).override_failure_message("Mk II — с хабом 2").is_equal(Refusal.MK)
	for i in 3:
		add(cargo)
	assert_int(sim.hub.check(cargo, 1)).override_failure_message("грузовых при хабе 1 — 3").is_equal(Refusal.SLOTS)
	state.researched[Mars.tech("miner_drone")] = true
	assert_int(sim.hub.check(miner, 1)).override_failure_message("шахтёры — свой счёт слотов").is_equal(Refusal.NONE)


func test_upgrade_costs_sixty_percent_up_and_keeps_old_model_until_done() -> void: # GDD §6
	at_hub(3)
	add(cargo)
	assert_dict(costs(sim.hub.price(miner, 3, 0))).override_failure_message("10 Ст ровно в 6, 4 Ti — вверх") \
		.is_equal({"steel": 6, "cable": 3, "titanium": 3})
	assert_dict(costs(sim.hub.price(cargo, 2, 0))).is_equal({"steel": 3, "cable": 2})
	state.storage[Mars.resource("steel")] = 10
	state.storage[Mars.resource("cable")] = 10
	assert_bool(sim.hub.upgrade(0, 2)).is_true()
	Mars.run(sim, 9.9)
	assert_int(state.units[0].mk).override_failure_message("пока идёт апгрейд — прежняя модель").is_equal(1)
	Mars.run(sim, 0.2)
	assert_int(state.units[0].mk).override_failure_message("время сборки новой модели — 10 с").is_equal(2)
	assert_int(sim.hub.check(cargo, 2, 0)).override_failure_message("не выше нынешней").is_equal(Refusal.MK)


func test_miner_takes_level_by_hardness_and_ore_of_that_level() -> void: # GDD §6
	at_hub(2)
	var unit := add(miner)
	unit.cell = Vector2i(3, 3)
	var copper := Mars.resource("copper_ore")
	var iron := Mars.resource("iron_ore")
	assert_bool(sim.hub.assign(0, 1, copper)).override_failure_message("L2 твёрже Mk I").is_false()
	assert_bool(sim.hub.assign(0, 0, copper)).override_failure_message("меди на L1 нет").is_false()
	assert_bool(sim.hub.assign(0, 0, iron)).is_true()
	assert_array([unit.level, unit.ore, unit.cell]).override_failure_message("прежний блок брошен").is_equal([0, iron, NONE])
	unit.mk = 2
	assert_bool(sim.hub.assign(0, 1, copper)).is_true()


func test_backpack_goes_into_cage_below_only_with_cargo_drone_up_to_shared_buffer() -> void: # GDD §5: буфер Лифта 1 — 80
	var a := state.avatar
	var iron := Mars.resource("iron_ore")
	a.backpack[iron] = 30
	AvatarInCage.board(state, mars, 10)
	Mars.run(sim, 0.1)
	assert_int(a.backpack[iron]).override_failure_message("без грузового дрона рюкзак не сдаётся").is_equal(30)

	add(cargo)
	state.crates[Mars.resource("stone")] = 60 # ящики у устья — в том же буфере
	AvatarInCage.board(state, mars, 0)
	Mars.run(sim, 0.1)
	assert_int(a.backpack[iron]).override_failure_message("на верхней станции не сдаётся").is_equal(30)

	AvatarInCage.board(state, mars, 10)
	Mars.run(sim, Simulation.STEP)
	assert_array([state.cage[iron], a.backpack[iron]]).override_failure_message("сколько примет буфер, остальное — в рюкзаке") \
		.is_equal([20, 10])


func test_cage_lifts_rate_times_k_fullest_first() -> void: # GDD §4, §5: 40 ед./мин × K остальных
	Mars.first_level_base(state) # 19 против 20: K 0.95
	var iron := Mars.resource("iron_ore")
	var stone := Mars.resource("stone")
	state.cage[iron] = 50
	state.cage[stone] = 10
	Mars.run(sim, 30.5)
	assert_array([state.crates[iron], state.crates[stone]]).override_failure_message("30.5 с × 40 / 60 × 0.95 = 19.3") \
		.is_equal([19, 0])
	assert_int(state.cage[iron]).is_equal(31)


func test_free_cargo_drones_take_biggest_waiting_load_minus_claimed() -> void: # GDD §6
	state.plots[Mars.plot("drone_hub")] = 1
	state.plots[Mars.plot("smelter")] = 1
	for i in 3:
		add(cargo)
	state.crates[Mars.resource("iron_ore")] = 25
	state.lines[0].input = int(mars.smelter.building.stat("input_buffer", 1)) # вход полон — туда не везут
	state.lines[0].output = 10
	Mars.run(sim, Simulation.STEP)
	# 25 в ящиках → 15 за вычетом первого → 5 < 10 продукта.
	assert_array(state.units.map(func(u: GameState.Unit) -> int: return u.trip.from)).is_equal([Spot.CRATES, Spot.CRATES, Spot.SMELTER])
	assert_array(state.units.map(func(u: GameState.Unit) -> int: return u.trip.amount)).is_equal([10, 10, 10])


func test_cargo_drones_run_crates_smelter_and_storage_then_wait_at_hub() -> void: # GDD §6
	var hub := Mars.plot("drone_hub")
	var smelter := Mars.plot("smelter")
	state.plots[hub] = 1
	state.plots[smelter] = 1
	add(cargo)
	add(cargo)
	var iron := Mars.resource("iron_ore")
	var stone := Mars.resource("stone")
	var ore := sim.smelting.resource(state.lines[0].recipe, true)
	var product := sim.smelting.resource(state.lines[0].recipe, false)
	state.crates[iron] = 25
	state.crates[stone] = 5 # Кам на складе 150 из 150 — стоит
	state.lines[0].output = 10
	var stored := state.storage[iron] + 25
	var products := state.storage[product]

	Mars.run(sim, 120)
	assert_array([state.crates[iron], state.crates[stone]]).override_failure_message("ресурс без места на складе стоит").is_equal([0, 5])
	assert_int(state.storage[product]).override_failure_message("продукт — на склад").is_greater_equal(products + 10)
	assert_int(stored - state.storage[ore]).override_failure_message("вход линии наполнен со склада").is_greater_equal(20)

	state.plots[smelter] = 0 # работы нет; руду, которую вёз в плавильню, везёт назад на склад
	Mars.run(sim, 60)
	assert_bool(state.units.all(func(u: GameState.Unit) -> bool: return u.pos == Mars.center(hub) and u.trip.amount == 0)) \
		.override_failure_message("ждут в хабе").is_true()


# Шахта L1 сплошь порода, кроме ствола; блоки ниже — относительно левой стенки ствола.
func solid_mine() -> void:
	var left := mars.shaft_left
	for x in state.width:
		for y in state.height:
			if x < left or x >= left + mars.shaft_width or y >= state.shaft_depth(mars):
				state.mine[state.cell(x, y)] = Block.ROCK


func cell(dx: int, y: int) -> Vector2i:
	return Vector2i(mars.shaft_left + dx, y)


func block(c: Vector2i) -> int:
	return state.mine[state.cell(c.x, c.y)]


func put(c: Vector2i, b: int) -> void:
	state.mine[state.cell(c.x, c.y)] = b


func test_miner_breaks_nearest_ore_connected_to_shaft_every_thirty_seconds() -> void: # GDD §6: Mk I — 3 ед. за 30 с
	solid_mine()
	var wall := cell(-1, 20)
	var behind := cell(-2, 20)
	var tunnel_end := cell(-5, 5)
	var closed := cell(-8, 12)
	for dx in range(-1, -5, -1):
		put(cell(dx, 5), Block.EMPTY) # тоннель аватара
	for c in [wall, behind, tunnel_end, closed]:
		put(c, Block.IRON)
	var iron := Mars.resource("iron_ore")
	var unit := add(miner, 1, "iron_ore")

	Mars.run(sim, 1) # без блока ищет раз в секунду
	assert_vector(unit.cell).override_failure_message("стенка ствола ближе конца тоннеля").is_equal(wall)
	Mars.run(sim, 29.9)
	assert_int(block(wall)).is_equal(Block.IRON)
	Mars.run(sim, 0.2)
	assert_array([block(wall), state.cage[iron]]).override_failure_message("руда сразу в клеть").is_equal([Block.EMPTY, 3])
	assert_vector(unit.cell).override_failure_message("вскрытая за ней руда — ближе тоннеля").is_equal(behind)

	Mars.run(sim, 70)
	assert_array([block(tunnel_end), block(closed)]).override_failure_message("руда без связи со стволом не тронута") \
		.is_equal([Block.EMPTY, Block.IRON])
	assert_array([unit.cell, state.cage[iron] + state.crates[iron]]).is_equal([NONE, 9])


func test_two_miners_take_different_blocks() -> void:
	solid_mine()
	var a := cell(-1, 20)
	var b := cell(mars.shaft_width, 25)
	for c in [a, b]:
		put(c, Block.IRON)
	add(miner, 1, "iron_ore")
	add(miner, 1, "iron_ore")
	Mars.run(sim, 1)
	assert_array(state.units.map(func(u: GameState.Unit) -> Vector2i: return u.cell)).contains_exactly_in_any_order([a, b])


func test_miner_stands_while_cage_buffer_is_full() -> void: # GDD §6: места нет — шахтёр стоит
	solid_mine()
	var ore := cell(-1, 20)
	put(ore, Block.IRON)
	add(miner, 1, "iron_ore")
	state.crates[Mars.resource("stone")] = 78 # свободно 2 из 80 — блоку нужно 3
	Mars.run(sim, 32)
	assert_int(block(ore)).is_equal(Block.IRON)
	state.crates[Mars.resource("stone")] = 0
	Mars.run(sim, Simulation.STEP)
	assert_int(block(ore)).is_equal(Block.EMPTY)


func test_miner_below_lift_depth_works_at_half_rate() -> void: # GDD §6: Mk II медь 3 ед. / 10 в мин = 18 с, ниже лифта ×0.5
	solid_mine()
	state.researched[Mars.tech("drill_2")] = true # L2 бурится
	for c in [cell(-1, 29), cell(-1, 30)]:
		put(c, Block.EMPTY) # тоннель аватара в L2
	var copper := cell(-1, 31)
	put(copper, Block.COPPER)
	var unit := add(miner, 2, "copper_ore")
	unit.level = 1
	Mars.run(sim, 1)
	assert_vector(unit.cell).is_equal(copper)
	Mars.run(sim, 35.9)
	assert_int(block(copper)).is_equal(Block.COPPER)
	Mars.run(sim, 0.2)
	assert_int(block(copper)).is_equal(Block.EMPTY)


func test_first_energy_point_with_two_miners_is_gdd() -> void: # GDD §4, ~5 мин: ЦК1, 2 ветряка; лифт, плавильня, лаборатория, хаб + 2 дрона, 2 турели
	Mars.first_level_base(state)
	add(miner)
	add(miner)
	add(cargo) # грузовой над базой энергию не ест
	var power := Power.of(state, mars)
	assert_array([power.generation, power.consumption]).is_equal([19.0, 22.0])
	assert_float(power.other_k).is_equal_approx(0.864, 1e-3)


# Замер для итога стадии: сколько добирают два шахтёра Mk I на L1 без тоннелей аватара — только
# руду в стенках ствола и связанную с ней, за партию 30 мин при пустой клети.
func test_miners_haul_from_shaft_alone(seed_: int, test_parameters := [[1], [7], [42]]) -> void:
	state = GameState.new(mars, seed_)
	var miners := Miners.new(state, mars)
	add(miner, 1, "stone")
	add(miner, 1, "iron_ore")
	var haul: Array[int] = []
	haul.resize(mars.resources.size())
	haul.fill(0)
	var last := 0
	for t in 30 * 60 * Simulation.RATE:
		state.tick += 1
		miners.tick()
		for r in haul.size():
			if state.cage[r] > 0:
				last = state.tick
			haul[r] += state.cage[r]
			state.cage[r] = 0
	print("[замер G2] seed %d: Кам %d, Fe %d, последний блок на %d с"
		% [seed_, haul[Mars.resource("stone")], haul[Mars.resource("iron_ore")], last / Simulation.RATE])
	assert_int(haul.reduce(func(s: int, n: int) -> int: return s + n, 0)).is_greater(0)
