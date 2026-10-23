## Грузовая клеть лифта (GDD §5): буфер внизу и ящики у устья — один буфер `lift.buffer` на все ресурсы.
## Клеть поднимает `lift.rate` ед./мин × K остальных потребителей (GDD §4), больше всего того,
## чего внизу больше; поднятое ждёт ящиками, пока его не увезут грузовые дроны. Рюкзак сдаётся
## в клеть сам, когда клеть с аватаром стоит на станции ниже верхней и есть грузовой дрон:
## сколько примет буфер, остальное остаётся в рюкзаке.
class_name LiftCargo
extends RefCounted

var _state: GameState
var _planet: PlanetDef


func _init(state: GameState, planet: PlanetDef) -> void:
	_state = state
	_planet = planet


func tick() -> void:
	var a := _state.avatar
	if a.place == GameState.Place.CAGE and a.cage_dir == 0 and a.cage > 0 and _courier():
		for r in a.backpack.size():
			var put := mini(a.backpack[r], _state.cage_free(_planet))
			a.backpack[r] -= put
			_state.cage[r] += put

	var rate := _planet.lift.building.stat("rate", _state.level(_planet, _planet.lift))
	_state.lifted += rate / 60 * Power.of(_state, _planet).other_k * Simulation.STEP
	while _state.lifted >= 1:
		var r := 0
		for i in range(1, _state.cage.size()):
			if _state.cage[i] > _state.cage[r]:
				r = i
		if _state.cage[r] == 0: # пустая клеть подъём впрок не копит
			_state.lifted = 0
			break
		_state.cage[r] -= 1
		_state.crates[r] += 1
		_state.lifted -= 1


func _courier() -> bool:
	return _state.units.any(func(u: GameState.Unit) -> bool: return _planet.units[u.def].type == UnitDef.Type.CARGO)
