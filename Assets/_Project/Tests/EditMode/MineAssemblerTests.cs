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
        public void L1OresTakeExactShareOfRock([Values(1, 7, 42, 1000)] int seed)
        {
            var mine = MineAssembler.Assemble(Mars, seed, 30);
            int solid = 0, boulders = 0, iron = 0;
            for (int y = 0; y < 30; y++)
                for (int x = 0; x < 32; x++)
                {
                    if (mine[x, y] != Block.Empty) solid++;
                    if (mine[x, y] == Block.Boulder) boulders++;
                    if (mine[x, y] == Block.Iron) iron++;
                }
            // GDD §9: глыба 15%, железо 10% от породы уровня — с точностью до округления в блок.
            Assert.AreEqual(0.15, (double)boulders / solid, 0.5 / solid, "глыба");
            Assert.AreEqual(0.10, (double)iron / solid, 0.5 / solid, "железо");
        }

        [Test]
        public void ShaftReachesLiftDepthWithOpeningsAtStations()
        {
            var mine = MineAssembler.Assemble(Mars, 7, 20); // станции 0, 10, 20 м
            Assert.AreEqual(32, mine.GetLength(0));
            Assert.AreEqual(30, mine.GetLength(1));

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
