# Порт AvatarInMineTests (Unity).
extends GdUnitTestSuite

const Block := DepthLevelDef.Block
const TOP := 20 # ряд шахты, с которого кладётся карта комнаты; выше — пусто

var state: GameState
var avatar: AvatarInMine


# Комната в пустой шахте L1: '#' порода, 'o' глыба, 'i' железо, 'A' — аватар стоит на полу клетки.
func room(rows: Array) -> void:
	var planet := Mars.planet
	state = Mars.game()
	for y in state.height:
		for x in state.width:
			var c: String = rows[y - TOP][x] if y >= TOP and y - TOP < rows.size() and x < rows[y - TOP].length() else "."
			var i := state.cell(x, y)
			state.mine[i] = {"#": Block.ROCK, "o": Block.BOULDER, "i": Block.IRON}.get(c, Block.EMPTY)
			state.hp[i] = planet.level_at(y).hp(state.mine[i])
			if c == "A":
				state.avatar.pos = Vector2(x + (1 - planet.avatar.size.x) / 2, y + 1 - planet.avatar.size.y)
	avatar = AvatarInMine.new(state, planet)


func block(x: int, y: int) -> int:
	return state.mine[state.cell(x, y)]


# Курсор держат на смещении offset от центра аватара — как клавиатура.
func hold(offset: Vector2) -> void:
	avatar.tick(AvatarIntent.new(true, state.avatar.pos + Mars.planet.avatar.size / 2 + offset))


func test_drill_breaks_l1_block_in_gdd_time(block_: String, seconds: float, test_parameters := [
		["#", 0.5], ["o", 1.0], ["i", 1.25], # GDD §9: L1, Бур I
	]) -> void:
	room(["A" + block_, "##"])
	var ticks := 0
	while block(1, TOP) != Block.EMPTY and ticks < 200:
		hold(Vector2(10, 0))
		ticks += 1
	assert_float(ticks * Simulation.STEP).is_equal_approx(seconds, Simulation.STEP)


func test_walks_at_speed_and_jumps_to_height() -> void: # GDD §8: 5 м/с, прыжок 2.2 м
	room(["A..........", "###########"])
	var x := state.avatar.pos.x
	for i in Simulation.RATE:
		hold(Vector2(100, 0))
	assert_float(state.avatar.pos.x - x).override_failure_message("ход за секунду").is_equal_approx(5.0, 0.01)

	var floor_ := state.avatar.pos.y
	var top := floor_
	for i in Simulation.RATE:
		hold(Vector2(0, -100))
		top = minf(top, state.avatar.pos.y)
	assert_float(floor_ - top).override_failure_message("высота прыжка").is_equal_approx(2.2, 0.01)


func test_battery_drains_while_drilling_and_empty_stops_drill() -> void: # GDD §8: 1 ед./с
	room(["Ao", "##"])
	for i in Simulation.RATE - 1:
		hold(Vector2(10, 0))
	assert_int(block(1, TOP)).override_failure_message("глыба держит секунду").is_equal(Block.BOULDER)
	assert_float(state.avatar.battery).is_equal_approx(120 - 0.98, 0.001)

	state.avatar.battery = 0
	var hp := state.hp[state.cell(1, TOP)]
	for i in Simulation.RATE:
		hold(Vector2(10, 0))
	assert_int(state.hp[state.cell(1, TOP)]).override_failure_message("пустая батарея — бур выключен").is_equal(hp)
	assert_float(state.avatar.battery).is_equal(0.0)


func test_backpack_takes_ore_up_to_limit_rest_falls_to_floor_and_is_picked_up() -> void: # GDD §8: рюкзак 30
	room([".Ai...", "##.###", "######"])
	state.avatar.backpack[0] = 28 # Кам; железо — 3 ед. с блока (GDD §3)
	for i in 2 * Simulation.RATE:
		hold(Vector2(10, 0))

	assert_int(block(2, TOP)).is_equal(Block.EMPTY)
	assert_array(state.avatar.backpack).is_equal([28, 2, 0, 0, 0, 0, 0])
	assert_int(state.piles.size()).is_equal(1)
	var p := state.piles[0]
	assert_array([p.cell, p.resource, p.amount]).override_failure_message("остаток упал в яму под блоком и лежит") \
		.is_equal([Vector2i(2, TOP + 1), 1, 1])
	assert_float(state.avatar.pos.y).override_failure_message("аватар спрыгнул в яму к руде") \
		.is_equal_approx(TOP + 1 + 1 - 0.9, 0.001)

	state.avatar.backpack[0] = 0
	hold(Vector2(10, 0))
	assert_array(state.avatar.backpack).override_failure_message("подобрал касанием").is_equal([0, 3, 0, 0, 0, 0, 0])
	assert_array(state.piles).is_empty()


func test_wall_jumps_herringbone_out_of_well_but_not_up_one_wall() -> void:
	room(["...", "#.#", "#.#", "#.#", "#.#", "#A#", "###"])
	var i := 0
	while i < 3 * Simulation.RATE and state.avatar.pos.y + 0.9 > TOP + 1:
		hold(Vector2(0, -100))
		i += 1
	assert_float(state.avatar.pos.y + 0.9).override_failure_message("выбрался из колодца 5 м отскоками") \
		.is_less_equal(TOP + 1)

	room(["....#", "....#", "....#", "....#", "....#", "....#", "....#", "..A.#", "#####"])
	var floor_ := state.avatar.pos.y
	var top := floor_
	for j in 3 * Simulation.RATE:
		hold(Vector2(0.5, -100))
		top = minf(top, state.avatar.pos.y)
	assert_float(floor_ - top).override_failure_message("от одной стены — один отскок за прыжок").is_between(4.0, 4.45)


func test_drill_takes_level_below_shaft_only_when_hard_enough(drill_2: bool, drilled: bool, test_parameters := [
		[false, false], [true, true], # GDD §9: Лифт 1 + Бур II → L2
	]) -> void:
	room(["", "", "", "", "", "", "", "", "", "A", "#"]) # пол — ряд 30, первый ряд L2 под дном ствола
	state.researched[Mars.tech("drill_2")] = drill_2
	for i in Simulation.RATE:
		hold(Vector2(0, 10))
	assert_bool(block(0, 30) == Block.EMPTY).is_equal(drilled)
