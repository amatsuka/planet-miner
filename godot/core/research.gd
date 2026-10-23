## Исследования (GDD §12): тир открывают уровень лаборатории и tech_gate изученных технологий
## предыдущего тира, требования — внутри ветки. Одна технология за раз: кнопка в окне дерева
## у лаборатории, без закладки, цена списывается на старте. Время делится на скорость лаборатории
## и K остальных потребителей (GDD §4).
class_name Research
extends RefCounted

## Почему технологию не начать — для окна дерева.
enum Refusal { NONE, DONE, LAB, TIER, REQUIRES, BUSY, COST }

var _state: GameState
var _planet: PlanetDef
var _lab: int # участок

var _level: int:
	get: return _state.plots[_lab]


func _init(state: GameState, planet: PlanetDef) -> void:
	_state = state
	_planet = planet
	_lab = planet.plots.find(planet.lab)


func check(tech: int) -> Refusal:
	var t := _planet.techs[tech]
	if _state.researched[tech]:
		return Refusal.DONE
	if _level == 0 or _stat("tier") < t.tier:
		return Refusal.LAB
	if t.tier > 1 and _researched(t.tier - 1) < _planet.tech_gate:
		return Refusal.TIER
	if not t.requires.all(func(r: TechDef) -> bool: return _state.researched[_planet.techs.find(r)]):
		return Refusal.REQUIRES
	if _state.research >= 0:
		return Refusal.BUSY
	return Refusal.NONE if _state.affordable(_planet, t.cost) else Refusal.COST


## Кнопка в окне дерева у лаборатории. Нельзя — false, ничего не меняется.
func start(tech: int) -> bool:
	if AvatarOnSurface.at(_state, _planet) != _lab or check(tech) != Refusal.NONE:
		return false
	_state.pay(_planet, _planet.techs[tech].cost)
	_state.research = tech
	_state.research_done = 0
	return true


## Время технологии на скорости лаборатории, с; лаборатории нет — на скорости 1-го уровня.
func seconds(tech: int) -> float:
	return _planet.techs[tech].time / _planet.lab.building.stat("speed", maxi(_level, 1))


## С какого уровня лаборатория открывает тир — для причины Refusal.LAB.
func lab_for(tier: int) -> int:
	var lab := _planet.lab.building
	for level in range(1, lab.levels.size() + 1):
		if lab.stat("tier", level) >= tier:
			return level
	return lab.levels.size()


func tick() -> void:
	if _state.research < 0:
		return
	_state.research_done += _stat("speed") * Power.of(_state, _planet).other_k * Simulation.STEP
	if _state.research_done < _planet.techs[_state.research].time:
		return
	_state.researched[_state.research] = true
	_state.research = -1
	_state.research_done = 0


func _researched(tier: int) -> int:
	var n := 0
	for i in _planet.techs.size():
		if _state.researched[i] and _planet.techs[i].tier == tier:
			n += 1
	return n


func _stat(stat: String) -> float:
	return _planet.lab.building.stat(stat, _level)
