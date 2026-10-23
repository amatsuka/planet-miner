## Технология (GDD §12, §14). Эффект — модификаторы поверх статов дефов; технология без них
## только открывает юнит («Боевой дрон», «Дрон-шахтёр») — его стадия смотрит, изучена ли она.
class_name TechDef
extends Resource

enum Branch { MINING, COMBAT, LOGISTICS }

@export var id: String
@export var branch: Branch
@export var tier: int # 1…3
@export var requires: Array[TechDef] # внутри ветки; сверх них — только условие тира
@export var cost: Dictionary[ResourceDef, int] # списывается на старте исследования
@export var time: float # с при скорости лаборатории ×1
@export var modifiers: Array[Modifier]
