## HUD поверх обоих миров (раскладка visual4): слева вверху таймер партии, справа вверху склад
## «ресурс / лимит», под ним энергия «выработка / потребление» (дефицит — цветом) и идущее исследование
## с процентом (GDD §12), слева внизу батарея и рюкзак аватара, над ними — пока аватар в клети или шахте —
## заполнение буфера грузовой клети (GDD §5). Строка меняется, только когда число.
class_name HudView
extends Control

@export var deficit := Color(1, 0.55, 0.2) # выработки меньше потребления (GDD §4)

var _state: GameState
var _planet: PlanetDef
var _shown_seconds := -1
var _shown_battery := -1
var _shown_load := -1
var _shown_generation := -1
var _shown_consumption := -1
var _shown_research := -2
var _shown_percent := -1
var _shown_cage := -2
var _shown_storage: Array[int] = []

@onready var _clock: Label = $Clock/Label
@onready var _storage: Label = $Storage/Label
@onready var _avatar: Label = $Avatar/Label
@onready var _energy: Label = $Energy/Label
@onready var _research_panel: Control = $Research # скрыта, когда ничего не изучается
@onready var _research: Label = $Research/Label
@onready var _cage_panel: Control = $Cage # скрыта, пока аватар на базе
@onready var _cage: Label = $Cage/Label


func bind(state: GameState, planet: PlanetDef) -> void:
	_state = state
	_planet = planet


func sync() -> void:
	var seconds := _state.tick / Simulation.RATE
	if seconds != _shown_seconds: # строка — раз в секунду, а не каждый кадр
		_shown_seconds = seconds
		_clock.text = "%02d:%02d" % [seconds / 60, seconds % 60]

	var a := _state.avatar
	var battery := ceili(a.battery)
	var load := 0
	for n in a.backpack:
		load += n
	if battery != _shown_battery or load != _shown_load:
		_shown_battery = battery
		_shown_load = load
		_avatar.text = "%s %d\n%s %d/%d" % [Texts.battery, battery, Texts.backpack, load, _state.backpack(_planet)]

	var lift := _planet.lift
	var buffer := int(lift.building.stat("buffer", _state.level(_planet, lift)))
	var used := -1 if a.place == GameState.Place.SURFACE else buffer - _state.cage_free(_planet)
	if used != _shown_cage:
		_shown_cage = used
		_cage_panel.visible = used >= 0
		if used >= 0:
			_cage.text = "%s %d/%d" % [Texts.cage, used, buffer]

	var power := Power.of(_state, _planet)
	var generation := roundi(power.generation)
	var consumption := roundi(power.consumption)
	if generation != _shown_generation or consumption != _shown_consumption:
		_shown_generation = generation
		_shown_consumption = consumption
		_energy.text = "%s %d/%d" % [Texts.energy, generation, consumption]
		if power.consumption > power.generation:
			_energy.add_theme_color_override("font_color", deficit)
		else:
			_energy.remove_theme_color_override("font_color")

	var research := _state.research
	var percent := 0 if research < 0 else int(100 * _state.research_done / _planet.techs[research].time)
	if research != _shown_research or percent != _shown_percent:
		_shown_research = research
		_shown_percent = percent
		_research_panel.visible = research >= 0
		if research >= 0:
			_research.text = "%s %s" % [Texts.tech_name(_planet.techs[research].id), str(Texts.percent).format([percent])]

	if _state.storage != _shown_storage:
		_shown_storage = _state.storage.duplicate()
		var plot := _planet.storage
		var capacity := int(plot.building.stat("capacity", _state.level(_planet, plot)))
		var shown := PackedStringArray()
		for i in _planet.resources.size(): # запас больше нуля или стартовый
			var r := _planet.resources[i]
			if _shown_storage[i] > 0 or r.start > 0:
				shown.append("%s %d/%d" % [Texts.resource(r.id), _shown_storage[i], capacity])
		_storage.text = "   ".join(shown)
