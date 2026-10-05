using UnityEngine;

namespace DeepFrontier.Core
{
    /// <summary>Ресурс (GDD §3, §14).</summary>
    [CreateAssetMenu(menuName = "Deep Frontier/Resource")]
    public sealed class ResourceDef : ScriptableObject
    {
        public string id;
    }
}
