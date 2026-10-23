## Участок базы: на нём строится только своё здание (GDD §5).
class_name Plot
extends Resource

@export var building: BuildingDef
@export var position: Vector3 # центр bounds здания на земле, мир Godot (z Unity с обратным знаком)
@export var unlock: int # уровень ЦК, с которого участок открыт (GDD §5)
@export var start: int # уровень здания в начале партии, 0 — пусто
