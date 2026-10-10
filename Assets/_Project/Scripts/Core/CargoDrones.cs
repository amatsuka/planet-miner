using System;
using UnityEngine;

namespace DeepFrontier.Core
{
    /// <summary>
    /// Грузовые дроны (GDD §6): свободный дрон берёт рейс, где ждёт больше груза за вычетом уже
    /// заявленного другими, — ящики у устья → склад, склад → вход плавильни (руда рецепта линии),
    /// выход плавильни → склад; места у получателя нет — рейса нет. За рейс — один ресурс, до ёмкости
    /// модели. Летит над базой по прямой, K энергии на него не действует; работы нет — летит в хаб.
    /// Взять меньше заявленного — сколько есть; не принял получатель (сменили рецепт, вход заполнил
    /// аватар) — остаток везёт на склад, склад полон — ждёт у него.
    /// </summary>
    public sealed class CargoDrones
    {
        readonly GameState state;
        readonly PlanetDef planet;
        readonly Smelting smelting;
        readonly Vector2[] spots; // по Spot

        public CargoDrones(GameState state, PlanetDef planet, Smelting smelting)
        {
            this.state = state;
            this.planet = planet;
            this.smelting = smelting;
            spots = Array.ConvertAll(new[] { planet.DroneHub, planet.Lift, planet.Storage, planet.Smelter },
                p => new Vector2(p.position.x, p.position.z));
        }

        public void Tick()
        {
            foreach (var unit in state.units)
            {
                var def = planet.units[unit.def];
                if (def.type != UnitType.Cargo) continue;
                if (unit.trip.amount == 0) Dispatch(unit, (int)def.Stat("capacity", unit.mk));
                ref var t = ref unit.trip;
                var target = spots[(int)(t.amount == 0 ? Spot.Hub : t.loaded ? t.to : t.from)];
                unit.pos = Vector2.MoveTowards(unit.pos, target, def.Stat("speed", unit.mk) * Simulation.Step);
                if (unit.pos != target || t.amount == 0) continue;

                if (!t.loaded)
                {
                    t.amount = Math.Min(t.amount, Has(t.from, t.line, t.resource));
                    Move(t.from, t.line, t.resource, -t.amount);
                    t.loaded = t.amount > 0;
                    continue;
                }
                int put = Math.Min(t.amount, Room(t.to, t.line, t.resource));
                Move(t.to, t.line, t.resource, put);
                if ((t.amount -= put) > 0) t.to = Spot.Storage;
            }
        }

        void Dispatch(Unit unit, int capacity)
        {
            int best = 0;
            void Offer(Spot from, Spot to, int line, int r)
            {
                int n = Math.Min(Has(from, line, r) - Claimed(from, line, r), Room(to, line, r) - Incoming(to, line, r));
                if (n <= best) return;
                best = n;
                unit.trip = new Trip { from = from, to = to, line = line, resource = r, amount = Math.Min(n, capacity) };
            }

            for (int r = 0; r < state.crates.Length; r++) Offer(Spot.Crates, Spot.Storage, 0, r);
            for (int i = 0; i < smelting.Working; i++)
            {
                Offer(Spot.Storage, Spot.Smelter, i, smelting.Resource(state.lines[i].recipe, true));
                Offer(Spot.Smelter, Spot.Storage, i, smelting.Resource(state.lines[i].recipe, false));
            }
        }

        // Сколько ресурса r лежит в точке; у линии — только продукт её нынешнего рецепта.
        int Has(Spot spot, int line, int r) => spot switch
        {
            Spot.Crates => state.crates[r],
            Spot.Storage => state.storage[r],
            _ => Line(line, r, false) ? state.lines[line].output : 0,
        };

        // Сколько ресурса r примет точка: склад — до лимита, линия — вход, если это руда её рецепта.
        int Room(Spot spot, int line, int r) => spot == Spot.Storage
            ? Math.Max(0, (int)planet.Storage.building.Stat("capacity", state.Level(planet, planet.Storage)) - state.storage[r])
            : Line(line, r, true) ? smelting.Room(line) : 0;

        void Move(Spot spot, int line, int r, int n)
        {
            if (spot == Spot.Crates) state.crates[r] += n;
            else if (spot == Spot.Storage) state.storage[r] += n;
            else if (n > 0) state.lines[line].input += n;
            else state.lines[line].output += n;
        }

        bool Line(int line, int r, bool input) => line < smelting.Working && smelting.Resource(state.lines[line].recipe, input) == r;

        // Заявлено другими дронами, ещё не взято.
        int Claimed(Spot spot, int line, int r)
        {
            int n = 0;
            foreach (var u in state.units)
                if (!u.trip.loaded && u.trip.from == spot && Same(u.trip, spot, line, r)) n += u.trip.amount;
            return n;
        }

        // Везут или летят взять для этой точки.
        int Incoming(Spot spot, int line, int r)
        {
            int n = 0;
            foreach (var u in state.units)
                if (u.trip.to == spot && Same(u.trip, spot, line, r)) n += u.trip.amount;
            return n;
        }

        static bool Same(Trip t, Spot spot, int line, int r) => t.resource == r && (spot != Spot.Smelter || t.line == line);
    }
}
