# Порт MineAssemblerTests (Unity).
extends GdUnitTestSuite

const Block := DepthLevelDef.Block


func test_same_seed_gives_same_mine() -> void:
	assert_array(MineAssembler.assemble(Mars.planet, 7)).is_equal(MineAssembler.assemble(Mars.planet, 7))
	assert_array(MineAssembler.assemble(Mars.planet, 7)).is_not_equal(MineAssembler.assemble(Mars.planet, 8))


func test_ores_take_exact_share_of_rock(seed_: int, test_parameters := [[1], [7], [42], [1000]]) -> void:
	var mine := MineAssembler.assemble(Mars.planet, seed_)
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


func test_pit_under_mouth_and_rock_lock_on_top_row_of_l2(seed_: int, test_parameters := [[1], [7], [42]]) -> void: # GDD §9
	var mine := MineAssembler.assemble(Mars.planet, seed_)
	assert_int(mine.size()).is_equal(32 * 60) # L1 и L2
	for y in 2:
		for x in [15, 16]:
			assert_int(mine[x + y * 32]).override_failure_message("приямок 2×2, (%d, %d)" % [x, y]).is_equal(Block.EMPTY)
	for x in 32:
		assert_int(mine[x + 30 * 32]).override_failure_message("замок L2 сплошной, x %d" % x).is_not_equal(Block.EMPTY)
