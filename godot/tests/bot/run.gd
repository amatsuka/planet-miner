## Бот экономики без окна (`PROJECT_FACTS.md` §9). Партии — строкой JSON в файл, параллельно — процессами:
##   … -s res://tests/bot/run.gd -- --seeds 0 25 --out build/bot/0.jsonl [--variant lift_drone.1.capacity=30,nodrop]
## Сводка по всем *.jsonl папки: … -s res://tests/bot/run.gd -- --report build/bot
extends SceneTree


func _init() -> void:
	var args := OS.get_cmdline_user_args()
	var report := _arg(args, "--report")
	if report != "":
		_report(report)
	else:
		_play(args)
	quit()


func _arg(args: PackedStringArray, key: String, n := 1) -> String:
	var i := args.find(key)
	return args[i + n] if i >= 0 and i + n < args.size() else ""


func _play(args: PackedStringArray) -> void:
	var planet: PlanetDef = load("res://defs/mars.tres")
	var strategy := _variant(planet, _arg(args, "--variant"))
	var from := int(_arg(args, "--seeds"))
	var count := int(_arg(args, "--seeds", 2))
	DirAccess.make_dir_recursive_absolute(_arg(args, "--out").get_base_dir())
	var out := FileAccess.open(_arg(args, "--out"), FileAccess.WRITE)
	for seed_ in range(from, from + count):
		var t := Time.get_ticks_msec()
		var bot := EconomyBot.new(planet, seed_)
		for k in strategy:
			bot.set(k, strategy[k])
		var result := bot.play()
		result["seed"] = seed_
		out.store_line(JSON.stringify(result))
		out.flush()
		print("seed %d: cc2 %.1f мин, конец %.1f мин, %d мс" % [seed_, result.cc2, result.end, Time.get_ticks_msec() - t])


# Сверка вариантов: дефы меняются в памяти этого процесса, `.tres` не трогается. Через запятую: «nodrop» — стратегия
# без выброса; «юнит.mk.стат=число» — стат модели; «юнит.power=число» — ⚡ юнита. Возвращает поля стратегии бота.
func _variant(planet: PlanetDef, spec: String) -> Dictionary:
	var strategy := {}
	for item in spec.split(",", false):
		if item == "nodrop":
			strategy["drop"] = false
			continue
		var kv := item.split("=")
		var key := kv[0].split(".")
		var unit: UnitDef = planet.units.filter(func(u: UnitDef) -> bool: return u.id == key[0]).front()
		if key.size() == 2:
			unit.set(key[1], float(kv[1]))
		else:
			unit.mk[int(key[1]) - 1].stats[key[2]] = float(kv[1])
	return strategy


func _report(dir: String) -> void:
	var games: Array = []
	for f in DirAccess.get_files_at(dir):
		if f.ends_with(".jsonl"):
			for line in FileAccess.get_file_as_string(dir.path_join(f)).split("\n", false):
				games.append(JSON.parse_string(line))
	var reached := games.filter(func(g: Dictionary) -> bool: return g.cc2 >= 0)
	var done := games.filter(func(g: Dictionary) -> bool: return g.stuck == "")
	print("партий %d · ЦК 2 не достигнут %d (%.0f%%) · фаза 2 не закончена %d (%.0f%%)" % [games.size(),
		games.size() - reached.size(), 100.0 * (games.size() - reached.size()) / games.size(),
		games.size() - done.size(), 100.0 * (games.size() - done.size()) / games.size()])
	print("ЦК 2, мин: %s" % _spread(reached.map(func(g: Dictionary) -> float: return g.cc2)))
	print("конец фазы 2, мин: %s" % _spread(done.map(func(g: Dictionary) -> float: return g.end)))
	print("в шахте, %%: %s" % _spread(games.map(func(g: Dictionary) -> float: return 100.0 * g.mine / (g.end * 60))))
	print("вылазка, с: %s" % _spread(games.map(func(g: Dictionary) -> float: return g.mine / maxf(1, g.sorties))))
	print("энергодефицит, с: %s" % _spread(games.map(func(g: Dictionary) -> float: return g.deficit)))
	var stuck := {}
	for g in games:
		if g.stuck != "":
			stuck[g.stuck] = stuck.get(g.stuck, 0) + 1
	if not stuck.is_empty():
		print("где встал: %s" % stuck)

	print("\nшаг — начат, мин (медиана, p10–p90):")
	var steps := EconomyBot.PHASE_1 + EconomyBot.PHASE_2
	for k in steps.size():
		var at := games.filter(func(g: Dictionary) -> bool: return g.steps.size() > k).map(func(g: Dictionary) -> float: return g.steps[k])
		print("  %2d %s: %s" % [k, str(steps[k]), _spread(at)])

	print("\nминута — выработка / потребление / K остальных; ед./мин за минуту до неё: аватар, шахтёры, подъёмные, грузовые, выброшено:")
	for m in [2, 5, 8, 10, 13, 16, 20, 25]:
		var rows := games.filter(func(g: Dictionary) -> bool: return g.timeline.size() >= m).map(func(g: Dictionary) -> Array: return g.timeline[m - 1])
		var prev := games.filter(func(g: Dictionary) -> bool: return g.timeline.size() >= m).map(func(g: Dictionary) -> Array: return g.timeline[m - 2] if m > 1 else [0, 0, 0, 0, 0, 0, 0, 0, 0])
		if rows.is_empty():
			continue
		var line := "  %2d: %s / %s / %s" % [m, _med(rows, 1), _med(rows, 2), _med(rows, 3)]
		for c in [4, 5, 6, 7, 8]:
			var d: Array = []
			for i in rows.size():
				d.append(rows[i][c] - prev[i][c])
			line += " · %.0f" % _median(d)
		print(line)
	var rates := func(from: int, to: int) -> String:
		var s := ""
		for c in [4, 5, 6, 7, 8]:
			var d: Array = []
			for g in games:
				if g.timeline.size() >= to:
					d.append((g.timeline[to - 1][c] - (g.timeline[from - 1][c] if from > 0 else 0)) / float(to - from))
			s += " %.1f" % _median(d)
		return s
	print("ед./мин 0–8: аватар, шахтёры, подъёмные, грузовые, выброшено:%s" % rates.call(0, 8))
	print("ед./мин 8–16:%s" % rates.call(8, 16))


func _med(rows: Array, c: int) -> String:
	return "%.2f" % _median(rows.map(func(r: Array) -> float: return r[c]))


func _median(a: Array) -> float:
	if a.is_empty():
		return NAN
	var s := a.duplicate()
	s.sort()
	return s[s.size() / 2]


func _spread(a: Array) -> String:
	if a.is_empty():
		return "—"
	var s := a.duplicate()
	s.sort()
	return "%.1f (%.1f–%.1f)" % [s[s.size() / 2], s[s.size() / 10], s[s.size() * 9 / 10]]
