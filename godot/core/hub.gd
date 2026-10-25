## Дрон-хаб (GDD §6): в меню у участка — сборка юнита и апгрейд модели, по одному юниту за раз,
## цена на старте, без закладки, время × K остальных потребителей (GDD §4). Модель не выше `mk`
## уровня хаба; апгрейд — `mk_upgrade` цены новой модели, дробное вверх, юнит тем временем работает
## на прежней. Шахтёры и подъёмные делят `slots`, грузовые — свой счёт `cargo`. Там же — уровень и руда шахтёра.
class_name Hub
extends RefCounted

## Почему юнит не собрать или не улучшить — для меню хаба.
enum Refusal { NONE, HUB, TECH, MK, SLOTS, BUSY, COST }

const Type := UnitDef.Type

var _state: GameState
var _planet: PlanetDef
var _hub: int # участок

## Модель не выше этой — по уровню хаба.
var max_mk: int:
	get: return int(_stat("mk"))

var _level: int:
	get: return _state.plots[_hub]


func _init(state: GameState, planet: PlanetDef) -> void:
	_state = state
	_planet = planet
	_hub = planet.plots.find(planet.drone_hub)


## Собрать юнит def модели mk; unit ≥ 0 — улучшить этот юнит до mk.
func check(def: int, mk: int, unit := -1) -> Refusal:
	var u := _planet.units[def]
	if _level == 0:
		return Refusal.HUB
	if u.tech != null and not _state.researched[_planet.techs.find(u.tech)]:
		return Refusal.TECH
	if mk > max_mk or unit >= 0 and mk <= _state.units[unit].mk:
		return Refusal.MK
	if unit < 0 and count(u.type) >= limit(u.type):
		return Refusal.SLOTS
	if _state.assembly >= 0:
		return Refusal.BUSY
	return Refusal.NONE if _state.affordable(_planet, price(def, mk, unit)) else Refusal.COST


## Цена новой модели; апгрейд — её доля `mk_upgrade`, дробное вверх.
func price(def: int, mk: int, unit := -1) -> Dictionary[ResourceDef, int]:
	var cost := _planet.units[def].mk[mk - 1].cost
	if unit < 0:
		return cost
	var part: Dictionary[ResourceDef, int] = {}
	for r in cost:
		part[r] = ceili(cost[r] * _planet.mk_upgrade - 1e-4) # допуск — на ошибку округления: 10 × 0.6 не уходит в 7
	return part


## Кнопка меню: собрать юнит. Аватар не у хаба или нельзя — false, ничего не меняется.
func build(def: int, mk: int) -> bool:
	return _start(def, mk, -1)


## Кнопка меню: улучшить юнит до модели mk.
func upgrade(unit: int, mk: int) -> bool:
	return _start(_state.units[unit].def, mk, unit)


## Переключатели шахтёра: уровень с твёрдостью не выше его модели и руда этого уровня. Аватар
## не у хаба, не шахтёр или не подходит — false. Блок, который он бурил, бросает.
func assign(unit: int, level: int, ore: int) -> bool:
	var u := _state.units[unit]
	var def := _planet.units[u.def]
	var l := _planet.depth_levels[level]
	if AvatarOnSurface.at(_state, _planet) != _hub or def.type != Type.MINER or l.hardness > def.stat("hardness", u.mk) \
			or not l.ores.any(func(o: OreDef) -> bool: return o.resource == _planet.resources[ore]):
		return false
	u.level = level
	u.ore = ore
	u.cell = Vector2i(-1, -1)
	u.progress = 0
	return true


func tick() -> void:
	if _state.assembly < 0:
		return
	_state.assembly_done += Power.of(_state, _planet).other_k * Simulation.STEP
	if _state.assembly_done < _planet.units[_state.assembly].mk[_state.assembly_mk - 1].build_time:
		return

	if _state.assembly_unit >= 0:
		_state.units[_state.assembly_unit].mk = _state.assembly_mk
	else:
		var plot := _planet.drone_hub.position
		var unit := GameState.Unit.new()
		unit.def = _state.assembly
		unit.mk = _state.assembly_mk
		unit.ore = _planet.resources.find(_planet.depth_levels[0].ores[0].resource) # шахтёр по умолчанию — первая руда L1
		var lift := _planet.units[unit.def].type == Type.LIFT # подъёмный — сразу в устье шахты
		unit.pos = LiftDrones.center(LiftDrones.mouth(_planet)) if lift else Vector2(plot.x, plot.z)
		_state.units.append(unit)
	_state.assembly = -1
	_state.assembly_unit = -1
	_state.assembly_done = 0


func _start(def: int, mk: int, unit: int) -> bool:
	if AvatarOnSurface.at(_state, _planet) != _hub or check(def, mk, unit) != Refusal.NONE:
		return false
	_state.pay(_planet, price(def, mk, unit))
	_state.assembly = def
	_state.assembly_mk = mk
	_state.assembly_unit = unit
	_state.assembly_done = 0
	return true


## Сколько юнитов этого счёта хаб держит: грузовые — свой, остальные делят слоты. Буровые (T2) — свой, со своей стадией.
func limit(type: UnitDef.Type) -> int:
	return int(_stat("cargo" if type == Type.CARGO else "slots"))


func count(type: UnitDef.Type) -> int:
	var n := 0
	for u in _state.units:
		if (_planet.units[u.def].type == Type.CARGO) == (type == Type.CARGO):
			n += 1
	return n


func _stat(stat: String) -> float:
	return _planet.drone_hub.building.stat(stat, _level)
