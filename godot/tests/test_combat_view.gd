## Вид боя M6, шаг 1 (GDD §8, §10, `docs/art/README.md` §9, §10): сцена main — gdUnit4 scene_runner без окна.
## Состояние ставится руками, виды зовутся сразу — без тиков между ними, чтобы штрих и вспышка не погасли.
extends GdUnitTestSuite


func test_enemy_hp_flash_shot_dead_avatar_and_health_are_shown() -> void:
	var runner := scene_runner("res://game/main.tscn")
	var session: GameSession = runner.scene()
	var state := session.state
	var mine: MineView = session.get_node("Mine")
	var avatar: AvatarView = session.get_node("Avatar")
	var hud: HudView = session.get_node("UI/Hud")
	var a := state.avatar
	AvatarInMine.enter(state, session.planet)
	var e := GameState.Enemy.new()
	e.scale = 1
	e.hp = 30
	e.pos = Vector2(3, 5)
	state.enemies.append(e)
	mine.sync()
	assert_int(mine._enemies.size()).is_equal(1)
	var node := mine._enemies[0]
	assert_vector(node.position).override_failure_message("центр бокса жука").is_equal_approx(
		Vector3(3.45, -5.3, 0), Vector3.ONE * 0.001)
	assert_bool(node.get_node("Hp").visible).override_failure_message("целый — без HP").is_false()

	e.hp = 13
	e.hit_tick = state.tick
	mine.sync()
	var hp: Node3D = node.get_node("Hp")
	assert_bool(hp.visible).is_true()
	assert_int(hp.get_children().filter(func(s: Node3D) -> bool: return s.visible).size()) \
		.override_failure_message("13 из 30 — 3 сегмента из 5").is_equal(3)
	assert_object((node.get_node("Body") as MeshInstance3D).material_override).override_failure_message("вспышка") \
		.is_same(mine._white)

	a.shot = Vector2(10, 5)
	a.shot_tick = state.tick
	mine.sync()
	assert_bool(mine._shot.visible).is_true()

	state.enemies.clear()
	a.respawn = 3
	mine.sync()
	avatar.sync()
	hud.sync()
	assert_int(mine._enemies.size()).is_equal(0)
	assert_bool(avatar.visible).override_failure_message("погибший не виден").is_false()
	assert_str((hud.get_node("Avatar/Label") as Label).text).starts_with(str(Texts.health))
