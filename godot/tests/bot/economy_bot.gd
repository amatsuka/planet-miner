## Бот экономики (решения 25–26.10.2026, `PROJECT_FACTS.md` §9): партия на seed без сцены — настоящая `Simulation`
## и кнопки меню, не чаще 5 в секунду. Аватар — модель: по базе — на месте за время пути, в шахте бурит от устья
## в темпе бура (`AvatarInMine.drill`) к ближайшей нужной руде, руда — в рюкзак по правилам, назад — по пустоте;
## с подъёмными дронами полный рюкзак выбрасывает и бурит дальше, пока хватает батареи. Покупки — список GDD §13:
## фаза 1 до ЦК 2, фаза 2 — без Ti и Кр (ЦК 3 — с M8). Партия кончается, когда начат последний шаг, или по LIMIT.
class_name EconomyBot
extends RefCounted

const Block := DepthLevelDef.Block
const NONE := Vector2i(-1, -1)
const LIMIT := 45 * 60 # с: не дошёл до конца списка — тупик
const ACTION := 0.2 # с после кнопки: потолок 5 действий/с
const WINDOW := 3 # под столько ближайших шагов аватар добывает руду
const DROP_BATTERY := 30.0 # выбросить полный рюкзак, если бура ещё на столько секунд

# Шаги: ["build", здание, n-й участок, уровень] · ["tech", id] · ["unit", id, mk] · ["upgrade", id, mk] — первый юнит ниже mk.
const PHASE_1 := [
	["build", "wind_turbine", 1, 1], ["build", "drone_hub", 0, 1], ["unit", "cargo_drone", 1], ["unit", "cargo_drone", 1],
	["build", "lab", 0, 1], ["build", "smelter", 0, 1], ["tech", "drill_2"], ["build", "gun_turret", 1, 1],
	["tech", "miner_drone"], ["unit", "miner_drone", 1], ["unit", "miner_drone", 1], ["unit", "lift_drone", 1],
	["build", "command_center", 0, 2],
]
const PHASE_2 := [
	["build", "lab", 0, 2], ["build", "smelter", 0, 2], ["build", "drone_hub", 0, 2], ["build", "wind_turbine", 2, 1],
	["tech", "aerodynamics"], ["tech", "double_hook"], ["build", "wind_turbine", 0, 2], ["build", "wind_turbine", 1, 2],
	["build", "wind_turbine", 2, 2], ["build", "gun_turret", 2, 1], ["build", "gun_turret", 3, 1],
	["upgrade", "miner_drone", 2], ["upgrade", "miner_drone", 2], ["unit", "miner_drone", 2], ["unit", "miner_drone", 2],
	["unit", "lift_drone", 2], ["tech", "drilling_rig"],
]
# Назначение шахтёров по порядку сборки: уровень и руда.
const MINERS := [["L1", "stone"], ["L1", "iron_ore"], ["L2", "copper_ore"], ["L2", "copper_ore"]]

enum Check { DONE, READY, COST, BLOCKED }

var drop := true # стратегия: с подъёмными выбрасывает полный рюкзак (решение 26.10.2026); false — несёт наверх
var planet: PlanetDef
var state: GameState
var sim: Simulation
var steps: Array = PHASE_1 + PHASE_2
var next := 0
var started: Array[float] = [] # с, когда начат шаг
var cc2 := -1.0 # с
var avatar_ore := 0 # ед. из блоков, разбитых аватаром
var dropped := 0 # ед. выброшено из рюкзака
var sorties := 0
var timeline: Array = [] # раз в минуту: [мин, выработка, потребление, K остальных, avatar_ore, mined, lifted, hauled, dropped]

var _cell := NONE # аватар в шахте стоит в этой клетке
var _cc: int
var _cost: Array[float] = []
var _from: Array[int] = []
var _heap: Array[Vector2] = [] # Дейкстра: (стоимость, клетка), двоичная куча
var _raw: Array[int] = [] # ресурсы руд шахты


func _init(planet_: PlanetDef, seed_: int) -> void:
	planet = planet_
	state = GameState.new(planet, seed_)
	sim = Simulation.new(state, planet)
	sim.fights = false # бой бот не моделирует (решение 26.10.2026)
	_cc = planet.plots.find(planet.command_center)
	for l in planet.depth_levels:
		for o in l.ores:
			var r := planet.resources.find(o.resource)
			if not _raw.has(r):
				_raw.append(r)


func play() -> Dictionary:
	while next < steps.size() and _now() < LIMIT:
		_surface()
		if next < steps.size() and _now() < LIMIT:
			_sortie()
	return {
		"cc2": cc2 / 60, "end": _now() / 60, "steps": started.map(func(t: float) -> float: return t / 60),
		"stuck": "" if next == steps.size() else str(steps[next]),
		"sorties": sorties, "mine": state.mine_ticks / float(Simulation.RATE), "deficit": state.deficit_ticks / float(Simulation.RATE),
		"timeline": timeline, "left": _left(),
	}


# Руды в сетке осталось, ед. по ресурсам руд шахты.
func _left() -> Array[int]:
	var left: Array[int] = []
	for r in _raw:
		left.append(0)
	for y in state.height:
		for x in state.width:
			var r := _ore(Vector2i(x, y), state.mine[state.cell(x, y)])
			if state.mine[state.cell(x, y)] != Block.ROCK and r >= 0:
				left[_raw.find(r)] += planet.resources[r].per_block
	return left


func _now() -> float:
	return state.tick / float(Simulation.RATE)


func _tick() -> void:
	if _cell != NONE:
		_stand(_cell)
	sim.advance(Simulation.STEP)
	if cc2 < 0 and state.plots[_cc] >= 2:
		cc2 = _now()
	if state.tick % (60 * Simulation.RATE) == 0:
		var p := Power.of(state, planet)
		timeline.append([state.tick / (60 * Simulation.RATE), p.generation, p.consumption, p.other_k, avatar_ore,
			state.mined, state.lifted, state.hauled, dropped])


func _wait(seconds: float) -> void:
	for i in roundi(seconds * Simulation.RATE):
		_tick()


# По базе — на месте через время пути; касание реагирует тиком на месте: склад, устье.
func _walk(to: Vector2) -> void:
	_wait(state.avatar.pos.distance_to(to) / planet.avatar.surface_speed)
	state.avatar.pos = to
	_tick()


# Точка вплотную к площадке, где участок — этот: слева, справа, спереди, сзади.
func _spot(plot: int) -> Vector2:
	var p := planet.plots[plot]
	var c := Vector2(p.position.x, p.position.z)
	var half := planet.avatar.size.x * planet.avatar.surface_scale / 2
	var before := state.avatar.pos
	for d in [Vector2.LEFT, Vector2.RIGHT, Vector2.UP, Vector2.DOWN]:
		state.avatar.pos = c + d * (absf(d.dot(p.building.pad)) / 2 + half)
		if AvatarOnSurface.at(state, planet) == plot:
			var spot := state.avatar.pos
			state.avatar.pos = before
			return spot
	state.avatar.pos = before
	push_error("бот: не подойти к участку %d" % plot)
	return c


# Пока шёл, ресурс мог уйти (грузовые везут руду в плавильню) — тогда false.
func _press(plot: int, button: Callable) -> bool:
	_walk(_spot(plot))
	var done: bool = button.call()
	_wait(ACTION)
	return done


# --- База ---------------------------------------------------------------------------------------------------------

func _surface() -> void:
	while next < steps.size() and _now() < LIMIT:
		if state.avatar.backpack.any(func(n: int) -> bool: return n > 0): # и продукт, взятый у плавильни
			_walk(_spot(planet.plots.find(planet.storage)))
		_recipes()
		_miners()
		var c := _check(steps[next])
		if c == Check.DONE:
			started.append(_now())
			next += 1
		elif c == Check.READY:
			if _do(steps[next]):
				started.append(_now())
				next += 1
		elif (c == Check.BLOCKED or _open(_need(1)).is_empty()) and _open(_need(WINDOW)).is_empty():
			_wait(1) # ждёт таймер или плавку: добывать нечего
		elif _path_to_ore(_wanted(), LiftDrones.mouth(planet)).is_empty():
			_wait(5) # нужной руды не достать: ждёт подъёмных и грузовых
		else:
			break
	_wait((planet.avatar.battery - state.avatar.battery) / planet.avatar.charge)
	_walk(Vector2(planet.mouth.x, planet.mouth.z))


func _check(step: Array) -> Check:
	match step[0]:
		"build":
			var p := Mars.plot(step[1], step[2])
			if state.plots[p] >= step[3] or state.plots[p] == step[3] - 1 and state.build[p] > 0:
				return Check.DONE
			var r := sim.construction.check(p)
			return Check.READY if r == Construction.Refusal.NONE else Check.COST if r == Construction.Refusal.COST else Check.BLOCKED
		"tech":
			var r := sim.research.check(Mars.tech(step[1]))
			if r == Research.Refusal.DONE:
				return Check.DONE
			return Check.READY if r == Research.Refusal.NONE else Check.COST if r == Research.Refusal.COST else Check.BLOCKED
	var def := _unit(step[1])
	var u := _upgradable(def, step[2]) if step[0] == "upgrade" else -1
	if step[0] == "upgrade" and u < 0:
		return Check.DONE
	var r := sim.hub.check(def, step[2], u)
	return Check.READY if r == Hub.Refusal.NONE else Check.COST if r == Hub.Refusal.COST else Check.BLOCKED


func _do(step: Array) -> bool:
	match step[0]:
		"build":
			var p := Mars.plot(step[1], step[2])
			if not _press(p, sim.construction.lay.bind(p)):
				return false
			_wait(planet.lay_time)
			return state.build[p] > 0
		"tech":
			return _press(planet.plots.find(planet.lab), sim.research.start.bind(Mars.tech(step[1])))
		"unit":
			return _press(planet.plots.find(planet.drone_hub), sim.hub.build.bind(_unit(step[1]), step[2]))
	return _press(planet.plots.find(planet.drone_hub), sim.hub.upgrade.bind(_upgradable(_unit(step[1]), step[2]), step[2]))


func _price(step: Array) -> Dictionary[ResourceDef, int]:
	match _check(step):
		Check.DONE:
			return {}
	match step[0]:
		"build":
			var p := Mars.plot(step[1], step[2])
			return planet.plots[p].building.levels[state.plots[p]].cost
		"tech":
			return planet.techs[Mars.tech(step[1])].cost
	var def := _unit(step[1])
	return sim.hub.price(def, step[2], _upgradable(def, step[2]) if step[0] == "upgrade" else -1)


func _unit(id: String) -> int:
	for i in planet.units.size():
		if planet.units[i].id == id:
			return i
	return -1


func _upgradable(def: int, mk: int) -> int:
	for i in state.units.size():
		if state.units[i].def == def and state.units[i].mk < mk:
			return i
	return -1


# Одна линия плавит продукт, нужный следующему шагу, руда на который есть; иначе — первый такой (руда и продукт в линии
# сгорят); не нужен никакой — рецепт, чья руда шагу не нужна: грузовые не увезут её со склада. Две — сталь и кабель.
func _recipes() -> void:
	var working := sim.smelting.working
	if working == 0:
		return
	var recipes: Array[int] = [_recipe("steel"), _recipe("cable")]
	var want := recipes.duplicate()
	if working == 1:
		var need := _need(1)
		var now := state.lines[0].recipe
		want = [now]
		if need[_output(now)] <= 0 or not _melts(now):
			for r in recipes:
				if need[_output(r)] > 0 and _melts(r):
					want = [r]
					break
			if want[0] == now and need[_output(now)] <= 0 and need[_input(now)] > 0:
				for r in recipes:
					if need[_input(r)] <= 0:
						want = [r]
						break
	for i in working:
		if state.lines[i].recipe != want[i]:
			_press(planet.plots.find(planet.smelter), sim.smelting.assign.bind(i, want[i]))


# Руды на партию рецепта хватает: на складе или во входе линии на нём.
func _melts(recipe: int) -> bool:
	var n := planet.recipes[recipe].input_amount
	return state.storage[_input(recipe)] >= n or state.lines[0].recipe == recipe and state.lines[0].input >= n


func _recipe(output: String) -> int:
	for i in planet.recipes.size():
		if planet.recipes[i].output.id == output:
			return i
	return -1


func _output(recipe: int) -> int:
	return planet.resources.find(planet.recipes[recipe].output)


func _input(recipe: int) -> int:
	return planet.resources.find(planet.recipes[recipe].input)


func _miners() -> void:
	var k := 0
	for i in state.units.size():
		var u := state.units[i]
		var def := planet.units[u.def]
		if def.type != UnitDef.Type.MINER:
			continue
		if k < MINERS.size():
			var level := _level(MINERS[k][0])
			var ore := Mars.resource(MINERS[k][1])
			if planet.depth_levels[level].hardness <= def.stat("hardness", u.mk) and (u.level != level or u.ore != ore):
				_press(planet.plots.find(planet.drone_hub), sim.hub.assign.bind(i, level, ore))
		k += 1


func _level(id: String) -> int:
	for i in planet.depth_levels.size():
		if planet.depth_levels[i].id == id:
			return i
	return -1


# Сколько не хватает на ближайшие n шагов: в счёт склад, рюкзак, ящики, груз дронов на склад и линии плавильни;
# выброшенные кучи — нет, пока не подняты. Недостающий продукт — рудой рецепта.
func _need(n: int) -> Array[int]:
	var need: Array[int] = []
	need.resize(planet.resources.size())
	need.fill(0)
	for k in range(next, mini(next + n, steps.size())):
		var cost := _price(steps[k])
		for r in cost:
			need[planet.resources.find(r)] += cost[r]
	for r in need.size():
		need[r] -= state.storage[r] + state.avatar.backpack[r] + state.crates[r]
	for u in state.units: # везут на склад или в ящики; в плавильню — уже не руда
		if u.trip.loaded and (planet.units[u.def].type == UnitDef.Type.LIFT or u.trip.to == GameState.Spot.STORAGE):
			need[u.trip.resource] -= u.trip.amount
	for i in sim.smelting.working:
		var l := state.lines[i]
		var recipe := planet.recipes[l.recipe]
		need[planet.resources.find(recipe.output)] -= l.output + l.input * recipe.output_amount / recipe.input_amount
	for recipe in planet.recipes:
		var o := planet.resources.find(recipe.output)
		if need[o] > 0:
			need[planet.resources.find(recipe.input)] += ceili(need[o] * float(recipe.input_amount) / recipe.output_amount)
	return need


# Руда под следующий шаг, а его хватает — под ближайшие WINDOW.
func _wanted() -> Array[int]:
	var types := _open(_need(1))
	return types if not types.is_empty() else _open(_need(WINDOW))


# Руды шахты, которые ещё влезут на склад; need — только те, где больше нуля.
func _open(need: Array[int] = []) -> Array[int]:
	var cap := int(planet.storage.building.stat("capacity", state.level(planet, planet.storage)))
	var open: Array[int] = []
	for r in _raw:
		if (need.is_empty() or need[r] > 0) and state.storage[r] + state.avatar.backpack[r] < cap:
			open.append(r)
	return open


# --- Шахта --------------------------------------------------------------------------------------------------------

func _sortie() -> void:
	if state.avatar.place != GameState.Place.MINE:
		push_error("бот: не вошёл в шахту")
		return
	sorties += 1
	_cell = LiftDrones.mouth(planet)
	var waiting := _open(_need(1)).is_empty() # спустился добыть под следующие шаги: наверх — когда шаг можно сделать
	while _now() < LIMIT and not _home(waiting) and state.avatar.battery > 0:
		if state.backpack_free(planet) == 0:
			if not drop or not _lift_drones() or state.avatar.battery < DROP_BATTERY:
				break
			dropped += state.backpack(planet)
			sim.in_mine.drop()
			_wait(ACTION)
		var types := _wanted()
		if types.is_empty():
			break # на ближайшие шаги хватает
		var path := _path_to_ore(types)
		if path.is_empty() or not _follow(path):
			break
	_follow(_path_up())
	_cell = NONE
	state.avatar.pos.y = -planet.avatar.size.y # вылетел из устья — на базе
	_tick()


# Пора наверх: следующий шаг можно сделать сейчас или руды на него уже хватает.
func _home(waiting: bool) -> bool:
	var c := _check(steps[next])
	if c == Check.READY or c == Check.DONE:
		return true
	return not waiting and c == Check.COST and _open(_need(1)).is_empty()


func _lift_drones() -> bool:
	return state.units.any(func(u: GameState.Unit) -> bool: return planet.units[u.def].type == UnitDef.Type.LIFT)


# По клеткам пути: порода и руда на пути бурятся, руда — в рюкзак. Батарея кончилась — false.
func _follow(path: Array[Vector2i]) -> bool:
	for c in path:
		var i := state.cell(c.x, c.y)
		var block := state.mine[i]
		while state.mine[i] != Block.EMPTY:
			if state.avatar.battery <= 0:
				return false
			sim.in_mine.drill(c)
			_tick()
		if block != Block.ROCK and block != Block.EMPTY:
			avatar_ore += planet.resources[_ore(c, block)].per_block
		var vertical := c.y != _cell.y
		_cell = c
		_wait(1.0 / (planet.avatar.crawl_speed if vertical else planet.avatar.speed))
	return true


# Стоит в клетке на полу, без скорости: шаг физики аватара её не сдвигает, касание подбирает кучи.
func _stand(c: Vector2i) -> void:
	var a := state.avatar
	a.pos = Vector2(c.x + (1 - planet.avatar.size.x) / 2, c.y + 1 - planet.avatar.size.y)
	a.vel = Vector2.ZERO


func _ore(c: Vector2i, block: int) -> int:
	for o in planet.level_at(c.y).ores:
		if o.block == block:
			return planet.resources.find(o.resource)
	return -1


# Дейкстра от клетки аватара (или from): шаг — время хода (вверх-вниз ползком, вбок по полу), твёрдое — плюс бур.
# Первая снятая руда нужного типа — ближайшая по времени. Путь — без стартовой клетки.
func _path_to_ore(types: Array[int], from := NONE) -> Array[Vector2i]:
	if from == NONE:
		from = _cell
	var w := state.width
	var n := state.mine.size()
	_cost.resize(n)
	_cost.fill(INF)
	_from.resize(n)
	var start := state.cell(from.x, from.y)
	_cost[start] = 0
	_heap.clear()
	_push(0, start)
	var rate := state.modified(planet, "avatar", "drill_rate", planet.avatar.drill_rate)
	var pops := 0
	while not _heap.is_empty() and pops < 8 * n: # потолок: каждая клетка встаёт в кучу не больше чем от 4 соседей
		pops += 1
		var top := _pop()
		var i := int(top.y)
		if top.x > _cost[i] + 1e-3: # куча — во float32 Vector2, стоимость — во float64
			continue
		var c := Vector2i(i % w, i / w)
		var block := state.mine[i]
		if i != start and block != Block.EMPTY and types.has(_ore(c, block)):
			return _trace(i, start)
		for side in Miners.SIDES:
			var d: Vector2i = c + side
			if d.x < 0 or d.y < 0 or d.x >= w or d.y >= state.height:
				continue
			var j := state.cell(d.x, d.y)
			var step := 1.0 / (planet.avatar.crawl_speed if side.y != 0 else planet.avatar.speed)
			if state.mine[j] != Block.EMPTY:
				if not sim.in_mine.drillable(d):
					continue
				step += ceili(state.hp[j] / float(planet.avatar.drill_damage)) / rate
			if top.x + step < _cost[j]:
				_cost[j] = top.x + step
				_from[j] = i
				_push(top.x + step, j)
	return []


# Обход пустоты от клетки аватара до устья.
func _path_up() -> Array[Vector2i]:
	var w := state.width
	var n := state.mine.size()
	_from.resize(n)
	_from.fill(-2)
	var start := state.cell(_cell.x, _cell.y)
	_from[start] = -1
	var queue: Array[int] = [start]
	var head := 0
	while head < queue.size() and head < n: # потолок — число клеток
		var i := queue[head]
		head += 1
		var c := Vector2i(i % w, i / w)
		if c.y == 0 and c.x >= planet.mouth_left and c.x < planet.mouth_left + planet.mouth_width:
			return _trace(i, start)
		for side in Miners.SIDES:
			var d: Vector2i = c + side
			if d.x < 0 or d.y < 0 or d.x >= w or d.y >= state.height:
				continue
			var j := state.cell(d.x, d.y)
			if _from[j] == -2 and state.mine[j] == Block.EMPTY:
				_from[j] = i
				queue.append(j)
	push_error("бот: нет пути к устью из %s" % _cell)
	return []


func _trace(i: int, start: int) -> Array[Vector2i]:
	var path: Array[Vector2i] = []
	while i != start:
		path.push_front(Vector2i(i % state.width, i / state.width))
		i = _from[i]
	return path


func _push(cost: float, cell: int) -> void:
	_heap.append(Vector2(cost, cell))
	var k := _heap.size() - 1
	while k > 0 and _heap[(k - 1) / 2].x > _heap[k].x:
		var up := (k - 1) / 2
		var t := _heap[up]
		_heap[up] = _heap[k]
		_heap[k] = t
		k = up


func _pop() -> Vector2:
	var top := _heap[0]
	var last: Vector2 = _heap.pop_back()
	if _heap.is_empty():
		return top
	_heap[0] = last
	var k := 0
	while true:
		var m := k
		for ch in [2 * k + 1, 2 * k + 2]:
			if ch < _heap.size() and _heap[ch].x < _heap[m].x:
				m = ch
		if m == k:
			return top
		var t := _heap[m]
		_heap[m] = _heap[k]
		_heap[k] = t
		k = m
	return top
