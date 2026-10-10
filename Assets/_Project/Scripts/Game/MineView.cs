using System;
using System.Collections.Generic;
using DeepFrontier.Core;
using UnityEngine;

namespace DeepFrontier.Game
{
    /// <summary>
    /// Разрез шахты (GDD §2, §9, §16): блоки — кубы-заглушки в палитре базы, по мешу на тип блока,
    /// уровня в плоскости разреза; лежащая руда — кубик цвета своей руды. Сетка разошлась с показанной —
    /// меши пересобираются. Ствол стоит на оси участка лифта, плоскость разреза проходит через неё;
    /// клеть едет по состоянию, ниже того, что можно бурить, — темнота (GDD §9). Шахтёр стоит в пустой
    /// клетке рядом со своим блоком, бурить нечего — висит в стволе у верха своего уровня (GDD §6).
    /// </summary>
    [RequireComponent(typeof(MeshFilter), typeof(MeshRenderer))]
    public sealed class MineView : MonoBehaviour
    {
        const float Wide = 100; // крышка, задник и темнота шире кадра 2D, но внутри земли базы (120 м)
        const float PileSize = 0.4f;
        const float MinerSize = 0.5f; // дрон с винтами ≈2.1 м → в блок
        static readonly Quaternion MinerTilt = Quaternion.Euler(-60, 0, 0); // сбоку дрон — полоска: верхом к камере
        static readonly Vector2Int[] Around = { new(1, 0), new(0, -1), new(0, 1), new(-1, 0) }; // x — к стволу; y вниз: −1 — ряд выше

        // Ячейка палитры по уровню и Block: порода L1 — тёмный камень холмов, L2 — базальт, сланцево-серый;
        // глыба — серая, железо — ржавое, медь — медно-терракотовая.
        static readonly Vector2Int[][] Cells =
        {
            new Vector2Int[] { default, new(2, 7), new(7, 7), new(4, 7), new(1, 7) },
            new Vector2Int[] { default, new(5, 7), new(7, 7), new(4, 7), new(1, 7) },
        };

        GameState state;
        PlanetDef planet;
        readonly Dictionary<Vector2Int, MeshFilter> layers = new(); // по ячейке палитры
        Material palette;
        Block[,] shown;
        readonly List<Pile> piles = new();
        Transform lid, cage, dark;
        readonly List<Transform> miners = new(); // по шахтёрам в state.units по порядку

        public void Bind(GameState state, PlanetDef planet)
        {
            this.state = state;
            this.planet = planet;
            int width = state.mine.GetLength(0), height = state.mine.GetLength(1);
            var lift = planet.Lift.position;
            transform.position = new Vector3(lift.x - width / 2f, 0, lift.z);

            palette = GetComponent<MeshRenderer>().sharedMaterial;
            Build();

            var wall = PaletteMesh.Part(PaletteMesh.Quad,
                Matrix4x4.TRS(new Vector3(width / 2f, -height / 2f, 0), Quaternion.identity, new Vector3(Wide, height, 1)));
            // Задник за разрезом: в стволе и пещерах видна тёмная порода, а не небо.
            PaletteMesh.Spawn(transform, PaletteMesh.Build("Backdrop", new() { wall }, 7, 6), palette)
                .localPosition = new Vector3(0, 0, 0.6f);
            // Крышка грунта перед разрезом: закрывает шахту, пока база в 3D; на раскрытии уходит вниз.
            lid = PaletteMesh.Spawn(transform, PaletteMesh.Build("Lid", new() { wall }, 0, 7), palette);
            // Темнота перед разрезом ниже того, что можно бурить (GDD §9); верх — на нуле, двигает LateUpdate.
            var box = Matrix4x4.TRS(new Vector3(width / 2f, -Wide / 2, 0), Quaternion.identity, new Vector3(Wide, Wide, 1));
            dark = PaletteMesh.Spawn(transform, PaletteMesh.Build("Dark", new() { PaletteMesh.Part(PaletteMesh.Quad, box) }, 2, 5), palette);
            // Клеть лифта — заглушка под полом, верх вровень с полом.
            box = Matrix4x4.TRS(new Vector3(width / 2f, -1.2f, 0), Quaternion.identity, new Vector3(planet.shaftWidth - 0.2f, 2.4f, 0.8f));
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
            dark.localPosition = new Vector3(0, -state.DrillDepth(planet), -0.7f); // Бур II и лифт её сдвигают
            Miners();
        }

        void Miners()
        {
            int n = 0;
            foreach (var unit in state.units)
            {
                var def = planet.units[unit.def];
                if (def.type != UnitType.Miner) continue;
                if (n == miners.Count)
                {
                    var miner = Instantiate(def.prefab, transform).transform;
                    miner.localScale = Vector3.one * MinerSize;
                    miner.localRotation = MinerTilt;
                    miners.Add(miner);
                }
                miners[n++].localPosition = ToLocal(Spot(unit));
            }
        }

        // Пустая клетка у блока: сначала со стороны ствола, потом сверху, снизу, с другой стороны.
        Vector2 Spot(Unit unit)
        {
            float shaft = planet.ShaftLeft + planet.shaftWidth / 2f;
            var c = unit.cell;
            if (c.x >= 0)
            {
                int toward = c.x < shaft ? 1 : -1;
                foreach (var side in Around)
                {
                    var e = c + new Vector2Int(side.x * toward, side.y);
                    if (e.x >= 0 && e.y >= 0 && e.x < state.mine.GetLength(0) && e.y < state.mine.GetLength(1) && state.mine[e.x, e.y] == Block.Empty)
                        return e + Vector2.one * 0.5f;
                }
                return c + Vector2.one * 0.5f;
            }
            int top = 0;
            for (int i = 0; i < unit.level; i++) top += planet.depthLevels[i].chunkRows * planet.chunkHeight;
            return new Vector2(shaft, Mathf.Min(top, state.ShaftDepth(planet) - 1) + 0.5f);
        }

        Vector3 ToLocal(Vector2 p) => new(p.x, -p.y, 0);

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

            var parts = new Dictionary<Vector2Int, List<CombineInstance>>();
            foreach (var cell in layers.Keys) parts[cell] = new List<CombineInstance>(); // опустевшая ячейка — пустой меш
            void Add(Vector2Int cell, CombineInstance part)
            {
                if (!parts.TryGetValue(cell, out var list)) parts[cell] = list = new List<CombineInstance>();
                list.Add(part);
            }
            for (int y = 0; y < shown.GetLength(1); y++)
            {
                var cells = Cells[Level(y)];
                for (int x = 0; x < shown.GetLength(0); x++)
                    if (shown[x, y] != Block.Empty)
                        Add(cells[(int)shown[x, y]], PaletteMesh.Part(PaletteMesh.Cube, Matrix4x4.Translate(new Vector3(x + 0.5f, -y - 0.5f, 0))));
            }
            foreach (var p in piles) // кубик на полу клетки, цветом руды, из которой выпал
            {
                Add(Cells[Level(p.cell.y)][(int)OreOf(p.resource)], PaletteMesh.Part(PaletteMesh.Cube, Matrix4x4.TRS(
                    new Vector3(p.cell.x + 0.5f, -p.cell.y - 1 + PileSize / 2, 0), Quaternion.identity, Vector3.one * PileSize)));
            }
            foreach (var (cell, list) in parts)
            {
                var mesh = PaletteMesh.Build(cell.ToString(), list, cell.x, cell.y);
                if (!layers.TryGetValue(cell, out var layer))
                    layers[cell] = PaletteMesh.Spawn(transform, mesh, palette).GetComponent<MeshFilter>();
                else
                {
                    Destroy(layer.sharedMesh);
                    layer.sharedMesh = mesh;
                }
            }
        }

        int Level(int y) => Array.IndexOf(planet.depthLevels, planet.LevelAt(y));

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
