# Порт PowerAndConstructionTests (Unity): энергия GDD §4, решение H7; стройка GDD §5.
extends GdUnitTestSuite

const Refusal := Construction.Refusal
const TURRET_FLOOR := 0.8 # mars.tres

var state: GameState
var sim: Simulation


func before_test() -> void:
	state = Mars.game()
	sim = Simulation.new(state, Mars.planet)


func test_deficit_feeds_turrets_first(generation: float, turrets: float, others: float, turret_k: float, other_k: float,
		test_parameters := [
			[19.0, 4.0, 18.0, 0.864, 0.864], # ~5 мин: ЦК1 + 2 ветряка; лифт, плавильня, лаборатория, хаб + 2 дрона | 2 турели
			[51.0, 12.0, 31.0, 1.0, 1.0], # ~13 мин: +8 — при K = 1 разбивка на турели не влияет
			[90.0, 24.0, 49.0, 1.0, 1.0], # ~22 мин: +17
			[20.0, 10.0, 20.0, 0.8, 0.6], # турели на полу 0.8, остальные — остаток
			[6.0, 10.0, 20.0, 0.6, 0.0],  # не хватает и на 0.8: турели берут всё, остальные стоят
		]) -> void:
	var power := Power.new(generation, turrets, others, TURRET_FLOOR)
	assert_float(power.turret_k).is_equal_approx(turret_k, 1e-3)
	assert_float(power.other_k).is_equal_approx(other_k, 1e-3)
	var spent := power.turret_k * turrets + power.other_k * others
	assert_float(minf(spent, generation)).is_equal_approx(spent, 1e-3) # тратится не больше выработки


func test_first_level_base_runs_short_and_slows_cage() -> void: # все места ЦК 1, ур. 1, без дронов: 19 против 20
	Mars.first_level_base(state)
	var power := Power.of(state, Mars.planet)
	assert_array([power.generation, power.consumption]).is_equal([19.0, 20.0])
	assert_float(power.turret_k).is_equal_approx(0.95, 1e-4)
	assert_float(power.other_k).is_equal_approx(0.95, 1e-4)

	AvatarInCage.board(state, Mars.planet, 0)
	for i in Simulation.RATE:
		sim.intent = AvatarIntent.new(true, state.avatar.pos + Vector2(0, 10))
		sim.advance(Simulation.STEP)
	assert_float(state.avatar.cage).override_failure_message("клеть за секунду × K остальных").is_equal_approx(6 * 0.95, 0.01)


func test_laying_charges_after_two_seconds_then_timer_builds() -> void: # GDD §5: Плавильня 1 — 25 Кам, 20 Fe, 15 с
	var smelter := Mars.plot("smelter")
	state.avatar.pos = Mars.center(smelter) # зашёл на пустой участок
	assert_bool(sim.construction.lay(smelter)).is_true()

	Mars.run(sim, 2 - Simulation.STEP)
	assert_array(state.storage.slice(0, 2)).override_failure_message("до конца закладки не списано").is_equal([150, 90])
	Mars.run(sim, Simulation.STEP)
	assert_array(state.storage.slice(0, 2)).is_equal([125, 70])

	Mars.run(sim, 15 - Simulation.STEP)
	assert_int(state.plots[smelter]).override_failure_message("ещё строится").is_equal(0)
	Mars.run(sim, Simulation.STEP)
	assert_int(state.plots[smelter]).is_equal(1)


func test_leaving_cancels_laying_and_plate_lets_out_but_not_in() -> void: # GDD §5
	var smelter := Mars.plot("smelter")
	var center := Mars.center(smelter)
	state.avatar.pos = center
	sim.construction.lay(smelter)

	Mars.run(sim, 2, center + Vector2(10, 0)) # с плиты закладки уходит свободно
	assert_int(state.laying).override_failure_message("отошёл — сброс").is_equal(-1)
	assert_array(state.storage.slice(0, 2)).override_failure_message("ничего не потрачено").is_equal([150, 90])
	Mars.run(sim, 2, center)
	assert_float(state.avatar.pos.x).override_failure_message("сброшенный участок снова проходим").is_equal_approx(center.x, 0.01)

	sim.construction.lay(smelter)
	Mars.run(sim, 2)
	Mars.run(sim, 2, center + Vector2(10, 0))
	Mars.run(sim, 2, center)
	var half := Mars.planet.avatar.size.x * Mars.planet.avatar.surface_scale / 2
	var edge := center.x + Mars.planet.plots[smelter].building.pad.x / 2 + half
	assert_float(state.avatar.pos.x).override_failure_message("в плиту стройки не войти").is_equal_approx(edge, 0.01)


func test_command_center_limits_queue_levels_and_places() -> void: # GDD §5
	var construction := sim.construction
	var cc := Mars.plot("command_center")
	var smelter := Mars.plot("smelter")
	var lab := Mars.plot("lab")
	var wind3 := Mars.plot("wind_turbine", 2)
	assert_int(construction.check(cc)).override_failure_message("ЦК 2 — нужны Ст и Кб").is_equal(Refusal.COST)
	assert_int(construction.check(Mars.plot("storage"))).override_failure_message("Склад 2 при ЦК 1").is_equal(Refusal.COMMAND_CENTER)
	assert_int(construction.check(wind3)).override_failure_message("третье место ветряка — с ЦК 2").is_equal(Refusal.LOCKED)
	assert_bool(construction.lay(lab)).override_failure_message("аватар не у участка").is_false()

	state.avatar.pos = Mars.center(smelter)
	construction.lay(smelter)
	Mars.run(sim, 2)
	assert_int(construction.check(smelter)).is_equal(Refusal.BUILDING)
	assert_int(construction.check(lab)).override_failure_message("ЦК 1 — одна стройка").is_equal(Refusal.QUEUE)

	state.plots[cc] = 2
	assert_int(construction.check(lab)).override_failure_message("ЦК 2 — две").is_equal(Refusal.NONE)
	assert_int(construction.check(wind3)).is_equal(Refusal.NONE)
	state.plots[cc] = 3
	assert_int(construction.check(cc)).is_equal(Refusal.MAX_LEVEL)


func test_upgrade_runs_on_old_level_until_done() -> void: # GDD §4, §5: Ветряк 2 — 20 Кам, 6 Ст, 5 Кб, 20 с; +7 → +11
	var wind := Mars.plot("wind_turbine")
	state.plots[Mars.plot("command_center")] = 2 # +10
	state.storage[Mars.resource("steel")] = 6
	state.storage[Mars.resource("cable")] = 5
	Mars.stand_at(state, wind)
	assert_bool(sim.construction.lay(wind)).is_true()

	Mars.run(sim, 2 + 20 - Simulation.STEP)
	assert_float(Power.of(state, Mars.planet).generation).override_failure_message("строится — работает на прежнем уровне").is_equal(17.0)
	Mars.run(sim, Simulation.STEP)
	assert_float(Power.of(state, Mars.planet).generation).is_equal(21.0)
	assert_int(state.storage[Mars.resource("steel")]).is_equal(0)
