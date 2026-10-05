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

        // Шахта, в блоках (GDD §9).
        public int mineWidth;
        public int shaftWidth; // ствол лифта по центру шахты
        public int chunkWidth;
        public int chunkHeight;

        /// <summary>Участок лифта: через ось его ствола проходит плоскость разреза (GDD §2).</summary>
        public Plot Lift => Array.Find(plots, p => p.building.id == "lift");
    }

    /// <summary>Участок базы: на нём строится только своё здание (GDD §5).</summary>
    [Serializable]
    public sealed class Plot
    {
        public BuildingDef building;
        public Vector3 position; // корень префаба — центр bounds здания на земле
    }
}
