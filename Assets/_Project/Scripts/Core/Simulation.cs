namespace DeepFrontier.Core
{
    /// <summary>Тикает правила партии фиксированным шагом (GDD §16): тик не зависит от кадра и вида.</summary>
    public sealed class Simulation
    {
        public const int Rate = 50; // тиков в секунду
        public const float Step = 1f / Rate;

        /// <summary>Ввод на следующие тики в координатах мира, где аватар; кладёт точка входа.</summary>
        public AvatarIntent intent;

        public readonly Construction construction;
        public readonly Hub hub;
        public readonly Smelting smelting;
        public readonly Research research;
        public readonly Metrics metrics;

        readonly GameState state;
        readonly AvatarOnSurface onSurface;
        readonly AvatarInCage inCage;
        readonly AvatarInMine inMine;
        readonly Miners miners;
        readonly LiftCargo liftCargo;
        readonly CargoDrones cargoDrones;
        double pending;

        public Simulation(GameState state, PlanetDef planet)
        {
            this.state = state;
            onSurface = new AvatarOnSurface(state, planet);
            inCage = new AvatarInCage(state, planet);
            inMine = new AvatarInMine(state, planet);
            construction = new Construction(state, planet);
            hub = new Hub(state, planet);
            miners = new Miners(state, planet);
            liftCargo = new LiftCargo(state, planet);
            smelting = new Smelting(state, planet);
            cargoDrones = new CargoDrones(state, planet, smelting);
            research = new Research(state, planet);
            metrics = new Metrics(state, planet);
        }

        /// <summary>Прогоняет все целые тики, накопившиеся за dt; остаток уходит в следующий вызов.</summary>
        public void Advance(float dt)
        {
            pending += dt;
            while (pending >= Step)
            {
                pending -= Step;
                Tick();
            }
        }

        // Порядок систем правил — здесь и только здесь.
        void Tick()
        {
            state.tick++;
            var place = state.avatar.place;
            switch (place)
            {
                case Place.Surface: onSurface.Tick(intent); break;
                case Place.Cage: inCage.Tick(intent); break;
                case Place.Mine: inMine.Tick(intent); break;
            }
            if (state.avatar.place != place) intent = default; // курсор был в координатах прежнего мира
            construction.Tick();
            hub.Tick();
            miners.Tick();
            liftCargo.Tick();
            cargoDrones.Tick();
            smelting.Tick();
            research.Tick();
            metrics.Tick();
        }
    }
}
