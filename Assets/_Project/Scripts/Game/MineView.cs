using System.Collections.Generic;
using DeepFrontier.Core;
using UnityEngine;

namespace DeepFrontier.Game
{
    /// <summary>
    /// Разрез шахты (GDD §2, §16): порода — кубы-заглушки в палитре базы, одним мешем в плоскости
    /// разреза. Ствол стоит на оси участка лифта, плоскость разреза проходит через неё.
    /// </summary>
    [RequireComponent(typeof(MeshFilter), typeof(MeshRenderer))]
    public sealed class MineView : MonoBehaviour
    {
        const float Wide = 100; // крышка и задник шире кадра 2D, но внутри земли базы (120 м)

        [SerializeField] float cageDrop = 3; // клеть трогается: столько проезжает за раскрытие, м

        Transform lid, cage;

        public void Bind(GameState state, PlanetDef planet)
        {
            int width = state.mine.GetLength(0), height = state.mine.GetLength(1);
            var lift = planet.Lift.position;
            transform.position = new Vector3(lift.x - width / 2f, 0, lift.z);

            var blocks = new List<CombineInstance>();
            for (int y = 0; y < height; y++)
                for (int x = 0; x < width; x++)
                    if (state.mine[x, y] != Block.Empty) // руды по типам — M2, шаг 4
                        blocks.Add(PaletteMesh.Part(PaletteMesh.Cube, Matrix4x4.Translate(new Vector3(x + 0.5f, -y - 0.5f, 0))));
            GetComponent<MeshFilter>().sharedMesh = PaletteMesh.Build("Mine", blocks, 2, 7); // тёмный камень холмов

            var palette = GetComponent<MeshRenderer>().sharedMaterial;
            var wall = PaletteMesh.Part(PaletteMesh.Quad,
                Matrix4x4.TRS(new Vector3(width / 2f, -height / 2f, 0), Quaternion.identity, new Vector3(Wide, height, 1)));
            // Задник за разрезом: в стволе и пещерах видна тёмная порода, а не небо.
            PaletteMesh.Spawn(transform, PaletteMesh.Build("Backdrop", new() { wall }, 7, 6), palette)
                .localPosition = new Vector3(0, 0, 0.6f);
            // Крышка грунта перед разрезом: закрывает шахту, пока база в 3D; на раскрытии уходит вниз.
            lid = PaletteMesh.Spawn(transform, PaletteMesh.Build("Lid", new() { wall }, 0, 7), palette);
            // Клеть лифта — заглушка в устье ствола, верх вровень с землёй.
            var box = Matrix4x4.TRS(new Vector3(width / 2f, -1.2f, 0), Quaternion.identity, new Vector3(planet.shaftWidth - 0.2f, 2.4f, 0.8f));
            cage = PaletteMesh.Spawn(transform, PaletteMesh.Build("Cage", new() { PaletteMesh.Part(PaletteMesh.Cube, box) }, 1, 6), palette);
            Open(0, 0);
        }

        /// <summary>
        /// Раскрытие разреза (GDD §2, фаза 3): open 0 — крышка у поверхности, 1 — опущена на depth
        /// и снята; клеть трогается вниз.
        /// </summary>
        public void Open(float open, float depth)
        {
            lid.gameObject.SetActive(open < 1);
            lid.localPosition = new Vector3(0, -open * depth, -0.6f);
            cage.localPosition = new Vector3(0, -open * cageDrop, 0);
        }
    }
}
