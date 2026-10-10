using System.Linq;
using DeepFrontier.Core;
using NUnit.Framework;

namespace DeepFrontier.Tests
{
    public class ResearchAndSmeltingTests
    {
        static TechDef Tech(string id) => MineAssemblerTests.Mars.techs.Single(t => t.id == id);

        static string Costs(Cost[] cost) => string.Join(", ", cost.Select(c => $"{c.resource.id} {c.amount}"));

        // GDD §12: ветка, тир, стоимость, время при ×1, требование внутри ветки.
        [TestCase("drill_2", Branch.Mining, 1, "stone 12, iron_ore 18", 30, null)]
        [TestCase("miner_drone", Branch.Mining, 1, "stone 12, iron_ore 12", 25, null)]
        [TestCase("drill_3", Branch.Mining, 2, "steel 15, cable 10, titanium 10", 60, "drill_2")]
        [TestCase("drilling_rig", Branch.Mining, 2, "steel 12, cable 10", 50, "miner_drone")]
        [TestCase("resonant_drill", Branch.Mining, 3, "steel 18, cable 12, crystal 4", 90, "drill_3")]
        [TestCase("seismic_scanner", Branch.Mining, 3, "steel 15, cable 12, crystal 3", 80, null)]
        [TestCase("suit", Branch.Combat, 1, "stone 12, iron_ore 15", 25, null)]
        [TestCase("combat_drone", Branch.Combat, 1, "stone 12, iron_ore 15", 25, null)]
        [TestCase("pulse_blaster", Branch.Combat, 2, "steel 12, cable 8, titanium 6", 50, null)]
        [TestCase("rocket_turret", Branch.Combat, 2, "steel 15, cable 10, titanium 6", 60, null)]
        [TestCase("plasma_cutter", Branch.Combat, 3, "steel 18, cable 12, titanium 8, crystal 4", 90, "pulse_blaster")]
        [TestCase("base_shield", Branch.Combat, 3, "steel 20, cable 15, crystal 5", 90, null)]
        [TestCase("backpack", Branch.Logistics, 1, "stone 15, iron_ore 12", 25, null)]
        [TestCase("aerodynamics", Branch.Logistics, 1, "stone 15, iron_ore 12", 25, null)]
        [TestCase("jetpack", Branch.Logistics, 2, "steel 12, cable 10", 50, null)]
        [TestCase("fast_lift", Branch.Logistics, 2, "steel 12, cable 12, titanium 5", 50, null)]
        [TestCase("cargo_module", Branch.Logistics, 3, "steel 15, cable 12, titanium 6, crystal 3", 80, null)]
        [TestCase("smelting_automation", Branch.Logistics, 3, "steel 18, cable 12, titanium 10, crystal 3", 80, null)]
        public void TechMatchesGdd(string id, Branch branch, int tier, string cost, float time, string requires)
        {
            var tech = Tech(id);
            Assert.AreEqual(branch, tech.branch);
            Assert.AreEqual(tier, tech.tier);
            Assert.AreEqual(cost, Costs(tech.cost));
            Assert.AreEqual(time, tech.time);
            CollectionAssert.AreEqual(requires == null ? new string[0] : new[] { requires }, tech.requires.Select(t => t.id));
        }

        [Test]
        public void TreeIsThreeBranchesByThreeTiersOfTwo() // GDD §12: 18 узлов
        {
            var techs = MineAssemblerTests.Mars.techs;
            Assert.AreEqual(18, techs.Length);
            foreach (var cell in techs.GroupBy(t => (t.branch, t.tier)))
                Assert.AreEqual(2, cell.Count(), cell.Key.ToString());
            Assert.AreEqual(2, MineAssemblerTests.Mars.techGate);
        }

        // Стат после технологии: сумма add, потом произведение mul — по модификаторам одной технологии.
        static float After(string tech, string stat, float value)
        {
            foreach (var m in Tech(tech).modifiers.Where(m => m.stat == stat && m.op == Op.Add)) value += m.value;
            foreach (var m in Tech(tech).modifiers.Where(m => m.stat == stat && m.op == Op.Mul)) value *= m.value;
            return value;
        }

        [Test]
        public void T1EffectsMatchGdd()
        {
            var avatar = MineAssemblerTests.Mars.avatar;
            var wind = MineAssemblerTests.Mars.buildings.Single(b => b.id == "wind_turbine");

            // GDD §8: Бур I 40 DPS тв. 1 → Бур II 80 DPS тв. 2; рюкзак 30 → 45; 100 HP, 0% → 130 HP, 10%.
            Assert.AreEqual(40, avatar.drillDamage * avatar.drillRate);
            Assert.AreEqual(80, avatar.drillDamage * After("drill_2", "avatar.drillRate", avatar.drillRate));
            Assert.AreEqual(2, After("drill_2", "avatar.drillHardness", avatar.drillHardness));
            Assert.AreEqual(45, After("backpack", "avatar.backpack", avatar.backpack));
            Assert.AreEqual(130, After("suit", "avatar.hp", avatar.hp));
            Assert.AreEqual(0.1f, After("suit", "avatar.armor", avatar.armor), 1e-6);
            // GDD §4: «Аэродинамика» +25% ветряков — 3 ветряка ур. 2 и ЦК 2 дают 51 ⚡.
            Assert.AreEqual(51.25f, 10 + 3 * After("aerodynamics", "wind_turbine.power", wind.levels[1].power), 1e-4);
            // Дроны открываются самим фактом изучения (их стадия — M5).
            Assert.IsEmpty(Tech("combat_drone").modifiers);
            Assert.IsEmpty(Tech("miner_drone").modifiers);
        }

        [Test]
        public void EveryModifierHitsExistingStat()
        {
            var mars = MineAssemblerTests.Mars;
            foreach (var m in mars.techs.SelectMany(t => t.modifiers))
            {
                var parts = m.stat.Split('.');
                Assert.AreEqual(2, parts.Length, m.stat);
                if (parts[0] == "avatar")
                    Assert.IsNotNull(typeof(AvatarDef).GetField(parts[1]), m.stat);
                else if (parts[1] != "power")
                    Assert.DoesNotThrow(() => mars.buildings.Single(b => b.id == parts[0]).Stat(parts[1], 1), m.stat);
                else
                    Assert.IsTrue(mars.buildings.Any(b => b.id == parts[0]), m.stat);
            }
        }

        [Test]
        public void RecipesAndSmelterLabLevelsMatchGdd()
        {
            var mars = MineAssemblerTests.Mars;
            // GDD §3: 2 Fe → 1 Ст за 3 с, 2 Cu → 1 Кб за 4 с.
            CollectionAssert.AreEqual(new[] { "iron_ore 2 → steel 1, 3 с", "copper_ore 2 → cable 1, 4 с" },
                mars.recipes.Select(r => $"{Costs(new[] { r.input })} → {Costs(new[] { r.output })}, {r.time} с"));

            // GDD §5: плавильня 1 / 2 / 2 линии × 1 / 1 / 1.5; буферы линии 20 / 10 (GDD §3).
            var smelter = mars.Smelter.building;
            CollectionAssert.AreEqual(new[] { 1f, 2, 2 }, new[] { 1, 2, 3 }.Select(l => smelter.Stat("lines", l)));
            CollectionAssert.AreEqual(new[] { 1f, 1, 1.5f }, new[] { 1, 2, 3 }.Select(l => smelter.Stat("speed", l)));
            Assert.AreEqual(20, smelter.Stat("inputBuffer", 1));
            Assert.AreEqual(10, smelter.Stat("outputBuffer", 1));

            // GDD §5: лаборатория — T1 / T2 / T3, скорость × 1 / 1.5 / 2.
            var lab = mars.buildings.Single(b => b.id == "lab");
            CollectionAssert.AreEqual(new[] { 1f, 2, 3 }, new[] { 1, 2, 3 }.Select(l => lab.Stat("tier", l)));
            CollectionAssert.AreEqual(new[] { 1f, 1.5f, 2 }, new[] { 1, 2, 3 }.Select(l => lab.Stat("speed", l)));
        }

        [Test]
        public void NewGameHasIdleLinesAndNoResearch()
        {
            var mars = MineAssemblerTests.Mars;
            var state = GameState.New(mars, 7);

            Assert.AreEqual(-1, state.research);
            Assert.AreEqual(0, state.researchDone);
            Assert.AreEqual(mars.techs.Length, state.researched.Length);
            Assert.IsFalse(state.researched.Any(r => r));

            Assert.AreEqual(2, state.lines.Length); // верхний уровень плавильни — 2 линии
            CollectionAssert.AreEqual(new[] { 0, 1 }, state.lines.Select(l => l.recipe)); // сталь, кабель
            Assert.IsTrue(state.lines.All(l => l.input == 0 && l.output == 0 && l.progress == 0));
            Assert.AreEqual(0, state.Level(mars, mars.Smelter), "плавильни на старте нет");
        }
    }
}
