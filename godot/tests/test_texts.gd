# Порт TextsTests (Unity); атлас шрифта TMP → глифы TTF.
extends GdUnitTestSuite


# Знака нет в TTF — в игре квадрат, а редактор этого не покажет.
func test_font_has_every_character() -> void:
	var script: GDScript = Texts
	var all := "0123456789:/+-" # таймер мм:сс, «есть/лимит» на HUD, знак энергии в меню стройки
	for p in script.get_property_list():
		var text = script.get(p.name)
		if text is Texts.Text:
			all += text.ru + text.en
	for path in ["res://assets/fonts/Exo2-Regular.ttf", "res://assets/fonts/Exo2-Bold.ttf"]:
		var font: FontFile = load(path)
		var missing := ""
		for c in all:
			if not font.has_char(c.unicode_at(0)) and not missing.contains(c):
				missing += c
		assert_str(missing).override_failure_message("нет в %s: %s" % [path, missing]).is_empty()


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
	assert_array([effect.call("suit"), effect.call("aerodynamics"), effect.call("backpack"), effect.call("double_hook")]) \
		.is_equal(["+30 HP, броня +10%", "Ветряки +25% энергии", "Рюкзак +15", "Крюков +1"])
