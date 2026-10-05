using System;
using System.Collections.Generic;
using System.Linq;
using DeepFrontier.Core;
using UnityEngine;

namespace DeepFrontier.Game
{
    /// <summary>
    /// 3D-база (GDD §16): на каждом застроенном участке — префаб его здания. В 2D база становится
    /// полосой над шахтой: здания съезжают в слоты, за полосой — ряды гор.
    /// </summary>
    public sealed class SurfaceView : MonoBehaviour
    {
        [SerializeField] float slotGap = 1; // зазор между зданиями на полосе, м (GDD §2)
        [SerializeField] Material palette;

        readonly List<Transform> buildings = new();
        float[] origins, shifts;

        public IReadOnlyList<Transform> Buildings => buildings;

        /// <summary>Полуширина полосы от оси ствола с зазором на краях, м: по ней база вписывается в кадр 2D.</summary>
        public float Reach { get; private set; }

        public void Bind(GameState state, PlanetDef planet)
        {
            var lift = planet.Lift;
            int anchor = -1;
            for (int i = 0; i < planet.plots.Length; i++)
            {
                if (state.plots[i] == 0) continue;
                var plot = planet.plots[i];
                if (plot == lift) anchor = buildings.Count;
                buildings.Add(Instantiate(plot.building.prefab, plot.position, Quaternion.identity, transform).transform);
            }
            Slot(anchor);
            Mountains(lift.position);
        }

        /// <summary>База → полоса 2D: t 0 — здания на участках, 1 — в слотах полосы.</summary>
        public void ToStrip(float t)
        {
            for (int i = 0; i < buildings.Count; i++)
            {
                var p = buildings[i].localPosition; // корень уменьшается в 2D (WorldTransition)
                p.x = origins[i] + shifts[i] * t;
                buildings[i].localPosition = p;
            }
        }

        // Слоты полосы (GDD §2): проекция центра здания на ось разреза, порядок сохраняется,
        // перекрытия разводятся зазором. Лифт стоит на оси ствола, остальные раздвигаются от него.
        void Slot(int anchor)
        {
            int n = buildings.Count;
            var bounds = new Bounds[n];
            for (int i = 0; i < n; i++)
            {
                var renderers = buildings[i].GetComponentsInChildren<Renderer>();
                bounds[i] = renderers[0].bounds;
                foreach (var r in renderers) bounds[i].Encapsulate(r.bounds);
            }
            var order = Enumerable.Range(0, n).OrderBy(i => bounds[i].center.x).ToArray();
            var slot = bounds.Select(b => b.center.x).ToArray();
            int a = Array.IndexOf(order, anchor);
            for (int k = a + 1; k < n; k++)
            {
                int i = order[k], j = order[k - 1];
                slot[i] = Mathf.Max(slot[i], slot[j] + bounds[j].extents.x + slotGap + bounds[i].extents.x);
            }
            for (int k = a - 1; k >= 0; k--)
            {
                int i = order[k], j = order[k + 1];
                slot[i] = Mathf.Min(slot[i], slot[j] - bounds[j].extents.x - slotGap - bounds[i].extents.x);
            }
            origins = buildings.Select(b => b.localPosition.x).ToArray();
            shifts = Enumerable.Range(0, n).Select(i => slot[i] - bounds[i].center.x).ToArray();
            Reach = Enumerable.Range(0, n).Max(i => Mathf.Abs(slot[i] - slot[anchor]) + bounds[i].extents.x) + slotGap;
        }

        // Горы за полосой 2D (GDD §2) — заглушка: два ряда ромбов далеко за разрезом, в 3D вне кадра.
        void Mountains(Vector3 mouth)
        {
            for (int row = 0; row < 2; row++)
            {
                var rng = new System.Random(row);
                float size = 8 + 3 * row; // дальний ряд выше
                var peaks = new List<CombineInstance>();
                for (float x = -90; x <= 90; x += size * 0.8f)
                    peaks.Add(PaletteMesh.Part(PaletteMesh.Cube, Matrix4x4.TRS(new Vector3(x, 0, 0),
                        Quaternion.Euler(0, 0, 45), Vector3.one * size * (0.6f + 0.4f * (float)rng.NextDouble()))));
                var mesh = PaletteMesh.Build("Mountains", peaks, 1 - row, 7 - row); // ближний ряд красный, дальний блеклый
                PaletteMesh.Spawn(transform, mesh, palette).position = new Vector3(mouth.x, 0, mouth.z + 150 + 50 * row);
            }
        }
    }
}
