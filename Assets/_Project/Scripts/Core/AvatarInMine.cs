using System;
using UnityEngine;

namespace DeepFrontier.Core
{
    /// <summary>Намерение игрока на тик (GDD §8): держит ли кнопку или палец и где курсор — в координатах мира аватара.</summary>
    public struct AvatarIntent
    {
        public bool held;
        public Vector2 target;

        /// <summary>
        /// Куда тянет курсор от центра аватара (GDD §8): side — вбок (−1, 0, 1); vertical — курсор
        /// круче угла прыжка: −1 выше, 1 ниже. Ближе мёртвой зоны или не держит — никуда.
        /// </summary>
        public readonly (int side, int vertical) Aim(Vector2 center, AvatarDef def)
        {
            Vector2 d = target - center;
            if (!held || d.magnitude <= def.deadZone) return (0, 0);
            float slope = Mathf.Abs(d.x) * Mathf.Tan(def.jumpAngle * Mathf.Deg2Rad);
            return (Mathf.Abs(d.x) > def.deadZone ? Math.Sign(d.x) : 0, -d.y > slope ? -1 : d.y > slope ? 1 : 0);
        }
    }

    /// <summary>
    /// Аватар в шахте (GDD §8, §9, §16): идёт к курсору, прыгает, отскакивает от стен ёлочкой, бурит
    /// блок, в который упёрлось движение, сажает батарею, кладёт руду в рюкзак, а лишнюю роняет
    /// на пол; зашёл в ствол — садится в клеть. Коллизия — AABB по сетке, без Physics2D. Координаты — как у <see cref="AvatarState.pos"/>
    /// в шахте; блок (x, y) — квадрат [x, x+1] × [y, y+1], за краями сетки — непробиваемая стена.
    /// </summary>
    public sealed class AvatarInMine
    {
        const float Eps = 1e-4f;    // касание — ещё не пересечение
        const float Touch = 0.01f;  // запас досягаемости бура и стены, м
        const float MaxStep = 0.5f; // шаг коллизии меньше блока и аватара: насквозь не проскочить

        readonly GameState state;
        readonly PlanetDef planet;
        readonly AvatarDef def;

        public AvatarInMine(GameState state, PlanetDef planet)
        {
            this.state = state;
            this.planet = planet;
            def = planet.avatar;
        }

        public void Tick(AvatarIntent intent)
        {
            var a = state.avatar;
            const float dt = Simulation.Step;
            var (side, vertical) = intent.Aim(a.pos + def.size / 2, def);

            // Бур — в блок, в который упёрлось движение к курсору: вбок, вверх или вниз.
            int dx = vertical == 0 ? side : 0;
            var block = dx != 0 || vertical != 0 ? Near(dx, vertical) : null;
            if (block is { } b) Drill(b);

            // Прыжок с земли; на спаде у стены — отскок ёлочкой: от стены, от которой не отскакивал
            // с последней земли, сначала от той, что дальше от курсора.
            if (vertical < 0 && block == null)
            {
                float jump = Mathf.Sqrt(2 * def.gravity * def.jumpHeight);
                if (a.grounded) a.vel.y = -jump;
                else if (a.vel.y > 0)
                    for (int i = 0, s = side < 0 ? 1 : -1; i < 2; i++, s = -s)
                        if (s != a.wall && Near(s, 0) != null)
                        {
                            (a.vel.y, a.wall, a.push) = (-jump, s, def.wallPush);
                            break;
                        }
            }

            a.vel.x = a.push > 0 ? -a.wall * def.speed : side * def.speed;
            a.push = Mathf.Max(0, a.push - dt);

            float dy = a.vel.y * dt + def.gravity * dt * dt / 2; // точная парабола: высота прыжка без ошибки шага
            a.vel.y += def.gravity * dt;
            Move(0, a.vel.x * dt);
            bool hit = Move(1, dy);
            if (hit) a.vel.y = 0;
            a.grounded = hit && dy > 0;
            if (a.grounded) a.wall = 0;

            PickUp();

            // Зашёл в ствол — уже в клети на этой глубине (GDD §5): в ствол не упасть.
            int left = planet.ShaftLeft;
            if (Hi(a.pos.x + def.size.x) >= left && Lo(a.pos.x) < left + planet.shaftWidth
                && Lo(a.pos.y) < state.ShaftDepth(planet))
                AvatarInCage.Board(state, planet, a.pos.y + def.size.y);
        }

        // Твёрдый блок в соседней клетке со стороны (dx, dy), до которого аватар дотягивается: зазор
        // не больше «блок минус аватар». Из двух клеток рядом — сначала та, что напротив центра.
        Vector2Int? Near(int dx, int dy)
        {
            int axis = dx != 0 ? 0 : 1, across = 1 - axis;
            Vector2 min = state.avatar.pos, max = min + def.size, reach = Vector2.one * (1 + Touch) - def.size;
            var cell = new Vector2Int();
            cell[axis] = Mathf.FloorToInt(dx + dy > 0 ? max[axis] + reach[axis] : min[axis] - reach[axis]);
            cell[across] = Mathf.FloorToInt((min[across] + max[across]) / 2);
            if (Solid(cell)) return cell;
            for (cell[across] = Lo(min[across]); cell[across] <= Hi(max[across]); cell[across]++)
                if (Solid(cell)) return cell;
            return null;
        }

        // Удары по 1/drillRate с: первый — через интервал после начала, как время на блок в GDD §9.
        // Дробный прогресс удара копится на цели и сбрасывается, только когда цель сменилась.
        void Drill(Vector2Int c)
        {
            var a = state.avatar;
            if (a.battery <= 0 || !Drillable(c)) return;
            a.battery = Mathf.Max(0, a.battery - def.drillDrain * Simulation.Step);
            if (c != a.drill) (a.drill, a.drillTicks) = (c, 0);
            int hits = Hits(a.drillTicks);
            if (Hits(++a.drillTicks) > hits && (state.hp[c.x, c.y] -= def.drillDamage) <= 0) Break(c);
        }

        int Hits(int ticks) => (int)(ticks * def.drillRate / Simulation.Rate);

        // Ниже дна ствола не бурится по всей ширине шахты (GDD §9); бур слабее породы уровня — тоже.
        bool Drillable(Vector2Int c) =>
            InMine(c) && state.mine[c.x, c.y] != Block.Empty && c.y < state.ShaftDepth(planet)
            && planet.LevelAt(c.y).hardness <= def.drillHardness;

        // Руда — в рюкзак, что не влезло — на пол под блоком; порода ресурсов не даёт (GDD §8, §9).
        void Break(Vector2Int c)
        {
            var block = state.mine[c.x, c.y];
            state.mine[c.x, c.y] = Block.Empty;
            state.hp[c.x, c.y] = 0;
            if (block != Block.Rock)
            {
                var resource = Array.Find(planet.LevelAt(c.y).ores, o => o.block == block).resource;
                int r = Array.IndexOf(planet.resources, resource), take = Math.Min(resource.perBlock, Free());
                state.avatar.backpack[r] += take;
                if (take < resource.perBlock)
                    state.piles.Add(new Pile { cell = c, resource = r, amount = resource.perBlock - take });
            }
            // Под разбитым блоком могла открыться пустота — руда над ней падает до пола.
            for (int i = 0; i < state.piles.Count; i++)
            {
                var p = state.piles[i];
                while (!Solid(new Vector2Int(p.cell.x, p.cell.y + 1))) p.cell.y++;
                state.piles[i] = p;
            }
        }

        // Руда на полу — в рюкзак касанием, сколько влезет.
        void PickUp()
        {
            Vector2 min = state.avatar.pos, max = min + def.size;
            for (int i = state.piles.Count - 1; i >= 0; i--)
            {
                var p = state.piles[i];
                int take = Math.Min(p.amount, Free());
                if (take == 0 || p.cell.x < Lo(min.x) || p.cell.x > Hi(max.x) || p.cell.y < Lo(min.y) || p.cell.y > Hi(max.y))
                    continue;
                state.avatar.backpack[p.resource] += take;
                if ((p.amount -= take) == 0) state.piles.RemoveAt(i);
                else state.piles[i] = p;
            }
        }

        int Free()
        {
            int free = def.backpack;
            foreach (int n in state.avatar.backpack) free -= n;
            return free;
        }

        // Сдвиг по оси шагами меньше блока; упёрся — встаёт вплотную. За шаг пересечься можно только
        // с одним новым рядом клеток, поэтому любой найденный твёрдый блок — тот, в который упёрся.
        bool Move(int axis, float delta)
        {
            var a = state.avatar;
            int steps = Mathf.CeilToInt(Mathf.Abs(delta) / MaxStep);
            for (int i = 0; i < steps; i++)
            {
                a.pos[axis] += delta / steps;
                Vector2 min = a.pos, max = min + def.size;
                for (int x = Lo(min.x); x <= Hi(max.x); x++)
                    for (int y = Lo(min.y); y <= Hi(max.y); y++)
                    {
                        var c = new Vector2Int(x, y);
                        if (!Solid(c)) continue;
                        a.pos[axis] = delta > 0 ? c[axis] - def.size[axis] : c[axis] + 1;
                        return true;
                    }
            }
            return false;
        }

        bool InMine(Vector2Int c) =>
            c.x >= 0 && c.y >= 0 && c.x < state.mine.GetLength(0) && c.y < state.mine.GetLength(1);

        bool Solid(Vector2Int c) => !InMine(c) || state.mine[c.x, c.y] != Block.Empty;

        // Клетки, которые задевает отрезок [from, to]: касание краем не в счёт.
        static int Lo(float from) => Mathf.FloorToInt(from + Eps);
        static int Hi(float to) => Mathf.FloorToInt(to - Eps);
    }
}
