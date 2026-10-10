using System;
using System.Collections.Generic;
using System.Linq;
using DeepFrontier.Core;
using TMPro;
using UnityEngine;
using UnityEngine.UI;
using Refusal = DeepFrontier.Core.Hub.Refusal;
using Text = DeepFrontier.Core.Text;

namespace DeepFrontier.Game
{
    /// <summary>
    /// Меню Дрон-хаба над меню стройки (GDD §6, решение 10.10.2026): пока аватар у построенного хаба — идущая
    /// сборка с процентом; строка на тип юнита: «название занято/лимит», «Собрать Mk N» (N — потолок хаба)
    /// и «Улучшить до Mk N» первого юнита типа ниже N, с ценой и временем или причиной отказа; строка
    /// на каждого шахтёра: модель и переключатели уровня и руды (нажатие — следующий подходящий).
    /// </summary>
    public sealed class HubMenuView : MonoBehaviour
    {
        [SerializeField] GameObject panel;
        [SerializeField] TMP_Text status;          // идущая сборка; нет — скрыта
        [SerializeField] RectTransform typeTemplate;  // Name, Build, Upgrade
        [SerializeField] RectTransform minerTemplate; // Name, Level, Ore

        sealed class Row
        {
            public GameObject root;
            public TMP_Text name, leftLabel, rightLabel;
            public Button left, right;
        }

        GameState state;
        PlanetDef planet;
        Hub hub;
        int plot;
        Row[] types;
        readonly List<Row> miners = new();
        readonly List<int> minerUnits = new(); // строка шахтёра → индекс в state.units
        int shown;

        public void Bind(GameState state, PlanetDef planet, Hub hub)
        {
            this.state = state;
            this.planet = planet;
            this.hub = hub;
            plot = Array.IndexOf(planet.plots, planet.DroneHub);
            types = new Row[planet.units.Length];
            for (int i = 0; i < types.Length; i++)
            {
                int def = i;
                types[i] = Spawn(typeTemplate, "Build", "Upgrade");
                types[i].left.onClick.AddListener(() => hub.Build(def, hub.Mk));
                types[i].right.onClick.AddListener(() => hub.Upgrade(Upgradable(def), hub.Mk));
            }
            typeTemplate.gameObject.SetActive(false);
            minerTemplate.gameObject.SetActive(false);
        }

        void Update()
        {
            if (state == null) return; // вью живёт со сцены, собрано только в Bind

            panel.SetActive(AvatarOnSurface.At(state, planet) == plot && state.plots[plot] > 0);
            if (!panel.activeSelf) return;

            minerUnits.Clear();
            for (int i = 0; i < state.units.Count; i++)
                if (planet.units[state.units[i].def].type == UnitType.Miner) minerUnits.Add(i);
            int percent = state.assembly < 0 ? 0 : (int)(100 * state.assemblyDone / planet.units[state.assembly].mk[state.assemblyMk - 1].buildTime);

            // Строки — только когда сменилось показанное: цена зависит от склада, отказ — от сборки и слотов.
            var key = new HashCode();
            key.Add(hub.Mk);
            key.Add(state.assembly);
            key.Add(state.assemblyMk);
            key.Add(percent);
            for (int def = 0; def < types.Length; def++)
            {
                int unit = Upgradable(def);
                key.Add(hub.Check(def, hub.Mk));
                key.Add(unit);
                key.Add(unit < 0 ? Refusal.Mk : hub.Check(def, hub.Mk, unit));
                key.Add(hub.Count(planet.units[def].type));
            }
            foreach (var u in state.units) key.Add((u.mk, u.level, u.ore));
            if (key.ToHashCode() == shown) return;
            shown = key.ToHashCode();

            status.gameObject.SetActive(state.assembly >= 0);
            if (state.assembly >= 0)
                status.text = string.Format(Texts.Assembling, (string)Texts.UnitName(planet.units[state.assembly].id), Texts.MkName(state.assemblyMk), percent);
            for (int def = 0; def < types.Length; def++) Type(def);
            while (miners.Count < minerUnits.Count)
            {
                int row = miners.Count;
                var m = Spawn(minerTemplate, "Level", "Ore");
                m.left.onClick.AddListener(() => NextLevel(minerUnits[row]));
                m.right.onClick.AddListener(() => NextOre(minerUnits[row]));
                miners.Add(m);
            }
            for (int i = 0; i < miners.Count; i++) Miner(i);
        }

        void Type(int def)
        {
            var (row, u) = (types[def], planet.units[def]);
            row.name.text = $"{(string)Texts.UnitName(u.id)} {hub.Count(u.type)}/{hub.Limit(u.type)}";

            var refusal = hub.Check(def, hub.Mk);
            row.leftLabel.text = refusal switch
            {
                Refusal.Tech => string.Format(Texts.NeedTech, (string)Texts.TechName(u.tech.id)),
                Refusal.Slots => Texts.SlotsFull,
                Refusal.Busy => Texts.HubBusy,
                _ => Offer(Texts.Assemble, def, -1), // нет ресурсов — цена на неактивной кнопке
            };
            row.left.interactable = refusal == Refusal.None;

            int unit = Upgradable(def);
            row.right.gameObject.SetActive(unit >= 0);
            if (unit < 0) return;
            refusal = hub.Check(def, hub.Mk, unit);
            row.rightLabel.text = refusal == Refusal.Busy ? Texts.HubBusy : Offer(Texts.UpgradeTo, def, unit);
            row.right.interactable = refusal == Refusal.None;
        }

        void Miner(int i)
        {
            var row = miners[i];
            row.root.SetActive(i < minerUnits.Count);
            if (i >= minerUnits.Count) return;
            var u = state.units[minerUnits[i]];
            row.name.text = $"{(string)Texts.UnitName(planet.units[u.def].id)} {i + 1}  {Texts.MkName(u.mk)}";
            row.leftLabel.text = string.Format(Texts.Depth, u.level + 1);
            row.rightLabel.text = Texts.Resource(planet.resources[u.ore].id);
            row.left.interactable = Levels(u).Count() > 1;
            row.right.interactable = planet.depthLevels[u.level].ores.Length > 1;
        }

        // «Собрать Mk I» / «Улучшить до Mk II», под ней цена и время сборки модели.
        string Offer(Text action, int def, int unit) =>
            string.Format(action, Texts.MkName(hub.Mk)) + "\n"
            + string.Join(" ", hub.Price(def, hub.Mk, unit).Select(c => $"{c.amount} {(string)Texts.Resource(c.resource.id)}"))
            + "  " + string.Format(Texts.Seconds, planet.units[def].mk[hub.Mk - 1].buildTime);

        // Первый юнит типа def ниже потолка хаба; нет — −1.
        int Upgradable(int def) => state.units.FindIndex(u => u.def == def && u.mk < hub.Mk);

        // Уровни, которые модель шахтёра берёт по твёрдости (GDD §6).
        IEnumerable<int> Levels(Unit u) => Enumerable.Range(0, planet.depthLevels.Length)
            .Where(l => planet.depthLevels[l].hardness <= planet.units[u.def].Stat("hardness", u.mk));

        void NextLevel(int unit)
        {
            var u = state.units[unit];
            var levels = Levels(u).ToArray();
            int level = levels[(Array.IndexOf(levels, u.level) + 1) % levels.Length];
            var ores = planet.depthLevels[level].ores;
            bool kept = Array.Exists(ores, o => o.resource == planet.resources[u.ore]); // руда есть и там — остаётся
            hub.Assign(unit, level, kept ? u.ore : Array.IndexOf(planet.resources, ores[0].resource));
        }

        void NextOre(int unit)
        {
            var u = state.units[unit];
            var ores = planet.depthLevels[u.level].ores;
            int next = (Array.FindIndex(ores, o => o.resource == planet.resources[u.ore]) + 1) % ores.Length;
            hub.Assign(unit, u.level, Array.IndexOf(planet.resources, ores[next].resource));
        }

        static Row Spawn(RectTransform template, string left, string right)
        {
            var root = Instantiate(template, template.parent);
            var row = new Row
            {
                root = root.gameObject,
                name = root.Find("Name").GetComponent<TMP_Text>(),
                left = root.Find(left).GetComponent<Button>(),
                right = root.Find(right).GetComponent<Button>(),
            };
            row.leftLabel = row.left.GetComponentInChildren<TMP_Text>();
            row.rightLabel = row.right.GetComponentInChildren<TMP_Text>();
            return row;
        }
    }
}
