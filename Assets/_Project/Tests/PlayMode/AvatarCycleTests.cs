using System;
using System.Collections;
using System.Collections.Generic;
using System.Linq;
using DeepFrontier.Core;
using DeepFrontier.Game;
using NUnit.Framework;
using TMPro;
using UnityEngine;
using UnityEngine.InputSystem;
using UnityEngine.SceneManagement;
using UnityEngine.TestTools;
using UnityEngine.UI;
using Object = UnityEngine.Object;

namespace DeepFrontier.Tests
{
    /// <summary>Циклы мышью, как у игрока (M2 — шахта и склад, M3 — стройка): фикстура отрезает настоящие устройства, мышь — виртуальная.</summary>
    public class AvatarCycleTests : InputTestFixture
    {
        const float Frame = 1f / 60;

        Mouse mouse;

        public override void Setup()
        {
            base.Setup();
            mouse = InputSystem.AddDevice<Mouse>();
            Time.captureDeltaTime = Frame; // прогон не зависит от темпа редактора
        }

        public override void TearDown()
        {
            Time.captureDeltaTime = 0;
            base.TearDown();
        }

        // Готово когда (M2): к устью — переход сам — клеть до станции — бур, руда в рюкзак — подъём,
        // переход сам — склад, ресурс прибавился. По пути — бюджет перехода M1: вниз ≤ 1.5 с, вверх ≤ 1.2 с,
        // без потерянных тиков; в 2D здания не перекрываются и все в кадре.
        [UnityTest]
        public IEnumerator DescendDrillAscendDeposit()
        {
            yield return SceneManager.LoadSceneAsync("MarsBase");
            var session = Object.FindAnyObjectByType<GameSession>();
            var transition = Object.FindAnyObjectByType<WorldTransition>();
            var mine = Object.FindAnyObjectByType<MineView>();
            var (state, planet) = (session.State, session.Planet);
            var a = state.avatar;
            var mouth = planet.Lift.position;

            // Старт у устья не взведён: отойти и вернуться.
            yield return Hold(() => mouth + Vector3.forward * 4, () => a.armed, 2);
            yield return Hold(() => mouth, () => transition.Playing, 2);
            yield return Transit(transition, state, 1.5f);
            Assert.IsTrue(transition.Underground);
            Assert.AreEqual(Place.Cage, a.place, "клеть ждёт на верхней станции");
            var surface = Object.FindAnyObjectByType<SurfaceView>();
            AssertSpaced(surface.Buildings, surface.transform.localScale.x); // 1 м в масштабе базы
            AssertFramed(Camera.main, surface.Buildings);

            // Курсор ниже — клеть едет; отпустил — доезжает до станции по ходу.
            float shaft = planet.ShaftLeft + planet.shaftWidth / 2f;
            float step = planet.Lift.building.Stat("stationStep", 1);
            yield return Hold(() => mine.ToWorld(new Vector2(shaft, a.cage + 5)), () => a.cage > step / 2, 2);
            for (float t = 0; a.cageDir != 0; t += Frame, Assert.Less(t, 2, "клеть встаёт на станцию"))
                yield return null;
            Assert.AreEqual(step, a.cage);

            // За левой стенкой в ряду проёма — железо: вбок — выход и бур, руда в рюкзак, блок исчезает с вида.
            var ore = new Vector2Int(planet.ShaftLeft - 2, (int)step - 1);
            state.mine[ore.x, ore.y] = Block.Iron;
            state.hp[ore.x, ore.y] = planet.LevelAt(ore.y).Hp(Block.Iron);
            int iron = Array.IndexOf(planet.resources, Array.Find(planet.LevelAt(ore.y).ores, o => o.block == Block.Iron).resource);
            yield return null; // вид пересобрался с новым блоком
            int Vertices() // слои вида — по ячейкам палитры, не по типу блока
            {
                int n = 0;
                foreach (var f in mine.GetComponentsInChildren<MeshFilter>()) n += f.sharedMesh ? f.sharedMesh.vertexCount : 0;
                return n;
            }
            int vertices = Vertices();
            yield return Hold(() => mine.ToWorld(new Vector2(ore.x - 4, ore.y + 0.5f)), () => a.backpack[iron] > 0, 3);
            Assert.AreEqual(Block.Empty, state.mine[ore.x, ore.y]);
            Assert.Less(a.battery, planet.avatar.battery, "бур сажает батарею");
            yield return null;
            Assert.AreEqual(vertices - 24, Vertices(), "вид без разбитого блока");

            // Назад в ствол — клеть; курсор выше — подъём до верхней станции, переход сам.
            yield return Hold(() => mine.ToWorld(new Vector2(shaft, ore.y + 0.5f)), () => a.place == Place.Cage, 2);
            yield return Hold(() => mine.ToWorld(new Vector2(shaft, a.pos.y - 6)), () => a.place == Place.Surface, 4);
            yield return Transit(transition, state, 1.2f);
            Assert.IsFalse(transition.Underground);

            // Упёрся в площадку склада — рюкзак сдан.
            int stored = state.storage[iron], carried = a.backpack[iron];
            yield return Hold(() => planet.Storage.position, () => state.storage[iron] > stored, 5);
            Assert.AreEqual(stored + carried, state.storage[iron]);
            Assert.AreEqual(0, a.backpack.Sum());
        }

        // Готово когда (M3): аватар у пустого участка → меню, кнопка → закладка 2 с → списание → таймер → здание
        // на участке. Нажатие кнопки не ведёт аватара — иначе он ушёл бы с участка и закладка сбросилась бы.
        [UnityTest]
        public IEnumerator LayAndBuildOnEmptyPlot()
        {
            yield return SceneManager.LoadSceneAsync("MarsBase");
            var session = Object.FindAnyObjectByType<GameSession>();
            var surface = Object.FindAnyObjectByType<SurfaceView>();
            var button = Object.FindAnyObjectByType<BuildMenuView>().GetComponentInChildren<Button>(true);
            var (state, planet) = (session.State, session.Planet);
            int smelter = Array.FindIndex(planet.plots, p => p.building.id == "smelter");
            var plot = planet.plots[smelter];
            Assert.AreEqual(0, state.plots[smelter], "плавильня на старте пуста");
            Assert.IsFalse(button.gameObject.activeInHierarchy, "у лифта меню нет");

            yield return Hold(() => plot.position, () => AvatarOnSurface.At(state, planet) == smelter, 5);
            yield return null; // меню увидело участок
            Assert.IsTrue(button.gameObject.activeInHierarchy, "у участка — меню");
            Assert.IsTrue(button.interactable, "на плавильню 1 хватает стартовых ресурсов");

            var stored = (int[])state.storage.Clone();
            var standing = state.avatar.pos;
            yield return Click(button);
            Assert.AreEqual(smelter, state.laying, "кнопка начала закладку");
            Assert.AreEqual(standing, state.avatar.pos, "нажатие над меню не ведёт аватара");

            var level = plot.building.levels[0];
            for (float t = 0; state.build[smelter] == 0; t += Frame, Assert.Less(t, planet.layTime + 0.1f, "закладка"))
                yield return null;
            foreach (var c in level.cost)
            {
                int r = Array.IndexOf(planet.resources, c.resource);
                Assert.AreEqual(stored[r] - c.amount, state.storage[r], c.resource.id);
            }

            int built = surface.Buildings.Count();
            for (float t = 0; state.plots[smelter] == 0; t += Frame, Assert.Less(t, level.buildTime + 0.1f, "стройка"))
                yield return null;
            yield return null; // вид поставил здание
            Assert.AreEqual(built + 1, surface.Buildings.Count(), "здание на участке");
        }

        // Готово когда (M4): у лаборатории — окно дерева, карточка «Бур II», старт → цена списана, изучение
        // идёт → бур берёт базальт L2 под дном ствола Лифта 1. Лаборатория построена сразу — стройку проверяет M3.
        [UnityTest]
        public IEnumerator ResearchDrill2AndDrillBelowShaft()
        {
            yield return SceneManager.LoadSceneAsync("MarsBase");
            var session = Object.FindAnyObjectByType<GameSession>();
            var transition = Object.FindAnyObjectByType<WorldTransition>();
            var mine = Object.FindAnyObjectByType<MineView>();
            var (state, planet) = (session.State, session.Planet);
            var a = state.avatar;
            int lab = Array.IndexOf(planet.plots, planet.Lab), drill2 = Array.FindIndex(planet.techs, t => t.id == "drill_2");
            state.plots[lab] = 1;
            int depth = state.ShaftDepth(planet);
            Assert.AreEqual(depth, state.DrillDepth(planet), "без Бура II базальт L2 не бурится");

            yield return Hold(() => planet.Lab.position, () => AvatarOnSurface.At(state, planet) == lab, 5);
            yield return null; // панель увидела лабораторию
            yield return Click(UiButton("LabMenu", "Button"));
            yield return Click(Buttons().Single(b => b.transform.Find("Name")?.GetComponent<TMP_Text>().text == (string)Texts.TechName("drill_2")));
            yield return null; // деталь показала выбранную
            var stored = (int[])state.storage.Clone();
            var start = UiButton("Detail", "Start");
            yield return Click(start);
            Assert.AreEqual(drill2, state.research, "старт кнопкой, без закладки: " + start.GetComponentInChildren<TMP_Text>().text);
            foreach (var c in planet.techs[drill2].cost)
            {
                int r = Array.IndexOf(planet.resources, c.resource);
                Assert.AreEqual(stored[r] - c.amount, state.storage[r], c.resource.id);
            }

            float seconds = new Research(state, planet).Seconds(drill2) / Power.Of(state, planet).otherK;
            for (float t = 0; !state.researched[drill2]; t += Frame, Assert.Less(t, seconds + 0.1f, "изучение"))
                yield return null;
            Assert.Greater(state.DrillDepth(planet), depth, "Лифт 1 + Бур II → L2");

            // Окно — крестом: оно закрывает пол-экрана, нажатие в нём аватара не ведёт.
            yield return Click(UiButton("TechWindow", "Close"));
            Assert.IsNull(GameObject.Find("TechWindow"), "окно закрыто");

            // Вниз к дну ствола и вбок в проём нижней станции; под ним — базальт L2. Устье на экране — под панелью
            // лаборатории: сначала отойти вверх по кадру, панели гаснут.
            yield return Hold(() => planet.Lab.position + new Vector3(-6, 0, 6), () => AvatarOnSurface.At(state, planet) < 0, 2);
            yield return Hold(() => planet.Lift.position, () => transition.Playing, 5);
            yield return Transit(transition, state, 1.5f);
            float shaft = planet.ShaftLeft + planet.shaftWidth / 2f;
            yield return Hold(() => mine.ToWorld(new Vector2(shaft, a.cage + 5)), () => a.cage == depth, 10);
            yield return null; // отпустил — клеть на станции
            var basalt = new Vector2Int(planet.ShaftLeft - 1, depth);
            state.mine[basalt.x, basalt.y] = Block.Rock;
            state.hp[basalt.x, basalt.y] = planet.LevelAt(depth).Hp(Block.Rock);
            yield return Hold(() => mine.ToWorld(new Vector2(basalt.x + 0.5f, depth - 0.5f)), () => a.place == Place.Mine, 2);
            yield return Hold(() => mine.ToWorld(new Vector2(basalt.x + 0.5f, depth + 3)), () => state.mine[basalt.x, basalt.y] == Block.Empty, 3);
        }

        // Готово когда (M4): у склада кнопка «Взять руду для плавильни» → рюкзак с железом → у плавильни руда
        // во вход, сталь в рюкзак → на склад. Плавильня построена сразу — стройку проверяет M3.
        [UnityTest]
        public IEnumerator OreToSmelterSteelToStorage()
        {
            yield return SceneManager.LoadSceneAsync("MarsBase");
            var session = Object.FindAnyObjectByType<GameSession>();
            var (state, planet) = (session.State, session.Planet);
            var a = state.avatar;
            int smelter = Array.IndexOf(planet.plots, planet.Smelter), storage = Array.IndexOf(planet.plots, planet.Storage);
            state.plots[smelter] = 1;
            var recipe = planet.recipes[state.lines[0].recipe];
            int ore = Array.IndexOf(planet.resources, recipe.input.resource), steel = Array.IndexOf(planet.resources, recipe.output.resource);
            int buffer = (int)planet.Smelter.building.Stat("inputBuffer", 1);

            yield return Hold(() => planet.Storage.position, () => AvatarOnSurface.At(state, planet) == storage, 5);
            yield return null; // меню увидело склад
            int stored = state.storage[ore];
            yield return Click(UiButton("FetchMenu", "Button"));
            Assert.AreEqual(buffer, a.backpack[ore], "руды — сколько примет вход линии");
            Assert.AreEqual(stored - buffer, state.storage[ore]);

            yield return Hold(() => planet.Smelter.position, () => AvatarOnSurface.At(state, planet) == smelter, 5);
            Assert.AreEqual(0, a.backpack[ore], "руда сдана во вход");
            Assert.AreEqual(buffer, state.lines[0].input);
            yield return null;
            Assert.IsNotNull(GameObject.Find("SmelterMenu"), "у плавильни — её меню");

            float batch = recipe.time / (planet.Smelter.building.Stat("speed", 1) * Power.Of(state, planet).otherK);
            for (float t = 0; a.backpack[steel] == 0; t += Frame, Assert.Less(t, batch + 0.1f, "партия"))
                yield return null;

            int carried = a.backpack[steel];
            yield return Hold(() => planet.Storage.position, () => state.storage[steel] > 0, 5);
            Assert.AreEqual(carried, state.storage[steel], "сталь на складе");
        }

        // Готово когда (M5): у хаба — меню, «Собрать Mk I» → цена списана, сборка × K → дрон над базой; руда
        // в клети внизу поднимается ящиками и доходит до склада без аватара. Хаб построен сразу — стройку проверяет M3.
        [UnityTest]
        public IEnumerator AssembleCargoDroneCarriesCageToStorage()
        {
            yield return SceneManager.LoadSceneAsync("MarsBase");
            var session = Object.FindAnyObjectByType<GameSession>();
            var surface = Object.FindAnyObjectByType<SurfaceView>();
            var (state, planet) = (session.State, session.Planet);
            int hub = Array.IndexOf(planet.plots, planet.DroneHub), cargo = Array.FindIndex(planet.units, u => u.type == UnitType.Cargo);
            var mk1 = planet.units[cargo].mk[0];
            state.plots[hub] = 1;

            yield return Hold(() => planet.DroneHub.position, () => AvatarOnSurface.At(state, planet) == hub, 5);
            yield return null; // меню увидело хаб
            var stored = (int[])state.storage.Clone();
            string name = Texts.UnitName(planet.units[cargo].id);
            yield return Click(Buttons().Single(b => b.name == "Build" && b.transform.parent.Find("Name").GetComponent<TMP_Text>().text.StartsWith(name)));
            Assert.AreEqual(cargo, state.assembly, "кнопка начала сборку, без закладки");
            foreach (var c in mk1.cost)
            {
                int r = Array.IndexOf(planet.resources, c.resource);
                Assert.AreEqual(stored[r] - c.amount, state.storage[r], c.resource.id);
            }

            float seconds = mk1.buildTime / Power.Of(state, planet).otherK;
            for (float t = 0; state.units.Count == 0; t += Frame, Assert.Less(t, seconds + 0.1f, "сборка"))
                yield return null;
            yield return null; // вид поставил дрона
            Assert.AreEqual(1, surface.GetComponentsInChildren<Transform>().Count(t => t.name.StartsWith(planet.units[cargo].prefab.name)), "дрон над базой");

            // Руда в клети внизу: лифт поднимает её ящиками, дрон возит на склад.
            int iron = Array.IndexOf(planet.resources, planet.depthLevels[0].ores.Single(o => o.block == Block.Iron).resource);
            int before = state.storage[iron];
            state.cage[iron] = 5;
            for (float t = 0; state.storage[iron] < before + 5; t += Frame, Assert.Less(t, 30, "руда из клети на складе"))
                yield return null;
            Assert.AreEqual(0, state.cage.Sum() + state.crates.Sum(), "клеть и ящики пусты");
        }

        // Нажатие мышью по кнопке интерфейса.
        IEnumerator Click(Button button)
        {
            Canvas.ForceUpdateCanvases(); // окно, открытое этим кадром, ещё не разложено
            var rect = (RectTransform)button.transform;
            Set(mouse.position, RectTransformUtility.WorldToScreenPoint(null, rect.TransformPoint(rect.rect.center)));
            yield return null;
            Press(mouse.leftButton);
            yield return null;
            Release(mouse.leftButton);
            yield return null;
        }

        static Button[] Buttons() => Object.FindObjectsByType<Button>(FindObjectsInactive.Exclude, FindObjectsSortMode.None);

        // Видимая кнопка по имени и родителю: панель вида показана, кнопка в ней.
        static Button UiButton(string parent, string name) => Buttons().Single(b => b.name == name && b.transform.parent.name == parent);

        // Держит левую кнопку на точке мира, пока не done; точка пересчитывается в экран каждый кадр — камера едет.
        IEnumerator Hold(Func<Vector3> world, Func<bool> done, float seconds)
        {
            Set(mouse.position, (Vector2)Camera.main.WorldToScreenPoint(world())); // нажатие над кнопкой прошлого клика аватар не ведёт
            Press(mouse.leftButton);
            for (float t = 0; !done(); t += Frame)
            {
                Assert.Less(t, seconds, "не дождался за отведённое время");
                Set(mouse.position, (Vector2)Camera.main.WorldToScreenPoint(world()));
                yield return null;
            }
            Release(mouse.leftButton);
        }

        static IEnumerator Transit(WorldTransition transition, GameState state, float budget)
        {
            float start = Time.time;
            int tick = state.tick;
            Assert.IsTrue(transition.Playing, "переход запустился сам");
            while (transition.Playing) yield return null;
            float seconds = Time.time - start;
            Assert.LessOrEqual(seconds, budget + Frame, "длительность (+ кадр, на котором тест увидел конец)");
            Assert.AreEqual(seconds / Simulation.Step, state.tick - tick, 1, "тики за переход");
        }

        // Полоса 2D смотрит вдоль z: перекрытие — пересечение по x, зазор не меньше gap (GDD §2).
        static void AssertSpaced(IEnumerable<Transform> buildings, float gap)
        {
            var spans = buildings.Select(b => (min: BoundsOf(b).min.x, max: BoundsOf(b).max.x, name: b.name))
                .OrderBy(s => s.min).ToArray();
            Assert.Greater(spans.Length, 1, "на полосе есть здания");
            for (int i = 1; i < spans.Length; i++)
                Assert.GreaterOrEqual(spans[i].min - spans[i - 1].max, gap - 1e-3f, $"{spans[i - 1].name} → {spans[i].name}");
        }

        // Кадр 2D (GDD §2): полоса базы — верхняя четверть, все здания целиком в кадре.
        static void AssertFramed(Camera camera, IEnumerable<Transform> buildings)
        {
            Assert.AreEqual(0.75f, camera.WorldToViewportPoint(Vector3.zero).y, 1e-3f, "линия земли");
            foreach (var b in buildings)
            {
                Assert.GreaterOrEqual(camera.WorldToViewportPoint(BoundsOf(b).min).x, 0, b.name);
                Assert.LessOrEqual(camera.WorldToViewportPoint(BoundsOf(b).max).x, 1, b.name);
                Assert.LessOrEqual(camera.WorldToViewportPoint(BoundsOf(b).max).y, 1 + 1e-3f, b.name);
            }
        }

        static Bounds BoundsOf(Transform building)
        {
            var renderers = building.GetComponentsInChildren<Renderer>();
            var bounds = renderers[0].bounds;
            foreach (var r in renderers) bounds.Encapsulate(r.bounds);
            return bounds;
        }
    }
}
