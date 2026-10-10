using System;

namespace DeepFrontier.Core
{
    /// <summary>
    /// Грузовая клеть лифта (GDD §5): буфер внизу и ящики у устья — один буфер `lift.buffer` на все ресурсы.
    /// Клеть поднимает `lift.rate` ед./мин × K остальных потребителей (GDD §4), больше всего того,
    /// чего внизу больше; поднятое ждёт ящиками, пока его не увезут грузовые дроны. Рюкзак сдаётся
    /// в клеть сам, когда клеть с аватаром стоит на станции ниже верхней и есть грузовой дрон:
    /// сколько примет буфер, остальное остаётся в рюкзаке.
    /// </summary>
    public sealed class LiftCargo
    {
        readonly GameState state;
        readonly PlanetDef planet;

        public LiftCargo(GameState state, PlanetDef planet)
        {
            this.state = state;
            this.planet = planet;
        }

        public void Tick()
        {
            var a = state.avatar;
            if (a.place == Place.Cage && a.cageDir == 0 && a.cage > 0 && Courier)
                for (int r = 0; r < a.backpack.Length; r++)
                {
                    int put = Math.Min(a.backpack[r], state.CageFree(planet));
                    a.backpack[r] -= put;
                    state.cage[r] += put;
                }

            float rate = planet.Lift.building.Stat("rate", state.Level(planet, planet.Lift));
            for (state.lifted += rate / 60 * Power.Of(state, planet).otherK * Simulation.Step; state.lifted >= 1; state.lifted--)
            {
                int r = 0;
                for (int i = 1; i < state.cage.Length; i++)
                    if (state.cage[i] > state.cage[r]) r = i;
                if (state.cage[r] == 0) // пустая клеть подъём впрок не копит
                {
                    state.lifted = 0;
                    break;
                }
                state.cage[r]--;
                state.crates[r]++;
            }
        }

        bool Courier => state.units.Exists(u => planet.units[u.def].type == UnitType.Cargo);
    }
}
