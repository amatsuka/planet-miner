## Здание (GDD §5, §14). Вид на базе — узел glb (G3), в деф не входит.
class_name BuildingDef
extends Resource

@export var id: String
@export var pad: Vector2 # площадка x × z вокруг корня, м: аватар в неё упирается; ноль — нет
@export var turret: bool # при дефиците энергии берёт свою долю первым (GDD §4)
@export var stats: Dictionary[String, float] # именованные числа, общие для всех уровней: по ним бьют технологии (GDD §14)
@export var levels: Array[BuildingLevel]


## Стат на уровне level (1…): эффект уровня, иначе общий; level 0 — только общий.
func stat(name: String, level: int) -> float:
	if level > 0 and levels[level - 1].effects.has(name):
		return levels[level - 1].effects[name]
	assert(stats.has(name), "%s: нет стата %s на уровне %d" % [id, name, level])
	return stats[name]
