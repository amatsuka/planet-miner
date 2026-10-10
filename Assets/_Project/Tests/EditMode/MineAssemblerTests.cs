using System;
using DeepFrontier.Core;
using NUnit.Framework;
using UnityEditor;

namespace DeepFrontier.Tests
{
    public class MineAssemblerTests
    {
        internal static PlanetDef Mars =>
            AssetDatabase.LoadAssetAtPath<PlanetDef>("Assets/_Project/ScriptableObjects/PlanetDefs/mars.asset");

        [Test]
        public void SameSeedGivesSameMine()
        {
            Assert.AreEqual(MineAssembler.Assemble(Mars, 7, 30), MineAssembler.Assemble(Mars, 7, 30));
            CollectionAssert.AreNotEqual(MineAssembler.Assemble(Mars, 7, 30), MineAssembler.Assemble(Mars, 8, 30));
        }

        [Test]
        public void OresTakeExactShareOfRock([Values(1, 7, 42, 1000)] int seed)
        {
            var mine = MineAssembler.Assemble(Mars, seed, 30);
            // GDD §9: доли — от породы уровня, с точностью до округления в блок.
            AssertShares(mine, 0, (Block.Boulder, 0.15), (Block.Iron, 0.10));                        // L1
            AssertShares(mine, 30, (Block.Boulder, 0.10), (Block.Iron, 0.06), (Block.Copper, 0.10)); // L2
        }

        static void AssertShares(Block[,] mine, int top, params (Block block, double share)[] ores)
        {
            var count = new int[Enum.GetValues(typeof(Block)).Length];
            int solid = 0;
            for (int y = top; y < top + 30; y++)
                for (int x = 0; x < 32; x++)
                {
                    if (mine[x, y] != Block.Empty) solid++;
                    count[(int)mine[x, y]]++;
                }
            foreach (var (block, share) in ores)
                Assert.AreEqual(share, (double)count[(int)block] / solid, 0.5 / solid, $"{block} с ряда {top}");
        }

        [Test]
        public void ShaftReachesLiftDepthWithOpeningsAtStations()
        {
            var mine = MineAssembler.Assemble(Mars, 7, 20); // станции 0, 10, 20 м
            Assert.AreEqual(32, mine.GetLength(0));
            Assert.AreEqual(60, mine.GetLength(1)); // L1 и L2

            bool belowShaft = false;
            for (int y = 0; y < 30; y++)
            {
                if (y >= 20)
                {
                    belowShaft |= mine[15, y] != Block.Empty || mine[16, y] != Block.Empty;
                    continue;
                }
                Assert.AreEqual(Block.Empty, mine[15, y], $"ствол, x 15, y {y}");
                Assert.AreEqual(Block.Empty, mine[16, y], $"ствол, x 16, y {y}");
                bool opening = y == 9 || y == 19; // ряд над полом станции 10 и 20 м
                Assert.AreEqual(opening, mine[14, y] == Block.Empty, $"левая стенка, y {y}");
                Assert.AreEqual(opening, mine[17, y] == Block.Empty, $"правая стенка, y {y}");
            }
            Assert.IsTrue(belowShaft, "ствол прорыт ниже глубины лифта");
        }
    }
}
