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
        public int rockHp;
        public int hardness;           // нужная твёрдость бура, для породы и руд уровня
        public OreDef[] ores;

        /// <summary>Полная прочность блока этого уровня; пусто — 0.</summary>
        public int Hp(Block block) => block switch
        {
            Block.Empty => 0,
            Block.Rock => rockHp,
            _ => Array.Find(ores, o => o.block == block)?.hp
                 ?? throw new InvalidOperationException($"{id}: нет руды {block}"),
        };
    }

    [Serializable]
    public sealed class ChunkTemplate
    {
        public string[] rows; // сверху вниз: '#' — порода, '.' — пусто
    }

    /// <summary>Руда уровня: доля — от породы уровня, раскладывается по seed (GDD §9).</summary>
    [Serializable]
    public sealed class OreDef
    {
        public Block block;
        public ResourceDef resource;
        public int hp;
        public float share;
    }
}
