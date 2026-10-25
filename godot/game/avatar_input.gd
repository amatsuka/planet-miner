## Ввод аватара (GDD §8): на базе держит левую кнопку мыши или палец — курсор, к которому идти (касание
## Godot переводит в мышь сам), без них клавиатура ставит виртуальный курсор от аватара; в шахте ход и бур —
## правая кнопка к курсору или клавиши направлением, левая — крюк к курсору, пока висит — правая выпускает второй,
## колесо — трос. WASD, пробел как W. Телефон в шахте (прототип): палец в левых 40% экрана — стик, как клавиши,
## но с силой отклонения; правее — крюк к пальцу, второй такой палец — второй крюк; мышь, которую Godot делает
## из касания, там не слушается. Кнопка или палец, зажатые в другом мире, не держат, пока их не нажали заново.
## Точка экрана переводится в координаты мира, где аватар: на базе — точка на земле (x, z), в шахте —
## на плоскости разреза. Нажатие, начатое над интерфейсом, до узла не доходит (`_unhandled_input`)
## и аватара не ведёт до отпускания.
class_name AvatarInput
extends Node

const KEY_REACH := 0.1 # виртуальный курсор клавиатуры: столько высоты экрана на клавишу
# Стик (прототип): касание левее этой доли ширины экрана; радиус — доля высоты (56 px прототипа на телефоне
# ~400 px высотой); ведёт по оси, отклонён дальше доли радиуса: вбок, вверх-вниз; ручка — доля радиуса.
const STICK_ZONE := 0.4
const STICK_RADIUS := 0.14
const STICK_DEAD := Vector2(0.25, 0.4)
const STICK_KNOB := 0.32
const STICK_RING := Color(0.86, 0.89, 0.95, 0.35)
const STICK_FILL := Color(0.37, 0.85, 0.94, 0.45)

## Палец в шахте: стик (`hook` −1) или крюк кнопкой hook (0 — как левая, 1 — как правая); где лёг и где сейчас,
## координаты вьюпорта.
class Touch:
	var hook: int
	var origin: Vector2
	var pos: Vector2


var touch := false # последним указывал палец: превью крюка — только мышью, как в прототипе
var _view: Camera3D
var _state: GameState
var _mine: MineView
var _avatar: AvatarView
var _pad: Control # рисует стик поверх интерфейса
var _pointer: Vector2 # где указатель, координаты вьюпорта
var _held: Array[bool] = [false, false] # левая и правая кнопки нажаты не над интерфейсом
var _touches := {} # шахта: индекс пальца → Touch, в порядке касаний
var _place: GameState.Place # мир, в котором нажаты _held и _touches
var _wheel: float # щелчки колеса с прошлого чтения: вниз (+)


func bind(view: Camera3D, state: GameState, mine: MineView, avatar: AvatarView, ui: CanvasLayer) -> void:
	_view = view
	_state = state
	_mine = mine
	_avatar = avatar
	_pad = Control.new()
	_pad.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_pad.draw.connect(_draw_stick)
	ui.add_child(_pad)


func _input(event: InputEvent) -> void:
	if event is InputEventScreenTouch and event.pressed:
		touch = true
	if event is InputEventMouseMotion and event.device != InputEvent.DEVICE_ID_EMULATION:
		touch = false
	if _emulated(event):
		return
	if event is InputEventMouse:
		_pointer = event.position
	if event is InputEventMouseButton and _button(event) >= 0 and not event.pressed:
		_held[_button(event)] = false
	if event is InputEventScreenDrag and _touches.has(event.index):
		_touches[event.index].pos = event.position
	if event is InputEventScreenTouch and not event.pressed:
		_touches.erase(event.index)


func _unhandled_input(event: InputEvent) -> void:
	if _emulated(event):
		return
	if event is InputEventMouseButton and _button(event) >= 0 and event.pressed:
		_held[_button(event)] = true
	if event is InputEventMouseButton and event.pressed \
			and event.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
		_wheel += (minf(1, event.factor) if event.factor > 0 else 1.0) \
			* (1 if event.button_index == MOUSE_BUTTON_WHEEL_DOWN else -1)
	if event is InputEventScreenTouch and event.pressed and _state.avatar.place == GameState.Place.MINE:
		var t := Touch.new()
		t.origin = event.position
		t.pos = event.position
		t.hook = -1 if event.position.x < get_viewport().get_visible_rect().size.x * STICK_ZONE else _free_hook()
		if t.hook < 2:
			_touches[event.index] = t


static func _button(event: InputEventMouseButton) -> int:
	return [MOUSE_BUTTON_LEFT, MOUSE_BUTTON_RIGHT].find(event.button_index)


# Мышь, которую Godot делает из первого пальца (`emulate_mouse_from_touch`): в шахте палец читается сам,
# иначе касание стика стало бы ЛКМ-крюком. На базе она и ведёт аватара.
func _emulated(event: InputEvent) -> bool:
	return event is InputEventMouse and event.device == InputEvent.DEVICE_ID_EMULATION \
		and _state.avatar.place == GameState.Place.MINE


# Крюк нового пальца справа: первый свободный — как левая кнопка, потом как правая; оба заняты — 2, палец лишний.
func _free_hook() -> int:
	var busy := _touches.values().map(func(t: Touch) -> int: return t.hook)
	return 0 if not busy.has(0) else 1 if not busy.has(1) else 2


func read() -> AvatarIntent:
	if _state.avatar.place != _place:
		_place = _state.avatar.place
		_held = [false, false]
		_touches.clear()
	_pad.queue_redraw()
	var keys := _keys()
	var wheel := _wheel
	_wheel = 0
	if _place == GameState.Place.MINE: # экран — y вниз, как глубина шахты
		var point := _pointer
		var fingers := [false, false]
		var stick := Vector2.ZERO
		for t: Touch in _touches.values():
			if t.hook >= 0:
				fingers[t.hook] = true
				point = t.pos # к последнему пальцу: второй крюк летит к своему пальцу, он же ведёт раскачку
			elif stick == Vector2.ZERO:
				stick = _stick(t)
		var dir := Vector2.ZERO if _held[1] else Vector2(keys.x, -keys.y).normalized() if keys != Vector2.ZERO \
			else stick
		var intent := AvatarIntent.new(_held[1] or dir != Vector2.ZERO, _to_mine(point), dir)
		intent.hook = _held[0] or fingers[0]
		intent.second = _held[1] or fingers[1]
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
	return _to_mine(_pointer)


func _to_mine(screen: Vector2) -> Vector2:
	var origin := _view.project_ray_origin(screen)
	var ray := _view.project_ray_normal(screen)
	return _mine.to_mine(origin + ray * ((_mine.position.z - origin.z) / ray.z))


# Стик: отклонение пальца от места касания в радиусах, не дальше одного; по оси — только дальше мёртвой зоны.
func _stick(t: Touch) -> Vector2:
	var v := ((t.pos - t.origin) / (get_viewport().get_visible_rect().size.y * STICK_RADIUS)).limit_length(1)
	return Vector2(v.x if absf(v.x) > STICK_DEAD.x else 0.0, v.y if absf(v.y) > STICK_DEAD.y else 0.0)


# Стик примитивом (решение 25.10.2026): круг на месте касания и ручка под пальцем, не дальше круга.
func _draw_stick() -> void:
	var r := get_viewport().get_visible_rect().size.y * STICK_RADIUS
	for t: Touch in _touches.values():
		if t.hook < 0:
			_pad.draw_arc(t.origin, r, 0, TAU, 48, STICK_RING, 4)
			_pad.draw_circle(t.origin + (t.pos - t.origin).limit_length(r), r * STICK_KNOB, STICK_FILL)


# Клавиши: x — вправо, y — вверх.
static func _keys() -> Vector2:
	var x := int(Input.is_physical_key_pressed(KEY_D)) - int(Input.is_physical_key_pressed(KEY_A))
	var y := int(Input.is_physical_key_pressed(KEY_W) or Input.is_physical_key_pressed(KEY_SPACE)) \
		- int(Input.is_physical_key_pressed(KEY_S))
	return Vector2(x, y)
