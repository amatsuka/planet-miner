using DeepFrontier.Core;
using TMPro;
using UnityEngine;
using UnityEngine.UI;

namespace DeepFrontier.Game
{
    /// <summary>
    /// HUD поверх обоих миров: таймер партии из состояния и кнопка перехода «Вниз / Наверх»
    /// (с M2 вниз уводит аватар на платформе лифта).
    /// </summary>
    public sealed class HudView : MonoBehaviour
    {
        [SerializeField] TMP_Text clock;
        [SerializeField] Button travel;
        [SerializeField] TMP_Text travelLabel;

        GameState state;
        WorldTransition transition;
        int shownSeconds = -1;

        public void Bind(GameState state, WorldTransition transition)
        {
            this.state = state;
            this.transition = transition;
            travel.onClick.AddListener(transition.Toggle);
        }

        void Update()
        {
            if (state == null) return; // вью живёт со сцены, собрано только в Bind

            int seconds = state.tick / Simulation.Rate;
            if (seconds != shownSeconds) // строка — раз в секунду, а не каждый кадр
            {
                shownSeconds = seconds;
                clock.text = $"{seconds / 60:00}:{seconds % 60:00}";
            }
            travel.interactable = !transition.Playing; // управление заблокировано на время перехода (GDD §2)
            travelLabel.text = transition.Underground ? Texts.Up : Texts.Down;
        }
    }
}
