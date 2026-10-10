using System;
using UnityEngine;

namespace DeepFrontier.Core
{
    /// <summary>
    /// Дрон-хаб (GDD §6): в меню у участка — сборка юнита и апгрейд модели, по одному юниту за раз,
    /// цена на старте, без закладки, время × K остальных потребителей (GDD §4). Модель не выше `mk`
    /// уровня хаба; апгрейд — `mkUpgrade` цены новой модели, дробное вверх, юнит тем временем работает
    /// на прежней. Шахтёры делят `slots`, грузовые — свой счёт `cargo`. Там же — уровень и руда шахтёра.
    /// </summary>
    public sealed class Hub
    {
        /// <summary>Почему юнит не собрать или не улучшить — для меню хаба.</summary>
        public enum Refusal { None, Hub, Tech, Mk, Slots, Busy, Cost }

        readonly GameState state;
        readonly PlanetDef planet;
        readonly int hub; // участок

        public Hub(GameState state, PlanetDef planet)
        {
            this.state = state;
            this.planet = planet;
            hub = Array.IndexOf(planet.plots, planet.DroneHub);
        }

        /// <summary>Собрать юнит def модели mk; unit ≥ 0 — улучшить этот юнит до mk.</summary>
        public Refusal Check(int def, int mk, int unit = -1)
        {
            var u = planet.units[def];
            if (Level == 0) return Refusal.Hub;
            if (u.tech != null && !state.researched[Array.IndexOf(planet.techs, u.tech)]) return Refusal.Tech;
            if (mk > Mk || unit >= 0 && mk <= state.units[unit].mk) return Refusal.Mk;
            if (unit < 0 && Count(u.type) >= Limit(u.type)) return Refusal.Slots;
            if (state.assembly >= 0) return Refusal.Busy;
            return state.Affordable(planet, Price(def, mk, unit)) ? Refusal.None : Refusal.Cost;
        }

        /// <summary>Цена новой модели; апгрейд — её доля `mkUpgrade`, дробное вверх.</summary>
        public Cost[] Price(int def, int mk, int unit = -1)
        {
            var cost = planet.units[def].mk[mk - 1].cost;
            if (unit < 0) return cost;
            // 10 × 0.6f — это 6.0000002: без допуска ceil дал бы 7.
            return Array.ConvertAll(cost, c => new Cost { resource = c.resource, amount = Mathf.CeilToInt(c.amount * planet.mkUpgrade - 1e-4f) });
        }

        /// <summary>Кнопка меню: собрать юнит. Аватар не у хаба или нельзя — false, ничего не меняется.</summary>
        public bool Build(int def, int mk) => Start(def, mk, -1);

        /// <summary>Кнопка меню: улучшить юнит до модели mk.</summary>
        public bool Upgrade(int unit, int mk) => Start(state.units[unit].def, mk, unit);

        /// <summary>
        /// Переключатели шахтёра: уровень с твёрдостью не выше его модели и руда этого уровня. Аватар
        /// не у хаба, не шахтёр или не подходит — false. Блок, который он бурил, бросает.
        /// </summary>
        public bool Assign(int unit, int level, int ore)
        {
            var u = state.units[unit];
            var def = planet.units[u.def];
            var l = planet.depthLevels[level];
            if (AvatarOnSurface.At(state, planet) != hub || def.type != UnitType.Miner || l.hardness > def.Stat("hardness", u.mk)
                || !Array.Exists(l.ores, o => o.resource == planet.resources[ore]))
                return false;
            (u.level, u.ore, u.cell, u.progress) = (level, ore, new Vector2Int(-1, -1), 0);
            return true;
        }

        public void Tick()
        {
            if (state.assembly < 0) return;
            state.assemblyDone += Power.Of(state, planet).otherK * Simulation.Step;
            if (state.assemblyDone < planet.units[state.assembly].mk[state.assemblyMk - 1].buildTime) return;

            if (state.assemblyUnit >= 0) state.units[state.assemblyUnit].mk = state.assemblyMk;
            else
            {
                var plot = planet.DroneHub.position;
                state.units.Add(new Unit
                {
                    def = state.assembly,
                    mk = state.assemblyMk,
                    ore = Array.IndexOf(planet.resources, planet.depthLevels[0].ores[0].resource), // шахтёр по умолчанию — первая руда L1
                    pos = new Vector2(plot.x, plot.z),
                });
            }
            (state.assembly, state.assemblyUnit, state.assemblyDone) = (-1, -1, 0);
        }

        bool Start(int def, int mk, int unit)
        {
            if (AvatarOnSurface.At(state, planet) != hub || Check(def, mk, unit) != Refusal.None) return false;
            state.Pay(planet, Price(def, mk, unit));
            (state.assembly, state.assemblyMk, state.assemblyUnit, state.assemblyDone) = (def, mk, unit, 0);
            return true;
        }

        /// <summary>Модель не выше этой — по уровню хаба.</summary>
        public int Mk => (int)Stat("mk");

        /// <summary>Сколько юнитов этого счёта хаб держит: грузовые — свой, остальные делят слоты. Буровые (T2) — свой, со своей стадией.</summary>
        public int Limit(UnitType type) => (int)Stat(type == UnitType.Cargo ? "cargo" : "slots");

        public int Count(UnitType type) =>
            state.units.FindAll(u => (planet.units[u.def].type == UnitType.Cargo) == (type == UnitType.Cargo)).Count;

        int Level => state.plots[hub];

        float Stat(string stat) => planet.DroneHub.building.Stat(stat, Level);
    }
}
