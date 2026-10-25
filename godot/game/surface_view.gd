## 3D-база (GDD §5, §16): на застроенном участке — модель его здания, появляется по готовности;
## на пустом — плита по площадке, запертая темнее; над стройкой — полоса прогресса. Устье — кратер
## с экскаватором, всегда на месте; у него стоят ящики поднятого из шахты. Над базой летают грузовые
## дроны (с грузом — с ящиком) (GDD §5, §6). В 2D база становится полосой над шахтой: здания съезжают
## в слоты, дроны — по сдвигу между слотами соседних зданий, устье и ящики не сдвигаются; за полосой — ряды гор.
class_name SurfaceView
extends Node3D

## Здания, устье и юниты — копии узлов MarsBase.glb (PROJECT_FACTS §8): корень здания — центр bounds на земле,
## юнита — центр меша корпуса; без поворота. У грузового дрона ящик — Body/Crate, у шахтёра ящика нет.
const MODELS := {
	"command_center": ["Dome"],
	"mouth": ["Crater", "Excavator", "Excavator_Pad"],
	"storage": ["Hangar_Main"],
	"smelter": ["ChemPlant"],
	"lab": ["Outpost"],
	"drone_hub": ["Hangar_Small"],
	"wind_turbine": ["Windmill"],
	"gun_turret": ["Dome_Small"],
}
const DRONE := "Drone_1"
const CRATE_SCALE := 0.55 # ящик дрона из glb — в размер дрона

@export var slot_gap := 1.0 # зазор между зданиями на полосе, м (GDD §2)
@export var plate_height := 0.1 # плита пустого участка, м
@export var bar_size := Vector3(3, 0.3, 0.3) # полоса прогресса стройки, м
@export var bar_lift := 1.0 # её зазор над верхом стройки, м
@export var drone_height := 5.0 # полёт грузовых дронов над землёй, м
@export var crate_size := 5 # единиц груза в ящике у устья
@export var crate_offset := Vector3(3, 0, 5) # угол штабеля от устья, м
@export var crate_row := 4 # ящиков в ряду штабеля

## Полуширина полосы от устья с зазором на краях, м: по ней база вписывается в кадр 2D.
var reach: float
## Верх самого высокого здания над землёй, м в масштабе базы: по нему — вписывание по высоте.
var height: float

var _state: GameState
var _planet: PlanetDef
var _models := {} # id здания или юнита → образец модели вне дерева
var _bounds := {} # id здания → габарит модели в осях её корня
var _sites: Array[Site] = [] # по участкам, последнее — устье
var _open_plate: ArrayMesh
var _locked_plate: ArrayMesh
var _bar_back: ArrayMesh
var _bar_fill: ArrayMesh
var _bar_yaw: float
var _drones: Array[Node3D] = [] # по грузовым юнитам по порядку
var _crates: MeshInstance3D
var _shown_crates := -1
var _knots: Array[Vector2] = [] # здания по x и их сдвиг в слот
var _strip := 0.0 # 0 — база, 1 — полоса


class Site:
	var building: Node3D
	var bar: Node3D
	var fill: Node3D
	var plate: MeshInstance3D
	var bounds: AABB # здание в осях корня при масштабе 1, от участка
	var shift: float # сдвиг здания в слот полосы, м


## glb — экземпляр MarsBase в сцене, уже в палитре; view — камера базы.
func bind(state: GameState, planet: PlanetDef, glb: Node, view: Camera3D) -> void:
	_state = state
	_planet = planet
	for id in MODELS:
		_models[id] = _copy(glb, MODELS[id], id)
	for def in planet.units:
		_models[def.id] = _unit(glb, def.type == UnitDef.Type.CARGO)
	for p in planet.plots:
		_sites.append(Site.new())
	var mouth := Site.new()
	mouth.building = model("mouth")
	add_child(mouth.building)
	mouth.building.position = planet.mouth
	mouth.bounds = _bounds["mouth"]
	_sites.append(mouth)
	var cube := [PaletteMesh.part(PaletteMesh.cube)]
	_open_plate = PaletteMesh.build(cube, 7, 7) # серый камень
	_locked_plate = PaletteMesh.build(cube, 5, 7) # тёмный: место откроет ЦК
	_bar_back = PaletteMesh.build([PaletteMesh.part(PaletteMesh.cube, Transform3D(Basis.from_scale(bar_size)))], 7, 6)
	# Заливка от левого края вправо на bar_size.x, чуть толще фона — закрывает его.
	_bar_fill = PaletteMesh.build([PaletteMesh.part(PaletteMesh.cube, Transform3D(
		Basis.from_scale(bar_size * Vector3(1, 1.2, 1.2)), Vector3.RIGHT * bar_size.x / 2))], 1, 6)
	_bar_yaw = view.rotation.y # полоса прогресса — вдоль экрана базы
	sync()
	_mountains(planet.mouth)


## Свежая модель здания или юнита по id: точка входа и виды ставят её сами.
func model(id: String) -> Node3D:
	return _models[id].duplicate()


func _exit_tree() -> void:
	for sample in _models.values():
		sample.free() # образцы вне дерева сами не уходят


## Модели зданий на участках и устья.
func buildings() -> Array[Node3D]:
	var all: Array[Node3D] = []
	for site in _sites:
		if site.building:
			all.append(site.building)
	return all


## Встаёт по состоянию: точка входа зовёт после тика.
func sync() -> void:
	var built := false
	var cc := _state.level(_planet, _planet.command_center)
	for i in _planet.plots.size():
		var plot := _planet.plots[i]
		var site := _sites[i]
		if _state.plots[i] > 0 and site.building == null:
			if site.plate:
				site.plate.queue_free()
			site.plate = null
			site.building = _spawn(plot, site)
			built = true
		if site.building == null:
			if site.plate == null:
				site.plate = _plate(plot)
			var mesh := _locked_plate if plot.unlock > cc else _open_plate
			if site.plate.mesh != mesh:
				site.plate.mesh = mesh
		_progress(i, site)
	if built:
		_slot()
	_sync_crates()
	_sync_drones()


## База → полоса 2D: t 0 — здания на участках, 1 — в слотах полосы.
func to_strip(t: float) -> void:
	for i in _sites.size():
		var building := _sites[i].building
		if building: # корень уменьшается в 2D (WorldTransition)
			building.position.x = _x(i) + _sites[i].shift * t
	_strip = t
	_sync_drones()


# Копии узлов glb в одном корне: центр их bounds по x, z — в корне, высоты как в glb.
func _copy(glb: Node, names: Array, id: String) -> Node3D:
	var root := Node3D.new()
	root.name = id
	var box: AABB
	for n in names:
		var source: Node3D = glb.find_child(n)
		var part := source.duplicate() as Node3D
		part.transform = source.global_transform
		part.visible = true # Buildings, Vehicles и Excavator_Pad в экземпляре glb выключены
		root.add_child(part)
		box = _world_box(source) if box.size == Vector3.ZERO else box.merge(_world_box(source))
	var center := Vector3(box.get_center().x, 0, box.get_center().z)
	for part in root.get_children():
		part.position -= center
	_bounds[id] = AABB(box.position - center, box.size)
	return root


func _unit(glb: Node, cargo: bool) -> Node3D:
	var source: MeshInstance3D = glb.find_child(DRONE)
	var root := Node3D.new()
	var body := source.duplicate() as MeshInstance3D
	body.name = "Body"
	body.transform = source.global_transform
	body.position -= (source.global_transform * source.get_aabb()).get_center()
	body.visible = true
	root.add_child(body)
	body.get_node(DRONE + "_Trail").free() # след прозрачный, полосой 2D не сплющивается
	var crate: Node3D = body.get_node(DRONE + "_Crate_01")
	if cargo:
		crate.name = "Crate" # вид включает его с грузом
		crate.scale *= CRATE_SCALE
	else:
		crate.free()
	return root


# Габарит узла и его мешей в мире.
static func _world_box(node: Node3D) -> AABB:
	var box: AABB
	for mesh in [node] + node.find_children("*", "MeshInstance3D", true, false):
		if mesh is MeshInstance3D:
			var b: AABB = mesh.global_transform * mesh.get_aabb()
			box = b if box.size == Vector3.ZERO else box.merge(b)
	return box


func _spawn(plot: Plot, site: Site) -> Node3D:
	var building := model(plot.building.id)
	add_child(building)
	building.position = plot.position
	site.bounds = _bounds[plot.building.id]
	return building


func _plate(plot: Plot) -> MeshInstance3D:
	var plate := PaletteMesh.spawn(self, _open_plate, "Plate")
	plate.position = plot.position + Vector3.UP * plate_height / 2
	plate.scale = Vector3(plot.building.pad.x, plate_height, plot.building.pad.y)
	return plate


# Полоса над стройкой: на апгрейде едет со зданием в слот, над плитой стоит у участка.
func _progress(i: int, site: Site) -> void:
	var left := _state.build[i]
	if left == 0:
		if site.bar:
			site.bar.queue_free()
		site.bar = null
		return
	if site.bar == null:
		var upgrade := site.building != null
		site.bar = Node3D.new()
		site.bar.name = "Progress"
		var parent: Node3D = site.building if upgrade else self
		parent.add_child(site.bar)
		site.bar.position = Vector3.UP * (site.bounds.end.y + bar_lift) if upgrade \
			else _planet.plots[i].position + Vector3.UP * (plate_height + bar_lift)
		site.bar.rotation.y = _bar_yaw # родители без поворота
		PaletteMesh.spawn(site.bar, _bar_back, "Back")
		site.fill = PaletteMesh.spawn(site.bar, _bar_fill, "Fill")
		site.fill.position = Vector3.LEFT * bar_size.x / 2
	var total := _planet.plots[i].building.levels[_state.plots[i]].build_time * Simulation.RATE
	site.fill.scale = Vector3(clampf(1 - left / total, 0, 1), 1, 1)


# Слоты полосы (GDD §2): проекция центра здания на ось разреза, порядок сохраняется,
# перекрытия разводятся зазором. Устье стоит на оси разреза, здания раздвигаются от него.
func _slot() -> void:
	var order: Array[int] = []
	var slot: Array[float] = []
	for i in _sites.size():
		if _sites[i].building:
			order.append(i)
		slot.append(_center(i) if _sites[i].building else 0.0)
	order.sort_custom(func(a: int, b: int) -> bool: return _center(a) < _center(b))
	var anchor := _sites.size() - 1
	var a := order.find(anchor)
	for k in range(a + 1, order.size()):
		var i := order[k]
		var j := order[k - 1]
		slot[i] = maxf(slot[i], slot[j] + _half(j) + slot_gap + _half(i))
	for k in range(a - 1, -1, -1):
		var i := order[k]
		var j := order[k + 1]
		slot[i] = minf(slot[i], slot[j] - _half(j) - slot_gap - _half(i))
	_knots.clear()
	reach = 0.0
	height = 0.0
	for i in order:
		_sites[i].shift = slot[i] - _center(i)
		_knots.append(Vector2(_x(i), _sites[i].shift))
		reach = maxf(reach, absf(slot[i] - slot[anchor]) + _half(i))
		height = maxf(height, _sites[i].bounds.end.y)
	reach += slot_gap


func _center(i: int) -> float:
	return _x(i) + _sites[i].bounds.get_center().x


# Корень на базе по x: участка или устья.
func _x(i: int) -> float:
	return _planet.plots[i].position.x if i < _planet.plots.size() else _planet.mouth.x


func _half(i: int) -> float:
	return _sites[i].bounds.size.x / 2


# Ящики у устья (GDD §6): штабель по crate_row в ряд, ящик на каждые crate_size единиц, меш — при смене числа.
func _sync_crates() -> void:
	var units := 0
	for n in _state.crates:
		units += n
	var count := (units + crate_size - 1) / crate_size
	if count == _shown_crates:
		return
	_shown_crates = count
	var boxes := []
	for i in count:
		boxes.append(PaletteMesh.part(PaletteMesh.cube, Transform3D(Basis.IDENTITY,
			Vector3(i % crate_row, 0.5 + i / (crate_row * crate_row), -(i / crate_row % crate_row)))))
	var mesh := PaletteMesh.build(boxes, 1, 6) # цвет заливки полосы стройки
	if _crates == null:
		_crates = PaletteMesh.spawn(self, mesh, "Crates")
		_crates.position = _planet.mouth + crate_offset
	else:
		_crates.mesh = mesh


# Грузовые дроны (GDD §6) — по unit.pos на высоте полёта; с грузом виден ящик.
func _sync_drones() -> void:
	var n := 0
	for unit in _state.units:
		var def := _planet.units[unit.def]
		if def.type != UnitDef.Type.CARGO:
			continue
		if n == _drones.size():
			_drones.append(model(def.id))
			add_child(_drones[n])
		_drones[n].position = _on_strip(Vector3(unit.pos.x, drone_height, unit.pos.y))
		_drones[n].get_node("Body/Crate").visible = unit.trip.loaded
		n += 1


# Точка базы → на полосе: сдвиг по x — по прямой между сдвигами соседних по x зданий (GDD §2).
func _on_strip(p: Vector3) -> Vector3:
	if _knots.is_empty():
		return p
	var k := 0
	while k < _knots.size() and _knots[k].x < p.x:
		k += 1
	var shift: float
	if k == 0:
		shift = _knots[0].y
	elif k == _knots.size():
		shift = _knots[k - 1].y
	else:
		shift = lerpf(_knots[k - 1].y, _knots[k].y, inverse_lerp(_knots[k - 1].x, _knots[k].x, p.x))
	return p + Vector3.RIGHT * shift * _strip


# Горы за полосой 2D (GDD §2) — заглушка: два ряда ромбов далеко за разрезом, в 3D вне кадра.
func _mountains(mouth: Vector3) -> void:
	for row in 2:
		var rng := RandomNumberGenerator.new()
		rng.seed = row
		var size := 8.0 + 3 * row # дальний ряд выше
		var peaks := []
		var x := -90.0
		while x <= 90:
			var turn := Basis(Vector3.BACK, PI / 4).scaled(Vector3.ONE * size * (0.6 + 0.4 * rng.randf()))
			peaks.append(PaletteMesh.part(PaletteMesh.cube, Transform3D(turn, Vector3(x, 0, 0))))
			x += size * 0.8
		var mesh := PaletteMesh.build(peaks, 1 - row, 7 - row) # ближний ряд красный, дальний блеклый
		PaletteMesh.spawn(self, mesh, "Mountains").position = Vector3(mouth.x, 0, mouth.z - 150 - 50 * row)
