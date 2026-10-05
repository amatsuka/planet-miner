using UnityEngine;

namespace DeepFrontier.Core
{
    /// <summary>Здание (GDD §5, §14).</summary>
    [CreateAssetMenu(menuName = "Deep Frontier/Building")]
    public sealed class BuildingDef : ScriptableObject
    {
        public string id;
        public GameObject prefab; // вид на базе; корень — центр bounds на земле
    }
}
