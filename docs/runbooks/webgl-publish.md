# Runbook: веб-сборка Godot и публикация в gh-pages

Живая процедура. Выполнять целиком, порядок значим.

**Шаг 5 — публикация — только по отдельной команде человека.** Шаги 1–4 (собрать и посмотреть
локально) свободны и ничего наружу не выносят.

Одна папка `godot/build/web` на окружения В, D, P и gh-pages: имена файлов от папки не зависят.

1. **Шаблоны экспорта 4.7.2** — `ls ~/Library/Application\ Support/Godot/export_templates/4.7.2.stable | grep web_nothreads_release`.
   Нет — ставит человек: редактор Godot → Editor → Manage Export Templates → Download and Install.
2. **Собрать** (~3 с; после нового `class_name` — сначала `… --headless --path godot --import`):

   ```
   rm -rf godot/build/web && mkdir -p godot/build/web && /Applications/Godot.app/Contents/MacOS/Godot \
     --headless --path godot --export-release Web build/web/index.html
   ```

   Папку экспорт сам не заводит. Пресет `Web` (`godot/export_presets.cfg`): однопоточный, `sdk.js` в `<head>`,
   без `tests/`, `addons/gdUnit4/`, `reports/`. Отладочного меню в релизе нет — оно при `OS.is_debug_build()`.
3. **Проверить итог:** в `godot/build/web` девять файлов (`index.html`, `.js`, `.wasm`, `.pck`, два `audio.*worklet.js`,
   три `png`), `strings godot/build/web/index.pck | grep -cE "res://(tests|addons|reports|build)/"` — `0`.
4. **Посмотреть локально:** конфигурация `godot-web` в `.claude/launch.json` (порт 8060) или
   `python3 -m http.server 8060 --directory godot/build/web`. В консоли — `[Platform] без SDK — заглушка`,
   из красных — только 404 на `sdk.js`. Скрытая панель встроенного браузера даёт канвас 0×0 (предупреждения WebGL
   `Attachment has zero size`) и ~1 кадр/с: размер окна — эмуляцией (`resize_window`), FPS там не мерить.
5. **Опубликовать** — одним коммитом с `--force` из временного репозитория в `godot/build/web`, чтобы
   история сборок не копилась и `main` не раздувался:

   ```
   cd godot/build/web && rm -rf .git && touch .nojekyll && git init -q && git add -A \
     && git commit -qm "Deploy ..." && git push --force git@github.com:<owner>/<repo>.git HEAD:gh-pages && rm -rf .git
   ```

   Пустой `.nojekyll` обязателен, иначе Jekyll перелопатит файлы; `.git` убирается, чтобы не мешал
   следующей сборке. На gh-pages `sdk.js` нет — заглушка и та же 404, это нормально.
6. **Синхронизировать ref и посмотреть сайт:** `git fetch origin gh-pages` и
   `git branch -f gh-pages origin/gh-pages`, дальше `https://<owner>.github.io/<repo>/` жёстким
   обновлением.

Один раз руками: Settings → Pages → Deploy from a branch → `gh-pages` / root.

## Шаблон страницы

Сейчас — стандартный Godot: резиновый канвас (`canvas_resize_policy=2`), без прокрутки, свой лоадер без
«уведомления о WebGL», кнопки выхода нет. Свой шаблон — если понадобится по требованиям площадки:

- резиновый канвас по `visualViewport`, safe-area, кнопка полного экрана;
- `overscroll-behavior: none`, `touch-action: none` — без прокрутки и swipe-to-refresh;
- свой лоадер-полоса вместо дефолтного с «уведомлением о WebGL»;
- интерфейс тянется растяжением `canvas_items`, `expand`;
- кнопку «Выход» не собирать: во фрейме площадки закрыть страницу нельзя;
- автопауза по потере фокуса окна; скрытую вкладку браузер усыпляет сам.
