## Модификатор стата (GDD §14): stat — «id дефа.имя», у аватара имя — поле AvatarDef,
## у здания — стат уровня или power.
class_name Modifier
extends Resource

enum Op { ADD, MUL }

@export var stat: String
@export var op: Op
@export var value: float
