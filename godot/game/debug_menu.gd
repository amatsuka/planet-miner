## Отладочное меню — в редакторе и отладочной сборке (`OS.is_debug_build()`), кнопка DEBUG слева под
## таймером: склад до капы, здание на уровень, довести таймеры, изучить всё, скорость симуляции. Меняет
## только состояние, дальше — тики правил: уровень здания и ствол лифта доводит Construction. Собирается
## кодом; подписи латиницей и мимо Texts — это не строки игрока. Нажатие над меню аватар не ведёт сам:
## кнопки и панель — mouse_filter STOP, до `_unhandled_input` ввода оно не доходит.
class_name DebugMenu
extends Control

const SPEEDS: Array[float] = [1, 4, 16]

## Множитель шага симуляции; Engine.time_scale не трогаем.
var speed := 1.0

var _state: GameState
var _planet: PlanetDef
var _window: PanelContainer
var _rows: Array[Label] = [] # по участкам
var _raise: Array[Button] = []


func bind(state: GameState, planet: PlanetDef) -> void:
	_state = state
	_planet = planet
	set_anchors_and_offsets_preset(PRESET_FULL_RECT) # без offsets размер остался бы нулевым
	mouse_filter = MOUSE_FILTER_IGNORE
	theme = Theme.new()
	theme.default_font_size = 20 # шрифт — из темы проекта

	var toggle := _button("DEBUG", func() -> void: _window.visible = not _window.visible)
	toggle.position = Vector2(24, 100)
	toggle.size = Vector2(120, 40)
	add_child(toggle)

	# Над рюкзаком и клетью HUD.
	_window = PanelContainer.new()
	_window.visible = false
	_window.offset_left = 24
	_window.offset_top = 152
	_window.offset_right = 504
	_window.anchor_bottom = 1
	_window.offset_bottom = -224
	add_child(_window)
	var list := VBoxContainer.new()
	_window.add_child(list)

	var speeds := HBoxContainer.new()
	var label := Label.new()
	label.text = "Speed"
	speeds.add_child(label)
	var group := ButtonGroup.new()
	for s in SPEEDS:
		var b := _button("x%d" % s, func() -> void: speed = s)
		b.toggle_mode = true
		b.button_group = group
		b.button_pressed = s == speed
		b.size_flags_horizontal = SIZE_EXPAND_FILL
		speeds.add_child(b)
	list.add_child(speeds)
	list.add_child(_button("Fill storage to capacity", _fill_storage))
	list.add_child(_button("Finish timers: build, research, hub", _finish_timers))
	list.add_child(_button("Research all techs", _research_all))

	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	list.add_child(scroll)
	var plots := VBoxContainer.new()
	plots.size_flags_horizontal = SIZE_EXPAND_FILL
	scroll.add_child(plots)
	for i in planet.plots.size():
		var row := HBoxContainer.new()
		var name_ := Label.new()
		name_.size_flags_horizontal = SIZE_EXPAND_FILL
		row.add_child(name_)
		var raise := _button("+1", func() -> void: _state.build[i] = 1) # стройка дойдёт следующим тиком
		raise.custom_minimum_size.x = 66
		row.add_child(raise)
		plots.add_child(row)
		_rows.append(name_)
		_raise.append(raise)


func sync() -> void:
	if not _window.visible:
		return
	for i in _rows.size():
		_rows[i].text = "%d %s  L%d%s" % [i, _planet.plots[i].building.id, _state.plots[i], " +building" if _state.build[i] > 0 else ""]
		_raise[i].disabled = not _can_raise(i)


static func _button(text: String, action: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.pressed.connect(action)
	return b


func _fill_storage() -> void:
	var capacity := int(_planet.storage.building.stat("capacity", _state.level(_planet, _planet.storage)))
	for r in _state.storage.size():
		_state.storage[r] = maxi(_state.storage[r], capacity)


func _finish_timers() -> void:
	for i in _state.build.size():
		if _state.build[i] > 0:
			_state.build[i] = 1
	if _state.research >= 0:
		_state.research_done = _planet.techs[_state.research].time
	if _state.assembly >= 0:
		_state.assembly_done = _planet.units[_state.assembly].mk[_state.assembly_mk - 1].build_time


func _research_all() -> void:
	_state.researched.fill(true)
	_state.research = -1
	_state.research_done = 0


# Идущая стройка доводится всегда; новый уровень — если он есть, а у лифта — если ствол влезет в сетку
# шахты: L3 в данных нет до M8, dig_shaft упал бы за её краем.
func _can_raise(i: int) -> bool:
	if _state.build[i] > 0:
		return true
	var p := _planet.plots[i]
	var next := _state.plots[i] + 1
	return next <= p.building.levels.size() \
		and (p != _planet.lift or p.building.stat("depth", next) <= _state.height)
