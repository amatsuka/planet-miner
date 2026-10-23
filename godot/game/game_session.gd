## Точка входа (GDD §16): создаёт состояние и симуляцию, собирает виды обоих миров, аватар, ввод
## и переход между ними. Каждый кадр: ввод → тики симуляции → переход в мир аватара → виды базы,
## аватара, камера и шахта.
class_name GameSession
extends Node3D

var planet: PlanetDef = preload("res://defs/mars.tres")
var state: GameState
var simulation: Simulation

@onready var _surface: SurfaceView = $Surface
@onready var _mine: MineView = $Mine
@onready var _avatar: AvatarView = $Avatar
@onready var _transition: WorldTransition = $Transition
@onready var _input: AvatarInput = $Input


func _ready() -> void:
	_paint($MarsBase)
	# Здания и юниты — копиями узлов (SurfaceView), ровер — выключен, как в Unity.
	for hidden in ["Buildings", "Vehicles", "Excavator_Pad"]:
		$MarsBase.find_child(hidden).visible = false
	$Sun.look_at_from_position(Vector3.ZERO, Vector3(0.2377, -0.766, 0.5972))
	state = GameState.new(planet, randi())
	simulation = Simulation.new(state, planet)
	simulation.metrics.logged.connect(func(line: String) -> void: print(line))
	_surface.bind(state, planet, $MarsBase, $Camera)
	_mine.bind(state, planet, _surface)
	_avatar.bind(state, planet, _mine, _transition)
	_transition.bind(_surface, _mine, _avatar, planet.lift.position)
	_input.bind($Camera, state, _mine, _avatar)


func _process(delta: float) -> void:
	# Управление заблокировано на время перехода (GDD §2).
	simulation.intent = AvatarIntent.new() if _transition.playing else _input.read()
	simulation.advance(delta)
	_transition.go(state.avatar.place != GameState.Place.SURFACE)
	_surface.sync()
	_avatar.sync()
	_transition.step(delta)
	_mine.sync()


# Материал glb M_Palette → палитра со сплющиванием (PROJECT_FACTS §10).
func _paint(node: Node) -> void:
	var mesh := node as MeshInstance3D
	if mesh:
		for i in mesh.mesh.get_surface_count():
			var material := mesh.mesh.surface_get_material(i)
			if material and material.resource_name == "M_Palette":
				mesh.set_surface_override_material(i, PaletteMesh.PALETTE)
	for child in node.get_children():
		_paint(child)
