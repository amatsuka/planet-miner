using System;
using System.Collections.Generic;
using System.Linq;
using DeepFrontier.Core;
using UnityEngine;

namespace DeepFrontier.Game
{
    /// <summary>
    /// 3D-база (GDD §5, §16): на застроенном участке — префаб его здания, появляется по готовности;
    /// на пустом — плита по площадке, запертая темнее; над стройкой — полоса прогресса. Над базой летают
    /// грузовые дроны (с грузом — с ящиком), у устья лифта стоят ящики поднятого клетью (GDD §5, §6).
    /// В 2D база становится полосой над шахтой: здания съезжают в слоты, дроны — по сдвигу между слотами
    /// соседних зданий, ящики стоят у лифта (он не сдвигается); за полосой — ряды гор.
    /// </summary>
    public sealed class SurfaceView : MonoBehaviour
    {
        [SerializeField] float slotGap = 1; // зазор между зданиями на полосе, м (GDD §2)
        [SerializeField] Material palette;
        [SerializeField] float plateHeight = 0.1f; // плита пустого участка, м
        [SerializeField] Vector3 barSize = new(3, 0.3f, 0.3f); // полоса прогресса стройки, м
        [SerializeField] float barLift = 1; // её зазор над верхом стройки, м
        [SerializeField] float droneHeight = 5; // полёт грузовых дронов над землёй, м
        [SerializeField] int crateSize = 5;     // единиц груза в ящике у устья
        [SerializeField] Vector3 crateOffset = new(3, 0, -5); // угол штабеля от оси лифта, м
        [SerializeField] int crateRow = 4;      // ящиков в ряду штабеля

        sealed class Site
        {
            public Transform building, bar, fill;
            public MeshFilter plate;
            public Bounds bounds; // здание в осях корня при масштабе 1, центр — от участка
            public float shift;   // сдвиг здания в слот полосы, м
        }

        GameState state;
        PlanetDef planet;
        Site[] sites;
        Mesh openPlate, lockedPlate, barBack, barFill;
        float barYaw;
        readonly List<(Transform drone, GameObject crate)> drones = new(); // по грузовым юнитам по порядку
        MeshFilter crates;
        int shownCrates = -1;
        (float x, float shift)[] knots = Array.Empty<(float, float)>(); // здания по x и их сдвиг в слот
        float strip; // 0 — база, 1 — полоса

        public IEnumerable<Transform> Buildings => sites.Where(s => s.building != null).Select(s => s.building);

        /// <summary>Полуширина полосы от оси ствола с зазором на краях, м: по ней база вписывается в кадр 2D.</summary>
        public float Reach { get; private set; }

        /// <summary>Верх самого высокого здания над землёй, м в масштабе базы: по нему — вписывание по высоте.</summary>
        public float Height { get; private set; }

        public void Bind(GameState state, PlanetDef planet)
        {
            this.state = state;
            this.planet = planet;
            sites = Array.ConvertAll(planet.plots, _ => new Site());
            var cube = new List<CombineInstance> { PaletteMesh.Part(PaletteMesh.Cube, Matrix4x4.identity) };
            openPlate = PaletteMesh.Build("Plate", cube, 7, 7); // серый камень
            lockedPlate = PaletteMesh.Build("Locked", cube, 5, 7); // тёмный: место откроет ЦК
            barBack = PaletteMesh.Build("Back", new() { PaletteMesh.Part(PaletteMesh.Cube, Matrix4x4.Scale(barSize)) }, 7, 6);
            // Заливка от левого края вправо на barSize.x, чуть толще фона — закрывает его.
            barFill = PaletteMesh.Build("Fill", new() { PaletteMesh.Part(PaletteMesh.Cube, Matrix4x4.TRS(
                Vector3.right * barSize.x / 2, Quaternion.identity, Vector3.Scale(barSize, new Vector3(1, 1.2f, 1.2f)))) }, 1, 6);
            barYaw = Camera.main.transform.eulerAngles.y; // полоса прогресса — вдоль экрана базы
            Sync();
            Mountains(planet.Lift.position);
        }

        /// <summary>Встаёт по состоянию: точка входа зовёт после тика.</summary>
        public void Sync()
        {
            bool built = false;
            int cc = state.Level(planet, planet.CommandCenter);
            for (int i = 0; i < sites.Length; i++)
            {
                var (plot, site) = (planet.plots[i], sites[i]);
                if (state.plots[i] > 0 && site.building == null)
                {
                    if (site.plate != null) Destroy(site.plate.gameObject);
                    site.plate = null;
                    site.building = Spawn(plot, site);
                    built = true;
                }
                if (site.building == null)
                {
                    if (site.plate == null) site.plate = Plate(plot);
                    var mesh = plot.unlock > cc ? lockedPlate : openPlate;
                    if (site.plate.sharedMesh != mesh) site.plate.sharedMesh = mesh;
                }
                Progress(i, site);
            }
            if (built) Slot();
            Crates();
            Drones();
        }

        /// <summary>База → полоса 2D: t 0 — здания на участках, 1 — в слотах полосы.</summary>
        public void ToStrip(float t)
        {
            for (int i = 0; i < sites.Length; i++)
            {
                var building = sites[i].building;
                if (building == null) continue;
                var p = building.localPosition; // корень уменьшается в 2D (WorldTransition)
                p.x = planet.plots[i].position.x + sites[i].shift * t;
                building.localPosition = p;
            }
            strip = t;
            Drones();
        }

        // Здание ставится и в 2D, когда корень уже уменьшен: габарит пересчитывается в оси корня.
        Transform Spawn(Plot plot, Site site)
        {
            var building = Instantiate(plot.building.prefab, transform).transform;
            building.localPosition = plot.position;
            var renderers = building.GetComponentsInChildren<Renderer>();
            var world = renderers[0].bounds;
            foreach (var r in renderers) world.Encapsulate(r.bounds);
            site.bounds = new Bounds(transform.InverseTransformPoint(world.center) - plot.position, world.size / transform.lossyScale.x);
            return building;
        }

        MeshFilter Plate(Plot plot)
        {
            var plate = PaletteMesh.Spawn(transform, openPlate, palette);
            plate.localPosition = plot.position + Vector3.up * plateHeight / 2;
            plate.localScale = new Vector3(plot.building.pad.x, plateHeight, plot.building.pad.y);
            return plate.GetComponent<MeshFilter>();
        }

        // Полоса над стройкой: на апгрейде едет со зданием в слот, над плитой стоит у участка.
        void Progress(int i, Site site)
        {
            int left = state.build[i];
            if (left == 0)
            {
                if (site.bar != null) Destroy(site.bar.gameObject);
                site.bar = null;
                return;
            }
            if (site.bar == null)
            {
                bool upgrade = site.building != null;
                site.bar = new GameObject("Progress").transform;
                site.bar.SetParent(upgrade ? site.building : transform, false);
                site.bar.localPosition = upgrade
                    ? Vector3.up * (site.bounds.max.y + barLift)
                    : planet.plots[i].position + Vector3.up * (plateHeight + barLift);
                site.bar.rotation = Quaternion.Euler(0, barYaw, 0);
                PaletteMesh.Spawn(site.bar, barBack, palette);
                site.fill = PaletteMesh.Spawn(site.bar, barFill, palette);
                site.fill.localPosition = Vector3.left * barSize.x / 2;
            }
            float total = planet.plots[i].building.levels[state.plots[i]].buildTime * Simulation.Rate;
            site.fill.localScale = new Vector3(Mathf.Clamp01(1 - left / total), 1, 1);
        }

        // Слоты полосы (GDD §2): проекция центра здания на ось разреза, порядок сохраняется,
        // перекрытия разводятся зазором. Лифт стоит на оси ствола, остальные раздвигаются от него.
        void Slot()
        {
            float Center(int i) => planet.plots[i].position.x + sites[i].bounds.center.x;
            float Half(int i) => sites[i].bounds.extents.x;
            var order = Enumerable.Range(0, sites.Length).Where(i => sites[i].building != null).OrderBy(Center).ToArray();
            var slot = Enumerable.Range(0, sites.Length).Select(i => sites[i].building != null ? Center(i) : 0).ToArray();
            int anchor = Array.IndexOf(planet.plots, planet.Lift), a = Array.IndexOf(order, anchor);
            for (int k = a + 1; k < order.Length; k++)
            {
                int i = order[k], j = order[k - 1];
                slot[i] = Mathf.Max(slot[i], slot[j] + Half(j) + slotGap + Half(i));
            }
            for (int k = a - 1; k >= 0; k--)
            {
                int i = order[k], j = order[k + 1];
                slot[i] = Mathf.Min(slot[i], slot[j] - Half(j) - slotGap - Half(i));
            }
            foreach (int i in order) sites[i].shift = slot[i] - Center(i);
            knots = order.Select(i => (planet.plots[i].position.x, sites[i].shift)).ToArray();
            Reach = order.Max(i => Mathf.Abs(slot[i] - slot[anchor]) + Half(i)) + slotGap;
            Height = order.Max(i => sites[i].bounds.max.y);
        }

        // Ящики у устья (GDD §5): штабель по crateRow в ряд, ящик на каждые crateSize единиц, меш — при смене числа.
        void Crates()
        {
            int units = 0;
            foreach (int n in state.crates) units += n;
            int count = (units + crateSize - 1) / crateSize;
            if (count == shownCrates) return;
            shownCrates = count;
            var boxes = new List<CombineInstance>();
            for (int i = 0; i < count; i++)
                boxes.Add(PaletteMesh.Part(PaletteMesh.Cube, Matrix4x4.Translate(new Vector3(i % crateRow, 0.5f + i / (crateRow * crateRow), i / crateRow % crateRow))));
            if (crates == null)
            {
                crates = PaletteMesh.Spawn(transform, PaletteMesh.Build("Crates", boxes, 1, 6), palette).GetComponent<MeshFilter>();
                crates.transform.localPosition = planet.Lift.position + crateOffset;
                return;
            }
            Destroy(crates.sharedMesh);
            crates.sharedMesh = PaletteMesh.Build("Crates", boxes, 1, 6); // цвет заливки полосы стройки
        }

        // Грузовые дроны (GDD §6) — по unit.pos на высоте полёта; с грузом виден ящик.
        void Drones()
        {
            int n = 0;
            foreach (var unit in state.units)
            {
                var def = planet.units[unit.def];
                if (def.type != UnitType.Cargo) continue;
                if (n == drones.Count)
                {
                    var drone = Instantiate(def.prefab, transform).transform;
                    drones.Add((drone, drone.Find("Crate").gameObject));
                }
                var (t, crate) = drones[n++];
                t.localPosition = Strip(new Vector3(unit.pos.x, droneHeight, unit.pos.y));
                crate.SetActive(unit.trip.loaded);
            }
        }

        // Точка базы → на полосе: сдвиг по x — по прямой между сдвигами соседних по x зданий (GDD §2).
        Vector3 Strip(Vector3 p)
        {
            if (knots.Length == 0) return p;
            int k = 0;
            while (k < knots.Length && knots[k].x < p.x) k++;
            float shift = k == 0 ? knots[0].shift : k == knots.Length ? knots[k - 1].shift
                : Mathf.Lerp(knots[k - 1].shift, knots[k].shift, Mathf.InverseLerp(knots[k - 1].x, knots[k].x, p.x));
            return p + Vector3.right * shift * strip;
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
