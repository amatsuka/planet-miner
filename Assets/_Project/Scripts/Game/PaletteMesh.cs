using System;
using System.Collections.Generic;
using UnityEngine;
using UnityEngine.Rendering;

namespace DeepFrontier.Game
{
    /// <summary>
    /// Меши-заглушки в палитре базы: встроенные куб и квад одним мешем, вся поверхность — одна
    /// ячейка палитры 8×8 (столбец слева, ряд снизу).
    /// </summary>
    static class PaletteMesh
    {
        public static Mesh Cube => Resources.GetBuiltinResource<Mesh>("Cube.fbx");
        public static Mesh Quad => Resources.GetBuiltinResource<Mesh>("Quad.fbx"); // лицом к −z

        public static CombineInstance Part(Mesh mesh, Matrix4x4 at) => new() { mesh = mesh, transform = at };

        public static Mesh Build(string name, List<CombineInstance> parts, int column, int row)
        {
            var mesh = new Mesh { name = name, indexFormat = IndexFormat.UInt32 };
            mesh.CombineMeshes(parts.ToArray());
            var uv = new Vector2[mesh.vertexCount];
            Array.Fill(uv, new Vector2((column + 0.5f) / 8, (row + 0.5f) / 8));
            mesh.uv = uv;
            return mesh;
        }

        /// <summary>Дочерний объект вида с мешем в материале палитры.</summary>
        public static Transform Spawn(Transform parent, Mesh mesh, Material palette)
        {
            var go = new GameObject(mesh.name, typeof(MeshFilter), typeof(MeshRenderer));
            go.transform.SetParent(parent, false);
            go.GetComponent<MeshFilter>().sharedMesh = mesh;
            go.GetComponent<MeshRenderer>().sharedMaterial = palette;
            return go.transform;
        }
    }
}
