using DeepFrontier.Core;
using UnityEngine;

namespace DeepFrontier.Game
{
    /// <summary>
    /// Точка входа (GDD §16): создаёт состояние и симуляцию, собирает виды обоих миров и переход
    /// между ними и каждый кадр отдаёт симуляции прошедшее время.
    /// </summary>
    public sealed class GameSession : MonoBehaviour
    {
        [SerializeField] PlanetDef planet;
        [SerializeField] SurfaceView surface;
        [SerializeField] MineView mine;
        [SerializeField] WorldTransition transition;

        GameState state;
        Simulation simulation;

        public GameState State => state;

        void Awake()
        {
            state = GameState.New(planet, System.Environment.TickCount);
            simulation = new Simulation(state);
            surface.Bind(state, planet);
            mine.Bind(state, planet);
            transition.Bind(surface, mine, planet.Lift.position);
        }

        void Update() => simulation.Advance(Time.deltaTime);
    }
}
