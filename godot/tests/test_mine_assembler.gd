# Порт MineAssemblerTests (Unity).
extends GdUnitTestSuite

const Block := DepthLevelDef.Block


func test_same_seed_gives_same_mine() -> void:
	assert_array(MineAssembler.assemble(Mars.planet, 7, 30)).is_equal(MineAssembler.assemble(Mars.planet, 7, 30))
	assert_array(MineAssembler.assemble(Mars.planet, 7, 30)).is_not_equal(MineAssembler.assemble(Mars.planet, 8, 30))


func test_ores_take_exact_share_of_rock(seed_: int, test_parameters := [[1], [7], [42], [1000]]) -> void:
	var mine := MineAssembler.assemble(Mars.planet, seed_, 30)
	# GDD §9: доли — от породы уровня, с точностью до округления в блок.
	_assert_shares(mine, 0, {Block.BOULDER: 0.15, Block.IRON: 0.10}) # L1
	_assert_shares(mine, 30, {Block.BOULDER: 0.10, Block.IRON: 0.06, Block.COPPER: 0.10}) # L2


func _assert_shares(mine: Array[int], top: int, ores: Dictionary) -> void:
	var count := {}
	var solid := 0
	for y in range(top, top + 30):
		for x in 32:
			var b := mine[x + y * 32]
			if b != Block.EMPTY:
				solid += 1
			count[b] = count.get(b, 0) + 1
	for block in ores:
		assert_float(float(count.get(block, 0)) / solid).override_failure_message("%d с ряда %d" % [block, top]) \
			.is_equal_approx(ores[block], 0.5 / solid)


func test_shaft_reaches_lift_depth_with_openings_at_stations() -> void:
	var mine := MineAssembler.assemble(Mars.planet, 7, 20) # станции 0, 10, 20 м
	assert_int(mine.size()).is_equal(32 * 60) # L1 и L2
	var at := func(x: int, y: int) -> int: return mine[x + y * 32]

	var below_shaft := false
	for y in 30:
		if y >= 20:
			below_shaft = below_shaft or at.call(15, y) != Block.EMPTY or at.call(16, y) != Block.EMPTY
			continue
		assert_int(at.call(15, y)).override_failure_message("ствол, x 15, y %d" % y).is_equal(Block.EMPTY)
		assert_int(at.call(16, y)).override_failure_message("ствол, x 16, y %d" % y).is_equal(Block.EMPTY)
		var opening := y == 9 or y == 19 # ряд над полом станции 10 и 20 м
		assert_bool(at.call(14, y) == Block.EMPTY).override_failure_message("левая стенка, y %d" % y).is_equal(opening)
		assert_bool(at.call(17, y) == Block.EMPTY).override_failure_message("правая стенка, y %d" % y).is_equal(opening)
	assert_bool(below_shaft).override_failure_message("ствол прорыт ниже глубины лифта").is_true()
