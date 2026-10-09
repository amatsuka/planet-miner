using UnityEngine;

namespace DeepFrontier.Core
{
    /// <summary>Ресурс (GDD §3, §14).</summary>
    [CreateAssetMenu(menuName = "Deep Frontier/Resource")]
    public sealed class ResourceDef : ScriptableObject
    {
        public string id;
        public int perBlock; // единиц с рудного блока
        public int start;    // на складе в начале партии
    }
}
