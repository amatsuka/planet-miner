using System;
using UnityEngine;

namespace DeepFrontier.Core
{
    /// <summary>Корень дефов планеты (GDD §14, §16).</summary>
    [CreateAssetMenu(menuName = "Deep Frontier/Planet")]
    public sealed class PlanetDef : ScriptableObject
    {
        public string id;
        public ResourceDef[] resources;
        public BuildingDef[] buildings;
        public DepthLevelDef[] depthLevels; // сверху вниз
        public Plot[] plots;                // фиксированные участки базы (GDD §5)
        public Recipe[] recipes;            // плавильни (GDD §3)
        public TechDef[] techs;             // по веткам, внутри — по тирам (GDD §12)
        public int techGate;                // тир открывают столько изученных предыдущего (GDD §12)
        public UnitDef[] units;             // юниты Дрон-хаба (GDD §6)
        public AvatarDef avatar;
        public float baseMargin; // край базы: столько от площадок крайних участков, м
        public float layTime;     // закладка стройки у участка, с (GDD §5)
        public float turretFloor; // K турелей при дефиците энергии не ниже этого (GDD §4)
        public float mkUpgrade;   // апгрейд модели юнита — эта доля цены новой, дробное вверх (GDD §6)
        public float minerFar;    // шахтёр на уровне ниже глубины лифта — производительность × это (GDD §6)

        // Шахта, в блоках (GDD §9).
        public int mineWidth;
        public int shaftWidth; // ствол лифта по центру шахты
        public int chunkWidth;
        public int chunkHeight;

        /// <summary>Участок лифта: через ось его ствола проходит плоскость разреза (GDD §2).</summary>
        public Plot Lift => Array.Find(plots, p => p.building.id == "lift");

        public Plot Storage => Array.Find(plots, p => p.building.id == "storage");

        public Plot CommandCenter => Array.Find(plots, p => p.building.id == "command_center");

        public Plot Smelter => Array.Find(plots, p => p.building.id == "smelter");

        public Plot Lab => Array.Find(plots, p => p.building.id == "lab");

        public Plot DroneHub => Array.Find(plots, p => p.building.id == "drone_hub");

        /// <summary>Левый столбец ствола лифта в шахте: ствол — shaftWidth столбцов по центру.</summary>
        public int ShaftLeft => (mineWidth - shaftWidth) / 2;

        /// <summary>Уровень глубины, в который попадает ряд шахты y (0 — под поверхностью).</summary>
        public DepthLevelDef LevelAt(int y)
        {
            foreach (var level in depthLevels)
                if ((y -= level.chunkRows * chunkHeight) < 0) return level;
            throw new ArgumentOutOfRangeException(nameof(y), $"{id}: ряд ниже последнего уровня");
        }
    }

    /// <summary>Участок базы: на нём строится только своё здание (GDD §5).</summary>
    [Serializable]
    public sealed class Plot
    {
        public BuildingDef building;
        public Vector3 position; // корень префаба — центр bounds здания на земле
        public int unlock;       // уровень ЦК, с которого участок открыт (GDD §5)
        public int start;        // уровень здания в начале партии, 0 — пусто
    }

    /// <summary>Рецепт плавильни (GDD §3): input → output за time с на линию при скорости ×1.</summary>
    [Serializable]
    public sealed class Recipe
    {
        public Cost input;
        public Cost output;
        public float time;
    }
}
