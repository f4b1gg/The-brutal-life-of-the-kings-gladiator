extends "res://tests/check_base.gd"
## Werkzeug (kein Check): fotografiert Effekte im echten Spiel (Schlag, Blut, Parade, Ulti, Dash).
## Aufruf mit Fenster: res://tests/fx_views.tscn -- <Ordner> [Waffe]

var _folder: String


func _ready() -> void:
	var args := OS.get_cmdline_user_args()
	_folder = args[0]
	var weapon := args[1] if args.size() > 1 else "schwert"
	var main := load_main(false, true)
	Settings.extras = true
	var player: Player = main.get_node("Player")
	var manager: EnemyManager = main.get_node("EnemyManager")
	player.equip(weapon)
	main.get_node("DayCycle").jump_to(0.5)
	await frames(20)
	player.camera_rig.set_pitch(-0.16)
	_ring(manager, player, 14)
	await wait(0.5)
	press_action("attack")
	await wait(0.13)
	await _shoot(weapon + "_1_schlag")
	await wait(0.1)
	await _shoot(weapon + "_2_schlag")
	await wait(0.6)
	for k in 5:
		press_action("attack")
		await wait(0.56)
	press_action("attack")
	await wait(0.17)
	await _shoot(weapon + "_3_kills")
	await wait(1.0)
	await _shoot(weapon + "_4_danach")
	manager.clear()
	_ring(manager, player, 14)
	for k in 200:
		await get_tree().physics_frame
		var soon := false
		for i in manager.get_count():
			var info := manager.get_attack_info(i)
			if info["state"] == EnemyManager.AttackState.WINDUP and info["time_left"] < 0.12:
				soon = true
		if soon:
			press_action("parry")
			break
	await wait(0.15)
	await _shoot(weapon + "_5_parade")
	await wait(0.6)
	press_action("thrust")
	await wait(0.1)
	await _shoot(weapon + "_6_dash")
	await wait(0.6)
	_ring(manager, player, 20)
	press_action("ultimate")
	await wait(0.35)
	await _shoot(weapon + "_7_ulti")
	await wait(2.35)
	await _shoot(weapon + "_8_ulti")
	print("fps ", await measure_fps(1.0))
	get_tree().quit()


func _ring(manager: EnemyManager, player: Player, count: int) -> void:
	for k in count:
		var angle := player.camera_rig.get_yaw() + PI * 0.5 + deg_to_rad((k - count * 0.5) * 11.0)
		var type: int = [0, 0, 2, 0, 0, 3, 0][k % 7]
		manager.spawn(type, player.global_position + Vector3(cos(angle), 0.0, -sin(angle)) * (2.2 + (k % 3) * 0.9), true)


func _shoot(shot: String) -> void:
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("%s/fx_%s.png" % [_folder, shot])
