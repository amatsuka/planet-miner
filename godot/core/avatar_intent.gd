## Намерение игрока на тик (GDD §8): держит ли ход — кнопку, палец или клавиши — и куда: курсор
## в координатах мира аватара или направление клавиш; в шахте — ещё кнопки крюков и колесо.
class_name AvatarIntent
extends RefCounted

const KEY_REACH := 3.0 # клавиши ведут, как курсор на столько от аватара, м

var held: bool
var target: Vector2
var dir: Vector2 # шахта: клавиши — единичное направление, стик — с силой отклонения; ноль — ведёт курсор
var hook: bool # шахта: левая кнопка — крюк к курсору, держит — висит
var second: bool # шахта: правая кнопка — пока висит, второй крюк
var reel: float # шахта: щелчки колеса, которые тики ещё не применили; вниз (+) — трос длиннее


func _init(held_ := false, target_ := Vector2.ZERO, dir_ := Vector2.ZERO) -> void:
	held = held_
	target = target_
	dir = dir_


## Куда тянет ввод от точки from: клавиши — направлением, курсор — к точке; не держит — никуда.
func offset(from: Vector2) -> Vector2:
	return pull(from) if held else Vector2.ZERO


## Куда тянет ввод от точки from, держит он ход или нет: на тросе раскачивает и курсор крюка.
func pull(from: Vector2) -> Vector2:
	return dir * KEY_REACH if dir != Vector2.ZERO else target - from
