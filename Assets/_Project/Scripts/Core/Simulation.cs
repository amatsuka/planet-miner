namespace DeepFrontier.Core
{
    /// <summary>Тикает правила партии фиксированным шагом (GDD §16): тик не зависит от кадра и вида.</summary>
    public sealed class Simulation
    {
        public const int Rate = 50; // тиков в секунду
        public const float Step = 1f / Rate;

        readonly GameState state;
        double pending;

        public Simulation(GameState state) => this.state = state;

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
        }
    }
}
