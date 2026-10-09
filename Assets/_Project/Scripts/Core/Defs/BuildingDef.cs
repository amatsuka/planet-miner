using System;
using System.Collections.Generic;
using UnityEngine;

namespace DeepFrontier.Core
{
    /// <summary>Здание (GDD §5, §14).</summary>
    [CreateAssetMenu(menuName = "Deep Frontier/Building")]
    public sealed class BuildingDef : ScriptableObject
    {
        public string id;
        public GameObject prefab;    // вид на базе; корень — центр bounds на земле
        public Vector2 pad;          // площадка x × z вокруг корня, м: аватар в неё упирается; ноль — нет
        public bool turret;          // при дефиците энергии берёт свою долю первым (GDD §4)
        public Stat[] stats;         // общие для всех уровней
        public BuildingLevel[] levels;

        /// <summary>Стат на уровне level (1…): эффект уровня, иначе общий; level 0 — только общий.</summary>
        public float Stat(string stat, int level)
        {
            if (level > 0)
                foreach (var s in levels[level - 1].effects)
                    if (s.id == stat) return s.value;
            foreach (var s in stats)
                if (s.id == stat) return s.value;
            throw new KeyNotFoundException($"{id}: нет стата {stat} на уровне {level}");
        }
    }

    [Serializable]
    public sealed class BuildingLevel
    {
        public Cost[] cost;     // пусто — только стартовое (GDD §5)
        public float buildTime; // с
        public float power;     // ⚡: плюс — выработка, минус — потребление (GDD §4)
        public Stat[] effects;  // только то, что меняется от уровня к уровню
    }

    [Serializable]
    public struct Cost
    {
        public ResourceDef resource;
        public int amount;
    }

    /// <summary>Именованное число дефа: эффекты технологий потом бьют по этим id (GDD §14).</summary>
    [Serializable]
    public struct Stat
    {
        public string id;
        public float value;
    }
}
