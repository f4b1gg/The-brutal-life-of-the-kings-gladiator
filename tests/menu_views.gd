extends "res://tests/check_base.gd"
## Werkzeug (kein Check): fotografiert Menüs, Narben, Serie, Hinweise und Run-Ende.
## Aufruf mit Fenster: res://tests/menu_views.tscn -- <Ordner>

var _folder: String


func _ready() -> void:
	_folder = OS.get_cmdline_user_args()[0]
	Save.use_path("user://menu_views.json")
	Save.wipe()
	var main := load_main(false, false)
	Settings.extras = true
	for scar: Array in [["recruit", 3], ["recruit", 5], ["spear", 4], ["recruit", 6], ["mage", 7], ["giant", 8], ["shield", 4], ["spear", 8], ["giant", 8], ["mage", 5]]:
		Save.runs += 1
		Save.add_scar(scar[0], scar[1])
	Save.best = {"wave": 8, "kills": 312, "streak": 47}
	var menu := main.get_node("MainMenu")
	main.open_menu()
	await wait(1.2)
	await _shoot("1_titel")
	menu.show_view(1)
	await wait(1.6)
	await _shoot("2_narben_vorne")
	menu._turn = PI
	await wait(1.2)
	await _shoot("3_narben_hinten")
	menu._turn = -1.2
	await wait(1.2)
	await _shoot("3_narben_seite")
	menu.show_view(2)
	await wait(1.4)
	await _shoot("4_steuerung")
	menu.show_view(0)
	main.get_node("PauseMenu").open(true)
	await wait(0.6)
	await _shoot("5_einstellungen")
	main.get_node("PauseMenu").close()
	menu.close()
	main.start_run()
	var player: Player = main.get_node("Player")
	var manager: EnemyManager = main.get_node("EnemyManager")
	await wait(0.8)
	await _shoot("6_hinweis")
	main.get_node("DayCycle").jump_to(0.35)
	for weapon: String in ["schild", "hammer", "schwert"]:
		player.equip(weapon)
		await wait(0.3)
		await _shoot("6_arme_" + weapon)
	main.get_node("DayCycle").jump_to(0.6)
	for k in 26:
		manager.spawn(EnemyManager.Type.RECRUIT, Vector3(-8.0 + (k % 9) * 2.0, 0.0, player.global_position.z - 5.0 - 1.6 * (k / 9)))
	for k in 27:
		player.streak.add()
	await wait(0.3)
	await _shoot("7_serie")
	main.get_node("WaveSpawner").wave = 5
	manager.player_hit.emit(500.0, EnemyManager.Type.SPEAR, Vector3.ZERO)
	await wait(0.8)
	await _shoot("8_sturz")
	await wait(1.6)
	await _shoot("9_tod")
	main.start_run()
	main.get_node("WaveSpawner").wave = 8
	main._finish_run("victory", Texts.t("victory_title"))
	await wait(6.0)
	await _shoot("10_sieg")
	main.start_run()
	main.get_node("PauseMenu").open()
	await wait(0.4)
	await _shoot("11_pause")
	get_tree().quit()


func _shoot(shot: String) -> void:
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("%s/menu_%s.png" % [_folder, shot])
