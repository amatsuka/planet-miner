# Changelog

Точечные правки вне стадий, новые сверху.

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
