# Порт TextsTests (Unity), кроме атласа шрифта — он с видом (G3).
extends GdUnitTestSuite


func test_every_building_has_name() -> void:
	for building in Mars.planet.buildings:
		assert_object(Texts.building_name(building.id)).override_failure_message(building.id).is_not_null()


func test_every_tech_has_name() -> void:
	for tech in Mars.planet.techs:
		assert_object(Texts.tech_name(tech.id)).override_failure_message(tech.id).is_not_null()


func test_every_unit_has_name() -> void:
	for unit in Mars.planet.units:
		assert_object(Texts.unit_name(unit.id)).override_failure_message(unit.id).is_not_null()


func test_tech_effect_takes_numbers_from_modifiers() -> void: # решение 10.10.2026: числа — из TechDef
	for tech in Mars.planet.techs:
		assert_object(Texts.tech_effect_text(tech.id)).override_failure_message(tech.id).is_not_null()
		assert_str(Texts.tech_effect(tech)).override_failure_message(tech.id).not_contains("{")
	var effect := func(id: String) -> String: return Texts.tech_effect(Mars.planet.techs[Mars.tech(id)])
	assert_array([effect.call("suit"), effect.call("aerodynamics"), effect.call("backpack")]) \
		.is_equal(["+30 HP, броня +10%", "Ветряки +25% энергии", "Рюкзак +15"])
