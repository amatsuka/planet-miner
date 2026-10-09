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
        public AvatarState avatar;
        public List<Pile> piles; // руда на полу шахты

        /// <summary>Новая партия. M1: построены все участки, стартовый набор GDD §5 — со стройкой (M3).</summary>
        public static GameState New(PlanetDef planet, int seed)
        {
            var plots = new int[planet.plots.Length];
            Array.Fill(plots, 1);
            var state = new GameState
            {
                plots = plots,
                storage = Array.ConvertAll(planet.resources, r => r.start),
                avatar = new AvatarState { battery = planet.avatar.battery, backpack = new int[planet.resources.Length] },
                piles = new List<Pile>(),
            };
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
        public int ShaftDepth(PlanetDef planet) =>
            (int)planet.Lift.building.Stat("depth", plots[Array.IndexOf(planet.plots, planet.Lift)]);
    }

    /// <summary>
    /// Аватар (GDD §8). Позиция — в координатах мира, где он сейчас; в шахте — левый верхний угол
    /// коллизии: x вправо от левого края, y — глубина вниз от поверхности, м.
    /// </summary>
    public sealed class AvatarState
    {
        public Vector2 pos;
        public Vector2 vel;     // м/с, в осях pos
        public bool grounded;
        public int wall;        // сторона последнего отскока: −1 слева, 1 справа, 0 — с земли любая
        public float push;      // осталось толчка от стены, с
        public float battery;
        public int[] backpack;  // по PlanetDef.resources
        public Vector2Int drill; // блок под буром
        public int drillTicks;  // сколько тиков его бурим
    }

    /// <summary>Руда на полу шахты: лежит в клетке, пока аватар её не подберёт (GDD §8).</summary>
    public struct Pile
    {
        public Vector2Int cell;
        public int resource; // индекс в PlanetDef.resources
        public int amount;
    }

    /// <summary>Блок шахты. Руды — свои значения: их прочность и ресурс — в OreDef уровня.</summary>
    public enum Block : byte { Empty, Rock, Boulder, Iron }
}
