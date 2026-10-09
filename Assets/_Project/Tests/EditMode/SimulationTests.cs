using DeepFrontier.Core;
using NUnit.Framework;

namespace DeepFrontier.Tests
{
    public class SimulationTests
    {
        [Test]
        public void FramesShorterThanStepLoseNoTicks()
        {
            var state = GameState.New(MineAssemblerTests.Mars, 7);
            var simulation = new Simulation(state, MineAssemblerTests.Mars);
            for (int i = 0; i < 100; i++)
                simulation.Advance(1f / 64); // 1.5625 с кадрами короче шага
            Assert.AreEqual(78, state.tick); // 1.5625 / 0.02 = 78.1
        }
    }
}
