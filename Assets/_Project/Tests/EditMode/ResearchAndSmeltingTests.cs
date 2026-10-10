using System.Collections.Generic;
using System.Linq;
using DeepFrontier.Core;
using NUnit.Framework;
using UnityEngine;
using static DeepFrontier.Tests.PowerAndConstructionTests;
using Refusal = DeepFrontier.Core.Research.Refusal;

namespace DeepFrontier.Tests
{
    public class ResearchAndSmeltingTests
    {
        static PlanetDef Mars => MineAssemblerTests.Mars;

        static TechDef Tech(string id) => MineAssemblerTests.Mars.techs.Single(t => t.id == id);

        static int TechIndex(string id) => System.Array.IndexOf(Mars.techs, Tech(id));

        // База с избытком энергии: все места ветряков — ур. 3, K = 1.
        static (GameState, Simulation) Powered()
        {
            var (state, sim) = New();
            for (int i = 0; i < Mars.plots.Length; i++)
                if (Mars.plots[i].building.id == "wind_turbine") state.plots[i] = 3;
            Assert.AreEqual(1f, Power.Of(state, Mars).otherK);
            return (state, sim);
        }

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

        [Test]
        public void LineSmeltsRecipeAndStopsWhenOutputFull() // GDD §3: 2 Fe → 1 Ст за 3 с, выход 10
        {
            var (state, sim) = Powered();
            state.plots[Plot("smelter")] = 1;
            (state.lines[0].input, state.lines[0].output) = (20, 8);
            state.lines[1].input = 20;

            Run(sim, 4);
            Assert.AreEqual((18, 9), (state.lines[0].input, state.lines[0].output));
            Run(sim, 3);
            Assert.AreEqual((16, 10), (state.lines[0].input, state.lines[0].output));
            Run(sim, 30);
            Assert.AreEqual((16, 10), (state.lines[0].input, state.lines[0].output), "выход полон — линия стоит");
            Assert.AreEqual((20, 0), (state.lines[1].input, state.lines[1].output), "у плавильни 1 одна линия");
        }

        [Test]
        public void SmeltingAndResearchSlowDownWithDeficit() // GDD §4: × K остальных
        {
            var (state, sim) = New();
            for (int i = 0; i < Mars.plots.Length; i++)
                if (Mars.plots[i].unlock == 1) state.plots[i] = 1; // 19 ⚡ против 20 — K 0.95
            state.lines[0].input = 20;
            state.research = TechIndex("drill_2");

            Run(sim, 1);
            Assert.AreEqual(0.95f, state.lines[0].progress, 0.001f);
            Assert.AreEqual(0.95f, state.researchDone, 0.001f);
        }

        [Test]
        public void AvatarFeedsSmelterAndTakesProduct() // GDD §3
        {
            var (state, sim) = Powered();
            int smelter = Plot("smelter"), fe = Resource("iron_ore"), cu = Resource("copper_ore");
            state.plots[smelter] = 1;
            (state.lines[0].input, state.lines[0].output) = (5, 3);
            (state.avatar.backpack[fe], state.avatar.backpack[cu]) = (25, 5);
            StandAt(state, smelter);

            Run(sim, Simulation.Step);
            Assert.AreEqual((20, 0), (state.lines[0].input, state.lines[0].output));
            Assert.AreEqual((10, 5, 3), (state.avatar.backpack[fe], state.avatar.backpack[cu], state.avatar.backpack[Resource("steel")]),
                "медь — для второй линии, она с плавильни 2");
        }

        [Test]
        public void StorageButtonTakesOreForLinesAndHoldsItUntilAvatarLeaves() // GDD §3
        {
            var (state, sim) = Powered();
            int storage = Plot("storage"), fe = Resource("iron_ore"), cu = Resource("copper_ore");
            var backpack = state.avatar.backpack;
            state.plots[Plot("smelter")] = 2; // линии: сталь и кабель
            state.lines[1].input = 15;
            state.storage[cu] = 10;
            Assert.IsFalse(sim.smelting.Fetch(), "не у склада");
            Assert.AreEqual(0, sim.smelting.Fetchable);

            StandAt(state, storage);
            Assert.AreEqual(25, sim.smelting.Fetchable, "меню видит, сколько возьмёт кнопка");
            Assert.AreEqual((0, 90), (backpack[fe], state.storage[fe]), "подсчёт ничего не берёт");
            Assert.IsTrue(sim.smelting.Fetch());
            Assert.AreEqual((20, 5), (backpack[fe], backpack[cu]), "сколько примут входы");
            Assert.AreEqual((70, 5), (state.storage[fe], state.storage[cu]));
            Run(sim, 1);
            Assert.AreEqual(20, backpack[fe], "взятое не сдаётся, пока аватар у склада");
            Assert.IsFalse(sim.smelting.Fetch(), "входы уже покрыты");
            Assert.AreEqual(0, sim.smelting.Fetchable);

            state.avatar.pos -= new Vector2(1, 0);
            Run(sim, Simulation.Step);
            StandAt(state, storage);
            Run(sim, Simulation.Step);
            Assert.AreEqual((0, 0), (backpack[fe], backpack[cu]), "отошёл и вернулся — сдал");
        }

        [Test]
        public void SwitchingRecipeBurnsLineContents() // решение 10.10.2026
        {
            var (state, sim) = Powered();
            int smelter = Plot("smelter");
            state.plots[smelter] = 1;
            state.lines[0] = new Line { recipe = 0, input = 7, output = 3, progress = 1 };
            Assert.IsFalse(sim.smelting.Assign(0, 1), "не у плавильни");

            StandAt(state, smelter);
            Assert.IsFalse(sim.smelting.Assign(1, 0), "вторая линия — с плавильни 2");
            Assert.IsTrue(sim.smelting.Assign(0, 1));
            Assert.AreEqual(new Line { recipe = 1 }, state.lines[0]);
        }

        [Test]
        public void TierNeedsLabLevelAndTwoOfPreviousTier() // GDD §12
        {
            var (state, sim) = Powered();
            int lab = Plot("lab"), jetpack = TechIndex("jetpack");
            Assert.AreEqual(Refusal.Lab, sim.research.Check(TechIndex("drill_2")), "нет лаборатории");
            Assert.AreEqual((1, 2, 3), (sim.research.LabFor(1), sim.research.LabFor(2), sim.research.LabFor(3)), "причина — уровень");
            Assert.AreEqual(30f, sim.research.Seconds(TechIndex("drill_2")), "без лаборатории — время ур. 1");
            state.plots[lab] = 1;
            Assert.AreEqual(Refusal.None, sim.research.Check(TechIndex("drill_2")));
            Assert.AreEqual(Refusal.Lab, sim.research.Check(jetpack), "T2 — с лаборатории 2");

            state.plots[lab] = 2;
            Assert.AreEqual(50 / 1.5f, sim.research.Seconds(jetpack), 1e-4f, "время — на скорости лаборатории");
            state.researched[TechIndex("backpack")] = true;
            Assert.AreEqual(Refusal.Tier, sim.research.Check(jetpack), "одной T1 мало");
            state.researched[TechIndex("suit")] = true; // две из разных веток
            Assert.AreEqual(Refusal.Cost, sim.research.Check(jetpack));
            Assert.AreEqual(Refusal.Requires, sim.research.Check(TechIndex("drill_3")), "Бур III — после Бура II");
            Assert.AreEqual(Refusal.Done, sim.research.Check(TechIndex("suit")));
        }

        [Test]
        public void ResearchChargesOnStartRunsOneAtATimeAndAppliesModifiers() // GDD §12: Бур II — 12 Кам, 18 Fe, 30 с
        {
            var (state, sim) = Powered();
            int lab = Plot("lab"), drill = TechIndex("drill_2"), stone = Resource("stone"), fe = Resource("iron_ore");
            state.plots[lab] = 1;
            var before = (state.storage[stone], state.storage[fe]);
            Assert.IsFalse(sim.research.Start(drill), "не у лаборатории");

            StandAt(state, lab);
            Assert.IsTrue(sim.research.Start(drill));
            Assert.AreEqual((before.Item1 - 12, before.Item2 - 18), (state.storage[stone], state.storage[fe]));
            Assert.AreEqual(Refusal.Busy, sim.research.Check(TechIndex("backpack")));
            Run(sim, 29.9f);
            Assert.IsFalse(state.researched[drill]);
            Run(sim, 0.2f);
            Assert.IsTrue(state.researched[drill]);
            Assert.AreEqual(-1, state.research);
            Assert.AreEqual(8f, state.Modified(Mars, "avatar", "drillRate", Mars.avatar.drillRate));
            Assert.AreEqual(2f, state.DrillHardness(Mars));
        }

        [Test]
        public void ModifiersHitAvatarAndBuildingPower() // GDD §8: рюкзак 45; GDD §4: ветряки +25%
        {
            var (state, _) = New();
            float generation = Power.Of(state, Mars).generation;
            state.researched[TechIndex("backpack")] = state.researched[TechIndex("aerodynamics")] = true;
            Assert.AreEqual(45, state.Backpack(Mars));
            Assert.AreEqual(generation + 7 * 0.25f, Power.Of(state, Mars).generation, 1e-4);
        }

        [TestCase(1, false, 30), TestCase(1, true, 60), TestCase(2, true, 60)] // L3 в данных — с M8
        public void DrillReachesOneLevelBelowShaft(int lift, bool drill2, int depth) // GDD §9: Лифт 1 + Бур II → L2
        {
            var (state, _) = New();
            state.plots[Plot("lift")] = lift;
            state.researched[TechIndex("drill_2")] = drill2;
            Assert.AreEqual(depth, state.DrillDepth(Mars));
        }

        [Test]
        public void LiftUpgradeDigsShaftDeeper() // GDD §5, §9: Лифт 2 — 60 м, станции каждые 10 м
        {
            var (state, sim) = New();
            int left = Mars.ShaftLeft, right = left + Mars.shaftWidth;
            state.mine[left - 1, 35] = Block.Empty; // пробитая стенка
            state.piles.Add(new Pile { cell = new Vector2Int(left, 45), resource = 0, amount = 3 });
            state.build[Plot("lift")] = 1;

            Run(sim, Simulation.Step);
            Assert.AreEqual(60, state.ShaftDepth(Mars));
            for (int y = 30; y < 60; y++)
                for (int x = left; x < right; x++)
                    Assert.AreEqual((Block.Empty, 0), (state.mine[x, y], state.hp[x, y]), $"ствол ({x}, {y})");
            foreach (int y in new[] { 39, 49, 59 })
                Assert.AreEqual((Block.Empty, Block.Empty), (state.mine[left - 1, y], state.mine[right, y]), $"проём станции {y + 1} м");
            Assert.AreEqual(Block.Empty, state.mine[left - 1, 35], "стенку не заливает");
            Assert.IsEmpty(state.piles, "руда из ствола пропала");
        }

        [Test]
        public void MetricsLogSortieAndCommandCenterLevel() // GDD §15
        {
            var (state, sim) = New();
            var log = new List<string>();
            sim.metrics.Logged += log.Add;
            AvatarInCage.Board(state, Mars, 0);
            Run(sim, 2);
            Run(sim, Simulation.Step, state.avatar.pos + new Vector2(0, -10)); // клеть наверх — на базу
            Assert.AreEqual(Place.Surface, state.avatar.place);
            state.build[Plot("command_center")] = 1;
            Run(sim, Simulation.Step);

            Assert.AreEqual(2, log.Count, string.Join("\n", log));
            StringAssert.StartsWith("[metrics] sortie 0:02", log[0]);
            StringAssert.Contains("mine 99%", log[0]);
            StringAssert.StartsWith("[metrics] cc2", log[1]);
        }
    }
}
