extends "res://tests/check_base.gd"
## Werkzeug (kein Check): fotografiert die Arena im echten Spiel zu verschiedenen Tageszeiten.
## Aufruf mit Fenster: res://tests/arena_views.tscn -- <Ordner> [nur]


func _ready() -> void:
	var args := OS.get_cmdline_user_args()
	var folder: String = args[0]
	var main := load_main(false, true)
	var player: Player = main.get_node("Player")
	var manager: EnemyManager = main.get_node("EnemyManager")
	var day: DayCycle = main.get_node("DayCycle")
	await frames(20)
	for k in 26:
		var angle := -PI * 0.5 + (k - 13) * 0.11
		var distance := 5.0 + (k * 7 % 5) * 1.7
		var type := EnemyManager.Type.RECRUIT
		if k % 7 == 3:
			type = EnemyManager.Type.SHIELD
		elif k % 9 == 4:
			type = EnemyManager.Type.SPEAR
		elif k % 11 == 6:
			type = EnemyManager.Type.MAGE
		manager.spawn(type, player.global_position + Vector3(cos(angle), 0.0, sin(angle)) * distance)
	var shots := {"1_morgen": [0.0, 0.0, 0.04], "2_mittag": [0.35, 90.0, 0.0], "3_abend": [0.86, 200.0, 0.1], "4_nacht": [1.0, 0.0, 0.12], "5_loge": [0.35, 0.0, 0.3]}
	for shot: String in shots:
		var info: Array = shots[shot]
		day.jump_to(info[0])
		main.get_node("Arena").colosseum.cheer(1.0 if shot != "2_mittag" else 0.2)
		player.camera_rig.set_yaw(deg_to_rad(info[1]))
		player.camera_rig.get_node("Pitch").rotation.x = info[2]
		await wait(0.7)
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png("%s/arena_%s.png" % [folder, shot])
	print("fps ", await measure_fps(1.5))
	get_tree().quit()
