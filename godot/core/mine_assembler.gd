## Сетка шахты из дефов уровней и seed (GDD §9, §16): уровни идут сверху вниз, каждый
## собран из своих ручных шаблонов чанков; верхний ряд уровня ниже первого — сплошная порода (замок:
## пещеры соседних уровней не сообщаются); под устьем по центру — пустой приямок;
## руды разложены по породе каждого уровня. Сетка — Block, [x + y × mine_width].
## Перестановки — RandomNumberGenerator: раскладка по seed с Unity (System.Random) не совпадает.
class_name MineAssembler
extends RefCounted

const Block := DepthLevelDef.Block


static func assemble(planet: PlanetDef, seed_: int) -> Array[int]:
	var cw := planet.chunk_width
	var ch := planet.chunk_height
	assert(cw > 0 and ch > 0 and planet.mine_width % cw == 0,
		"%s: ширина шахты %d не делится на чанки %d×%d" % [planet.id, planet.mine_width, cw, ch])
	var across := planet.mine_width / cw

	var height := 0
	for level in planet.depth_levels:
		height += level.chunk_rows * ch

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
		if top > 0: # замок породой (GDD §9): вниз — только буром нужной твёрдости
			for x in planet.mine_width:
				mine[x + top * planet.mine_width] = Block.ROCK
		top += level.chunk_rows * ch

	for y in planet.pit_depth: # приямок (GDD §9): ниже — порода чанков
		for x in range(planet.mouth_left, planet.mouth_left + planet.mouth_width):
			mine[x + y * planet.mine_width] = Block.EMPTY

	top = 0
	for level in planet.depth_levels:
		_scatter(mine, planet.mine_width, level, top, level.chunk_rows * ch, rng)
		top += level.chunk_rows * ch
	return mine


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
