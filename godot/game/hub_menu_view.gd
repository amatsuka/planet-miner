## Меню Дрон-хаба над меню стройки (GDD §6, решение 10.10.2026): пока аватар у построенного хаба — идущая
## сборка с процентом; строка на тип юнита: «название занято/лимит», «Собрать Mk N» (N — потолок хаба)
## и «Улучшить до Mk N» первого юнита типа ниже N, с ценой и временем или причиной отказа; строка
## на каждого шахтёра: модель и переключатели уровня и руды (нажатие — следующий подходящий).
class_name HubMenuView
extends PanelContainer

const Refusal := Hub.Refusal


class Row:
	var root: Control
	var name: Label
	var left: Button
	var right: Button


var _state: GameState
var _planet: PlanetDef
var _hub: Hub
var _plot := -1
var _types: Array[Row] = []
var _miners: Array[Row] = []
var _miner_units: Array[int] = [] # строка шахтёра → индекс в state.units
var _shown := []

@onready var _status: Label = $List/Status # идущая сборка; нет — скрыта
@onready var _type_template: Control = $List/Type # Name, Build, Upgrade
@onready var _miner_template: Control = $List/Miner # Name, Level, Ore


func bind(state: GameState, planet: PlanetDef, hub: Hub) -> void:
	_state = state
	_planet = planet
	_hub = hub
	_plot = planet.plots.find(planet.drone_hub)
	for def in planet.units.size():
		var row := _spawn(_type_template, "Build", "Upgrade")
		row.left.pressed.connect(func() -> void: _hub.build(def, _hub.max_mk))
		row.right.pressed.connect(func() -> void: _hub.upgrade(_upgradable(def), _hub.max_mk))
		_types.append(row)
	_type_template.visible = false
	_miner_template.visible = false


func sync() -> void:
	visible = AvatarOnSurface.at(_state, _planet) == _plot and _state.plots[_plot] > 0
	if not visible:
		return

	_miner_units.clear()
	for i in _state.units.size():
		if _planet.units[_state.units[i].def].type == UnitDef.Type.MINER:
			_miner_units.append(i)
	var percent := 0 if _state.assembly < 0 else \
		int(100 * _state.assembly_done / _planet.units[_state.assembly].mk[_state.assembly_mk - 1].build_time)

	# Строки — только когда сменилось показанное: цена зависит от склада, отказ — от сборки и слотов.
	var key := [_hub.max_mk, _state.assembly, _state.assembly_mk, percent]
	for def in _types.size():
		var unit := _upgradable(def)
		key.append_array([_hub.check(def, _hub.max_mk), unit,
			Refusal.MK if unit < 0 else _hub.check(def, _hub.max_mk, unit), _hub.count(_planet.units[def].type)])
	for u in _state.units:
		key.append_array([u.mk, u.level, u.ore])
	if key == _shown:
		return
	_shown = key

	_status.visible = _state.assembly >= 0
	if _state.assembly >= 0:
		_status.text = str(Texts.assembling).format([
			Texts.unit_name(_planet.units[_state.assembly].id), Texts.mk_name(_state.assembly_mk), percent])
	for def in _types.size():
		_type(def)
	while _miners.size() < _miner_units.size():
		var row := _miners.size()
		var m := _spawn(_miner_template, "Level", "Ore")
		m.left.pressed.connect(func() -> void: _next_level(_miner_units[row]))
		m.right.pressed.connect(func() -> void: _next_ore(_miner_units[row]))
		_miners.append(m)
	for i in _miners.size():
		_miner(i)


func _type(def: int) -> void:
	var row := _types[def]
	var u := _planet.units[def]
	row.name.text = "%s %d/%d" % [Texts.unit_name(u.id), _hub.count(u.type), _hub.limit(u.type)]

	var refusal := _hub.check(def, _hub.max_mk)
	match refusal:
		Refusal.TECH: row.left.text = str(Texts.need_tech).format([Texts.tech_name(u.tech.id)])
		Refusal.SLOTS: row.left.text = str(Texts.slots_full)
		Refusal.BUSY: row.left.text = str(Texts.hub_busy)
		_: row.left.text = _offer(Texts.assemble, def, -1) # нет ресурсов — цена на неактивной кнопке
	row.left.disabled = refusal != Refusal.NONE

	var unit := _upgradable(def)
	row.right.visible = unit >= 0
	if unit < 0:
		return
	refusal = _hub.check(def, _hub.max_mk, unit)
	row.right.text = str(Texts.hub_busy) if refusal == Refusal.BUSY else _offer(Texts.upgrade_to, def, unit)
	row.right.disabled = refusal != Refusal.NONE


func _miner(i: int) -> void:
	var row := _miners[i]
	row.root.visible = i < _miner_units.size()
	if not row.root.visible:
		return
	var u := _state.units[_miner_units[i]]
	row.name.text = "%s %d  %s" % [Texts.unit_name(_planet.units[u.def].id), i + 1, Texts.mk_name(u.mk)]
	row.left.text = str(Texts.depth).format([u.level + 1])
	row.right.text = str(Texts.resource(_planet.resources[u.ore].id))
	row.left.disabled = _levels(u).size() <= 1
	row.right.disabled = _planet.depth_levels[u.level].ores.size() <= 1


# «Собрать Mk I» / «Улучшить до Mk II», под ней цена и время сборки модели.
func _offer(action: Texts.Text, def: int, unit: int) -> String:
	return str(action).format([Texts.mk_name(_hub.max_mk)]) + "\n" \
		+ " ".join(BuildMenuView.costs(_planet, _hub.price(def, _hub.max_mk, unit))) \
		+ "  " + str(Texts.seconds).format(["%d" % _planet.units[def].mk[_hub.max_mk - 1].build_time])


# Первый юнит типа def ниже потолка хаба; нет — −1.
func _upgradable(def: int) -> int:
	for i in _state.units.size():
		if _state.units[i].def == def and _state.units[i].mk < _hub.max_mk:
			return i
	return -1


# Уровни, которые модель шахтёра берёт по твёрдости (GDD §6).
func _levels(u: GameState.Unit) -> Array[int]:
	var hardness := _planet.units[u.def].stat("hardness", u.mk)
	var levels: Array[int] = []
	for l in _planet.depth_levels.size():
		if _planet.depth_levels[l].hardness <= hardness:
			levels.append(l)
	return levels


func _next_level(unit: int) -> void:
	var u := _state.units[unit]
	var levels := _levels(u)
	var level := levels[(levels.find(u.level) + 1) % levels.size()]
	var ores := _planet.depth_levels[level].ores
	var mined := _planet.resources[u.ore]
	var kept := ores.any(func(o: OreDef) -> bool: return o.resource == mined) # руда есть и там — остаётся
	_hub.assign(unit, level, u.ore if kept else _planet.resources.find(ores[0].resource))


func _next_ore(unit: int) -> void:
	var u := _state.units[unit]
	var ores := _planet.depth_levels[u.level].ores
	var at := ores.map(func(o: OreDef) -> ResourceDef: return o.resource).find(_planet.resources[u.ore])
	_hub.assign(unit, u.level, _planet.resources.find(ores[(at + 1) % ores.size()].resource))


func _spawn(template: Control, left: String, right: String) -> Row:
	var row := Row.new()
	row.root = template.duplicate()
	template.get_parent().add_child(row.root)
	row.name = row.root.get_node("Name")
	row.left = row.root.get_node(left)
	row.right = row.root.get_node(right)
	return row
