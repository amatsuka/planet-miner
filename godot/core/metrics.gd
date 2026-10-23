## Метрики плейтеста (GDD §15), что уже есть в игре: время до ЦК 2 и 3, доля времени вне базы,
## длина вылазки, время в энергодефиците. Строка — на возвращении из вылазки и на новом уровне ЦК;
## в Метрику Яндекса — с SDK (M10).
class_name Metrics
extends RefCounted

signal logged(line: String)

const Place := GameState.Place

var _state: GameState
var _planet: PlanetDef
var _place: GameState.Place # на прошлом тике
var _cc: int


func _init(state: GameState, planet: PlanetDef) -> void:
	_state = state
	_planet = planet
	_place = state.avatar.place
	_cc = state.level(planet, planet.command_center)


func tick() -> void:
	var now := _state.avatar.place
	if now != Place.SURFACE:
		_state.mine_ticks += 1
	var power := Power.of(_state, _planet)
	if power.generation < power.consumption:
		_state.deficit_ticks += 1

	if _place == Place.SURFACE and now != Place.SURFACE:
		_state.sortie_tick = _state.tick
	if _place != Place.SURFACE and now == Place.SURFACE:
		_log("sortie " + _time(_state.tick - _state.sortie_tick))
	_place = now

	var level := _state.level(_planet, _planet.command_center)
	if level != _cc:
		_log("cc%d" % level)
	_cc = level


func _log(what: String) -> void:
	logged.emit("[metrics] %s · t %s · mine %d%% · deficit %s"
		% [what, _time(_state.tick), 100 * _state.mine_ticks / maxi(1, _state.tick), _time(_state.deficit_ticks)])


static func _time(ticks: int) -> String:
	var s := ticks / Simulation.RATE
	return "%d:%02d" % [s / 60, s % 60]
