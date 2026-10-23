## Тикает правила партии фиксированным шагом (GDD §16): тик не зависит от кадра и вида.
class_name Simulation
extends RefCounted

const RATE := 50 # тиков в секунду
const STEP := 1.0 / RATE

## Ввод на следующие тики в координатах мира, где аватар; кладёт точка входа.
var intent := AvatarIntent.new()

var _state: GameState
var _on_surface: AvatarOnSurface
var _in_cage: AvatarInCage
var _in_mine: AvatarInMine
var _pending: float


func _init(state: GameState, planet: PlanetDef) -> void:
	_state = state
	_on_surface = AvatarOnSurface.new(state, planet)
	_in_cage = AvatarInCage.new(state, planet)
	_in_mine = AvatarInMine.new(state, planet)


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
	# Стройка, хаб, шахтёры, клеть, дроны, плавильня, исследования, метрики — G2, шаг 3.
