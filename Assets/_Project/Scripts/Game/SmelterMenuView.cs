using DeepFrontier.Core;
using TMPro;
using UnityEngine;
using UnityEngine.UI;

namespace DeepFrontier.Game
{
    /// <summary>
    /// Меню плавильни над меню стройки (GDD §3): пока аватар у построенной плавильни — строка на работающую
    /// линию: кнопки рецептов (назначенный подсвечен, нажатие другого переключает, остатки сгорают) и буферы
    /// «руда вход/лимит » продукт выход/лимит». У склада при построенной плавильне — кнопка «Взять руду
    /// для плавильни»; брать нечего — неактивна с причиной.
    /// </summary>
    public sealed class SmelterMenuView : MonoBehaviour
    {
        [SerializeField] GameObject smelterPanel;
        [SerializeField] RectTransform lineTemplate; // строка линии: Recipe — шаблон кнопки рецепта, Buffers — текст
        [SerializeField] GameObject storagePanel;
        [SerializeField] Button fetch;
        [SerializeField] TMP_Text fetchLabel;
        [SerializeField] Color assigned = new(0.29f, 0.43f, 0.62f), other = new(0.14f, 0.2f, 0.3f);

        GameState state;
        PlanetDef planet;
        Smelting smelting;
        int smelter, storage; // участки
        GameObject[] rows;
        Image[,] recipes; // [линия, рецепт]
        TMP_Text[] buffers;
        (int recipe, int input, int output)[] shown;
        int shownFetchable = -1;

        public void Bind(GameState state, PlanetDef planet, Smelting smelting)
        {
            this.state = state;
            this.planet = planet;
            this.smelting = smelting;
            smelter = System.Array.IndexOf(planet.plots, planet.Smelter);
            storage = System.Array.IndexOf(planet.plots, planet.Storage);
            fetch.onClick.AddListener(() => smelting.Fetch());

            int lines = state.lines.Length;
            rows = new GameObject[lines];
            recipes = new Image[lines, planet.recipes.Length];
            buffers = new TMP_Text[lines];
            shown = new (int, int, int)[lines];
            var recipeTemplate = lineTemplate.Find("Recipe");
            for (int i = 0; i < lines; i++)
            {
                var row = Instantiate(lineTemplate, lineTemplate.parent);
                rows[i] = row.gameObject;
                buffers[i] = row.Find("Buffers").GetComponent<TMP_Text>();
                for (int r = 0; r < planet.recipes.Length; r++)
                {
                    var button = Instantiate(recipeTemplate, row).GetComponent<Button>();
                    button.transform.SetSiblingIndex(r);
                    int line = i, recipe = r;
                    button.onClick.AddListener(() => smelting.Assign(line, recipe));
                    var x = planet.recipes[r];
                    button.GetComponentInChildren<TMP_Text>().text =
                        $"{x.input.amount} {(string)Texts.Resource(x.input.resource.id)} » {x.output.amount} {(string)Texts.Resource(x.output.resource.id)}";
                    recipes[i, r] = button.GetComponent<Image>();
                }
                Destroy(row.Find("Recipe").gameObject);
                shown[i].recipe = -1;
            }
            lineTemplate.gameObject.SetActive(false);
        }

        void Update()
        {
            if (state == null) return; // вью живёт со сцены, собрано только в Bind

            int at = AvatarOnSurface.At(state, planet), working = smelting.Working;
            smelterPanel.SetActive(at == smelter && working > 0);
            storagePanel.SetActive(at == storage && working > 0);
            if (smelterPanel.activeSelf) Lines(working);
            if (storagePanel.activeSelf)
            {
                int fetchable = smelting.Fetchable;
                if (fetchable == shownFetchable) return;
                shownFetchable = fetchable;
                fetch.interactable = fetchable > 0;
                fetchLabel.text = fetchable > 0 ? Texts.Fetch : Texts.NothingToFetch;
            }
        }

        void Lines(int working)
        {
            int input = (int)planet.Smelter.building.Stat("inputBuffer", state.plots[smelter]);
            int output = (int)planet.Smelter.building.Stat("outputBuffer", state.plots[smelter]);
            for (int i = 0; i < rows.Length; i++)
            {
                rows[i].SetActive(i < working);
                var line = state.lines[i];
                if (i >= working || (line.recipe, line.input, line.output) == shown[i]) continue;
                shown[i] = (line.recipe, line.input, line.output);
                for (int r = 0; r < planet.recipes.Length; r++) recipes[i, r].color = r == line.recipe ? assigned : other;
                var x = planet.recipes[line.recipe];
                buffers[i].text = $"{(string)Texts.Resource(x.input.resource.id)} {line.input}/{input} » "
                    + $"{(string)Texts.Resource(x.output.resource.id)} {line.output}/{output}";
            }
        }
    }
}
