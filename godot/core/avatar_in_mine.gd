## Аватар в шахте (GDD §8, §9, §16): липнет к полу, стенам и потолку; ввод вдоль поверхности — ползёт,
## в неё — бурит блок, от неё круче угла толчка — отталкивается; наружный угол переползает, как паук.
## Быстрее stick_speed не липнет — скользит и отскакивает. Бур сажает батарею, руда — в рюкзак, лишняя —
## на пол. Вход — в устье: падает в приямок и прилипает; выход — вылетом из устья на базу. Числа ощущения
## и константы — по прототипу M5.5 (`DEVELOPMENT_PLAN.md`). Коллизия — AABB по сетке, без физики движка.
## Координаты — как у AvatarState.pos в шахте (y вниз); блок (x, y) — квадрат [x, x+1] × [y, y+1].
## За краями сетки по бокам и снизу — непробиваемая стена, к ней липнет; выше поверхности — грунт базы:
## держит, но не липнет, кроме колонок устья — там открыто.
## Крюки: держишь кнопку — крюк летит к курсору дугой и цепляется за первый блок на пути (стену за краями
## тоже, выше поверхности — промах), аватар висит маятником на тросе-пружине; отпустил — отцепился, скорость
## сохраняется, к первой поверхности прилипает на любой скорости.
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
const HOOK_STOP := 5.0 # крюк медленнее гаснет — промах, м/с
const HOOK_LIFE := 2.0 # крюк летит не дольше, с
const HOOK_SUBSTEPS := 2 # полёт крюка — 100 Гц: на 50 Гц дальность расходилась с прототипом (120 Гц) до 0.38 м
const HOOK_RETURN := 1.5 # отцепленный возвращается быстрее вылета во столько раз
const HOOK_REACH := 0.2 # вернувшийся ближе к центру — убран, м
const ROPE := Vector2(0.8, 16) # трос не короче и не длиннее, м
const REEL_KEYS := 6.0 # W/S — трос м/с × reel_gain
const REEL_CLICK := 0.6 # колесо — трос м за щелчок × reel_gain
const SWING_REACH := 2.0 # курсор дальше по x — раскачка в полную силу, м
const ROPE_SLIDE := 8.0 # на тросе — гашение скольжения о поверхность, м/с²
const AIM_MIN := 0.05 # курсор ближе к центру — крюк не стреляет, м
const RAY_CELLS := 256 # потолок шагов луча: за тик крюк пролетает меньше метра
# Нормали граней — от грани к аватару.
const FLOOR := Vector2i(0, -1)
const CEILING := Vector2i(0, 1)
const Stage := GameState.Hook.Stage

enum Flight { FLY, HIT, MISS }

var _state: GameState
var _planet: PlanetDef
var _def: AvatarDef
var _held: Array[bool] = [false, false] # кнопки крюков на прошлом тике


## Выстрел крюка: направление, путь крюка по тикам до зацепа или промаха, зацепится ли.
class Shot:
	var dir: Vector2
	var path := PackedVector2Array()
	var hit: bool


func _init(state: GameState, planet: PlanetDef) -> void:
	_state = state
	_planet = planet
	_def = planet.avatar


## Аватар входит в шахту в устье (GDD §2, §8): падает в приямок по центру устья и прилипает к первой
## поверхности, без ввода стоит.
static func enter(state: GameState, planet: PlanetDef) -> void:
	var a := state.avatar
	a.place = GameState.Place.MINE
	a.pos = Vector2(planet.mouth_left + (planet.mouth_width - planet.avatar.size.x) / 2, 0)
	a.vel = Vector2.ZERO
	a.stuck = false
	a.face = Vector2i.ZERO
	a.crawl = Vector2.ZERO
	a.carry = Vector2.ZERO
	a.no_stick = 0
	a.hooks.clear()
	a.grab = true


func tick(intent: AvatarIntent) -> void:
	var a := _state.avatar
	const dt := Simulation.STEP
	_buttons(intent)
	_reel(intent)
	_update_hooks()
	var faces := _faces()
	a.no_stick = maxf(0, a.no_stick - dt)
	var bounce := _def.bounce
	var hanging := a.hooks.any(func(h: GameState.Hook) -> bool: return h.stage == Stage.ON)
	var flying := not hanging
	if not hanging and not faces.is_empty() and a.no_stick <= 0 \
			and (a.stuck or a.grab or a.vel.length() <= _def.stick_speed):
		a.stuck = true
		a.grab = false
		bounce = 0
		flying = _stick(faces, intent)
		if flying:
			faces.clear() # толчок: летит с этого тика, без гашения о грань, от которой оттолкнулся
	if hanging:
		_hang(faces, intent)
	var dy := _fly(faces, intent) if flying else a.vel.y * dt

	var before := a.pos
	if _move(0, a.vel.x * dt):
		a.vel.x = _bounced(a.vel.x, bounce)
	if _move(1, dy):
		a.vel.y = _bounced(a.vel.y, bounce)
	if a.crawl != Vector2.ZERO and _faces().is_empty():
		_turn_corner(intent, before)

	_pick_up()

	if a.pos.y + _def.size.y / 2 < 0:
		leave(_state, _planet)


## Вылетел из устья или возродился — на базе у устья (GDD §2, §8).
static func leave(state: GameState, planet: PlanetDef) -> void:
	var a := state.avatar
	a.place = GameState.Place.SURFACE
	a.armed = false
	a.pos = Vector2(planet.mouth.x, planet.mouth.z)
	a.vel = Vector2.ZERO
	a.stuck = false
	a.face = Vector2i.ZERO
	a.crawl = Vector2.ZERO
	a.hooks.clear()
	a.grab = false


## Выстрел крюка кнопкой button к точке target (GDD §8): 0.5 ед. батареи, меньше — не стреляет; крюков
## больше, чем можно, — лишний отцепляет самый старый.
func fire(target: Vector2, button: int) -> void:
	var a := _state.avatar
	var shot := aim(target)
	if shot == null or a.battery < _def.hook_drain:
		return
	a.battery -= _def.hook_drain
	var h := GameState.Hook.new()
	h.button = button
	h.pos = _center()
	h.vel = shot.dir * _def.hook_speed
	a.hooks.append(h)
	var live := a.hooks.filter(func(k: GameState.Hook) -> bool: return k.stage != Stage.BACK)
	for i in live.size() - _hook_limit():
		live[i].stage = Stage.BACK


## Куда полетит крюк к точке target (GDD §8): дуга мимо породы — ближайший угол в конусе ±hook_assist° (шаг 1°),
## при котором цепляется, иначе прямо к точке. Точка у самого центра — null.
func aim(target: Vector2) -> Shot:
	var to := target - _center()
	if to.length() < AIM_MIN:
		return null
	var direct: Shot = null
	for n in int(2 * _def.hook_assist) + 1:
		# 0°, 1° против часовой на экране, 1° по часовой, 2°… — как в прототипе; y вниз — против часовой угол меньше.
		var shot := predict(Vector2.from_angle(to.angle() + deg_to_rad(ceili(n / 2.0) * (-1 if n % 2 == 1 else 1))))
		if shot.hit:
			return shot
		if direct == null:
			direct = shot
	return direct


## Путь крюка, выпущенного сейчас из центра аватара по направлению dir.
func predict(dir: Vector2) -> Shot:
	var h := GameState.Hook.new()
	h.pos = _center()
	h.vel = dir * _def.hook_speed
	var shot := Shot.new()
	shot.dir = dir
	for i in roundi(HOOK_LIFE * Simulation.RATE) + 1:
		var flight := _fly_hook(h)
		shot.path.append(h.pos)
		if flight != Flight.FLY:
			shot.hit = flight == Flight.HIT
			break
	return shot


# Кнопки крюков (GDD §8): нажал левую — крюк к курсору; пока висит на левой и крюков два — правая выпускает
# второй; отпустил — крюки этой кнопки отцепились.
func _buttons(intent: AvatarIntent) -> void:
	var a := _state.avatar
	var held: Array[bool] = [intent.hook, intent.second]
	for b in 2:
		if held[b] and not _held[b] and (b == 0 or _hook_limit() >= 2
				and a.hooks.any(func(h: GameState.Hook) -> bool: return h.button == 0 and h.stage == Stage.ON)):
			fire(intent.target, b)
		elif _held[b] and not held[b]:
			for h in a.hooks:
				if h.button == b and h.stage != Stage.BACK:
					h.stage = Stage.BACK
					a.grab = true
	_held = held


func _hook_limit() -> int:
	return int(_state.modified(_planet, "avatar", "hooks", _def.hooks))


# Трос колесом и W/S (GDD §8): меняется длина покоя пружины. Колесо гасится — щелчок применён.
func _reel(intent: AvatarIntent) -> void:
	var change := (intent.reel * REEL_CLICK + intent.dir.y * REEL_KEYS * Simulation.STEP) * _def.reel_gain
	intent.reel = 0
	for h in _state.avatar.hooks:
		if h.stage == Stage.ON:
			h.rope = clampf(h.rope + change, ROPE.x, ROPE.y)


# Крюки за тик: летящий зацепился — трос короче расстояния, сразу тянет; промахнулся — возвращается;
# блок под крюком разбит — отцепился; вернувшийся убран.
func _update_hooks() -> void:
	var a := _state.avatar
	var center := _center()
	for i in range(a.hooks.size() - 1, -1, -1):
		var h := a.hooks[i]
		match h.stage:
			Stage.FLY:
				var flight := _fly_hook(h)
				if flight == Flight.HIT:
					h.stage = Stage.ON
					h.rope = maxf(ROPE.x, h.pos.distance_to(center) * _def.rope_rest)
				elif flight == Flight.MISS:
					h.stage = Stage.BACK
			Stage.ON:
				if not _holds(h.cell):
					h.stage = Stage.BACK
			Stage.BACK:
				var to := center - h.pos
				var step := _def.hook_speed * HOOK_RETURN * Simulation.STEP
				if to.length() <= step + HOOK_REACH:
					a.hooks.remove_at(i)
				else:
					h.pos += to.normalized() * step


# Полёт крюка за тик: скорость угасает, тяжесть гнёт путь в дугу; цепляется за первый блок на пути.
func _fly_hook(h: GameState.Hook) -> Flight:
	const dt := Simulation.STEP / HOOK_SUBSTEPS
	for i in HOOK_SUBSTEPS:
		h.vel.y += _def.hook_gravity * dt
		h.vel *= exp(-_def.hook_drag * dt)
		h.age += dt
		var speed := h.vel.length()
		if speed < HOOK_STOP or h.age > HOOK_LIFE:
			return Flight.MISS
		var hit: Variant = _ray(h.pos, h.vel / speed, speed * dt)
		if hit != null:
			h.pos = hit[0]
			h.cell = hit[1]
			return Flight.HIT
		h.pos += h.vel * dt
		if h.pos.y < 0:
			return Flight.MISS
	return Flight.FLY


# Луч по сетке до первого блока, за который цепляется крюк (DDA): [точка, блок]; дальше max_d или выше
# поверхности — null.
func _ray(from: Vector2, u: Vector2, max_d: float) -> Variant:
	var c := Vector2i(floori(from.x), floori(from.y))
	var step := Vector2i(1 if u.x > 0 else -1, 1 if u.y > 0 else -1)
	var span := Vector2(absf(1 / u.x) if u.x != 0 else INF, absf(1 / u.y) if u.y != 0 else INF)
	var next := Vector2(
		(c.x + 1 - from.x) * span.x if u.x > 0 else (from.x - c.x) * span.x if u.x < 0 else INF,
		(c.y + 1 - from.y) * span.y if u.y > 0 else (from.y - c.y) * span.y if u.y < 0 else INF)
	for i in RAY_CELLS:
		var axis := 0 if next.x < next.y else 1
		var d := next[axis]
		next[axis] += span[axis]
		c[axis] += step[axis]
		if d > max_d or c.y < 0:
			return null
		if _holds(c):
			return [from + u * d, c]
	return null


# Крюк цепляется: в сетке — за непустой блок, за краями по бокам и снизу — за стену; выше поверхности — нет.
func _holds(c: Vector2i) -> bool:
	return c.y >= 0 and (not _in_mine(c) or _state.mine[_state.cell(c.x, c.y)] != Block.EMPTY)


# На тросе (GDD §8): маятник на пружине — тянет только натянутый трос, курсор и A/D раскачивают; не липнет,
# у поверхности скольжение гасится.
func _hang(faces: Array[Vector2i], intent: AvatarIntent) -> void:
	var a := _state.avatar
	const dt := Simulation.STEP
	a.stuck = false
	a.face = Vector2i.ZERO
	a.crawl = Vector2.ZERO
	a.carry = Vector2.ZERO
	var center := _center()
	var acc := Vector2(_def.swing_accel * clampf(intent.pull(center).x / SWING_REACH, -1, 1), _def.gravity)
	for h in a.hooks:
		var d := h.pos - center
		if h.stage != Stage.ON or d.length() <= h.rope or d.length() < 1e-6:
			continue
		var u := d.normalized()
		acc += u * maxf(0, _def.rope_stiffness * (d.length() - h.rope) - _def.rope_damping * a.vel.dot(u))
	a.vel += acc * dt
	if faces.has(FLOOR) or faces.has(CEILING):
		a.vel.x = move_toward(a.vel.x, 0, ROPE_SLIDE * dt)
	if faces.has(Vector2i(1, 0)) or faces.has(Vector2i(-1, 0)):
		a.vel.y = move_toward(a.vel.y, 0, ROPE_SLIDE * dt)
	a.vel = a.vel.limit_length(_def.rope_max_speed)


func _center() -> Vector2:
	return _state.avatar.pos + _def.size / 2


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
				drill(block)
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


## Бур по блоку c на один тик: удары по 1/drill_rate с, первый — через интервал после начала, как время на блок
## в GDD §9. Дробный прогресс удара копится на цели и сбрасывается, только когда цель сменилась. Бот экономики
## бурит им напрямую, без ввода.
func drill(c: Vector2i) -> void:
	var a := _state.avatar
	if a.battery <= 0 or not drillable(c):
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


## Глубже того, что берёт бур, не бурится по всей ширине шахты (GDD §9); бур слабее породы уровня — тоже.
func drillable(c: Vector2i) -> bool:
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


## Выброс (GDD §8): весь рюкзак — кучей под аватаром, она падает до пола; свою кучу аватар не подбирает,
## её поднимают подъёмные дроны, без них — ждёт. Только в шахте.
func drop() -> void:
	var a := _state.avatar
	if a.place != GameState.Place.MINE:
		return
	var c := Vector2i(_center().floor())
	for r in a.backpack.size():
		if a.backpack[r] > 0:
			_state.piles.append(GameState.Pile.new(c, r, a.backpack[r], true))
			a.backpack[r] = 0
	_state.drop_piles()


# Руда на полу — в рюкзак касанием, сколько влезет; свою выброшенную — нет.
func _pick_up() -> void:
	var min_ := _state.avatar.pos
	var max_ := min_ + _def.size
	for i in range(_state.piles.size() - 1, -1, -1):
		var p := _state.piles[i]
		var take := mini(p.amount, _state.backpack_free(_planet))
		if take == 0 or p.dropped or p.cell.x < _lo(min_.x) or p.cell.x > _hi(max_.x) or p.cell.y < _lo(min_.y) or p.cell.y > _hi(max_.y):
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


# Выше поверхности — грунт базы, кроме колонок устья: оно открыто вверх.
func _solid(c: Vector2i) -> bool:
	if c.y < 0:
		return c.x < _planet.mouth_left or c.x >= _planet.mouth_left + _planet.mouth_width
	return not _in_mine(c) or _state.mine[_state.cell(c.x, c.y)] != Block.EMPTY


# Клетки, которые задевает отрезок [from, to]: касание краем не в счёт.
static func _lo(from: float) -> int:
	return floori(from + EPS)


static func _hi(to: float) -> int:
	return floori(to - EPS)
