## Бой аватара (GDD §8): HP и броня, смерть и возрождение, бластер — автоогонь по ближайшему врагу в дальности,
## если между ними нет породы (решение 26.10.2026). Лечение — на базе, в AvatarOnSurface.
class_name AvatarCombat
extends RefCounted

var _state: GameState
var _planet: PlanetDef
var _def: AvatarDef


func _init(state: GameState, planet: PlanetDef) -> void:
	_state = state
	_planet = planet
	_def = planet.avatar


func tick() -> void:
	_expire()
	var a := _state.avatar
	const dt := Simulation.STEP
	if a.respawn > 0:
		a.respawn -= dt
		if a.respawn <= 0:
			a.respawn = 0
			a.hp = _state.max_hp(_planet)
			AvatarInMine.leave(_state, _planet)
		return
	a.reload = maxf(0, a.reload - dt)
	if a.place != GameState.Place.MINE or a.reload > 0 or a.battery < _def.shot_drain:
		return
	var target := _target()
	if not target:
		return
	target.hp -= _state.modified(_planet, "avatar", "blaster_damage", _def.blaster_damage)
	target.hit_tick = _state.tick
	a.battery -= _def.shot_drain
	a.reload = 1 / _state.modified(_planet, "avatar", "blaster_rate", _def.blaster_rate)
	a.shot = target.pos + _planet.enemies[target.def].size / 2
	a.shot_tick = _state.tick


## Урон аватару: броня гасит свою долю; HP 0 — смерть (GDD §8): рюкзак кучей на месте на death_pile с,
## через respawn с — на базе у устья.
func hurt(damage: float) -> void:
	var a := _state.avatar
	if a.respawn > 0:
		return
	a.hp -= damage * (1 - _state.modified(_planet, "avatar", "armor", _def.armor))
	if a.hp > 0:
		return
	a.hp = 0
	a.respawn = _def.respawn
	a.vel = Vector2.ZERO
	a.hooks.clear()
	var c := Vector2i((a.pos + _def.size / 2).floor())
	for r in a.backpack.size():
		if a.backpack[r] > 0:
			var pile := GameState.Pile.new(c, r, a.backpack[r])
			pile.expires = _state.tick + roundi(_def.death_pile * Simulation.RATE)
			_state.piles.append(pile)
			a.backpack[r] = 0
	_state.drop_piles()


# Ближайший живой враг в дальности бластера, до которого луч не упирается в породу.
func _target() -> GameState.Enemy:
	var from := _state.avatar.pos + _def.size / 2
	var reach := _state.modified(_planet, "avatar", "blaster_range", _def.blaster_range)
	var best: GameState.Enemy = null
	for e in _state.enemies:
		var at := e.pos + _planet.enemies[e.def].size / 2
		var d := from.distance_to(at)
		if e.hp > 0 and d <= reach and _state.sees(from, at):
			best = e
			reach = d
	return best


# Рюкзак погибшего лежит до срока.
func _expire() -> void:
	for i in range(_state.piles.size() - 1, -1, -1):
		if _state.piles[i].expires > 0 and _state.piles[i].expires <= _state.tick:
			_state.piles.remove_at(i)
