## Энергия базы (GDD §4): поток, а не запас. При дефиците турели берут не меньше turret_floor
## своей потребности, остальные потребители делят то, что осталось (решение H7).
## Пилот G1 — только формула; сбор по участкам (Power.Of из Unity) — в G2, вместе с GameState.
class_name Power
extends RefCounted

var generation: float
var consumption: float
var turret_k: float # доля потребности, которую получают: 1 — вся
var other_k: float


func _init(generation_: float, turrets: float, others: float, turret_floor: float) -> void:
	generation = generation_
	consumption = turrets + others
	var k := minf(1.0, generation / consumption) if consumption > 0 else 1.0
	# Не хватает и на turret_floor — турели берут всю выработку.
	turret_k = minf(maxf(k, turret_floor), generation / turrets) if turrets > 0 else 1.0
	other_k = clampf((generation - turret_k * turrets) / others, 0.0, 1.0) if others > 0 else 1.0
