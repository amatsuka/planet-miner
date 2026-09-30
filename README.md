# Claude kit — перенос методики из Hex Colony

Правила для Claude Code, собранные за M1–M40 Hex Colony, очищенные от специфики этой игры.
Структура повторяет корень проекта — копировать как есть.

## Что внутри

| Файл | Что это | Заполнять? |
|---|---|---|
| `CLAUDE.md` | Маршрутизатор: что читать и когда | заменить `<SPEC>` |
| `AGENTS.md` | Правила: процесс, бюджет контекста, архитектура, ловушки Unity/URP/WebGL, DoD | шапка, факты, решения, ограничения |
| `docs/DEVELOPMENT_PLAN.md` | Шаблон плана по стадиям + таблица «куда что писать» | да |
| `docs/PROJECT_FACTS.md` | Шаблон фактов с картой; §1, §3, §8, §9 уже содержат общие уроки | дополнять по ходу |
| `docs/runbooks/unity-cli.md` | Unity CLI и подключённый редактор: все ловушки (бывшая память Claude) | нет |
| `docs/runbooks/webgl-publish.md` | Сборка WebGL и публикация в gh-pages, шаблон страницы | `<owner>/<repo>` |
| `docs/runbooks/yandex-games.md` | SDK Яндекс Игр: мост, заглушка, лимиты, три окружения | нет |
| `docs/runbooks/manual-testing.md` | Шаблон плана ручного тестирования | по ходу |
| `docs/archive/README.md` | Индекс архива | нет |
| `.claude/settings.json` | Плагин ponytail и разрешения на read-only вызовы Unity MCP | по вкусу |

Не про Яндекс Игры или не WebGL — удалить соответствующий рунбук и строки в `CLAUDE.md`/`AGENTS.md`.

## Развернуть

```bash
cp -R claude-kit/. /path/to/new-game/ && rm /path/to/new-game/README.md
```

Потом положить дизайн-документ в `docs/<SPEC>.md` с «Картой документа» в шапке (таблица
«раздел → строки») и заменить `<SPEC>` во всех файлах:

```bash
grep -rl '<SPEC>' /path/to/new-game/CLAUDE.md /path/to/new-game/AGENTS.md /path/to/new-game/docs | xargs sed -i '' 's/<SPEC>/MVP_new_game/g'
```

Остальные `<…>` в `AGENTS.md` можно отдать Claude первым промптом.

## Первый промпт

```text
Прочитай AGENTS.md в корне и всё, на что он ссылается, в указанном порядке.
Заполни плейсхолдеры <…> в AGENTS.md, PROJECT_FACTS.md и DEVELOPMENT_PLAN.md
по дизайн-документу и состоянию проекта. Разбей спеку на стадии M1…Mn в DEVELOPMENT_PLAN.md,
у каждой — «Готово когда».

Кода не пиши. Дай Feature Readiness по M1 и список вопросов одной пачкой,
если уверенность ниже 90%.
```

## Промпт на каждую стадию

```text
Стадия M<N> из docs/DEVELOPMENT_PLAN.md. Реализуй только её, механики следующих не трогай.
Перед началом — Feature Readiness. После — отчёт в формате Definition of Done
и обновление плана.
```

## Что не перенеслось само

- **Память Claude** (`~/.claude/projects/<путь>/memory/`) привязана к пути проекта. Её содержимое
  уже лежит в `docs/runbooks/unity-cli.md`.
- **Unity MCP / Unity CLI** настраиваются на машине, не в репозитории.
