extends "res://tests/check_base.gd"
## Werkzeug (kein Check): fotografiert den Riesen im Spiel. Aufruf mit Fenster: res://tests/giant_views.tscn -- <Ordner>

var _folder: String


func _ready() -> void:
	_folder = OS.get_cmdline_user_args()[0]
	var main := load_main(false, true)
	Settings.extras = true
	var player: Player = main.get_node("Player")
	var manager: EnemyManager = main.get_node("EnemyManager")
	main.get_node("DayCycle").jump_to(0.93)
	main.get_node("BossFight").enabled = true
	main.get_node("BossFight").start(0.2)
	player.camera_rig.set_pitch(0.12)
	await wait(1.6)
	await _shoot("1_tor")
	await wait(1.9)
	await _shoot("2_kommt")
	await wait(1.2)
	await _shoot("3_bruellt")
	var index := manager.get_boss_index()
	var brain: GiantBrain = manager._giant
	player.global_position = Vector3(manager.get_positions()[index].x, 0.0, manager.get_positions()[index].y + 4.4)
	player.camera_rig.set_pitch(0.2)
	if OS.get_cmdline_user_args().has("neu"):
		await _new_moves(main, player, manager, brain)
		return
	var seen := {}
	for k in 2400:
		await get_tree().physics_frame
		var key: String = GiantBrain.Act.keys()[brain.act]
		var late := 1.0 - brain._time / brain._length
		if brain.act in [GiantBrain.Act.SWING, GiantBrain.Act.STOMP, GiantBrain.Act.THROW]:
			for at: float in [0.55, 0.88]:
				var shot := "%s_%d" % [key.to_lower(), int(at * 100)]
				if late >= at and not seen.has(shot):
					seen[shot] = true
					await _shoot("4_" + shot)
		if brain.act == GiantBrain.Act.SWING_END and late > 0.15 and not seen.has("nach"):
			seen["nach"] = true
			await _shoot("5_schwung_danach")
		if brain._rocks.size() > 0 and not seen.has("fels") and brain._rocks[0]["time"] > 0.4:
			seen["fels"] = true
			await _shoot("6_fels_fliegt")
		if seen.size() >= 5 and not seen.has("weg"):
			seen["weg"] = true
			player.global_position = Vector3(0.0, 0.0, 11.0)
			player.camera_rig.set_pitch(0.02)
		if seen.size() >= 9:
			break
	index = manager.get_boss_index()
	manager.hit(PackedInt32Array([index]), 99999.0, 0.0, PackedVector2Array([Vector2(player.global_position.x, player.global_position.z)]))
	await wait(1.6)
	await _shoot("7_faellt")
	await wait(1.5)
	await _shoot("8_tot")
	print("gesehen: ", seen.keys())
	get_tree().quit()


func _shoot(shot: String) -> void:
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("%s/giant_%s.png" % [_folder, shot])


## Haltung, goldene Bodenwelle, Sprung, Zusammenbruch, Gnadenstoß (Fabi 2026-12-28).
func _new_moves(main: Node, player: Player, manager: EnemyManager, brain: GiantBrain) -> void:
	main.get_node("BossFight").phase = BossFight.Phase.FIGHTING
	brain.stance = 52.0
	for data: Array in [[GiantBrain.Act.WAVE, 8.0, "7_welle"], [GiantBrain.Act.LEAP, 13.0, "8_sprung"], [GiantBrain.Act.THROW, 11.0, "9_fels"]]:
		brain.forced = data[0]
		await _until(func() -> bool: return brain.act == GiantBrain.Act.WALK, 8.0)
		_stand(player, manager, data[1])
		brain._wait = 0.05
		await _until(func() -> bool: return brain.act == data[0], 2.0)
		_stand(player, manager, data[1])
		await wait(brain._length * 0.8)
		await _shoot(data[2] + "_a")
		await wait(0.35 if data[0] != GiantBrain.Act.LEAP else 0.6)
		await _shoot(data[2] + "_b")
		await wait(0.5)
	_stand(player, manager, 4.5)
	manager.shake_boss(500.0)
	await wait(0.8)
	await _shoot("10_zusammenbruch")
	_stand(player, manager, 4.0)
	await wait(0.4)
	press_action("attack")
	await wait(0.3)
	await _shoot("11_gnadenstoss_a")
	await wait(0.15)
	await _shoot("11_gnadenstoss_b")
	await wait(0.4)
	await _shoot("11_gnadenstoss_c")
	get_tree().quit()


func _stand(player: Player, manager: EnemyManager, distance: float) -> void:
	var pos := manager.get_positions()[manager.get_boss_index()]
	var out := -pos.normalized() if pos.length() > 1.0 else Vector2(0.0, 1.0)
	var spot := pos + out * distance
	player.global_position = Vector3(spot.x, 0.0, spot.y)
	player.velocity = Vector3.ZERO
	player.camera_rig.set_yaw(atan2(out.x, out.y))
	player.camera_rig.set_pitch(0.12)


func _until(condition: Callable, seconds: float) -> void:
	var left := seconds
	while left > 0.0 and not condition.call():
		await get_tree().physics_frame
		left -= 1.0 / 60.0
