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


func test_drop_puts_backpack_in_pile_on_floor_and_avatar_does_not_pick_it_up() -> void: # решение 25.10.2026, GDD §8
	room(["..A...", "......", "......", "######"]) # аватар в воздухе, пол — двумя рядами ниже
	state.avatar.backpack[0] = 5
	state.avatar.backpack[1] = 3
	avatar.drop()
	assert_array(state.avatar.backpack).override_failure_message("на базе не выбрасывается").is_equal([5, 3, 0, 0, 0, 0, 0])

	state.avatar.place = GameState.Place.MINE
	avatar.drop()
	assert_array(state.avatar.backpack).override_failure_message("весь рюкзак выброшен").is_equal([0, 0, 0, 0, 0, 0, 0])
	assert_array(state.piles.map(func(p: GameState.Pile) -> Array: return [p.cell, p.resource, p.amount, p.dropped])) \
		.override_failure_message("кучей под аватаром, упала до пола").contains_exactly_in_any_order(
			[[Vector2i(2, TOP + 2), 0, 5, true], [Vector2i(2, TOP + 2), 1, 3, true]])

	for i in Simulation.RATE: # падает на кучу и стоит на ней
		avatar.tick(AvatarIntent.new())
	assert_bool(state.avatar.stuck).is_true()
	assert_int(state.piles.size()).override_failure_message("свою кучу не подбирает").is_equal(2)

	state.piles.append(GameState.Pile.new(Vector2i(2, TOP + 2), 1, 2)) # руда шахтёра в той же клетке
	avatar.tick(AvatarIntent.new())
	assert_array(state.avatar.backpack).override_failure_message("чужую подбирает").is_equal([0, 2, 0, 0, 0, 0, 0])
	assert_int(state.piles.size()).is_equal(2)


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


func test_drill_takes_rock_lock_of_l2_only_when_hard_enough(drill_2: bool, drilled: bool, test_parameters := [
		[false, false], [true, true], # GDD §9: L2 тв. 2 — Бур II
	]) -> void:
	room(["", "", "", "", "", "", "", "", "", "A", "#"]) # пол — ряд 30, замок L2
	state.researched[Mars.tech("drill_2")] = drill_2
	for i in Simulation.RATE:
		hold(Vector2(0, 10))
	assert_bool(block(0, 30) == Block.EMPTY).is_equal(drilled)


# ---- Крюки (M5.5, шаг 2) ----

const Stage := GameState.Hook.Stage


func center() -> Vector2:
	return state.avatar.pos + Mars.planet.avatar.size / 2


func place(at: Vector2) -> void:
	state.avatar.pos = at - Mars.planet.avatar.size / 2


func hanging() -> bool:
	return state.avatar.hooks.any(func(h: GameState.Hook) -> bool: return h.stage == Stage.ON)


# Тик с зажатыми кнопками крюков: курсор в target, без него — в центре аватара (не раскачивает и не стреляет).
func hook_tick(target: Variant = null, second := false, reel := 0.0, dir := Vector2.ZERO) -> void:
	var intent := AvatarIntent.new(dir != Vector2.ZERO, center() if target == null else target, dir)
	intent.hook = true
	intent.second = second
	intent.reel = reel
	avatar.tick(intent)


# Левая кнопка держит крюк, уже зацепившийся в at за блок cell; аватар стоит центром в from.
func hooked(from: Vector2, at: Vector2, cell: Vector2i, rope: float) -> GameState.Hook:
	place(from)
	hook_tick() # кнопка зажата: следующий тик — не нажатие
	place(from)
	state.avatar.vel = Vector2.ZERO
	var h := GameState.Hook.new()
	h.stage = Stage.ON
	h.pos = at
	h.cell = cell
	h.rope = rope
	state.avatar.hooks.append(h)
	return h


func put(x: int, y: int, b := Block.ROCK) -> void:
	state.mine[state.cell(x, y)] = b
	state.hp[state.cell(x, y)] = Mars.planet.level_at(y).hp(b)


# Сверка с прототипом (`<script id="sim">`, node, числа 25.10.2026): где крюк зацепился или погас, выпущенный
# из (2.5, 30.5) под углом deg над горизонтом; wall — столбец породы x = 12. Эталон 100 Гц — тот же код прототипа
# с шагом 1/100, как подшаги крюка: порт построчный; 120 Гц — что пробовал человек: расходится до 0.11 м.
func test_hook_path_matches_prototype(wall: bool, deg: int, hit: bool, x120: float, y120: float, x100: float, y100: float,
		test_parameters := [
			[false, 0, false, 18.07, 43.108, 18.037, 43.011],
			[false, 30, false, 15.984, 35.322, 15.956, 35.242],
			[false, 60, false, 8.276, 22.683, 8.266, 22.703],
			[false, -30, false, 15.984, 50.893, 15.956, 50.78],
			[false, 90, false, 2.5, 21.414, 2.5, 21.402],
			[true, 0, true, 12.0, 31.701, 12.0, 31.709],
			[true, 20, true, 12.0, 28.479, 12.0, 28.489],
			[true, 45, false, 11.583, 24.657, 11.536, 24.66],
			[true, -20, true, 12.0, 35.394, 12.0, 35.404],
		]) -> void:
	room([])
	if wall:
		for y in state.height:
			put(12, y)
	place(Vector2(2.5, 30.5))
	var shot := avatar.predict(Vector2.from_angle(deg_to_rad(-deg)))
	var end := shot.path[shot.path.size() - 1]
	assert_bool(shot.hit).is_equal(hit)
	assert_vector(end).override_failure_message("100 Гц: %s" % end).is_equal_approx(Vector2(x100, y100), Vector2.ONE * 0.01)
	assert_vector(end).override_failure_message("120 Гц: %s" % end).is_equal_approx(Vector2(x120, y120), Vector2.ONE * 0.15)


func test_aim_assist_takes_nearest_angle_that_hooks_like_prototype() -> void: # решение 25.10.2026: ±10°
	room([])
	put(12, 29)
	place(Vector2(2.5, 30.5))
	var cursor := Vector2(12.5, 26.5) # дуга к курсору проходит над блоком
	assert_bool(avatar.predict((cursor - center()).normalized()).hit).override_failure_message("прямо — мимо").is_false()
	var shot := avatar.aim(cursor)
	assert_bool(shot.hit).is_true()
	assert_float(rad_to_deg(shot.dir.angle() - (cursor - center()).angle())).override_failure_message("на 4° ниже, как в прототипе") \
		.is_equal_approx(4, 0.01)
	assert_vector(shot.path[shot.path.size() - 1]).is_equal_approx(Vector2(12.928, 29), Vector2.ONE * 0.01)

	var far := Vector2(12.5, 24.5) # в конусе ±10° не цепляется — летит прямо и мимо
	shot = avatar.aim(far)
	assert_bool(shot.hit).is_false()
	assert_vector(shot.dir).is_equal_approx((far - center()).normalized(), Vector2.ONE * 1e-5)


# Маятник: крюк под блоком (16, 40), аватар в 5 м слева на той же высоте, трос 0.85 × 5; swing — курсор справа.
# Точки через 0.5 с; эталон 50 Гц — прототип с шагом 1/50, как тик правил; на 120 Гц маятник расходится до 0.13 м.
func test_pendulum_matches_prototype(swing: bool, at50: Array, at120: Array, test_parameters := [
		[false, [Vector2(13.533, 44.8), Vector2(18.655, 46.292), Vector2(21.087, 41.945), Vector2(20.096, 43.722), Vector2(15.697, 46.926), Vector2(12.168, 42.942)],
			[Vector2(13.494, 44.718), Vector2(18.594, 46.373), Vector2(21.077, 41.967), Vector2(20.127, 43.638), Vector2(15.794, 46.972), Vector2(12.19, 42.993)]],
		[true, [Vector2(14.926, 44.874), Vector2(20.421, 45.785), Vector2(21.21, 39.294), Vector2(20.314, 41.416), Vector2(18.736, 47.244), Vector2(13.499, 44.438)],
			[Vector2(14.847, 44.787), Vector2(20.398, 45.91), Vector2(21.207, 39.329), Vector2(20.314, 41.295), Vector2(18.863, 47.249), Vector2(13.563, 44.465)]],
	]) -> void:
	room([])
	put(16, 40)
	hooked(Vector2(11.5, 41), Vector2(16.5, 41), Vector2i(16, 40), 4.25)
	for i in 6:
		for t in Simulation.RATE / 2:
			hook_tick(Vector2(30, 41) if swing else null)
		assert_vector(center()).override_failure_message("50 Гц, %.1f с: %s" % [(i + 1) * 0.5, center()]) \
			.is_equal_approx(at50[i], Vector2.ONE * 0.02)
		assert_vector(center()).override_failure_message("120 Гц, %.1f с: %s" % [(i + 1) * 0.5, center()]) \
			.is_equal_approx(at120[i], Vector2.ONE * 0.15)


func test_hook_flies_to_cursor_hangs_and_does_not_stick() -> void: # GDD §8
	room(["##########", "..........", "..........", "..........", "...A......", "##########"])
	var a := state.avatar
	var ceiling := Vector2(3.6, TOP + 0.5)
	for i in Simulation.RATE / 2:
		hook_tick(ceiling)
		if hanging():
			break
	assert_bool(hanging()).override_failure_message("зацепился за потолок").is_true()
	assert_vector(Vector2(a.hooks[0].cell)).is_equal(Vector2(3, TOP))
	assert_float(a.hooks[0].rope).override_failure_message("трос короче расстояния").is_less(a.hooks[0].pos.distance_to(center()))
	for i in Simulation.RATE:
		hook_tick(ceiling)
		assert_bool(a.stuck).override_failure_message("на тросе не липнет").is_false()

	avatar.tick(AvatarIntent.new()) # отпустил у пола — прилип
	assert_bool(a.stuck).is_true()
	assert_int(a.hooks[0].stage).override_failure_message("отцепился").is_equal(Stage.BACK)


func test_release_keeps_speed_and_sticks_to_first_surface_at_any_speed() -> void: # решение 25.10.2026
	room(["####################", "#..................#", "#..................#", "#..................#",
		"#..................#", "#..................#", "#..................#", "####################"])
	var a := state.avatar
	put(16, TOP)
	hooked(Vector2(15, TOP + 3.5), Vector2(16.5, TOP + 1), Vector2i(16, TOP), 3.0)
	a.vel = Vector2(12, -3)
	avatar.tick(AvatarIntent.new())
	assert_vector(a.vel).override_failure_message("скорость сохранилась, тянет только тяжесть") \
		.is_equal_approx(Vector2(12, -3 + Mars.planet.avatar.gravity * Simulation.STEP), Vector2.ONE * 1e-4)
	var speed := 0.0
	for i in Simulation.RATE:
		speed = a.vel.length()
		avatar.tick(AvatarIntent.new())
		if a.stuck:
			break
	assert_bool(a.stuck).override_failure_message("прилип к стене").is_true()
	assert_vector(Vector2(a.face)).is_equal(Vector2(-1, 0))
	assert_float(speed).override_failure_message("быстрее, чем липнет без крюков").is_greater(Mars.planet.avatar.stick_speed)


func test_hook_costs_battery_and_does_not_fire_without_charge() -> void: # GDD §8: 0.5 ед.
	room(["##########", "..........", "..........", "...A......", "##########"])
	var a := state.avatar
	a.battery = 0.4
	hook_tick(Vector2(3.6, TOP + 0.5))
	assert_array(a.hooks).override_failure_message("меньше цены — не стреляет").is_empty()
	assert_float(a.battery).is_equal_approx(0.4, 1e-6)
	avatar.tick(AvatarIntent.new())
	a.battery = 0.5
	hook_tick(Vector2(3.6, TOP + 0.5))
	assert_int(a.hooks.size()).is_equal(1)
	assert_float(a.battery).is_equal_approx(0, 1e-6)


func test_misses_above_surface_and_hooks_walls_beyond_grid() -> void: # решение 25.10.2026, план M5.5
	room([])
	var a := state.avatar
	var x := Mars.planet.mouth_left + 1
	place(Vector2(x, 2.5))
	hook_tick(Vector2(x, -5)) # вверх из устья — в небо
	for i in Simulation.RATE:
		hook_tick(Vector2(x, -5))
	assert_array(a.hooks).override_failure_message("промах: вернулся и убран").is_empty()

	for c in [[Vector2(1.5, 30.5), Vector2(-5, 30.5), Vector2i(-1, 30)], [Vector2(30.5, 30.5), Vector2(40, 30.5), Vector2i(32, 30)],
			[Vector2(16.5, state.height - 2.5), Vector2(16.5, state.height + 5), Vector2i(16, state.height)]]:
		avatar.tick(AvatarIntent.new())
		a.hooks.clear()
		place(c[0])
		a.vel = Vector2.ZERO
		for i in 10:
			hook_tick(c[1])
		assert_bool(hanging()).override_failure_message("за краем сетки — стена: %s" % c[1]).is_true()
		assert_vector(Vector2(a.hooks[0].cell)).is_equal(Vector2(c[2]))


func test_broken_block_under_hook_detaches() -> void: # GDD §8
	room([])
	put(16, 40)
	var h := hooked(Vector2(16.5, 44), Vector2(16.5, 41), Vector2i(16, 40), 3.0)
	hook_tick()
	assert_int(h.stage).is_equal(Stage.ON)
	put(16, 40, Block.EMPTY)
	hook_tick()
	assert_int(h.stage).is_equal(Stage.BACK)


func test_rope_reels_by_wheel_and_keys_within_limits() -> void: # 0.6 м за щелчок и 6 м/с × reel_gain; трос 0.8–16 м
	room([])
	put(16, 40)
	var h := hooked(Vector2(16.5, 46), Vector2(16.5, 41), Vector2i(16, 40), 4.0)
	hook_tick(null, false, 1)
	assert_float(h.rope).override_failure_message("щелчок вниз — длиннее").is_equal_approx(4.9, 1e-4)
	for i in Simulation.RATE / 2:
		hook_tick(null, false, 0, Vector2.DOWN)
	assert_float(h.rope).override_failure_message("S полсекунды").is_equal_approx(9.4, 1e-3)
	hook_tick(null, false, 20)
	assert_float(h.rope).is_equal(16.0)
	hook_tick(null, false, -100)
	assert_float(h.rope).is_equal_approx(0.8, 1e-6)


func test_rope_pulls_only_when_taut() -> void: # трос не толкает
	room([])
	put(16, 40)
	var g := Vector2(0, Mars.planet.avatar.gravity * Simulation.STEP)
	hooked(Vector2(11.5, 41), Vector2(16.5, 41), Vector2i(16, 40), 6)
	hook_tick()
	assert_vector(state.avatar.vel).override_failure_message("провис — только тяжесть").is_equal_approx(g, Vector2.ONE * 1e-5)
	state.avatar.hooks.clear()
	hooked(Vector2(11.5, 41), Vector2(16.5, 41), Vector2i(16, 40), 4)
	hook_tick()
	assert_float(state.avatar.vel.x).override_failure_message("натянут — тянет к крюку") \
		.is_equal_approx(Mars.planet.avatar.rope_stiffness * 1.0 * Simulation.STEP, 1e-3)


func test_second_hook_by_right_button_only_with_double_hook() -> void: # решение 25.10.2026
	room(["##########", "..........", "..........", "..........", "...A......", "##########"])
	var a := state.avatar
	var left := Vector2(2.5, TOP + 0.5)
	var right := Vector2(6.5, TOP + 0.5)
	for i in 10:
		hook_tick(left)
	assert_bool(hanging()).is_true()
	for i in 10:
		hook_tick(right, true)
	assert_int(a.hooks.size()).override_failure_message("один крюк — правая не стреляет").is_equal(1)

	hook_tick(right)
	state.researched[Mars.tech("double_hook")] = true
	for i in 10:
		hook_tick(right, true)
	assert_array(a.hooks.map(func(h: GameState.Hook) -> Array: return [h.button, h.stage])) \
		.is_equal([[0, Stage.ON], [1, Stage.ON]])
	hook_tick(right)
	assert_array(a.hooks.map(func(h: GameState.Hook) -> Array: return [h.button, h.stage])) \
		.override_failure_message("отпустил правую — второй отцепился").is_equal([[0, Stage.ON], [1, Stage.BACK]])


func test_extra_hook_detaches_oldest() -> void: # GDD §8
	room(["##########", "..........", "..........", "..........", "...A......", "##########"])
	var a := state.avatar
	for i in 10:
		hook_tick(Vector2(2.5, TOP + 0.5))
	avatar.fire(Vector2(6.5, TOP + 0.5), 1)
	assert_array(a.hooks.map(func(h: GameState.Hook) -> int: return h.stage)).is_equal([Stage.BACK, Stage.FLY])
