## Аватар (GDD §8): базовые статы до технологий. Числа ощущения (коллизия, тяжесть, углы,
## мёртвая зона, ползание, крюки) — по прототипу M5.5 (25.10.2026), ключ прототипа — поле с тем же смыслом.
class_name AvatarDef
extends Resource

@export var size: Vector2 # коллизия в шахте, м
@export var surface_scale: float # на поверхности та же модель крупнее
@export var speed: float # в шахте по полу, м/с
@export var crawl_speed: float # по стенам и потолку, м/с
@export var surface_speed: float # м/с
@export var jump_height: float # толчок с пола, м; от стены — с той же скоростью к курсору
@export var gravity: float # м/с²
@export var jump_angle: float # курсор от поверхности круче этого угла — толчок, °
@export var dead_zone: float # ближе к курсору аватар стоит, м
@export var stick_speed: float # медленнее — прилипает к поверхности, быстрее — скользит, м/с
@export var air_accel: float # руление в полёте, м/с²
@export var bounce: float # отскок от породы в полёте, доля скорости
@export var hooks: int # крюков одновременно
@export var hook_speed: float # вылет крюка, м/с
@export var hook_drag: float # угасание скорости крюка, 1/с
@export var hook_gravity: float # тяжесть крюка, м/с²
@export var rope_rest: float # трос при зацепе — доля расстояния до крюка
@export var rope_stiffness: float # жёсткость троса-пружины, 1/с²
@export var rope_damping: float # гашение пружины, 1/с
@export var swing_accel: float # раскачка курсором и A/D, м/с²
@export var reel_gain: float # трос колесом и W/S, ×
@export var rope_max_speed: float # предел скорости на тросе, м/с
@export var hook_drain: float # ед. батареи за выстрел крюка
@export var hook_assist: float # помощь прицелу: конус, ±°
@export var drill_damage: int # за удар
@export var drill_rate: float # ударов в секунду
@export var drill_hardness: int
@export var backpack: int # единиц ресурса
@export var battery: float
@export var drill_drain: float # ед. батареи в секунду бурения
@export var charge: float # зарядка на поверхности, ед./с
@export var hp: int
@export var armor: float # доля входящего урона, которую гасит броня
@export var heal: float # лечение на поверхности, HP/с
@export var respawn: float # погибший возрождается на базе у устья через, с
@export var death_pile: float # рюкзак погибшего лежит кучей, с
@export var blaster_damage: int # за выстрел
@export var blaster_rate: float # выстрелов в секунду
@export var blaster_range: float # м
@export var shot_drain: float # ед. батареи за выстрел
