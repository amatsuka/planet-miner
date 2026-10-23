# Тесты без окна: Godot --headless --path godot --script res://tests/run.gd; код выхода — 1 при провале.
# Пилот G1, до gdUnit4 (G2): тест — метод test_*(t) в файле tests/test_*.gd.
extends SceneTree

var failures := 0


func _init() -> void:
	var count := 0
	for file in DirAccess.get_files_at("res://tests"):
		if file.begins_with("test_") and file.ends_with(".gd"):
			var suite: Object = load("res://tests/" + file).new()
			for method in suite.get_method_list():
				if method.name.begins_with("test_"):
					count += 1
					suite.call(method.name, self)
	print("Тестов: %d, провалов: %d" % [count, failures])
	quit(1 if failures else 0)


func near(actual: float, expected: float, eps: float, what: String) -> void:
	if absf(actual - expected) > eps:
		failures += 1
		printerr("FAIL %s: %s, ждали %s" % [what, actual, expected])
