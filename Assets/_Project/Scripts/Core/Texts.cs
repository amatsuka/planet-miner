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
