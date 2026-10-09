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

            CollectionAssert.AreEqual(new[] { 150, 90 }, state.storage); // Кам, Fe — GDD §3

            for (int y = 0; y < 30; y++) // Лифт 1 — 30 м, вся L1
                Assert.AreEqual(Block.Empty, state.mine[15, y], $"ствол, y {y}");
            Assert.AreEqual(Block.Empty, state.mine[14, 29], "проём станции 30 м");
        }
    }
}
