## Враг подземелья (GDD §10, §14): статы родного уровня — первого в PlanetDef.depth_levels, в чьём списке
## enemies он есть; ниже него — × PlanetDef.enemy_scale за уровень. Жук ходит по полу с тяжестью, на стены не лезет.
class_name EnemyDef
extends Resource

@export var id: String
@export var size: Vector2 # коллизия, м
@export var hp: int
@export var damage: int # за удар вплотную
@export var interval: float # между ударами, с
@export var speed: float # м/с
@export var aggro: float # цель ближе этого — идёт к ней, м
@export var loot: ResourceDef # добыча с убийства — кучей на пол под врагом
@export var loot_min: int
@export var loot_max: int
