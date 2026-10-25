## Крюки в шахте (GDD §8, M5.5): трос от центра аватара к крюку — провисает, если длиннее расстояния, натянут —
## толще и светлее; крюк — янтарная точка (`docs/art/README.md` §7). Превью выстрела к курсору мыши — точки пути,
## кружок там, где зацепится, крестик — промах (решение 25.10.2026). Квады палитры в плоскости разреза,
## меши — заново каждый кадр. Корень — в начале координат шахты, как MineView.
class_name HookView
extends Node3D

const Stage := GameState.Hook.Stage
const Z := 0.3 # перед плоскостью разреза, но за лицом блоков и аватара
const MARK_Z := 0.55 # кружок и крестик — поверх блоков
const ROPE := Vector2(0.04, 0.12) # толщина троса: провис — растянут на STRETCH и больше, м
const STRETCH := 1.5 # м
const SAG := 2.0 # провис не глубже, м
const SEGMENTS := 8 # отрезков провисшего троса
const DOT := 0.08 # точка пути, м
const RING := 0.2 # радиус кружка зацепа, м
# Ячейки палитры: трос провис — тускло-белый, натянут — белый, крюк — янтарь, путь — голубой визора, промах — серый.
const SLACK := Vector2i(0, 6)
const TAUT := Vector2i(3, 7)
const HOOK := Vector2i(6, 6)
const PATH := Vector2i(5, 6)
const MISS := Vector2i(7, 7)

var _state: GameState
var _planet: PlanetDef
var _input: AvatarInput
var _rules: AvatarInMine
var _transition: WorldTransition
var _layers := {} # ячейка палитры → MeshInstance3D


func bind(state: GameState, planet: PlanetDef, mine: MineView, input: AvatarInput, rules: AvatarInMine,
		transition: WorldTransition) -> void:
	_state = state
	_planet = planet
	_input = input
	_rules = rules
	_transition = transition
	position = mine.position
	for cell in [SLACK, TAUT, HOOK, PATH, MISS]:
		_layers[cell] = PaletteMesh.spawn(self, ArrayMesh.new(), "Cell%d%d" % [cell.x, cell.y])


## Встаёт по состоянию: точка входа зовёт после тика.
func sync() -> void:
	var parts := {}
	for cell in _layers:
		parts[cell] = []
	var a := _state.avatar
	if a.place == GameState.Place.MINE and not _transition.playing:
		var center := a.pos + _planet.avatar.size / 2
		for h in a.hooks:
			_rope(parts, center, h)
			_dot(parts[HOOK], h.pos, DOT * (2 if h.stage == Stage.ON else 1.5))
		var shot: AvatarInMine.Shot = null if _input.touch else _rules.aim(_input.cursor())
		if shot != null:
			for i in range(1, shot.path.size() - 1, 2):
				_dot(parts[PATH], shot.path[i], DOT)
			var end := shot.path[shot.path.size() - 1]
			if shot.hit:
				for k in 12:
					_segment(parts[PATH], end + Vector2.from_angle(k * TAU / 12) * RING,
						end + Vector2.from_angle((k + 1) * TAU / 12) * RING, ROPE.x, MARK_Z)
			else:
				_segment(parts[MISS], end - Vector2.ONE * RING * 0.7, end + Vector2.ONE * RING * 0.7, ROPE.x, MARK_Z)
				_segment(parts[MISS], end + Vector2(-1, 1) * RING * 0.7, end + Vector2(1, -1) * RING * 0.7, ROPE.x, MARK_Z)
	for cell in _layers:
		_layers[cell].mesh = PaletteMesh.build(parts[cell], cell.x, cell.y)


# Трос: держится и длиннее расстояния — провис дугой вниз; натянут — тем толще и белее, чем сильнее растянут;
# летящий и отцепленный — прямой и тонкий.
func _rope(parts: Dictionary, from: Vector2, h: GameState.Hook) -> void:
	var d := from.distance_to(h.pos)
	var on := h.stage == Stage.ON
	if on and d < h.rope:
		var mid := (from + h.pos) / 2 + Vector2.DOWN * minf(SAG, sqrt(h.rope * h.rope - d * d) / 2) # y вниз
		var prev := from
		for i in range(1, SEGMENTS + 1):
			var t := float(i) / SEGMENTS
			var p := from.lerp(mid, t).lerp(mid.lerp(h.pos, t), t)
			_segment(parts[SLACK], prev, p, ROPE.x)
			prev = p
		return
	var stretch := clampf((d - h.rope) / STRETCH, 0, 1) if on else 0.0
	_segment(parts[TAUT if stretch > 0 else SLACK], from, h.pos, lerpf(ROPE.x, ROPE.y, stretch))


# Квад-отрезок от p до q (координаты шахты, y вниз) толщиной width.
static func _segment(list: Array, p: Vector2, q: Vector2, width: float, z := Z) -> void:
	var a := Vector3(p.x, -p.y, z)
	var b := Vector3(q.x, -q.y, z)
	var along := b - a
	if along.length() < 1e-4:
		return
	var across := Vector3(-along.y, along.x, 0).normalized() * width
	list.append(PaletteMesh.part(PaletteMesh.quad, Transform3D(Basis(along, across, Vector3.BACK), (a + b) / 2)))


static func _dot(list: Array, p: Vector2, size: float) -> void:
	list.append(PaletteMesh.part(PaletteMesh.quad, Transform3D(Basis.from_scale(Vector3(size, size, 1)), Vector3(p.x, -p.y, Z))))
