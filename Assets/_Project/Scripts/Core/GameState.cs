using System;

namespace DeepFrontier.Core
{
    /// <summary>Единственное состояние партии (GDD §16): только id и числа, без объектов Unity.</summary>
    public sealed class GameState
    {
        public int tick;
        public Block[,] mine; // [x, y]: x слева направо, y — ряд от поверхности вниз
        public int[,] hp;     // прочность блоков mine; пусто — 0
        public int[] storage; // склад по PlanetDef.resources
        public int[] plots;   // уровень здания на участке PlanetDef.plots[i], 0 — участок пуст

        /// <summary>Новая партия. M1: построены все участки, стартовый набор GDD §5 — со стройкой (M3).</summary>
        public static GameState New(PlanetDef planet, int seed)
        {
            var plots = new int[planet.plots.Length];
            Array.Fill(plots, 1);
            var lift = planet.Lift;
            int depth = (int)lift.building.Stat("depth", plots[Array.IndexOf(planet.plots, lift)]);
            var mine = MineAssembler.Assemble(planet, seed, depth);

            var hp = new int[mine.GetLength(0), mine.GetLength(1)];
            for (int y = 0; y < mine.GetLength(1); y++)
            {
                var level = planet.LevelAt(y);
                for (int x = 0; x < mine.GetLength(0); x++)
                    hp[x, y] = level.Hp(mine[x, y]);
            }
            return new GameState
            {
                mine = mine, hp = hp, plots = plots,
                storage = Array.ConvertAll(planet.resources, r => r.start),
            };
        }
    }

    /// <summary>Блок шахты. Руды — свои значения: их прочность и ресурс — в OreDef уровня.</summary>
    public enum Block : byte { Empty, Rock, Boulder, Iron }
}
