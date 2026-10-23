# Порт SimulationTests (Unity).
extends GdUnitTestSuite


func test_frames_shorter_than_step_lose_no_ticks() -> void:
	var state := Mars.game()
	var simulation := Simulation.new(state, Mars.planet)
	for i in 100:
		simulation.advance(1.0 / 64) # 1.5625 с кадрами короче шага
	assert_int(state.tick).is_equal(78) # 1.5625 / 0.02 = 78.1
