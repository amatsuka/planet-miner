using UnityEngine;

namespace DeepFrontier.Core
{
    /// <summary>
    /// Энергия базы (GDD §4): поток, а не запас — выработка против потребления зданий на участках
    /// по их нынешнему уровню и технологиям, так что на апгрейде здание ест на прежнем; хаб ещё +1 за дрон
    /// в подземелье (`UnitDef.power`). При дефиците турели берут
    /// не меньше turretFloor своей потребности, остальные потребители делят то, что осталось.
    /// </summary>
    public readonly struct Power
    {
        public readonly float generation, consumption;
        public readonly float turretK, otherK; // доля потребности, которую получают: 1 — вся

        public static Power Of(GameState state, PlanetDef planet)
        {
            float generation = 0, turrets = 0, others = 0;
            for (int i = 0; i < planet.plots.Length; i++)
            {
                if (state.plots[i] == 0) continue;
                var building = planet.plots[i].building;
                float power = state.Modified(planet, building.id, "power", building.levels[state.plots[i] - 1].power);
                if (power > 0) generation += power;
                else if (building.turret) turrets -= power;
                else others -= power;
            }
            foreach (var unit in state.units) // в M5 все шахтёры в подземелье; «выбит» и в хабе — M6
                others -= planet.units[unit.def].power;
            return new Power(generation, turrets, others, planet.turretFloor);
        }

        /// <summary>Делёж выработки между турелями и остальными по их потреблению (решение H7).</summary>
        public Power(float generation, float turrets, float others, float turretFloor)
        {
            this.generation = generation;
            consumption = turrets + others;
            float k = consumption > 0 ? Mathf.Min(1, generation / consumption) : 1;
            // Не хватает и на turretFloor — турели берут всю выработку.
            turretK = turrets > 0 ? Mathf.Min(Mathf.Max(k, turretFloor), generation / turrets) : 1;
            otherK = others > 0 ? Mathf.Clamp01((generation - turretK * turrets) / others) : 1;
        }
    }
}
