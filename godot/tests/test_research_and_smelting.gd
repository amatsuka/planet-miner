# Порт ResearchAndSmeltingTests (Unity), дефы технологий, рецептов, плавильни и лаборатории;
# правила исследований и плавки — с GameState (G2, шаг 3).
extends GdUnitTestSuite

const Branch := TechDef.Branch

var mars: PlanetDef = load("res://defs/mars.tres")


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
			["jetpack", Branch.LOGISTICS, 2, {"steel": 12, "cable": 10}, 50.0, []],
			["fast_lift", Branch.LOGISTICS, 2, {"steel": 12, "cable": 12, "titanium": 5}, 50.0, []],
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
