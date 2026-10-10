namespace DeepFrontier.Core
{
    /// <summary>
    /// Каждая строка, которую видит игрок: ключ — поле, русская и английская строка рядом.
    /// Атлас шрифта статический — знаки всех строк проверяет EditMode-тест.
    /// </summary>
    public static class Texts
    {
        public static bool English; // язык ставит площадка (SDK — M10), до неё русский

        public static readonly Text Battery = new("Батарея", "Battery");
        public static readonly Text Backpack = new("Рюкзак", "Backpack");
        public static readonly Text Stone = new("Кам", "Stn"); // коды ресурсов — GDD §3
        public static readonly Text Iron = new("Fe", "Fe");
        public static readonly Text Copper = new("Cu", "Cu");
        public static readonly Text Titanium = new("Ti", "Ti");
        public static readonly Text Crystal = new("Кр", "Cry");
        public static readonly Text Steel = new("Ст", "Stl");
        public static readonly Text Cable = new("Кб", "Cbl");
        public static readonly Text Energy = new("Энергия", "Energy");

        // Меню стройки (GDD §5); {0} — число.
        public static readonly Text Level = new("ур. {0}", "lvl {0}");
        public static readonly Text Seconds = new("{0} с", "{0} s");
        public static readonly Text Build = new("Построить", "Build");
        public static readonly Text Upgrade = new("Улучшить", "Upgrade");
        public static readonly Text Laying = new("Закладка…", "Laying…");
        public static readonly Text Building = new("Строится {0} с", "Building {0} s");
        public static readonly Text Locked = new("Откроется с ЦК {0}", "Unlocks at CC {0}");
        public static readonly Text MaxLevel = new("Максимальный уровень", "Max level");
        public static readonly Text NeedCommandCenter = new("Нужен ЦК {0}", "Requires CC {0}");
        public static readonly Text QueueFull = new("Очередь стройки занята", "Build queue is full");
        public static readonly Text NoResources = new("Не хватает ресурсов", "Not enough resources");

        public static readonly Text CommandCenter = new("Командный центр", "Command Center");
        public static readonly Text Lift = new("Шахтный лифт", "Mine Lift");
        public static readonly Text Storage = new("Склад", "Storage");
        public static readonly Text WindTurbine = new("Ветрогенератор", "Wind Turbine");
        public static readonly Text Smelter = new("Плавильня", "Smelter");
        public static readonly Text Lab = new("Лаборатория", "Laboratory");
        public static readonly Text DroneHub = new("Дрон-хаб", "Drone Hub");
        public static readonly Text GunTurret = new("Пулемётная турель", "Gun Turret");
        public static readonly Text CargoDrone = new("Грузовой дрон", "Cargo Drone"); // юниты хаба (GDD §6)

        // Дерево технологий (GDD §12).
        public static readonly Text Mining = new("Добыча", "Mining");
        public static readonly Text Combat = new("Бой", "Combat");
        public static readonly Text Logistics = new("Логистика", "Logistics");
        public static readonly Text Drill2 = new("Бур II", "Drill II");
        public static readonly Text MinerDrone = new("Дрон-шахтёр", "Miner Drone");
        public static readonly Text Drill3 = new("Бур III", "Drill III");
        public static readonly Text DrillingRig = new("Буровая установка", "Drilling Rig");
        public static readonly Text ResonantDrill = new("Резонансный бур", "Resonant Drill");
        public static readonly Text SeismicScanner = new("Сейсмический сканер", "Seismic Scanner");
        public static readonly Text Suit = new("Укреплённый скафандр", "Reinforced Suit");
        public static readonly Text CombatDrone = new("Боевой дрон", "Combat Drone");
        public static readonly Text PulseBlaster = new("Импульсный бластер", "Pulse Blaster");
        public static readonly Text RocketTurret = new("Ракетная турель", "Rocket Turret");
        public static readonly Text PlasmaCutter = new("Плазменный резак", "Plasma Cutter");
        public static readonly Text BaseShield = new("Щит базы", "Base Shield");
        public static readonly Text ExtendedBackpack = new("Расширенный рюкзак", "Extended Backpack");
        public static readonly Text Aerodynamics = new("Аэродинамика", "Aerodynamics");
        public static readonly Text Jetpack = new("Джетпак", "Jetpack");
        public static readonly Text FastLift = new("Скоростной лифт", "Fast Lift");
        public static readonly Text CargoModule = new("Грузовой модуль", "Cargo Module");
        public static readonly Text SmeltingAutomation = new("Автоматизация плавки", "Smelting Automation");

        // Эффекты технологий: {0}, {1}… — модификаторы TechDef по порядку (TechEffect). Без модификаторов
        // числа — из GDD §8, §12; эффект стадии, где у технологии появятся модификаторы, переходит на них.
        public static readonly Text Drill2Effect = new("Бур быстрее и берёт базальт L2", "Faster drill that cuts L2 basalt");
        public static readonly Text MinerDroneEffect = new("Открывает дрона-шахтёра", "Unlocks the miner drone");
        public static readonly Text Drill3Effect = new("Бур ещё быстрее и берёт породу L4", "Even faster drill that cuts L4 rock");
        public static readonly Text DrillingRigEffect = new("Установка на крупное месторождение", "A rig for large deposits");
        public static readonly Text ResonantDrillEffect = new("Бур быстрее, шанс двойной добычи 25%", "Faster drill, 25% chance of double yield");
        public static readonly Text SuitEffect = new("+{0} HP, броня +{1:0%}", "+{0} HP, armor +{1:0%}");
        public static readonly Text CombatDroneEffect = new("Открывает боевого дрона", "Unlocks the combat drone");
        public static readonly Text PulseBlasterEffect = new("Бластер сильнее и бьёт дальше", "Stronger, longer-range blaster");
        public static readonly Text RocketTurretEffect = new("Открывает ракетную турель", "Unlocks the rocket turret");
        public static readonly Text PlasmaCutterEffect = new("Резак пробивает 3 цели", "The cutter pierces 3 targets");
        public static readonly Text BaseShieldEffect = new("ЦК +30% HP и щит 800 между волнами", "CC +30% HP and an 800 shield between waves");
        public static readonly Text BackpackEffect = new("Рюкзак +{0}", "Backpack +{0}");
        public static readonly Text AerodynamicsEffect = new("Ветряки +{0:0%} энергии", "Wind turbines +{0:0%} power");
        public static readonly Text JetpackEffect = new("Подъём в шахте 3 м/с", "Rise in the mine at 3 m/s");
        public static readonly Text CargoModuleEffect = new("Рюкзак 70, батарея 250", "Backpack 70, battery 250");
        public static readonly Text EffectPending = new("Эффект уточняется", "Effect to be announced"); // H9

        // Окно дерева у лаборатории (GDD §12); {0}, {1} — числа и имена.
        public static readonly Text Techs = new("Технологии", "Technologies");
        public static readonly Text Close = new("×", "×");
        public static readonly Text Researched = new("Изучено", "Researched");
        public static readonly Text Open = new("Доступно", "Available");
        public static readonly Text Closed = new("Закрыто", "Locked");
        public static readonly Text Percent = new("{0}%", "{0}%");
        public static readonly Text Research = new("Исследовать", "Research");
        public static readonly Text Researching = new("Изучается {0}%", "Researching {0}%");
        public static readonly Text NeedLab = new("Нужна Лаборатория ур. {0}", "Requires Laboratory lvl {0}");
        public static readonly Text NeedTier = new("Откроется после {0} технологий T{1}", "Unlocks after {0} T{1} techs");
        public static readonly Text NeedTech = new("Сначала: {0}", "Requires {0}");
        public static readonly Text ResearchBusy = new("Идёт другое исследование", "Another research is running");

        // Плавильня и склад (GDD §3).
        public static readonly Text Fetch = new("Взять руду для плавильни", "Take ore for the smelter");
        public static readonly Text NothingToFetch = new("Нечего взять для плавильни", "Nothing to take for the smelter");

        // Меню Дрон-хаба (GDD §6) и HUD; {0}, {1}, {2} — модель, название, числа.
        public static readonly Text Mk = new("Mk {0}", "Mk {0}");
        public static readonly Text Assemble = new("Собрать {0}", "Build {0}");
        public static readonly Text UpgradeTo = new("Улучшить до {0}", "Upgrade to {0}");
        public static readonly Text Assembling = new("Сборка: {0} {1} {2}%", "Assembling: {0} {1} {2}%");
        public static readonly Text SlotsFull = new("Мест в хабе нет", "Hub is full");
        public static readonly Text HubBusy = new("Хаб занят сборкой", "Hub is busy");
        public static readonly Text Depth = new("L{0}", "L{0}"); // уровень глубины шахтёра
        public static readonly Text Cage = new("Клеть", "Cage");   // буфер грузовой клети (GDD §5)

        static readonly string[] Roman = { "I", "II", "III" };

        /// <summary>Модель юнита: «Mk II».</summary>
        public static string MkName(int mk) => string.Format(Mk, Roman[mk - 1]);

        /// <summary>Название здания по id его дефа.</summary>
        public static Text BuildingName(string id) => id switch
        {
            "command_center" => CommandCenter,
            "lift" => Lift,
            "storage" => Storage,
            "wind_turbine" => WindTurbine,
            "smelter" => Smelter,
            "lab" => Lab,
            "drone_hub" => DroneHub,
            "gun_turret" => GunTurret,
            _ => throw new System.ArgumentOutOfRangeException(nameof(id), id),
        };

        /// <summary>Название юнита по id его дефа.</summary>
        public static Text UnitName(string id) => id switch
        {
            "cargo_drone" => CargoDrone,
            "miner_drone" => MinerDrone,
            _ => throw new System.ArgumentOutOfRangeException(nameof(id), id),
        };

        public static Text BranchName(Branch branch) => branch switch
        {
            Branch.Mining => Mining,
            Branch.Combat => Combat,
            Branch.Logistics => Logistics,
            _ => throw new System.ArgumentOutOfRangeException(nameof(branch), branch, null),
        };

        /// <summary>Название технологии по id её дефа.</summary>
        public static Text TechName(string id) => id switch
        {
            "drill_2" => Drill2,
            "miner_drone" => MinerDrone,
            "drill_3" => Drill3,
            "drilling_rig" => DrillingRig,
            "resonant_drill" => ResonantDrill,
            "seismic_scanner" => SeismicScanner,
            "suit" => Suit,
            "combat_drone" => CombatDrone,
            "pulse_blaster" => PulseBlaster,
            "rocket_turret" => RocketTurret,
            "plasma_cutter" => PlasmaCutter,
            "base_shield" => BaseShield,
            "backpack" => ExtendedBackpack,
            "aerodynamics" => Aerodynamics,
            "jetpack" => Jetpack,
            "fast_lift" => FastLift,
            "cargo_module" => CargoModule,
            "smelting_automation" => SmeltingAutomation,
            _ => throw new System.ArgumentOutOfRangeException(nameof(id), id),
        };

        /// <summary>Эффект технологии строкой: в шаблон подставлены её модификаторы — add как есть, mul приростом.</summary>
        public static string TechEffect(TechDef tech) => string.Format(System.Globalization.CultureInfo.InvariantCulture,
            TechEffectText(tech.id), System.Array.ConvertAll(tech.modifiers, m => (object)(m.op == Op.Add ? m.value : m.value - 1)));

        static Text TechEffectText(string id) => id switch
        {
            "drill_2" => Drill2Effect,
            "miner_drone" => MinerDroneEffect,
            "drill_3" => Drill3Effect,
            "drilling_rig" => DrillingRigEffect,
            "resonant_drill" => ResonantDrillEffect,
            "suit" => SuitEffect,
            "combat_drone" => CombatDroneEffect,
            "pulse_blaster" => PulseBlasterEffect,
            "rocket_turret" => RocketTurretEffect,
            "plasma_cutter" => PlasmaCutterEffect,
            "base_shield" => BaseShieldEffect,
            "backpack" => BackpackEffect,
            "aerodynamics" => AerodynamicsEffect,
            "jetpack" => JetpackEffect,
            "cargo_module" => CargoModuleEffect,
            "seismic_scanner" or "fast_lift" or "smelting_automation" => EffectPending,
            _ => throw new System.ArgumentOutOfRangeException(nameof(id), id),
        };

        /// <summary>Код ресурса по id его дефа.</summary>
        public static Text Resource(string id) => id switch
        {
            "stone" => Stone,
            "iron_ore" => Iron,
            "copper_ore" => Copper,
            "titanium" => Titanium,
            "crystal" => Crystal,
            "steel" => Steel,
            "cable" => Cable,
            _ => throw new System.ArgumentOutOfRangeException(nameof(id), id),
        };
    }

    public sealed class Text
    {
        public readonly string ru, en;

        public Text(string ru, string en)
        {
            this.ru = ru;
            this.en = en;
        }

        public static implicit operator string(Text text) => Texts.English ? text.en : text.ru;
    }
}
