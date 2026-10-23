## Общее для наборов тестов: деф Марса и партия на нём — как MineAssemblerTests.Mars и помощники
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
