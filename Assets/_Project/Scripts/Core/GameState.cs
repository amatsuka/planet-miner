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
        public List<Unit> units;   // юниты Дрон-хаба (GDD §6)
        public int assembly = -1;  // хаб собирает: индекс в PlanetDef.units; −1 — ничего
        public int assemblyMk;     // какую модель
        public int assemblyUnit = -1; // апгрейд: индекс в units; −1 — новый юнит
        public float assemblyDone; // собрано секунд при K = 1
        public int[] cage;   // буфер грузовой клети внизу по PlanetDef.resources, общий объём — `lift.buffer` (GDD §5)
        public int[] crates; // поднятое клетью ждёт у устья ящиками
        public float lifted; // клеть подняла долю единицы сверх целых
        // Метрики плейтеста (GDD §15).
        public int mineTicks;    // аватар не на базе
        public int deficitTicks; // выработка меньше потребления
        public int sortieTick;   // тик, когда началась последняя вылазка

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
                units = new List<Unit>(),
                cage = new int[planet.resources.Length],
                crates = new int[planet.resources.Length],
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

        /// <summary>Глубина ствола — глубина лифта на его уровне (GDD §5, §9).</summary>
        public int ShaftDepth(PlanetDef planet) => (int)planet.Lift.building.Stat("depth", Level(planet, planet.Lift));

        /// <summary>До какой глубины бурится (GDD §5, §9): ствол и ровно один уровень под его дном, если бур берёт его породу.</summary>
        public int DrillDepth(PlanetDef planet)
        {
            int shaft = ShaftDepth(planet), bottom = 0;
            foreach (var level in planet.depthLevels)
                if ((bottom += level.chunkRows * planet.chunkHeight) > shaft)
                    return level.hardness <= DrillHardness(planet) ? bottom : shaft;
            return shaft;
        }

        public float DrillHardness(PlanetDef planet) => Modified(planet, "avatar", "drillHardness", planet.avatar.drillHardness);

        /// <summary>Рюкзак аватара после технологий (GDD §8, §12).</summary>
        public int Backpack(PlanetDef planet) => (int)Modified(planet, "avatar", "backpack", planet.avatar.backpack);

        /// <summary>Сколько ещё влезет в рюкзак.</summary>
        public int Free(PlanetDef planet)
        {
            int free = Backpack(planet);
            foreach (int n in avatar.backpack) free -= n;
            return free;
        }

        /// <summary>Сколько ещё примет грузовая клеть: внизу и ящики у устья — один буфер (GDD §5).</summary>
        public int CageFree(PlanetDef planet)
        {
            int free = (int)planet.Lift.building.Stat("buffer", Level(planet, planet.Lift));
            for (int r = 0; r < cage.Length; r++) free -= cage[r] + crates[r];
            return free;
        }

        /// <summary>Под разбитым блоком могла открыться пустота — руда над ней падает до пола.</summary>
        public void DropPiles()
        {
            for (int i = 0; i < piles.Count; i++)
            {
                var p = piles[i];
                while (p.cell.y + 1 < mine.GetLength(1) && mine[p.cell.x, p.cell.y + 1] == Block.Empty) p.cell.y++;
                piles[i] = p;
            }
        }

        /// <summary>
        /// Стат «def.stat» после изученных технологий (GDD §12, §14): к value — сумма add, потом
        /// произведение mul. Ключ сравнивается по частям, чтобы тик не собирал строки.
        /// </summary>
        public float Modified(PlanetDef planet, string def, string stat, float value)
        {
            float mul = 1;
            for (int i = 0; i < researched.Length; i++)
                if (researched[i])
                    foreach (var m in planet.techs[i].modifiers)
                        if (m.stat.Length == def.Length + 1 + stat.Length && m.stat[def.Length] == '.'
                            && m.stat.StartsWith(def, StringComparison.Ordinal) && m.stat.EndsWith(stat, StringComparison.Ordinal))
                        {
                            if (m.op == Op.Add) value += m.value;
                            else mul *= m.value;
                        }
            return value * mul;
        }

        /// <summary>
        /// Лифт поднялся на уровень — ствол прорывается с глубины from до новой (GDD §5, §9). Руда,
        /// лежавшая в стволе, пропадает: из ствола её не поднять.
        /// </summary>
        public void DigShaft(PlanetDef planet, int from)
        {
            int depth = ShaftDepth(planet), left = planet.ShaftLeft;
            MineAssembler.DigShaft(mine, planet, from, depth, false);
            for (int y = from; y < depth; y++)
                for (int x = 0; x < mine.GetLength(0); x++)
                    if (mine[x, y] == Block.Empty) hp[x, y] = 0;
            piles.RemoveAll(p => p.cell.y < depth && p.cell.x >= left && p.cell.x < left + planet.shaftWidth);
        }

        public bool Affordable(PlanetDef planet, Cost[] cost) =>
            Array.TrueForAll(cost, c => storage[Array.IndexOf(planet.resources, c.resource)] >= c.amount);

        public void Pay(PlanetDef planet, Cost[] cost)
        {
            foreach (var c in cost) storage[Array.IndexOf(planet.resources, c.resource)] -= c.amount;
        }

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
        public bool fetched;    // взял у склада руду для плавильни: не сдаёт рюкзак, пока не отошёл (GDD §3)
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

    /// <summary>Юнит Дрон-хаба (GDD §6): модель; у шахтёра — назначение из меню хаба и блок, у грузового — рейс.</summary>
    public sealed class Unit
    {
        public int def;   // индекс в PlanetDef.units
        public int mk;    // 1…
        public int level; // шахтёр: индекс в PlanetDef.depthLevels
        public int ore;   // шахтёр: индекс в PlanetDef.resources
        public Vector2Int cell = new(-1, -1); // шахтёр: блок, который бурит; (−1, −1) — нет
        public float progress; // шахтёр: секунд на этом блоке при K = 1
        public Vector2 pos;    // грузовой: x, z базы
        public Trip trip;      // грузовой
    }

    /// <summary>Рейс грузового дрона (GDD §6): один ресурс от from к to; amount 0 — рейса нет, летит в хаб.</summary>
    public struct Trip
    {
        public Spot from, to;
        public int line;     // линия плавильни, если from или to — она
        public int resource; // индекс в PlanetDef.resources
        public int amount;   // не взял — сколько заявлено, взял — сколько везёт
        public bool loaded;
    }

    /// <summary>Точки рейсов грузовых дронов на базе.</summary>
    public enum Spot : byte { Hub, Crates, Storage, Smelter }

    /// <summary>Блок шахты. Руды — свои значения: их прочность и ресурс — в OreDef уровня.</summary>
    public enum Block : byte { Empty, Rock, Boulder, Iron, Copper }
}
