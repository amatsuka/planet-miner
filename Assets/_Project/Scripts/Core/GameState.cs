using System;
using System.Collections.Generic;
using UnityEngine;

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
        public int[] build;   // осталось тиков стройки на участке до уровня plots[i] + 1; 0 — не строится
        public int laying = -1; // участок, у которого идёт закладка (GDD §5); −1 — нет
        public int layTicks;    // сколько тиков она идёт
        public AvatarState avatar;
        public List<Pile> piles; // руда на полу шахты
        public Line[] lines;     // плавильня: сколько линий даёт её верхний уровень, работают первые по текущему
        public int research = -1; // изучается: индекс в PlanetDef.techs; −1 — ничего (GDD §12)
        public float researchDone; // изучено секунд при скорости лаборатории ×1
        public bool[] researched;  // по PlanetDef.techs

        /// <summary>Новая партия: стартовый набор зданий GDD §5 — по `Plot.start`.</summary>
        public static GameState New(PlanetDef planet, int seed)
        {
            var state = new GameState
            {
                plots = Array.ConvertAll(planet.plots, p => p.start),
                build = new int[planet.plots.Length],
                storage = Array.ConvertAll(planet.resources, r => r.start),
                avatar = new AvatarState // на базе у устья, как после подъёма (GDD §2)
                {
                    pos = new Vector2(planet.Lift.position.x, planet.Lift.position.z),
                    battery = planet.avatar.battery,
                    backpack = new int[planet.resources.Length],
                },
                piles = new List<Pile>(),
                researched = new bool[planet.techs.Length],
            };
            var smelter = planet.Smelter.building;
            state.lines = new Line[(int)smelter.Stat("lines", smelter.levels.Length)];
            for (int i = 0; i < state.lines.Length; i++) // рецепт по умолчанию: линия 1 — первый, 2 — второй
                state.lines[i].recipe = i % planet.recipes.Length;
            var mine = state.mine = MineAssembler.Assemble(planet, seed, state.ShaftDepth(planet));

            var hp = state.hp = new int[mine.GetLength(0), mine.GetLength(1)];
            for (int y = 0; y < mine.GetLength(1); y++)
            {
                var level = planet.LevelAt(y);
                for (int x = 0; x < mine.GetLength(0); x++)
                    hp[x, y] = level.Hp(mine[x, y]);
            }
            return state;
        }

        /// <summary>Глубина ствола — глубина лифта на его уровне (GDD §5, §9): ниже неё бур не берёт.</summary>
        public int ShaftDepth(PlanetDef planet) => (int)planet.Lift.building.Stat("depth", Level(planet, planet.Lift));

        public int Level(PlanetDef planet, Plot plot) => plots[Array.IndexOf(planet.plots, plot)];
    }

    /// <summary>Где аватар: на базе, в клети лифта или в шахте (GDD §2, §5).</summary>
    public enum Place : byte { Surface, Cage, Mine }

    /// <summary>
    /// Аватар (GDD §8). Позиция — в координатах мира, где он сейчас: на базе — центр на земле (x, z);
    /// в шахте и клети — левый верхний угол коллизии: x вправо от левого края, y — глубина вниз
    /// от поверхности, м.
    /// </summary>
    public sealed class AvatarState
    {
        public Place place;
        public Vector2 pos;
        public Vector2 vel;     // м/с, в осях pos
        public bool grounded;
        public int wall;        // сторона последнего отскока: −1 слева, 1 справа, 0 — с земли любая
        public float push;      // осталось толчка от стены, с
        public float battery;
        public int[] backpack;  // по PlanetDef.resources
        public Vector2Int drill; // блок под буром
        public int drillTicks;  // сколько тиков его бурим
        public float cage;      // клеть лифта: глубина пола, м; 0 — верхняя станция
        public int cageDir;     // клеть едет: −1 вверх, 1 вниз; 0 — стоит на станции
        public bool armed;      // устье взведено: аватар отошёл от него после подъёма (GDD §2)
    }

    /// <summary>Руда на полу шахты: лежит в клетке, пока аватар её не подберёт (GDD §8).</summary>
    public struct Pile
    {
        public Vector2Int cell;
        public int resource; // индекс в PlanetDef.resources
        public int amount;
    }

    /// <summary>Линия плавильни (GDD §3): рецепт, буферы руды и продукта, ход текущей партии.</summary>
    public struct Line
    {
        public int recipe;     // индекс в PlanetDef.recipes
        public int input;      // руды во входе
        public int output;     // продукта в выходе
        public float progress; // секунд партии при скорости ×1
    }

    /// <summary>Блок шахты. Руды — свои значения: их прочность и ресурс — в OreDef уровня.</summary>
    public enum Block : byte { Empty, Rock, Boulder, Iron, Copper }
}
