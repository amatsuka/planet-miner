using DeepFrontier.Core;
using UnityEngine;

namespace DeepFrontier.Game
{
    /// <summary>
    /// Точка входа (GDD §16): создаёт состояние и симуляцию, собирает виды обоих миров, аватар,
    /// переход между ними и HUD. Каждый кадр: ввод → тики симуляции → переход в мир аватара → вид аватара.
    /// </summary>
    public sealed class GameSession : MonoBehaviour
    {
        [SerializeField] PlanetDef planet;
        [SerializeField] SurfaceView surface;
        [SerializeField] MineView mine;
        [SerializeField] AvatarView avatar;
        [SerializeField] WorldTransition transition;
        [SerializeField] HudView hud;

        GameState state;
        Simulation simulation;
        AvatarInput input;

        public GameState State => state;
        public PlanetDef Planet => planet;

        void Awake()
        {
            state = GameState.New(planet, System.Environment.TickCount);
            simulation = new Simulation(state, planet);
            surface.Bind(state, planet);
            mine.Bind(state, planet);
            avatar.Bind(state, planet, mine, transition);
            transition.Bind(surface, mine, avatar, planet.Lift.position);
            hud.Bind(state, planet);
            input = new AvatarInput(Camera.main, state, mine, avatar);
        }

        void Update()
        {
            simulation.intent = transition.Playing ? default : input.Read(); // управление заблокировано на время перехода (GDD §2)
            simulation.Advance(Time.deltaTime);
            transition.Go(state.avatar.place != Place.Surface);
            avatar.Sync();
        }
    }
}
