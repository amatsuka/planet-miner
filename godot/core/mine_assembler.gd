## Сетка шахты из дефов уровней и seed (GDD §9, §16): уровни идут сверху вниз, каждый
## собран из своих ручных шаблонов чанков; по центру прорезан ствол лифта до его глубины;
## руды разложены по породе каждого уровня. Сетка — Block, [x + y × mine_width].
## Перестановки — RandomNumberGenerator: раскладка по seed с Unity (System.Random) не совпадает.
class_name MineAssembler
extends RefCounted

const Block := DepthLevelDef.Block


static func assemble(planet: PlanetDef, seed_: int, shaft_depth: int) -> Array[int]:
	var cw := planet.chunk_width
	var ch := planet.chunk_height
	assert(cw > 0 and ch > 0 and planet.mine_width % cw == 0,
		"%s: ширина шахты %d не делится на чанки %d×%d" % [planet.id, planet.mine_width, cw, ch])
	var across := planet.mine_width / cw

	var height := 0
	for level in planet.depth_levels:
		height += level.chunk_rows * ch
	assert(shaft_depth <= height, "%s: ствол %d м глубже шахты %d м" % [planet.id, shaft_depth, height])

	var mine: Array[int] = []
	mine.resize(planet.mine_width * height)
	mine.fill(Block.EMPTY)
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_
	var top := 0
	for level in planet.depth_levels:
		var slots := level.chunk_rows * across
		var deck := _deal(level, slots, rng)
		for i in slots:
			_stamp(mine, planet.mine_width, level, deck[i], (i % across) * cw, top + (i / across) * ch, cw, ch)
		top += level.chunk_rows * ch

	dig_shaft(mine, planet, 0, shaft_depth, true)

	top = 0
	for level in planet.depth_levels:
		_scatter(mine, planet.mine_width, level, top, level.chunk_rows * ch, rng)
		top += level.chunk_rows * ch
	return mine


## Ствол (GDD §9) с глубины from до depth: внутри пусто; у станции проём в обеих стенках — ряд
## над её полом, где стоит аватар, приехавший на клети. Станция 0 — поверхность. Стенки между
## проёмами при сборке (walls) — порода; при углублении — как есть: пробитая стенка тоже вход
## в клеть (GDD §5), а залить породой место, где стоит аватар, нельзя.
static func dig_shaft(mine: Array[int], planet: PlanetDef, from: int, depth: int, walls: bool) -> void:
	var step := int(planet.lift.building.stat("station_step", 0))
	var w := planet.mine_width
	var left := planet.shaft_left - 1
	var right := left + planet.shaft_width + 1
	for y in range(from, depth):
		for x in range(left + 1, right):
			mine[x + y * w] = Block.EMPTY
		var door := (y + 1) % step == 0
		if door or walls:
			mine[left + y * w] = Block.EMPTY if door else Block.ROCK
			mine[right + y * w] = Block.EMPTY if door else Block.ROCK


# Шаблоны «переставляются» (GDD §9): колода из повторов шаблонов на все места,
# перемешанная целиком, — повторов нет, пока шаблонов хватает на все места.
static func _deal(level: DepthLevelDef, slots: int, rng: RandomNumberGenerator) -> Array[int]:
	var n := level.chunks.size()
	assert(n > 0, "%s: нет шаблонов чанков" % level.id)
	var deck: Array[int] = []
	for i in (slots + n - 1) / n * n:
		deck.append(i % n)
	_shuffle(deck, rng)
	return deck


static func _stamp(mine: Array[int], w: int, level: DepthLevelDef, index: int, left: int, top: int, cw: int, ch: int) -> void:
	var rows := level.chunks[index]
	assert(rows.size() == ch and Array(rows).all(func(r: String) -> bool: return r.length() == cw),
		"%s, чанк %d: нужен размер %d×%d" % [level.id, index, cw, ch])
	for y in ch:
		for x in cw:
			var c := rows[y][x]
			assert(c == "#" or c == ".", "%s, чанк %d: неизвестный блок '%s'" % [level.id, index, c])
			mine[left + x + (top + y) * w] = Block.ROCK if c == "#" else Block.EMPTY


# Руды — точной долей от породы уровня (GDD §9): клетки породы перемешаны по seed,
# первые share × N становятся первой рудой, следующие — второй и т. д.
static func _scatter(mine: Array[int], w: int, level: DepthLevelDef, top: int, height: int, rng: RandomNumberGenerator) -> void:
	var rock: Array[int] = []
	for i in range(top * w, (top + height) * w):
		if mine[i] == Block.ROCK:
			rock.append(i)
	_shuffle(rock, rng)

	var next := 0
	for ore in level.ores:
		var count := roundi(ore.share * rock.size()) # от нуля на половине, как MidpointRounding.AwayFromZero
		assert(ore.block > Block.ROCK and next + count <= rock.size(),
			"%s: руда %d не блок руды или доли больше 1" % [level.id, ore.block])
		for i in range(next, next + count):
			mine[rock[i]] = ore.block
		next += count


static func _shuffle(list: Array[int], rng: RandomNumberGenerator) -> void:
	for i in range(list.size() - 1, 0, -1):
		var j := rng.randi_range(0, i)
		var t := list[i]
		list[i] = list[j]
		list[j] = t
