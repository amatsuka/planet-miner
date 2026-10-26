# Deep Frontier — Факты проекта (детали)

Вынесено из `AGENTS.md`, чтобы не грузить в каждую сессию. Контракт правил — в `AGENTS.md`;
здесь подробности, за которыми туда отправляет ссылка. Новый факт — в свой раздел; раздел вырос —
обнови карту. Факты Unity (до G5) — `docs/archive/unity.md`.

**Карта документа** — открывать раздел, а не файл целиком:

| Нужно | Раздел |
|---|---|
| Движок, оси, камера | §1 Движок и рендер |
| Палитра, заглушки в палитре | §3 Свет, гамма, палитра |
| Что за файл лежит в `godot/`, чья лицензия | §7 Перечень бинарных ассетов |
| Ветки, структура папок, объекты glb → здания | §8 Сборка и репозиторий |
| Как мерить баланс, бот | §9 Бот баланса |
| Godot: как звать без окна, тесты, экспорт, рендер, вид, ловушки | §10 Godot |

---

## §1 Движок и рендер

- Godot 4.7.2, рендер Compatibility (WebGL 2): редактор и веб рисуют одним рендером, подробности — §10.
  Y вверх, 1 юнит = 1 м = 1 блок шахты. Камера ортографическая в обоих мирах: база — наклон 30°,
  поворот 315°; при переходе наклон и поворот уходят в 0° (GDD §2).

## §2 …

## §3 Свет, гамма, палитра

- Палитра подбирается **под финальный кадр** (с тонмаппингом): меняешь постобработку —
  пересчитывай палитру, а не подкручивай на глаз. Постобработка, палитра и сплющивание в Godot — §10.
- Заглушки в палитре — `PaletteMesh` (`godot/game/palette_mesh.gd`): куб/квад одним мешем, все UV в одной ячейке
  палитры 8×8 (столбец слева, ряд снизу).

## §7 Перечень бинарных ассетов

Всё бинарное в `godot/` — строкой здесь, с источником и лицензией, в том же заходе, что и
в проект. Нашёлся неучтённый файл — выяснить источник и внести, а не удалять молча. Ассеты Unity
(FBX, TMP, SDF-атласы) ушли вместе с `Assets/` в G5 — перечень в `docs/archive/unity.md`, файлы — в теге `unity-last`.
Аддон `godot/addons/gdUnit4` (MIT) — код, не ассет (§10).

| Путь | Что | Источник | Лицензия |
|---|---|---|---|
| `godot/assets/models/MarsBase.glb` | Окружение MarsBase: изометрическая база, здания, техника, рельеф; без картинок | Экспорт из `MarsBase_UnityReady.blend` (`~/Desktop/MarsBase_Unity/`) Blender 5.2.2 без окна, 23.10.2026 (§10) | своя, сделана в Blender |
| `godot/assets/textures/T_Palette_Albedo.png`, `T_Palette_Emission.png` | Палитра 32×32 для `M_Palette.tres` | Упакованы в тот же `.blend`; копия из Unity (`Assets/_Project/Models/Textures/MarsBase/`, тег `unity-last`) | своя |
| `godot/assets/fonts/Exo2-Regular.ttf`, `Exo2-Bold.ttf` | Шрифт интерфейса Godot: динамический TTF, без атласа; системный запасной выключен (§10) | Google Fonts, Exo 2 v26 (`fonts.gstatic.com`), скачан 05.10.2026; копия из Unity (`Assets/_Project/Fonts/`, тег `unity-last`), 23.10.2026 | SIL OFL 1.1, текст — `godot/assets/fonts/Exo2-OFL.txt` |

## §8 Сборка и репозиторий

- Транспорт автоматизации: Godot без окна — §10.
- Ветка одна — `main`. Вторая — `gh-pages`, только веб-сборка, одним коммитом с `--force`,
  с историей `main` не пересекается: `docs/runbooks/webgl-publish.md`. Тег `unity-last` — последний `main` с Unity.
- В корне — только документы (`AGENTS.md`, `CLAUDE.md`, `docs/`) и `.claude/`; проект Godot — `godot/`, папки — GDD §16.
- Дефы — `godot/defs/<id>.tres` и `godot/defs/<вид>/<id>.tres` (`mars.tres`, `buildings/storage.tres`), классы — `core/defs/`.
- Здания — копии узлов `MarsBase.glb` (`SurfaceView.MODELS`, §10): Dome → `command_center`,
  Crater + Excavator + Excavator_Pad → `lift`, Hangar_Main → `storage`, ChemPlant → `smelter`, Outpost → `lab`,
  Hangar_Small → `drone_hub`, Windmill → `wind_turbine`, Dome_Small → `gun_turret`; юниты — из `Drone_1`.
- Веб-сборка — `godot/build/web` (вне git) для окружений В, D, P и gh-pages; размер — §10.

## §9 Бот баланса

- **Бот экономики** (M5.6, решения 25–26.10.2026) — `godot/tests/bot/economy_bot.gd` (`EconomyBot`), в pck не попадает
  (фильтр `tests/*`). Боя у бота нет: `Simulation.fights = false` — ни врагов, ни бластера (решение 26.10.2026, M6). Партия на seed — настоящая `Simulation` и кнопки меню (`Construction.lay`, `Hub.build/upgrade/assign`,
  `Research.start`, `Smelting.assign`), после кнопки 0.2 с. Аватар — модель: по базе стоит у цели через время пути
  (6 м/с), в шахте бурит `AvatarInMine.drill` по тикам к ближайшей по времени нужной руде (Дейкстра: шаг вбок 1/5 с,
  вверх-вниз 1/3 с, твёрдое — плюс удары бура), руда — в рюкзак по правилам, кучи на полу подбирает касанием, назад — обходом
  пустоты; батарея кончилась или нужной руды не достать — наверх. Покупки — `PHASE_1` (список GDD §13 до ЦК 2 + 1 подъёмный)
  и `PHASE_2` (фаза 2 без Ti и Кр); добывает под ближайшие 3 шага. Плавильня в 1 линию плавит нужный продукт, руда на который
  есть; не нужен никакой — рецепт, чья руда шагам не нужна (иначе грузовые увозят в неё всё Fe со склада). Шахтёры —
  L1 Кам, L1 Fe, Mk II — L2 Cu. Счётчики потока — `GameState.mined`, `lifted`, `hauled`. Видит руду сквозь породу —
  доход аватара верхняя оценка.
- Запуск без окна, 8 процессов по 25 сидов (партия — 45–140 с счёта при 8 процессах, 200 сидов — ~1 ч; отстающий процесс
  погасить и раздать его оставшиеся сиды — строки пишутся по партии), потом сводка:
  `… -s res://tests/bot/run.gd -- --seeds 0 25 --out build/bot/0.jsonl` и `… -- --report build/bot`. Варианты чисел —
  `--variant lift_drone.1.capacity=30,lift_drone.power=-3,nodrop`: деф меняется в памяти процесса, `.tres` не трогается.
  Смоук — `tests/test_economy_bot.gd` (фаза 1 на seed 7). Замер M5.6 — GDD §13 и `docs/archive/stages.md`.
- **Ловушка:** куча Дейкстры в `Vector2` — float32, стоимость в `Array[float]` — float64: сравнение без допуска выкидывает
  почти все клетки, бот «не видит» руду.
- Правила игры — GDScript без сцены (`godot/core/`), поэтому бот играет партию **без сцены**.
  Любое число баланса проверяется его прогоном на 200 сидах, а не на глаз. Сверка вариантов —
  копией дефа (`duplicate()`), `.tres` не трогается.
- Бот играет как человек: **потолок действий в секунду** (было 5). Без него он мерит игру,
  в которую человек не играет, и все потолки уровней врут.
- Резерв ресурса у бота нельзя вешать на мгновенное состояние поля или чужой флаг, мигающий
  в ноль: бот продаст невосполнимый ресурс на второй секунде. Условие резерва — устойчивое
  («на поле больше нечего делать»), не зависящее от содержимого склада.
- Цель, которую бот никогда не достигнет, не должна держать ресурс: конец партии не объявится,
  и партия пойдёт до предела времени. Чинится обходом — недостижимое перестаёт быть целью, —
  а не сбросом ресурса.
- Доля тупиков на 200 сидах — метрика, её пишут в отчёт стадии рядом с потолками.

## §10 Godot

- Godot 4.7.2 stable, обычная сборка без .NET: `/Applications/Godot.app`, в PATH нет. Без окна —
  `/Applications/Godot.app/Contents/MacOS/Godot --headless --path godot …`.
- Проект — `godot/`, не корень: из корня Godot импортировал бы картинки `docs/`; Godot не видит
  ничего выше `project.godot`.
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
- Дефы — `defs/**/*.tres`, 39 (планета, аватар, 7 зданий, 2 уровня, 7 ресурсов, 18 технологий, 3 юнита; лифт ушёл и подъёмный дрон пришёл в M5.6);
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
  404 на `/sdk.js`, штатно. Встроенный браузер со скрытой панелью — окно 0×0, WebGL сыплет `Attachment has zero size`:
  `resize_window` 1280×720 и перезагрузка; мышь — синтетическими `MouseEvent` на canvas.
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
- Касание Godot сам переводит в мышь (`emulate_mouse_from_touch` по умолчанию): только первый палец, ЛКМ и движение
  приходят раньше самого касания, у них `device == InputEvent.DEVICE_ID_EMULATION` (−1). В шахте `AvatarInput` такую
  мышь не слушает и читает `InputEventScreenTouch`/`ScreenDrag` сам (стик слева, крюки справа), на базе она ведёт
  аватара, как раньше. **Ловушка:** `simulate_screen_touch_*` gdUnit4 толкает касание в вьюпорт мимо `Input`
  и добавляет ЛКМ с `device` 0 от каждого пальца — не как Godot; касания в тестах — `Input.parse_input_event`
  и `Input.flush_buffered_events()`, точка — в координатах окна, как у мыши. Нажатие над интерфейсом до
  `_unhandled_input` ввода аватара не доходит, если панель STOP: `Panel` и `PanelContainer` — STOP по умолчанию,
  `HBoxContainer`/`VBoxContainer` — PASS. Сценовый набор `test_avatar_cycle.gd` (8 тестов) — ~34 с без окна. Первый кадр сцены `scene_runner` идёт без `_process`:
  вид после правки состояния проверять через два `simulate_frames(1)`.
- Шаблоны экспорта 4.7.2 ставит человек из редактора: Editor → Manage Export Templates (стоят с 23.10.2026,
  `~/Library/Application Support/Godot/export_templates/4.7.2.stable`).
