## Аватар на базе (GDD §2, §4, §8): идёт к курсору по земле, упирается в площадки зданий и край
## базы, заряжает батарею, у взведённого устья уходит в шахту, упёршись в склад — сдаёт рюкзак: каждый
## ресурс до лимита; взял руду для плавильни — не сдаёт, пока не отошёл. Площадка твёрдая у здания,
## у стройки и с закладки: стоявший на ней уходит свободно, но обратно не войти. Координаты — x, z базы;
## коллизия — квадрат ширины аватара на поверхности.
class_name AvatarOnSurface
extends RefCounted

const TOUCH := 0.01 # касание площадки, м
const EPS := 1e-4 # вплотную с ошибкой округления — ещё не пересечение: иначе шаг вдоль края перебрасывает в угол

var _state: GameState
var _planet: PlanetDef
var _def: AvatarDef
var _half: float # полуширина коллизии
var _area: Rect2 # где может стоять центр аватара: край базы минус полуширина


func _init(state: GameState, planet: PlanetDef) -> void:
	_state = state
	_planet = planet
	_def = planet.avatar
	_half = _half_of(_def)

	# Край базы — прямоугольник вокруг площадок всех участков с запасом.
	var all := _pad(planet.plots[0])
	for plot in planet.plots:
		all = all.merge(_pad(plot))
	_area = all.grow(planet.base_margin - _half)


func tick(intent: AvatarIntent) -> void:
	var a := _state.avatar
	a.battery = minf(_def.battery, a.battery + _def.charge * Simulation.STEP) # зарядка — только на поверхности
	if intent.held:
		var step := (intent.target - a.pos).limit_length(_def.surface_speed * Simulation.STEP)
		_move(0, step.x)
		_move(1, step.y)

	# Устье (GDD §2): ближе зоны — в шахту, но только когда аватар отошёл от него после подъёма.
	var lift := _planet.lift
	var mouth := Vector2(lift.position.x, lift.position.z)
	if a.pos.distance_to(mouth) >= lift.building.stat("mouth_zone", _state.level(_planet, lift)):
		a.armed = true
	elif a.armed:
		AvatarInMine.enter(_state, _planet)
		return

	var storage := _planet.storage
	if _state.level(_planet, storage) > 0 and _pad(storage).intersects(_box(a.pos, _half + TOUCH)):
		if not a.fetched:
			_deposit(int(storage.building.stat("capacity", _state.level(_planet, storage))))
	else:
		a.fetched = false


# Шаг меньше любой площадки, поэтому насквозь не пройти: упёрся — встаёт вплотную.
func _move(axis: int, delta: float) -> void:
	var a := _state.avatar
	var before := _box(a.pos, _half - TOUCH) # вплотную к площадке — ещё не на ней
	a.pos[axis] = clampf(a.pos[axis] + delta, _area.position[axis], _area.end[axis])
	for i in _planet.plots.size():
		var plot := _planet.plots[i]
		if not _solid(i) or plot.building.pad == Vector2.ZERO:
			continue
		var pad := _pad(plot)
		if pad.intersects(_box(a.pos, _half - EPS)) and not pad.intersects(before):
			a.pos[axis] = pad.position[axis] - _half if delta > 0 else pad.end[axis] + _half


func _solid(plot: int) -> bool:
	return _state.plots[plot] > 0 or _state.build[plot] > 0 or _state.laying == plot


## Участок, у которого аватар (GDD §5): упёрся в площадку или стоит на ней; −1 — ни у какого.
static func at(state: GameState, planet: PlanetDef) -> int:
	if state.avatar.place != GameState.Place.SURFACE:
		return -1
	var box := _box(state.avatar.pos, _half_of(planet.avatar) + TOUCH)
	for i in planet.plots.size():
		if planet.plots[i].building.pad != Vector2.ZERO and _pad(planet.plots[i]).intersects(box):
			return i
	return -1


# Каждый ресурс — до лимита склада, не влезшее остаётся в рюкзаке (GDD §4).
func _deposit(capacity: int) -> void:
	var backpack := _state.avatar.backpack
	for r in backpack.size():
		var put := mini(backpack[r], maxi(0, capacity - _state.storage[r]))
		backpack[r] -= put
		_state.storage[r] += put


static func _half_of(def: AvatarDef) -> float:
	return def.size.x * def.surface_scale / 2


static func _box(center: Vector2, r: float) -> Rect2:
	return Rect2(center - Vector2.ONE * r, Vector2.ONE * 2 * r)


static func _pad(plot: Plot) -> Rect2:
	return Rect2(Vector2(plot.position.x, plot.position.z) - plot.building.pad / 2, plot.building.pad)
