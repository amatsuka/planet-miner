using System;
using UnityEngine;

namespace DeepFrontier.Core
{
    /// <summary>
    /// Аватар на базе (GDD §2, §4, §8): идёт к курсору по земле, упирается в площадки зданий и край
    /// базы, у взведённого устья лифта садится в клеть, упёршись в склад — сдаёт рюкзак: каждый
    /// ресурс до лимита; взял руду для плавильни — не сдаёт, пока не отошёл. Площадка твёрдая у здания, у стройки и с закладки: стоявший на ней уходит
    /// свободно, но обратно не войти. Координаты — x, z базы; коллизия — квадрат ширины аватара
    /// на поверхности.
    /// </summary>
    public sealed class AvatarOnSurface
    {
        const float Touch = 0.01f; // касание площадки, м
        const float Eps = 1e-4f;   // вплотную с ошибкой округления — ещё не пересечение: иначе шаг вдоль края перебрасывает в угол

        readonly GameState state;
        readonly PlanetDef planet;
        readonly AvatarDef def;
        readonly float half; // полуширина коллизии
        readonly Rect area;  // где может стоять центр аватара: край базы минус полуширина

        public AvatarOnSurface(GameState state, PlanetDef planet)
        {
            this.state = state;
            this.planet = planet;
            def = planet.avatar;
            half = Half(def);

            // Край базы — прямоугольник вокруг площадок всех участков с запасом.
            Rect all = Pad(planet.plots[0]);
            foreach (var plot in planet.plots)
            {
                var pad = Pad(plot);
                all = Rect.MinMaxRect(Mathf.Min(all.xMin, pad.xMin), Mathf.Min(all.yMin, pad.yMin),
                    Mathf.Max(all.xMax, pad.xMax), Mathf.Max(all.yMax, pad.yMax));
            }
            float inset = planet.baseMargin - half;
            area = Rect.MinMaxRect(all.xMin - inset, all.yMin - inset, all.xMax + inset, all.yMax + inset);
        }

        public void Tick(AvatarIntent intent)
        {
            var a = state.avatar;
            if (intent.held)
            {
                var step = Vector2.ClampMagnitude(intent.target - a.pos, def.surfaceSpeed * Simulation.Step);
                Move(0, step.x);
                Move(1, step.y);
            }

            // Устье (GDD §2): ближе зоны — в клеть, но только когда аватар отошёл от него после подъёма.
            var lift = planet.Lift;
            var mouth = new Vector2(lift.position.x, lift.position.z);
            if (Vector2.Distance(a.pos, mouth) >= lift.building.Stat("mouthZone", state.Level(planet, lift)))
                a.armed = true;
            else if (a.armed)
            {
                AvatarInCage.Board(state, planet, 0);
                return;
            }

            var storage = planet.Storage;
            if (state.Level(planet, storage) > 0 && Pad(storage).Overlaps(Box(a.pos, half + Touch)))
            {
                if (!a.fetched) Deposit((int)storage.building.Stat("capacity", state.Level(planet, storage)));
            }
            else a.fetched = false;
        }

        // Шаг меньше любой площадки, поэтому насквозь не пройти: упёрся — встаёт вплотную.
        void Move(int axis, float delta)
        {
            var a = state.avatar;
            var before = Box(a.pos, half - Touch); // вплотную к площадке — ещё не на ней
            a.pos[axis] = Mathf.Clamp(a.pos[axis] + delta, area.min[axis], area.max[axis]);
            for (int i = 0; i < planet.plots.Length; i++)
            {
                var plot = planet.plots[i];
                if (!Solid(i) || plot.building.pad == Vector2.zero) continue;
                var pad = Pad(plot);
                if (pad.Overlaps(Box(a.pos, half - Eps)) && !pad.Overlaps(before))
                    a.pos[axis] = delta > 0 ? pad.min[axis] - half : pad.max[axis] + half;
            }
        }

        bool Solid(int plot) => state.plots[plot] > 0 || state.build[plot] > 0 || state.laying == plot;

        /// <summary>Участок, у которого аватар (GDD §5): упёрся в площадку или стоит на ней; −1 — ни у какого.</summary>
        public static int At(GameState state, PlanetDef planet)
        {
            if (state.avatar.place != Place.Surface) return -1;
            var box = Box(state.avatar.pos, Half(planet.avatar) + Touch);
            return Array.FindIndex(planet.plots, p => p.building.pad != Vector2.zero && Pad(p).Overlaps(box));
        }

        // Каждый ресурс — до лимита склада, не влезшее остаётся в рюкзаке (GDD §4).
        void Deposit(int capacity)
        {
            var backpack = state.avatar.backpack;
            for (int r = 0; r < backpack.Length; r++)
            {
                int put = Math.Min(backpack[r], Math.Max(0, capacity - state.storage[r]));
                backpack[r] -= put;
                state.storage[r] += put;
            }
        }

        static float Half(AvatarDef def) => def.size.x * def.surfaceScale / 2;

        static Rect Box(Vector2 center, float r) => new(center - Vector2.one * r, Vector2.one * 2 * r);

        static Rect Pad(Plot plot) =>
            new(new Vector2(plot.position.x, plot.position.z) - plot.building.pad / 2, plot.building.pad);
    }
}
