## Единственное состояние партии (GDD §16): только id и числа, без узлов Godot.
## Массивы — Array, а не Packed*: их передают и меняют по ссылке, как в C#.
class_name GameState
extends RefCounted

const Block := DepthLevelDef.Block

## Где аватар: на базе или в шахте (GDD §2).
enum Place { SURFACE, MINE }

## Точки рейсов грузовых дронов на базе.
enum Spot { HUB, CRATES, STORAGE, SMELTER }

var tick: int
var width: int # шахта, блоков в ряду
var mine: Array[int] # Block, [x + y × width]: x слева направо, y — ряд от поверхности вниз
var hp: Array[int] # прочность блоков mine; пусто — 0
var storage: Array[int] # склад по PlanetDef.resources
var plots: Array[int] # уровень здания на участке PlanetDef.plots[i], 0 — участок пуст
var build: Array[int] # осталось тиков стройки на участке до уровня plots[i] + 1; 0 — не строится
var laying := -1 # участок, у которого идёт закладка (GDD §5); −1 — нет
var lay_ticks: int # сколько тиков она идёт
var avatar := AvatarState.new()
var piles: Array[Pile] = [] # руда на полу шахты
var lines: Array[Line] = [] # плавильня: сколько линий даёт её верхний уровень, работают первые по текущему
var research := -1 # изучается: индекс в PlanetDef.techs; −1 — ничего (GDD §12)
var research_done: float # изучено секунд при скорости лаборатории ×1
var researched: Array[bool] # по PlanetDef.techs
var units: Array[Unit] = [] # юниты Дрон-хаба (GDD §6)
var assembly := -1 # хаб собирает: индекс в PlanetDef.units; −1 — ничего
var assembly_mk: int # какую модель
var assembly_unit := -1 # апгрейд: индекс в units; −1 — новый юнит
var assembly_done: float # собрано секунд при K = 1
var crates: Array[int] # поднятое из шахты ждёт у устья ящиками, по PlanetDef.resources (GDD §6)
var enemies: Array[Enemy] = [] # враги подземелья (GDD §10)
var spawn_wait: float # недостающий враг около аватара ждёт появления столько, с
var rng := RandomNumberGenerator.new() # спавн и добыча врагов — по seed партии
# Метрики плейтеста (GDD §15).
var mine_ticks: int # аватар не на базе
var deficit_ticks: int # выработка меньше потребления
var sortie_tick: int # тик, когда началась последняя вылазка
# Поток дронов (GDD §6, §15) — для бота экономики: ед. за партию.
var mined: int # шахтёры разбили рудных блоков на столько единиц
var lifted: int # подъёмные подняли в ящики у устья
var hauled: int # грузовые сдали получателям

## Рядов шахты.
var height: int:
	get: return mine.size() / width


## Новая партия: стартовый набор зданий GDD §5 — по Plot.start.
func _init(planet: PlanetDef, seed_: int) -> void:
	var n := planet.resources.size()
	for p in planet.plots:
		plots.append(p.start)
	build = _zeros(planet.plots.size())
	for r in planet.resources:
		storage.append(r.start)
	avatar.pos = Vector2(planet.mouth.x, planet.mouth.z) # на базе у устья, как после подъёма (GDD §2)
	avatar.battery = planet.avatar.battery
	avatar.hp = planet.avatar.hp
	rng.seed = seed_
	avatar.backpack = _zeros(n)
	for t in planet.techs:
		researched.append(false)
	crates = _zeros(n)
	var smelter := planet.smelter.building
	for i in int(smelter.stat("lines", smelter.levels.size())): # рецепт по умолчанию: линия 1 — первый, 2 — второй
		var line := Line.new()
		line.recipe = i % planet.recipes.size()
		lines.append(line)

	width = planet.mine_width
	mine = MineAssembler.assemble(planet, seed_)
	hp = _zeros(mine.size())
	for y in height:
		var level := planet.level_at(y)
		for x in width:
			hp[cell(x, y)] = level.hp(mine[cell(x, y)])


## Индекс блока (x, y) в mine и hp.
func cell(x: int, y: int) -> int:
	return x + y * width


## До какой глубины бурится (GDD §9): низ последнего подряд сверху уровня, породу которого берёт бур.
func drill_depth(planet: PlanetDef) -> int:
	var bottom := 0
	for l in planet.depth_levels:
		if l.hardness > drill_hardness(planet):
			break
		bottom += l.chunk_rows * planet.chunk_height
	return bottom


func drill_hardness(planet: PlanetDef) -> float:
	return modified(planet, "avatar", "drill_hardness", planet.avatar.drill_hardness)


## Рюкзак аватара после технологий (GDD §8, §12).
func backpack(planet: PlanetDef) -> int:
	return int(modified(planet, "avatar", "backpack", planet.avatar.backpack))


## Полное HP аватара после технологий (GDD §8, §12).
func max_hp(planet: PlanetDef) -> float:
	return modified(planet, "avatar", "hp", planet.avatar.hp)


## Нет породы на отрезке from → to по сетке шахты: клетки, которые он пересекает, пусты (луч бластера, GDD §8).
func sees(from: Vector2, to: Vector2) -> bool:
	var c := Vector2i(from.floor())
	var end := Vector2i(to.floor())
	var d := to - from
	var step := Vector2i(int(signf(d.x)), int(signf(d.y)))
	var span := Vector2(absf(1 / d.x) if d.x != 0 else INF, absf(1 / d.y) if d.y != 0 else INF) # доля отрезка на клетку
	var next := Vector2(
		((c.x + 1 - from.x) if d.x > 0 else (from.x - c.x)) * span.x if d.x != 0 else INF,
		((c.y + 1 - from.y) if d.y > 0 else (from.y - c.y)) * span.y if d.y != 0 else INF)
	for i in absi(end.x - c.x) + absi(end.y - c.y): # потолок: клеток между концами не больше
		var axis := 0 if next.x < next.y else 1
		next[axis] += span[axis]
		c[axis] += step[axis]
		if c.x < 0 or c.y < 0 or c.x >= width or c.y >= height or mine[cell(c.x, c.y)] != Block.EMPTY:
			return false
	return true


## Сколько ещё влезет в рюкзак.
func backpack_free(planet: PlanetDef) -> int:
	var free_ := backpack(planet)
	for n in avatar.backpack:
		free_ -= n
	return free_


## Под разбитым блоком могла открыться пустота — руда над ней падает до пола.
func drop_piles() -> void:
	for p in piles:
		while p.cell.y + 1 < height and mine[cell(p.cell.x, p.cell.y + 1)] == Block.EMPTY:
			p.cell.y += 1


## Стат «def.stat» после изученных технологий (GDD §12, §14): к value — сумма add, потом
## произведение mul.
func modified(planet: PlanetDef, def: String, stat: String, value: float) -> float:
	var mul := 1.0
	var key := def + "." + stat
	for i in researched.size():
		if researched[i]:
			for m in planet.techs[i].modifiers:
				if m.stat == key:
					if m.op == Modifier.Op.ADD:
						value += m.value
					else:
						mul *= m.value
	return value * mul


func affordable(planet: PlanetDef, cost: Dictionary[ResourceDef, int]) -> bool:
	for r in cost:
		if storage[planet.resources.find(r)] < cost[r]:
			return false
	return true


func pay(planet: PlanetDef, cost: Dictionary[ResourceDef, int]) -> void:
	for r in cost:
		storage[planet.resources.find(r)] -= cost[r]


func level(planet: PlanetDef, plot: Plot) -> int:
	return plots[planet.plots.find(plot)]


static func _zeros(n: int) -> Array[int]:
	var a: Array[int] = []
	a.resize(n)
	a.fill(0)
	return a


## Аватар (GDD §8). Позиция — в координатах мира, где он сейчас: на базе — центр на земле (x, z);
## в шахте — левый верхний угол коллизии: x вправо от левого края, y — глубина вниз
## от поверхности, м.
class AvatarState:
	var place: Place
	var pos: Vector2
	var vel: Vector2 # м/с, в осях pos
	var stuck: bool # прилип к поверхности в шахте (GDD §8)
	var face: Vector2i # грань, к которой прилип: нормаль от неё к аватару; ноль — не прилип
	var crawl: Vector2 # ползёт вдоль face: единичное направление; ноль — стоит
	var carry: Vector2 # за наружным углом — ход по новой грани, пока ввод тот же; ноль — нет
	var carry_wish: Vector2 # куда тянули клавиши на повороте
	var no_stick: float # после толчка не липнет, с
	var hooks: Array[Hook] = [] # крюки в шахте, старые — первыми
	var grab: bool # крюки отцеплены: прилипнет к первой поверхности на любой скорости (GDD §8)
	var battery: float
	var hp: float
	var respawn: float # погиб: столько с до возрождения на базе; 0 — жив (GDD §8)
	var reload: float # бластер: до следующего выстрела, с
	var shot: Vector2 # куда бил последний выстрел, координаты шахты
	var shot_tick := -1 # тик последнего выстрела; −1 — не стрелял
	var backpack: Array[int] # по PlanetDef.resources
	var drill: Vector2i # блок под буром
	var drill_ticks: int # сколько тиков его бурим
	var armed: bool # устье взведено: аватар отошёл от него после подъёма (GDD §2)
	var fetched: bool # взял у склада руду для плавильни: не сдаёт рюкзак, пока не отошёл (GDD §3)


## Крюк аватара в шахте (GDD §8): летит, держится за блок или возвращается, отцепленный. Координаты — как AvatarState.pos.
class Hook:
	enum Stage { FLY, ON, BACK }

	var stage: Stage
	var button: int # кто держит: 0 — левая кнопка, 1 — правая
	var pos: Vector2
	var vel: Vector2 # м/с, в полёте
	var age: float # с в полёте
	var rope: float # длина покоя троса, м
	var cell: Vector2i # блок, за который зацепился


## Руда на полу шахты: лежит в клетке, пока её не подберут (GDD §6, §8).
class Pile:
	var cell: Vector2i
	var resource: int # индекс в PlanetDef.resources
	var amount: int
	var dropped: bool # выброшена из рюкзака: аватар её не подбирает, только подъёмные дроны
	var expires: int # тик, когда исчезнет (рюкзак погибшего, GDD §8); 0 — лежит, пока не подберут

	func _init(cell_: Vector2i, resource_: int, amount_: int, dropped_ := false) -> void:
		cell = cell_
		resource = resource_
		amount = amount_
		dropped = dropped_


## Враг подземелья (GDD §10). Позиция — как AvatarState.pos в шахте: левый верхний угол коллизии.
class Enemy:
	var def: int # индекс в PlanetDef.enemies
	var scale: float # × HP и урону: уровень ниже родного
	var hp: float
	var pos: Vector2
	var vel: Vector2 # м/с
	var cooldown: float # до следующего удара, с
	var hit_tick := -1 # тик последнего попадания — вспышка вида; −1 — не попадали


## Линия плавильни (GDD §3): рецепт, буферы руды и продукта, ход текущей партии.
class Line:
	var recipe: int # индекс в PlanetDef.recipes
	var input: int # руды во входе
	var output: int # продукта в выходе
	var progress: float # секунд партии при скорости ×1


## Юнит Дрон-хаба (GDD §6): модель; у шахтёра — назначение из меню хаба и блок, у грузового и подъёмного — рейс.
class Unit:
	var def: int # индекс в PlanetDef.units
	var mk: int # 1…
	var level: int # шахтёр: индекс в PlanetDef.depth_levels
	var ore: int # шахтёр: индекс в PlanetDef.resources
	var cell := Vector2i(-1, -1) # шахтёр: блок, который бурит; подъёмный: клетка кучи рейса; (−1, −1) — нет
	var progress: float # шахтёр: секунд на этом блоке при K = 1
	var pos: Vector2 # грузовой: x, z базы; подъёмный: центр в шахте, как AvatarState.pos
	var trip := Trip.new() # грузовой и подъёмный
	var path: Array[Vector2i] = [] # подъёмный: клетки пути по пустоте, ближняя — первой


## Рейс грузового дрона (GDD §6): один ресурс от from к to; amount 0 — рейса нет, летит в хаб.
## У подъёмного from и to — HUB, грузовые таких точек не спрашивают: рейс — от кучи cell к устью.
class Trip:
	var from: Spot
	var to: Spot
	var line: int # линия плавильни, если from или to — она
	var resource: int # индекс в PlanetDef.resources
	var amount: int # не взял — сколько заявлено, взял — сколько везёт
	var loaded: bool
