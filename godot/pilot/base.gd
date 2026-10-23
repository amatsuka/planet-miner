# Пилот G1: база MarsBase в Godot как в MarsBase.unity. Оси Unity → Godot: z меняет знак.
# Касание или клик — 3D ↔ 2D со сплющиванием, без анимации. В углу — FPS и площадка.
# Аргументы после «--»: --flat — сразу 2D; --shot=<png> — снять кадр и выйти.
extends Node3D

const PALETTE := preload("res://assets/materials/M_Palette.tres")
const MOUTH := Vector3(7.67, 0, 7.67) # участок лифта из mars.asset
const DISTANCE := 40.0

var platform := "stub" # подпись отладочная — латиницей мимо Texts, как DebugMenu
var _on_sdk := JavaScriptBridge.create_callback(_sdk_ready) # ссылку держать, иначе колбэк соберут
var _flat := false


func _ready() -> void:
	_paint($MarsBase)
	$MarsBase.find_child("Vehicles").visible = false # дроны и ровер — до M5 выключены, как в Unity
	$Sun.look_at_from_position(Vector3.ZERO, Vector3(0.2377, -0.766, 0.5972))
	var args := OS.get_cmdline_user_args()
	_set_flat("--flat" in args)
	_platform()
	for arg in args:
		if arg.begins_with("--shot="):
			for i in 10:
				await get_tree().process_frame
			await RenderingServer.frame_post_draw
			get_viewport().get_texture().get_image().save_png(arg.trim_prefix("--shot="))
			get_tree().quit()


func _process(_delta: float) -> void:
	$Hud/Info.text = "FPS %d · %s · %s" % [Engine.get_frames_per_second(), "2D" if _flat else "3D", platform]


func _unhandled_input(event: InputEvent) -> void:
	if (event is InputEventMouseButton or event is InputEventScreenTouch) and event.pressed:
		_set_flat(not _flat)


func _set_flat(on: bool) -> void:
	_flat = on
	RenderingServer.global_shader_parameter_set("df_cut_z", MOUTH.z)
	RenderingServer.global_shader_parameter_set("df_depth_squash", 0.95 if on else 0.0)
	if on: # камера 2D смотрит вдоль −z; земля — на четверти кадра сверху (strip 0.25)
		$Camera.transform = Transform3D(Basis.IDENTITY, MOUTH + Vector3(0, -$Camera.size / 4, DISTANCE))
	else:
		$Camera.look_at_from_position(Vector3(24.495, 20, 24.495), Vector3.ZERO)


# Мост к SDK Яндекса: sdk.js подключён в <head> пресета Web; без него (локальный веб, редактор) — заглушка.
func _platform() -> void:
	if OS.has_feature("web") and JavaScriptBridge.eval("typeof YaGames !== 'undefined'", true):
		platform = "SDK..."
		JavaScriptBridge.get_interface("YaGames").init().then(_on_sdk)
	else:
		print("[Platform] без SDK — заглушка")


func _sdk_ready(args: Array) -> void:
	var ysdk: JavaScriptObject = args[0]
	platform = "SDK, lang " + str(ysdk.environment.i18n.lang)
	ysdk.features.LoadingAPI.ready()
	print("[Platform] LoadingAPI.ready, ", platform)


func _paint(node: Node) -> void:
	var mesh := node as MeshInstance3D
	if mesh:
		for i in mesh.mesh.get_surface_count():
			var material := mesh.mesh.surface_get_material(i)
			if material and material.resource_name == "M_Palette":
				mesh.set_surface_override_material(i, PALETTE)
	for child in node.get_children():
		_paint(child)
