# Порт UnitsTests (Unity): дефы юнитов и новая партия.
extends GdUnitTestSuite

var mars: PlanetDef = load("res://defs/mars.tres")


func unit(id: String) -> UnitDef:
	return mars.units.filter(func(u: UnitDef) -> bool: return u.id == id)[0]


static func costs(cost: Dictionary) -> Dictionary:
	var named := {}
	for r: ResourceDef in cost:
		named[r.id] = cost[r]
	return named


# GDD §6: стоимость, сборка, HP, производительность.
func test_unit_mk_matches_gdd(id: String, mk: int, cost: Dictionary, build_time: float, hp: int, stats: Dictionary,
		test_parameters := [
			["cargo_drone", 1, {"stone": 6, "iron_ore": 6}, 8.0, 40, {"capacity": 10.0, "speed": 4.0}],
			["cargo_drone", 2, {"steel": 4, "cable": 2}, 10.0, 60, {"capacity": 15.0, "speed": 5.0}],
			["cargo_drone", 3, {"steel": 6, "cable": 4, "titanium": 2}, 12.0, 90, {"capacity": 20.0, "speed": 6.0}],
			["miner_drone", 1, {"stone": 6, "iron_ore": 10}, 10.0, 40, {"rate": 6.0, "hardness": 1.0}],
			["miner_drone", 2, {"steel": 6, "cable": 3}, 12.0, 70, {"rate": 10.0, "hardness": 2.0}],
			["miner_drone", 3, {"steel": 10, "cable": 5, "titanium": 4}, 15.0, 110, {"rate": 15.0, "hardness": 3.0}],
			["lift_drone", 1, {"stone": 6, "iron_ore": 8}, 8.0, 40, {"capacity": 30.0, "speed": 5.0}],
			["lift_drone", 2, {"steel": 5, "cable": 2}, 10.0, 60, {"capacity": 45.0, "speed": 6.0}],
			["lift_drone", 3, {"steel": 7, "cable": 4, "titanium": 2}, 12.0, 90, {"capacity": 60.0, "speed": 7.0}],
		]) -> void:
	var m := unit(id).mk[mk - 1]
	assert_dict(costs(m.cost)).is_equal(cost)
	assert_float(m.build_time).is_equal(build_time)
	assert_int(m.hp).is_equal(hp)
	assert_dict(m.stats).is_equal(stats)


func test_units_open_with_hub_or_tech() -> void: # GDD §4, §6
	assert_array(mars.units.map(func(u: UnitDef) -> String: return u.id)).is_equal(["cargo_drone", "miner_drone", "lift_drone"])
	var cargo := unit("cargo_drone")
	var miner := unit("miner_drone")
	var lift := unit("lift_drone")
	assert_array([cargo.type, cargo.tech, cargo.power, cargo.mk.size()]).is_equal([UnitDef.Type.CARGO, null, 0.0, 3])
	assert_array([miner.type, miner.tech.id, miner.power, miner.mk.size()]).is_equal([UnitDef.Type.MINER, "miner_drone", -1.0, 3])
	assert_array([lift.type, lift.tech.id, lift.power, lift.mk.size()]).override_failure_message("подъёмный — с «Дрон-шахтёром»") \
		.is_equal([UnitDef.Type.LIFT, "miner_drone", -3.0, 3]) # −3 ⚡ — замер M5.6, шаг 4
	assert_float(miner.stat("rate", 1)).is_equal(6.0) # Mk I: блок 3 ед. за 30 с
	assert_float(mars.mk_upgrade).override_failure_message("апгрейд — 60% цены новой модели").is_equal(0.6)


func test_hub_levels_match_gdd() -> void: # GDD §5
	var hub: BuildingDef = mars.drone_hub.building
	var levels := func(b: BuildingDef, stat: String) -> Array: return [1, 2, 3].map(func(l: int) -> float: return b.stat(stat, l))
	assert_array(levels.call(hub, "slots")).is_equal([3.0, 6.0, 10.0])
	assert_array(levels.call(hub, "cargo")).is_equal([3.0, 5.0, 8.0])
	assert_array(levels.call(hub, "mk")).is_equal([1.0, 2.0, 3.0])


func test_new_game_has_no_units_and_empty_crates() -> void: # GDD §5: помощников нет
	var state := GameState.new(mars, 1)
	assert_array(state.units).is_empty()
	assert_array([state.assembly, state.assembly_unit]).is_equal([-1, -1])
	var zeros := []
	zeros.resize(mars.resources.size())
	zeros.fill(0)
	assert_array(state.crates).is_equal(zeros)
