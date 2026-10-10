using System;
using System.Linq;
using DeepFrontier.Core;
using TMPro;
using UnityEngine;

namespace DeepFrontier.Game
{
    /// <summary>
    /// HUD поверх обоих миров (раскладка visual4): слева вверху таймер партии, справа вверху склад
    /// «ресурс / лимит», под ним энергия «выработка / потребление» (дефицит — цветом) и идущее исследование
    /// с процентом (GDD §12), слева внизу батарея и рюкзак аватара, над ними — пока аватар в клети или шахте —
    /// заполнение буфера грузовой клети (GDD §5). Строка меняется, только когда число.
    /// </summary>
    public sealed class HudView : MonoBehaviour
    {
        [SerializeField] TMP_Text clock;
        [SerializeField] TMP_Text storage;
        [SerializeField] TMP_Text avatar;
        [SerializeField] TMP_Text energy;
        [SerializeField] GameObject researchPanel; // скрыта, когда ничего не изучается
        [SerializeField] TMP_Text research;
        [SerializeField] GameObject cagePanel; // скрыта, пока аватар на базе
        [SerializeField] TMP_Text cage;
        [SerializeField] Color deficit = new(1, 0.55f, 0.2f); // выработки меньше потребления (GDD §4)

        GameState state;
        PlanetDef planet;
        int shownSeconds = -1, shownBattery = -1, shownLoad = -1, shownGeneration = -1, shownConsumption = -1, shownResearch = -2, shownPercent = -1, shownCage = -2;
        Color normal;
        int[] shownStorage = Array.Empty<int>();

        public void Bind(GameState state, PlanetDef planet)
        {
            this.state = state;
            this.planet = planet;
            normal = energy.color;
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

            var a = state.avatar;
            int battery = Mathf.CeilToInt(a.battery), load = 0;
            foreach (int n in a.backpack) load += n;
            if (battery != shownBattery || load != shownLoad)
            {
                (shownBattery, shownLoad) = (battery, load);
                avatar.text = $"{(string)Texts.Battery} {battery}\n{(string)Texts.Backpack} {load}/{state.Backpack(planet)}";
            }

            int buffer = (int)planet.Lift.building.Stat("buffer", state.Level(planet, planet.Lift));
            int used = a.place == Place.Surface ? -1 : buffer - state.CageFree(planet);
            if (used != shownCage)
            {
                shownCage = used;
                cagePanel.SetActive(used >= 0);
                if (used >= 0) cage.text = $"{(string)Texts.Cage} {used}/{buffer}";
            }

            var power = Power.Of(state, planet);
            int generation = Mathf.RoundToInt(power.generation), consumption = Mathf.RoundToInt(power.consumption);
            if (generation != shownGeneration || consumption != shownConsumption)
            {
                (shownGeneration, shownConsumption) = (generation, consumption);
                energy.text = $"{(string)Texts.Energy} {generation}/{consumption}";
                energy.color = power.consumption > power.generation ? deficit : normal;
            }

            int percent = state.research < 0 ? 0 : (int)(100 * state.researchDone / planet.techs[state.research].time);
            if (state.research != shownResearch || percent != shownPercent)
            {
                (shownResearch, shownPercent) = (state.research, percent);
                researchPanel.SetActive(state.research >= 0);
                if (state.research >= 0)
                    research.text = $"{(string)Texts.TechName(planet.techs[state.research].id)} {string.Format(Texts.Percent, percent)}";
            }

            if (!state.storage.AsSpan().SequenceEqual(shownStorage)) // без аллокаций каждый кадр
            {
                shownStorage = (int[])state.storage.Clone();
                var plot = planet.Storage;
                int capacity = (int)plot.building.Stat("capacity", state.Level(planet, plot));
                storage.text = string.Join("   ", planet.resources // запас больше нуля или стартовый
                    .Select((r, i) => (r, i)).Where(x => shownStorage[x.i] > 0 || x.r.start > 0)
                    .Select(x => $"{(string)Texts.Resource(x.r.id)} {shownStorage[x.i]}/{capacity}"));
            }
        }
    }
}
