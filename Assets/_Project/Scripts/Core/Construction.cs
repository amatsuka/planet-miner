using System;

namespace DeepFrontier.Core
{
    /// <summary>
    /// Стройка и апгрейд (GDD §5): аватар у участка начинает закладку; пока он там, через layTime
    /// списывается цена и таймер идёт сам; отошёл раньше — закладка сброшена, ничего не потрачено.
    /// Параллельных строек — не больше очереди ЦК, уровень здания не выше ЦК, места открываются
    /// с уровнем ЦК. Пока идёт апгрейд, на участке прежний уровень: здание работает и ест на нём.
    /// Достроенный лифт прорывает ствол до новой глубины.
    /// </summary>
    public sealed class Construction
    {
        /// <summary>Почему стройку на участке не начать.</summary>
        public enum Refusal { None, Locked, MaxLevel, CommandCenter, Building, Queue, Cost }

        readonly GameState state;
        readonly PlanetDef planet;

        public Construction(GameState state, PlanetDef planet)
        {
            this.state = state;
            this.planet = planet;
        }

        public Refusal Check(int plot)
        {
            var p = planet.plots[plot];
            int level = state.plots[plot], cc = state.Level(planet, planet.CommandCenter);
            if (p.unlock > cc) return Refusal.Locked;
            if (level == p.building.levels.Length) return Refusal.MaxLevel;
            if (level + 1 > cc && p != planet.CommandCenter) return Refusal.CommandCenter;
            if (state.build[plot] > 0 || state.laying == plot) return Refusal.Building;
            if (Array.FindAll(state.build, t => t > 0).Length >= planet.CommandCenter.building.Stat("queue", cc))
                return Refusal.Queue;
            return state.Affordable(planet, p.building.levels[level].cost) ? Refusal.None : Refusal.Cost;
        }

        /// <summary>Кнопка меню: закладка у участка, где стоит аватар. Нельзя — false, ничего не меняется.</summary>
        public bool Lay(int plot)
        {
            if (AvatarOnSurface.At(state, planet) != plot || Check(plot) != Refusal.None) return false;
            (state.laying, state.layTicks) = (plot, 0);
            return true;
        }

        public void Tick()
        {
            for (int i = 0; i < state.build.Length; i++)
                if (state.build[i] > 0 && --state.build[i] == 0)
                {
                    int shaft = state.ShaftDepth(planet);
                    state.plots[i]++;
                    if (planet.plots[i] == planet.Lift) state.DigShaft(planet, shaft);
                }

            int plot = state.laying;
            if (plot < 0) return;
            var level = planet.plots[plot].building.levels[state.plots[plot]];
            // Отошёл или ресурс ушёл на другое за время закладки — сброс без трат.
            if (AvatarOnSurface.At(state, planet) != plot || !state.Affordable(planet, level.cost))
            {
                state.laying = -1;
                return;
            }
            if (++state.layTicks < Ticks(planet.layTime)) return;

            state.Pay(planet, level.cost);
            state.build[plot] = Math.Max(1, Ticks(level.buildTime));
            state.laying = -1;
        }

        static int Ticks(float seconds) => (int)Math.Round(seconds * Simulation.Rate);
    }
}
