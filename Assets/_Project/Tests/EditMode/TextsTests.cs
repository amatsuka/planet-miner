using System.Collections.Generic;
using System.Reflection;
using DeepFrontier.Core;
using NUnit.Framework;
using TMPro;
using UnityEditor;

namespace DeepFrontier.Tests
{
    public class TextsTests
    {
        // Атлас статический: знака вне атласа в игре нет, а редактор этого не покажет.
        [TestCase("Exo2-Regular SDF")]
        [TestCase("Exo2-Bold SDF")]
        public void FontAtlasHasEveryCharacter(string font)
        {
            var asset = AssetDatabase.LoadAssetAtPath<TMP_FontAsset>($"Assets/_Project/Fonts/{font}.asset");
            var all = "0123456789:/"; // таймер мм:сс, «есть/лимит» на HUD
            foreach (var field in typeof(Texts).GetFields(BindingFlags.Public | BindingFlags.Static))
                if (field.GetValue(null) is Text text)
                    all += text.ru + text.en;

            Assert.IsTrue(asset.HasCharacters(all, out List<char> missing), "нет в атласе: " + string.Concat(missing));
        }

        [Test]
        public void EveryBuildingHasName()
        {
            var planet = AssetDatabase.LoadAssetAtPath<PlanetDef>("Assets/_Project/ScriptableObjects/PlanetDefs/mars.asset");
            foreach (var building in planet.buildings)
                Assert.DoesNotThrow(() => Texts.BuildingName(building.id), building.id);
        }

        [Test]
        public void EveryTechHasName()
        {
            foreach (var tech in MineAssemblerTests.Mars.techs)
                Assert.DoesNotThrow(() => Texts.TechName(tech.id), tech.id);
        }
    }
}
