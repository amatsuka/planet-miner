using DeepFrontier.Core;
using UnityEngine;

namespace DeepFrontier.Game
{
    /// <summary>
    /// Точка входа (GDD §16): создаёт состояние и симуляцию, собирает виды обоих миров, аватар,
    /// переход между ними, HUD, меню стройки, плавильни и хаба, дерево технологий. Каждый кадр: ввод → тики симуляции → переход в мир аватара →
    /// виды базы и аватара. Идёт после EventSystem: ввод уже знает, над интерфейсом ли указатель.
    /// </summary>
    [DefaultExecutionOrder(1)]
    public sealed class GameSession : MonoBehaviour
    {
        [SerializeField] PlanetDef planet;
        [SerializeField] SurfaceView surface;
        [SerializeField] MineView mine;
        [SerializeField] AvatarView avatar;
        [SerializeField] WorldTransition transition;
        [SerializeField] HudView hud;
        [SerializeField] BuildMenuView menu;
        [SerializeField] SmelterMenuView smelter;
        [SerializeField] HubMenuView hub;
        [SerializeField] TechTreeView tree;

        GameState state;
        Simulation simulation;
        AvatarInput input;

        public GameState State => state;
        public PlanetDef Planet => planet;

        void Awake()
        {
            state = GameState.New(planet, System.Environment.TickCount);
            simulation = new Simulation(state, planet);
            simulation.metrics.Logged += Debug.Log;
            surface.Bind(state, planet);
            mine.Bind(state, planet);
            avatar.Bind(state, planet, mine, transition);
            transition.Bind(surface, mine, avatar, planet.Lift.position);
            hud.Bind(state, planet);
            menu.Bind(state, planet, simulation.construction);
            smelter.Bind(state, planet, simulation.smelting);
            hub.Bind(state, planet, simulation.hub);
            tree.Bind(state, planet, simulation.research);
            input = new AvatarInput(Camera.main, state, mine, avatar);
        }

        void Update()
        {
            simulation.intent = transition.Playing ? default : input.Read(); // управление заблокировано на время перехода (GDD §2)
            simulation.Advance(Time.deltaTime);
            transition.Go(state.avatar.place != Place.Surface);
            surface.Sync();
            avatar.Sync();
        }
    }
}
