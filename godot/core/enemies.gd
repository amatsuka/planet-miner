## Враги подземелья (GDD §10): около аватара в шахте их не больше лимита уровня, недостающий появляется раз
## в spawn_interval из темноты за кадром — в пустой клетке на полу; жук идёт по полу к цели в радиусе поведения
## и бьёт вплотную; убитый — добыча кучей на пол под ним. Враги не бурят (решение 26.10.2026).
class_name Enemies
extends RefCounted

const Block := DepthLevelDef.Block
const EPS := 1e-4 # касание — ещё не пересечение
const MAX_STEP := 0.5 # шаг коллизии меньше блока: насквозь не проскочить
const MAX_FALL := 25.0 # м/с, как у аватара
const REACH := 0.1 # бьёт, дотянувшись на столько, м

var _state: GameState
var _planet: PlanetDef
var _combat: AvatarCombat


func _init(state: GameState, planet: PlanetDef, combat: AvatarCombat) -> void:
	_state = state
	_planet = planet
	_combat = combat


func tick() -> void:
	var a := _state.avatar
	var here := a.place == GameState.Place.MINE and a.respawn <= 0
	var body := Rect2(a.pos, _planet.avatar.size)
	if here:
		_spawn(body.get_center())
	for i in range(_state.enemies.size() - 1, -1, -1):
		var e := _state.enemies[i]
		var def := _planet.enemies[e.def]
		if e.hp <= 0:
			_die(i)
			continue
		var near := here and _center(e).distance_to(body.get_center()) <= def.aggro
		_walk(e, def, body.get_center().x if near else NAN)
		e.cooldown = maxf(0, e.cooldown - Simulation.STEP)
		if here and e.cooldown < Simulation.STEP / 2 and Rect2(e.pos, def.size).grow(REACH).intersects(body):
			_combat.hurt(def.damage * e.scale)
			e.cooldown = def.interval


# Недостающий около аватара — раз в spawn_interval его уровня, в пустой клетке на полу в enemy_radius
# и дальше enemy_hidden по вертикали; тип — случайный из врагов уровня этой клетки.
func _spawn(center: Vector2) -> void:
	var level := _planet.level_at(clampi(floori(center.y), 0, _state.height - 1))
	var radius := _planet.enemy_radius
	var near := 0
	for e in _state.enemies:
		if _center(e).distance_to(center) <= radius:
			near += 1
	if near >= level.enemy_cap:
		_state.spawn_wait = 0
		return
	_state.spawn_wait += Simulation.STEP
	if _state.spawn_wait < level.spawn_interval:
		return
	_state.spawn_wait = 0
	var cells: Array[Vector2i] = []
	for y in range(maxi(0, floori(center.y - radius)), mini(_state.height, ceili(center.y + radius))):
		if absf(y + 0.5 - center.y) <= _planet.enemy_hidden or _planet.level_at(y).enemies.is_empty():
			continue
		for x in _state.width:
			var c := Vector2i(x, y)
			if not _solid(c) and _solid(c + Vector2i.DOWN) and (Vector2(c) + Vector2.ONE / 2).distance_to(center) <= radius:
				cells.append(c)
	if cells.is_empty():
		return
	var c := cells[_state.rng.randi_range(0, cells.size() - 1)]
	var at := _planet.level_at(c.y)
	var def := at.enemies[_state.rng.randi_range(0, at.enemies.size() - 1)]
	var e := GameState.Enemy.new()
	e.def = _planet.enemies.find(def)
	e.scale = _planet.enemy_scale_at(def, at)
	e.hp = def.hp * e.scale
	e.pos = Vector2(c.x + (1 - def.size.x) / 2, c.y + 1 - def.size.y)
	_state.enemies.append(e)


# Жук: тяжесть, по полу — к x цели, не перешагивая её; цели нет (NAN) — стоит. На стены не лезет.
func _walk(e: GameState.Enemy, def: EnemyDef, target: float) -> void:
	const dt := Simulation.STEP
	e.vel.y = minf(e.vel.y + _planet.avatar.gravity * dt, MAX_FALL) # тяжесть шахты одна — в AvatarDef
	var on_floor := _move(e, def.size, 1, e.vel.y * dt)
	if on_floor:
		e.vel.y = 0
	var dx := 0.0 if is_nan(target) or not on_floor else target - _center(e).x
	e.vel.x = signf(dx) * minf(def.speed, absf(dx) / dt)
	_move(e, def.size, 0, e.vel.x * dt)


func _die(i: int) -> void:
	var e := _state.enemies[i]
	var def := _planet.enemies[e.def]
	var amount := _state.rng.randi_range(def.loot_min, def.loot_max)
	_state.piles.append(GameState.Pile.new(Vector2i(_center(e).floor()), _planet.resources.find(def.loot), amount))
	_state.drop_piles()
	_state.enemies.remove_at(i)


func _center(e: GameState.Enemy) -> Vector2:
	return e.pos + _planet.enemies[e.def].size / 2


# Сдвиг по оси шагами меньше блока; упёрся — встаёт вплотную (как AvatarInMine._move).
func _move(e: GameState.Enemy, size: Vector2, axis: int, delta: float) -> bool:
	var steps := ceili(absf(delta) / MAX_STEP)
	for i in steps:
		e.pos[axis] += delta / steps
		for x in range(floori(e.pos.x + EPS), floori(e.pos.x + size.x - EPS) + 1):
			for y in range(floori(e.pos.y + EPS), floori(e.pos.y + size.y - EPS) + 1):
				var c := Vector2i(x, y)
				if _solid(c):
					e.pos[axis] = c[axis] - size[axis] if delta > 0 else c[axis] + 1
					return true
	return false


# Вне сетки — стена: враги из шахты не выходят.
func _solid(c: Vector2i) -> bool:
	return c.x < 0 or c.y < 0 or c.x >= _state.width or c.y >= _state.height or _state.mine[_state.cell(c.x, c.y)] != Block.EMPTY
