using System;
using System.Collections.Generic;
using DeepFrontier.Core;
using UnityEngine;

namespace DeepFrontier.Game
{
    /// <summary>
    /// Разрез шахты (GDD §2, §9, §16): блоки — кубы-заглушки в палитре базы, по мешу на тип блока,
    /// в плоскости разреза; лежащая руда — кубик цвета своей руды. Сетка разошлась с показанной —
    /// меши пересобираются. Ствол стоит на оси участка лифта, плоскость разреза проходит через неё;
    /// клеть едет по состоянию, под дном ствола — темнота.
    /// </summary>
    [RequireComponent(typeof(MeshFilter), typeof(MeshRenderer))]
    public sealed class MineView : MonoBehaviour
    {
        const float Wide = 100; // крышка, задник и темнота шире кадра 2D, но внутри земли базы (120 м)
        const float PileSize = 0.4f;

        // Ячейка палитры по Block: порода — тёмный камень холмов, глыба — серая, железо — ржавое,
        // медь — сталисто-синяя (временно, цвет L2 — шаг 3 M4).
        static readonly Vector2Int[] Cells = { default, new(2, 7), new(7, 7), new(4, 7), new(4, 6) };

        GameState state;
        PlanetDef planet;
        MeshFilter[] layers; // по Block; Empty пуст
        Block[,] shown;
        readonly List<Pile> piles = new();
        Transform lid, cage;

        public void Bind(GameState state, PlanetDef planet)
        {
            this.state = state;
            this.planet = planet;
            int width = state.mine.GetLength(0), height = state.mine.GetLength(1);
            var lift = planet.Lift.position;
            transform.position = new Vector3(lift.x - width / 2f, 0, lift.z);

            var palette = GetComponent<MeshRenderer>().sharedMaterial;
            layers = new MeshFilter[Cells.Length];
            layers[(int)Block.Rock] = GetComponent<MeshFilter>();
            for (int b = (int)Block.Rock + 1; b < layers.Length; b++)
                layers[b] = PaletteMesh.Spawn(transform, new Mesh { name = ((Block)b).ToString() }, palette).GetComponent<MeshFilter>();
            Build();

            var wall = PaletteMesh.Part(PaletteMesh.Quad,
                Matrix4x4.TRS(new Vector3(width / 2f, -height / 2f, 0), Quaternion.identity, new Vector3(Wide, height, 1)));
            // Задник за разрезом: в стволе и пещерах видна тёмная порода, а не небо.
            PaletteMesh.Spawn(transform, PaletteMesh.Build("Backdrop", new() { wall }, 7, 6), palette)
                .localPosition = new Vector3(0, 0, 0.6f);
            // Крышка грунта перед разрезом: закрывает шахту, пока база в 3D; на раскрытии уходит вниз.
            lid = PaletteMesh.Spawn(transform, PaletteMesh.Build("Lid", new() { wall }, 0, 7), palette);
            // Под дном ствола — темнота перед разрезом (GDD §9): туда бур не берёт.
            var dark = Matrix4x4.TRS(new Vector3(width / 2f, -state.ShaftDepth(planet) - Wide / 2, 0), Quaternion.identity, new Vector3(Wide, Wide, 1));
            PaletteMesh.Spawn(transform, PaletteMesh.Build("Dark", new() { PaletteMesh.Part(PaletteMesh.Quad, dark) }, 2, 5), palette)
                .localPosition = new Vector3(0, 0, -0.7f);
            // Клеть лифта — заглушка под полом, верх вровень с полом.
            var box = Matrix4x4.TRS(new Vector3(width / 2f, -1.2f, 0), Quaternion.identity, new Vector3(planet.shaftWidth - 0.2f, 2.4f, 0.8f));
            cage = PaletteMesh.Spawn(transform, PaletteMesh.Build("Cage", new() { PaletteMesh.Part(PaletteMesh.Cube, box) }, 1, 6), palette);
            Open(0, 0);
        }

        /// <summary>Координаты шахты (x вправо, y — глубина вниз) → мир.</summary>
        public Vector3 ToWorld(Vector2 p) => transform.position + new Vector3(p.x, -p.y, 0);

        /// <summary>Точка мира на плоскости разреза → координаты шахты.</summary>
        public Vector2 ToMine(Vector3 world) => new(world.x - transform.position.x, transform.position.y - world.y);

        /// <summary>
        /// Раскрытие разреза (GDD §2, фаза 3): open 0 — крышка у поверхности, 1 — опущена на depth и снята.
        /// </summary>
        public void Open(float open, float depth)
        {
            lid.gameObject.SetActive(open < 1);
            lid.localPosition = new Vector3(0, -open * depth, -0.6f);
        }

        void LateUpdate()
        {
            if (state == null) return; // вью живёт со сцены, собрано только в Bind
            if (Changed()) Build();
            cage.localPosition = new Vector3(0, -state.avatar.cage, 0);
        }

        // Количество руды в куче вида не меняет — сравниваются только клетки и ресурсы.
        bool Changed()
        {
            if (piles.Count != state.piles.Count) return true;
            for (int i = 0; i < piles.Count; i++)
                if (piles[i].cell != state.piles[i].cell || piles[i].resource != state.piles[i].resource) return true;
            for (int y = 0; y < shown.GetLength(1); y++)
                for (int x = 0; x < shown.GetLength(0); x++)
                    if (shown[x, y] != state.mine[x, y]) return true;
            return false;
        }

        // ponytail: пересборка всей сетки на каждый разбитый блок — L1 (32×30) за миллисекунду;
        // на 32×120 (M8) мерить и, если дорого, пересобирать по чанкам.
        void Build()
        {
            shown = (Block[,])state.mine.Clone();
            piles.Clear();
            piles.AddRange(state.piles);

            var parts = new List<CombineInstance>[layers.Length];
            for (int b = 0; b < parts.Length; b++) parts[b] = new List<CombineInstance>();
            for (int y = 0; y < shown.GetLength(1); y++)
                for (int x = 0; x < shown.GetLength(0); x++)
                    if (shown[x, y] != Block.Empty)
                        parts[(int)shown[x, y]].Add(PaletteMesh.Part(PaletteMesh.Cube, Matrix4x4.Translate(new Vector3(x + 0.5f, -y - 0.5f, 0))));
            foreach (var p in piles) // кубик на полу клетки, цветом руды, из которой выпал
            {
                parts[(int)OreOf(p.resource)].Add(PaletteMesh.Part(PaletteMesh.Cube, Matrix4x4.TRS(
                    new Vector3(p.cell.x + 0.5f, -p.cell.y - 1 + PileSize / 2, 0), Quaternion.identity, Vector3.one * PileSize)));
            }
            for (int b = (int)Block.Rock; b < layers.Length; b++)
            {
                if (layers[b].sharedMesh) Destroy(layers[b].sharedMesh);
                layers[b].sharedMesh = PaletteMesh.Build(((Block)b).ToString(), parts[b], Cells[b].x, Cells[b].y);
            }
        }

        // Руда могла упасть на другой уровень — блок ищется по всем.
        Block OreOf(int resource)
        {
            foreach (var level in planet.depthLevels)
                foreach (var ore in level.ores)
                    if (ore.resource == planet.resources[resource]) return ore.block;
            throw new InvalidOperationException($"{planet.resources[resource].id}: нет руды");
        }
    }
}
