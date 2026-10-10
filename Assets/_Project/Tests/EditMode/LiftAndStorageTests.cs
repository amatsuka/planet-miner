using DeepFrontier.Core;
using NUnit.Framework;
using UnityEngine;

namespace DeepFrontier.Tests
{
    public class LiftAndStorageTests
    {
        static PlanetDef Mars => MineAssemblerTests.Mars;
        static Vector2 Mouth => new(Mars.Lift.position.x, Mars.Lift.position.z);

        static (GameState, Simulation) New()
        {
            var state = GameState.New(Mars, 7);
            return (state, new Simulation(state, Mars));
        }

        // Тики симуляции с курсором на смещении offset от центра аватара или в точке мира target —
        // пока аватар не сменил мир: курсор задан в координатах прежнего.
        static void Run(GameState state, Simulation sim, float seconds, Vector2 offset, Vector2? target = null)
        {
            var place = state.avatar.place;
            for (int i = 0; i < Mathf.RoundToInt(seconds * Simulation.Rate) && state.avatar.place == place; i++)
            {
                var a = state.avatar;
                var center = a.place == Place.Surface ? a.pos : a.pos + Mars.avatar.size / 2;
                sim.intent = new AvatarIntent { held = offset != Vector2.zero || target != null, target = target ?? center + offset };
                sim.Advance(Simulation.Step);
            }
        }

        // Отойти от устья, чтобы взвести его, и вернуться — аватар в клети на верхней станции.
        static (GameState, Simulation) InCage()
        {
            var (state, sim) = New();
            Run(state, sim, 0.6f, new Vector2(10, 0));
            Run(state, sim, 1, Vector2.zero, Mouth);
            Assert.AreEqual(Place.Cage, state.avatar.place, "сел у устья");
            return (state, sim);
        }

        [Test]
        public void MouthBoardsOnlyAfterAvatarLeftIt() // GDD §2: зона устья 2.5 м
        {
            var (state, sim) = New();
            Run(state, sim, 1, Vector2.zero, Mouth + new Vector2(0.5f, 0));
            Assert.AreEqual(Place.Surface, state.avatar.place, "после подъёма устье не взведено");

            (state, sim) = InCage();
            Assert.AreEqual((0f, 0), (state.avatar.cage, state.avatar.cageDir), "клеть стоит наверху до команды");
        }

        [Test]
        public void CageRidesAtSpeedCoastsToNextStationAndExitsSideways() // GDD §5: 6 м/с, станции каждые 10 м
        {
            var (state, sim) = InCage();
            Run(state, sim, 1, new Vector2(0, 10));
            Assert.AreEqual(6f, state.avatar.cage, 0.01f, "за секунду");

            Run(state, sim, 4f / 6 - Simulation.Step, Vector2.zero);
            Assert.AreEqual(1, state.avatar.cageDir, "ещё едет");
            Run(state, sim, 2 * Simulation.Step, Vector2.zero);
            Assert.AreEqual((10f, 0), (state.avatar.cage, state.avatar.cageDir), "отпустил — доехал до станции 10 м");

            Run(state, sim, Simulation.Step, new Vector2(-10, 0));
            Assert.AreEqual(Place.Mine, state.avatar.place);
            Assert.AreEqual(new Vector2(Mars.ShaftLeft - 0.8f, 10 - 0.9f), state.avatar.pos, "в проёме станции, на полу");
            Run(state, sim, 0.2f, new Vector2(-10, 0));
            Assert.AreEqual(Place.Mine, state.avatar.place, "идёт от ствола");
        }

        [Test]
        public void CageChargesOnlyStandingAtStation() // GDD §5: 30 ед./с
        {
            var (state, sim) = InCage();
            state.avatar.battery = 0;
            Run(state, sim, 1, Vector2.zero);
            Assert.AreEqual(30f, state.avatar.battery, 0.01f, "у верхней станции");

            Run(state, sim, 1, new Vector2(0, 10));
            Assert.AreEqual(30f, state.avatar.battery, 0.01f, "на ходу не заряжает");

            Run(state, sim, 10, Vector2.zero);
            Assert.AreEqual(120f, state.avatar.battery, "до полной батареи");
        }

        [Test]
        public void ShaftFromMineBoardsCageThatRidesToNearestStationAndUpToSurface()
        {
            var (state, sim) = New();
            int wall = Mars.ShaftLeft - 1;
            state.mine[wall, 12] = Block.Empty; // пробитая стенка ствола между станциями, пол — стенка ряда 13
            state.avatar.place = Place.Mine;
            state.avatar.pos = new Vector2(wall + 0.1f, 13 - 0.9f);
            Run(state, sim, 0.2f, new Vector2(10, 0));
            Assert.AreEqual(Place.Cage, state.avatar.place, "зашёл в ствол — в клети");

            Run(state, sim, 1, Vector2.zero);
            Assert.AreEqual((10f, 0), (state.avatar.cage, state.avatar.cageDir), "с 13 м — до ближайшей станции 10 м");

            Run(state, sim, 2, new Vector2(0, -10));
            Assert.AreEqual(Place.Surface, state.avatar.place, "доехал до верхней станции — на базе");
            Assert.AreEqual(Mouth, state.avatar.pos);
            Assert.IsFalse(state.avatar.armed);
        }

        [Test]
        public void StorageTakesBackpackUpToCapacityOnTouch() // GDD §4: 150 на ресурс, не влезшее — в рюкзаке
        {
            var (state, sim) = New();
            var storage = Mars.Storage;
            state.avatar.backpack[0] = 10; // Кам: склад уже 150 из 150
            state.avatar.backpack[1] = 20; // Fe: 90
            Run(state, sim, 4, Vector2.zero, new Vector2(storage.position.x, storage.position.z));

            Assert.AreEqual(storage.position.z - storage.building.pad.y / 2 - 0.8f, state.avatar.pos.y, 0.001f, "упёрся в площадку");
            CollectionAssert.AreEqual(new[] { 150, 110, 0, 0, 0, 0, 0 }, state.storage);
            CollectionAssert.AreEqual(new[] { 10, 0, 0, 0, 0, 0, 0 }, state.avatar.backpack);
        }

        [Test]
        public void SlidesAlongPadItLeansOn() // вплотную к площадке — не на ней: шаг вдоль края не перебрасывает за площадку
        {
            var (state, sim) = New();
            var storage = Mars.Storage;
            Run(state, sim, 4, Vector2.zero, new Vector2(storage.position.x, storage.position.z));
            var leaning = state.avatar.pos;
            Assert.AreEqual(storage.position.x, leaning.x, 0.2f, "доехал вдоль края под курсор, а не в угол площадки");
            Run(state, sim, 0.2f, Vector2.zero, new Vector2(leaning.x - 100, storage.position.z));
            Assert.Less(state.avatar.pos.x, leaning.x, "скользит влево");
            Assert.AreEqual(leaning.y, state.avatar.pos.y, 0.001f, "прижат к низу площадки");
        }

        [Test]
        public void SurfaceWalksAtSpeedUntilBaseEdge() // GDD §8: поверхность 6 м/с
        {
            var (state, sim) = New();
            state.avatar.pos = new Vector2(20, 5); // справа от склада, впереди пусто до края
            Run(state, sim, 1, Vector2.zero, new Vector2(1000, 5));
            Assert.AreEqual(26f, state.avatar.pos.x, 0.01f, "за секунду");
            Run(state, sim, 10, Vector2.zero, new Vector2(1000, 5));
            float edge = float.MinValue;
            foreach (var plot in Mars.plots) edge = Mathf.Max(edge, plot.position.x + plot.building.pad.x / 2);
            Assert.AreEqual(edge + Mars.baseMargin - 0.8f, state.avatar.pos.x, 0.001f);
        }
    }
}
