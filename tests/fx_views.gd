extends "res://tests/check_base.gd"
## Werkzeug (kein Check): fotografiert Effekte im echten Spiel (Schlag, Blut, Parade, Ulti, Dash).
## Aufruf mit Fenster: res://tests/fx_views.tscn -- <Ordner> [Waffe] [serie]
## Mit "neu": Tornado (einmal normal, einmal mit Feuer und Donnerschlag), Sichelwelle, Schockring, Alarm.
## Mit "serie": Bodenschlag, Erdspalt, Hammersprung, Himmelsfall und Konter in vielen kleinen Schritten.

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
	if args.has("neu"):
		await _new_things(player, manager, weapon)
		get_tree().quit()
		return
	if args.has("serie"):
		await _series(player, manager, weapon)
		get_tree().quit()
		return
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


func _series(player: Player, manager: EnemyManager, weapon: String) -> void:
	player.camera_rig.set_pitch(-0.06)
	manager.frozen = true
	player.global_position = Vector3(0.0, player.global_position.y, 10.0)
	player.camera_rig.set_yaw(0.0)
	await wait(0.3)
	_crowd(manager, player)
	for k in 3:
		press_action("attack")
		if k == 2:
			await _burst(weapon + "_a_schlag3", [0.05, 0.12, 0.12, 0.12, 0.15, 0.25])
		else:
			await wait(0.88)
	await wait(1.0)
	manager.clear()
	_crowd(manager, player)
	press_action("thrust")
	await _burst(weapon + "_b_rechts", [0.15, 0.25, 0.15, 0.1, 0.12, 0.2])
	await wait(1.2)
	player.global_position = Vector3(0.0, player.global_position.y, 10.0)
	manager.clear()
	_crowd(manager, player)
	press_action("ultimate")
	await _burst(weapon + "_c_ulti", [0.3, 0.4, 0.25, 0.1, 0.1, 0.2])
	await wait(1.6)
	player.global_position = Vector3(0.0, player.global_position.y, 10.0)
	manager.clear()
	_crowd(manager, player)
	player.sword._counter_left = 1.0
	manager.stun(0, 2.0, Vector2(player.global_position.x, player.global_position.z))
	press_action("attack")
	await _burst(weapon + "_d_konter", [0.1, 0.1, 0.08, 0.1, 0.12, 0.25])


func _new_things(player: Player, manager: EnemyManager, weapon: String) -> void:
	manager.frozen = true
	player.camera_rig.set_pitch(-0.02)
	player.global_position = Vector3(0.0, player.global_position.y, 11.0)
	player.camera_rig.set_yaw(0.0)
	await wait(0.3)
	_wide(manager, player)
	await wait(0.2)
	press_action("tornado")
	await _burst(weapon + "_n_tornado", [0.25, 0.4, 0.6, 0.7, 0.6, 0.3])
	manager.clear()
	for id: String in ["tornado_fire", "tornado_burst", "tornado_radius"]:
		player.upgrades.pick(id)
	player.cooldowns.finish("tornado")
	_wide(manager, player)
	await wait(0.4)
	press_action("tornado")
	await _burst(weapon + "_n_feuer", [0.4, 0.7, 0.9, 0.24, 0.08, 0.2])
	manager.clear()
	_crowd(manager, player)
	for k in 3:
		press_action("attack")
		if k == 2:
			await _burst(weapon + "_n_schlag3", [0.12, 0.1, 0.1, 0.1, 0.1, 0.15])
		else:
			await wait(0.6)
	manager.clear()
	manager.frozen = false
	for k in 5:
		manager.spawn(EnemyManager.Type.ARCHER, Vector3((k - 2) * 3.0, 0.0, -1.0), true)
	manager.spawn(EnemyManager.Type.SPEAR, Vector3(4.0, 0.0, 0.0), true)
	for k in 400:
		await get_tree().physics_frame
		if not manager.get_alarms().is_empty() and manager.get_alarms()[0]["share"] > 0.2:
			break
	await _burst(weapon + "_n_alarm", [0.02, 0.2, 0.2, 0.2])


func _wide(manager: EnemyManager, player: Player) -> void:
	for k in 44:
		var row := k / 11
		manager.spawn([0, 0, 2, 0][k % 4], player.global_position + Vector3((k % 11 - 5) * 1.4, 0.0, -5.5 - row * 2.6), true)


func _crowd(manager: EnemyManager, player: Player) -> void:
	for k in 24:
		var row := k / 6
		var type: int = [0, 0, 2, 0, 0, 5][k % 6] if row > 0 else 0
		manager.spawn(type, player.global_position + Vector3((k % 6 - 2.5) * 1.3, 0.0, -2.2 - row * 1.9), true)


## Wartet nacheinander die angegebenen Sekunden und macht jedes Mal ein Bild.
func _burst(shot: String, gaps: Array) -> void:
	for k in gaps.size():
		await wait(gaps[k])
		await _shoot("%s_%d" % [shot, k])


func _ring(manager: EnemyManager, player: Player, count: int) -> void:
	for k in count:
		var angle := player.camera_rig.get_yaw() + PI * 0.5 + deg_to_rad((k - count * 0.5) * 11.0)
		var type: int = [0, 0, 2, 0, 0, 3, 0][k % 7]
		manager.spawn(type, player.global_position + Vector3(cos(angle), 0.0, -sin(angle)) * (2.2 + (k % 3) * 0.9), true)


func _shoot(shot: String) -> void:
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("%s/fx_%s.png" % [_folder, shot])
