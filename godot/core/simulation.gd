## Тикает правила партии фиксированным шагом (GDD §16): тик не зависит от кадра и вида.
class_name Simulation
extends RefCounted

const RATE := 50 # тиков в секунду
const STEP := 1.0 / RATE

## Ввод на следующие тики в координатах мира, где аватар; кладёт точка входа.
var intent := AvatarIntent.new()

var construction: Construction
var hub: Hub
var smelting: Smelting
var research: Research
var metrics: Metrics

var _state: GameState
var _on_surface: AvatarOnSurface
var _in_cage: AvatarInCage
var _in_mine: AvatarInMine
var _miners: Miners
var _lift_cargo: LiftCargo
var _cargo_drones: CargoDrones
var _pending: float


func _init(state: GameState, planet: PlanetDef) -> void:
	_state = state
	_on_surface = AvatarOnSurface.new(state, planet)
	_in_cage = AvatarInCage.new(state, planet)
	_in_mine = AvatarInMine.new(state, planet)
	construction = Construction.new(state, planet)
	hub = Hub.new(state, planet)
	_miners = Miners.new(state, planet)
	_lift_cargo = LiftCargo.new(state, planet)
	smelting = Smelting.new(state, planet)
	_cargo_drones = CargoDrones.new(state, planet, smelting)
	research = Research.new(state, planet)
	metrics = Metrics.new(state, planet)


## Прогоняет все целые тики, накопившиеся за dt; остаток уходит в следующий вызов.
func advance(dt: float) -> void:
	_pending += dt
	while _pending >= STEP:
		_pending -= STEP
		_tick()


# Порядок систем правил — здесь и только здесь.
func _tick() -> void:
	_state.tick += 1
	var place := _state.avatar.place
	match place:
		GameState.Place.SURFACE: _on_surface.tick(intent)
		GameState.Place.CAGE: _in_cage.tick(intent)
		GameState.Place.MINE: _in_mine.tick(intent)
	if _state.avatar.place != place:
		intent = AvatarIntent.new() # курсор был в координатах прежнего мира
	construction.tick()
	hub.tick()
	_miners.tick()
	_lift_cargo.tick()
	_cargo_drones.tick()
	smelting.tick()
	research.tick()
	metrics.tick()
