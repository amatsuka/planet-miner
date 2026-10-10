using System;

namespace DeepFrontier.Core
{
    /// <summary>
    /// Исследования (GDD §12): тир открывают уровень лаборатории и techGate изученных технологий
    /// предыдущего тира, требования — внутри ветки. Одна технология за раз: кнопка в окне дерева
    /// у лаборатории, без закладки, цена списывается на старте. Время делится на скорость лаборатории
    /// и K остальных потребителей (GDD §4).
    /// </summary>
    public sealed class Research
    {
        /// <summary>Почему технологию не начать — для окна дерева.</summary>
        public enum Refusal { None, Done, Lab, Tier, Requires, Busy, Cost }

        readonly GameState state;
        readonly PlanetDef planet;
        readonly int lab; // участок

        public Research(GameState state, PlanetDef planet)
        {
            this.state = state;
            this.planet = planet;
            lab = Array.IndexOf(planet.plots, planet.Lab);
        }

        public Refusal Check(int tech)
        {
            var t = planet.techs[tech];
            if (state.researched[tech]) return Refusal.Done;
            if (Level == 0 || Stat("tier") < t.tier) return Refusal.Lab;
            if (t.tier > 1 && Researched(t.tier - 1) < planet.techGate) return Refusal.Tier;
            if (!Array.TrueForAll(t.requires, r => state.researched[Array.IndexOf(planet.techs, r)])) return Refusal.Requires;
            if (state.research >= 0) return Refusal.Busy;
            return state.Affordable(planet, t.cost) ? Refusal.None : Refusal.Cost;
        }

        /// <summary>Кнопка в окне дерева у лаборатории. Нельзя — false, ничего не меняется.</summary>
        public bool Start(int tech)
        {
            if (AvatarOnSurface.At(state, planet) != lab || Check(tech) != Refusal.None) return false;
            state.Pay(planet, planet.techs[tech].cost);
            (state.research, state.researchDone) = (tech, 0);
            return true;
        }

        /// <summary>Время технологии на скорости лаборатории, с; лаборатории нет — на скорости 1-го уровня.</summary>
        public float Seconds(int tech) => planet.techs[tech].time / planet.Lab.building.Stat("speed", Math.Max(Level, 1));

        /// <summary>С какого уровня лаборатория открывает тир — для причины Refusal.Lab.</summary>
        public int LabFor(int tier)
        {
            var lab = planet.Lab.building;
            for (int level = 1; level <= lab.levels.Length; level++)
                if (lab.Stat("tier", level) >= tier) return level;
            return lab.levels.Length;
        }

        public void Tick()
        {
            if (state.research < 0) return;
            state.researchDone += Stat("speed") * Power.Of(state, planet).otherK * Simulation.Step;
            if (state.researchDone < planet.techs[state.research].time) return;
            state.researched[state.research] = true;
            (state.research, state.researchDone) = (-1, 0);
        }

        int Researched(int tier)
        {
            int n = 0;
            for (int i = 0; i < planet.techs.Length; i++)
                if (state.researched[i] && planet.techs[i].tier == tier) n++;
            return n;
        }

        int Level => state.plots[lab];

        float Stat(string stat) => planet.Lab.building.Stat(stat, Level);
    }
}
