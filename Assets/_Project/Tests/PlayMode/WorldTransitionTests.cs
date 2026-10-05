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

        // Готово когда (M1): вниз ≤ 1.5 с, вверх ≤ 1.2 с, без потерянных тиков; в 2D здания не перекрываются.
        [UnityTest]
        public IEnumerator RoundTripFitsBudgetKeepsTicksAndSpacesBuildings()
        {
            yield return SceneManager.LoadSceneAsync("MarsBase");
            var session = Object.FindAnyObjectByType<GameSession>();
            var transition = Object.FindAnyObjectByType<WorldTransition>();

            yield return Run(transition, session, 1.5f);
            Assert.IsTrue(transition.Underground);
            AssertSpaced(Object.FindAnyObjectByType<SurfaceView>().Buildings, 1f);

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
            var spans = buildings.Select(b =>
            {
                var renderers = b.GetComponentsInChildren<Renderer>();
                var bounds = renderers[0].bounds;
                foreach (var r in renderers) bounds.Encapsulate(r.bounds);
                return (min: bounds.min.x, max: bounds.max.x, name: b.name);
            }).OrderBy(s => s.min).ToArray();
            Assert.Greater(spans.Length, 1, "на полосе есть здания");
            for (int i = 1; i < spans.Length; i++)
                Assert.GreaterOrEqual(spans[i].min - spans[i - 1].max, gap - 1e-3f, $"{spans[i - 1].name} → {spans[i].name}");
        }
    }
}
