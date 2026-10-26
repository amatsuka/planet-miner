# Порт HelpersTests (Unity): помощники M5 (GDD §6) — хаб, грузовые дроны, шахтёры.
extends GdUnitTestSuite

const Block := DepthLevelDef.Block
const Refusal := Hub.Refusal
const Spot := GameState.Spot
const NONE := Vector2i(-1, -1)

var mars := Mars.planet
var cargo := mars.units.find(mars.units.filter(func(u: UnitDef) -> bool: return u.id == "cargo_drone")[0])
var miner := mars.units.find(mars.units.filter(func(u: UnitDef) -> bool: return u.id == "miner_drone")[0])
var lift := mars.units.find(mars.units.filter(func(u: UnitDef) -> bool: return u.id == "lift_drone")[0])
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


# Шахта сплошь порода, кроме приямка и тоннеля аватара под ним шириной в устье до глубины depth;
# блоки ниже — относительно левого столбца устья.
func solid_mine(depth := 30) -> void:
	var left := mars.mouth_left
	for x in state.width:
		for y in state.height:
			var rock := x < left or x >= left + mars.mouth_width or y >= maxi(depth, mars.pit_depth)
			state.mine[state.cell(x, y)] = Block.ROCK if rock else Block.EMPTY


func cell(dx: int, y: int) -> Vector2i:
	return Vector2i(mars.mouth_left + dx, y)


func block(c: Vector2i) -> int:
	return state.mine[state.cell(c.x, c.y)]


func put(c: Vector2i, b: int) -> void:
	state.mine[state.cell(c.x, c.y)] = b


func test_miner_breaks_nearest_ore_connected_to_mouth_every_thirty_seconds() -> void: # GDD §6: Mk I — 3 ед. за 30 с
	solid_mine()
	var wall := cell(-1, 4)
	var behind := cell(-2, 4)
	var tunnel_end := cell(-5, 15)
	var closed := cell(-8, 12)
	for dx in range(-1, -5, -1):
		put(cell(dx, 15), Block.EMPTY) # боковой тоннель аватара
	for c in [wall, behind, tunnel_end, closed]:
		put(c, Block.IRON)
	var iron := Mars.resource("iron_ore")
	var unit := add(miner, 1, "iron_ore")

	Mars.run(sim, 1) # без блока ищет раз в секунду
	assert_vector(unit.cell).override_failure_message("по пустоте от устья стенка ближе конца тоннеля").is_equal(wall)
	Mars.run(sim, 29.9)
	assert_int(block(wall)).is_equal(Block.IRON)
	Mars.run(sim, 0.2)
	assert_array([block(wall), piled(iron)]).override_failure_message("руда — кучей на пол").is_equal([Block.EMPTY, 3])
	assert_vector(unit.cell).override_failure_message("вскрытая за ней руда — ближе тоннеля").is_equal(behind)

	Mars.run(sim, 70)
	assert_array([block(tunnel_end), block(closed)]).override_failure_message("руда без связи с устьем не тронута") \
		.is_equal([Block.EMPTY, Block.IRON])
	assert_array([unit.cell, piled(iron)]).override_failure_message("шахтёр не стоит").is_equal([NONE, 9])


func piled(r: int) -> int:
	var n := 0
	for p in state.piles:
		if p.resource == r:
			n += p.amount
	return n


func test_miner_ore_falls_to_floor_and_avatar_picks_it_up() -> void: # GDD §6, §8
	solid_mine()
	var ore := cell(-1, 3)
	var floor_ := cell(-1, 4)
	put(ore, Block.IRON)
	put(floor_, Block.EMPTY) # под блоком пусто — руда падает до пола
	var iron := Mars.resource("iron_ore")
	add(miner, 1, "iron_ore")
	Mars.run(sim, 31.1)
	assert_int(state.piles.size()).is_equal(1)
	assert_array([state.piles[0].cell, state.piles[0].amount]).override_failure_message("лежит на полу под блоком") \
		.is_equal([floor_, 3])

	state.avatar.place = GameState.Place.MINE
	state.avatar.pos = Vector2(floor_) + Vector2(0.1, 0.1)
	Mars.run(sim, Simulation.STEP)
	assert_array([state.avatar.backpack[iron], state.piles.size()]).override_failure_message("аватар подобрал касанием") \
		.is_equal([3, 0])


func test_two_miners_take_different_blocks() -> void:
	solid_mine()
	var a := cell(-1, 20)
	var b := cell(mars.mouth_width, 25)
	for c in [a, b]:
		put(c, Block.IRON)
	add(miner, 1, "iron_ore")
	add(miner, 1, "iron_ore")
	Mars.run(sim, 1)
	assert_array(state.units.map(func(u: GameState.Unit) -> Vector2i: return u.cell)).contains_exactly_in_any_order([a, b])


func test_miner_on_l2_through_avatar_tunnel_works_at_full_rate() -> void: # GDD §6: Mk II медь 3 ед. / 10 в мин = 18 с
	solid_mine()
	state.researched[Mars.tech("drill_2")] = true # L2 бурится
	for c in [cell(-1, 29), cell(-1, 30)]:
		put(c, Block.EMPTY) # тоннель аватара через замок L2
	var copper := cell(-1, 31)
	put(copper, Block.COPPER)
	var unit := add(miner, 2, "copper_ore")
	unit.level = 1
	Mars.run(sim, 1)
	assert_vector(unit.cell).is_equal(copper)
	Mars.run(sim, 17.9)
	assert_int(block(copper)).is_equal(Block.COPPER)
	Mars.run(sim, 0.2)
	assert_int(block(copper)).is_equal(Block.EMPTY)


# Лифта нет (M5.6): давление ~5 мин без него возвращает замер шага 4 стадии.
func test_first_energy_point_with_two_miners_is_gdd() -> void: # GDD §4, ~5 мин: ЦК1, 2 ветряка; плавильня, лаборатория, хаб + 2 дрона, 2 турели
	Mars.first_level_base(state)
	add(miner)
	add(miner)
	add(cargo) # грузовой над базой энергию не ест
	var power := Power.of(state, mars)
	assert_array([power.generation, power.consumption]).is_equal([19.0, 19.0])
	assert_float(power.other_k).is_equal_approx(1.0, 1e-3)


# Подъёмный у устья, как из хаба.
func add_lift(mk := 1) -> GameState.Unit:
	var unit := add(lift, mk)
	unit.pos = LiftDrones.center(LiftDrones.mouth(mars))
	return unit


func test_hub_builds_lift_drone_at_mouth_in_shared_slots_eating_three_power() -> void: # GDD §4, §6
	at_hub(1)
	assert_int(sim.hub.check(lift, 1)).override_failure_message("подъёмный — с T1 «Дрон-шахтёр»").is_equal(Refusal.TECH)
	state.researched[Mars.tech("miner_drone")] = true
	var consumption := Power.of(state, mars).consumption
	assert_bool(sim.hub.build(lift, 1)).is_true()
	Mars.run(sim, mars.units[lift].mk[0].build_time / Power.of(state, mars).other_k + 0.1)
	assert_int(state.units.size()).is_equal(1)
	assert_vector(state.units[0].pos).override_failure_message("появился в устье").is_equal(LiftDrones.center(LiftDrones.mouth(mars)))
	assert_float(Power.of(state, mars).consumption - consumption).override_failure_message("+3 ⚡ за подъёмного").is_equal(3.0)

	add(miner)
	add(miner)
	assert_int(sim.hub.count(UnitDef.Type.LIFT)).override_failure_message("слоты — вместе с шахтёрами").is_equal(3)
	assert_int(sim.hub.check(lift, 1)).is_equal(Refusal.SLOTS)


# Готово когда (M5.6, шаг 2): дрон по пустоте поднимает кучу в ящики у устья, грузовой довозит их на склад.
func test_lift_drone_flies_through_void_to_crates_and_cargo_takes_them_to_storage() -> void: # GDD §6
	solid_mine(10)
	for dx in range(-1, -6, -1):
		put(cell(dx, 9), Block.EMPTY) # боковой тоннель по дну
	var pile := cell(-5, 9)
	var pocket := cell(-8, 4) # пещера без связи с устьем
	put(pocket, Block.EMPTY)
	var iron := Mars.resource("iron_ore")
	var stone := Mars.resource("stone")
	state.piles.append(GameState.Pile.new(pile, iron, 40))
	state.piles.append(GameState.Pile.new(pocket, stone, 3))
	var unit := add_lift()
	var k := Power.of(state, mars).other_k
	var leg := 14 / (mars.units[lift].stat("speed", 1) * k) # 9 вниз и 5 вбок по пустоте, в темпе × K

	Mars.run(sim, 1 + leg - 0.1) # ищет раз в секунду
	assert_array([unit.trip.loaded, piled(iron)]).override_failure_message("летит по пустоте, ещё не у кучи").is_equal([false, 40])
	Mars.run(sim, 0.2)
	assert_array([unit.trip.amount, piled(iron)]).override_failure_message("за рейс — до ёмкости Mk I").is_equal([30, 10])
	Mars.run(sim, leg)
	assert_int(state.crates[iron]).override_failure_message("сдал в ящики у устья").is_equal(30)

	Mars.run(sim, 4 * leg)
	assert_array([state.crates[iron], piled(iron), piled(stone)]).override_failure_message("куча поднята, пещера без связи не тронута") \
		.is_equal([40, 0, 3])
	assert_vector(unit.pos).override_failure_message("работы нет — висит у устья").is_equal(LiftDrones.center(LiftDrones.mouth(mars)))

	state.plots[Mars.plot("drone_hub")] = 1
	add(cargo)
	var stored := state.storage[iron]
	Mars.run(sim, 60)
	assert_array([state.crates[iron], state.storage[iron]]).override_failure_message("грузовой довёз ящики на склад") \
		.is_equal([0, stored + 40])


func test_free_lift_drones_take_biggest_pile_minus_claimed_nearest_on_tie() -> void: # GDD §6
	solid_mine(10)
	var far := cell(0, 9)
	var near := cell(0, 5)
	var iron := Mars.resource("iron_ore")
	state.piles.append(GameState.Pile.new(far, iron, 32))
	state.piles.append(GameState.Pile.new(near, iron, 3))
	add_lift()
	add_lift()
	Mars.run(sim, 1)
	# 32 → 2 за вычетом первого < 3.
	assert_array(state.units.map(func(u: GameState.Unit) -> Vector2i: return u.cell)).is_equal([far, near])
	assert_array(state.units.map(func(u: GameState.Unit) -> int: return u.trip.amount)).is_equal([30, 3])

	state.units.clear()
	state.piles.clear()
	state.piles.append(GameState.Pile.new(far, iron, 3))
	state.piles.append(GameState.Pile.new(near, iron, 3))
	add_lift()
	Mars.run(sim, 1)
	assert_vector(state.units[0].cell).override_failure_message("поровну — ближняя").is_equal(near)
