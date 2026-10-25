# Порт GameStateTests (Unity).
extends GdUnitTestSuite

const Block := DepthLevelDef.Block

var mars: PlanetDef = load("res://defs/mars.tres")


func test_new_game_takes_block_hp_start_and_pit_from_defs() -> void:
	var state := Mars.game()

	assert_int(state.height).override_failure_message("L1 и L2 по 30 м").is_equal(60)
	var hp := [ # GDD §9: по блокам, L1 и L2
		{Block.EMPTY: 0, Block.ROCK: 20, Block.BOULDER: 40, Block.IRON: 50},
		{Block.EMPTY: 0, Block.ROCK: 50, Block.BOULDER: 60, Block.IRON: 70, Block.COPPER: 80},
	]
	for y in 60:
		for x in 32:
			var block := state.mine[state.cell(x, y)]
			assert_int(state.hp[state.cell(x, y)]).override_failure_message("%d в %d, %d" % [block, x, y]) \
				.is_equal(hp[0 if y < 30 else 1].get(block, -1))

	assert_array(state.storage).is_equal([150, 90, 0, 0, 0, 0, 0]) # Кам, Fe, Cu, Ti, Кр, Ст, Кб — GDD §3

	for y in mars.pit_depth: # приямок под устьем
		for x in range(mars.mouth_left, mars.mouth_left + mars.mouth_width):
			assert_int(state.mine[state.cell(x, y)]).override_failure_message("приямок, %d, %d" % [x, y]).is_equal(Block.EMPTY)
	assert_vector(state.avatar.pos).override_failure_message("на базе у устья").is_equal(Vector2(mars.mouth.x, mars.mouth.z))


func test_new_game_builds_start_set_only() -> void: # GDD §5: ЦК 1, Склад 1, Ветряк 1, Турель 1
	var state := Mars.game()
	var built := []
	for i in mars.plots.size():
		if state.plots[i] > 0:
			built.append(mars.plots[i].building.id)
	built.sort()
	assert_array(built).is_equal(["command_center", "gun_turret", "storage", "wind_turbine"])
	assert_array(state.plots.filter(func(l: int) -> bool: return l > 0)).is_equal([1, 1, 1, 1])


func test_places_open_with_command_center(cc: int, winds: int, turrets: int, test_parameters := [
		[1, 2, 2], # GDD §5: места ветряков 1, 1, 2, 3, турелей 1, 1, 2, 2, 3, 3
		[2, 3, 4],
		[3, 4, 6],
	]) -> void:
	var open := {}
	for p in mars.plots:
		if p.unlock <= cc:
			open[p.building.id] = open.get(p.building.id, 0) + 1
	assert_int(open.wind_turbine).is_equal(winds)
	assert_int(open.gun_turret).is_equal(turrets)
	for id in ["command_center", "storage", "smelter", "lab", "drone_hub"]:
		assert_int(open[id]).override_failure_message(id).is_equal(1)
