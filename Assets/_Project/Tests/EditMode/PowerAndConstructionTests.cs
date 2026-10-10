using System;
using System.Linq;
using DeepFrontier.Core;
using NUnit.Framework;
using UnityEngine;
using Refusal = DeepFrontier.Core.Construction.Refusal;

namespace DeepFrontier.Tests
{
    public class PowerAndConstructionTests
    {
        static PlanetDef Mars => MineAssemblerTests.Mars;
        static float Half => Mars.avatar.size.x * Mars.avatar.surfaceScale / 2;

        internal static (GameState, Simulation) New()
        {
            var state = GameState.New(Mars, 7);
            return (state, new Simulation(state, Mars));
        }

        internal static int Plot(string id, int nth = 0) =>
            Enumerable.Range(0, Mars.plots.Length).Where(i => Mars.plots[i].building.id == id).ElementAt(nth);

        internal static int Resource(string id) => Array.FindIndex(Mars.resources, r => r.id == id);

        internal static Vector2 Center(int plot) => new(Mars.plots[plot].position.x, Mars.plots[plot].position.z);

        // Аватар стоит вплотную к площадке участка слева.
        internal static void StandAt(GameState state, int plot) =>
            state.avatar.pos = Center(plot) - new Vector2(Mars.plots[plot].building.pad.x / 2 + Half, 0);

        // Тики с курсором в точке базы target; без target — стоит.
        internal static void Run(Simulation sim, float seconds, Vector2? target = null)
        {
            sim.intent = new AvatarIntent { held = target != null, target = target ?? default };
            for (int i = 0; i < Mathf.RoundToInt(seconds * Simulation.Rate); i++)
                sim.Advance(Simulation.Step);
        }

        [TestCase(19, 4, 18, 0.864f, 0.864f)] // ~5 мин: ЦК1 + 2 ветряка; лифт, плавильня, лаборатория, хаб + 2 дрона | 2 турели
        [TestCase(51, 12, 31, 1, 1)]          // ~13 мин: +8 — при K = 1 разбивка на турели не влияет
        [TestCase(90, 24, 49, 1, 1)]          // ~22 мин: +17
        [TestCase(20, 10, 20, 0.8f, 0.6f)]    // турели на полу 0.8, остальные — остаток
        [TestCase(6, 10, 20, 0.6f, 0)]        // не хватает и на 0.8: турели берут всё, остальные стоят
        public void DeficitFeedsTurretsFirst(float generation, float turrets, float others, float turretK, float otherK)
        {
            var power = new Power(generation, turrets, others, Mars.turretFloor); // GDD §4, решение H7
            Assert.AreEqual(turretK, power.turretK, 1e-3f, "турели");
            Assert.AreEqual(otherK, power.otherK, 1e-3f, "остальные");
            Assert.LessOrEqual(power.turretK * turrets + power.otherK * others, generation + 1e-3f, "тратится не больше выработки");
        }

        [Test]
        public void FirstLevelBaseRunsShortAndSlowsCage() // все места ЦК 1, ур. 1, без дронов: 19 против 20
        {
            var (state, sim) = New();
            for (int i = 0; i < Mars.plots.Length; i++)
                if (Mars.plots[i].unlock == 1) state.plots[i] = 1;
            var power = Power.Of(state, Mars);
            Assert.AreEqual((19f, 20f), (power.generation, power.consumption));
            Assert.AreEqual(0.95f, power.turretK, 1e-4f);
            Assert.AreEqual(0.95f, power.otherK, 1e-4f);

            AvatarInCage.Board(state, Mars, 0);
            for (int i = 0; i < Simulation.Rate; i++)
            {
                sim.intent = new AvatarIntent { held = true, target = state.avatar.pos + new Vector2(0, 10) };
                sim.Advance(Simulation.Step);
            }
            Assert.AreEqual(6 * 0.95f, state.avatar.cage, 0.01f, "клеть за секунду × K остальных");
        }

        [Test]
        public void LayingChargesAfterTwoSecondsThenTimerBuilds() // GDD §5: Плавильня 1 — 25 Кам, 20 Fe, 15 с
        {
            var (state, sim) = New();
            int smelter = Plot("smelter");
            state.avatar.pos = Center(smelter); // зашёл на пустой участок
            Assert.IsTrue(sim.construction.Lay(smelter));

            Run(sim, 2 - Simulation.Step);
            CollectionAssert.AreEqual(new[] { 150, 90 }, state.storage.Take(2), "до конца закладки не списано");
            Run(sim, Simulation.Step);
            CollectionAssert.AreEqual(new[] { 125, 70 }, state.storage.Take(2));

            Run(sim, 15 - Simulation.Step);
            Assert.AreEqual(0, state.plots[smelter], "ещё строится");
            Run(sim, Simulation.Step);
            Assert.AreEqual(1, state.plots[smelter]);
        }

        [Test]
        public void LeavingCancelsLayingAndPlateLetsOutButNotIn() // GDD §5
        {
            var (state, sim) = New();
            int smelter = Plot("smelter");
            var center = Center(smelter);
            state.avatar.pos = center;
            sim.construction.Lay(smelter);

            Run(sim, 2, center + new Vector2(10, 0)); // с плиты закладки уходит свободно
            Assert.AreEqual(-1, state.laying, "отошёл — сброс");
            CollectionAssert.AreEqual(new[] { 150, 90 }, state.storage.Take(2), "ничего не потрачено");
            Run(sim, 2, center);
            Assert.AreEqual(center.x, state.avatar.pos.x, 0.01f, "сброшенный участок снова проходим");

            sim.construction.Lay(smelter);
            Run(sim, 2);
            Run(sim, 2, center + new Vector2(10, 0));
            Run(sim, 2, center);
            float edge = center.x + Mars.plots[smelter].building.pad.x / 2 + Half;
            Assert.AreEqual(edge, state.avatar.pos.x, 0.01f, "в плиту стройки не войти");
        }

        [Test]
        public void CommandCenterLimitsQueueLevelsAndPlaces() // GDD §5
        {
            var (state, sim) = New();
            var construction = sim.construction;
            int cc = Plot("command_center"), smelter = Plot("smelter"), lab = Plot("lab"), wind3 = Plot("wind_turbine", 2);
            Assert.AreEqual(Refusal.Cost, construction.Check(cc), "ЦК 2 — нужны Ст и Кб");
            Assert.AreEqual(Refusal.CommandCenter, construction.Check(Plot("storage")), "Склад 2 при ЦК 1");
            Assert.AreEqual(Refusal.Locked, construction.Check(wind3), "третье место ветряка — с ЦК 2");
            Assert.IsFalse(construction.Lay(lab), "аватар не у участка");

            state.avatar.pos = Center(smelter);
            construction.Lay(smelter);
            Run(sim, 2);
            Assert.AreEqual(Refusal.Building, construction.Check(smelter));
            Assert.AreEqual(Refusal.Queue, construction.Check(lab), "ЦК 1 — одна стройка");

            state.plots[cc] = 2;
            Assert.AreEqual(Refusal.None, construction.Check(lab), "ЦК 2 — две");
            Assert.AreEqual(Refusal.None, construction.Check(wind3));
            state.plots[cc] = 3;
            Assert.AreEqual(Refusal.MaxLevel, construction.Check(cc));
        }

        [Test]
        public void UpgradeRunsOnOldLevelUntilDone() // GDD §4, §5: Ветряк 2 — 20 Кам, 6 Ст, 5 Кб, 20 с; +7 → +11
        {
            var (state, sim) = New();
            int wind = Plot("wind_turbine");
            state.plots[Plot("command_center")] = 2; // +10
            state.storage[Resource("steel")] = 6;
            state.storage[Resource("cable")] = 5;
            StandAt(state, wind);
            Assert.IsTrue(sim.construction.Lay(wind));

            Run(sim, 2 + 20 - Simulation.Step);
            Assert.AreEqual(17f, Power.Of(state, Mars).generation, "строится — работает на прежнем уровне");
            Run(sim, Simulation.Step);
            Assert.AreEqual(21f, Power.Of(state, Mars).generation);
            Assert.AreEqual(0, state.storage[Resource("steel")]);
        }
    }
}
