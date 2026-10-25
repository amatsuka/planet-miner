# Порт AvatarInMineTests (Unity).
extends GdUnitTestSuite

const Block := DepthLevelDef.Block
const TOP := 20 # ряд шахты, с которого кладётся карта комнаты; выше — пусто

var state: GameState
var avatar: AvatarInMine


# Комната в пустой шахте L1: '#' порода, 'o' глыба, 'i' железо, 'A' — аватар стоит на полу клетки
# вплотную к её правому краю.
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
				state.avatar.pos = Vector2(x + 1 - planet.avatar.size.x, y + 1 - planet.avatar.size.y)
	avatar = AvatarInMine.new(state, planet)


func block(x: int, y: int) -> int:
	return state.mine[state.cell(x, y)]


# Курсор держат на смещении offset от центра аватара.
func hold(offset: Vector2) -> void:
	avatar.tick(AvatarIntent.new(true, state.avatar.pos + Mars.planet.avatar.size / 2 + offset))


# Клавиши держат направлением dir (y вниз) seconds секунд или пока не done.
func keys(dir: Vector2, seconds: float, done := func() -> bool: return false) -> void:
	var i := 0
	while i < roundi(seconds * Simulation.RATE) and not done.call():
		avatar.tick(AvatarIntent.new(true, Vector2.ZERO, dir.normalized()))
		i += 1


func test_drill_breaks_l1_block_in_gdd_time(block_: String, seconds: float, test_parameters := [
		["#", 0.5], ["o", 1.0], ["i", 1.25], # GDD §9: L1, Бур I
	]) -> void:
	room(["A" + block_, "##"])
	var ticks := 0
	while block(1, TOP) != Block.EMPTY and ticks < 200:
		hold(Vector2(10, 0))
		ticks += 1
	assert_float(ticks * Simulation.STEP).is_equal_approx(seconds, Simulation.STEP)


func test_walks_at_speed_and_pushes_off_floor_to_height() -> void: # GDD §8: 5 м/с, толчок 2.2 м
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
	assert_float(floor_ - top).override_failure_message("высота толчка").is_equal_approx(2.2, 0.01)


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
	keys(Vector2.RIGHT, 2, func() -> bool: return block(2, TOP) == Block.EMPTY)

	assert_int(block(2, TOP)).is_equal(Block.EMPTY)
	assert_array(state.avatar.backpack).is_equal([28, 2, 0, 0, 0, 0, 0])
	assert_int(state.piles.size()).is_equal(1)
	var p := state.piles[0]
	assert_array([p.cell, p.resource, p.amount]).override_failure_message("остаток упал в яму под блоком и лежит") \
		.is_equal([Vector2i(2, TOP + 1), 1, 1])

	state.avatar.backpack[0] = 0
	state.avatar.pos = Vector2(2.1, TOP + 2 - 0.9) # в яме
	avatar.tick(AvatarIntent.new())
	assert_array(state.avatar.backpack).override_failure_message("подобрал касанием").is_equal([0, 3, 0, 0, 0, 0, 0])
	assert_array(state.piles).is_empty()


func test_crawls_up_wall_along_ceiling_and_pushes_off_down() -> void: # GDD §8: стены и потолок — 3 м/с
	room(["#######", "#.....#", "#.....#", "#.....#", "#.....#", "#.....#", "#A....#", "#######"])
	var a := state.avatar
	a.pos.x = 1 # вплотную к левой стене
	var y := a.pos.y
	keys(Vector2.UP, 1)
	assert_float(y - a.pos.y).override_failure_message("по стене вверх за секунду").is_equal_approx(3.0, 0.01)
	keys(Vector2.UP, 1, func() -> bool: return a.pos.y <= TOP + 1 + 1e-3)
	assert_float(a.pos.y).override_failure_message("дополз до потолка").is_equal_approx(TOP + 1, 1e-3)

	keys(Vector2.RIGHT, 1)
	assert_vector(a.pos).override_failure_message("по потолку вправо за секунду, не падает") \
		.is_equal_approx(Vector2(4, TOP + 1), Vector2.ONE * 0.01)
	assert_vector(Vector2(a.face)).is_equal(Vector2(0, 1))

	keys(Vector2.DOWN, 2, func() -> bool: return a.stuck and a.face == AvatarInMine.FLOOR)
	assert_float(a.pos.y + 0.9).override_failure_message("толчок от потолка — вниз, прилип к полу").is_equal_approx(TOP + 7, 1e-3)


func test_turns_outer_corners_like_spider_and_does_not_fall_off_edge() -> void: # решение 25.10.2026
	room(["......", "...A..", "..###.", "..###.", "......", "......"])
	var a := state.avatar
	keys(Vector2.RIGHT, 2)
	assert_vector(Vector2(a.face)).override_failure_message("за углом — на правой грани уступа").is_equal(Vector2(1, 0))
	assert_float(a.pos.x).override_failure_message("вплотную к грани").is_equal_approx(5, 1e-3)
	var pos := a.pos
	assert_float(pos.y).override_failure_message("сполз до нижней кромки и стоит").is_between(TOP + 3.8, TOP + 3.94)

	keys(Vector2.RIGHT, 1)
	assert_vector(a.pos).override_failure_message("ввод прочь от новой грани — стоит у кромки").is_equal(pos)
	avatar.tick(AvatarIntent.new())
	assert_vector(a.pos).override_failure_message("без ввода висит, не падает").is_equal(pos)


func test_drill_takes_level_below_shaft_only_when_hard_enough(drill_2: bool, drilled: bool, test_parameters := [
		[false, false], [true, true], # GDD §9: Лифт 1 + Бур II → L2
	]) -> void:
	room(["", "", "", "", "", "", "", "", "", "A", "#"]) # пол — ряд 30, первый ряд L2 под дном ствола
	state.researched[Mars.tech("drill_2")] = drill_2
	for i in Simulation.RATE:
		hold(Vector2(0, 10))
	assert_bool(block(0, 30) == Block.EMPTY).is_equal(drilled)
