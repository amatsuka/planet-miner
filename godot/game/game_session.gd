## Точка входа (GDD §16): создаёт состояние и симуляцию, собирает виды обоих миров, аватар, ввод,
## крюки, переход между ними, HUD, меню стройки, плавильни и хаба, дерево технологий и — в отладочной сборке —
## отладочное меню. Каждый кадр: ввод → тики симуляции → переход в мир аватара → виды базы, аватара,
## камера, шахта и интерфейс.
class_name GameSession
extends Node3D

var planet: PlanetDef = preload("res://defs/mars.tres")
var state: GameState
var simulation: Simulation
var _debug: DebugMenu # только в редакторе и отладочной сборке

@onready var _surface: SurfaceView = $Surface
@onready var _mine: MineView = $Mine
@onready var _avatar: AvatarView = $Avatar
@onready var _hooks: HookView = $Hooks
@onready var _transition: WorldTransition = $Transition
@onready var _input: AvatarInput = $Input
@onready var _hud: HudView = $UI/Hud
@onready var _menu: BuildMenuView = $UI/BuildMenu
@onready var _smelter: SmelterMenuView = $UI/Smelter
@onready var _hub: HubMenuView = $UI/HubMenu
@onready var _tree: TechTreeView = $UI/Tech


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
	_transition.bind(_surface, _mine, _avatar, planet.mouth)
	_input.bind($Camera, state, _mine, _avatar, $UI)
	_hooks.bind(state, planet, _mine, _input, simulation.in_mine, _transition)
	_hud.bind(state, planet, simulation.in_mine)
	_menu.bind(state, planet, simulation.construction)
	_smelter.bind(state, planet, simulation.smelting)
	_hub.bind(state, planet, simulation.hub)
	_tree.bind(state, planet, simulation.research)
	if OS.is_debug_build():
		_debug = DebugMenu.new()
		$UI.add_child(_debug)
		_debug.bind(state, planet)
	Platform.init()


func _process(delta: float) -> void:
	# Управление заблокировано на время перехода (GDD §2).
	var intent := _input.read() # читается и на переходе: ввод замечает смену мира сразу
	if _transition.playing:
		intent = AvatarIntent.new()
	intent.reel += simulation.intent.reel # колесо, которое тики прошлого кадра не успели применить
	simulation.intent = intent
	simulation.advance(delta * (_debug.speed if _debug else 1.0))
	_transition.go(state.avatar.place != GameState.Place.SURFACE)
	_surface.sync()
	_avatar.sync()
	_transition.step(delta)
	_mine.sync()
	_hooks.sync()
	_hud.sync()
	_menu.sync()
	_smelter.sync()
	_hub.sync()
	_tree.sync()
	if _debug:
		_debug.sync()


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
