# Runbook: сборка WebGL и публикация в gh-pages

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

## Шаблон страницы

Свой шаблон в `Assets/WebGLTemplates/<Имя>`, а не дефолтный Unity:

- резиновый канвас по `visualViewport`, safe-area, кнопка полного экрана;
- `overscroll-behavior: none`, `touch-action: none` — без прокрутки и swipe-to-refresh;
- свой лоадер-полоса вместо дефолтного с «уведомлением о WebGL»;
- масштаб канваса UI — `ScreenMatchMode.Expand`;
- кнопку «Выход» под WebGL не собирать: во фрейме площадки закрыть страницу нельзя;
- автопауза по потере фокуса окна; скрытую вкладку браузер усыпляет сам.
