using System;
using System.Collections.Generic;
using DeepFrontier.Core;
using UnityEngine;
using UnityEngine.Rendering;

namespace DeepFrontier.Game
{
    /// <summary>
    /// Разрез шахты (GDD §2, §16): порода — кубы-заглушки в палитре базы, одним мешем в плоскости
    /// разреза. Ствол стоит на оси участка лифта, плоскость разреза проходит через неё.
    /// </summary>
    [RequireComponent(typeof(MeshFilter), typeof(MeshRenderer))]
    public sealed class MineView : MonoBehaviour
    {
        static readonly Vector2 RockUV = new(2.5f / 8, 7.5f / 8); // ячейка палитры 8×8: тёмный камень холмов

        public void Bind(GameState state, PlanetDef planet)
        {
            int width = state.mine.GetLength(0), height = state.mine.GetLength(1);
            var lift = Array.Find(planet.plots, p => p.building.id == "lift").position;
            transform.position = new Vector3(lift.x - width / 2f, 0, lift.z);

            var cube = Resources.GetBuiltinResource<Mesh>("Cube.fbx");
            var blocks = new List<CombineInstance>();
            for (int y = 0; y < height; y++)
                for (int x = 0; x < width; x++)
                    if (state.mine[x, y] == Block.Rock)
                        blocks.Add(new CombineInstance
                        {
                            mesh = cube,
                            transform = Matrix4x4.Translate(new Vector3(x + 0.5f, -y - 0.5f, 0)),
                        });

            var mesh = new Mesh { name = "Mine", indexFormat = IndexFormat.UInt32 };
            mesh.CombineMeshes(blocks.ToArray());
            var uv = new Vector2[mesh.vertexCount];
            Array.Fill(uv, RockUV);
            mesh.uv = uv;
            GetComponent<MeshFilter>().sharedMesh = mesh;
        }
    }
}
