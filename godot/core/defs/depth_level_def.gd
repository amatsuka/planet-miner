## Уровень глубины шахты (GDD §9, §14).
class_name DepthLevelDef
extends Resource

## Блок шахты. Руды — свои значения: их прочность и ресурс — в OreDef уровня.
enum Block { EMPTY, ROCK, BOULDER, IRON, COPPER }

@export var id: String
@export var chunk_rows: int # высота уровня в рядах чанков
@export var chunks: Array[PackedStringArray] # ручные шаблоны, переставляются по seed; ряды сверху вниз: '#' — порода, '.' — пусто
@export var rock_hp: int
@export var hardness: int # нужная твёрдость бура, для породы и руд уровня
@export var ores: Array[OreDef]
@export var enemies: Array[EnemyDef] # появляются на уровне (GDD §10)
@export var enemy_cap: int # живых около игрока не больше
@export var spawn_interval: float # недостающий появляется раз в столько, с


## Полная прочность блока этого уровня; пусто — 0.
func hp(block: Block) -> int:
	match block:
		Block.EMPTY: return 0
		Block.ROCK: return rock_hp
	for ore in ores:
		if ore.block == block:
			return ore.hp
	assert(false, "%s: нет руды %s" % [id, Block.find_key(block)])
	return 0
