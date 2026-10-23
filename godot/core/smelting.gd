## Плавильня (GDD §3): работают первые линии по её уровню; линия с рудой на партию и местом
## в выходе плавит со скоростью уровня × K остальных потребителей (GDD §4), выход полон — стоит.
## Руду и продукт возит аватар: кнопка у склада набирает руду назначенных рецептов, упёрся
## в плавильню — сдал руду до места во входах, забрал продукт до места в рюкзаке. Рецепт линии —
## переключателем в меню плавильни; руда и продукт прежнего рецепта сгорают.
class_name Smelting
extends RefCounted

var _state: GameState
var _planet: PlanetDef
var _smelter: int # участки
var _storage: int
var _room: Array[int] # место во входах по ресурсам — без аллокаций, меню спрашивает каждый кадр

## Сколько линий работает: по уровню плавильни, нет её — ни одной.
var working: int:
	get: return 0 if _level == 0 else int(_stat("lines"))

## Сколько руды взяла бы кнопка у склада сейчас; 0 — брать нечего (меню).
var fetchable: int:
	get: return _take(false)

var _level: int:
	get: return _state.plots[_smelter]


func _init(state: GameState, planet: PlanetDef) -> void:
	_state = state
	_planet = planet
	_smelter = planet.plots.find(planet.smelter)
	_storage = planet.plots.find(planet.storage)
	_room.resize(planet.resources.size())


func tick() -> void:
	if _level == 0:
		return
	var step := _stat("speed") * Power.of(_state, _planet).other_k * Simulation.STEP
	var output := int(_stat("output_buffer"))
	for i in working:
		var line := _state.lines[i]
		var recipe := _planet.recipes[line.recipe]
		if line.input < recipe.input_amount or line.output + recipe.output_amount > output:
			continue
		line.progress += step
		if line.progress < recipe.time:
			continue
		line.progress -= recipe.time
		line.input -= recipe.input_amount
		line.output += recipe.output_amount
	if AvatarOnSurface.at(_state, _planet) == _smelter:
		_exchange()


## Кнопка у склада: рюкзак набирает руду назначенных рецептов — сколько примут входы сверх
## уже несомой, сколько есть и сколько влезет. Взять нечего или аватар не у склада — false.
func fetch() -> bool:
	return _take(true) > 0


func _take(apply: bool) -> int:
	if AvatarOnSurface.at(_state, _planet) != _storage:
		return 0
	var backpack := _state.avatar.backpack
	_room.fill(0)
	for i in working:
		_room[resource(_state.lines[i].recipe, true)] += room(i)
	var taken := 0
	var free_ := _state.backpack_free(_planet)
	for r in _room.size():
		var take := mini(mini(_room[r] - backpack[r], _state.storage[r]), free_ - taken)
		if take <= 0:
			continue
		taken += take
		if not apply:
			continue
		backpack[r] += take
		_state.storage[r] -= take
	if apply:
		_state.avatar.fetched = _state.avatar.fetched or taken > 0
	return taken


## Переключатель в меню плавильни. Аватар не у неё, линия не работает или рецепт тот же — false.
func assign(line: int, recipe: int) -> bool:
	if AvatarOnSurface.at(_state, _planet) != _smelter or line >= working or _state.lines[line].recipe == recipe:
		return false
	var fresh := GameState.Line.new()
	fresh.recipe = recipe
	_state.lines[line] = fresh
	return true


func _exchange() -> void:
	var backpack := _state.avatar.backpack
	var input := int(_stat("input_buffer"))
	for i in working:
		var line := _state.lines[i]
		var r := resource(line.recipe, true)
		var put := mini(backpack[r], input - line.input)
		backpack[r] -= put
		line.input += put
	for i in working:
		var line := _state.lines[i]
		var take := mini(line.output, _state.backpack_free(_planet))
		backpack[resource(line.recipe, false)] += take
		line.output -= take


## Сколько руды ещё примет вход линии.
func room(line: int) -> int:
	return int(_stat("input_buffer")) - _state.lines[line].input


func _stat(stat: String) -> float:
	return _planet.smelter.building.stat(stat, _level)


## Ресурс рецепта: руда входа или продукт выхода.
func resource(recipe: int, input: bool) -> int:
	var r := _planet.recipes[recipe]
	return _planet.resources.find(r.input if input else r.output)
