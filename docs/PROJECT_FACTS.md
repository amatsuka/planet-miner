# Deep Frontier — Факты проекта (детали)

Вынесено из `AGENTS.md`, чтобы не грузить в каждую сессию. Контракт правил — в `AGENTS.md`;
здесь подробности, за которыми туда отправляет ссылка. Новый факт — в свой раздел; раздел вырос —
обнови карту.

**Карта документа** — открывать раздел, а не файл целиком:

| Нужно | Раздел |
|---|---|
| Шейдеры не светятся, Forward+, рендереры | §1 Движок и рендер |
| Постобработка, ambient, палитра | §3 Свет, гамма, палитра |
| Что за файл лежит в `Assets/`, чья лицензия | §7 Перечень бинарных ассетов |
| Сборки, ветки, структура папок | §8 Сборка и репозиторий |
| Как мерить баланс, бот | §9 Бот баланса |
| Godot: где стоит, как звать без окна, что в git | §10 Godot |

---

## §1 Движок и рендер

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

## §2 …

## §3 Свет, гамма, палитра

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

## §7 Перечень бинарных ассетов

Всё бинарное в `Assets/` — строкой здесь, с источником и лицензией, в том же заходе, что и
в проект. Нашёлся неучтённый файл — выяснить источник и внести, а не удалять молча.

| Путь | Что | Источник | Лицензия |
|---|---|---|---|
| `Assets/_Project/Models/MarsBase.fbx` | Окружение сцены MarsBase: изометрическая база, техника, рельеф | Экспорт из `MarsBase_UnityReady.blend` (`~/Desktop/MarsBase_Unity/`) | своя, сделана в Blender |
| `Assets/_Project/Models/Textures/MarsBase/T_Palette_Albedo.png`, `T_Palette_Emission.png` | Палитра 32×32 (8×8 ячеек) для `M_Palette` | Упакованы в тот же `.blend` | своя |
| `Assets/_Project/Fonts/Exo2-Regular.ttf`, `Exo2-Bold.ttf` | Шрифт интерфейса: латиница и кириллица, 911 знаков | Google Fonts, Exo 2 v26 (`fonts.gstatic.com`), скачан 05.10.2026 | SIL OFL 1.1, текст — `Fonts/Exo2-OFL.txt` |
| `Assets/_Project/Fonts/Exo2-Regular SDF.asset`, `Exo2-Bold SDF.asset` | TMP SDF-атласы шрифта: статические, 1024², 72 pt, отступ 7, SDFAA, шейдер Mobile SDF; 172 знака — ASCII, кириллица, `«»—–…№°×’“”`. Атлас заполнен почти до края: новые знаки — атлас 2048 или кегль ниже | Собраны из `Exo2-*.ttf` 05.10.2026; настройки и набор знаков — в Creation Settings ассета, пересборка — Font Asset Creator | SIL OFL 1.1 (производное от шрифта) |
| `Assets/TextMesh Pro/**` | TMP Essential Resources: шейдеры, `TMP Settings` (дефолтный шрифт — Exo 2 Regular SDF), стиль и таблицы переносов. LiberationSans удалён | `com.unity.ugui` 2.5.0, `Package Resources/TMP Essential Resources.unitypackage`, импорт 05.10.2026 | Unity Companion License |
| `godot/assets/models/MarsBase.glb` | То же окружение MarsBase для Godot (G1), без картинок | Экспорт из `MarsBase_UnityReady.blend` Blender 5.2.2 без окна, 23.10.2026 (§10) | своя, сделана в Blender |
| `godot/assets/textures/T_Palette_Albedo.png`, `T_Palette_Emission.png` | Палитра 32×32 для `M_Palette.tres` | Копия из `Assets/_Project/Models/Textures/MarsBase/` | своя |
| `godot/assets/fonts/Exo2-Regular.ttf`, `Exo2-Bold.ttf` | Шрифт интерфейса Godot: динамический TTF, без атласа; системный запасной выключен (§10) | Копия из `Assets/_Project/Fonts/` (Google Fonts, Exo 2 v26), 23.10.2026 | SIL OFL 1.1, текст — `godot/assets/fonts/Exo2-OFL.txt` |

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

## §8 Сборка и репозиторий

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

## §9 Бот баланса

- **Бота в проекте пока нет** (решение 10.10.2026: карта случайна по seed, предрасчёта баланса
  не делаем). Пункты ниже — уроки прошлого бота, применять, когда он появится.
- Правила игры — чистые C#, поэтому `Core/Balance/BalanceBot` играет партию **без сцены**.
  Любое число баланса проверяется его прогоном на 200 сидах, а не на глаз. Сверка вариантов —
  копией конфига через eval (`docs/runbooks/unity-cli.md`), ассет не трогается.
- Бот играет как человек: **потолок действий в секунду** (было 5). Без него он мерит игру,
  в которую человек не играет, и все потолки уровней врут.
- Резерв ресурса у бота нельзя вешать на мгновенное состояние поля или чужой флаг, мигающий
  в ноль: бот продаст невосполнимый ресурс на второй секунде. Условие резерва — устойчивое
  («на поле больше нечего делать»), не зависящее от содержимого склада.
- Цель, которую бот никогда не достигнет, не должна держать ресурс: конец партии не объявится,
  и партия пойдёт до предела времени. Чинится обходом — недостижимое перестаёт быть целью, —
  а не сбросом ресурса.
- Доля тупиков на 200 сидах — метрика, её пишут в отчёт стадии рядом с потолками.

## §10 Godot (переезд, с 23.10.2026)

- Godot 4.7.2 stable, обычная сборка без .NET: `/Applications/Godot.app`, в PATH нет. Без окна —
  `/Applications/Godot.app/Contents/MacOS/Godot --headless --path godot …`.
- Проект — `godot/`, не корень: из корня Godot импортировал бы картинки `docs/`. Unity эту папку
  не видит, Godot не видит ничего выше `project.godot` — оба живут рядом до G5.
- Рендер — Compatibility (WebGL 2): на вебе другого нет, редактор рисует тем же.
- В git: `project.godot`, `export_presets.cfg`, `*.import`, `*.uid` — аналог `.meta`. В `.import` правится
  только `[params]` (настройки импорта), `uid` не трогать. Вне git: `.godot/` (кэш импорта), `build/`.
- Импорт без окна: `… --headless --path godot --import` — после нового `class_name` обязателен, иначе класс
  не виден скриптам, запущенным через `-s`.
- Тесты — gdUnit4 6.2.2 (`addons/gdUnit4`, MIT, в git): `… --headless --path godot -s
  res://addons/gdUnit4/bin/GdUnitCmdTool.gd --ignoreHeadlessMode -rc 1 -a res://tests`. Итог — строка
  `Overall Summary`; код выхода 0, провал — 100, ошибка разбора набора — 105. Отчёт — `godot/reports/` (вне git).
  Набор — `tests/test_*.gd` на файл тестов Unity (`UnitsTests` → `test_units.gd`), тест — `func test_*`.
  Ловушки: параметр не того типа (`[19, …]` в `float`) — тест `skipped`, прогон зелёный; помощник с именем
  хука (`after`, `before`) — ошибка разбора набора; строка `%s` от `3.0` — `"3.0"`, числа сравнивать числами;
  после первого провала набор дальше не идёт — в сводке тестов меньше, чинить по одному. Общее для наборов
  (деф Марса, партия на seed 7, участок и ресурс по id) — `tests/mars.gd`, `class_name Mars`.
- Ядро — `core/*.gd`, `RefCounted`, построчно с Unity `Core`. Массивы состояния — `Array[int]`, не `Packed*`:
  их передают и меняют по ссылке, как массивы C#. Сетка шахты плоская: `state.mine[state.cell(x, y)]`,
  индекс `x + y × width`. `Free` → `backpack_free` (`free` — метод `Object`); `struct` Unity → внутренние
  классы `GameState` (`Pile`, `Line`, `Unit`, `Trip`). Раскладка по seed — `RandomNumberGenerator`, с Unity
  (`System.Random`) не совпадает, тесты шахты — по свойствам. Тесты, где важен z, зеркальны Unity (мир Godot).
- Порт C# → GDScript (G2): события → сигналы (`Metrics.logged`); исключение → `push_error` и `null`; лямбда
  GDScript захватывает локальные по значению — замыкание, которое меняет локальную (`Offer` в `CargoDrones`), —
  методом с возвратом. `Texts` — статические поля `Texts.Text` (ru, en): строка — `str(Texts.battery)`, подстановка
  `{0}` — `String.format`, `{0:0%}` — только в `tech_effect`; целое в тексте — `"%d"` (`String.num(30.0)` — «30.0»).
- Дефы — `defs/**/*.tres`, 39 (планета, аватар, 8 зданий, 2 уровня, 7 ресурсов, 18 технологий, 2 юнита);
  классы — `core/defs/*.gd`, `Resource` с `class_name`. Перенесены из Unity 23.10.2026 разовым конвертером
  (YAML → JSON → `ResourceSaver`), сверка всех чисел и строк каждого дефа — 39/39 (в плане было «42» — это
  со шрифтами и ассетом сцены). Отличия от Unity: поля и id статов — snake_case, и в модификаторах
  (`avatar.drillHardness` → `avatar.drill_hardness`); z участков — с обратным знаком (мир Godot); префабов
  нет (вид — G3); `Stat[]` → `Dictionary[String, float]`, `Cost[]` → `Dictionary[ResourceDef, int]`, рецепт —
  ресурс и число на вход и выход, шаблон чанка — `PackedStringArray`, `Block` — `DepthLevelDef.Block`.
  Порядок ключей словаря в `.tres` не хранится (статы легли по алфавиту) — сравнивать словарём.
- Веб: `… --headless --path godot --export-release Web build/web/index.html`; однопоточная сборка
  (`thread_support=false`: без COOP/COEP, рамка и реклама Яндекса работают), `sdk.js` — в `<head>` пресета.
  Процедура и окружения — `docs/runbooks/webgl-publish.md`, раздел Godot. Посмотреть локально — конфигурация
  `godot-web` в `.claude/launch.json`, порт 8060. Экспорт — ~3 с (папку `build/web` создать заранее, сам экспорт
  её не заводит). Фильтр пресета — `tests/*, addons/gdUnit4/*, reports/*`: в pck только `assets`, `core`, `defs`,
  `game`, `shaders`. `build/.gdignore` (в git, `build/*` с исключением) — иначе Godot импортирует картинки сборки
  (`index.png` …) и тянет их в следующий pck. Без площадки (окружение В, gh-pages) в консоли одна красная строка —
  404 на `/sdk.js`, штатно.
- Размер веба (G4, игра, 23.10.2026): `index.wasm` 37.7 МиБ, gzip 9.6; `index.pck` 0.54, gzip 0.47; `index.js` 0.27,
  gzip 0.07; всего gzip ~10.1 против 17.5 у Unity M5 (wasm 10.8 + data 6.7). Локально (встроенный браузер,
  localhost) `Load` — 30–320 мс, wasm скачан к 0.1–0.4 с; время до кадра и FPS — ручной GP3. Godot отдаёт файлы несжатыми — сжатие на сервере
  площадки, иначе игрок качает 38 МБ: проверить на черновике площадки (GB1). Урезать wasm — своя сборка шаблона без модулей.
- Мост SDK — `core/platform.gd` (`Platform`, статический), порядок — `docs/runbooks/yandex-games.md`. `YaGames` —
  `JavaScriptBridge.get_interface("window").YaGames`: отсутствующее свойство `JavaScriptObject` — `null` без
  ошибки. **Ловушки:** `get_interface("YaGames")` без SDK пишет `ERROR: No interface 'YaGames' registered`
  в консоль; `JavaScriptBridge.eval` — `eval()` в JS, под CSP площадки может не пройти. Статический метод
  в `create_callback` из JS вызывается (проверено подменным `sdk.js`).
- Модели: `.blend` → `.glb` через Blender без окна, без картинок (`export_image_format='NONE'`,
  `export_apply=True`, камера и свет не выгружаются). Палитра — `assets/materials/M_Palette.tres` поверх
  материала glb `M_Palette` по имени. Текстуры палитры — без сжатия (`compress/mode=0`,
  `detect_3d/compress_to=0`), выборка `filter_nearest` в шейдере.
- Оси: Blender → Unity было (x, z, y), Blender → glTF/Godot — (x, z, −y), значит Unity → Godot — z меняет
  знак. Камера базы: из (24.5, 20, 24.5) на ноль, ортографическая `size` 30 (в Unity половина — 15).
  Камера 2D — без поворота, смотрит вдоль −z.
- Сплющивание — глобалы шейдеров `df_cut_z`, `df_depth_squash` (`[shader_globals]` в `project.godot`),
  вершины в мировых координатах (`world_vertex_coords`).
- Постобработка вместо URP: Neutral → `Filmic`, `tonemap_white` 5.3 (белый Neutral), экспозиция 0.933
  (−0.1 EV), контраст 1.08, насыщенность 0.95, glow — порог 1, сила 0.6, сложение. Виньетки в Godot
  нет — слой `shaders/vignette.gdshader` поверх 3D с формулой URP. Тон против Unity не сверен (GP1).
- **Ловушка:** в Compatibility фон Environment цветом (Color или Clear Color) со включённым glow выбеливает
  весь кадр, порог и режим смешивания не помогают. Фон — небом: `shaders/sky.gdshader` рисует цвет камеры
  на экране и градиент Trilight в свет окружения (`AT_CUBEMAP_PASS`).
- Скорость GDScript (M1, без окна): 10⁶ `Power.new` — ~0.9 с; бот баланса на нём в разы медленнее C#,
  партии параллелить процессами.
- Слой вида (G3) — `game/*.gd`, сцена `game/main.tscn` — главная. `GameSession._process` в одном порядке: ввод →
  тики → `go` перехода → базы и аватара `sync` → `step` перехода (камера) → шахты `sync`; LateUpdate Unity нет.
  Здания и юниты — копии узлов `MarsBase.glb` по таблице `SurfaceView.MODELS` (та же, что в §8): образцы
  собираются в `bind` из экземпляра glb в сцене (уже в палитре), корень здания — центр bounds на земле. Ящик
  грузового дрона — `Body/Crate` (из glb `Drone_1_Crate_01`, ×0.55), след `Drone_1_Trail` выброшен.
  Камера базы в сцене — `transform` (Transform3D в `.tscn` — 9 чисел базиса по строкам). `PaletteMesh` — `ArrayMesh`
  из массивов `BoxMesh`/`QuadMesh`, UV ячейки — v = 1 − (ряд + 0.5)/8. Пересборка шахты 32×60 — 9.3 мс.
- Сценовые тесты: `scene_runner("res://game/main.tscn")`, время — сумма `get_process_delta_time()` кадров
  (реальный темп, цикл аватара ~9 с). **Ловушка:** без окна окно 64×36, вьюпорт 1920×1080 растянут в него ×30, а мышь
  runner'а — в координатах окна: точку камеры переводить `get_viewport().get_final_transform() * unproject_position(…)`,
  иначе курсор улетает в ×30 и тест падает по таймауту.
- Интерфейс (G3 шаг 2): одна тема — `game/theme.tres`, она же тема проекта (`gui/theme/custom`): Exo 2 Regular,
  кегль 40, панели `rgba(0.05, 0.08, 0.14, 0.85)` со скруглением, кнопка `(0.29, 0.43, 0.62)` с тинтами Unity;
  варианты `FlatPanel` (без скругления — в Unity панели без спрайта) и `TitleLabel` (Bold). Раскладка HUD и меню
  стройки — якорями из сцены Unity 1920×1080. У `Label` нет автоподбора кегля TMP — взят верхний. Слой `UI` —
  `CanvasLayer` 2, над виньеткой; панели HUD — `mouse_filter` IGNORE (в Unity луч не ловили), меню — STOP.
  Виды интерфейса тоже `sync()` из `GameSession._process`, после шахты.
- Шрифт — динамический TTF, атласа нет: знаки всех `Texts` проверяет `has_char` (`tests/test_texts.gd`).
  В `.import` шрифтов `allow_system_fallback=false`: иначе редактор дорисует знак системным шрифтом, а в вебе
  системных шрифтов нет — та же ловушка, что встроенный Arial в Unity.
- Отладочное меню (`game/debug_menu.gd`) — кодом при `OS.is_debug_build()` (редактор и отладочный экспорт),
  скорость — множитель `delta` симуляции. **Ловушка:** у Control, созданного кодом, `set_anchors_preset` оставляет
  нулевой размер — нужен `set_anchors_and_offsets_preset`.
- Сценовые тесты: ожидание таймеров правил, пока аватар стоит, — `_runner.set_time_factor(9)` (`Engine.time_scale`,
  потолок 9), потом назад в 1; время по-прежнему сумма дельт кадров. Кнопка — центр `get_global_rect()` через
  `get_final_transform()`, как точка мира.
- Меню зданий (G3 шаг 3): скрипт вида — на панели, если она одна (`BuildMenu`, `HubMenu`), или на `Control` во весь
  экран с IGNORE, если их две (`Smelter`: `Lines`, `Fetch`; `Tech`: `LabMenu`, `TechWindow`). Панель со строками —
  `PanelContainer` варианта `MenuPanel` (отступы 16/12 — VerticalLayoutGroup Unity): якорь — низ по центру,
  `offset_top = offset_bottom = −252`, `grow_vertical` BEGIN — растёт вверх по содержимому и сжимается сама.
  Строки — `duplicate()` шаблона из сцены, шаблон скрыт. Цвет кнопки по состоянию (рецепт, карточка дерева) —
  вариант `TintButton`: белые стили с тинтами Unity × `self_modulate`, как цвет Image × ColorTint; надписи-дети
  `self_modulate` не наследуют. Рамка выбранной карточки — `ReferenceRect` (Outline Unity). Автоподбора кегля TMP
  нет — длинная подпись кнопки переносится (`autowrap_mode`). Цена в меню — `BuildMenuView.costs`.
- Касание Godot сам переводит в мышь (`emulate_mouse_from_touch` по умолчанию). Нажатие над интерфейсом до
  `_unhandled_input` ввода аватара не доходит, если панель STOP: `Panel` и `PanelContainer` — STOP по умолчанию,
  `HBoxContainer`/`VBoxContainer` — PASS. Сценовый набор `test_avatar_cycle.gd` (5 тестов) — ~37 с без окна.
- Шаблоны экспорта 4.7.2 ставит человек из редактора: Editor → Manage Export Templates (стоят с 23.10.2026,
  `~/Library/Application Support/Godot/export_templates/4.7.2.stable`).
