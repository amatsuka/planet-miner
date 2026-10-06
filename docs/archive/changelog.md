# Changelog

Точечные правки вне стадий, новые сверху.

## 06.10.2026 — удалена SampleScene (H10)

- `Assets/Scenes/SampleScene.unity` и пустая папка `Assets/Scenes` — в корзину ОС
  (`AssetDatabase.MoveAssetToTrash`). На сцену смотрит только `templateDefaultScene` в настройках
  проекта — поле шаблона, на игру не влияет.
- `Settings/SampleSceneProfile.asset` оставлен: это профиль по умолчанию у URP-ассетов
  (`PROJECT_FACTS.md` §3), а не остаток шаблона.

## 05.10.2026 — задачи человека

- Новый `docs/HUMAN_TASKS.md`: что делает только человек (материалы, решения, ассеты). Автоматика
  напоминает об открытых задачах в первом ответе сессии (`AGENTS.md`, «Порядок чтения»).
  H1 — визуальный стиль и референсы для фич; H2–H10 — вопросы к человеку из «Открытых хвостов» плана.

## 05.10.2026 — подготовка к M1: решения, спека, удалена сцена Main

- Решения человека по стилю шахты, камере, участкам и сценам — в `AGENTS.md` с датой.
- В корзину ОС (`AssetDatabase.MoveAssetToTrash`, восстановимо): `Scenes/Main.unity`,
  `Scenes/Main/`, `Models/scene1.fbx` и его 46 материалов из `Models/Materials/`. MarsBase
  ссылалась на `Main/PostFX.asset` и `Main/Sky.mat` — они перенесены в `Scenes/MarsBase/`
  с сохранением GUID. Build Settings пусты, игровую сцену заводит M1.
- GDD стал спекой (`docs/gdd/GDD.md`): карта документа; §2 — камера ортографическая (30°, 315°),
  шахта — low-poly блоки; §5 — фиксированные участки; §14 — пример JSON сведён с таблицей §5
  (было 40 Кам / 30 Fe / 30 с); новый §16 «Архитектура».
- Шрифт Exo 2, обычный и жирный (Google Fonts, OFL 1.1) — `Assets/_Project/Fonts/`.
- Заполнены поля шаблона: `AGENTS.md`, `CLAUDE.md`, `PROJECT_FACTS.md`, план, ручные проверки
  (SC1, SC2 сняты вместе со сценой Main).

## 02.10.2026 — сцена MarsBase из Blender

- `Assets/_Project/Scenes/MarsBase.unity` — копия Main с окружением `MarsBase.fbx` (свежий
  экспорт открытого `MarsBase_UnityReady.blend` вместе с несохранёнными правками). Main не тронута.
- Камера ортографическая, size 15 (ortho_scale 40 из Blender при 4:3), ракурс (30, 315, 0);
  сдвинута по оси взгляда на 40 м ближе — кадр орто не меняется, а видимая земля (14–66 м)
  целиком внутри дальности теней 100 м. Солнце: поворот и цвет из FBX, интенсивность 1.4 как в Main.
- Материалы: `Models/Materials/MarsBase/` (`M_Palette`, `M_FX_Smoke`, `M_FX_Trail`), палитра —
  `Models/Textures/MarsBase/`. Тени выключены у шлейфов дронов и дыма химзавода.
- В Build Settings не добавлена (решение человека).

## 30.09.2026 — сцена Main из Blender

- `Assets/_Project/Scenes/Main.unity` — статичная диорама по референсу: окружение `scene1.fbx`,
  солнце (направление из `Light.Sun_Key`), Trilight-ambient, линейный туман, фон камеры
  сплошным синим, постобработка `Main/PostFX.asset` (Neutral, Color Adjustments, Bloom, Vignette).
  Камера — ракурс `Camera.Reference`, физическая, gate fit по горизонтали (охват 53° при любом аспекте), наклон 20°.
- 46 материалов URP Lit в `Models/Materials/` (цвета сняты с нод Blender), ремап в импортёре FBX.
- Build Settings: только `Main` (было `SampleScene`, файл не удалён).
- `PC_RPAsset`: дальность теней 50 → 100 м — дальние здания в ~67 м от камеры были без теней.

## 30.09.2026 — настройка проекта под WebGL, git

- Git: репозиторий на `main`, `.gitignore` для Unity. Удалённого репозитория пока нет.
- `.claude/settings.json`: плагин ponytail (marketplace `DietrichGebert/ponytail`) и разрешения
  на read-only вызовы Unity MCP.
- Удалены пакеты `visualscripting`, `collab-proxy`, `multiplayer.center` и мусор шаблона
  `Assets/TutorialInfo/`, `Assets/Readme.asset`.
- Платформа переключена на WebGL; сжатие Gzip + decompression fallback (как в `webgl-publish.md`).
- Оба RP-ассета: `colorGradingMode: HDR`, depth и opaque texture включены.
- WebGL рисуется тиром `PC` (было `Mobile`): решение о горизонтальной ориентации.

## 30.09.2026 — сняты правила упрощения

Проект полноценный, не прототип (решение человека, записано в `AGENTS.md`). Из `AGENTS.md`,
`CLAUDE.md` и `PROJECT_FACTS.md` убраны:
- «простое рабочее решение важнее расширяемого», запрет архитектуры «на будущее»;
- ограничение сборок `Game.Runtime` + `Game.Tests.EditMode`, запрет `Game.Editor` и PlayMode-тестов;
- запрет event bus, DI, service locator, синглтонов, пулов объектов, интерфейсов;
- «арт по умолчанию кодом», ассет или шейдер только по поводу (§6 `PROJECT_FACTS.md` удалён);
- «workstreams, handoff, bootstrap, UI Toolkit не применяются», HUD только на uGUI + TMP;
- урезанный скоуп персистентности.

Смягчено: `GameConfig` больше не ограничен числами баланса, осталось правило «один источник правды
на число»; неучтённый ассет не удаляется молча, а вносится в перечень §7. Оставлены без изменений:
дисциплина скоупа («ровно контракт»), стадии, архитектура «правила — чистый C#», именование,
git-flow одного исполнителя.
