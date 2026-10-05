using System;

namespace DeepFrontier.Core
{
    /// <summary>
    /// Сетка шахты из дефов уровней и seed (GDD §9, §16): уровни идут сверху вниз, каждый
    /// собран из своих ручных шаблонов чанков; по центру прорезан ствол лифта.
    /// </summary>
    public static class MineAssembler
    {
        public static Block[,] Assemble(PlanetDef planet, int seed)
        {
            int cw = planet.chunkWidth, ch = planet.chunkHeight;
            if (cw <= 0 || ch <= 0 || planet.mineWidth % cw != 0)
                throw new InvalidOperationException(
                    $"{planet.id}: ширина шахты {planet.mineWidth} не делится на чанки {cw}×{ch}");
            int across = planet.mineWidth / cw;

            int height = 0;
            foreach (var level in planet.depthLevels)
                height += level.chunkRows * ch;

            var mine = new Block[planet.mineWidth, height];
            var rng = new Random(seed);
            int top = 0;
            foreach (var level in planet.depthLevels)
            {
                int slots = level.chunkRows * across;
                int[] deck = Deal(level, slots, rng);
                for (int i = 0; i < slots; i++)
                    Stamp(mine, level, deck[i], (i % across) * cw, top + (i / across) * ch, cw, ch);
                top += level.chunkRows * ch;
            }

            int shaft = (planet.mineWidth - planet.shaftWidth) / 2;
            for (int y = 0; y < height; y++)
                for (int x = shaft; x < shaft + planet.shaftWidth; x++)
                    mine[x, y] = Block.Empty;
            return mine;
        }

        // Шаблоны «переставляются» (GDD §9): колода из повторов шаблонов на все места,
        // перемешанная целиком, — повторов нет, пока шаблонов хватает на все места.
        static int[] Deal(DepthLevelDef level, int slots, Random rng)
        {
            int n = level.chunks.Length;
            if (n == 0) throw new InvalidOperationException($"{level.id}: нет шаблонов чанков");
            var deck = new int[(slots + n - 1) / n * n];
            for (int i = 0; i < deck.Length; i++) deck[i] = i % n;
            for (int i = deck.Length - 1; i > 0; i--)
            {
                int j = rng.Next(i + 1);
                (deck[i], deck[j]) = (deck[j], deck[i]);
            }
            return deck;
        }

        static void Stamp(Block[,] mine, DepthLevelDef level, int index, int left, int top, int cw, int ch)
        {
            string[] rows = level.chunks[index].rows;
            if (rows?.Length != ch || Array.Exists(rows, r => r.Length != cw))
                throw new InvalidOperationException($"{level.id}, чанк {index}: нужен размер {cw}×{ch}");
            for (int y = 0; y < ch; y++)
                for (int x = 0; x < cw; x++)
                    mine[left + x, top + y] = rows[y][x] switch
                    {
                        '#' => Block.Rock,
                        '.' => Block.Empty,
                        var c => throw new InvalidOperationException($"{level.id}, чанк {index}: неизвестный блок '{c}'"),
                    };
        }
    }
}
