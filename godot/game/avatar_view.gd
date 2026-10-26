## Аватар-примитив в обоих мирах (GDD §8): куб коллизии, на поверхности крупнее в surface_scale.
## На переходе масштаб едет вместе с поворотом, на наезде аватар доходит до устья. Корень — низ по центру.
## В шахте прилипший рисуется низом к грани; на наружном углу поворот и перескок коллизии вид догоняет
## плавно (~0.1 с, как в прототипе M5.5), коллизия — прежняя.
class_name AvatarView
extends Node3D

const EASE := 0.035 # постоянная времени догоняния на углу, с: 95% — за ~0.1 с
const JOLT := 0.3 # перескок за кадр дальше этого — поворот на углу, а не ход, м

var _state: GameState
var _planet: PlanetDef
var _mine: MineView
var _transition: WorldTransition
var _shown_place: GameState.Place
var _from: Vector3 # где аватар был, когда сменил мир
var _body: MeshInstance3D
var _tilt: float # поворот тела вокруг взгляда камеры, рад
var _face: Vector2i
var _at: Vector3 # где аватар по состоянию на прошлом кадре
var _lag: Vector3 # вид отстаёт от коллизии после поворота на углу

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
	_body = PaletteMesh.spawn(self, PaletteMesh.build([PaletteMesh.part(PaletteMesh.cube, body)], 3, 7), "Body") # белый
	_shown_place = state.avatar.place
	sync()


## Встаёт по состоянию: точка входа зовёт после тика, до камеры.
func sync() -> void:
	var a := _state.avatar
	var def := _planet.avatar
	visible = a.respawn <= 0 # погибший ждёт возрождения (GDD §8)
	var at := Vector3(a.pos.x, 0, a.pos.y) if a.place == GameState.Place.SURFACE \
		else _mine.to_world(a.pos + Vector2(def.size.x / 2, def.size.y))
	if a.place != _shown_place:
		_shown_place = a.place
		_from = position
		_lag = Vector3.ZERO
	elif a.face != _face and _at.distance_to(at) > JOLT:
		_lag += _at - at
	_face = a.face
	_at = at
	var ease := exp(-get_process_delta_time() / EASE)
	_lag *= ease
	position = _from.lerp(at, _transition.zoom_in) if _transition.playing else at + _lag
	scale = Vector3.ONE * lerpf(def.surface_scale, 1, _transition.turn)

	# Верх тела — по нормали грани (шахта — y вниз, мир — вверх); не прилип — прямо. Поворот — вокруг центра.
	var goal := atan2(-a.face.x, -a.face.y) if a.place == GameState.Place.MINE and a.stuck else 0.0
	_tilt += wrapf(goal - _tilt, -PI, PI) * (1 - ease)
	var turn := Basis(Vector3.BACK, _tilt)
	var middle := Vector3.UP * def.size.y / 2
	_body.transform = Transform3D(turn, middle - turn * middle)
