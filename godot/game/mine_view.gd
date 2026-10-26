## Разрез шахты (GDD §2, §9, §16): блоки — кубы-заглушки в палитре базы, по мешу на ячейку палитры,
## уровня в плоскости разреза; лежащая руда — кубик цвета своей руды. Сетка разошлась с показанной —
## меши пересобираются. Устье — по центру шахты, плоскость разреза проходит через него; ниже того,
## что можно бурить, — темнота (GDD §9). Шахтёр стоит в пустой клетке рядом со своим блоком, бурить
## нечего — висит у устья; подъёмный — где летит, с грузом под ним голубой луч-трос и кусок руды её цвета
## (GDD §6, `docs/art/README.md` §8). Враг — бокс в тон породы родного уровня с красными глазами, над раненым — красные
## сегменты HP, попадание — белая вспышка; выстрел бластера — голубой штрих от аватара к цели (GDD §8, §10, `docs/art/README.md` §9, §10).
class_name MineView
extends Node3D

const Block := DepthLevelDef.Block
const WIDE := 100.0 # крышка, задник и темнота шире кадра 2D, но внутри земли базы (120 м)
const PILE_SIZE := 0.4
const MINER_SIZE := 0.5 # дрон с винтами ≈2.1 м → в блок
const MINER_TILT := 60.0 # сбоку дрон — полоска: верхом к камере, °
const BEAM := Vector3(0.06, 0.35, 0.06) # луч-трос подъёмного: от центра дрона вниз, в своей клетке, м
const CHUNK := 0.2 # кусок руды на конце луча, м
const BEAM_CELL := Vector2i(5, 6) # голубой визора, как путь крюка
const ENEMY_DEPTH := 0.8 # толщина бокса врага к камере, м
const EYE := Vector3(0.1, 0.08, 0.04) # глаз на передней грани, м
const SEGMENTS := 5 # строка HP над раненым
const SEGMENT := Vector3(0.14, 0.06, 0.04) # сегмент HP, м; между ними — зазор в треть сегмента
const FLASH := 4 # тиков белой вспышки после попадания
const STREAK := 3 # тиков держится штрих выстрела
const STREAK_WIDTH := 0.06 # м
const SHOT_CELL := Vector2i(5, 6) # голубой нашей техники, как путь крюка
const AROUND: Array[Vector2i] = [Vector2i(1, 0), Vector2i(0, -1), Vector2i(0, 1), Vector2i(-1, 0)] # x — к устью; −1 — ряд выше

# Ячейка палитры по уровню и Block: порода L1 — тёмный камень холмов, L2 — базальт, сланцево-серый;
# глыба — серая, железо — ржавое, медь — медно-терракотовая.
const CELLS := [
	[Vector2i.ZERO, Vector2i(2, 7), Vector2i(7, 7), Vector2i(4, 7), Vector2i(1, 7)],
	[Vector2i.ZERO, Vector2i(5, 7), Vector2i(7, 7), Vector2i(4, 7), Vector2i(1, 7)],
]

var _state: GameState
var _planet: PlanetDef
var _surface: SurfaceView # модели шахтёров
var _layers := {} # ячейка палитры → MeshInstance3D
var _shown: Array[int]
var _piles := [] # [клетка, ресурс] показанных куч
var _lid: MeshInstance3D
var _dark: MeshInstance3D
var _miners: Array[Node3D] = [] # по шахтёрам в state.units по порядку
var _lifts: Array[Node3D] = [] # по подъёмным в state.units по порядку: Drone, Beam, Chunk
var _chunks := {} # ячейка палитры → меш куска руды
var _enemies: Array[Node3D] = [] # по state.enemies по порядку: Body, Eyes, Hp
var _bodies := {} # индекс PlanetDef.enemies → меш тела
var _shot: MeshInstance3D
# Красного в палитре нет — красное и вспышка своим материалом цветом `docs/art/README.md` §2 (решение 26.10.2026).
var _red := _unshaded(Color("#ff3a3a"))
var _white := _unshaded(Color.WHITE)


func bind(state: GameState, planet: PlanetDef, surface: SurfaceView) -> void:
	_state = state
	_planet = planet
	_surface = surface
	var width := state.width
	position = Vector3(planet.mouth.x - width / 2.0, 0, planet.mouth.z)
	_build()

	var wall := PaletteMesh.part(PaletteMesh.quad,
		Transform3D(Basis.from_scale(Vector3(WIDE, state.height, 1)), Vector3(width / 2.0, -state.height / 2.0, 0)))
	# Задник за разрезом: в приямке и пещерах видна тёмная порода, а не небо.
	PaletteMesh.spawn(self, PaletteMesh.build([wall], 7, 6), "Backdrop").position = Vector3(0, 0, -0.6)
	# Крышка грунта перед разрезом: закрывает шахту, пока база в 3D; на раскрытии уходит вниз.
	_lid = PaletteMesh.spawn(self, PaletteMesh.build([wall], 0, 7), "Lid")
	# Темнота перед разрезом ниже того, что можно бурить (GDD §9); верх — на нуле, двигает sync.
	var box := Transform3D(Basis.from_scale(Vector3(WIDE, WIDE, 1)), Vector3(width / 2.0, -WIDE / 2, 0))
	_dark = PaletteMesh.spawn(self, PaletteMesh.build([PaletteMesh.part(PaletteMesh.quad, box)], 2, 5), "Dark")
	open(0, 0)
	_shot = PaletteMesh.spawn(self, PaletteMesh.build([PaletteMesh.part(PaletteMesh.cube)], SHOT_CELL.x, SHOT_CELL.y), "Shot")


## Координаты шахты (x вправо, y — глубина вниз) → мир.
func to_world(p: Vector2) -> Vector3:
	return position + Vector3(p.x, -p.y, 0)


## Точка мира на плоскости разреза → координаты шахты.
func to_mine(world: Vector3) -> Vector2:
	return Vector2(world.x - position.x, position.y - world.y)


## Раскрытие разреза (GDD §2, фаза 3): open 0 — крышка у поверхности, 1 — опущена на depth и снята.
func open(t: float, depth: float) -> void:
	_lid.visible = t < 1
	_lid.position = Vector3(0, -t * depth, 0.6)


## Встаёт по состоянию: точка входа зовёт после тика.
func sync() -> void:
	if _changed():
		_build()
	_dark.position = Vector3(0, -_state.drill_depth(_planet), 0.7) # Бур II её сдвигает
	_sync_miners()
	_sync_lifts()
	_sync_enemies()
	_sync_shot()


func _sync_enemies() -> void:
	while _enemies.size() > _state.enemies.size():
		_enemies.pop_back().queue_free()
	for i in _state.enemies.size():
		var e := _state.enemies[i]
		var def := _planet.enemies[e.def]
		if i == _enemies.size():
			_enemies.append(_enemy())
		var node := _enemies[i]
		var body: MeshInstance3D = node.get_node("Body")
		if not _bodies.has(e.def):
			var cell: Vector2i = CELLS[_planet.home(def)][Block.ROCK]
			_bodies[e.def] = PaletteMesh.build([PaletteMesh.part(PaletteMesh.cube,
				Transform3D(Basis.from_scale(Vector3(def.size.x, def.size.y, ENEMY_DEPTH))))], cell.x, cell.y)
		body.mesh = _bodies[e.def]
		body.material_override = _white if e.hit_tick >= 0 and _state.tick - e.hit_tick < FLASH else PaletteMesh.PALETTE
		node.position = Vector3(e.pos.x + def.size.x / 2, -e.pos.y - def.size.y / 2, 0)
		node.get_node("Eyes").position = Vector3(0, def.size.y / 4, ENEMY_DEPTH / 2)
		var hp: Node3D = node.get_node("Hp")
		var whole := def.hp * e.scale
		hp.visible = e.hp < whole
		hp.position = Vector3(0, def.size.y / 2 + SEGMENT.y * 2, 0)
		for s in SEGMENTS:
			hp.get_child(s).visible = s < ceili(SEGMENTS * e.hp / whole)


# Тело — меш ставит _sync_enemies, два красных глаза, строка сегментов HP по центру.
func _enemy() -> Node3D:
	var root := Node3D.new()
	PaletteMesh.spawn(root, null, "Body")
	var eyes := Node3D.new()
	eyes.name = "Eyes"
	for side in [-1, 1]:
		eyes.add_child(_box(EYE, _red, Vector3(side * EYE.x, 0, 0)))
	root.add_child(eyes)
	var hp := Node3D.new()
	hp.name = "Hp"
	var pitch := SEGMENT.x * 4 / 3
	for s in SEGMENTS:
		hp.add_child(_box(SEGMENT, _red, Vector3((s - (SEGMENTS - 1) / 2.0) * pitch, 0, 0)))
	root.add_child(hp)
	add_child(root)
	return root


# Штрих выстрела: куб, растянутый от центра аватара до цели.
func _sync_shot() -> void:
	var a := _state.avatar
	_shot.visible = a.shot_tick >= 0 and _state.tick - a.shot_tick < STREAK and a.place == GameState.Place.MINE
	if not _shot.visible:
		return
	var from := a.pos + _planet.avatar.size / 2
	var line := a.shot - from
	_shot.transform = Transform3D(Basis(Vector3.BACK, -line.angle()) * Basis.from_scale(Vector3(line.length(), STREAK_WIDTH, STREAK_WIDTH)),
		Vector3(from.x + line.x / 2, -from.y - line.y / 2, 0.5))


static func _box(size: Vector3, material: Material, at: Vector3) -> MeshInstance3D:
	var mesh := BoxMesh.new()
	mesh.size = size
	var node := MeshInstance3D.new()
	node.mesh = mesh
	node.material_override = material
	node.position = at
	return node


static func _unshaded(color: Color) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.albedo_color = color
	return material


func _sync_miners() -> void:
	var n := 0
	for unit in _state.units:
		var def := _planet.units[unit.def]
		if def.type != UnitDef.Type.MINER:
			continue
		if n == _miners.size():
			var miner := _surface.model(def.id)
			miner.scale = Vector3.ONE * MINER_SIZE
			miner.rotation_degrees.x = MINER_TILT
			add_child(miner)
			_miners.append(miner)
		var spot := _spot(unit)
		_miners[n].position = Vector3(spot.x, -spot.y, 0)
		n += 1


func _sync_lifts() -> void:
	var n := 0
	for unit in _state.units:
		var def := _planet.units[unit.def]
		if def.type != UnitDef.Type.LIFT:
			continue
		if n == _lifts.size():
			_lifts.append(_lift(def.id))
		var lift := _lifts[n]
		lift.position = Vector3(unit.pos.x, -unit.pos.y, 0)
		var chunk: MeshInstance3D = lift.get_node("Chunk")
		lift.get_node("Beam").visible = unit.trip.loaded
		chunk.visible = unit.trip.loaded
		if unit.trip.loaded:
			var cell: Vector2i = CELLS[_level(unit.cell.y)][_ore_of(unit.trip.resource)]
			if not _chunks.has(cell):
				_chunks[cell] = PaletteMesh.build([PaletteMesh.part(PaletteMesh.cube, Transform3D(Basis.from_scale(Vector3.ONE * CHUNK)))], cell.x, cell.y)
			chunk.mesh = _chunks[cell]
		n += 1


# Дрон в размер шахтёра, под ним луч-трос и кусок руды — их цвет и видимость ставит _sync_lifts.
func _lift(id: String) -> Node3D:
	var root := Node3D.new()
	var drone := _surface.model(id)
	drone.name = "Drone"
	drone.scale = Vector3.ONE * MINER_SIZE
	drone.rotation_degrees.x = MINER_TILT
	root.add_child(drone)
	PaletteMesh.spawn(root, PaletteMesh.build([PaletteMesh.part(PaletteMesh.cube, Transform3D(Basis.from_scale(BEAM),
		Vector3.DOWN * BEAM.y / 2))], BEAM_CELL.x, BEAM_CELL.y), "Beam")
	PaletteMesh.spawn(root, null, "Chunk").position = Vector3.DOWN * BEAM.y
	add_child(root)
	return root


# Пустая клетка у блока: сначала со стороны устья, потом сверху, снизу, с другой стороны.
func _spot(unit: GameState.Unit) -> Vector2:
	var mouth := _planet.mouth_left + _planet.mouth_width / 2.0
	var c := unit.cell
	if c.x >= 0:
		var toward := 1 if c.x < mouth else -1
		for side in AROUND:
			var e := c + Vector2i(side.x * toward, side.y)
			if e.x >= 0 and e.y >= 0 and e.x < _state.width and e.y < _state.height \
					and _state.mine[_state.cell(e.x, e.y)] == Block.EMPTY:
				return Vector2(e) + Vector2.ONE * 0.5
		return Vector2(c) + Vector2.ONE * 0.5
	return Vector2(mouth, 0.5)


# Количество руды в куче вида не меняет — сравниваются только клетки и ресурсы.
func _changed() -> bool:
	if _piles.size() != _state.piles.size():
		return true
	for i in _piles.size():
		if _piles[i] != [_state.piles[i].cell, _state.piles[i].resource]:
			return true
	return _shown != _state.mine


# ponytail: пересборка всей сетки на каждый разбитый блок — L1–L2 (32×60) за 9 мс; на 32×120 (M8) мерить
# и, если дорого, пересобирать по чанкам.
func _build() -> void:
	_shown = _state.mine.duplicate()
	_piles.clear()
	for p in _state.piles:
		_piles.append([p.cell, p.resource])

	var parts := {}
	for cell in _layers:
		parts[cell] = [] # опустевшая ячейка — пустой меш
	for y in _state.height:
		var cells: Array = CELLS[_level(y)]
		for x in _state.width:
			var block := _shown[_state.cell(x, y)]
			if block != Block.EMPTY:
				_add(parts, cells[block], PaletteMesh.part(PaletteMesh.cube, Transform3D(Basis.IDENTITY, Vector3(x + 0.5, -y - 0.5, 0))))
	for p in _state.piles: # кубик на полу клетки, цветом руды, из которой выпал
		_add(parts, CELLS[_level(p.cell.y)][_ore_of(p.resource)], PaletteMesh.part(PaletteMesh.cube, Transform3D(
			Basis.from_scale(Vector3.ONE * PILE_SIZE), Vector3(p.cell.x + 0.5, -p.cell.y - 1 + PILE_SIZE / 2, 0))))
	for cell in parts:
		var mesh := PaletteMesh.build(parts[cell], cell.x, cell.y)
		if _layers.has(cell):
			_layers[cell].mesh = mesh
		else:
			_layers[cell] = PaletteMesh.spawn(self, mesh, "Layer %d %d" % [cell.x, cell.y])


static func _add(parts: Dictionary, cell: Vector2i, part: Array) -> void:
	if not parts.has(cell):
		parts[cell] = []
	parts[cell].append(part)


func _level(y: int) -> int:
	return _planet.depth_levels.find(_planet.level_at(y))


# Руда могла упасть на другой уровень — блок ищется по всем. У продукта плавильни, выброшенного из рюкзака,
# руды нет — кубик цвета породы.
func _ore_of(resource: int) -> DepthLevelDef.Block:
	for level in _planet.depth_levels:
		for ore in level.ores:
			if ore.resource == _planet.resources[resource]:
				return ore.block
	return Block.ROCK
