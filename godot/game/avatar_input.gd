## Ввод аватара (GDD §8): на базе держит левую кнопку мыши или палец — курсор, к которому идти (касание
## Godot переводит в мышь сам), без них клавиатура ставит виртуальный курсор от аватара; в шахте ход и бур —
## правая кнопка к курсору или клавиши направлением, левая — крюк к курсору, пока висит — правая выпускает второй,
## колесо — трос. WASD, пробел как W. Кнопка, зажатая в другом мире, не держит, пока её не нажали заново.
## Точка экрана переводится в координаты мира, где аватар: на базе — точка на земле (x, z), в шахте —
## на плоскости разреза. Нажатие, начатое над интерфейсом, до узла не доходит (`_unhandled_input`)
## и аватара не ведёт до отпускания.
class_name AvatarInput
extends Node

const KEY_REACH := 0.1 # виртуальный курсор клавиатуры: столько высоты экрана на клавишу

var _view: Camera3D
var _state: GameState
var _mine: MineView
var _avatar: AvatarView
var _pointer: Vector2 # где указатель, координаты вьюпорта
var _held: Array[bool] = [false, false] # левая и правая кнопки нажаты не над интерфейсом
var _place: GameState.Place # мир, в котором нажаты _held
var _wheel: float # щелчки колеса с прошлого чтения: вниз (+)


func bind(view: Camera3D, state: GameState, mine: MineView, avatar: AvatarView) -> void:
	_view = view
	_state = state
	_mine = mine
	_avatar = avatar


func _input(event: InputEvent) -> void:
	if event is InputEventMouse:
		_pointer = event.position
	if event is InputEventMouseButton and _button(event) >= 0 and not event.pressed:
		_held[_button(event)] = false


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and _button(event) >= 0 and event.pressed:
		_held[_button(event)] = true
	if event is InputEventMouseButton and event.pressed \
			and event.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
		_wheel += (minf(1, event.factor) if event.factor > 0 else 1.0) \
			* (1 if event.button_index == MOUSE_BUTTON_WHEEL_DOWN else -1)


static func _button(event: InputEventMouseButton) -> int:
	return [MOUSE_BUTTON_LEFT, MOUSE_BUTTON_RIGHT].find(event.button_index)


func read() -> AvatarIntent:
	if _state.avatar.place != _place:
		_place = _state.avatar.place
		_held = [false, false]
	var keys := _keys()
	var wheel := _wheel
	_wheel = 0
	if _place == GameState.Place.MINE: # экран — y вниз, как глубина шахты
		var intent := AvatarIntent.new(_held[1] or keys != Vector2.ZERO, cursor(),
			Vector2.ZERO if _held[1] else Vector2(keys.x, -keys.y).normalized())
		intent.hook = _held[0]
		intent.second = _held[1]
		intent.reel = wheel
		return intent
	var screen := _pointer
	if not _held[0]:
		if keys == Vector2.ZERO:
			return AvatarIntent.new()
		# Курсор — от ног, иначе клавиша вбок уводит по диагонали; вверх — вдвое дальше, как было с прыжком.
		screen = _view.unproject_position(_avatar.position) \
			+ Vector2(keys.x, -2 * keys.y) * (_view.get_viewport().get_visible_rect().size.y * KEY_REACH)
	var origin := _view.project_ray_origin(screen)
	var ray := _view.project_ray_normal(screen)
	var ground := origin + ray * (-origin.y / ray.y)
	return AvatarIntent.new(true, Vector2(ground.x, ground.z))


## Курсор в координатах шахты: точка на плоскости разреза.
func cursor() -> Vector2:
	var origin := _view.project_ray_origin(_pointer)
	var ray := _view.project_ray_normal(_pointer)
	return _mine.to_mine(origin + ray * ((_mine.position.z - origin.z) / ray.z))


# Клавиши: x — вправо, y — вверх.
static func _keys() -> Vector2:
	var x := int(Input.is_physical_key_pressed(KEY_D)) - int(Input.is_physical_key_pressed(KEY_A))
	var y := int(Input.is_physical_key_pressed(KEY_W) or Input.is_physical_key_pressed(KEY_SPACE)) \
		- int(Input.is_physical_key_pressed(KEY_S))
	return Vector2(x, y)
