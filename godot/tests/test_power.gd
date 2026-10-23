# Порт DeficitFeedsTurretsFirst (Unity, PowerAndConstructionTests): GDD §4, решение H7.
extends RefCounted

const TURRET_FLOOR := 0.8 # mars.asset

const CASES := [
	[19, 4, 18, 0.864, 0.864], # ~5 мин: ЦК1 + 2 ветряка; лифт, плавильня, лаборатория, хаб + 2 дрона | 2 турели
	[51, 12, 31, 1, 1],        # ~13 мин: +8 — при K = 1 разбивка на турели не влияет
	[90, 24, 49, 1, 1],        # ~22 мин: +17
	[20, 10, 20, 0.8, 0.6],    # турели на полу 0.8, остальные — остаток
	[6, 10, 20, 0.6, 0],       # не хватает и на 0.8: турели берут всё, остальные стоят
]


func test_deficit_feeds_turrets_first(t) -> void:
	for c in CASES:
		var power := Power.new(c[0], c[1], c[2], TURRET_FLOOR)
		t.near(power.turret_k, c[3], 1e-3, "турели %s" % [c])
		t.near(power.other_k, c[4], 1e-3, "остальные %s" % [c])
		var spent: float = power.turret_k * c[1] + power.other_k * c[2]
		t.near(minf(spent, c[0]), spent, 1e-3, "тратится не больше выработки %s" % [c])
