## Подъёмные дроны (GDD §6): свободный дрон берёт кучу на полу шахты, где больше руды за вычетом заявленного
## другими (поровну — ближнюю по пути), и летит к ней по пустоте сетки; за рейс — один ресурс, до ёмкости
## модели; поднятое кладёт в ящики у устья, без лимита. Взять и сдать — мгновенно; лежит меньше заявленного —
## берёт сколько есть. Полёт — в темпе × K остальных потребителей (GDD §4), как шахтёр; работы нет — летит
## к устью и висит там, ищет раз в секунду. Пустота только растёт, поэтому проложенный путь не закрывается.
class_name LiftDrones
extends RefCounted

const SIDES := Miners.SIDES
const Block := DepthLevelDef.Block

var _state: GameState
var _planet: PlanetDef
var _queue: Array[Vector2i] = []
var _steps: Array[int] = [] # обход: шагов от дрона по клеткам mine; −1 — не дошли
var _from: Array[int] = [] # обход: клетка, из которой пришли


func _init(state: GameState, planet: PlanetDef) -> void:
	_state = state
	_planet = planet


## Клетка устья в шахте: здесь дрон сдаёт груз, ждёт работы и появляется из хаба.
static func mouth(planet: PlanetDef) -> Vector2i:
	return Vector2i(planet.mouth_left, 0)


## Центр клетки — точка, где дрон висит в ней.
static func center(c: Vector2i) -> Vector2:
	return Vector2(c) + Vector2.ONE * 0.5


func tick() -> void:
	var k := Power.of(_state, _planet).other_k
	for unit in _state.units:
		var def := _planet.units[unit.def]
		if def.type != UnitDef.Type.LIFT:
			continue
		var t := unit.trip
		if t.amount == 0 and _state.tick % Simulation.RATE == 0:
			_dispatch(unit, int(def.stat("capacity", unit.mk)))
		_fly(unit, def.stat("speed", unit.mk) * k * Simulation.STEP)
		if not unit.path.is_empty() or t.amount == 0:
			continue

		if t.loaded:
			_state.crates[t.resource] += t.amount
			_state.lifted += t.amount
			t.amount = 0
		else:
			t.amount = _take(unit.cell, t.resource, t.amount)
			t.loaded = t.amount > 0
			if t.loaded:
				_flood(unit.cell)
				unit.path = _path(mouth(_planet))
		if t.amount == 0: # сдал или кучу подобрали — следующий рейс сразу
			t.loaded = false
			_dispatch(unit, int(def.stat("capacity", unit.mk)))


# По клеткам пути на distance; остаток шага за клеткой идёт дальше, иначе темп зависел бы от числа поворотов.
static func _fly(unit: GameState.Unit, distance: float) -> void:
	while distance > 0 and not unit.path.is_empty():
		var to := center(unit.path[0])
		var d := unit.pos.distance_to(to)
		if d > distance:
			unit.pos = unit.pos.move_toward(to, distance)
			return
		unit.pos = to
		distance -= d
		unit.path.pop_front()


func _dispatch(unit: GameState.Unit, capacity: int) -> void:
	_flood(Vector2i(unit.pos.floor()))
	var best := 0
	var near := 0
	for p in _state.piles:
		var steps := _steps[_state.cell(p.cell.x, p.cell.y)]
		if steps < 0:
			continue
		var n := _lying(p.cell, p.resource) - _claimed(p.cell, p.resource)
		if n > best or n > 0 and n == best and steps < near:
			best = n
			near = steps
			unit.cell = p.cell
			unit.trip.resource = p.resource
	unit.trip.amount = mini(best, capacity)
	unit.path = _path(unit.cell if best > 0 else mouth(_planet))


# Обход пустоты от клетки в ширину: шаги и откуда пришли — для пути к любой клетке.
func _flood(start: Vector2i) -> void:
	var w := _state.width
	var h := _state.height
	_steps.resize(_state.mine.size())
	_steps.fill(-1)
	_from.resize(_state.mine.size())
	_queue.clear()
	_queue.append(start)
	_steps[_state.cell(start.x, start.y)] = 0
	# Потолок — число клеток: каждая встаёт в очередь не больше раза.
	var head := 0
	while head < _queue.size() and head < w * h:
		var from := _queue[head]
		head += 1
		for side in SIDES:
			var c := from + side
			if c.x < 0 or c.y < 0 or c.x >= w or c.y >= h:
				continue
			var i := _state.cell(c.x, c.y)
			if _steps[i] >= 0 or _state.mine[i] != Block.EMPTY:
				continue
			_steps[i] = _steps[_state.cell(from.x, from.y)] + 1
			_from[i] = _state.cell(from.x, from.y)
			_queue.append(c)


# Путь последнего обхода до клетки to, без стартовой; не дошли — пусто.
func _path(to: Vector2i) -> Array[Vector2i]:
	var path: Array[Vector2i] = []
	var i := _state.cell(to.x, to.y)
	if _steps[i] < 0:
		return path
	while _steps[i] > 0:
		path.push_front(Vector2i(i % _state.width, i / _state.width))
		i = _from[i]
	return path


func _lying(c: Vector2i, r: int) -> int:
	var n := 0
	for p in _state.piles:
		if p.cell == c and p.resource == r:
			n += p.amount
	return n


# Заявлено подъёмными, ещё не взято.
func _claimed(c: Vector2i, r: int) -> int:
	var n := 0
	for u in _state.units:
		if _planet.units[u.def].type == UnitDef.Type.LIFT and not u.trip.loaded and u.cell == c and u.trip.resource == r:
			n += u.trip.amount
	return n


# Берёт из куч клетки до n, пустые убирает; возвращает взятое.
func _take(c: Vector2i, r: int, n: int) -> int:
	var taken := 0
	for i in range(_state.piles.size() - 1, -1, -1):
		var p := _state.piles[i]
		if p.cell != c or p.resource != r or taken == n:
			continue
		var take := mini(p.amount, n - taken)
		taken += take
		p.amount -= take
		if p.amount == 0:
			_state.piles.remove_at(i)
	return taken
