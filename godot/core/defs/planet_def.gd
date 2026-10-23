## Корень дефов планеты (GDD §14, §16).
class_name PlanetDef
extends Resource

@export var id: String
@export var resources: Array[ResourceDef]
@export var buildings: Array[BuildingDef]
@export var depth_levels: Array[DepthLevelDef] # сверху вниз
@export var plots: Array[Plot] # фиксированные участки базы (GDD §5)
@export var recipes: Array[Recipe] # плавильни (GDD §3)
@export var techs: Array[TechDef] # по веткам, внутри — по тирам (GDD §12)
@export var tech_gate: int # тир открывают столько изученных предыдущего (GDD §12)
@export var units: Array[UnitDef] # юниты Дрон-хаба (GDD §6)
@export var avatar: AvatarDef
@export var base_margin: float # край базы: столько от площадок крайних участков, м
@export var lay_time: float # закладка стройки у участка, с (GDD §5)
@export var turret_floor: float # K турелей при дефиците энергии не ниже этого (GDD §4)
@export var mk_upgrade: float # апгрейд модели юнита — эта доля цены новой, дробное вверх (GDD §6)
@export var miner_far: float # шахтёр на уровне ниже глубины лифта — производительность × это (GDD §6)

@export_group("Шахта, в блоках (GDD §9)")
@export var mine_width: int
@export var shaft_width: int # ствол лифта по центру шахты
@export var chunk_width: int
@export var chunk_height: int

## Участок лифта: через ось его ствола проходит плоскость разреза (GDD §2).
var lift: Plot:
	get: return plot_of("lift")
var storage: Plot:
	get: return plot_of("storage")
var command_center: Plot:
	get: return plot_of("command_center")
var smelter: Plot:
	get: return plot_of("smelter")
var lab: Plot:
	get: return plot_of("lab")
var drone_hub: Plot:
	get: return plot_of("drone_hub")

## Левый столбец ствола лифта в шахте: ствол — shaft_width столбцов по центру.
var shaft_left: int:
	get: return (mine_width - shaft_width) / 2


## Первый участок здания building.
func plot_of(building: String) -> Plot:
	for plot in plots:
		if plot.building.id == building:
			return plot
	return null


## Уровень глубины, в который попадает ряд шахты y (0 — под поверхностью).
func level_at(y: int) -> DepthLevelDef:
	for level in depth_levels:
		y -= level.chunk_rows * chunk_height
		if y < 0:
			return level
	assert(false, "%s: ряд ниже последнего уровня" % id)
	return null
