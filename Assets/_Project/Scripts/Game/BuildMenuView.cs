using System.Linq;
using DeepFrontier.Core;
using TMPro;
using UnityEngine;
using UnityEngine.UI;
using Refusal = DeepFrontier.Core.Construction.Refusal;

namespace DeepFrontier.Game
{
    /// <summary>
    /// Меню стройки внизу экрана (GDD §5): открыто, пока аватар у участка, — здание, уровень, цена, время,
    /// энергия и кнопка. Кнопка начинает закладку; нельзя — на кнопке причина, во время закладки — её ход
    /// полосой. Строки меняются, только когда меняется показанное.
    /// </summary>
    public sealed class BuildMenuView : MonoBehaviour
    {
        [SerializeField] GameObject panel;
        [SerializeField] TMP_Text title;
        [SerializeField] TMP_Text details;
        [SerializeField] Button button;
        [SerializeField] TMP_Text label;
        [SerializeField] RectTransform fill; // ход закладки по кнопке

        GameState state;
        PlanetDef planet;
        Construction construction;
        int plot = -1;
        (int plot, int level, Refusal refusal, int seconds) shown = (-1, 0, 0, 0);

        public void Bind(GameState state, PlanetDef planet, Construction construction)
        {
            this.state = state;
            this.planet = planet;
            this.construction = construction;
            button.onClick.AddListener(() => construction.Lay(plot));
        }

        void Update()
        {
            if (state == null) return; // вью живёт со сцены, собрано только в Bind

            plot = AvatarOnSurface.At(state, planet);
            panel.SetActive(plot >= 0);
            if (plot < 0)
            {
                shown.plot = -1;
                return;
            }

            bool laying = state.laying == plot;
            fill.anchorMax = new Vector2(laying ? state.layTicks / (planet.layTime * Simulation.Rate) : 0, 1);

            var refusal = construction.Check(plot);
            int level = state.plots[plot], seconds = Mathf.CeilToInt(state.build[plot] / (float)Simulation.Rate);
            if ((plot, level, refusal, seconds) == shown) return;
            shown = (plot, level, refusal, seconds);

            var p = planet.plots[plot];
            bool max = refusal == Refusal.MaxLevel;
            title.text = $"{(string)Texts.BuildingName(p.building.id)}, {string.Format(Texts.Level, max ? level : level + 1)}";
            details.text = max ? "" : Details(p.building.levels[level]);
            label.text = refusal switch
            {
                Refusal.None => level == 0 ? Texts.Build : Texts.Upgrade,
                Refusal.Locked => string.Format(Texts.Locked, p.unlock),
                Refusal.MaxLevel => Texts.MaxLevel,
                Refusal.CommandCenter => string.Format(Texts.NeedCommandCenter, level + 1),
                Refusal.Building => laying ? Texts.Laying : string.Format(Texts.Building, seconds),
                Refusal.Queue => Texts.QueueFull,
                _ => (string)Texts.NoResources,
            };
            button.interactable = refusal == Refusal.None;
        }

        static string Details(BuildingLevel level) =>
            string.Join("  ", level.cost.Select(c => $"{c.amount} {(string)Texts.Resource(c.resource.id)}"))
            + $"    {string.Format(Texts.Seconds, level.buildTime)}    {(string)Texts.Energy} {level.power:+0;-0;0}";
    }
}
