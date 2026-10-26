# Бот экономики (PROJECT_FACTS §9): партия на настоящих системах проходит фазу 1 GDD §13 до ЦК 2.
extends GdUnitTestSuite


func test_bot_plays_phase_one_to_command_center_2() -> void:
	var bot := EconomyBot.new(Mars.planet, 7)
	bot.steps = EconomyBot.PHASE_1
	var result := bot.play()
	assert_str(result.stuck).is_empty()
	assert_int(result.steps.size()).is_equal(EconomyBot.PHASE_1.size())
	assert_float(result.end).is_less(EconomyBot.LIMIT / 60.0)
	assert_int(bot.avatar_ore).is_greater(0)
	assert_int(bot.state.mined).is_greater(0) # шахтёры
	assert_int(bot.state.hauled).is_greater(0) # грузовые
	assert_int(bot.state.units.filter(func(u: GameState.Unit) -> bool: return Mars.planet.units[u.def].id == "lift_drone").size()).is_equal(1)
