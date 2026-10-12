using System;
using DeepFrontier.Core;
using UnityEngine;
using UnityEngine.InputSystem;

namespace DeepFrontier.Game
{
    /// <summary>
    /// Отладочное меню — в редакторе и Development Build, кнопка DEBUG слева под таймером: склад до капы,
    /// здание на уровень, довести таймеры, изучить всё, скорость симуляции. Меняет только состояние,
    /// дальше — тики правил: уровень здания и ствол лифта доводит Construction. IMGUI без сцены;
    /// подписи латиницей и мимо Texts — это не строки игрока, а у IMGUI в вебе нет кириллицы.
    /// </summary>
    public sealed class DebugMenu : MonoBehaviour
    {
        static readonly float[] Speeds = { 1, 4, 16 };

        GameState state;
        PlanetDef planet;
        bool open;
        Vector2 scroll;

        /// <summary>Множитель шага симуляции; Time.timeScale не трогаем — у него один владелец.</summary>
        public float Speed { get; private set; } = 1;

        public void Bind(GameState state, PlanetDef planet)
        {
            this.state = state;
            this.planet = planet;
        }

        /// <summary>Указатель над меню — аватар его не слушает (EventSystem про IMGUI не знает).</summary>
        public bool Holds
        {
            get
            {
                if (Pointer.current is not { } pointer) return false;
                var p = pointer.position.ReadValue();
                var gui = new Vector2(p.x, Screen.height - p.y) / Scale;
                return Toggle.Contains(gui) || open && Window.Contains(gui);
            }
        }

        // IMGUI рисуется в координатах экрана высотой не больше 720: на крупном экране — крупнее.
        static float Scale => Mathf.Max(1, Screen.height / 720f);
        static Rect Toggle => new(8, 48, 80, 26);
        static Rect Window => new(8, 78, 320, Screen.height / Scale - 190); // над батареей и рюкзаком HUD

        void OnGUI()
        {
            if (state == null) return; // собрано только в Bind
            GUI.matrix = Matrix4x4.Scale(Vector3.one * Scale);
            if (GUI.Button(Toggle, "DEBUG")) open = !open;
            if (!open) return;

            GUILayout.BeginArea(Window, GUI.skin.box);
            GUILayout.BeginHorizontal();
            GUILayout.Label("Speed");
            foreach (float s in Speeds)
                if (GUILayout.Toggle(Speed == s, $"x{s}", GUI.skin.button)) Speed = s;
            GUILayout.EndHorizontal();
            if (GUILayout.Button("Fill storage to capacity")) FillStorage();
            if (GUILayout.Button("Finish timers: build, research, hub")) FinishTimers();
            if (GUILayout.Button("Research all techs")) ResearchAll();

            scroll = GUILayout.BeginScrollView(scroll);
            for (int i = 0; i < planet.plots.Length; i++)
            {
                GUILayout.BeginHorizontal();
                GUILayout.Label($"{i} {planet.plots[i].building.id}  L{state.plots[i]}{(state.build[i] > 0 ? " +building" : "")}");
                GUI.enabled = CanRaise(i);
                if (GUILayout.Button("+1", GUILayout.Width(44))) state.build[i] = 1; // стройка дойдёт следующим тиком
                GUI.enabled = true;
                GUILayout.EndHorizontal();
            }
            GUILayout.EndScrollView();
            GUILayout.EndArea();
        }

        void FillStorage()
        {
            int capacity = (int)planet.Storage.building.Stat("capacity", state.Level(planet, planet.Storage));
            for (int r = 0; r < state.storage.Length; r++) state.storage[r] = Math.Max(state.storage[r], capacity);
        }

        void FinishTimers()
        {
            for (int i = 0; i < state.build.Length; i++)
                if (state.build[i] > 0) state.build[i] = 1;
            if (state.research >= 0) state.researchDone = planet.techs[state.research].time;
            if (state.assembly >= 0) state.assemblyDone = planet.units[state.assembly].mk[state.assemblyMk - 1].buildTime;
        }

        void ResearchAll()
        {
            Array.Fill(state.researched, true);
            (state.research, state.researchDone) = (-1, 0);
        }

        // Идущая стройка доводится всегда; новый уровень — если он есть, а у лифта — если ствол влезет в сетку
        // шахты: L3 в данных нет до M8, DigShaft упал бы за её краем.
        bool CanRaise(int i)
        {
            if (state.build[i] > 0) return true;
            var p = planet.plots[i];
            int next = state.plots[i] + 1;
            return next <= p.building.levels.Length
                   && (p != planet.Lift || p.building.Stat("depth", next) <= state.mine.GetLength(1));
        }
    }
}
