using System;
using UnityEngine;

namespace DeepFrontier.Core
{
    /// <summary>
    /// Технология (GDD §12, §14). Эффект — модификаторы поверх статов дефов; технология без них
    /// только открывает юнит («Боевой дрон», «Дрон-шахтёр») — его стадия смотрит, изучена ли она.
    /// </summary>
    [CreateAssetMenu(menuName = "Deep Frontier/Tech")]
    public sealed class TechDef : ScriptableObject
    {
        public string id;
        public Branch branch;
        public int tier;           // 1…3
        public TechDef[] requires; // внутри ветки; сверх них — только условие тира
        public Cost[] cost;        // списывается на старте исследования
        public float time;         // с при скорости лаборатории ×1
        public Modifier[] modifiers;
    }

    public enum Branch : byte { Mining, Combat, Logistics }

    /// <summary>
    /// Модификатор стата (GDD §14): stat — «id дефа.имя», у аватара имя — поле `AvatarDef`,
    /// у здания — стат уровня или `power`.
    /// </summary>
    [Serializable]
    public struct Modifier
    {
        public string stat;
        public Op op;
        public float value;
    }

    public enum Op : byte { Add, Mul }
}
