## Энергия базы (GDD §4): поток, а не запас. При дефиците турели берут не меньше turret_floor
## своей потребности, остальные потребители делят то, что осталось (решение H7). Считается по участкам
## на их нынешнем уровне и технологиях, так что на апгрейде здание ест на прежнем; хаб ещё
## +1 за дрон в подземелье (UnitDef.power).
class_name Power
extends RefCounted

var generation: float
var consumption: float
var turret_k: float # доля потребности, которую получают: 1 — вся
var other_k: float


static func of(state: GameState, planet: PlanetDef) -> Power:
	var generation_ := 0.0
	var turrets := 0.0
	var others := 0.0
	for i in planet.plots.size():
		if state.plots[i] == 0:
			continue
		var building := planet.plots[i].building
		var power := state.modified(planet, building.id, "power", building.levels[state.plots[i] - 1].power)
		if power > 0:
			generation_ += power
		elif building.turret:
			turrets -= power
		else:
			others -= power
	for unit in state.units: # шахтёры и подъёмные все в подземелье; «выбит» и в хабе — M6
		others -= planet.units[unit.def].power
	return Power.new(generation_, turrets, others, planet.turret_floor)


func _init(generation_: float, turrets: float, others: float, turret_floor: float) -> void:
	generation = generation_
	consumption = turrets + others
	var k := minf(1.0, generation / consumption) if consumption > 0 else 1.0
	# Не хватает и на turret_floor — турели берут всю выработку.
	turret_k = minf(maxf(k, turret_floor), generation / turrets) if turrets > 0 else 1.0
	other_k = clampf((generation - turret_k * turrets) / others, 0.0, 1.0) if others > 0 else 1.0
