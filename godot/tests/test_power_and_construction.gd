# Порт PowerAndConstructionTests (Unity): энергия GDD §4, решение H7; стройка — с GameState (G2, шаг 3).
extends GdUnitTestSuite

const TURRET_FLOOR := 0.8 # mars.tres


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
