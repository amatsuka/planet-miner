## Переход между мирами (GDD §2, §16): наезд на устье, поворот со сплющиванием базы в полосу,
## раскрытие шахты; наверх — те же фазы назад. Меняет только камеру, сплющивание и маску
## шахты: оба вида и симуляция живут всё время. В шахте камера идёт за аватаром по вертикали,
## выше кадра после раскрытия не поднимается.
class_name WorldTransition
extends Node

@export var view: Camera3D
@export var location: Node3D # окружение MarsBase (земля, холмы, дороги): в 2D уменьшается вместе со зданиями
@export var hills: Node3D # холмы MarsBase: сплющиваются и по высоте, иначе встают перед зданиями
@export var phases := Vector3(0.3, 0.6, 0.5) # вниз: наезд, поворот, раскрытие, с
@export var up_duration := 1.2 # наверх — те же фазы назад, пропорционально
@export var zoom := 1.6 # наезд на устье
@export var squash := 0.95 # глубина базы в 2D: 1 → 0.05
@export var strip := 0.25 # доля кадра 2D над землёй — полоса базы

var underground := false
var playing := false
## Фазы по кривой: наезд и поворот, 0 — база, 1 — шахта.
var zoom_in := 0.0
var turn := 0.0

var _surface: SurfaceView
var _mine: MineView
var _avatar: AvatarView
var _base_pivot: Vector3
var _mouth: Vector3
var _hills_scale: Vector3
var _base_pitch: float
var _base_yaw: float
var _base_size: float # половина высоты кадра, как orthographicSize Unity
var _distance: float
var _down: bool
var _time: float

var _total: float:
	get: return phases.x + phases.y + phases.z


func bind(surface: SurfaceView, mine: MineView, avatar: AvatarView, mouth: Vector3) -> void:
	_surface = surface
	_mine = mine
	_avatar = avatar
	_mouth = mouth
	_base_pitch = view.rotation.x
	_base_yaw = view.rotation.y
	_base_size = view.size / 2
	_distance = view.position.y / sin(-_base_pitch) # по лучу взгляда до земли
	_base_pivot = view.position - view.basis.z * _distance
	_hills_scale = hills.scale
	RenderingServer.global_shader_parameter_set("df_cut_z", mouth.z)
	_apply(0)


## Переход в мир аватара (GDD §2): идущий доигрывается, потом — в нужную сторону.
func go(down: bool) -> void:
	if not playing and down != underground:
		playing = true
		_down = down
		_time = 0.0


## Кадр перехода; в шахте без перехода — камера за аватаром. Точка входа зовёт после видов.
func step(delta: float) -> void:
	if not playing:
		if underground:
			_apply(_total)
		return
	_time += delta * (1.0 if _down else _total / up_duration)
	if _time < _total:
		_apply(_time if _down else _total - _time)
		return
	_apply(_total if _down else 0.0)
	underground = _down
	playing = false


# Кадр перехода по шкале «вниз»: 0 — база, сумма фаз — шахта. Каждая фаза — ease-in-out;
# поворот камеры, сплющивание и слоты — на одной кривой, иначе здания плывут от горизонта.
func _apply(time: float) -> void:
	zoom_in = smoothstep(0.0, 1.0, time / phases.x)
	turn = smoothstep(0.0, 1.0, (time - phases.x) / phases.y)
	var open := smoothstep(0.0, 1.0, (time - phases.x - phases.y) / phases.z)

	var size := lerpf(_base_size, _base_size / zoom, zoom_in)
	var skyline := 2 * size * strip # верх кадра 2D над землёй
	var rotation := Basis.from_euler(Vector3(lerpf(_base_pitch, 0, turn), lerpf(_base_yaw, 0, turn), 0))
	# Центр кадра 2D — на аватаре, но не выше, чем полоса базы в верхней четверти.
	var center := minf(skyline - size, _avatar.center.y - _mouth.y)
	var pivot := _base_pivot.lerp(_mouth, zoom_in) + Vector3.UP * (center * open)
	view.transform = Transform3D(rotation, pivot + rotation.z * _distance) # взгляд камеры — вдоль −z
	view.size = 2 * size

	RenderingServer.global_shader_parameter_set("df_depth_squash", squash * turn)
	hills.scale = _hills_scale * Vector3(1, 1 - squash * turn, 1) # ось высоты холмов в glb — y
	# База уменьшается к устью, пока полоса не влезет в кадр 2D по ширине и по высоте: устье остаётся
	# над приямком, линия земли на месте, шахта — в своём масштабе. Здание достроено — вписывается заново.
	var aspect := view.get_viewport().get_visible_rect().size.aspect()
	var fit := minf(1, minf(size * aspect / _surface.reach, skyline / _surface.height))
	var scale := lerpf(1, fit, turn)
	_shrink(_surface, scale)
	_shrink(location, scale)
	_surface.to_strip(turn)
	_mine.open(open, 2 * size - skyline) # крышка уходит до низа кадра 2D


# Корни базы стоят в нуле: масштаб к устью — сдвиг на mouth · (1 − scale).
func _shrink(root: Node3D, scale: float) -> void:
	root.scale = Vector3.ONE * scale
	root.position = _mouth * (1 - scale)
