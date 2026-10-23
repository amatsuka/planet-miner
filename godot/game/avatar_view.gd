## Аватар-примитив в обоих мирах (GDD §8): куб коллизии, на поверхности крупнее в surface_scale.
## На переходе масштаб едет вместе с поворотом, на наезде аватар доходит до клети. Корень — низ по центру.
class_name AvatarView
extends Node3D

var _state: GameState
var _planet: PlanetDef
var _mine: MineView
var _transition: WorldTransition
var _shown_place: GameState.Place
var _from: Vector3 # где аватар был, когда сменил мир

## Центр коллизии в мире.
var center: Vector3:
	get: return position + Vector3.UP * (_planet.avatar.size.y * scale.y / 2)


func bind(state: GameState, planet: PlanetDef, mine: MineView, transition: WorldTransition) -> void:
	_state = state
	_planet = planet
	_mine = mine
	_transition = transition
	var size := planet.avatar.size
	var body := Transform3D(Basis.from_scale(Vector3(size.x, size.y, size.x)), Vector3.UP * size.y / 2)
	PaletteMesh.spawn(self, PaletteMesh.build([PaletteMesh.part(PaletteMesh.cube, body)], 3, 7), "Body") # белый
	_shown_place = state.avatar.place
	sync()


## Встаёт по состоянию: точка входа зовёт после тика, до камеры.
func sync() -> void:
	var a := _state.avatar
	var def := _planet.avatar
	var at := Vector3(a.pos.x, 0, a.pos.y) if a.place == GameState.Place.SURFACE \
		else _mine.to_world(a.pos + Vector2(def.size.x / 2, def.size.y))
	if a.place != _shown_place:
		_shown_place = a.place
		_from = position
	position = _from.lerp(at, _transition.zoom_in) if _transition.playing else at
	scale = Vector3.ONE * lerpf(def.surface_scale, 1, _transition.turn)
