## Меню стройки внизу экрана (GDD §5): открыто, пока аватар у участка, — здание, уровень, цена, время,
## энергия и кнопка. Кнопка начинает закладку; нельзя — на кнопке причина, во время закладки — её ход
## полосой. Строки меняются, только когда меняется показанное.
class_name BuildMenuView
extends Panel

const Refusal := Construction.Refusal

var _state: GameState
var _planet: PlanetDef
var _construction: Construction
var _plot := -1
var _shown := [-1, 0, 0, 0] # участок, уровень, отказ, секунды стройки

@onready var _title: Label = $Title
@onready var _details: Label = $Details
@onready var _button: Button = $Button
@onready var _label: Label = $Button/Label
@onready var _fill: Control = $Button/Fill # ход закладки по кнопке


func bind(state: GameState, planet: PlanetDef, construction: Construction) -> void:
	_state = state
	_planet = planet
	_construction = construction
	_button.pressed.connect(func() -> void: _construction.lay(_plot))


func sync() -> void:
	_plot = AvatarOnSurface.at(_state, _planet)
	visible = _plot >= 0
	if _plot < 0:
		_shown[0] = -1
		return

	var laying := _state.laying == _plot
	_fill.anchor_right = _state.lay_ticks / (_planet.lay_time * Simulation.RATE) if laying else 0.0

	var refusal := _construction.check(_plot)
	var level := _state.plots[_plot]
	var shown := [_plot, level, refusal, ceili(_state.build[_plot] / float(Simulation.RATE))]
	if shown == _shown:
		return
	_shown = shown

	var p := _planet.plots[_plot]
	var max_level := refusal == Refusal.MAX_LEVEL
	_title.text = "%s, %s" % [Texts.building_name(p.building.id), str(Texts.level).format([level if max_level else level + 1])]
	_details.text = "" if max_level else _details_of(p.building.levels[level])
	match refusal:
		Refusal.NONE: _label.text = str(Texts.build if level == 0 else Texts.upgrade)
		Refusal.LOCKED: _label.text = str(Texts.locked).format([p.unlock])
		Refusal.MAX_LEVEL: _label.text = str(Texts.max_level)
		Refusal.COMMAND_CENTER: _label.text = str(Texts.need_command_center).format([level + 1])
		Refusal.BUILDING: _label.text = str(Texts.laying) if laying else str(Texts.building).format([shown[3]])
		Refusal.QUEUE: _label.text = str(Texts.queue_full)
		_: _label.text = str(Texts.no_resources)
	_button.disabled = refusal != Refusal.NONE


func _details_of(level: BuildingLevel) -> String:
	var power := roundi(level.power)
	return "  ".join(costs(_planet, level.cost)) + "    %s    %s %s" % [
		str(Texts.seconds).format(["%d" % level.build_time]), Texts.energy, ("+%d" if power > 0 else "%d") % power]


## «10 Fe», «5 Кам» — цена в порядке ресурсов планеты: порядок ключей словаря дефа не хранится
## (PROJECT_FACTS §10). Меню стройки, хаба и дерево технологий.
static func costs(planet: PlanetDef, cost: Dictionary[ResourceDef, int]) -> PackedStringArray:
	var shown := PackedStringArray()
	for r in planet.resources:
		if cost.has(r):
			shown.append("%d %s" % [cost[r], Texts.resource(r.id)])
	return shown
