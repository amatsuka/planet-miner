## Уровень здания (GDD §5).
class_name BuildingLevel
extends Resource

@export var cost: Dictionary[ResourceDef, int] # пусто — только стартовое (GDD §5)
@export var build_time: float # с
@export var power: float # ⚡: плюс — выработка, минус — потребление (GDD §4)
@export var effects: Dictionary[String, float] # только то, что меняется от уровня к уровню
