using System;

namespace DeepFrontier.Core
{
    /// <summary>
    /// Метрики плейтеста (GDD §15), что уже есть в игре: время до ЦК 2 и 3, доля времени вне базы,
    /// длина вылазки, время в энергодефиците. Строка — на возвращении из вылазки и на новом уровне ЦК;
    /// в Метрику Яндекса — с SDK (M10).
    /// </summary>
    public sealed class Metrics
    {
        public event Action<string> Logged;

        readonly GameState state;
        readonly PlanetDef planet;
        Place place; // на прошлом тике
        int cc;

        public Metrics(GameState state, PlanetDef planet)
        {
            this.state = state;
            this.planet = planet;
            place = state.avatar.place;
            cc = state.Level(planet, planet.CommandCenter);
        }

        public void Tick()
        {
            var now = state.avatar.place;
            if (now != Place.Surface) state.mineTicks++;
            var power = Power.Of(state, planet);
            if (power.generation < power.consumption) state.deficitTicks++;

            if (place == Place.Surface && now != Place.Surface) state.sortieTick = state.tick;
            if (place != Place.Surface && now == Place.Surface) Log($"sortie {Time(state.tick - state.sortieTick)}");
            place = now;

            int level = state.Level(planet, planet.CommandCenter);
            if (level != cc) Log($"cc{level}");
            cc = level;
        }

        void Log(string what) => Logged?.Invoke(
            $"[metrics] {what} · t {Time(state.tick)} · mine {100 * state.mineTicks / Math.Max(1, state.tick)}% · deficit {Time(state.deficitTicks)}");

        static string Time(int ticks) => TimeSpan.FromSeconds(ticks / Simulation.Rate).ToString(@"m\:ss");
    }
}
