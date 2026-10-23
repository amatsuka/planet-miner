## Меню плавильни над меню стройки (GDD §3): пока аватар у построенной плавильни — строка на работающую
## линию: кнопки рецептов (назначенный подсвечен, нажатие другого переключает, остатки сгорают) и буферы
## «руда вход/лимит » продукт выход/лимит». У склада при построенной плавильне — кнопка «Взять руду
## для плавильни»; брать нечего — неактивна с причиной.
class_name SmelterMenuView
extends Control

@export var assigned := Color(0.29, 0.43, 0.62)
@export var other := Color(0.14, 0.2, 0.3)

var _state: GameState
var _planet: PlanetDef
var _smelting: Smelting
var _smelter := -1 # участки
var _storage := -1
var _rows: Array[Control] = []
var _recipes: Array[Array] = [] # [линия][рецепт] — кнопки
var _buffers: Array[Label] = []
var _shown: Array[Array] = [] # по линиям: рецепт, вход, выход
var _shown_fetchable := -1

@onready var _lines: Control = $Lines
@onready var _fetch_panel: Control = $Fetch
@onready var _fetch: Button = $Fetch/Button


func bind(state: GameState, planet: PlanetDef, smelting: Smelting) -> void:
	_state = state
	_planet = planet
	_smelting = smelting
	_smelter = planet.plots.find(planet.smelter)
	_storage = planet.plots.find(planet.storage)
	_fetch.pressed.connect(func() -> void: _smelting.fetch())

	var template: Control = $Lines/List/Line # строка линии: Recipe — шаблон кнопки рецепта, Buffers — текст
	for i in state.lines.size():
		var row := template.duplicate() as Control
		template.get_parent().add_child(row)
		_rows.append(row)
		_buffers.append(row.get_node("Buffers"))
		var recipe: Button = row.get_node("Recipe")
		var buttons: Array[Button] = []
		for r in planet.recipes.size():
			var button := recipe.duplicate() as Button
			row.add_child(button)
			row.move_child(button, r)
			button.pressed.connect(_smelting.assign.bind(i, r))
			var x := planet.recipes[r]
			button.text = "%d %s » %d %s" % [x.input_amount, Texts.resource(x.input.id), x.output_amount, Texts.resource(x.output.id)]
			buttons.append(button)
		recipe.free()
		_recipes.append(buttons)
		_shown.append([-1, 0, 0])
	template.visible = false


func sync() -> void:
	var at := AvatarOnSurface.at(_state, _planet)
	var working := _smelting.working
	_lines.visible = at == _smelter and working > 0
	_fetch_panel.visible = at == _storage and working > 0
	if _lines.visible:
		_sync_lines(working)
	if _fetch_panel.visible:
		var fetchable := _smelting.fetchable
		if fetchable == _shown_fetchable:
			return
		_shown_fetchable = fetchable
		_fetch.disabled = fetchable == 0
		_fetch.text = str(Texts.fetch if fetchable > 0 else Texts.nothing_to_fetch)


func _sync_lines(working: int) -> void:
	var level := _state.plots[_smelter]
	var input := int(_planet.smelter.building.stat("input_buffer", level))
	var output := int(_planet.smelter.building.stat("output_buffer", level))
	for i in _rows.size():
		_rows[i].visible = i < working
		var line := _state.lines[i]
		var shown := [line.recipe, line.input, line.output]
		if i >= working or shown == _shown[i]:
			continue
		_shown[i] = shown
		for r in _planet.recipes.size():
			_recipes[i][r].self_modulate = assigned if r == line.recipe else other
		var x := _planet.recipes[line.recipe]
		_buffers[i].text = "%s %d/%d » %s %d/%d" % [
			Texts.resource(x.input.id), line.input, input, Texts.resource(x.output.id), line.output, output]
