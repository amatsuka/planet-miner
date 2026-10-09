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

        /// <summary>Код ресурса по id его дефа.</summary>
        public static Text Resource(string id) => id switch
        {
            "stone" => Stone,
            "iron_ore" => Iron,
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
