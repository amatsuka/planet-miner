# Порт GameStateTests (Unity), участки; новая партия — с GameState (G2, шаг 2).
extends GdUnitTestSuite

var mars: PlanetDef = load("res://defs/mars.tres")


func test_places_open_with_command_center(cc: int, winds: int, turrets: int, test_parameters := [
		[1, 2, 2], # GDD §5: места ветряков 1, 1, 2, 3, турелей 1, 1, 2, 2, 3, 3
		[2, 3, 4],
		[3, 4, 6],
	]) -> void:
	var open := {}
	for p in mars.plots:
		if p.unlock <= cc:
			open[p.building.id] = open.get(p.building.id, 0) + 1
	assert_int(open.wind_turbine).is_equal(winds)
	assert_int(open.gun_turret).is_equal(turrets)
	for id in ["command_center", "lift", "storage", "smelter", "lab", "drone_hub"]:
		assert_int(open[id]).override_failure_message(id).is_equal(1)
