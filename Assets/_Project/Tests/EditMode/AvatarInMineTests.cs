using DeepFrontier.Core;
using NUnit.Framework;
using UnityEngine;

namespace DeepFrontier.Tests
{
    public class AvatarInMineTests
    {
        const int Top = 20; // ряд шахты, с которого кладётся карта комнаты; выше — пусто

        // Комната в пустой шахте L1: '#' порода, 'o' глыба, 'i' железо, 'A' — аватар стоит на полу клетки.
        static (GameState, AvatarInMine) Room(PlanetDef planet, params string[] rows)
        {
            var state = GameState.New(planet, 7);
            var mine = state.mine;
            for (int y = 0; y < mine.GetLength(1); y++)
                for (int x = 0; x < mine.GetLength(0); x++)
                {
                    char c = y >= Top && y - Top < rows.Length && x < rows[y - Top].Length ? rows[y - Top][x] : '.';
                    mine[x, y] = c switch { '#' => Block.Rock, 'o' => Block.Boulder, 'i' => Block.Iron, _ => Block.Empty };
                    state.hp[x, y] = planet.LevelAt(y).Hp(mine[x, y]);
                    if (c == 'A')
                        state.avatar.pos = new Vector2(x + (1 - planet.avatar.size.x) / 2, y + 1 - planet.avatar.size.y);
                }
            return (state, new AvatarInMine(state, planet));
        }

        static (GameState, AvatarInMine) Room(params string[] rows) => Room(MineAssemblerTests.Mars, rows);

        // Курсор держат на смещении offset от центра аватара — как клавиатура.
        static void Hold(GameState state, AvatarInMine avatar, Vector2 offset) => avatar.Tick(new AvatarIntent
        {
            held = true,
            target = state.avatar.pos + MineAssemblerTests.Mars.avatar.size / 2 + offset,
        });

        [TestCase('#', 0.5f), TestCase('o', 1.0f), TestCase('i', 1.25f)] // GDD §9: L1, Бур I
        public void DrillBreaksL1BlockInGddTime(char block, float seconds)
        {
            var (state, avatar) = Room("A" + block, "##");
            int ticks = 0;
            while (state.mine[1, Top] != Block.Empty && ticks < 200)
            {
                Hold(state, avatar, new Vector2(10, 0));
                ticks++;
            }
            Assert.AreEqual(seconds, ticks * Simulation.Step, Simulation.Step);
        }

        [Test]
        public void WalksAtSpeedAndJumpsToHeight() // GDD §8: 5 м/с, прыжок 2.2 м
        {
            var (state, avatar) = Room("A..........", "###########");
            float x = state.avatar.pos.x;
            for (int i = 0; i < Simulation.Rate; i++) Hold(state, avatar, new Vector2(100, 0));
            Assert.AreEqual(5f, state.avatar.pos.x - x, 0.01f, "ход за секунду");

            float floor = state.avatar.pos.y, top = floor;
            for (int i = 0; i < Simulation.Rate; i++)
            {
                Hold(state, avatar, new Vector2(0, -100));
                top = Mathf.Min(top, state.avatar.pos.y);
            }
            Assert.AreEqual(2.2f, floor - top, 0.01f, "высота прыжка");
        }

        [Test]
        public void BatteryDrainsWhileDrillingAndEmptyStopsDrill() // GDD §8: 1 ед./с
        {
            var (state, avatar) = Room("Ao", "##");
            for (int i = 0; i < Simulation.Rate - 1; i++) Hold(state, avatar, new Vector2(10, 0));
            Assert.AreEqual(Block.Boulder, state.mine[1, Top], "глыба держит секунду");
            Assert.AreEqual(120 - 0.98f, state.avatar.battery, 0.001f);

            state.avatar.battery = 0;
            int hp = state.hp[1, Top];
            for (int i = 0; i < Simulation.Rate; i++) Hold(state, avatar, new Vector2(10, 0));
            Assert.AreEqual(hp, state.hp[1, Top], "пустая батарея — бур выключен");
            Assert.AreEqual(0, state.avatar.battery);
        }

        [Test]
        public void BackpackTakesOreUpToLimitRestFallsToFloorAndIsPickedUp() // GDD §8: рюкзак 30
        {
            var (state, avatar) = Room(".Ai...", "##.###", "######");
            state.avatar.backpack[0] = 28; // Кам; железо — 3 ед. с блока (GDD §3)
            for (int i = 0; i < 2 * Simulation.Rate; i++) Hold(state, avatar, new Vector2(10, 0));

            Assert.AreEqual(Block.Empty, state.mine[2, Top]);
            CollectionAssert.AreEqual(new[] { 28, 2, 0, 0, 0, 0, 0 }, state.avatar.backpack);
            Assert.AreEqual(1, state.piles.Count);
            Assert.AreEqual((new Vector2Int(2, Top + 1), 1, 1), (state.piles[0].cell, state.piles[0].resource, state.piles[0].amount),
                "остаток упал в яму под блоком и лежит");
            Assert.AreEqual(Top + 1 + 1 - 0.9f, state.avatar.pos.y, 0.001f, "аватар спрыгнул в яму к руде");

            state.avatar.backpack[0] = 0;
            Hold(state, avatar, new Vector2(10, 0));
            CollectionAssert.AreEqual(new[] { 0, 3, 0, 0, 0, 0, 0 }, state.avatar.backpack, "подобрал касанием");
            Assert.IsEmpty(state.piles);
        }

        [Test]
        public void WallJumpsHerringboneOutOfWellButNotUpOneWall()
        {
            var (state, avatar) = Room("...", "#.#", "#.#", "#.#", "#.#", "#A#", "###");
            for (int i = 0; i < 3 * Simulation.Rate && state.avatar.pos.y + 0.9f > Top + 1; i++)
                Hold(state, avatar, new Vector2(0, -100));
            Assert.LessOrEqual(state.avatar.pos.y + 0.9f, Top + 1, "выбрался из колодца 5 м отскоками");

            (state, avatar) = Room("....#", "....#", "....#", "....#", "....#", "....#", "....#", "..A.#", "#####");
            float floor = state.avatar.pos.y, top = floor;
            for (int i = 0; i < 3 * Simulation.Rate; i++)
            {
                Hold(state, avatar, new Vector2(0.5f, -100));
                top = Mathf.Min(top, state.avatar.pos.y);
            }
            Assert.That(floor - top, Is.InRange(4f, 4.45f), "от одной стены — один отскок за прыжок");
        }

        [TestCase(20, false), TestCase(30, true)]
        public void ShaftBottomStopsDrillAcrossMine(int liftDepth, bool drilled) // GDD §9
        {
            var planet = Object.Instantiate(MineAssemblerTests.Mars);
            var lift = planet.Lift;
            lift.building = Object.Instantiate(lift.building);
            lift.building.levels[0].effects[0].value = liftDepth;
            try
            {
                var (state, avatar) = Room(planet, "A", "#"); // пол — ряд 21: ниже дна ствола 20 м, выше 30 м
                for (int i = 0; i < Simulation.Rate; i++) Hold(state, avatar, new Vector2(0, 10));
                Assert.AreEqual(drilled, state.mine[0, Top + 1] == Block.Empty);
            }
            finally
            {
                Object.DestroyImmediate(lift.building);
                Object.DestroyImmediate(planet);
            }
        }
    }
}
