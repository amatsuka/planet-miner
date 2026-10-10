using System.Linq;
using DeepFrontier.Core;
using TMPro;
using UnityEngine;
using UnityEngine.UI;
using Refusal = DeepFrontier.Core.Research.Refusal;

namespace DeepFrontier.Game
{
    /// <summary>
    /// Дерево технологий (GDD §12): у построенной лаборатории над меню стройки — кнопка «Технологии», она
    /// открывает окно поверх игры без паузы. В окне три колонки-ветки, в колонке карточки по тирам: имя
    /// и состояние — изучено, доступно (тир и требования открыты), закрыто, у изучаемой — процент и полоса.
    /// Нажатая карточка выбрана: внизу её эффект, цена, время на скорости лаборатории и кнопка старта,
    /// нельзя — на кнопке причина. Окно закрывается крестом и само, когда аватар отошёл от лаборатории.
    /// </summary>
    public sealed class TechTreeView : MonoBehaviour
    {
        [SerializeField] GameObject labPanel;
        [SerializeField] Button open;
        [SerializeField] GameObject window;
        [SerializeField] Button close;
        [SerializeField] RectTransform[] branches; // колонки по Branch: Header и карточки под ним
        [SerializeField] Button cardTemplate;      // Name, Status, Fill
        [SerializeField] TMP_Text title, effect, cost;
        [SerializeField] Button start;
        [SerializeField] TMP_Text startLabel;
        [SerializeField] RectTransform startFill; // ход изучаемой выбранной
        [SerializeField] Color done = new(0.14f, 0.36f, 0.32f), available = new(0.29f, 0.43f, 0.62f), closed = new(0.1f, 0.14f, 0.22f);

        GameState state;
        PlanetDef planet;
        Research research;
        int lab, selected;
        Card[] cards;
        (int selected, Refusal refusal, int percent, int seconds) shownDetail = (-1, 0, 0, 0);

        sealed class Card
        {
            public Image image;
            public TMP_Text status;
            public RectTransform fill;
            public Outline outline;
            public (Refusal refusal, int percent, bool selected) shown = ((Refusal)(-1), 0, false);
        }

        public void Bind(GameState state, PlanetDef planet, Research research)
        {
            this.state = state;
            this.planet = planet;
            this.research = research;
            lab = System.Array.IndexOf(planet.plots, planet.Lab);
            open.onClick.AddListener(() =>
            {
                window.SetActive(true);
                if (state.research >= 0) selected = state.research; // открылось на изучаемой
            });
            close.onClick.AddListener(() => window.SetActive(false));
            start.onClick.AddListener(() => research.Start(selected));
            open.GetComponentInChildren<TMP_Text>().text = Texts.Techs;
            close.GetComponentInChildren<TMP_Text>().text = Texts.Close;

            cards = new Card[planet.techs.Length];
            for (int b = 0; b < branches.Length; b++)
                branches[b].Find("Header").GetComponent<TMP_Text>().text = Texts.BranchName((Branch)b);
            foreach (int i in Enumerable.Range(0, planet.techs.Length).OrderBy(i => planet.techs[i].tier))
            {
                var t = planet.techs[i];
                var button = Instantiate(cardTemplate, branches[(int)t.branch]);
                int tech = i;
                button.onClick.AddListener(() => selected = tech);
                button.transform.Find("Name").GetComponent<TMP_Text>().text = Texts.TechName(t.id);
                cards[i] = new Card
                {
                    image = button.GetComponent<Image>(),
                    status = button.transform.Find("Status").GetComponent<TMP_Text>(),
                    fill = (RectTransform)button.transform.Find("Fill"),
                    outline = button.GetComponent<Outline>(),
                };
            }
            cardTemplate.gameObject.SetActive(false);
            window.SetActive(false);
        }

        void Update()
        {
            if (state == null) return; // вью живёт со сцены, собрано только в Bind

            bool atLab = AvatarOnSurface.At(state, planet) == lab && state.plots[lab] > 0;
            labPanel.SetActive(atLab);
            if (!atLab) window.SetActive(false);
            if (!window.activeSelf) return;

            for (int i = 0; i < cards.Length; i++) Show(i);
            Detail();
        }

        void Show(int i)
        {
            var card = cards[i];
            var refusal = research.Check(i);
            int percent = Percent(i);
            card.fill.anchorMax = new Vector2(state.research == i ? state.researchDone / planet.techs[i].time : 0, 1);
            if ((refusal, percent, selected == i) == card.shown) return;
            card.shown = (refusal, percent, selected == i);

            card.outline.enabled = selected == i;
            bool reachable = refusal is Refusal.None or Refusal.Busy or Refusal.Cost; // тир и требования открыты
            card.image.color = refusal == Refusal.Done ? done : reachable ? available : closed;
            card.status.text = refusal == Refusal.Done ? Texts.Researched
                : state.research == i ? string.Format(Texts.Percent, percent)
                : reachable ? Texts.Open : (string)Texts.Closed;
        }

        void Detail()
        {
            var t = planet.techs[selected];
            var refusal = research.Check(selected);
            int percent = Percent(selected), seconds = Mathf.CeilToInt(research.Seconds(selected));
            startFill.anchorMax = new Vector2(state.research == selected ? state.researchDone / t.time : 0, 1);
            if ((selected, refusal, percent, seconds) == shownDetail) return;
            shownDetail = (selected, refusal, percent, seconds);

            title.text = $"{(string)Texts.TechName(t.id)}  T{t.tier}";
            effect.text = Texts.TechEffect(t);
            cost.text = string.Join("  ", t.cost.Select(c => $"{c.amount} {(string)Texts.Resource(c.resource.id)}"))
                + $"    {string.Format(Texts.Seconds, seconds)}";
            startLabel.text = refusal switch
            {
                Refusal.None => Texts.Research,
                Refusal.Done => Texts.Researched,
                Refusal.Lab => string.Format(Texts.NeedLab, research.LabFor(t.tier)),
                Refusal.Tier => string.Format(Texts.NeedTier, planet.techGate, t.tier - 1),
                Refusal.Requires => string.Format(Texts.NeedTech,
                    string.Join(", ", t.requires.Select(r => (string)Texts.TechName(r.id)))),
                Refusal.Busy when state.research == selected => string.Format(Texts.Researching, percent),
                Refusal.Busy => Texts.ResearchBusy,
                _ => (string)Texts.NoResources,
            };
            start.interactable = refusal == Refusal.None;
        }

        int Percent(int tech) => state.research == tech ? (int)(100 * state.researchDone / planet.techs[tech].time) : 0;
    }
}
