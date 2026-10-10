using System;
using System.Collections.Generic;
using UnityEngine;

namespace DeepFrontier.Core
{
    /// <summary>
    /// Дроны-шахтёры (GDD §6): каждый бурит ближайшую по пустоте к стволу руду своего типа на своём
    /// уровне, касающуюся пустоты, связанной со стволом; глубже того, что можно бурить, не лезет.
    /// Блок — за perBlock / производительность модели × K остальных потребителей (GDD §4), дорога
    /// входит в темп; уровень ниже глубины лифта — × `minerFar`. Руда сразу в буфер грузовой клети,
    /// места на весь блок нет — шахтёр стоит. Руды нет — ищет раз в секунду.
    /// </summary>
    public sealed class Miners
    {
        static readonly Vector2Int None = new(-1, -1);
        static readonly Vector2Int[] Sides = { Vector2Int.left, Vector2Int.right, Vector2Int.up, Vector2Int.down };

        readonly GameState state;
        readonly PlanetDef planet;
        readonly Queue<Vector2Int> queue = new();
        bool[,] seen;

        public Miners(GameState state, PlanetDef planet)
        {
            this.state = state;
            this.planet = planet;
        }

        public void Tick()
        {
            float k = Power.Of(state, planet).otherK;
            foreach (var unit in state.units)
            {
                var def = planet.units[unit.def];
                if (def.type != UnitType.Miner) continue;
                var ore = Ore(unit);
                if (unit.cell == None || state.mine[unit.cell.x, unit.cell.y] != ore.block) // блок мог разбить аватар
                {
                    unit.cell = None;
                    if (unit.progress > 0 || state.tick % Simulation.Rate == 0) Find(unit, ore.block);
                    unit.progress = 0;
                    if (unit.cell == None) continue;
                }

                float rate = def.Stat("rate", unit.mk) * (Top(unit.level) >= state.ShaftDepth(planet) ? planet.minerFar : 1);
                float time = ore.resource.perBlock * 60 / rate;
                unit.progress = Mathf.Min(time, unit.progress + k * Simulation.Step);
                if (unit.progress < time || state.CageFree(planet) < ore.resource.perBlock) continue;

                var c = unit.cell;
                (state.mine[c.x, c.y], state.hp[c.x, c.y]) = (Block.Empty, 0);
                state.cage[unit.ore] += ore.resource.perBlock;
                state.DropPiles();
                unit.cell = None; // progress > 0: следующий блок ищет сразу, а не через секунду
            }
        }

        // Обход пустоты от ствола в ширину: первая подходящая руда на краю — ближайшая по дороге.
        void Find(Unit unit, Block block)
        {
            int w = state.mine.GetLength(0), h = state.mine.GetLength(1);
            if (seen == null || seen.GetLength(1) != h) seen = new bool[w, h];
            else Array.Clear(seen, 0, seen.Length);
            int top = Top(unit.level);
            int bottom = Math.Min(top + planet.depthLevels[unit.level].chunkRows * planet.chunkHeight, state.DrillDepth(planet));

            queue.Clear();
            for (int y = 0; y < state.ShaftDepth(planet); y++)
                for (int x = planet.ShaftLeft; x < planet.ShaftLeft + planet.shaftWidth; x++)
                    if (state.mine[x, y] == Block.Empty)
                    {
                        seen[x, y] = true;
                        queue.Enqueue(new Vector2Int(x, y));
                    }

            // Потолок — число клеток: каждая встаёт в очередь не больше раза.
            for (int n = 0; queue.Count > 0 && n < w * h; n++)
            {
                var from = queue.Dequeue();
                foreach (var side in Sides)
                {
                    var c = from + side;
                    if (c.x < 0 || c.y < 0 || c.x >= w || c.y >= h || seen[c.x, c.y]) continue;
                    seen[c.x, c.y] = true;
                    var b = state.mine[c.x, c.y];
                    if (b == Block.Empty) queue.Enqueue(c);
                    else if (b == block && c.y >= top && c.y < bottom && !state.units.Exists(u => u.cell == c))
                    {
                        unit.cell = c;
                        return;
                    }
                }
            }
        }

        // Без лямбды: зовётся каждый тик на каждого шахтёра.
        OreDef Ore(Unit unit)
        {
            foreach (var o in planet.depthLevels[unit.level].ores)
                if (o.resource == planet.resources[unit.ore]) return o;
            throw new InvalidOperationException($"{planet.depthLevels[unit.level].id}: нет руды {planet.resources[unit.ore].id}");
        }

        int Top(int level)
        {
            int top = 0;
            for (int i = 0; i < level; i++) top += planet.depthLevels[i].chunkRows * planet.chunkHeight;
            return top;
        }
    }
}
