# Архив: Unity (до G5)

Unity удалён из репозитория в G5 24.10.2026. Проект целиком — тег `unity-last`:
`git worktree add ../planet-miner-unity unity-last`, папку открыть в Unity 6000.5.9 (первый импорт долгий —
`Library/` заново). Здесь — что про Unity знали: ловушки из `AGENTS.md`, факты §1, §3, §7, §8 из
`PROJECT_FACTS.md`, Unity-части раннбуков веба и SDK и раннбук Unity CLI. Искать `grep`-ом.

## Ловушки Unity (из `AGENTS.md`)

- Свой шейдер без `#pragma multi_compile _ _FORWARD_PLUS` и `#pragma multi_compile _ _CLUSTER_LIGHT_LOOP`
  (имя из URP 17) даёт чёрный свет на Forward+-рендерере: `GetMainLight` пуст, сцена освещается
  одним ambient. Стоило двух стадий.
- `VolumeProfile.Add<T>()` заводит компонент только в памяти — в ассете окажется список пустых
  ссылок, и постобработка молча не работает. Компоненты профиля обязаны лежать подобъектами ассета.
- `colorGradingMode` ниже HDR обрезает всё выше единицы до тонмаппинга: HDR-камера и bloom
  перестают что-либо значить.
- Встроенный `LegacyRuntime.ttf` опирается на системный Arial: в веб-сборке кириллица не рисуется
  вовсе, а в редакторе этого не видно. Только свои шрифты в TMP SDF, жирный — отдельным ассетом.
  SDF-атлас статический: знак вне атласа (типографские `’` `“”`) ловить тестом по `Texts`.
- Канвас Screen Space — Overlay рисуется **после** постобработки: bloom до него не доходит,
  цвет выше единицы в материале UI клампится. Яркость интерфейса — цветом, не свечением.
- Вершинный цвет uGUI — `Color32`, выше единицы не поднимается: белый тинт — это ровно цвет
  спрайта/материала. «Ярче обычного» — только слоем поверх или отдельным материалом.
- `[Serializable]`-класс темы, сериализованный **на каждом вью отдельно**, — это N копий, а не
  общий ассет: правка в инспекторе одного экрана не доходит до остальных. Меняешь — меняй
  на всех вью сразу и в дефолтах класса.
- Правил шейдер — не мерь тут же время тестом: Unity компилирует варианты фоновыми процессами,
  и тест с бюджетом времени падает на ровном месте. Проверять на чистом дереве, прежде чем
  искать регрессию в своём коде.
- Кадр показал «нет объекта» — сначала проверить, что правка скомпилирована (`recompile`),
  потом верить кадру. Считать объекты по сцене, а не пиксели.
- FBX из Blender: объекты с общим мешем (инстансы коллекций) кроме первого приходят без
  материалов, а процедурные материалы — серыми. `bake_space_transform` ломает детей Empty —
  тогда экспорт без него и `bakeAxisConversion` в импортёре. → `PROJECT_FACTS.md` §7
- Ловушки Unity CLI (фокус окна, `--`, таймауты, Overlay не попадает в `capture_game_view`) —
  в `docs/runbooks/unity-cli.md`, читать до первого `unity command`.
- PlayMode-ввод: нажатие, начатое над интерфейсом, аватар не ведёт — курсор ставить до `Press`; окно,
  открытое этим кадром, ещё не разложено — `Canvas.ForceUpdateCanvases` перед расчётом точки клика.

## Факты Unity (из `PROJECT_FACTS.md`)

### §1 Движок и рендер

- Движок: Unity 6 (6000.5.9), URP 17.5. Y вверх, 1 юнит = 1 м = 1 блок шахты. Камера
  ортографическая в обоих мирах: база — ракурс сцены MarsBase (наклон 30°, поворот 315°,
  size 15); при переходе наклон и поворот уходят в 0° (GDD §2).
- Активная платформа — WebGL. Тиры качества: `PC` (`PC_RPAsset`, `PC_Renderer` — Forward+) и
  `Mobile` (`Mobile_RPAsset`, `Mobile_Renderer` — Forward). Редактор и WebGL — на `PC`
  (решение 30.09.2026, горизонтальная ориентация); `Mobile` сейчас не используется ни одной
  платформой. Отличия тиров — только качество (render scale, тени, каскады), не фичи.
- Рендереры: `PC_Renderer` — Forward+, `Mobile_Renderer` — Forward. Любой свой шейдер обязан объявлять
  `#pragma multi_compile _ _FORWARD_PLUS` и `#pragma multi_compile _ _CLUSTER_LIGHT_LOOP`,
  иначе `GetMainLight` возвращает чёрный свет.
- Мобильный и PC RP-ассеты держат одинаковый набор фич, чтобы телефон рисовал то же, что редактор.
  Сейчас на обоих: `colorGradingMode: HDR`, depth texture и opaque texture включены. Шейдеру,
  читающему глубину сцены (вода), нужен `m_RequireDepthTexture` на **обоих** ассетах.
- Цвет через `MaterialPropertyBlock` держит батчи только при GPU-инстансинге: свойства состояния
  объявлять в инстанс-буфере шейдера, снимать инстансинг без замера нельзя.

### §3 Свет, гамма, палитра

- Постобработка — `Volume` в сцене, компоненты профиля лежат **подобъектами ассета**
  (`VolumeProfile.Add<T>()` заводит их только в памяти).
- Профиль по умолчанию у `PC_RPAsset` и `Mobile_RPAsset` (`m_VolumeProfile`) —
  `Settings/SampleSceneProfile.asset` из шаблона: Bloom, Vignette и Tonemapping лежат подложкой под
  профилем сцены. Не остаток шаблона: без него картинка меняется.
- RP-ассеты в `colorGradingMode: HDR` — в LDR всё выше единицы обрезается до тонмаппинга.
- Палитра подбирается **под финальный кадр** (с тонмаппингом): меняешь постобработку —
  пересчитывай палитру, а не подкручивай на глаз.
- `M_Palette` — на `Shaders/SG_Palette` (Shader Graph Lit, свойства с именами URP/Lit): эмиссия
  всегда (карта × `_EmissionColor` 2.5). Вершинная функция `Shaders/Flatten.hlsl` сжимает глубину
  мира к плоскости разреза по глобалам `_DF_CutZ`, `_DF_DepthSquash` — их ставит `WorldTransition`
  и сбрасывает на выходе из Play (глобал шейдера переживает Play Mode). Сплющивается всё
  в палитре; материалы вне неё (дым, шлейфы) остаются в 3D-глубине.
- Заглушки в палитре — `PaletteMesh`: встроенный куб/квад одним мешем, все UV в одной ячейке
  палитры 8×8 (столбец слева, ряд снизу).

### §7 Ассеты Unity

| Путь | Что | Источник | Лицензия |
|---|---|---|---|
| `Assets/_Project/Models/MarsBase.fbx` | Окружение сцены MarsBase: изометрическая база, техника, рельеф | Экспорт из `MarsBase_UnityReady.blend` (`~/Desktop/MarsBase_Unity/`) | своя, сделана в Blender |
| `Assets/_Project/Models/Textures/MarsBase/T_Palette_Albedo.png`, `T_Palette_Emission.png` | Палитра 32×32 (8×8 ячеек) для `M_Palette` | Упакованы в тот же `.blend` | своя |
| `Assets/_Project/Fonts/Exo2-Regular.ttf`, `Exo2-Bold.ttf` | Шрифт интерфейса: латиница и кириллица, 911 знаков | Google Fonts, Exo 2 v26 (`fonts.gstatic.com`), скачан 05.10.2026 | SIL OFL 1.1, текст — `Fonts/Exo2-OFL.txt` |
| `Assets/_Project/Fonts/Exo2-Regular SDF.asset`, `Exo2-Bold SDF.asset` | TMP SDF-атласы шрифта: статические, 1024², 72 pt, отступ 7, SDFAA, шейдер Mobile SDF; 172 знака — ASCII, кириллица, `«»—–…№°×’“”`. Атлас заполнен почти до края: новые знаки — атлас 2048 или кегль ниже | Собраны из `Exo2-*.ttf` 05.10.2026; настройки и набор знаков — в Creation Settings ассета, пересборка — Font Asset Creator | SIL OFL 1.1 (производное от шрифта) |
| `Assets/TextMesh Pro/**` | TMP Essential Resources: шейдеры, `TMP Settings` (дефолтный шрифт — Exo 2 Regular SDF), стиль и таблицы переносов. LiberationSans удалён | `com.unity.ugui` 2.5.0, `Package Resources/TMP Essential Resources.unitypackage`, импорт 05.10.2026 | Unity Companion License |

Экспорт FBX из Blender — общее (проверено на удалённом `scene1` и на MarsBase):
- FBX, `-Z Forward`/`Y Up`, `FBX Units Scale`, только видимое. Apply Transform — см. MarsBase ниже.
  Инстансы коллекций (бочки, ящики) перед экспортом превращать в объекты и давать каждому
  **свой меш**: FBX вешает материал на объект, и объекты с общим мешем, кроме первого,
  приходят без материалов.
- Процедурные материалы (ноды) FBX не переносит — приходят серым значением по умолчанию.
  Поэтому цвет — UV в палитру, как у MarsBase.
- Свет и камера из FBX не импортируются — они собраны в сцене, значения сняты с объектов FBX.

Импорт `MarsBase.fbx`:
- Объекты лежат под Empty (`MarsBase/Terrain/Buildings/Vehicles`): экспорт **без**
  Apply Transform (`bake_space_transform`) (с ним дети пустышек приходят с осями Blender, Z вверх), в импортёре
  `bakeAxisConversion = true`.
- Цвет — не ноды, а UV в палитру: один `M_Palette` на шейдере `SG_Palette` (§3; Base Map + Emission Map ×2.5,
  Smoothness 0.15) на все непрозрачные меши, текстуры Point, без мипов и сжатия.
  Перекраска — ячейкой в PNG. FX (`M_FX_Smoke`, `M_FX_Trail`) — прозрачные, цвета из Blender.
- Постобработка и небо сцены — `Scenes/MarsBase/PostFX.asset` и `Sky.mat`.
### §8 Сборка и репозиторий

- Транспорт автоматизации: официальный Unity CLI, `docs/runbooks/unity-cli.md`.
- Ветка одна — `main`. Вторая — `gh-pages`, только веб-сборка, одним коммитом с `--force`,
  с историей `main` не пересекается: `docs/runbooks/webgl-publish.md`.
- Структура папок и сборки — GDD §16: `Assets/_Project/{Scripts/Core,Scripts/Game,Tests/EditMode,
  Tests/PlayMode,Prefabs,Shaders,Models,Fonts,ScriptableObjects,Scenes}`.
- Дефы — `ScriptableObjects/<Класс>s/<id>.asset` (`PlanetDefs/mars.asset`, `BuildingDefs/lift.asset`).
- Префабы зданий — `Prefabs/Buildings/<id>.prefab`, собраны из объектов `MarsBase.fbx` (меши
  и `M_Palette` — ссылками на FBX): корень — центр bounds на земле, без поворота; участок —
  `PlanetDef.plots`. Сменились меши в FBX — пересобрать префаб, позиции деталей в нём запечены.
  Объекты FBX → id: Dome → `command_center`, Crater + Excavator + Excavator_Pad → `lift`,
  Hangar_Main → `storage`, ChemPlant → `smelter`, Outpost → `lab`, Hangar_Small → `drone_hub`,
  Windmill → `wind_turbine`, Dome_Small → `gun_turret`. В экземпляре FBX в сцене выключены
  `Buildings`, `Vehicles` (дроны и ровер; юниты — своими префабами) и `Excavator_Pad`.
- Префабы юнитов — `Prefabs/Units/<id>.prefab` (`UnitDef.prefab`) из `Drone_1` того же FBX, так же
  ссылками: корень — центр меша корпуса, след (`M_FX_Trail`, прозрачный, полосой 2D не сплющивается)
  выброшен; у `cargo_drone` ящик — ребёнок `Crate` (вид включает его с грузом), у `miner_drone` ящика нет.
  Папку с именем `Resources` не заводить: Unity кладёт её содержимое в сборку целиком.
- Веб-сборка: `Build/WebGL` — для окружений В, D, P; `Build/Pages` — для gh-pages. Конец M1 —
  18.4 МБ (wasm 11.3, data 7.0, Gzip), первая сборка ~10 мин. В консоли браузера два штатных
  предупреждения URP: FSR-апскейл и GPU Resident Drawer на WebGL не поддержаны — при render scale 1
  FSR не нужен, отрисовка откатывается на SRP Batcher. Постобработку они не выключают.

## Веб-сборка Unity (из `docs/runbooks/webgl-publish.md`)

Живая процедура. Выполнять целиком, порядок значим.

**Шаг 5 — публикация — только по отдельной команде человека.** Шаги 1–4 (собрать и посмотреть
локально) свободны и ничего наружу не выносят.

1. **Проверить настройки.** `grep -nE "webGLCompressionFormat|webGLDecompressionFallback"
   ProjectSettings/ProjectSettings.asset` — нужно `compressionFormat: 1` (Gzip) и
   `decompressionFallback: 1`. Pages и локальный dev-прокси площадки не отдают `Content-Encoding`,
   распаковку берёт загрузчик Unity; без фоллбэка сборка не стартует. Brotli без фоллбэка не ставить.
   Если гонялись локальные тесты с `2` (Disabled) — вернуть `1`, иначе поедет втрое больше.
2. **Собрать** через уже открытый редактор — вторым процессом нельзя, редактор держит лок:
   `unity command --json build -- --target WebGL --outputPath Build/Pages --confirm true`; для
   окружений В, D, P — `--outputPath Build/WebGL`. Ответ — `queued`, первая сборка идёт ~10 мин.
   Имя папки задаёт имена файлов (`Build/Pages.wasm.unityweb` …), `index.html` ссылается на них —
   не переименовывать.
3. **Проверить итог:** `unity command build_status --json`, смотреть поле `result` (нужно
   `Succeeded`), а не `status` — `completed` приходит и у провалившейся сборки. Плюс
   `ls -la Build/Pages/Build` — файлы свежие, размер ожидаемый. Затем `git status`: сборка
   переписывает служебные поля — префильтр вариантов `m_Prefilter*` в RP-ассетах,
   `m_BuildTargetBatching`, runtime-список в `UniversalRenderPipelineGlobalSettings` — их коммитить
   как есть. `preloadedAssets` в `ProjectSettings.asset` вернуть к `[]`: Input System кладёт туда
   свой ассет на время сборки, а убирает только в памяти редактора.
4. **Прогнать локально:** `python3 -m http.server 8000 --directory Build/Pages`, открыть
   `http://localhost:8000`. Файлом `index.html` не открывается, Unity WebGL требует HTTP.
5. **Опубликовать** — одним коммитом с `--force` из временного репозитория в `Build/Pages`, чтобы
   история сборок не копилась и `main` не раздувался:

   ```
   cd Build/Pages && rm -rf *_BurstDebugInformation_DoNotShip .git \
     && touch .nojekyll && git init -q && git add -A && git commit -qm "Deploy ..." \
     && git push --force git@github.com:<owner>/<repo>.git HEAD:gh-pages && rm -rf .git
   ```

   Отладочные символы Burst в вебе не нужны; пустой `.nojekyll` обязателен, иначе Jekyll
   перелопатит файлы; `.git` убирается, чтобы не мешал следующей сборке.
6. **Синхронизировать ref и посмотреть сайт:** `git fetch origin gh-pages` и
   `git branch -f gh-pages origin/gh-pages`, дальше `https://<owner>.github.io/<repo>/` жёстким
   обновлением. При включённом `webGLDataCaching` старая сборка может подтянуться из IndexedDB.

Один раз руками: Settings → Pages → Deploy from a branch → `gh-pages` / root.

Свой шаблон в `Assets/WebGLTemplates/<Имя>`, а не дефолтный Unity:

- резиновый канвас по `visualViewport`, safe-area, кнопка полного экрана;
- `overscroll-behavior: none`, `touch-action: none` — без прокрутки и swipe-to-refresh;
- свой лоадер-полоса вместо дефолтного с «уведомлением о WebGL»;
- масштаб канваса UI — `ScreenMatchMode.Expand`;
- кнопку «Выход» под WebGL не собирать: во фрейме площадки закрыть страницу нельзя;
- автопауза по потере фокуса окна; скрытую вкладку браузер усыпляет сам.

## Мост SDK Unity (из `docs/runbooks/yandex-games.md`)

- `Core/Platform` — единственная точка связи с площадкой: `.jslib` в `Assets/Plugins/WebGL`,
  колбэки из JS — `SendMessage` на объект с фиксированным именем `Platform`, методы `On…`.
  **Имя объекта и методов — контракт с JS, не переименовывать.**
- В редакторе и без SDK (gh-pages, любой чужой URL) — заглушка. Игра обязана работать без SDK:
  площадка требует, чтобы работа не зависела от URL.
- `Platform` — **единственная точка остановки от внешнего мира**: реклама, пауза площадки,
  окно без фокуса. Игра встаёт слагаемым `Platform.Holds` к гейту `GameSession.Stopped`, звук —
  `AudioListener.pause`, плюс `GameplayAPI.stop()`/`start()`. **`Time.timeScale` не трогать**:
  у него один владелец (хитстоп), и тот вернёт `timeScale = 1` посреди показа рекламы.
- Язык выбирает `Platform.Init` до первой сцены: `environment.i18n.lang`; без SDK — язык системы;
  не `ru` → `en`.

## Раннбук: Unity CLI и подключённый редактор

Живая процедура. Читать до первого `unity command` в сеансе. Каждый пункт ниже стоил времени.

Обычно редактор открыт и подключён (`unity status --json` → `"state": "ready"`). Работаем через
`unity command <имя>`; `unity test` в batch mode при открытом редакторе не нужен — второй процесс
упрётся в лок проекта.

### Один раз на сеанс редактора

```bash
unity command --json set_autotick -- --enable true --interval_ms 100
```

**Пока окно редактора не в фокусе, главный поток не тикает**: `eval_file` всегда умирает
по таймауту, `run_tests` виснет (однажды ~15 мин и «Network error»), и `set_autotick` сам тоже
не проходит — курица и яйцо. `recompile` при этом работает. Лечится выводом окна на передний
план (`editor_focus` не помог, помог):

```bash
osascript -e 'tell application "System Events" to set frontmost of (first process whose name contains "Unity") to true'
```

и затем `set_autotick`.

**Play Mode вне фокуса стоит на втором кадре** (`runInBackground` выключен): `Time.frameCount` 2,
симуляция не тикает, а eval проходит — выглядит как зависшая логика. `unity command editor_focus`
возвращает кадры (05.10.2026, когда osascript не разрешён), но фокус снова уходит и кадры встают
посреди замера. Для серии eval в одной Play-сессии — `UnityEngine.Application.runInBackground = true`
eval-ом: действует до выхода из Play, `PlayerSettings` не трогает.

**Редактор может стоять в Play от прошлого сеанса.** `AssetDatabase.ImportPackage` там не идёт, а eval
всё равно отвечает success — ошибка только в Console. Перед правкой ассетов и сцены —
`unity command --json editor_status` → `playMode: stopped`, иначе `editor_stop`.

### Аргументы и таймауты

- **Аргументы самой команды — после `--`**:
  `unity command --timeout 300 --json eval_file -- --file /abs/x.cs --timeout 200000`.
  `--timeout` CLI — в **секундах**, `--timeout` команды (после `--`) — в **миллисекундах**.
  Без `--` CLI съедает `--timeout`, и до сервера доходит дефолт 5000 мс
  («Main thread operation timed out»).
- **`eval_file --file` — только абсолютный путь**: сервер резолвит его от корня проекта Unity,
  а не от cwd оболочки («Bad Request / File not found»).
- **`data` — null при ошибке**: `d['data']['result']` бросит исключение вместо текста ошибки.
  Сначала `d['success']` / `d['errors']`.

### Компиляция → тесты

1. `unity command recompile`, потом опрашивать `unity command recompile_status --json`.
   Поле `result` — **экранированная JSON-строка**, искать `status\":\"compiling`.
2. После компиляции домен перезагружается, редактор недоступен ~10–20 с — ждать
   `unity status --json` → `"state": "ready"`, иначе «No Unity Editor instances found».
3. `unity command run_tests --mode EditMode --filter <подстрока> --json`. Фильтр — подстрока
   полного имени теста, без него — весь набор. `result` здесь приходит объектом, не строкой —
   разбирать с `if isinstance(r, str)`. Фильтр ловит и чужие тесты — смотреть `Results[]`,
   прежде чем верить числу. **Наши тесты — с `--filter DeepFrontier`**: `testables` в `manifest.json`
   (ради `InputTestFixture`) добавляют в раннер тесты самого Input System.

Всё это батчить одним вызовом оболочки: recompile + ожидание ready + run_tests.

**PlayMode — только асинхронно**: вход в Play перезагружает домен и рвёт HTTP-запрос.
`unity command run_tests -- --mode playmode --async_tests`, затем опрашивать
`unity command --json test_status` до `"status": "completed"` (результаты — в `results[]`).
Перед запуском — `editor_focus`, иначе прогон встанет на втором кадре.

**Клиентский таймаут `run_tests` не останавливает прогон.** Набор продолжает молоть главный поток,
и **любая** команда (`editor_status`, `test_status`, `cancel_tests`, `recompile_status`) отваливается
по 30000 мс — выглядит ровно как ловушка с фокусом, но фокус не помогает. Ждать: оно
само отходит. Сразу после веб-сборки варианты шейдеров компилируются в фоне, и полный набор
может идти ~15 мин — давать `run_tests` `--timeout 900`.

### eval: сниппеты C# в живом редакторе

- Скрипт оборачивается в тело метода: **директивы `using` не компилируются** — каждый тип
  полностью квалифицировать (`System.Reflection.BindingFlags`, `System.Collections.IEnumerator`).
- Работают: `return` верхнего уровня, локальные итераторы
  (`System.Collections.IEnumerator Probe() { … yield … }` + `mono.StartCoroutine(Probe())`),
  лямбды через `System.Func`/`System.Action`. `System.Linq` недоступен — циклы.
- eval — это один кадр. Анимацию в Play Mode смотреть корутиной, которая снимает значения
  по кадрам и заканчивается `Debug.Log`; через несколько секунд читать
  `unity command console --json` (хвост — `-- --tail N`, параметра `--count` нет).
- Диагностику и замеры делать eval-ом, а не одноразовыми тестами.
- Сверка вариантов баланса: `UnityEngine.Object.Instantiate(config)` + `SerializedObject.FindProperty(…)`
  меняют числа в копии, бот гоняется на копии; ассет не трогается.

### Картинки

- `capture_game_view` **не забирает канвас Screen Space — Overlay**: HUD в кадре нет вовсе.
  (09.10.2026 в Play с `runInBackground` HUD в кадр попал — не рассчитывать ни на то, ни на другое.)
  `--save_path` принимает только путь внутри проекта; без него кадр приходит base64 в ответе —
  декодировать самому в scratchpad.
- Раскладку UI проверять **eval-ом по живой сцене**: `RectTransform.anchoredPosition`/`sizeDelta`,
  тексты, поля вью через рефлексию.
- Нужна именно картинка с HUD — `ScreenCapture.CaptureScreenshot("/abs/path.png")` через eval
  в Play Mode. Файл появляется в конце кадра — читать следующим вызовом.
- **Нельзя** переключать канвас в `ScreenSpaceCamera` ради снимка: кастомные UI-шейдеры в этом
  режиме рисуются иначе, и снимок врёт.

### Оболочка

- В zsh `echo ==== X` падает («=== not found»): строки, начинающиеся с `=`, брать в кавычки.
- Python-heredoc с кириллицей может упасть «Non-UTF-8 code» — писать скрипт в файл
  с `# -*- coding: utf-8 -*-` и запускать `python3 file.py`.
