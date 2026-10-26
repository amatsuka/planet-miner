# Бой в шахте M6, шаг 1 (GDD §8, §10): бластер-автоогонь, жук, урон и броня, смерть и возрождение, лечение, спавн.
extends GdUnitTestSuite

const Block := DepthLevelDef.Block
const Place := GameState.Place

var mars := Mars.planet
var beetle: EnemyDef = mars.enemies[0]
var state: GameState
var sim: Simulation


func before_test() -> void:
	state = Mars.game()
	sim = Simulation.new(state, mars)


# Пустая комната [x0, x1] × [y0, y1] в породе: стены, потолок и пол вокруг неё.
func room(x0: int, y0: int, x1: int, y1: int) -> void:
	for y in range(y0 - 1, y1 + 2):
		for x in range(x0 - 1, x1 + 2):
			var inside := x >= x0 and x <= x1 and y >= y0 and y <= y1
			state.mine[state.cell(x, y)] = Block.EMPTY if inside else Block.ROCK
			state.hp[state.cell(x, y)] = 0 if inside else mars.level_at(y).rock_hp


# Аватар стоит на полу ряда floor (верх пола) у x.
func stand(x: float, floor_: int) -> void:
	var a := state.avatar
	a.place = Place.MINE
	a.pos = Vector2(x, floor_ - mars.avatar.size.y)
	a.grab = true


func add_beetle(x: float, floor_: int) -> GameState.Enemy:
	var e := GameState.Enemy.new()
	e.def = 0
	e.scale = 1
	e.hp = beetle.hp
	e.pos = Vector2(x, floor_ - beetle.size.y)
	state.enemies.append(e)
	return e


func test_beetle_matches_gdd() -> void: # GDD §10: 30 HP, 8 раз в 1 с, 1.5 м/с, 8 м, 1–2 Fe; L2 — ×1.25
	assert_array([beetle.id, beetle.hp, beetle.damage, beetle.interval, beetle.speed, beetle.aggro, beetle.loot.id,
		beetle.loot_min, beetle.loot_max]).is_equal(["beetle", 30, 8, 1.0, 1.5, 8.0, "iron_ore", 1, 2])
	assert_float(mars.enemy_scale_at(beetle, mars.depth_levels[0])).is_equal(1.0)
	assert_float(mars.enemy_scale_at(beetle, mars.depth_levels[1])).is_equal(1.25)
	assert_array(mars.depth_levels.map(func(l: DepthLevelDef) -> Array: return [l.enemy_cap, l.spawn_interval])) \
		.is_equal([[3, 20.0], [4, 16.0]])


func test_blaster_kills_beetle_in_three_shots_and_drops_iron() -> void: # GDD §8: 12 × 3/с, 0.5 ед.; §10: TTK ~0.8 с
	room(2, 5, 13, 8)
	stand(3, 9)
	var e := add_beetle(8, 9)
	Mars.run(sim, 0.6)
	assert_float(e.hp).override_failure_message("два выстрела по 12").is_equal(6.0)
	Mars.run(sim, 0.2)
	assert_array(state.enemies).override_failure_message("третий — к 0.8 с").is_empty()
	assert_float(state.avatar.battery).is_equal(mars.avatar.battery - 1.5)
	assert_int(state.piles.size()).is_equal(1)
	assert_int(state.piles[0].resource).is_equal(Mars.resource("iron_ore"))
	assert_int(state.piles[0].amount).is_between(1, 2)


func test_rock_and_low_battery_stop_the_blaster() -> void: # решение 26.10.2026: луч до первой породы; GDD §8
	room(2, 5, 13, 8)
	for y in range(5, 9):
		state.mine[state.cell(6, y)] = Block.ROCK
	stand(3, 9)
	var e := add_beetle(8, 9)
	Mars.run(sim, 1.0)
	assert_float(e.hp).override_failure_message("за породой").is_equal(30.0)
	state.mine[state.cell(6, 8)] = Block.EMPTY
	state.avatar.battery = 0.4
	Mars.run(sim, 1.0)
	assert_float(e.hp).override_failure_message("меньше 0.5 ед. — не стреляет").is_equal(30.0)


func test_beetle_walks_to_avatar_in_range_and_bites_through_armor() -> void: # GDD §8, §10
	room(2, 5, 25, 8)
	stand(3, 9)
	state.avatar.battery = 0 # бластер молчит
	var far := add_beetle(14, 9) # дальше 8 м — стоит
	var e := add_beetle(7, 9)
	Mars.run(sim, 2.5)
	assert_float(far.pos.x).is_equal(14.0)
	assert_float(e.pos.x).override_failure_message("1.5 м/с к аватару").is_less(4.5)
	var hp := state.avatar.hp
	assert_float(hp).override_failure_message("вплотную — 8 урона раз в 1 с").is_less(100.0)
	Mars.run(sim, 1.0)
	assert_float(state.avatar.hp).is_equal_approx(hp - 8, 0.001)
	state.researched[Mars.tech("suit")] = true
	assert_float(state.max_hp(mars)).is_equal(130.0)
	hp = state.avatar.hp
	Mars.run(sim, 1.0)
	assert_float(state.avatar.hp).override_failure_message("броня 10%").is_equal_approx(hp - 7.2, 0.001)


func test_death_drops_backpack_for_five_minutes_and_respawns_at_mouth() -> void: # GDD §8, решение 26.10.2026
	room(2, 5, 13, 8)
	stand(3, 9)
	var a := state.avatar
	a.battery = 0.2
	a.hp = 5
	a.backpack[Mars.resource("stone")] = 10
	add_beetle(3.5, 9)
	Mars.run(sim, 0.1)
	assert_float(a.respawn).is_greater(0.0)
	assert_int(a.backpack[Mars.resource("stone")]).is_equal(0)
	assert_int(state.piles.size()).is_equal(1)
	assert_array([state.piles[0].resource, state.piles[0].amount, state.piles[0].dropped]) \
		.override_failure_message("рюкзак кучей, аватар её подбирает").is_equal([Mars.resource("stone"), 10, false])
	Mars.run(sim, 4.8)
	assert_int(a.place).override_failure_message("5 с ждёт").is_equal(Place.MINE)
	for i in 20:
		if a.place == Place.SURFACE:
			break
		sim.advance(Simulation.STEP)
	assert_int(a.place).is_equal(Place.SURFACE)
	assert_vector(a.pos).is_equal(Vector2(mars.mouth.x, mars.mouth.z))
	assert_array([a.hp, a.battery]).override_failure_message("HP полное, батарея — как была").is_equal([100.0, 0.2])
	Mars.run(sim, 290)
	assert_int(state.piles.size()).is_equal(1)
	Mars.run(sim, 10)
	assert_array(state.piles).override_failure_message("лежит 5 минут").is_empty()


func test_surface_heals_ten_per_second_up_to_max() -> void: # GDD §8
	state.avatar.hp = 50
	Mars.run(sim, 1.0)
	assert_float(state.avatar.hp).is_equal_approx(60.0, 0.001)
	Mars.run(sim, 10.0)
	assert_float(state.avatar.hp).is_equal(100.0)


func test_spawn_out_of_frame_up_to_level_cap() -> void: # GDD §10, решение 26.10.2026
	room(2, 12, 13, 14)
	room(18, 1, 30, 1)
	room(18, 27, 30, 27)
	stand(3, 15)
	var center := state.avatar.pos + mars.avatar.size / 2
	Mars.run(sim, 19.9)
	assert_array(state.enemies).is_empty()
	Mars.run(sim, 0.2)
	assert_int(state.enemies.size()).override_failure_message("раз в 20 с").is_equal(1)
	Mars.run(sim, 60)
	assert_int(state.enemies.size()).override_failure_message("на L1 — не больше 3").is_equal(3)
	for e in state.enemies:
		var at := e.pos + beetle.size / 2
		assert_float(absf(at.y - center.y)).override_failure_message("за кадром").is_greater(mars.enemy_hidden)
		assert_float(at.distance_to(center)).is_less_equal(mars.enemy_radius)
		assert_int(state.mine[state.cell(floori(at.x), floori(at.y) + 1)]).override_failure_message("на полу").is_not_equal(Block.EMPTY)
	state.avatar.place = Place.SURFACE
	state.enemies.clear()
	Mars.run(sim, 30)
	assert_array(state.enemies).override_failure_message("аватар наверху — новые не появляются").is_empty()
