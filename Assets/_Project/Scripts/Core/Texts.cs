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
