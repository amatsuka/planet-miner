using System;
using UnityEngine;

namespace DeepFrontier.Core
{
    /// <summary>
    /// Аватар в клети лифта (GDD §5, §8): курсор выше или ниже круче угла прыжка — клеть едет,
    /// отпустил — доезжает до ближайшей станции по ходу. На станции клеть заряжает батарею, курсор
    /// вбок — выход в проём станции; подъём до верхней станции — выход на базу у оси лифта.
    /// </summary>
    public sealed class AvatarInCage
    {
        readonly GameState state;
        readonly PlanetDef planet;

        public AvatarInCage(GameState state, PlanetDef planet)
        {
            this.state = state;
            this.planet = planet;
        }

        /// <summary>Аватар садится в клеть на глубине пола depth, м: клеть уже там и доезжает до ближайшей станции.</summary>
        public static void Board(GameState state, PlanetDef planet, float depth)
        {
            var a = state.avatar;
            float step = Lift(state, planet, "stationStep");
            a.place = Place.Cage;
            a.cage = Mathf.Clamp(depth, 0, state.ShaftDepth(planet));
            a.cageDir = Math.Sign(Mathf.Round(a.cage / step) * step - a.cage);
            (a.vel, a.push) = (Vector2.zero, 0);
            Seat(state, planet);
        }

        public void Tick(AvatarIntent intent)
        {
            var a = state.avatar;
            var def = planet.avatar;
            var (side, vertical) = intent.Aim(a.pos + def.size / 2, def);

            if (vertical != 0) a.cageDir = vertical;
            if (a.cageDir != 0)
            {
                // Держит — до края ствола; отпустил — до ближайшей станции по ходу.
                float step = Lift(state, planet, "stationStep");
                float stop = vertical < 0 ? 0 : vertical > 0 ? state.ShaftDepth(planet)
                    : (a.cageDir < 0 ? Mathf.Floor(a.cage / step) : Mathf.Ceil(a.cage / step)) * step;
                float speed = Lift(state, planet, "cageSpeed") * Power.Of(state, planet).otherK; // GDD §4
                a.cage = Mathf.MoveTowards(a.cage, stop, speed * Simulation.Step);
                if (a.cage == 0 && a.cageDir < 0)
                {
                    (a.place, a.cageDir, a.armed) = (Place.Surface, 0, false);
                    a.pos = new Vector2(planet.Lift.position.x, planet.Lift.position.z);
                    return;
                }
                if (vertical == 0 && a.cage == stop) a.cageDir = 0;
            }
            else if (side != 0 && a.cage > 0) // у верхней станции проёма нет — выход только наверх
            {
                a.place = Place.Mine;
                int left = planet.ShaftLeft;
                a.pos = new Vector2(side < 0 ? left - def.size.x : left + planet.shaftWidth, a.cage - def.size.y);
                (a.vel, a.wall) = (Vector2.zero, 0);
                return;
            }
            else a.battery = Mathf.Min(def.battery, a.battery + Lift(state, planet, "charge") * Simulation.Step);

            Seat(state, planet);
        }

        // Аватар стоит на полу клети по оси ствола.
        static void Seat(GameState state, PlanetDef planet)
        {
            var size = planet.avatar.size;
            state.avatar.pos = new Vector2(planet.ShaftLeft + (planet.shaftWidth - size.x) / 2, state.avatar.cage - size.y);
        }

        static float Lift(GameState state, PlanetDef planet, string stat) =>
            planet.Lift.building.Stat(stat, state.Level(planet, planet.Lift));
    }
}
