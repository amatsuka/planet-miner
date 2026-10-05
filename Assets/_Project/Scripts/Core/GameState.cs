namespace DeepFrontier.Core
{
    /// <summary>Единственное состояние партии (GDD §16): только id и числа, без объектов Unity.</summary>
    public sealed class GameState
    {
        public int tick;
        public Block[,] mine; // [x, y]: x слева направо, y — ряд от поверхности вниз
    }

    public enum Block : byte { Empty, Rock }
}
