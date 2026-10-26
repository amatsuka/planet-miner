## Грузовые дроны (GDD §6): свободный дрон берёт рейс, где ждёт больше груза за вычетом уже
## заявленного другими, — ящики у устья → склад, склад → вход плавильни (руда рецепта линии),
## выход плавильни → склад; места у получателя нет — рейса нет. За рейс — один ресурс, до ёмкости
## модели. Летит над базой по прямой, K энергии на него не действует; работы нет — летит в хаб.
## Взять меньше заявленного — сколько есть; не принял получатель (сменили рецепт, вход заполнил
## аватар) — остаток везёт на склад, склад полон — ждёт у него.
class_name CargoDrones
extends RefCounted

const Spot := GameState.Spot

var _state: GameState
var _planet: PlanetDef
var _smelting: Smelting
var _spots: Array[Vector2] = [] # по Spot


func _init(state: GameState, planet: PlanetDef, smelting: Smelting) -> void:
	_state = state
	_planet = planet
	_smelting = smelting
	for p in [planet.drone_hub.position, planet.mouth, planet.storage.position, planet.smelter.position]:
		_spots.append(Vector2(p.x, p.z))


func tick() -> void:
	for unit in _state.units:
		var def := _planet.units[unit.def]
		if def.type != UnitDef.Type.CARGO:
			continue
		if unit.trip.amount == 0:
			_dispatch(unit, int(def.stat("capacity", unit.mk)))
		var t := unit.trip
		var target := _spots[Spot.HUB if t.amount == 0 else t.to if t.loaded else t.from]
		unit.pos = unit.pos.move_toward(target, def.stat("speed", unit.mk) * Simulation.STEP)
		if unit.pos != target or t.amount == 0:
			continue

		if not t.loaded:
			t.amount = mini(t.amount, _has(t.from, t.line, t.resource))
			_move(t.from, t.line, t.resource, -t.amount)
			t.loaded = t.amount > 0
			continue
		var put := mini(t.amount, _room(t.to, t.line, t.resource))
		_move(t.to, t.line, t.resource, put)
		_state.hauled += put
		t.amount -= put
		if t.amount > 0:
			t.to = Spot.STORAGE


func _dispatch(unit: GameState.Unit, capacity: int) -> void:
	var best := 0
	for r in _state.crates.size():
		best = _offer(unit, capacity, best, Spot.CRATES, Spot.STORAGE, 0, r)
	for i in _smelting.working:
		best = _offer(unit, capacity, best, Spot.STORAGE, Spot.SMELTER, i, _smelting.resource(_state.lines[i].recipe, true))
		best = _offer(unit, capacity, best, Spot.SMELTER, Spot.STORAGE, i, _smelting.resource(_state.lines[i].recipe, false))


# Груза на рейсе больше best — рейс становится рейсом дрона; возвращает новый best.
func _offer(unit: GameState.Unit, capacity: int, best: int, from: GameState.Spot, to: GameState.Spot, line: int, r: int) -> int:
	var n := mini(_has(from, line, r) - _claimed(from, line, r), _room(to, line, r) - _incoming(to, line, r))
	if n <= best:
		return best
	var trip := GameState.Trip.new()
	trip.from = from
	trip.to = to
	trip.line = line
	trip.resource = r
	trip.amount = mini(n, capacity)
	unit.trip = trip
	return n


# Сколько ресурса r лежит в точке; у линии — только продукт её нынешнего рецепта.
func _has(spot: GameState.Spot, line: int, r: int) -> int:
	if spot == Spot.CRATES:
		return _state.crates[r]
	if spot == Spot.STORAGE:
		return _state.storage[r]
	return _state.lines[line].output if _line(line, r, false) else 0


# Сколько ресурса r примет точка: склад — до лимита, линия — вход, если это руда её рецепта.
func _room(spot: GameState.Spot, line: int, r: int) -> int:
	if spot == Spot.STORAGE:
		return maxi(0, int(_planet.storage.building.stat("capacity", _state.level(_planet, _planet.storage))) - _state.storage[r])
	return _smelting.room(line) if _line(line, r, true) else 0


func _move(spot: GameState.Spot, line: int, r: int, n: int) -> void:
	if spot == Spot.CRATES:
		_state.crates[r] += n
	elif spot == Spot.STORAGE:
		_state.storage[r] += n
	elif n > 0:
		_state.lines[line].input += n
	else:
		_state.lines[line].output += n


func _line(line: int, r: int, input: bool) -> bool:
	return line < _smelting.working and _smelting.resource(_state.lines[line].recipe, input) == r


# Заявлено другими дронами, ещё не взято.
func _claimed(spot: GameState.Spot, line: int, r: int) -> int:
	var n := 0
	for u in _state.units:
		if not u.trip.loaded and u.trip.from == spot and _same(u.trip, spot, line, r):
			n += u.trip.amount
	return n


# Везут или летят взять для этой точки.
func _incoming(spot: GameState.Spot, line: int, r: int) -> int:
	var n := 0
	for u in _state.units:
		if u.trip.to == spot and _same(u.trip, spot, line, r):
			n += u.trip.amount
	return n


static func _same(t: GameState.Trip, spot: GameState.Spot, line: int, r: int) -> bool:
	return t.resource == r and (spot != Spot.SMELTER or t.line == line)
