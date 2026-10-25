## Модель юнита (GDD §6).
class_name UnitMk
extends Resource

@export var cost: Dictionary[ResourceDef, int]
@export var build_time: float # с при K = 1
@export var hp: int
@export var stats: Dictionary[String, float] # грузовой и подъёмный: capacity (ед. за рейс), speed (м/с); шахтёр: rate (ед./мин), hardness
