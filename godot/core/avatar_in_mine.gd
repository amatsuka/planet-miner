## Аватар в шахте (GDD §8, §9, §16): липнет к полу, стенам и потолку; ввод вдоль поверхности — ползёт,
## в неё — бурит блок, от неё круче угла толчка — отталкивается; наружный угол переползает, как паук.
## Быстрее stick_speed не липнет — скользит и отскакивает. Бур сажает батарею, руда — в рюкзак, лишняя —
## на пол. Вход — в устье, прилипшим к стенке ствола; выход — вылетом из устья на базу. Числа ощущения
## и константы — по прототипу M5.5 (`DEVELOPMENT_PLAN.md`). Коллизия — AABB по сетке, без физики движка.
## Координаты — как у AvatarState.pos в шахте (y вниз); блок (x, y) — квадрат [x, x+1] × [y, y+1].
## За краями сетки по бокам и снизу — непробиваемая стена, к ней липнет; выше поверхности — грунт базы:
## держит, но не липнет, кроме колонок ствола — там устье.
class_name AvatarInMine
extends RefCounted

const Block := DepthLevelDef.Block
const EPS := 1e-4 # касание — ещё не пересечение
const TOUCH := 0.01 # запас досягаемости бура, м
const MAX_STEP := 0.5 # шаг коллизии меньше блока и аватара: насквозь не проскочить
const PROBE := 0.03 # касание грани: зазор не больше, м
const INSET := 0.06 # касание считается без углов аватара: грань под краем — уже кромка, м
const PRESS := 0.04 # прилипший прижимается к грани без зазора, м
const NO_STICK := 0.15 # после толчка не липнет, с
const CEILING_PUSH := 2.0 # толчок от потолка — вниз, м/с
const MAX_FALL := 25.0 # м/с
const SLIDE := Vector2(30, 45) # гашение скольжения вдоль пола и потолка, вдоль стен, м/с²
const BOUNCE_MIN := 2.0 # медленнее о породу не отскакивает, м/с
# Нормали граней — от грани к аватару.
const FLOOR := Vector2i(0, -1)
const CEILING := Vector2i(0, 1)

var _state: GameState
var _planet: PlanetDef
var _def: AvatarDef


func _init(state: GameState, planet: PlanetDef) -> void:
	_state = state
	_planet = planet
	_def = planet.avatar


## Аватар входит в шахту в устье (GDD §2, §8): прилип к левой стенке ствола у поверхности, без ввода стоит.
static func enter(state: GameState, planet: PlanetDef) -> void:
	var a := state.avatar
	a.place = GameState.Place.MINE
	a.pos = Vector2(planet.shaft_left, 0)
	a.vel = Vector2.ZERO
	a.stuck = true
	a.face = Vector2i(1, 0)
	a.crawl = Vector2.ZERO
	a.carry = Vector2.ZERO
	a.no_stick = 0


func tick(intent: AvatarIntent) -> void:
	var a := _state.avatar
	const dt := Simulation.STEP
	var faces := _faces()
	a.no_stick = maxf(0, a.no_stick - dt)
	var bounce := _def.bounce
	var flying := true
	if not faces.is_empty() and a.no_stick <= 0 and (a.stuck or a.vel.length() <= _def.stick_speed):
		a.stuck = true
		bounce = 0
		flying = _stick(faces, intent)
		if flying:
			faces.clear() # толчок: летит с этого тика, без гашения о грань, от которой оттолкнулся
	var dy := _fly(faces, intent) if flying else a.vel.y * dt

	var before := a.pos
	if _move(0, a.vel.x * dt):
		a.vel.x = _bounced(a.vel.x, bounce)
	if _move(1, dy):
		a.vel.y = _bounced(a.vel.y, bounce)
	if a.crawl != Vector2.ZERO and _faces().is_empty():
		_turn_corner(intent, before)

	_pick_up()

	# Вылетел из устья — на базе у оси лифта (GDD §2).
	if a.pos.y + _def.size.y / 2 < 0:
		a.place = GameState.Place.SURFACE
		a.armed = false
		a.pos = Vector2(_planet.lift.position.x, _planet.lift.position.z)
		a.vel = Vector2.ZERO
		a.stuck = false
		a.face = Vector2i.ZERO
		a.crawl = Vector2.ZERO


# Прилип (GDD §8): ввод вдоль поверхности — ползёт, в неё — бурит, от неё круче угла толчка — толчок;
# за наружным углом, пока ввод тот же, ход идёт по новой грани. Толкнулся — true.
func _stick(faces: Array[Vector2i], intent: AvatarIntent) -> bool:
	var a := _state.avatar
	a.vel = Vector2.ZERO
	a.crawl = Vector2.ZERO
	a.face = faces[0]
	var axis := 0 if faces[0].x != 0 else 1
	_move(axis, -faces[0][axis] * PRESS) # прижаться без зазора
	if not intent.held:
		a.carry = Vector2.ZERO
		return false
	var center := a.pos + _def.size / 2
	var d := intent.offset(center)
	if d.length() < _def.dead_zone:
		return false
	var u := d.normalized()
	var v := u
	if a.carry != Vector2.ZERO and _carries(intent, center) \
			and faces.all(func(n: Vector2i) -> bool: return a.carry.dot(Vector2(n)) >= 0):
		v = a.carry
	else:
		a.carry = Vector2.ZERO
		var into := Vector2i(int(signf(u.x)), 0) if absf(u.x) >= absf(u.y) else Vector2i(0, int(signf(u.y)))
		if faces.has(-into):
			var block: Variant = _near(into.x, into.y)
			if block != null:
				_drill(block)
			return false
		var steep := sin(deg_to_rad(_def.jump_angle))
		if faces.all(func(n: Vector2i) -> bool: return u.dot(Vector2(n)) > steep):
			_push_off(faces, u)
			return true
		for n in faces:
			var k := v.dot(Vector2(n))
			if k < 0:
				v -= k * Vector2(n)
		if faces.all(func(n: Vector2i) -> bool: return v.dot(Vector2(n)) > 1e-6):
			# Уходит от всех граней полого — скользит вдоль той, от которой меньше.
			var best := faces[0]
			for n in faces:
				if u.dot(Vector2(n)) < u.dot(Vector2(best)):
					best = n
			var t := Vector2(-best.y, best.x)
			v = t * signf(v.dot(t))
	if v.length() < 1e-6:
		return false
	v = v.normalized()
	a.vel = v * (_def.speed if faces.size() == 1 and faces[0] == FLOOR else _def.crawl_speed)
	for n in faces:
		if absf(v.dot(Vector2(n))) < 1e-6: # грань, вдоль которой ползёт
			a.crawl = v
			a.face = n
			break
	return false


# Толчок (GDD §8): с пола — на высоту прыжка, ввод ведёт вбок; от стены — той же скоростью к курсору;
# от потолка — вниз.
func _push_off(faces: Array[Vector2i], u: Vector2) -> void:
	var a := _state.avatar
	var v := sqrt(2 * _def.gravity * _def.jump_height)
	if faces.has(FLOOR):
		a.vel = Vector2(u.x * _def.speed, -v)
	elif faces.has(CEILING):
		a.vel = Vector2(u.x * _def.crawl_speed, CEILING_PUSH)
	else:
		a.vel = u * v
	a.stuck = false
	a.no_stick = NO_STICK


# Полёт: тяжесть, у грани — скольжение с гашением, ввод рулит вбок до скорости хода. Сдвиг по y за тик —
# трапецией: без гашения и руля это точная парабола, и толчок с пола — ровно на высоту прыжка.
func _fly(faces: Array[Vector2i], intent: AvatarIntent) -> float:
	var a := _state.avatar
	const dt := Simulation.STEP
	a.stuck = false
	a.face = Vector2i.ZERO
	a.crawl = Vector2.ZERO
	a.carry = Vector2.ZERO
	var vy := a.vel.y
	a.vel.y += _def.gravity * dt
	for n in faces:
		if n.y != 0:
			a.vel.x = move_toward(a.vel.x, 0, SLIDE.x * dt)
		else:
			a.vel.y = move_toward(a.vel.y, 0, SLIDE.y * dt)
	var dx := intent.offset(a.pos + _def.size / 2).x
	if absf(dx) > _def.dead_zone:
		var want := signf(dx) * _def.speed
		if a.vel.x * signf(want) < absf(want):
			a.vel.x = move_toward(a.vel.x, want, _def.air_accel * dt)
	a.vel.y = minf(a.vel.y, MAX_FALL)
	return (vy + a.vel.y) / 2 * dt


# Наружный угол (GDD §8): грань под аватаром кончилась — поворот на 90° на соседнюю грань того же блока.
# Ввод тянет прочь от неё или места нет — стоит у кромки: с края не сваливается.
func _turn_corner(intent: AvatarIntent, before: Vector2) -> void:
	var a := _state.avatar
	var n := Vector2(a.face)
	var t := a.crawl
	var w := intent.offset(before + _def.size / 2).normalized()
	var half := func(axis: Vector2) -> float: return absf(axis.x) * _def.size.x / 2 + absf(axis.y) * _def.size.y / 2
	var center := a.pos + _def.size / 2
	# По нормали — на толщину аватара за плоскость грани, по ходу — задним краем к кромке: она на целой клетке.
	var across: float = center.dot(n) - 2 * half.call(n)
	var along: float = roundf(center.dot(t) - half.call(t)) + half.call(t)
	var pos := n * across + t * along - _def.size / 2
	a.vel = Vector2.ZERO
	if w.dot(n) > 0 or _blocked(pos):
		a.pos = before
		return
	a.pos = pos
	if a.carry == Vector2.ZERO:
		a.carry_wish = w
	a.carry = -n


# Держит ли ввод ход за углом: клавиши — то же направление, что на повороте; курсор — ход по новой грани
# ещё ведёт к нему.
func _carries(intent: AvatarIntent, center: Vector2) -> bool:
	var a := _state.avatar
	var w := intent.offset(center).normalized()
	return w.dot(a.carry_wish) > 0.95 if intent.dir != Vector2.ZERO else w.dot(a.carry) > 0


static func _bounced(v: float, e: float) -> float:
	return -v * e if absf(v) > BOUNCE_MIN else 0.0


# Грани, которых аватар касается, — нормалями: пол, потолок, слева, справа.
func _faces() -> Array[Vector2i]:
	var lo := _state.avatar.pos
	var hi := lo + _def.size
	var faces: Array[Vector2i] = []
	if _sticks(Vector2(lo.x + INSET, hi.y), Vector2(hi.x - INSET, hi.y + PROBE)):
		faces.append(FLOOR)
	if _sticks(Vector2(lo.x + INSET, lo.y - PROBE), Vector2(hi.x - INSET, lo.y)):
		faces.append(CEILING)
	if _sticks(Vector2(lo.x - PROBE, lo.y + INSET), Vector2(lo.x, hi.y - INSET)):
		faces.append(Vector2i(1, 0))
	if _sticks(Vector2(hi.x, lo.y + INSET), Vector2(hi.x + PROBE, hi.y - INSET)):
		faces.append(Vector2i(-1, 0))
	return faces


# Есть ли в прямоугольнике твёрдое, к чему липнут: грунт базы выше поверхности держит, но не липнет.
func _sticks(from: Vector2, to: Vector2) -> bool:
	for x in range(_lo(from.x), _hi(to.x) + 1):
		for y in range(maxi(0, _lo(from.y)), _hi(to.y) + 1):
			if _solid(Vector2i(x, y)):
				return true
	return false


# Аватар с углом в pos пересёк бы твёрдое.
func _blocked(pos: Vector2) -> bool:
	for x in range(_lo(pos.x), _hi(pos.x + _def.size.x) + 1):
		for y in range(_lo(pos.y), _hi(pos.y + _def.size.y) + 1):
			if _solid(Vector2i(x, y)):
				return true
	return false


# Твёрдый блок в соседней клетке со стороны (dx, dy), до которого аватар дотягивается: зазор
# не больше «блок минус аватар». Из двух клеток рядом — сначала та, что напротив центра. Нет — null.
func _near(dx: int, dy: int) -> Variant:
	var axis := 0 if dx != 0 else 1
	var across := 1 - axis
	var min_ := _state.avatar.pos
	var max_ := min_ + _def.size
	var reach := Vector2.ONE * (1 + TOUCH) - _def.size
	var cell := Vector2i()
	cell[axis] = floori(max_[axis] + reach[axis] if dx + dy > 0 else min_[axis] - reach[axis])
	cell[across] = floori((min_[across] + max_[across]) / 2)
	if _solid(cell):
		return cell
	for c in range(_lo(min_[across]), _hi(max_[across]) + 1):
		cell[across] = c
		if _solid(cell):
			return cell
	return null


# Удары по 1/drill_rate с: первый — через интервал после начала, как время на блок в GDD §9.
# Дробный прогресс удара копится на цели и сбрасывается, только когда цель сменилась.
func _drill(c: Vector2i) -> void:
	var a := _state.avatar
	if a.battery <= 0 or not _drillable(c):
		return
	a.battery = maxf(0, a.battery - _def.drill_drain * Simulation.STEP)
	if c != a.drill:
		a.drill = c
		a.drill_ticks = 0
	var hits := _hits(a.drill_ticks)
	a.drill_ticks += 1
	if _hits(a.drill_ticks) > hits:
		var i := _state.cell(c.x, c.y)
		_state.hp[i] -= _def.drill_damage
		if _state.hp[i] <= 0:
			_break(c)


func _hits(ticks: int) -> int:
	return int(ticks * _state.modified(_planet, "avatar", "drill_rate", _def.drill_rate) / Simulation.RATE)


# Глубже уровня под дном ствола не бурится по всей ширине шахты (GDD §9); бур слабее породы уровня — тоже.
func _drillable(c: Vector2i) -> bool:
	return _in_mine(c) and _state.mine[_state.cell(c.x, c.y)] != Block.EMPTY and c.y < _state.drill_depth(_planet) \
		and _planet.level_at(c.y).hardness <= _state.drill_hardness(_planet)


# Руда — в рюкзак, что не влезло — на пол под блоком; порода ресурсов не даёт (GDD §8, §9).
func _break(c: Vector2i) -> void:
	var i := _state.cell(c.x, c.y)
	var block := _state.mine[i]
	_state.mine[i] = Block.EMPTY
	_state.hp[i] = 0
	if block != Block.ROCK:
		var resource: ResourceDef = _planet.level_at(c.y).ores.filter(func(o: OreDef) -> bool: return o.block == block)[0].resource
		var r := _planet.resources.find(resource)
		var take := mini(resource.per_block, _state.backpack_free(_planet))
		_state.avatar.backpack[r] += take
		if take < resource.per_block:
			_state.piles.append(GameState.Pile.new(c, r, resource.per_block - take))
	_state.drop_piles()


# Руда на полу — в рюкзак касанием, сколько влезет.
func _pick_up() -> void:
	var min_ := _state.avatar.pos
	var max_ := min_ + _def.size
	for i in range(_state.piles.size() - 1, -1, -1):
		var p := _state.piles[i]
		var take := mini(p.amount, _state.backpack_free(_planet))
		if take == 0 or p.cell.x < _lo(min_.x) or p.cell.x > _hi(max_.x) or p.cell.y < _lo(min_.y) or p.cell.y > _hi(max_.y):
			continue
		_state.avatar.backpack[p.resource] += take
		p.amount -= take
		if p.amount == 0:
			_state.piles.remove_at(i)


# Сдвиг по оси шагами меньше блока; упёрся — встаёт вплотную. За шаг пересечься можно только
# с одним новым рядом клеток, поэтому любой найденный твёрдый блок — тот, в который упёрся.
func _move(axis: int, delta: float) -> bool:
	var a := _state.avatar
	var steps := ceili(absf(delta) / MAX_STEP)
	for i in steps:
		a.pos[axis] += delta / steps
		var min_ := a.pos
		var max_ := min_ + _def.size
		for x in range(_lo(min_.x), _hi(max_.x) + 1):
			for y in range(_lo(min_.y), _hi(max_.y) + 1):
				var c := Vector2i(x, y)
				if not _solid(c):
					continue
				a.pos[axis] = c[axis] - _def.size[axis] if delta > 0 else c[axis] + 1
				return true
	return false


func _in_mine(c: Vector2i) -> bool:
	return c.x >= 0 and c.y >= 0 and c.x < _state.width and c.y < _state.height


# Выше поверхности — грунт базы, кроме колонок ствола: устье открыто вверх.
func _solid(c: Vector2i) -> bool:
	if c.y < 0:
		return c.x < _planet.shaft_left or c.x >= _planet.shaft_left + _planet.shaft_width
	return not _in_mine(c) or _state.mine[_state.cell(c.x, c.y)] != Block.EMPTY


# Клетки, которые задевает отрезок [from, to]: касание краем не в счёт.
static func _lo(from: float) -> int:
	return floori(from + EPS)


static func _hi(to: float) -> int:
	return floori(to - EPS)
