## Дерево технологий (GDD §12): у построенной лаборатории над меню стройки — кнопка «Технологии», она
## открывает окно поверх игры без паузы. В окне три колонки-ветки, в колонке карточки по тирам: имя
## и состояние — изучено, доступно (тир и требования открыты), закрыто, у изучаемой — процент и полоса.
## Нажатая карточка выбрана: внизу её эффект, цена, время на скорости лаборатории и кнопка старта,
## нельзя — на кнопке причина. Окно закрывается крестом и само, когда аватар отошёл от лаборатории.
class_name TechTreeView
extends Control

const Refusal := Research.Refusal

@export var done := Color(0.14, 0.36, 0.32)
@export var available := Color(0.29, 0.43, 0.62)
@export var closed := Color(0.1, 0.14, 0.22)


class Card:
	var button: Button
	var status: Label
	var fill: Control
	var outline: Control
	var shown := [-1, 0, false] # отказ, процент, выбрана


var _state: GameState
var _planet: PlanetDef
var _research: Research
var _lab := -1
var _selected := 0
var _cards: Array[Card] = []
var _shown_detail := [-1, 0, 0, 0] # выбрана, отказ, процент, секунды

@onready var _lab_panel: Control = $LabMenu
@onready var _open: Button = $LabMenu/Button
@onready var _window: Control = $TechWindow
@onready var _close: Button = $TechWindow/Close
@onready var _branches: Control = $TechWindow/Branches # колонки по TechDef.Branch: Header и карточки под ним
@onready var _title: Label = $TechWindow/Detail/Title
@onready var _effect: Label = $TechWindow/Detail/Effect
@onready var _cost: Label = $TechWindow/Detail/Cost
@onready var _start: Button = $TechWindow/Detail/Start
@onready var _start_label: Label = $TechWindow/Detail/Start/Label
@onready var _start_fill: Control = $TechWindow/Detail/Start/Fill # ход изучаемой выбранной


func bind(state: GameState, planet: PlanetDef, research: Research) -> void:
	_state = state
	_planet = planet
	_research = research
	_lab = planet.plots.find(planet.lab)
	_open.pressed.connect(func() -> void:
		_window.visible = true
		if _state.research >= 0:
			_selected = _state.research) # открылось на изучаемой
	_close.pressed.connect(func() -> void: _window.visible = false)
	_start.pressed.connect(func() -> void: _research.start(_selected))
	_open.text = str(Texts.techs)
	_close.text = str(Texts.close)

	for b in _branches.get_child_count():
		_branches.get_child(b).get_node("Header").text = str(Texts.branch_name(b as TechDef.Branch))
	var template: Button = _branches.get_node("Mining/Card") # Name, Status, Fill, Outline
	var order := range(planet.techs.size())
	order.sort_custom(func(i: int, j: int) -> bool: # по тиру, внутри — как в дефе
		return planet.techs[i].tier < planet.techs[j].tier or planet.techs[i].tier == planet.techs[j].tier and i < j)
	_cards.resize(planet.techs.size())
	for i in order:
		var t := planet.techs[i]
		var button := template.duplicate() as Button
		_branches.get_child(t.branch).add_child(button)
		button.pressed.connect(func() -> void: _selected = i)
		button.get_node("Name").text = str(Texts.tech_name(t.id))
		var card := Card.new()
		card.button = button
		card.status = button.get_node("Status")
		card.fill = button.get_node("Fill")
		card.outline = button.get_node("Outline")
		_cards[i] = card
	template.visible = false
	_window.visible = false


func sync() -> void:
	var at_lab := AvatarOnSurface.at(_state, _planet) == _lab and _state.plots[_lab] > 0
	_lab_panel.visible = at_lab
	if not at_lab:
		_window.visible = false
	if not _window.visible:
		return

	for i in _cards.size():
		_show(i)
	_detail()


func _show(i: int) -> void:
	var card := _cards[i]
	var refusal := _research.check(i)
	var percent := _percent(i)
	card.fill.anchor_right = _state.research_done / _planet.techs[i].time if _state.research == i else 0.0
	var shown := [refusal, percent, _selected == i]
	if shown == card.shown:
		return
	card.shown = shown

	card.outline.visible = _selected == i
	var reachable := refusal in [Refusal.NONE, Refusal.BUSY, Refusal.COST] # тир и требования открыты
	card.button.self_modulate = done if refusal == Refusal.DONE else available if reachable else closed
	if refusal == Refusal.DONE:
		card.status.text = str(Texts.researched)
	elif _state.research == i:
		card.status.text = str(Texts.percent).format([percent])
	else:
		card.status.text = str(Texts.open if reachable else Texts.closed)


func _detail() -> void:
	var t := _planet.techs[_selected]
	var refusal := _research.check(_selected)
	var percent := _percent(_selected)
	var seconds := ceili(_research.seconds(_selected))
	_start_fill.anchor_right = _state.research_done / t.time if _state.research == _selected else 0.0
	var shown := [_selected, refusal, percent, seconds]
	if shown == _shown_detail:
		return
	_shown_detail = shown

	_title.text = "%s  T%d" % [Texts.tech_name(t.id), t.tier]
	_effect.text = Texts.tech_effect(t)
	_cost.text = "  ".join(BuildMenuView.costs(_planet, t.cost)) + "    " + str(Texts.seconds).format([seconds])
	match refusal:
		Refusal.NONE: _start_label.text = str(Texts.research)
		Refusal.DONE: _start_label.text = str(Texts.researched)
		Refusal.LAB: _start_label.text = str(Texts.need_lab).format([_research.lab_for(t.tier)])
		Refusal.TIER: _start_label.text = str(Texts.need_tier).format([_planet.tech_gate, t.tier - 1])
		Refusal.REQUIRES:
			var names := PackedStringArray()
			for r in t.requires:
				names.append(str(Texts.tech_name(r.id)))
			_start_label.text = str(Texts.need_tech).format([", ".join(names)])
		Refusal.BUSY:
			_start_label.text = str(Texts.researching).format([percent]) if _state.research == _selected \
				else str(Texts.research_busy)
		_: _start_label.text = str(Texts.no_resources)
	_start.disabled = refusal != Refusal.NONE


func _percent(tech: int) -> int:
	return int(100 * _state.research_done / _planet.techs[tech].time) if _state.research == tech else 0
