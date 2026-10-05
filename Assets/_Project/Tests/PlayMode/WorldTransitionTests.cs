using System.Collections;
using System.Collections.Generic;
using System.Linq;
using DeepFrontier.Core;
using DeepFrontier.Game;
using NUnit.Framework;
using UnityEngine;
using UnityEngine.SceneManagement;
using UnityEngine.TestTools;

namespace DeepFrontier.Tests
{
    public class WorldTransitionTests
    {
        const float Frame = 1f / 60;

        [SetUp] public void FixFrame() => Time.captureDeltaTime = Frame; // прогон не зависит от темпа редактора
        [TearDown] public void FreeFrame() => Time.captureDeltaTime = 0;

        // Готово когда (M1): вниз ≤ 1.5 с, вверх ≤ 1.2 с, без потерянных тиков; в 2D здания не перекрываются
        // и все влезают в кадр.
        [UnityTest]
        public IEnumerator RoundTripFitsBudgetKeepsTicksAndSpacesBuildings()
        {
            yield return SceneManager.LoadSceneAsync("MarsBase");
            var session = Object.FindAnyObjectByType<GameSession>();
            var transition = Object.FindAnyObjectByType<WorldTransition>();

            yield return Run(transition, session, 1.5f);
            Assert.IsTrue(transition.Underground);
            var surface = Object.FindAnyObjectByType<SurfaceView>();
            AssertSpaced(surface.Buildings, surface.transform.localScale.x); // 1 м в масштабе базы
            AssertFramed(Camera.main, surface.Buildings);

            yield return Run(transition, session, 1.2f);
            Assert.IsFalse(transition.Underground);
        }

        static IEnumerator Run(WorldTransition transition, GameSession session, float budget)
        {
            float start = Time.time;
            int tick = session.State.tick;
            transition.Toggle();
            while (transition.Playing) yield return null;
            float seconds = Time.time - start;
            Assert.LessOrEqual(seconds, budget + Frame, "длительность (+ кадр, на котором тест увидел конец)");
            Assert.AreEqual(seconds / Simulation.Step, session.State.tick - tick, 1, "тики за переход");
        }

        // Полоса 2D смотрит вдоль z: перекрытие — пересечение по x, зазор не меньше gap (GDD §2).
        static void AssertSpaced(IReadOnlyList<Transform> buildings, float gap)
        {
            var spans = buildings.Select(b => (min: BoundsOf(b).min.x, max: BoundsOf(b).max.x, name: b.name))
                .OrderBy(s => s.min).ToArray();
            Assert.Greater(spans.Length, 1, "на полосе есть здания");
            for (int i = 1; i < spans.Length; i++)
                Assert.GreaterOrEqual(spans[i].min - spans[i - 1].max, gap - 1e-3f, $"{spans[i - 1].name} → {spans[i].name}");
        }

        // Кадр 2D (GDD §2): полоса базы — верхняя четверть, все здания целиком по ширине.
        static void AssertFramed(Camera camera, IReadOnlyList<Transform> buildings)
        {
            Assert.AreEqual(0.75f, camera.WorldToViewportPoint(Vector3.zero).y, 1e-3f, "линия земли");
            foreach (var b in buildings)
            {
                Assert.GreaterOrEqual(camera.WorldToViewportPoint(BoundsOf(b).min).x, 0, b.name);
                Assert.LessOrEqual(camera.WorldToViewportPoint(BoundsOf(b).max).x, 1, b.name);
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
