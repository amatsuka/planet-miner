using System;
using System.Linq;
using DeepFrontier.Core;
using NUnit.Framework;
using UnityEngine;
using static DeepFrontier.Tests.PowerAndConstructionTests;
using Refusal = DeepFrontier.Core.Hub.Refusal;

namespace DeepFrontier.Tests
{
    /// <summary>Помощники M5 (GDD §5, §6): хаб, грузовая клеть, грузовые дроны, шахтёры.</summary>
    public class HelpersTests
    {
        static PlanetDef Mars => MineAssemblerTests.Mars;
        static int Cargo => Array.FindIndex(Mars.units, u => u.id == "cargo_drone");
        static int Miner => Array.FindIndex(Mars.units, u => u.id == "miner_drone");
        static readonly Vector2Int None = new(-1, -1);

        static string Costs(Cost[] cost) => string.Join(", ", cost.Select(c => $"{c.resource.id} {c.amount}"));

        // Хаб нужного уровня построен, аватар стоит у него.
        static (GameState, Simulation) AtHub(int level)
        {
            var (state, sim) = New();
            int hub = Plot("drone_hub");
            state.plots[hub] = level;
            StandAt(state, hub);
            return (state, sim);
        }

        static Unit Add(GameState state, int def, int mk = 1, string ore = "stone")
        {
            var unit = new Unit { def = def, mk = mk, ore = Resource(ore), pos = Center(Plot("drone_hub")) };
            state.units.Add(unit);
            return unit;
        }

        [Test]
        public void HubBuildsOneUnitAtATimeChargedOnStart() // GDD §6: грузовой Mk I — 6 Кам, 6 Fe, 8 с
        {
            var (state, sim) = AtHub(1);
            int stone = Resource("stone"), iron = Resource("iron_ore");
            var before = (state.storage[stone], state.storage[iron]);
            Assert.IsTrue(sim.hub.Build(Cargo, 1));
            Assert.AreEqual((before.Item1 - 6, before.Item2 - 6), (state.storage[stone], state.storage[iron]), "цена на старте");
            Assert.AreEqual(Refusal.Busy, sim.hub.Check(Cargo, 1), "один юнит за раз");
            Run(sim, 7.9f);
            Assert.IsEmpty(state.units);
            Run(sim, 0.2f);
            Assert.AreEqual((Cargo, 1), (state.units.Single().def, state.units.Single().mk));
            Assert.AreEqual(Refusal.None, sim.hub.Check(Cargo, 1));
        }

        [Test]
        public void HubRefusesByLevelTechModelAndSlots() // GDD §6
        {
            var (state, sim) = New();
            Assert.AreEqual(Refusal.Hub, sim.hub.Check(Cargo, 1));
            state.plots[Plot("drone_hub")] = 1;
            Assert.AreEqual(Refusal.Tech, sim.hub.Check(Miner, 1), "шахтёр — с T1 «Дрон-шахтёр»");
            Assert.AreEqual(Refusal.Mk, sim.hub.Check(Cargo, 2), "Mk II — с хабом 2");
            for (int i = 0; i < 3; i++) Add(state, Cargo);
            Assert.AreEqual(Refusal.Slots, sim.hub.Check(Cargo, 1), "грузовых при хабе 1 — 3");
            state.researched[Array.FindIndex(Mars.techs, t => t.id == "miner_drone")] = true;
            Assert.AreEqual(Refusal.None, sim.hub.Check(Miner, 1), "шахтёры — свой счёт слотов");
        }

        [Test]
        public void UpgradeCostsSixtyPercentUpAndKeepsOldModelUntilDone() // GDD §6
        {
            var (state, sim) = AtHub(3);
            Add(state, Cargo);
            Assert.AreEqual("steel 6, cable 3, titanium 3", Costs(sim.hub.Price(Miner, 3, 0)), "10 Ст ровно в 6, 4 Ti — вверх");
            Assert.AreEqual("steel 3, cable 2", Costs(sim.hub.Price(Cargo, 2, 0)));
            state.storage[Resource("steel")] = state.storage[Resource("cable")] = 10;
            Assert.IsTrue(sim.hub.Upgrade(0, 2));
            Run(sim, 9.9f);
            Assert.AreEqual(1, state.units[0].mk, "пока идёт апгрейд — прежняя модель");
            Run(sim, 0.2f);
            Assert.AreEqual(2, state.units[0].mk, "время сборки новой модели — 10 с");
            Assert.AreEqual(Refusal.Mk, sim.hub.Check(Cargo, 2, 0), "не выше нынешней");
        }

        [Test]
        public void MinerTakesLevelByHardnessAndOreOfThatLevel() // GDD §6
        {
            var (state, sim) = AtHub(2);
            var miner = Add(state, Miner);
            miner.cell = new Vector2Int(3, 3);
            int copper = Resource("copper_ore"), iron = Resource("iron_ore");
            Assert.IsFalse(sim.hub.Assign(0, 1, copper), "L2 твёрже Mk I");
            Assert.IsFalse(sim.hub.Assign(0, 0, copper), "меди на L1 нет");
            Assert.IsTrue(sim.hub.Assign(0, 0, iron));
            Assert.AreEqual((0, iron, None), (miner.level, miner.ore, miner.cell), "прежний блок брошен");
            miner.mk = 2;
            Assert.IsTrue(sim.hub.Assign(0, 1, copper));
        }

        [Test]
        public void BackpackGoesIntoCageBelowOnlyWithCargoDroneUpToSharedBuffer() // GDD §5: буфер Лифта 1 — 80
        {
            var (state, sim) = New();
            var a = state.avatar;
            int iron = Resource("iron_ore");
            a.backpack[iron] = 30;
            AvatarInCage.Board(state, Mars, 10);
            Run(sim, 0.1f);
            Assert.AreEqual(30, a.backpack[iron], "без грузового дрона рюкзак не сдаётся");

            Add(state, Cargo);
            state.crates[Resource("stone")] = 60; // ящики у устья — в том же буфере
            AvatarInCage.Board(state, Mars, 0);
            Run(sim, 0.1f);
            Assert.AreEqual(30, a.backpack[iron], "на верхней станции не сдаётся");

            AvatarInCage.Board(state, Mars, 10);
            Run(sim, Simulation.Step);
            Assert.AreEqual((20, 10), (state.cage[iron], a.backpack[iron]), "сколько примет буфер, остальное — в рюкзаке");
        }

        [Test]
        public void CageLiftsRateTimesKFullestFirst() // GDD §4, §5: 40 ед./мин × K остальных
        {
            var (state, sim) = New();
            for (int i = 0; i < Mars.plots.Length; i++)
                if (Mars.plots[i].unlock == 1) state.plots[i] = 1; // 19 против 20: K 0.95
            int iron = Resource("iron_ore"), stone = Resource("stone");
            (state.cage[iron], state.cage[stone]) = (50, 10);
            Run(sim, 30.5f);
            Assert.AreEqual((19, 0), (state.crates[iron], state.crates[stone]), "30.5 с × 40 / 60 × 0.95 = 19.3");
            Assert.AreEqual(31, state.cage[iron]);
        }

        [Test]
        public void FreeCargoDronesTakeBiggestWaitingLoadMinusClaimed() // GDD §6
        {
            var (state, sim) = New();
            state.plots[Plot("drone_hub")] = state.plots[Plot("smelter")] = 1;
            for (int i = 0; i < 3; i++) Add(state, Cargo);
            int iron = Resource("iron_ore");
            state.crates[iron] = 25;
            state.lines[0].input = (int)Mars.Smelter.building.Stat("inputBuffer", 1); // вход полон — туда не везут
            state.lines[0].output = 10;
            Run(sim, Simulation.Step);
            // 25 в ящиках → 15 за вычетом первого → 5 < 10 продукта.
            CollectionAssert.AreEqual(new[] { Spot.Crates, Spot.Crates, Spot.Smelter }, state.units.Select(u => u.trip.from));
            CollectionAssert.AreEqual(new[] { 10, 10, 10 }, state.units.Select(u => u.trip.amount));
        }

        [Test]
        public void CargoDronesRunCratesSmelterAndStorageThenWaitAtHub() // GDD §6
        {
            var (state, sim) = New();
            int hub = Plot("drone_hub"), smelter = Plot("smelter");
            state.plots[hub] = state.plots[smelter] = 1;
            Add(state, Cargo);
            Add(state, Cargo);
            int iron = Resource("iron_ore"), stone = Resource("stone");
            int ore = sim.smelting.Resource(state.lines[0].recipe, true), product = sim.smelting.Resource(state.lines[0].recipe, false);
            (state.crates[iron], state.crates[stone]) = (25, 5); // Кам на складе 150 из 150 — стоит
            state.lines[0].output = 10;
            int stored = state.storage[iron] + 25, products = state.storage[product];

            Run(sim, 120);
            Assert.AreEqual((0, 5), (state.crates[iron], state.crates[stone]), "ресурс без места на складе стоит");
            Assert.GreaterOrEqual(state.storage[product], products + 10, "продукт — на склад");
            Assert.GreaterOrEqual(stored - state.storage[ore], 20, "вход линии наполнен со склада");

            state.plots[smelter] = 0; // работы нет; руду, которую вёз в плавильню, везёт назад на склад
            Run(sim, 60);
            Assert.IsTrue(state.units.TrueForAll(u => u.pos == Center(hub) && u.trip.amount == 0), "ждут в хабе");
        }

        // Шахта L1 сплошь порода, кроме ствола; блоки ниже — относительно левой стенки ствола L.
        static (GameState, Simulation) SolidMine()
        {
            var (state, sim) = New();
            int left = Mars.ShaftLeft;
            for (int x = 0; x < state.mine.GetLength(0); x++)
                for (int y = 0; y < state.mine.GetLength(1); y++)
                    if (x < left || x >= left + Mars.shaftWidth || y >= state.ShaftDepth(Mars))
                        state.mine[x, y] = Block.Rock;
            return (state, sim);
        }

        static Vector2Int Cell(int dx, int y) => new(Mars.ShaftLeft + dx, y);

        [Test]
        public void MinerBreaksNearestOreConnectedToShaftEveryThirtySeconds() // GDD §6: Mk I — 3 ед. за 30 с
        {
            var (state, sim) = SolidMine();
            Vector2Int wall = Cell(-1, 20), behind = Cell(-2, 20), tunnelEnd = Cell(-5, 5), closed = Cell(-8, 12);
            for (int dx = -1; dx >= -4; dx--) state.mine[Mars.ShaftLeft + dx, 5] = Block.Empty; // тоннель аватара
            foreach (var c in new[] { wall, behind, tunnelEnd, closed }) state.mine[c.x, c.y] = Block.Iron;
            int iron = Resource("iron_ore");
            var miner = Add(state, Miner, 1, "iron_ore");

            Run(sim, 1); // без блока ищет раз в секунду
            Assert.AreEqual(wall, miner.cell, "стенка ствола ближе конца тоннеля");
            Run(sim, 29.9f);
            Assert.AreEqual(Block.Iron, state.mine[wall.x, wall.y]);
            Run(sim, 0.2f);
            Assert.AreEqual((Block.Empty, 3), (state.mine[wall.x, wall.y], state.cage[iron]), "руда сразу в клеть");
            Assert.AreEqual(behind, miner.cell, "вскрытая за ней руда — ближе тоннеля");

            Run(sim, 70);
            Assert.AreEqual((Block.Empty, Block.Iron), (state.mine[tunnelEnd.x, tunnelEnd.y], state.mine[closed.x, closed.y]),
                "руда без связи со стволом не тронута");
            Assert.AreEqual((None, 9), (miner.cell, state.cage[iron] + state.crates[iron]));
        }

        [Test]
        public void TwoMinersTakeDifferentBlocks()
        {
            var (state, sim) = SolidMine();
            Vector2Int a = Cell(-1, 20), b = Cell(Mars.shaftWidth, 25);
            foreach (var c in new[] { a, b }) state.mine[c.x, c.y] = Block.Iron;
            Add(state, Miner, 1, "iron_ore");
            Add(state, Miner, 1, "iron_ore");
            Run(sim, 1);
            CollectionAssert.AreEquivalent(new[] { a, b }, state.units.Select(u => u.cell));
        }

        [Test]
        public void MinerStandsWhileCageBufferIsFull() // GDD §6: места нет — шахтёр стоит
        {
            var (state, sim) = SolidMine();
            var ore = Cell(-1, 20);
            state.mine[ore.x, ore.y] = Block.Iron;
            Add(state, Miner, 1, "iron_ore");
            state.crates[Resource("stone")] = 78; // свободно 2 из 80 — блоку нужно 3
            Run(sim, 32);
            Assert.AreEqual(Block.Iron, state.mine[ore.x, ore.y]);
            state.crates[Resource("stone")] = 0;
            Run(sim, Simulation.Step);
            Assert.AreEqual(Block.Empty, state.mine[ore.x, ore.y]);
        }

        [Test]
        public void MinerBelowLiftDepthWorksAtHalfRate() // GDD §6: Mk II медь 3 ед. / 10 в мин = 18 с, ниже лифта ×0.5
        {
            var (state, sim) = SolidMine();
            state.researched[Array.FindIndex(Mars.techs, t => t.id == "drill_2")] = true; // L2 бурится
            foreach (var c in new[] { Cell(-1, 29), Cell(-1, 30) }) state.mine[c.x, c.y] = Block.Empty; // тоннель аватара в L2
            var copper = Cell(-1, 31);
            state.mine[copper.x, copper.y] = Block.Copper;
            var miner = Add(state, Miner, 2, "copper_ore");
            miner.level = 1;
            Run(sim, 1);
            Assert.AreEqual(copper, miner.cell);
            Run(sim, 35.9f);
            Assert.AreEqual(Block.Copper, state.mine[copper.x, copper.y]);
            Run(sim, 0.2f);
            Assert.AreEqual(Block.Empty, state.mine[copper.x, copper.y]);
        }

        [Test]
        public void FirstEnergyPointWithTwoMinersIsGdd() // GDD §4, ~5 мин: ЦК1, 2 ветряка; лифт, плавильня, лаборатория, хаб + 2 дрона, 2 турели
        {
            var (state, _) = New();
            for (int i = 0; i < Mars.plots.Length; i++)
                if (Mars.plots[i].unlock == 1) state.plots[i] = 1;
            Add(state, Miner);
            Add(state, Miner);
            Add(state, Cargo); // грузовой над базой энергию не ест
            var power = Power.Of(state, Mars);
            Assert.AreEqual((19f, 22f), (power.generation, power.consumption));
            Assert.AreEqual(0.864f, power.otherK, 1e-3f);
        }

        // Замер для итога стадии: сколько добирают два шахтёра Mk I на L1 без тоннелей аватара — только
        // руду в стенках ствола и связанную с ней, за партию 30 мин при пустой клети.
        [TestCase(1), TestCase(7), TestCase(42)]
        public void MinersHaulFromShaftAlone(int seed)
        {
            var state = GameState.New(Mars, seed);
            var miners = new Miners(state, Mars);
            Add(state, Miner, 1, "stone");
            Add(state, Miner, 1, "iron_ore");
            var haul = new int[Mars.resources.Length];
            int last = 0;
            for (int t = 0; t < 30 * 60 * Simulation.Rate; t++)
            {
                state.tick++;
                miners.Tick();
                for (int r = 0; r < haul.Length; r++)
                {
                    if (state.cage[r] > 0) last = state.tick;
                    haul[r] += state.cage[r];
                    state.cage[r] = 0;
                }
            }
            Debug.Log($"[замер M5] seed {seed}: Кам {haul[Resource("stone")]}, Fe {haul[Resource("iron_ore")]}, последний блок на {last / Simulation.Rate} с");
            Assert.Greater(haul.Sum(), 0);
        }
    }
}
