## Грузовая клеть лифта (GDD §5): буфер внизу и ящики у устья — один буфер `lift.buffer` на все ресурсы.
## Клеть поднимает `lift.rate` ед./мин × K остальных потребителей (GDD §4), больше всего того,
## чего внизу больше; поднятое ждёт ящиками, пока его не увезут грузовые дроны. Аватар в клети
## не ездит и рюкзак в неё не сдаёт (M5.5): клеть грузят только шахтёры.
class_name LiftCargo
extends RefCounted

var _state: GameState
var _planet: PlanetDef


func _init(state: GameState, planet: PlanetDef) -> void:
	_state = state
	_planet = planet


func tick() -> void:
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

