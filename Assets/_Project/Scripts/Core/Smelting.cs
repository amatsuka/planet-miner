using System;

namespace DeepFrontier.Core
{
    /// <summary>
    /// Плавильня (GDD §3): работают первые линии по её уровню; линия с рудой на партию и местом
    /// в выходе плавит со скоростью уровня × K остальных потребителей (GDD §4), выход полон — стоит.
    /// Руду и продукт возит аватар: кнопка у склада набирает руду назначенных рецептов, упёрся
    /// в плавильню — сдал руду до места во входах, забрал продукт до места в рюкзаке. Рецепт линии —
    /// переключателем в меню плавильни; руда и продукт прежнего рецепта сгорают.
    /// </summary>
    public sealed class Smelting
    {
        readonly GameState state;
        readonly PlanetDef planet;
        readonly int smelter, storage; // участки
        readonly int[] room; // место во входах по ресурсам — без аллокаций, меню спрашивает каждый кадр

        public Smelting(GameState state, PlanetDef planet)
        {
            this.state = state;
            this.planet = planet;
            smelter = Array.IndexOf(planet.plots, planet.Smelter);
            storage = Array.IndexOf(planet.plots, planet.Storage);
            room = new int[planet.resources.Length];
        }

        /// <summary>Сколько линий работает: по уровню плавильни, нет её — ни одной.</summary>
        public int Working => Level == 0 ? 0 : (int)Stat("lines");

        public void Tick()
        {
            if (Level == 0) return;
            float step = Stat("speed") * Power.Of(state, planet).otherK * Simulation.Step;
            int output = (int)Stat("outputBuffer");
            for (int i = 0; i < Working; i++)
            {
                ref var line = ref state.lines[i];
                var recipe = planet.recipes[line.recipe];
                if (line.input < recipe.input.amount || line.output + recipe.output.amount > output) continue;
                if ((line.progress += step) < recipe.time) continue;
                line.progress -= recipe.time;
                line.input -= recipe.input.amount;
                line.output += recipe.output.amount;
            }
            if (AvatarOnSurface.At(state, planet) == smelter) Exchange();
        }

        /// <summary>
        /// Кнопка у склада: рюкзак набирает руду назначенных рецептов — сколько примут входы сверх
        /// уже несомой, сколько есть и сколько влезет. Взять нечего или аватар не у склада — false.
        /// </summary>
        public bool Fetch() => Take(true) > 0;

        /// <summary>Сколько руды взяла бы кнопка у склада сейчас; 0 — брать нечего (меню).</summary>
        public int Fetchable => Take(false);

        int Take(bool apply)
        {
            if (AvatarOnSurface.At(state, planet) != storage) return 0;
            var backpack = state.avatar.backpack;
            Array.Clear(room, 0, room.Length);
            for (int i = 0; i < Working; i++)
                room[Resource(state.lines[i].recipe, true)] += Room(i);
            int taken = 0, free = state.Free(planet);
            for (int r = 0; r < room.Length; r++)
            {
                int take = Math.Min(Math.Min(room[r] - backpack[r], state.storage[r]), free - taken);
                if (take <= 0) continue;
                taken += take;
                if (!apply) continue;
                backpack[r] += take;
                state.storage[r] -= take;
            }
            if (apply) state.avatar.fetched |= taken > 0;
            return taken;
        }

        /// <summary>Переключатель в меню плавильни. Аватар не у неё, линия не работает или рецепт тот же — false.</summary>
        public bool Assign(int line, int recipe)
        {
            if (AvatarOnSurface.At(state, planet) != smelter || line >= Working || state.lines[line].recipe == recipe)
                return false;
            state.lines[line] = new Line { recipe = recipe };
            return true;
        }

        void Exchange()
        {
            var backpack = state.avatar.backpack;
            int input = (int)Stat("inputBuffer");
            for (int i = 0; i < Working; i++)
            {
                ref var line = ref state.lines[i];
                int r = Resource(line.recipe, true), put = Math.Min(backpack[r], input - line.input);
                backpack[r] -= put;
                line.input += put;
            }
            for (int i = 0; i < Working; i++)
            {
                ref var line = ref state.lines[i];
                int take = Math.Min(line.output, state.Free(planet));
                backpack[Resource(line.recipe, false)] += take;
                line.output -= take;
            }
        }

        /// <summary>Сколько руды ещё примет вход линии.</summary>
        public int Room(int line) => (int)Stat("inputBuffer") - state.lines[line].input;

        int Level => state.plots[smelter];

        float Stat(string stat) => planet.Smelter.building.Stat(stat, Level);

        /// <summary>Ресурс рецепта: руда входа или продукт выхода.</summary>
        public int Resource(int recipe, bool input) =>
            Array.IndexOf(planet.resources, input ? planet.recipes[recipe].input.resource : planet.recipes[recipe].output.resource);
    }
}
