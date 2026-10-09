using System.Linq;
using DeepFrontier.Core;
using NUnit.Framework;

namespace DeepFrontier.Tests
{
    public class GameStateTests
    {
        [Test]
        public void NewGameTakesBlockHpStartAndShaftFromDefs()
        {
            var state = GameState.New(MineAssemblerTests.Mars, 7);

            for (int y = 0; y < 30; y++)
                for (int x = 0; x < 32; x++)
                    Assert.AreEqual(state.mine[x, y] switch // GDD §9, L1
                    {
                        Block.Rock => 20,
                        Block.Boulder => 40,
                        Block.Iron => 50,
                        _ => 0,
                    }, state.hp[x, y], $"{state.mine[x, y]} в {x}, {y}");

            CollectionAssert.AreEqual(new[] { 150, 90, 0, 0, 0, 0, 0 }, state.storage); // Кам, Fe, Cu, Ti, Кр, Ст, Кб — GDD §3

            for (int y = 0; y < 30; y++) // Лифт 1 — 30 м, вся L1
                Assert.AreEqual(Block.Empty, state.mine[15, y], $"ствол, y {y}");
            Assert.AreEqual(Block.Empty, state.mine[14, 29], "проём станции 30 м");
        }

        [Test]
        public void NewGameBuildsStartSetOnly() // GDD §5: ЦК 1, Лифт 1, Склад 1, Ветряк 1, Турель 1
        {
            var mars = MineAssemblerTests.Mars;
            var state = GameState.New(mars, 7);

            var built = mars.plots.Where((p, i) => state.plots[i] > 0).Select(p => p.building.id).OrderBy(id => id);
            CollectionAssert.AreEqual(new[] { "command_center", "gun_turret", "lift", "storage", "wind_turbine" }, built);
            CollectionAssert.AreEqual(new[] { 1, 1, 1, 1, 1 }, state.plots.Where(l => l > 0));
        }

        [TestCase(1, 2, 2)] // GDD §5: места ветряков 1, 1, 2, 3, турелей 1, 1, 2, 2, 3, 3
        [TestCase(2, 3, 4)]
        [TestCase(3, 4, 6)]
        public void PlacesOpenWithCommandCenter(int cc, int winds, int turrets)
        {
            var open = MineAssemblerTests.Mars.plots.Where(p => p.unlock <= cc).ToLookup(p => p.building.id);

            Assert.AreEqual(winds, open["wind_turbine"].Count());
            Assert.AreEqual(turrets, open["gun_turret"].Count());
            foreach (var id in new[] { "command_center", "lift", "storage", "smelter", "lab", "drone_hub" })
                Assert.AreEqual(1, open[id].Count(), id);
        }
    }
}
