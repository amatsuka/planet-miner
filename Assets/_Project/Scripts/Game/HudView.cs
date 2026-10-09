using System;
using System.Linq;
using DeepFrontier.Core;
using TMPro;
using UnityEngine;

namespace DeepFrontier.Game
{
    /// <summary>
    /// HUD поверх обоих миров (раскладка visual4): слева вверху таймер партии, справа вверху склад
    /// «ресурс / лимит», слева внизу батарея и рюкзак аватара. Строка меняется, только когда число.
    /// </summary>
    public sealed class HudView : MonoBehaviour
    {
        [SerializeField] TMP_Text clock;
        [SerializeField] TMP_Text storage;
        [SerializeField] TMP_Text avatar;

        GameState state;
        PlanetDef planet;
        int shownSeconds = -1, shownBattery = -1, shownLoad = -1;
        int[] shownStorage = Array.Empty<int>();

        public void Bind(GameState state, PlanetDef planet)
        {
            this.state = state;
            this.planet = planet;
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
                avatar.text = $"{(string)Texts.Battery} {battery}\n{(string)Texts.Backpack} {load}/{planet.avatar.backpack}";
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
