## Аватар в шахте (GDD §8, §9, §16): идёт к курсору, прыгает, отскакивает от стен ёлочкой, бурит
## блок, в который упёрлось движение, сажает батарею, кладёт руду в рюкзак, а лишнюю роняет
## на пол; зашёл в ствол — садится в клеть. Коллизия — AABB по сетке, без физики движка. Координаты —
## как у AvatarState.pos в шахте; блок (x, y) — квадрат [x, x+1] × [y, y+1], за краями сетки —
## непробиваемая стена.
class_name AvatarInMine
extends RefCounted

const Block := DepthLevelDef.Block
const EPS := 1e-4 # касание — ещё не пересечение
const TOUCH := 0.01 # запас досягаемости бура и стены, м
const MAX_STEP := 0.5 # шаг коллизии меньше блока и аватара: насквозь не проскочить

var _state: GameState
var _planet: PlanetDef
var _def: AvatarDef


func _init(state: GameState, planet: PlanetDef) -> void:
	_state = state
	_planet = planet
	_def = planet.avatar


func tick(intent: AvatarIntent) -> void:
	var a := _state.avatar
	const dt := Simulation.STEP
	var aim := intent.aim(a.pos + _def.size / 2, _def)
	var side := aim.x
	var vertical := aim.y

	# Бур — в блок, в который упёрлось движение к курсору: вбок, вверх или вниз.
	var dx := side if vertical == 0 else 0
	var block: Variant = _near(dx, vertical) if dx != 0 or vertical != 0 else null
	if block != null:
		_drill(block)

	# Прыжок с земли; на спаде у стены — отскок ёлочкой: от стены, от которой не отскакивал
	# с последней земли, сначала от той, что дальше от курсора.
	if vertical < 0 and block == null:
		var jump := sqrt(2 * _def.gravity * _def.jump_height)
		if a.grounded:
			a.vel.y = -jump
		elif a.vel.y > 0:
			var s := 1 if side < 0 else -1
			for i in 2:
				if s != a.wall and _near(s, 0) != null:
					a.vel.y = -jump
					a.wall = s
					a.push = _def.wall_push
					break
				s = -s

	a.vel.x = -a.wall * _def.speed if a.push > 0 else side * _def.speed
	a.push = maxf(0, a.push - dt)

	var dy := a.vel.y * dt + _def.gravity * dt * dt / 2 # точная парабола: высота прыжка без ошибки шага
	a.vel.y += _def.gravity * dt
	_move(0, a.vel.x * dt)
	var hit := _move(1, dy)
	if hit:
		a.vel.y = 0
	a.grounded = hit and dy > 0
	if a.grounded:
		a.wall = 0

	_pick_up()

	# Зашёл в ствол — уже в клети на этой глубине (GDD §5): в ствол не упасть.
	var left := _planet.shaft_left
	if _hi(a.pos.x + _def.size.x) >= left and _lo(a.pos.x) < left + _planet.shaft_width \
			and _lo(a.pos.y) < _state.shaft_depth(_planet):
		AvatarInCage.board(_state, _planet, a.pos.y + _def.size.y)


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


func _solid(c: Vector2i) -> bool:
	return not _in_mine(c) or _state.mine[_state.cell(c.x, c.y)] != Block.EMPTY


# Клетки, которые задевает отрезок [from, to]: касание краем не в счёт.
static func _lo(from: float) -> int:
	return floori(from + EPS)


static func _hi(to: float) -> int:
	return floori(to - EPS)
