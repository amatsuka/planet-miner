using System;

namespace DeepFrontier.Core
{
    /// <summary>Единственное состояние партии (GDD §16): только id и числа, без объектов Unity.</summary>
    public sealed class GameState
    {
        public int tick;
        public Block[,] mine; // [x, y]: x слева направо, y — ряд от поверхности вниз
        public int[] plots;   // уровень здания на участке PlanetDef.plots[i], 0 — участок пуст

        /// <summary>Новая партия. M1: построены все участки, стартовый набор GDD §5 — со стройкой (M3).</summary>
        public static GameState New(PlanetDef planet, int seed)
        {
            var plots = new int[planet.plots.Length];
            Array.Fill(plots, 1);
            return new GameState { mine = MineAssembler.Assemble(planet, seed), plots = plots };
        }
    }

    public enum Block : byte { Empty, Rock }
}
