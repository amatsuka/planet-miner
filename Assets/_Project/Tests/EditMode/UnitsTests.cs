using System.Linq;
using DeepFrontier.Core;
using NUnit.Framework;

namespace DeepFrontier.Tests
{
    public class UnitsTests
    {
        static PlanetDef Mars => MineAssemblerTests.Mars;

        static UnitDef Unit(string id) => Mars.units.Single(u => u.id == id);

        static string Costs(Cost[] cost) => string.Join(", ", cost.Select(c => $"{c.resource.id} {c.amount}"));

        // GDD §6: стоимость, сборка, HP, производительность.
        [TestCase("cargo_drone", 1, "stone 6, iron_ore 6", 8, 40, "capacity 10, speed 4")]
        [TestCase("cargo_drone", 2, "steel 4, cable 2", 10, 60, "capacity 15, speed 5")]
        [TestCase("cargo_drone", 3, "steel 6, cable 4, titanium 2", 12, 90, "capacity 20, speed 6")]
        [TestCase("miner_drone", 1, "stone 6, iron_ore 10", 10, 40, "rate 6, hardness 1")]
        [TestCase("miner_drone", 2, "steel 6, cable 3", 12, 70, "rate 10, hardness 2")]
        [TestCase("miner_drone", 3, "steel 10, cable 5, titanium 4", 15, 110, "rate 15, hardness 3")]
        public void UnitMkMatchesGdd(string id, int mk, string cost, float buildTime, int hp, string stats)
        {
            var m = Unit(id).mk[mk - 1];
            Assert.AreEqual(cost, Costs(m.cost));
            Assert.AreEqual(buildTime, m.buildTime);
            Assert.AreEqual(hp, m.hp);
            Assert.AreEqual(stats, string.Join(", ", m.stats.Select(s => $"{s.id} {s.value}")));
        }

        [Test]
        public void UnitsOpenWithHubOrTech() // GDD §4, §6
        {
            CollectionAssert.AreEqual(new[] { "cargo_drone", "miner_drone" }, Mars.units.Select(u => u.id));
            var (cargo, miner) = (Unit("cargo_drone"), Unit("miner_drone"));
            Assert.AreEqual((UnitType.Cargo, true, 0f, 3), (cargo.type, cargo.tech == null, cargo.power, cargo.mk.Length));
            Assert.AreEqual((UnitType.Miner, "miner_drone", -1f, 3), (miner.type, miner.tech.id, miner.power, miner.mk.Length));
            Assert.AreEqual(6, miner.Stat("rate", 1)); // Mk I: блок 3 ед. за 30 с
            // Апгрейд — 60% цены новой модели; шахтёр ниже глубины лифта — ×0.5.
            Assert.AreEqual((0.6f, 0.5f), (Mars.mkUpgrade, Mars.minerFar));
        }

        [Test]
        public void HubAndLiftLevelsMatchGdd() // GDD §5
        {
            var hub = Mars.buildings.Single(b => b.id == "drone_hub");
            var lift = Mars.Lift.building;
            float[] Levels(BuildingDef b, string stat) => new[] { 1, 2, 3 }.Select(l => b.Stat(stat, l)).ToArray();
            CollectionAssert.AreEqual(new[] { 3f, 6, 10 }, Levels(hub, "slots"));
            CollectionAssert.AreEqual(new[] { 3f, 5, 8 }, Levels(hub, "cargo"));
            CollectionAssert.AreEqual(new[] { 1f, 2, 3 }, Levels(hub, "mk"));
            CollectionAssert.AreEqual(new[] { 40f, 80, 150 }, Levels(lift, "rate"));
            CollectionAssert.AreEqual(new[] { 80f, 160, 300 }, Levels(lift, "buffer"));
        }

        [Test]
        public void NewGameHasNoUnitsAndEmptyCage() // GDD §5: помощников нет
        {
            var state = GameState.New(Mars, 1);
            Assert.IsEmpty(state.units);
            Assert.AreEqual((-1, -1), (state.assembly, state.assemblyUnit));
            CollectionAssert.AreEqual(new int[Mars.resources.Length], state.cage);
            CollectionAssert.AreEqual(new int[Mars.resources.Length], state.crates);
        }
    }
}
