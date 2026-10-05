using DeepFrontier.Core;
using NUnit.Framework;
using UnityEditor;

namespace DeepFrontier.Tests
{
    public class MineAssemblerTests
    {
        static PlanetDef Mars =>
            AssetDatabase.LoadAssetAtPath<PlanetDef>("Assets/_Project/ScriptableObjects/PlanetDefs/mars.asset");

        [Test]
        public void SameSeedGivesSameMine()
        {
            Assert.AreEqual(MineAssembler.Assemble(Mars, 7), MineAssembler.Assemble(Mars, 7));
            CollectionAssert.AreNotEqual(MineAssembler.Assemble(Mars, 7), MineAssembler.Assemble(Mars, 8));
        }

        [Test]
        public void MineIs32By30WithTwoBlockShaftInCenter()
        {
            var mine = MineAssembler.Assemble(Mars, 7);
            Assert.AreEqual(32, mine.GetLength(0));
            Assert.AreEqual(30, mine.GetLength(1));

            bool leftWall = false, rightWall = false;
            for (int y = 0; y < 30; y++)
            {
                Assert.AreEqual(Block.Empty, mine[15, y], $"ствол, x 15, y {y}");
                Assert.AreEqual(Block.Empty, mine[16, y], $"ствол, x 16, y {y}");
                leftWall |= mine[14, y] == Block.Rock;
                rightWall |= mine[17, y] == Block.Rock;
            }
            Assert.IsTrue(leftWall && rightWall, "ствол шире двух блоков");
        }
    }
}
