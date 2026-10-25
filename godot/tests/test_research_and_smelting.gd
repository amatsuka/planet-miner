# Порт ResearchAndSmeltingTests (Unity): дефы технологий, рецептов, плавильни и лаборатории, правила
# исследований и плавки, глубина бура, ствол и метрики.
extends GdUnitTestSuite

const Block := DepthLevelDef.Block
const Branch := TechDef.Branch
const Refusal := Research.Refusal

var mars: PlanetDef = load("res://defs/mars.tres")
var state: GameState
var sim: Simulation


func before_test() -> void:
	state = Mars.game()
	sim = Simulation.new(state, mars)


# База с избытком энергии: все места ветряков — ур. 3, K = 1.
func powered() -> void:
	for i in mars.plots.size():
		if mars.plots[i].building.id == "wind_turbine":
			state.plots[i] = 3
	assert_float(Power.of(state, mars).other_k).is_equal(1.0)


func tech(id: String) -> TechDef:
	return mars.techs.filter(func(t: TechDef) -> bool: return t.id == id)[0]


static func costs(cost: Dictionary) -> Dictionary:
	var named := {}
	for r: ResourceDef in cost:
		named[r.id] = cost[r]
	return named


# GDD §12: ветка, тир, стоимость, время при ×1, требование внутри ветки.
func test_tech_matches_gdd(id: String, branch: int, tier: int, cost: Dictionary, time: float, requires: Array,
		test_parameters := [
			["drill_2", Branch.MINING, 1, {"stone": 12, "iron_ore": 18}, 30.0, []],
			["miner_drone", Branch.MINING, 1, {"stone": 12, "iron_ore": 12}, 25.0, []],
			["drill_3", Branch.MINING, 2, {"steel": 15, "cable": 10, "titanium": 10}, 60.0, ["drill_2"]],
			["drilling_rig", Branch.MINING, 2, {"steel": 12, "cable": 10}, 50.0, ["miner_drone"]],
			["resonant_drill", Branch.MINING, 3, {"steel": 18, "cable": 12, "crystal": 4}, 90.0, ["drill_3"]],
			["seismic_scanner", Branch.MINING, 3, {"steel": 15, "cable": 12, "crystal": 3}, 80.0, []],
			["suit", Branch.COMBAT, 1, {"stone": 12, "iron_ore": 15}, 25.0, []],
			["combat_drone", Branch.COMBAT, 1, {"stone": 12, "iron_ore": 15}, 25.0, []],
			["pulse_blaster", Branch.COMBAT, 2, {"steel": 12, "cable": 8, "titanium": 6}, 50.0, []],
			["rocket_turret", Branch.COMBAT, 2, {"steel": 15, "cable": 10, "titanium": 6}, 60.0, []],
			["plasma_cutter", Branch.COMBAT, 3, {"steel": 18, "cable": 12, "titanium": 8, "crystal": 4}, 90.0, ["pulse_blaster"]],
			["base_shield", Branch.COMBAT, 3, {"steel": 20, "cable": 15, "crystal": 5}, 90.0, []],
			["backpack", Branch.LOGISTICS, 1, {"stone": 15, "iron_ore": 12}, 25.0, []],
			["aerodynamics", Branch.LOGISTICS, 1, {"stone": 15, "iron_ore": 12}, 25.0, []],
			["double_hook", Branch.LOGISTICS, 2, {"steel": 12, "cable": 10}, 50.0, []],
			["winch", Branch.LOGISTICS, 2, {"steel": 12, "cable": 12, "titanium": 5}, 50.0, []],
			["cargo_module", Branch.LOGISTICS, 3, {"steel": 15, "cable": 12, "titanium": 6, "crystal": 3}, 80.0, []],
			["smelting_automation", Branch.LOGISTICS, 3, {"steel": 18, "cable": 12, "titanium": 10, "crystal": 3}, 80.0, []],
		]) -> void:
	var t := tech(id)
	assert_int(t.branch).is_equal(branch)
	assert_int(t.tier).is_equal(tier)
	assert_dict(costs(t.cost)).is_equal(cost)
	assert_float(t.time).is_equal(time)
	assert_array(t.requires.map(func(r: TechDef) -> String: return r.id)).is_equal(requires)


func test_tree_is_three_branches_by_three_tiers_of_two() -> void: # GDD §12: 18 узлов
	assert_int(mars.techs.size()).is_equal(18)
	var cells := {}
	for t in mars.techs:
		cells[[t.branch, t.tier]] = cells.get([t.branch, t.tier], 0) + 1
	assert_array(cells.values()).is_equal([2, 2, 2, 2, 2, 2, 2, 2, 2])
	assert_int(mars.tech_gate).is_equal(2)


# Стат после технологии: сумма add, потом произведение mul — по модификаторам одной технологии.
func modified(tech_id: String, stat: String, value: float) -> float:
	var mods := tech(tech_id).modifiers.filter(func(m: Modifier) -> bool: return m.stat == stat)
	for m: Modifier in mods:
		if m.op == Modifier.Op.ADD:
			value += m.value
	for m: Modifier in mods:
		if m.op == Modifier.Op.MUL:
			value *= m.value
	return value


func test_t1_effects_match_gdd() -> void:
	var avatar := mars.avatar
	var wind: BuildingDef = mars.plot_of("wind_turbine").building

	# GDD §8: Бур I 40 DPS тв. 1 → Бур II 80 DPS тв. 2; рюкзак 30 → 45; 100 HP, 0% → 130 HP, 10%.
	assert_float(avatar.drill_damage * avatar.drill_rate).is_equal(40.0)
	assert_float(avatar.drill_damage * modified("drill_2", "avatar.drill_rate", avatar.drill_rate)).is_equal(80.0)
	assert_float(modified("drill_2", "avatar.drill_hardness", avatar.drill_hardness)).is_equal(2.0)
	assert_float(modified("backpack", "avatar.backpack", avatar.backpack)).is_equal(45.0)
	assert_float(modified("suit", "avatar.hp", avatar.hp)).is_equal(130.0)
	assert_float(modified("suit", "avatar.armor", avatar.armor)).is_equal_approx(0.1, 1e-6)
	# GDD §4: «Аэродинамика» +25% ветряков — 3 ветряка ур. 2 и ЦК 2 дают 51 ⚡.
	assert_float(10 + 3 * modified("aerodynamics", "wind_turbine.power", wind.levels[1].power)).is_equal_approx(51.25, 1e-4)
	# Дроны открываются самим фактом изучения (их стадия — M5).
	assert_array(tech("combat_drone").modifiers).is_empty()
	assert_array(tech("miner_drone").modifiers).is_empty()


func test_every_modifier_hits_existing_stat() -> void:
	var ids := mars.buildings.map(func(b: BuildingDef) -> String: return b.id)
	for t in mars.techs:
		for m in t.modifiers:
			var parts := m.stat.split(".")
			assert_int(parts.size()).override_failure_message(m.stat).is_equal(2)
			if parts[0] == "avatar":
				assert_bool(parts[1] in mars.avatar).override_failure_message(m.stat).is_true()
			elif parts[1] != "power":
				var b: BuildingDef = mars.buildings[ids.find(parts[0])]
				assert_bool(b.stats.has(parts[1]) or b.levels[0].effects.has(parts[1])).override_failure_message(m.stat).is_true()
			else:
				assert_bool(parts[0] in ids).override_failure_message(m.stat).is_true()


func test_recipes_and_smelter_lab_levels_match_gdd() -> void:
	# GDD §3: 2 Fe → 1 Ст за 3 с, 2 Cu → 1 Кб за 4 с.
	assert_array(mars.recipes.map(func(r: Recipe) -> Array: return [r.input.id, r.input_amount, r.output.id, r.output_amount, r.time])) \
		.is_equal([["iron_ore", 2, "steel", 1, 3.0], ["copper_ore", 2, "cable", 1, 4.0]])

	# GDD §5: плавильня 1 / 2 / 2 линии × 1 / 1 / 1.5; буферы линии 20 / 10 (GDD §3).
	var levels := func(b: BuildingDef, stat: String) -> Array: return [1, 2, 3].map(func(l: int) -> float: return b.stat(stat, l))
	var smelter: BuildingDef = mars.smelter.building
	assert_array(levels.call(smelter, "lines")).is_equal([1.0, 2.0, 2.0])
	assert_array(levels.call(smelter, "speed")).is_equal([1.0, 1.0, 1.5])
	assert_float(smelter.stat("input_buffer", 1)).is_equal(20.0)
	assert_float(smelter.stat("output_buffer", 1)).is_equal(10.0)

	# GDD §5: лаборатория — T1 / T2 / T3, скорость × 1 / 1.5 / 2.
	var lab: BuildingDef = mars.lab.building
	assert_array(levels.call(lab, "tier")).is_equal([1.0, 2.0, 3.0])
	assert_array(levels.call(lab, "speed")).is_equal([1.0, 1.5, 2.0])


func test_new_game_has_idle_lines_and_no_research() -> void:
	assert_array([state.research, state.research_done]).is_equal([-1, 0.0])
	assert_int(state.researched.size()).is_equal(mars.techs.size())
	assert_bool(state.researched.has(true)).is_false()

	assert_int(state.lines.size()).is_equal(2) # верхний уровень плавильни — 2 линии
	assert_array(state.lines.map(func(l: GameState.Line) -> int: return l.recipe)).is_equal([0, 1]) # сталь, кабель
	assert_bool(state.lines.all(func(l: GameState.Line) -> bool: return l.input == 0 and l.output == 0 and l.progress == 0)).is_true()
	assert_int(state.level(mars, mars.smelter)).override_failure_message("плавильни на старте нет").is_equal(0)


func test_line_smelts_recipe_and_stops_when_output_full() -> void: # GDD §3: 2 Fe → 1 Ст за 3 с, выход 10
	powered()
	state.plots[Mars.plot("smelter")] = 1
	state.lines[0].input = 20
	state.lines[0].output = 8
	state.lines[1].input = 20

	Mars.run(sim, 4)
	assert_array([state.lines[0].input, state.lines[0].output]).is_equal([18, 9])
	Mars.run(sim, 3)
	assert_array([state.lines[0].input, state.lines[0].output]).is_equal([16, 10])
	Mars.run(sim, 30)
	assert_array([state.lines[0].input, state.lines[0].output]).override_failure_message("выход полон — линия стоит").is_equal([16, 10])
	assert_array([state.lines[1].input, state.lines[1].output]).override_failure_message("у плавильни 1 одна линия").is_equal([20, 0])


func test_smelting_and_research_slow_down_with_deficit() -> void: # GDD §4: × K остальных
	Mars.first_level_base(state)
	state.lines[0].input = 20
	state.research = Mars.tech("drill_2")

	Mars.run(sim, 1)
	assert_float(state.lines[0].progress).is_equal_approx(0.95, 0.001)
	assert_float(state.research_done).is_equal_approx(0.95, 0.001)


func test_avatar_feeds_smelter_and_takes_product() -> void: # GDD §3
	powered()
	var smelter := Mars.plot("smelter")
	var fe := Mars.resource("iron_ore")
	var cu := Mars.resource("copper_ore")
	state.plots[smelter] = 1
	state.lines[0].input = 5
	state.lines[0].output = 3
	state.avatar.backpack[fe] = 25
	state.avatar.backpack[cu] = 5
	Mars.stand_at(state, smelter)

	Mars.run(sim, Simulation.STEP)
	assert_array([state.lines[0].input, state.lines[0].output]).is_equal([20, 0])
	var backpack := state.avatar.backpack
	assert_array([backpack[fe], backpack[cu], backpack[Mars.resource("steel")]]) \
		.override_failure_message("медь — для второй линии, она с плавильни 2").is_equal([10, 5, 3])


func test_storage_button_takes_ore_for_lines_and_holds_it_until_avatar_leaves() -> void: # GDD §3
	powered()
	var storage := Mars.plot("storage")
	var fe := Mars.resource("iron_ore")
	var cu := Mars.resource("copper_ore")
	var backpack := state.avatar.backpack
	state.plots[Mars.plot("smelter")] = 2 # линии: сталь и кабель
	state.lines[1].input = 15
	state.storage[cu] = 10
	assert_bool(sim.smelting.fetch()).override_failure_message("не у склада").is_false()
	assert_int(sim.smelting.fetchable).is_equal(0)

	Mars.stand_at(state, storage)
	assert_int(sim.smelting.fetchable).override_failure_message("меню видит, сколько возьмёт кнопка").is_equal(25)
	assert_array([backpack[fe], state.storage[fe]]).override_failure_message("подсчёт ничего не берёт").is_equal([0, 90])
	assert_bool(sim.smelting.fetch()).is_true()
	assert_array([backpack[fe], backpack[cu]]).override_failure_message("сколько примут входы").is_equal([20, 5])
	assert_array([state.storage[fe], state.storage[cu]]).is_equal([70, 5])
	Mars.run(sim, 1)
	assert_int(backpack[fe]).override_failure_message("взятое не сдаётся, пока аватар у склада").is_equal(20)
	assert_bool(sim.smelting.fetch()).override_failure_message("входы уже покрыты").is_false()
	assert_int(sim.smelting.fetchable).is_equal(0)

	state.avatar.pos -= Vector2(1, 0)
	Mars.run(sim, Simulation.STEP)
	Mars.stand_at(state, storage)
	Mars.run(sim, Simulation.STEP)
	assert_array([backpack[fe], backpack[cu]]).override_failure_message("отошёл и вернулся — сдал").is_equal([0, 0])


func test_switching_recipe_burns_line_contents() -> void: # решение 10.10.2026
	powered()
	var smelter := Mars.plot("smelter")
	state.plots[smelter] = 1
	var line := state.lines[0]
	line.recipe = 0
	line.input = 7
	line.output = 3
	line.progress = 1
	assert_bool(sim.smelting.assign(0, 1)).override_failure_message("не у плавильни").is_false()

	Mars.stand_at(state, smelter)
	assert_bool(sim.smelting.assign(1, 0)).override_failure_message("вторая линия — с плавильни 2").is_false()
	assert_bool(sim.smelting.assign(0, 1)).is_true()
	line = state.lines[0]
	assert_array([line.recipe, line.input, line.output, line.progress]).is_equal([1, 0, 0, 0.0])


func test_tier_needs_lab_level_and_two_of_previous_tier() -> void: # GDD §12
	powered()
	var research := sim.research
	var lab := Mars.plot("lab")
	var double_hook := Mars.tech("double_hook")
	assert_int(research.check(Mars.tech("drill_2"))).override_failure_message("нет лаборатории").is_equal(Refusal.LAB)
	assert_array([research.lab_for(1), research.lab_for(2), research.lab_for(3)]).override_failure_message("причина — уровень") \
		.is_equal([1, 2, 3])
	assert_float(research.seconds(Mars.tech("drill_2"))).override_failure_message("без лаборатории — время ур. 1").is_equal(30.0)
	state.plots[lab] = 1
	assert_int(research.check(Mars.tech("drill_2"))).is_equal(Refusal.NONE)
	assert_int(research.check(double_hook)).override_failure_message("T2 — с лаборатории 2").is_equal(Refusal.LAB)

	state.plots[lab] = 2
	assert_float(research.seconds(double_hook)).override_failure_message("время — на скорости лаборатории").is_equal_approx(50 / 1.5, 1e-4)
	state.researched[Mars.tech("backpack")] = true
	assert_int(research.check(double_hook)).override_failure_message("одной T1 мало").is_equal(Refusal.TIER)
	state.researched[Mars.tech("suit")] = true # две из разных веток
	assert_int(research.check(double_hook)).is_equal(Refusal.COST)
	assert_int(research.check(Mars.tech("drill_3"))).override_failure_message("Бур III — после Бура II").is_equal(Refusal.REQUIRES)
	assert_int(research.check(Mars.tech("suit"))).is_equal(Refusal.DONE)


func test_research_charges_on_start_runs_one_at_a_time_and_applies_modifiers() -> void: # GDD §12: Бур II — 12 Кам, 18 Fe, 30 с
	powered()
	var lab := Mars.plot("lab")
	var drill := Mars.tech("drill_2")
	var stone := Mars.resource("stone")
	var fe := Mars.resource("iron_ore")
	state.plots[lab] = 1
	var before := [state.storage[stone], state.storage[fe]]
	assert_bool(sim.research.start(drill)).override_failure_message("не у лаборатории").is_false()

	Mars.stand_at(state, lab)
	assert_bool(sim.research.start(drill)).is_true()
	assert_array([state.storage[stone], state.storage[fe]]).is_equal([before[0] - 12, before[1] - 18])
	assert_int(sim.research.check(Mars.tech("backpack"))).is_equal(Refusal.BUSY)
	Mars.run(sim, 29.9)
	assert_bool(state.researched[drill]).is_false()
	Mars.run(sim, 0.2)
	assert_bool(state.researched[drill]).is_true()
	assert_int(state.research).is_equal(-1)
	assert_float(state.modified(mars, "avatar", "drill_rate", mars.avatar.drill_rate)).is_equal(8.0)
	assert_float(state.drill_hardness(mars)).is_equal(2.0)


func test_modifiers_hit_avatar_and_building_power() -> void: # GDD §8: рюкзак 45; GDD §4: ветряки +25%
	var generation := Power.of(state, mars).generation
	state.researched[Mars.tech("backpack")] = true
	state.researched[Mars.tech("aerodynamics")] = true
	assert_int(state.backpack(mars)).is_equal(45)
	assert_float(Power.of(state, mars).generation).is_equal_approx(generation + 7 * 0.25, 1e-4)


func test_drill_reaches_one_level_below_shaft(lift: int, drill_2: bool, depth: int, test_parameters := [
		[1, false, 30], [1, true, 60], [2, true, 60], # L3 в данных — с M8
	]) -> void: # GDD §9: Лифт 1 + Бур II → L2
	state.plots[Mars.plot("lift")] = lift
	state.researched[Mars.tech("drill_2")] = drill_2
	assert_int(state.drill_depth(mars)).is_equal(depth)


func test_lift_upgrade_digs_shaft_deeper() -> void: # GDD §5, §9: Лифт 2 — 60 м, станции каждые 10 м
	var left := mars.shaft_left
	var right := left + mars.shaft_width
	state.mine[state.cell(left - 1, 35)] = Block.EMPTY # пробитая стенка
	state.piles.append(GameState.Pile.new(Vector2i(left, 45), 0, 3))
	state.build[Mars.plot("lift")] = 1

	Mars.run(sim, Simulation.STEP)
	assert_int(state.shaft_depth(mars)).is_equal(60)
	for y in range(30, 60):
		for x in range(left, right):
			assert_array([state.mine[state.cell(x, y)], state.hp[state.cell(x, y)]]) \
				.override_failure_message("ствол (%d, %d)" % [x, y]).is_equal([Block.EMPTY, 0])
	for y in [39, 49, 59]:
		assert_array([state.mine[state.cell(left - 1, y)], state.mine[state.cell(right, y)]]) \
			.override_failure_message("проём станции %d м" % (y + 1)).is_equal([Block.EMPTY, Block.EMPTY])
	assert_int(state.mine[state.cell(left - 1, 35)]).override_failure_message("стенку не заливает").is_equal(Block.EMPTY)
	assert_array(state.piles).override_failure_message("руда из ствола пропала").is_empty()


func test_metrics_log_sortie_and_command_center_level() -> void: # GDD §15
	var lines: Array[String] = []
	sim.metrics.logged.connect(func(line: String) -> void: lines.append(line))
	AvatarInMine.enter(state, mars)
	Mars.run(sim, 2)
	state.avatar.pos.y = -0.5 # вылетел из устья — на базу
	Mars.run(sim, Simulation.STEP)
	assert_int(state.avatar.place).is_equal(GameState.Place.SURFACE)
	state.build[Mars.plot("command_center")] = 1
	Mars.run(sim, Simulation.STEP)

	assert_int(lines.size()).override_failure_message("\n".join(lines)).is_equal(2)
	assert_str(lines[0]).starts_with("[metrics] sortie 0:02")
	assert_str(lines[0]).contains("mine 99%")
	assert_str(lines[1]).starts_with("[metrics] cc2")
