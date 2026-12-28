extends "res://tests/check_base.gd"
## Check für alles rund um den Run: Narben und Speichern, Todes- und Siegesbildschirm, Hauptmenü,
## Kill-Serie und Hinweise.

## Eigene Datei pro Lauf, sonst stören sich zwei gleichzeitige Checks. Wird am Ende gelöscht.
var PATH := "user://m7_check_%d.json" % OS.get_process_id()

var _main: Node
var _player: Player
var _manager: EnemyManager
var _spawner: WaveSpawner
var _end: Node


func _ready() -> void:
	print("Check Run-Ende, Narben, Menü, Serie")
	for file: String in [PATH, PATH + ".runs"]:
		if FileAccess.file_exists(file):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(file))
	_main = load_main(false)
	Save.use_path(PATH)
	_player = _main.get_node("Player")
	_manager = _main.get_node("EnemyManager")
	_spawner = _main.get_node("WaveSpawner")
	_end = _main.get_node("DeathScreen")
	await frames(3)
	_check_scars()
	await _check_victory()
	await _check_death_fall()
	await _check_streak()
	await _check_menu()
	_check_model()
	for file: String in [PATH, PATH + ".runs"]:
		if FileAccess.file_exists(file):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(file))
	finish("M7")


## Tödlicher Treffer in Welle "wave" von diesem Gegnertyp.
func _die(type: int, wave: int) -> void:
	_spawner.wave = wave
	_manager.player_hit.emit(9999.0, type, Vector3.ZERO)


func _check_scars() -> void:
	_die(EnemyManager.Type.SPEAR, 2)
	check("Tod vor Welle 3: keine Narbe", Save.hatred() == 0 and Save.runs == 1 and _end.is_open())
	_main.start_run()
	_die(EnemyManager.Type.SPEAR, 5)
	check("Tod durch Speerkämpfer ab Welle 3: Narbe", Save.scar_count("spear") == 1 and Save.scars[0]["wave"] == 5 and Save.scars[0]["run"] == 2, str(Save.scars))
	check("Bestwelle gemerkt", Save.best["wave"] == 5)
	_main.start_run()
	_player.health.reset()
	_manager.player_hit.emit(50.0, EnemyManager.Type.SPEAR, Vector3.ZERO)
	check("Eine Narbe: 4 % weniger Schaden von Speerkämpfern", is_equal_approx(_player.health.maximum - _player.health.current, 48.0), "%.1f" % (_player.health.maximum - _player.health.current))
	_player.health.reset()
	_manager.player_hit.emit(50.0, EnemyManager.Type.RECRUIT, Vector3.ZERO)
	check("Andere Gegner unverändert", is_equal_approx(_player.health.maximum - _player.health.current, 50.0))
	for k in 7:
		_main.start_run()
		_die(EnemyManager.Type.SPEAR, 6)
	check("Höchstens 5 Narben pro Gegnertyp", Save.scar_count("spear") == 5 and is_equal_approx(Save.damage_factor("spear"), 0.8))
	_main.start_run()
	_player.favor.enabled = true
	_spawner.wave = 6
	var before := Save.hatred()
	_player.favor.emptied.emit()
	check("Gunst leer: eigener Bildschirm, keine Narbe", _end.is_open() and Save.hatred() == before)
	_player.favor.enabled = false
	# Neu laden, als wäre das Spiel neu gestartet.
	var scars := Save.scars.duplicate(true)
	Save.use_path(PATH)
	check("Nach Neustart des Spiels sind alle Narben noch da", Save.scars == scars and Save.runs == 10, "%d Narben, %d Runs" % [Save.scars.size(), Save.runs])
	var lines := FileAccess.get_file_as_string(PATH + ".runs").strip_edges().split("\n")
	var row: Variant = JSON.parse_string(lines[1])
	check("Run-Log: eine Zeile pro Run", lines.size() == 10 and row is Dictionary and row["cause"] == "spear" and row["new_scar"] == "spear", "%d Zeilen" % lines.size())


func _check_victory() -> void:
	_main.start_run()
	_spawner.wave = 8
	_main.get_node("BossFight").won.emit()
	check("Sieg: Bildschirm mit eigener Überschrift, Sieg gezählt", _end.is_open() and _end.get_node("%Title").text == Texts.t("victory_title") and Save.wins == 1)
	check("Sieg macht keine Narbe", Save.hatred() == 5)
	# Die Sperre läuft in echter Zeit, wait() in Spielzeit. Ist der PC ausgelastet, ist das nicht dasselbe.
	while Time.get_ticks_msec() - int(_end._opened_at) <= int(_end._restart_delay_ms):
		await get_tree().process_frame
	press_action("parry")
	var key := InputEventKey.new()
	key.physical_keycode = KEY_SPACE
	key.pressed = true
	Input.parse_input_event(key)
	await frames(4)
	check("Taste startet einen neuen Run", not _end.is_open() and not get_tree().paused)


func _check_death_fall() -> void:
	Settings.extras = true
	_main.start_run()
	_manager.spawn(EnemyManager.Type.RECRUIT, _player.global_position + Vector3(0.0, 0.0, -3.0))
	_die(EnemyManager.Type.RECRUIT, 4)
	await wait(0.3)
	check("Im echten Spiel fällt man erst um", not _end.is_open() and _player.is_stunned() and _manager.celebrating)
	var hits := {"n": 0}
	var count := func(_damage: float, _type: int, _from: Vector3) -> void: hits["n"] += 1
	_manager.player_hit.connect(count)
	await wait(2.2)
	check("Danach kommt der Todesbildschirm, niemand schlägt weiter zu", _end.is_open() and hits["n"] == 0)
	_manager.player_hit.disconnect(count)
	_main.start_run()
	await frames(3)
	check("Neuer Run: steht wieder, kann laufen", not _player.is_stunned() and not _manager.celebrating and _player.health.current == _player.health.maximum and _player.camera_rig.get_camera().rotation.length() < 0.01)


func _check_streak() -> void:
	var streak := _player.streak
	streak.reset()
	for k in 7:
		streak.add()
	check("7 Kills: noch keine Stufe", streak.tier == 0 and is_equal_approx(_player.sword.attack_speed(), 1.0))
	streak.add()
	check("8 Kills hintereinander: Stufe 1, 5 % schneller", streak.tier == 1 and is_equal_approx(_player.sword.attack_speed(), 1.05) and is_equal_approx(_player.rage.move_factor(), 1.05))
	for k in 112:
		streak.add()
	check("120 Kills: höchste Stufe, 25 % schneller", streak.tier == 5 and is_equal_approx(streak.tempo(), 1.25))
	await wait(streak.window() + 0.6)
	check("Ohne Kill endet die Serie", streak.count == 0 and streak.tier == 0 and streak.best == 120)
	Settings.extras = false
	streak.add()
	check("In alten Checks zählt keine Serie", streak.count == 0)


func _check_menu() -> void:
	var menu := _main.get_node("MainMenu")
	_manager.spawn(EnemyManager.Type.RECRUIT, Vector3(3.0, 0.0, 0.0))
	_main.open_menu()
	await frames(3)
	check("Hauptmenü: Arena leer, pausiert, Hände und Anzeigen weg", menu.is_open() and get_tree().paused and _manager.get_count() == 0 and not _main.get_node("HUD").visible)
	menu.show_view(1)
	await frames(2)
	check("Narben-Ansicht zeigt jede Narbe am Körper", menu._model.points.size() == Save.hatred())
	_main.get_node("PauseMenu").open(true)
	_main.get_node("PauseMenu").close()
	check("Einstellungen führen zurück ins Hauptmenü", menu.is_open() and get_tree().paused)
	menu._fight.pressed.emit()
	await frames(2)
	check("\"Enter the Arena\" startet den Run", not menu.is_open() and not get_tree().paused and _main.get_node("HUD").visible and _player.camera_rig.get_camera().current)


## Alle 30 Narben finden eine Stelle auf der Haut (nicht in der Luft).
func _check_model() -> void:
	Save.scars.clear()
	for type in Save.TYPES:
		for k in 5:
			Save.scars.append({"type": type, "run": 1, "wave": 5, "date": ""})
	var model := GladiatorModel.new()
	add_child(model)
	var good := 0
	for point in model.points:
		var axis := Vector2(point["pos"].x, point["pos"].z).length()
		if axis > 0.02 and axis < 0.42:
			good += 1
	check("Alle 30 Narben haben ihren Platz", model.points.size() == 30 and good == 30, "%d von %d" % [good, model.points.size()])
	# Dieselben Rekruten-Narben sieht man im Kampf an den eigenen Händen und Armen.
	var seen := []
	for count: int in [0, 2, 5]:
		Save.scars.clear()
		for k in count:
			Save.scars.append({"type": "recruit", "run": 1, "wave": 5, "date": ""})
		Save.changed.emit()
		var visible_scars := 0
		for k in WeaponModels.ARM_SCARS.size():
			var limb := _player.sword.get_node(String(WeaponModels.ARM_SCARS[k][0]))
			if limb.has_node("Scar%d" % k) and (limb.get_node("Scar%d" % k) as Node3D).visible:
				visible_scars += 1
		seen.append(visible_scars)
	check("Rekruten-Narben auch an den eigenen Armen (0, 2, 5)", seen == [0, 2, 5], str(seen))
	model.queue_free()
