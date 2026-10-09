using DeepFrontier.Core;
using UnityEngine;

namespace DeepFrontier.Game
{
    /// <summary>
    /// Аватар-примитив в обоих мирах (GDD §8): куб коллизии, на поверхности крупнее в surfaceScale.
    /// На переходе масштаб едет вместе с поворотом, на наезде аватар доходит до клети. Корень — низ по центру.
    /// </summary>
    public sealed class AvatarView : MonoBehaviour
    {
        [SerializeField] Material palette;

        GameState state;
        PlanetDef planet;
        MineView mine;
        WorldTransition transition;
        Place shownPlace;
        Vector3 from; // где аватар был, когда сменил мир

        /// <summary>Центр коллизии в мире.</summary>
        public Vector3 Center => transform.position + Vector3.up * (planet.avatar.size.y * transform.localScale.y / 2);

        public void Bind(GameState state, PlanetDef planet, MineView mine, WorldTransition transition)
        {
            this.state = state;
            this.planet = planet;
            this.mine = mine;
            this.transition = transition;
            var size = planet.avatar.size;
            var body = Matrix4x4.TRS(Vector3.up * size.y / 2, Quaternion.identity, new Vector3(size.x, size.y, size.x));
            PaletteMesh.Spawn(transform, PaletteMesh.Build("Avatar", new() { PaletteMesh.Part(PaletteMesh.Cube, body) }, 3, 7), palette); // белый
            shownPlace = state.avatar.place;
            Sync();
        }

        /// <summary>Встаёт по состоянию: точка входа зовёт после тика, до камеры.</summary>
        public void Sync()
        {
            var a = state.avatar;
            var def = planet.avatar;
            var at = a.place == Place.Surface
                ? new Vector3(a.pos.x, 0, a.pos.y)
                : mine.ToWorld(a.pos + new Vector2(def.size.x / 2, def.size.y));
            if (a.place != shownPlace) (shownPlace, from) = (a.place, transform.position);
            transform.position = transition.Playing ? Vector3.Lerp(from, at, transition.ZoomIn) : at;
            transform.localScale = Vector3.one * Mathf.Lerp(def.surfaceScale, 1, transition.Turn);
        }
    }
}
