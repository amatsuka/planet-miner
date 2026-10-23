## Намерение игрока на тик (GDD §8): держит ли кнопку или палец и где курсор — в координатах мира аватара.
class_name AvatarIntent
extends RefCounted

var held: bool
var target: Vector2


func _init(held_ := false, target_ := Vector2.ZERO) -> void:
	held = held_
	target = target_


## Куда тянет курсор от центра аватара (GDD §8): x — вбок (−1, 0, 1); y — курсор круче угла
## прыжка: −1 выше, 1 ниже. Ближе мёртвой зоны или не держит — никуда.
func aim(center: Vector2, def: AvatarDef) -> Vector2i:
	var d := target - center
	if not held or d.length() <= def.dead_zone:
		return Vector2i.ZERO
	var slope := absf(d.x) * tan(deg_to_rad(def.jump_angle))
	return Vector2i(int(signf(d.x)) if absf(d.x) > def.dead_zone else 0, -1 if -d.y > slope else 1 if d.y > slope else 0)
