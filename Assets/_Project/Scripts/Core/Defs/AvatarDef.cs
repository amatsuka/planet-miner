using UnityEngine;

namespace DeepFrontier.Core
{
    /// <summary>
    /// Аватар (GDD §8): базовые статы до технологий. Числа ощущения (коллизия, тяжесть, углы,
    /// мёртвая зона) — стартовые, правятся по плейтесту.
    /// </summary>
    [CreateAssetMenu(menuName = "Deep Frontier/Avatar")]
    public sealed class AvatarDef : ScriptableObject
    {
        public Vector2 size;        // коллизия в шахте, м
        public float surfaceScale;  // на поверхности та же модель крупнее
        public float speed;         // в шахте, м/с
        public float surfaceSpeed;  // м/с
        public float jumpHeight;    // м
        public float gravity;       // м/с²
        public float jumpAngle;     // курсор выше аватара круче этого угла к горизонту — прыжок, °
        public float deadZone;      // ближе к курсору аватар стоит, м
        public float wallPush;      // отскок толкает от стены на скорости хода, с
        public int drillDamage;     // за удар
        public float drillRate;     // ударов в секунду
        public int drillHardness;
        public int backpack;        // единиц ресурса
        public float battery;
        public float drillDrain;    // ед. батареи в секунду бурения
        public int hp;
        public float armor;         // доля входящего урона, которую гасит броня
    }
}
