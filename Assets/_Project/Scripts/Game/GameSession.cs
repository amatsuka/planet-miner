using DeepFrontier.Core;
using UnityEngine;

namespace DeepFrontier.Game
{
    /// <summary>
    /// Точка входа (GDD §16): создаёт состояние и симуляцию, собирает виды обоих миров
    /// и каждый кадр отдаёт симуляции прошедшее время.
    /// </summary>
    public sealed class GameSession : MonoBehaviour
    {
        [SerializeField] PlanetDef planet;
        [SerializeField] SurfaceView surface;
        [SerializeField] MineView mine;

        GameState state;
        Simulation simulation;

        void Awake()
        {
            state = GameState.New(planet, System.Environment.TickCount);
            simulation = new Simulation(state);
            surface.Bind(state, planet);
            mine.Bind(state, planet);
        }

        void Update() => simulation.Advance(Time.deltaTime);
    }
}
