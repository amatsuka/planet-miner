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

        // Шахта, в блоках (GDD §9).
        public int mineWidth;
        public int shaftWidth; // ствол лифта по центру шахты
        public int chunkWidth;
        public int chunkHeight;
    }
}
