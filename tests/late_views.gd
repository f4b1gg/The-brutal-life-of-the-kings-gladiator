extends "res://tests/check_base.gd"
## Werkzeug (kein Check): Bilder vom Umbau nach dem dritten Playtest.
## Aufruf mit Fenster: res://tests/late_views.tscn -- <Ordner> <teil>
##   kit    Waffenwahl, Fähigkeiten-Leiste, Karten mit Tausch, Pausenmenü mit Build
##   riese  Betäubungsschrei in Schritten, betäubt
##   elite  Champion aus der Nähe, in der Menge, Blutmond

var _folder: String
var _main: Node
var _player: Player
var _manager: EnemyManager


func _ready() -> void:
	var args := OS.get_cmdline_user_args()
	_folder = args[0]
	Save.use_path("user://late_views_%s.json" % args[1])
	Save.wipe()
	_main = load_main(false, true, false, true)
	Settings.extras = true
	_player = _main.get_node("Player")
	_manager = _main.get_node("EnemyManager")
	await wait(0.6)
	match args[1]:
		"kit":
			await _kit()
		"riese":
			await _giant()
		"elite":
			await _elite()
	Save.wipe()
	get_tree().quit()


func _kit() -> void:
	Settings.weapon = "hammer"
	_main.get_node("WeaponSelect").open()
	await wait(0.8)
	await _shoot("kit_waffenwahl")
	_main.get_node("WeaponSelect").close()
	_player.equip("hammer")
	for id: String in ["hammer_fissure", "hammer_gravity", "corpse_blast", "counter_art", "hammer_damage", "attack_speed"]:
		_player.upgrades.pick(id)
	_player.upgrades.pick("hammer_fissure")
	await wait(0.6)
	await _shoot("kit_leiste")
	_player.upgrades.pick("jupiter")
	var screen := _main.get_node("LevelUpScreen")
	seed(4)
	_player.experience.grant_level_ups(2)
	await wait(0.8)
	screen._show_cards(PackedStringArray(["hammer_storm", "hammer_gravity", "hammer_radius"]))
	await wait(0.5)
	await _shoot("kit_karten")
	screen.choose(0)
	await wait(0.8)
	await _shoot("kit_tausch")
	screen.back()
	screen.close()
	_player.experience.pending = 0
	_main.get_node("PauseMenu").open(false)
	await wait(0.6)
	await _shoot("kit_pause")


func _giant() -> void:
	_player.equip("hammer")
	_main.get_node("DayCycle").jump_to(1.0)
	_player.global_position = Vector3(0.0, 0.0, 3.0)
	_manager.spawn(EnemyManager.Type.GIANT, Vector3(0.0, 0.0, -6.0), true)
	for k in 40:
		_manager.spawn(EnemyManager.Type.RECRUIT, Vector3(-14.0 + (k % 14) * 2.1, 0.0, -9.0 - 1.7 * (k / 14)))
	var brain := _manager._giant
	brain._facing = PI
	brain.act = GiantBrain.Act.WALK
	brain.forced = GiantBrain.Act.BELLOW
	brain._wait = 0.0
	_player.camera_rig.set_yaw(0.0)
	_player.camera_rig.set_pitch(deg_to_rad(2.0))
	for k in 200:
		if brain.act == GiantBrain.Act.BELLOW:
			break
		await get_tree().physics_frame
	for k in 4:
		await wait(0.3)
		await _shoot("riese_%d_luft" % k)
	for k in 200:
		if brain.act == GiantBrain.Act.BELLOW_END:
			break
		await get_tree().physics_frame
	for k in 4:
		await wait(0.07 if k < 2 else 0.35)
		await _shoot("riese_%d_schrei" % (4 + k))


func _elite() -> void:
	_player.equip("schwert")
	_main.get_node("DayCycle").jump_to(0.4)
	_manager.frozen = true
	_player.camera_rig.set_yaw(0.0)
	var here := _player.global_position
	for k in 2:
		_manager.spawn(EnemyManager.Type.CHAMPION, here + Vector3(-0.9 + 1.8 * k, 0.0, -3.6), true)
	_manager.spawn(EnemyManager.Type.RECRUIT, here + Vector3(-2.6, 0.0, -3.6), true)
	_manager.spawn(EnemyManager.Type.RECRUIT, here + Vector3(2.6, 0.0, -3.6), true)
	await wait(0.6)
	await _shoot("elite_1_nah")
	_manager.frozen = false
	for k in 60:
		if _manager.get_attack_info(0)["flashing"]:
			break
		await wait(0.05)
	await _shoot("elite_2_ausholen")
	_manager.clear()
	for k in 70:
		_manager.spawn(EnemyManager.Type.CHAMPION if k % 14 == 5 else (EnemyManager.Type.SHIELD if k % 9 == 2 else EnemyManager.Type.RECRUIT), here + Vector3(-13.0 + (k % 14) * 2.0, 0.0, -6.0 - 1.8 * (k / 14)))
	await wait(0.7)
	await _shoot("elite_3_menge")
	Settings.mode = "endless"
	_main.endless.active = true
	_main.endless._player = _player
	_main.endless.forced_event = "blood"
	_main.endless.surge = 6
	_main.endless.time = 185.0
	_main.endless._next_surge()
	await wait(1.9)
	await _shoot("elite_4_blutmond")


func _shoot(title: String) -> void:
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("%s/%s.png" % [_folder, title])
