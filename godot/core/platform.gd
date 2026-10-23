## Площадка (`docs/runbooks/yandex-games.md`): единственная точка связи с SDK Яндекс Игр, порт моста пилота G1.
## sdk.js подключён в <head> пресета Web; без него (редактор, тесты, локальный веб, gh-pages) — заглушка,
## каждый вызов — строкой `[Platform] …` в лог. Пока init и LoadingAPI.ready; язык, пауза, реклама, вход
## и облако — M10.
class_name Platform
extends RefCounted

static var sdk: JavaScriptObject # ysdk после init; null — заглушка
static var _on_init: JavaScriptObject # ссылку держать, иначе колбэк соберут


## Зовёт GameSession в конце _ready: к ответу SDK игра уже готова к вводу.
static func init() -> void:
	# Свойством window: JavaScriptBridge.eval — это eval() в JS, его может запретить CSP площадки (окружение P,
	# `--csp`), а get_interface("YaGames") без SDK пишет ошибку в консоль.
	var ya: JavaScriptObject = JavaScriptBridge.get_interface("window").YaGames if OS.has_feature("web") else null
	if not ya:
		print("[Platform] без SDK — заглушка")
		return
	_on_init = JavaScriptBridge.create_callback(_initialized)
	ya.init().then(_on_init)


static func _initialized(args: Array) -> void:
	sdk = args[0]
	sdk.features.LoadingAPI.ready()
	print("[Platform] LoadingAPI.ready, lang ", sdk.environment.i18n.lang)
