using System;
using System.Collections.Generic;
using UnityEngine;

namespace DeepFrontier.Core
{
    /// <summary>
    /// Юнит Дрон-хаба (GDD §6, §14): модели Mk I…; модель не выше `drone_hub.mk` уровня хаба.
    /// </summary>
    [CreateAssetMenu(menuName = "Deep Frontier/Unit")]
    public sealed class UnitDef : ScriptableObject
    {
        public string id;
        public UnitType type;
        public TechDef tech; // открывает юнит; пусто — открыт с хабом
        public float power;  // ⚡ за юнит: минус — потребление (дрон в подземелье −1, GDD §4)
        public GameObject prefab; // вид: грузовой — над базой, шахтёр — в разрезе; корень — центр меша
        public UnitMk[] mk;

        /// <summary>Стат модели mk (1…).</summary>
        public float Stat(string stat, int mk)
        {
            foreach (var s in this.mk[mk - 1].stats)
                if (s.id == stat) return s.value;
            throw new KeyNotFoundException($"{id}: нет стата {stat} у Mk {mk}");
        }
    }

    /// <summary>Шахтёры и боевые дроны делят слоты хаба, грузовые и буровые — свой счёт (GDD §6).</summary>
    public enum UnitType : byte { Cargo, Miner, Rig, Combat }

    [Serializable]
    public sealed class UnitMk
    {
        public Cost[] cost;
        public float buildTime; // с при K = 1
        public int hp;
        public Stat[] stats;    // грузовой: capacity (ед. за рейс), speed (м/с); шахтёр: rate (ед./мин), hardness
    }
}
