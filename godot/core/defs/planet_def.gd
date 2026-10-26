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

@export_group("Устье шахты (GDD §2, §5)")
@export var mouth: Vector3 # на базе: через него проходит плоскость разреза, здания у него нет
@export var mouth_zone: float # ближе к нему по базе — вход в шахту, м
@export var mouth_width: int # в шахте, блоков по центру: столбцы устья и приямка под ним
@export var pit_depth: int # приямок под устьем, рядов

@export_group("Шахта, в блоках (GDD §9)")
@export var mine_width: int
@export var chunk_width: int
@export var chunk_height: int

@export_group("Враги подземелья (GDD §10)")
@export var enemies: Array[EnemyDef]
@export var enemy_scale: float # × HP и урону за каждый уровень ниже родного
@export var enemy_radius: float # «около игрока»: лимит уровня считается в этом радиусе, новые — не дальше, м
@export var enemy_hidden: float # новый — дальше этого от аватара по вертикали: за кадром шахты (половина кадра 18.75 м и враг), м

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

## Левый столбец устья в шахте: устье — mouth_width столбцов по центру.
var mouth_left: int:
	get: return (mine_width - mouth_width) / 2


## Первый участок здания building.
func plot_of(building: String) -> Plot:
	for plot in plots:
		if plot.building.id == building:
			return plot
	return null


## × HP и урону врага enemy на уровне level: enemy_scale за каждый уровень ниже родного (GDD §10).
func enemy_scale_at(enemy: EnemyDef, level: DepthLevelDef) -> float:
	return pow(enemy_scale, depth_levels.find(level) - home(enemy))


## Родной уровень врага: первый сверху, в чьём списке enemies он есть.
func home(enemy: EnemyDef) -> int:
	var i := 0
	while not depth_levels[i].enemies.has(enemy):
		i += 1
	return i


## Уровень глубины, в который попадает ряд шахты y (0 — под поверхностью).
func level_at(y: int) -> DepthLevelDef:
	for level in depth_levels:
		y -= level.chunk_rows * chunk_height
		if y < 0:
			return level
	assert(false, "%s: ряд ниже последнего уровня" % id)
	return null
