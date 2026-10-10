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
