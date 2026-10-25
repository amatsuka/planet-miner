## Юнит Дрон-хаба (GDD §6, §14): модели Mk I…; модель не выше drone_hub.mk уровня хаба.
## Вид — узел glb (G3), в деф не входит.
class_name UnitDef
extends Resource

## Шахтёры, подъёмные и боевые дроны делят слоты хаба, грузовые и буровые — свой счёт (GDD §6).
enum Type { CARGO, MINER, RIG, COMBAT, LIFT }

@export var id: String
@export var type: Type
@export var tech: TechDef # открывает юнит; пусто — открыт с хабом
@export var power: float # ⚡ за юнит: минус — потребление (дрон в подземелье −1, GDD §4)
@export var mk: Array[UnitMk]


## Стат модели mk (1…).
func stat(name: String, mk_: int) -> float:
	assert(mk[mk_ - 1].stats.has(name), "%s: нет стата %s у Mk %d" % [id, name, mk_])
	return mk[mk_ - 1].stats[name]
