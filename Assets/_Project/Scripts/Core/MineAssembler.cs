using System;
using System.Collections.Generic;

namespace DeepFrontier.Core
{
    /// <summary>
    /// Сетка шахты из дефов уровней и seed (GDD §9, §16): уровни идут сверху вниз, каждый
    /// собран из своих ручных шаблонов чанков; по центру прорезан ствол лифта до его глубины;
    /// руды разложены по породе каждого уровня.
    /// </summary>
    public static class MineAssembler
    {
        public static Block[,] Assemble(PlanetDef planet, int seed, int shaftDepth)
        {
            int cw = planet.chunkWidth, ch = planet.chunkHeight;
            if (cw <= 0 || ch <= 0 || planet.mineWidth % cw != 0)
                throw new InvalidOperationException(
                    $"{planet.id}: ширина шахты {planet.mineWidth} не делится на чанки {cw}×{ch}");
            int across = planet.mineWidth / cw;

            int height = 0;
            foreach (var level in planet.depthLevels)
                height += level.chunkRows * ch;
            if (shaftDepth > height)
                throw new InvalidOperationException($"{planet.id}: ствол {shaftDepth} м глубже шахты {height} м");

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

            DigShaft(mine, planet, 0, shaftDepth, true);

            top = 0;
            foreach (var level in planet.depthLevels)
            {
                Scatter(mine, level, top, level.chunkRows * ch, rng);
                top += level.chunkRows * ch;
            }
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
            Shuffle(deck, rng);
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

        /// <summary>
        /// Ствол (GDD §9) с глубины from до depth: внутри пусто; у станции проём в обеих стенках — ряд
        /// над её полом, где стоит аватар, приехавший на клети. Станция 0 — поверхность. Стенки между
        /// проёмами при сборке (walls) — порода; при углублении — как есть: пробитая стенка тоже вход
        /// в клеть (GDD §5), а залить породой место, где стоит аватар, нельзя.
        /// </summary>
        public static void DigShaft(Block[,] mine, PlanetDef planet, int from, int depth, bool walls)
        {
            int step = (int)planet.Lift.building.Stat("stationStep", 0);
            int left = planet.ShaftLeft - 1, right = left + planet.shaftWidth + 1;
            for (int y = from; y < depth; y++)
            {
                for (int x = left + 1; x < right; x++)
                    mine[x, y] = Block.Empty;
                bool door = (y + 1) % step == 0;
                if (door || walls) mine[left, y] = mine[right, y] = door ? Block.Empty : Block.Rock;
            }
        }

        // Руды — точной долей от породы уровня (GDD §9): клетки породы перемешаны по seed,
        // первые share × N становятся первой рудой, следующие — второй и т. д.
        static void Scatter(Block[,] mine, DepthLevelDef level, int top, int height, Random rng)
        {
            var rock = new List<(int x, int y)>();
            for (int y = top; y < top + height; y++)
                for (int x = 0; x < mine.GetLength(0); x++)
                    if (mine[x, y] == Block.Rock) rock.Add((x, y));
            Shuffle(rock, rng);

            int next = 0;
            foreach (var ore in level.ores)
            {
                int count = (int)Math.Round(ore.share * rock.Count, MidpointRounding.AwayFromZero);
                if (ore.block <= Block.Rock || next + count > rock.Count)
                    throw new InvalidOperationException($"{level.id}: руда {ore.block} не блок руды или доли больше 1");
                for (int end = next + count; next < end; next++)
                    mine[rock[next].x, rock[next].y] = ore.block;
            }
        }

        static void Shuffle<T>(IList<T> list, Random rng)
        {
            for (int i = list.Count - 1; i > 0; i--)
            {
                int j = rng.Next(i + 1);
                (list[i], list[j]) = (list[j], list[i]);
            }
        }
    }
}
