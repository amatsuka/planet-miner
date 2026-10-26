## Каждая строка, которую видит игрок: ключ — поле, русская и английская строка рядом. Строкой
## поле делает str(): `str(Texts.battery)`; {0}, {1}… подставляет String.format.
## Знаки всех строк против шрифта проверяет `tests/test_texts.gd`.
class_name Texts
extends RefCounted

const ROMAN: PackedStringArray = ["I", "II", "III"]

static var english := false # язык ставит площадка (SDK — M10), до неё русский

static var health := Text.new("Здоровье", "Health")
static var battery := Text.new("Батарея", "Battery")
static var backpack := Text.new("Рюкзак", "Backpack")
static var drop := Text.new("Выбросить", "Drop") # рюкзак на пол шахты (GDD §8)
static var stone := Text.new("Кам", "Stn") # коды ресурсов — GDD §3
static var iron := Text.new("Fe", "Fe")
static var copper := Text.new("Cu", "Cu")
static var titanium := Text.new("Ti", "Ti")
static var crystal := Text.new("Кр", "Cry")
static var steel := Text.new("Ст", "Stl")
static var cable := Text.new("Кб", "Cbl")
static var energy := Text.new("Энергия", "Energy")

# Меню стройки (GDD §5); {0} — число.
static var level := Text.new("ур. {0}", "lvl {0}")
static var seconds := Text.new("{0} с", "{0} s")
static var build := Text.new("Построить", "Build")
static var upgrade := Text.new("Улучшить", "Upgrade")
static var laying := Text.new("Закладка…", "Laying…")
static var building := Text.new("Строится {0} с", "Building {0} s")
static var locked := Text.new("Откроется с ЦК {0}", "Unlocks at CC {0}")
static var max_level := Text.new("Максимальный уровень", "Max level")
static var need_command_center := Text.new("Нужен ЦК {0}", "Requires CC {0}")
static var queue_full := Text.new("Очередь стройки занята", "Build queue is full")
static var no_resources := Text.new("Не хватает ресурсов", "Not enough resources")

static var command_center := Text.new("Командный центр", "Command Center")
static var storage := Text.new("Склад", "Storage")
static var wind_turbine := Text.new("Ветрогенератор", "Wind Turbine")
static var smelter := Text.new("Плавильня", "Smelter")
static var lab := Text.new("Лаборатория", "Laboratory")
static var drone_hub := Text.new("Дрон-хаб", "Drone Hub")
static var gun_turret := Text.new("Пулемётная турель", "Gun Turret")
static var cargo_drone := Text.new("Грузовой дрон", "Cargo Drone") # юниты хаба (GDD §6)
static var lift_drone := Text.new("Подъёмный дрон", "Lift Drone")

# Дерево технологий (GDD §12).
static var mining := Text.new("Добыча", "Mining")
static var combat := Text.new("Бой", "Combat")
static var logistics := Text.new("Логистика", "Logistics")
static var drill_2 := Text.new("Бур II", "Drill II")
static var miner_drone := Text.new("Дрон-шахтёр", "Miner Drone")
static var drill_3 := Text.new("Бур III", "Drill III")
static var drilling_rig := Text.new("Буровая установка", "Drilling Rig")
static var resonant_drill := Text.new("Резонансный бур", "Resonant Drill")
static var seismic_scanner := Text.new("Сейсмический сканер", "Seismic Scanner")
static var suit := Text.new("Укреплённый скафандр", "Reinforced Suit")
static var combat_drone := Text.new("Боевой дрон", "Combat Drone")
static var pulse_blaster := Text.new("Импульсный бластер", "Pulse Blaster")
static var rocket_turret := Text.new("Ракетная турель", "Rocket Turret")
static var plasma_cutter := Text.new("Плазменный резак", "Plasma Cutter")
static var base_shield := Text.new("Щит базы", "Base Shield")
static var extended_backpack := Text.new("Расширенный рюкзак", "Extended Backpack")
static var aerodynamics := Text.new("Аэродинамика", "Aerodynamics")
static var double_hook := Text.new("Двойной крюк", "Double Hook")
static var winch := Text.new("Лебёдка", "Winch")
static var cargo_module := Text.new("Грузовой модуль", "Cargo Module")
static var smelting_automation := Text.new("Автоматизация плавки", "Smelting Automation")

# Эффекты технологий: {0}, {1}… — модификаторы TechDef по порядку (tech_effect), {0:0%} — долей в процентах.
# Без модификаторов числа — из GDD §8, §12; эффект стадии, где у технологии появятся модификаторы, переходит на них.
static var drill_2_effect := Text.new("Бур быстрее и берёт базальт L2", "Faster drill that cuts L2 basalt")
static var miner_drone_effect := Text.new("Открывает дрона-шахтёра и подъёмного дрона", "Unlocks the miner and lift drones")
static var drill_3_effect := Text.new("Бур ещё быстрее и берёт породу L4", "Even faster drill that cuts L4 rock")
static var drilling_rig_effect := Text.new("Установка на крупное месторождение", "A rig for large deposits")
static var resonant_drill_effect := Text.new("Бур быстрее, шанс двойной добычи 25%", "Faster drill, 25% chance of double yield")
static var suit_effect := Text.new("+{0} HP, броня +{1:0%}", "+{0} HP, armor +{1:0%}")
static var combat_drone_effect := Text.new("Открывает боевого дрона", "Unlocks the combat drone")
static var pulse_blaster_effect := Text.new("Бластер сильнее и бьёт дальше", "Stronger, longer-range blaster")
static var rocket_turret_effect := Text.new("Открывает ракетную турель", "Unlocks the rocket turret")
static var plasma_cutter_effect := Text.new("Резак пробивает 3 цели", "The cutter pierces 3 targets")
static var base_shield_effect := Text.new("ЦК +30% HP и щит 800 между волнами", "CC +30% HP and an 800 shield between waves")
static var backpack_effect := Text.new("Рюкзак +{0}", "Backpack +{0}")
static var aerodynamics_effect := Text.new("Ветряки +{0:0%} энергии", "Wind turbines +{0:0%} power")
static var double_hook_effect := Text.new("Крюков +{0}", "Hooks +{0}")
static var cargo_module_effect := Text.new("Рюкзак 70, батарея 250", "Backpack 70, battery 250")
static var effect_pending := Text.new("Эффект уточняется", "Effect to be announced") # H9

# Окно дерева у лаборатории (GDD §12); {0}, {1} — числа и имена.
static var techs := Text.new("Технологии", "Technologies")
static var close := Text.new("×", "×")
static var researched := Text.new("Изучено", "Researched")
static var open := Text.new("Доступно", "Available")
static var closed := Text.new("Закрыто", "Locked")
static var percent := Text.new("{0}%", "{0}%")
static var research := Text.new("Исследовать", "Research")
static var researching := Text.new("Изучается {0}%", "Researching {0}%")
static var need_lab := Text.new("Нужна Лаборатория ур. {0}", "Requires Laboratory lvl {0}")
static var need_tier := Text.new("Откроется после {0} технологий T{1}", "Unlocks after {0} T{1} techs")
static var need_tech := Text.new("Сначала: {0}", "Requires {0}")
static var research_busy := Text.new("Идёт другое исследование", "Another research is running")

# Плавильня и склад (GDD §3).
static var fetch := Text.new("Взять руду для плавильни", "Take ore for the smelter")
static var nothing_to_fetch := Text.new("Нечего взять для плавильни", "Nothing to take for the smelter")

# Меню Дрон-хаба (GDD §6) и HUD; {0}, {1}, {2} — модель, название, числа.
static var mk := Text.new("Mk {0}", "Mk {0}")
static var assemble := Text.new("Собрать {0}", "Build {0}")
static var upgrade_to := Text.new("Улучшить до {0}", "Upgrade to {0}")
static var assembling := Text.new("Сборка: {0} {1} {2}%", "Assembling: {0} {1} {2}%")
static var slots_full := Text.new("Мест в хабе нет", "Hub is full")
static var hub_busy := Text.new("Хаб занят сборкой", "Hub is busy")
static var depth := Text.new("L{0}", "L{0}") # уровень глубины шахтёра


## Модель юнита: «Mk II».
static func mk_name(mk_: int) -> String:
	return str(mk).format([ROMAN[mk_ - 1]])


## Название здания по id его дефа; нет — null и ошибка.
static func building_name(id: String) -> Text:
	match id:
		"command_center": return command_center
		"storage": return storage
		"wind_turbine": return wind_turbine
		"smelter": return smelter
		"lab": return lab
		"drone_hub": return drone_hub
		"gun_turret": return gun_turret
	return _missing(id)


## Название юнита по id его дефа.
static func unit_name(id: String) -> Text:
	match id:
		"cargo_drone": return cargo_drone
		"miner_drone": return miner_drone
		"lift_drone": return lift_drone
	return _missing(id)


static func branch_name(branch: TechDef.Branch) -> Text:
	match branch:
		TechDef.Branch.MINING: return mining
		TechDef.Branch.COMBAT: return combat
		TechDef.Branch.LOGISTICS: return logistics
	return _missing(str(branch))


## Название технологии по id её дефа.
static func tech_name(id: String) -> Text:
	match id:
		"drill_2": return drill_2
		"miner_drone": return miner_drone
		"drill_3": return drill_3
		"drilling_rig": return drilling_rig
		"resonant_drill": return resonant_drill
		"seismic_scanner": return seismic_scanner
		"suit": return suit
		"combat_drone": return combat_drone
		"pulse_blaster": return pulse_blaster
		"rocket_turret": return rocket_turret
		"plasma_cutter": return plasma_cutter
		"base_shield": return base_shield
		"backpack": return extended_backpack
		"aerodynamics": return aerodynamics
		"double_hook": return double_hook
		"winch": return winch
		"cargo_module": return cargo_module
		"smelting_automation": return smelting_automation
	return _missing(id)


## Эффект технологии строкой: в шаблон подставлены её модификаторы — add как есть, mul приростом.
## Нет шаблона — пустая строка и ошибка.
static func tech_effect(tech: TechDef) -> String:
	var text := tech_effect_text(tech.id)
	if text == null:
		return ""
	var s := str(text)
	for i in tech.modifiers.size():
		var m := tech.modifiers[i]
		var value := m.value if m.op == Modifier.Op.ADD else m.value - 1
		s = s.replace("{%d:0%%}" % i, "%d%%" % roundi(value * 100)).replace("{%d}" % i, _number(value))
	return s


static func tech_effect_text(id: String) -> Text:
	match id:
		"drill_2": return drill_2_effect
		"miner_drone": return miner_drone_effect
		"drill_3": return drill_3_effect
		"drilling_rig": return drilling_rig_effect
		"resonant_drill": return resonant_drill_effect
		"suit": return suit_effect
		"combat_drone": return combat_drone_effect
		"pulse_blaster": return pulse_blaster_effect
		"rocket_turret": return rocket_turret_effect
		"plasma_cutter": return plasma_cutter_effect
		"base_shield": return base_shield_effect
		"backpack": return backpack_effect
		"aerodynamics": return aerodynamics_effect
		"double_hook": return double_hook_effect
		"cargo_module": return cargo_module_effect
		"seismic_scanner", "winch", "smelting_automation": return effect_pending
	return _missing(id)


## Код ресурса по id его дефа.
static func resource(id: String) -> Text:
	match id:
		"stone": return stone
		"iron_ore": return iron
		"copper_ore": return copper
		"titanium": return titanium
		"crystal": return crystal
		"steel": return steel
		"cable": return cable
	return _missing(id)


# Как {0} в string.Format Unity: целое — без дробной части.
static func _number(value: float) -> String:
	return "%d" % value if value == roundf(value) else str(value)


# Аналог исключения Unity: строки нет — ошибка в лог, вызывающий получает null.
static func _missing(id: String) -> Text:
	push_error("Texts: нет строки для %s" % id)
	return null


class Text:
	var ru: String
	var en: String

	func _init(ru_: String, en_: String) -> void:
		ru = ru_
		en = en_

	func _to_string() -> String:
		return en if Texts.english else ru
