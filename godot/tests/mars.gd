## Общее для наборов тестов: деф Марса, партия на нём и тики — как MineAssemblerTests.Mars и помощники
## PowerAndConstructionTests в Unity.
class_name Mars
extends RefCounted

static var planet: PlanetDef = load("res://defs/mars.tres")


static func game() -> GameState:
	return GameState.new(planet, 7)


## Индекс nth-го участка здания id.
static func plot(id: String, nth := 0) -> int:
	for i in planet.plots.size():
		if planet.plots[i].building.id == id:
			if nth == 0:
				return i
			nth -= 1
	return -1


static func resource(id: String) -> int:
	for i in planet.resources.size():
		if planet.resources[i].id == id:
			return i
	return -1


static func tech(id: String) -> int:
	for i in planet.techs.size():
		if planet.techs[i].id == id:
			return i
	return -1


static func center(plot_: int) -> Vector2:
	return Vector2(planet.plots[plot_].position.x, planet.plots[plot_].position.z)


## Аватар стоит вплотную к площадке участка слева.
static func stand_at(state: GameState, plot_: int) -> void:
	var half := planet.avatar.size.x * planet.avatar.surface_scale / 2
	state.avatar.pos = center(plot_) - Vector2(planet.plots[plot_].building.pad.x / 2 + half, 0)


## Тики с курсором в точке базы target; без target — стоит.
static func run(sim: Simulation, seconds: float, target: Variant = null) -> void:
	sim.intent = AvatarIntent.new(target != null, target if target != null else Vector2.ZERO)
	for i in roundi(seconds * Simulation.RATE):
		sim.advance(Simulation.STEP)


## Все участки, открытые с ЦК 1, — ур. 1: 19 ⚡ против 17.
static func first_level_base(state: GameState) -> void:
	for i in planet.plots.size():
		if planet.plots[i].unlock == 1:
			state.plots[i] = 1


## База first_level_base и три шахтёра на камне L1: 19 ⚡ против 20, K 0.95 — дефицит для тестов «× K».
static func short_base(state: GameState) -> void:
	first_level_base(state)
	for i in 3:
		var miner := GameState.Unit.new()
		miner.def = planet.units.find(planet.units.filter(func(u: UnitDef) -> bool: return u.type == UnitDef.Type.MINER)[0])
		miner.mk = 1
		miner.ore = resource("stone")
		state.units.append(miner)
