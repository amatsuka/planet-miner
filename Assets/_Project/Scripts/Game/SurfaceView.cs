using DeepFrontier.Core;
using UnityEngine;

namespace DeepFrontier.Game
{
    /// <summary>3D-база (GDD §16): на каждом застроенном участке — префаб его здания.</summary>
    public sealed class SurfaceView : MonoBehaviour
    {
        public void Bind(GameState state, PlanetDef planet)
        {
            for (int i = 0; i < planet.plots.Length; i++)
                if (state.plots[i] > 0)
                    Instantiate(planet.plots[i].building.prefab, planet.plots[i].position, Quaternion.identity, transform);
        }
    }
}
