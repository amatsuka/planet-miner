using System;
using UnityEngine;

namespace DeepFrontier.Core
{
    /// <summary>Уровень глубины шахты (GDD §9, §14).</summary>
    [CreateAssetMenu(menuName = "Deep Frontier/Depth Level")]
    public sealed class DepthLevelDef : ScriptableObject
    {
        public string id;
        public int chunkRows;          // высота уровня в рядах чанков
        public ChunkTemplate[] chunks; // ручные шаблоны, переставляются по seed
    }

    [Serializable]
    public sealed class ChunkTemplate
    {
        public string[] rows; // сверху вниз: '#' — порода, '.' — пусто
    }
}
