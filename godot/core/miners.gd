## Дроны-шахтёры (GDD §6): каждый бурит ближайшую по пустоте к стволу руду своего типа на своём
## уровне, касающуюся пустоты, связанной со стволом; глубже того, что можно бурить, не лезет.
## Блок — за per_block / производительность модели × K остальных потребителей (GDD §4), дорога
## входит в темп; уровень ниже глубины лифта — × `miner_far`. Руда сразу в буфер грузовой клети,
## места на весь блок нет — шахтёр стоит. Руды нет — ищет раз в секунду.
class_name Miners
extends RefCounted

const Block := DepthLevelDef.Block
const NONE := Vector2i(-1, -1)
const SIDES: Array[Vector2i] = [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]

var _state: GameState
var _planet: PlanetDef
var _queue: Array[Vector2i] = []
var _seen: Array[bool] = [] # по клеткам mine


func _init(state: GameState, planet: PlanetDef) -> void:
	_state = state
	_planet = planet


func tick() -> void:
	var k := Power.of(_state, _planet).other_k
	for unit in _state.units:
		var def := _planet.units[unit.def]
		if def.type != UnitDef.Type.MINER:
			continue
		var ore := _ore(unit)
		if unit.cell == NONE or _state.mine[_state.cell(unit.cell.x, unit.cell.y)] != ore.block: # блок мог разбить аватар
			unit.cell = NONE
			if unit.progress > 0 or _state.tick % Simulation.RATE == 0:
				_find(unit, ore.block)
			unit.progress = 0
			if unit.cell == NONE:
				continue

		var rate := def.stat("rate", unit.mk) * (_planet.miner_far if _top(unit.level) >= _state.shaft_depth(_planet) else 1.0)
		var time := ore.resource.per_block * 60 / rate
		unit.progress = minf(time, unit.progress + k * Simulation.STEP)
		if unit.progress < time or _state.cage_free(_planet) < ore.resource.per_block:
			continue

		var c := _state.cell(unit.cell.x, unit.cell.y)
		_state.mine[c] = Block.EMPTY
		_state.hp[c] = 0
		_state.cage[unit.ore] += ore.resource.per_block
		_state.drop_piles()
		unit.cell = NONE # progress > 0: следующий блок ищет сразу, а не через секунду


# Обход пустоты от ствола в ширину: первая подходящая руда на краю — ближайшая по дороге.
func _find(unit: GameState.Unit, block: int) -> void:
	var w := _state.width
	var h := _state.height
	_seen.resize(_state.mine.size())
	_seen.fill(false)
	var top := _top(unit.level)
	var bottom := mini(top + _planet.depth_levels[unit.level].chunk_rows * _planet.chunk_height, _state.drill_depth(_planet))

	_queue.clear()
	for y in _state.shaft_depth(_planet):
		for x in range(_planet.shaft_left, _planet.shaft_left + _planet.shaft_width):
			if _state.mine[_state.cell(x, y)] == Block.EMPTY:
				_seen[_state.cell(x, y)] = true
				_queue.append(Vector2i(x, y))

	# Потолок — число клеток: каждая встаёт в очередь не больше раза.
	var head := 0
	while head < _queue.size() and head < w * h:
		var from := _queue[head]
		head += 1
		for side in SIDES:
			var c := from + side
			if c.x < 0 or c.y < 0 or c.x >= w or c.y >= h or _seen[_state.cell(c.x, c.y)]:
				continue
			_seen[_state.cell(c.x, c.y)] = true
			var b := _state.mine[_state.cell(c.x, c.y)]
			if b == Block.EMPTY:
				_queue.append(c)
			elif b == block and c.y >= top and c.y < bottom and not _state.units.any(func(u: GameState.Unit) -> bool: return u.cell == c):
				unit.cell = c
				return


# Без лямбды: зовётся каждый тик на каждого шахтёра.
func _ore(unit: GameState.Unit) -> OreDef:
	for o in _planet.depth_levels[unit.level].ores:
		if o.resource == _planet.resources[unit.ore]:
			return o
	push_error("%s: нет руды %s" % [_planet.depth_levels[unit.level].id, _planet.resources[unit.ore].id])
	return null


func _top(level: int) -> int:
	var top := 0
	for i in level:
		top += _planet.depth_levels[i].chunk_rows * _planet.chunk_height
	return top
