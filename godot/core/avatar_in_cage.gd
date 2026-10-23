## Аватар в клети лифта (GDD §5, §8): курсор выше или ниже круче угла прыжка — клеть едет,
## отпустил — доезжает до ближайшей станции по ходу. На станции клеть заряжает батарею, курсор
## вбок — выход в проём станции; подъём до верхней станции — выход на базу у оси лифта.
class_name AvatarInCage
extends RefCounted

var _state: GameState
var _planet: PlanetDef


func _init(state: GameState, planet: PlanetDef) -> void:
	_state = state
	_planet = planet


## Аватар садится в клеть на глубине пола depth, м: клеть уже там и доезжает до ближайшей станции.
static func board(state: GameState, planet: PlanetDef, depth: float) -> void:
	var a := state.avatar
	var step := _lift(state, planet, "station_step")
	a.place = GameState.Place.CAGE
	a.cage = clampf(depth, 0, state.shaft_depth(planet))
	a.cage_dir = int(signf(roundf(a.cage / step) * step - a.cage))
	a.vel = Vector2.ZERO
	a.push = 0
	_seat(state, planet)


func tick(intent: AvatarIntent) -> void:
	var a := _state.avatar
	var def := _planet.avatar
	var aim := intent.aim(a.pos + def.size / 2, def)
	var side := aim.x
	var vertical := aim.y

	if vertical != 0:
		a.cage_dir = vertical
	if a.cage_dir != 0:
		# Держит — до края ствола; отпустил — до ближайшей станции по ходу.
		var step := _lift(_state, _planet, "station_step")
		var stop := 0.0 if vertical < 0 else float(_state.shaft_depth(_planet)) if vertical > 0 \
			else (floorf(a.cage / step) if a.cage_dir < 0 else ceilf(a.cage / step)) * step
		var speed := _lift(_state, _planet, "cage_speed") * Power.of(_state, _planet).other_k # GDD §4
		a.cage = move_toward(a.cage, stop, speed * Simulation.STEP)
		if a.cage == 0 and a.cage_dir < 0:
			a.place = GameState.Place.SURFACE
			a.cage_dir = 0
			a.armed = false
			a.pos = Vector2(_planet.lift.position.x, _planet.lift.position.z)
			return
		if vertical == 0 and a.cage == stop:
			a.cage_dir = 0
	elif side != 0 and a.cage > 0: # у верхней станции проёма нет — выход только наверх
		a.place = GameState.Place.MINE
		var left := _planet.shaft_left
		a.pos = Vector2(left - def.size.x if side < 0 else left + _planet.shaft_width, a.cage - def.size.y)
		a.vel = Vector2.ZERO
		a.wall = 0
		return
	else:
		a.battery = minf(def.battery, a.battery + _lift(_state, _planet, "charge") * Simulation.STEP)

	_seat(_state, _planet)


# Аватар стоит на полу клети по оси ствола.
static func _seat(state: GameState, planet: PlanetDef) -> void:
	var size := planet.avatar.size
	state.avatar.pos = Vector2(planet.shaft_left + (planet.shaft_width - size.x) / 2, state.avatar.cage - size.y)


static func _lift(state: GameState, planet: PlanetDef, stat: String) -> float:
	return planet.lift.building.stat(stat, state.level(planet, planet.lift))
