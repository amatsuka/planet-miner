## Стройка и апгрейд (GDD §5): аватар у участка начинает закладку; пока он там, через lay_time
## списывается цена и таймер идёт сам; отошёл раньше — закладка сброшена, ничего не потрачено.
## Параллельных строек — не больше очереди ЦК, уровень здания не выше ЦК, места открываются
## с уровнем ЦК. Пока идёт апгрейд, на участке прежний уровень: здание работает и ест на нём.
## Достроенный лифт прорывает ствол до новой глубины.
class_name Construction
extends RefCounted

## Почему стройку на участке не начать.
enum Refusal { NONE, LOCKED, MAX_LEVEL, COMMAND_CENTER, BUILDING, QUEUE, COST }

var _state: GameState
var _planet: PlanetDef


func _init(state: GameState, planet: PlanetDef) -> void:
	_state = state
	_planet = planet


func check(plot: int) -> Refusal:
	var p := _planet.plots[plot]
	var level := _state.plots[plot]
	var cc := _state.level(_planet, _planet.command_center)
	if p.unlock > cc:
		return Refusal.LOCKED
	if level == p.building.levels.size():
		return Refusal.MAX_LEVEL
	if level + 1 > cc and p != _planet.command_center:
		return Refusal.COMMAND_CENTER
	if _state.build[plot] > 0 or _state.laying == plot:
		return Refusal.BUILDING
	if _state.build.filter(func(t: int) -> bool: return t > 0).size() >= _planet.command_center.building.stat("queue", cc):
		return Refusal.QUEUE
	return Refusal.NONE if _state.affordable(_planet, p.building.levels[level].cost) else Refusal.COST


## Кнопка меню: закладка у участка, где стоит аватар. Нельзя — false, ничего не меняется.
func lay(plot: int) -> bool:
	if AvatarOnSurface.at(_state, _planet) != plot or check(plot) != Refusal.NONE:
		return false
	_state.laying = plot
	_state.lay_ticks = 0
	return true


func tick() -> void:
	for i in _state.build.size():
		if _state.build[i] > 0:
			_state.build[i] -= 1
			if _state.build[i] == 0:
				var shaft := _state.shaft_depth(_planet)
				_state.plots[i] += 1
				if _planet.plots[i] == _planet.lift:
					_state.dig_shaft(_planet, shaft)

	var plot := _state.laying
	if plot < 0:
		return
	var level := _planet.plots[plot].building.levels[_state.plots[plot]]
	# Отошёл или ресурс ушёл на другое за время закладки — сброс без трат.
	if AvatarOnSurface.at(_state, _planet) != plot or not _state.affordable(_planet, level.cost):
		_state.laying = -1
		return
	_state.lay_ticks += 1
	if _state.lay_ticks < _ticks(_planet.lay_time):
		return

	_state.pay(_planet, level.cost)
	_state.build[plot] = maxi(1, _ticks(level.build_time))
	_state.laying = -1


static func _ticks(seconds: float) -> int:
	return roundi(seconds * Simulation.RATE)
