## Намерение игрока на тик (GDD §8): держит ли ход — кнопку, палец или клавиши — и куда: курсор
## в координатах мира аватара или направление клавиш.
class_name AvatarIntent
extends RefCounted

const KEY_REACH := 3.0 # клавиши ведут, как курсор на столько от аватара, м

var held: bool
var target: Vector2
var dir: Vector2 # клавиши в шахте: единичное направление; ноль — ведёт курсор


func _init(held_ := false, target_ := Vector2.ZERO, dir_ := Vector2.ZERO) -> void:
	held = held_
	target = target_
	dir = dir_


## Куда тянет ввод от точки from: клавиши — направлением, курсор — к точке; не держит — никуда.
func offset(from: Vector2) -> Vector2:
	if not held:
		return Vector2.ZERO
	return dir * KEY_REACH if dir != Vector2.ZERO else target - from
