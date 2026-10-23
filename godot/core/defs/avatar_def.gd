## Аватар (GDD §8): базовые статы до технологий. Числа ощущения (коллизия, тяжесть, углы,
## мёртвая зона) — стартовые, правятся по плейтесту.
class_name AvatarDef
extends Resource

@export var size: Vector2 # коллизия в шахте, м
@export var surface_scale: float # на поверхности та же модель крупнее
@export var speed: float # в шахте, м/с
@export var surface_speed: float # м/с
@export var jump_height: float # м
@export var gravity: float # м/с²
@export var jump_angle: float # курсор выше аватара круче этого угла к горизонту — прыжок, °
@export var dead_zone: float # ближе к курсору аватар стоит, м
@export var wall_push: float # отскок толкает от стены на скорости хода, с
@export var drill_damage: int # за удар
@export var drill_rate: float # ударов в секунду
@export var drill_hardness: int
@export var backpack: int # единиц ресурса
@export var battery: float
@export var drill_drain: float # ед. батареи в секунду бурения
@export var hp: int
@export var armor: float # доля входящего урона, которую гасит броня
