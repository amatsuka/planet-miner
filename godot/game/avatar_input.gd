## Ввод аватара (GDD §8): на базе держит левую кнопку мыши или палец — курсор, к которому идти (касание
## Godot переводит в мышь сам), без них клавиатура ставит виртуальный курсор от аватара; в шахте ход и бур —
## правая кнопка к курсору или клавиши направлением (левая — крюк, M5.5 шаг 2). WASD, пробел как W.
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


static func _button(event: InputEventMouseButton) -> int:
	return [MOUSE_BUTTON_LEFT, MOUSE_BUTTON_RIGHT].find(event.button_index)


func read() -> AvatarIntent:
	var surface := _state.avatar.place == GameState.Place.SURFACE
	var screen := _pointer
	if not _held[0 if surface else 1]:
		var keys := _keys()
		if keys == Vector2.ZERO:
			return AvatarIntent.new()
		if not surface: # экран — y вниз, как глубина шахты
			return AvatarIntent.new(true, Vector2.ZERO, Vector2(keys.x, -keys.y).normalized())
		# Курсор — от ног, иначе клавиша вбок уводит по диагонали; вверх — вдвое дальше, как было с прыжком.
		screen = _view.unproject_position(_avatar.position) \
			+ Vector2(keys.x, -2 * keys.y) * (_view.get_viewport().get_visible_rect().size.y * KEY_REACH)
	var origin := _view.project_ray_origin(screen)
	var ray := _view.project_ray_normal(screen)
	if surface:
		var ground := origin + ray * (-origin.y / ray.y)
		return AvatarIntent.new(true, Vector2(ground.x, ground.z))
	var cut := _mine.position.z
	return AvatarIntent.new(true, _mine.to_mine(origin + ray * ((cut - origin.z) / ray.z)))


# Клавиши: x — вправо, y — вверх.
static func _keys() -> Vector2:
	var x := int(Input.is_physical_key_pressed(KEY_D)) - int(Input.is_physical_key_pressed(KEY_A))
	var y := int(Input.is_physical_key_pressed(KEY_W) or Input.is_physical_key_pressed(KEY_SPACE)) \
		- int(Input.is_physical_key_pressed(KEY_S))
	return Vector2(x, y)
