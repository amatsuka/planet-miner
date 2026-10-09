# Runbook: Unity CLI и подключённый редактор

Живая процедура. Читать до первого `unity command` в сеансе. Каждый пункт ниже стоил времени.

Обычно редактор открыт и подключён (`unity status --json` → `"state": "ready"`). Работаем через
`unity command <имя>`; `unity test` в batch mode при открытом редакторе не нужен — второй процесс
упрётся в лок проекта.

## Один раз на сеанс редактора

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

## Аргументы и таймауты

- **Аргументы самой команды — после `--`**:
  `unity command --timeout 300 --json eval_file -- --file /abs/x.cs --timeout 200000`.
  `--timeout` CLI — в **секундах**, `--timeout` команды (после `--`) — в **миллисекундах**.
  Без `--` CLI съедает `--timeout`, и до сервера доходит дефолт 5000 мс
  («Main thread operation timed out»).
- **`eval_file --file` — только абсолютный путь**: сервер резолвит его от корня проекта Unity,
  а не от cwd оболочки («Bad Request / File not found»).
- **`data` — null при ошибке**: `d['data']['result']` бросит исключение вместо текста ошибки.
  Сначала `d['success']` / `d['errors']`.

## Компиляция → тесты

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

## eval: сниппеты C# в живом редакторе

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

## Картинки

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

## Оболочка

- В zsh `echo ==== X` падает («=== not found»): строки, начинающиеся с `=`, брать в кавычки.
- Python-heredoc с кириллицей может упасть «Non-UTF-8 code» — писать скрипт в файл
  с `# -*- coding: utf-8 -*-` и запускать `python3 file.py`.
