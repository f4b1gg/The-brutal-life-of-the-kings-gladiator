extends "res://tests/check_base.gd"
## Automatischer Check für Meilenstein M1 (KONZEPT §10): 100 Gegner verfolgen den Spieler.
## Prüft: Gegner kommen aus den Toren, 100 gleichzeitig, keine Klumpen, niemand steckt in
## Spieler, Säule oder Mauer, Rekruten umzingeln den Spieler, Magier halten Abstand und stehen
## nicht in der Menge,
## Rechenzeit der Physik. Mit Fenster zusätzlich: Bildrate mit 100 Gegnern und Screenshot mit F4-Anzeige.
##
## Start mit der Konsolen-Version von Godot (im Projektordner):
##   nur Logik, ohne Fenster:  <Godot>_console.exe --headless --path . res://tests/m1_check.tscn
##   mit Fenster und Bildern:  <Godot>_console.exe --path . res://tests/m1_check.tscn

func _ready() -> void:
	await _run(load_main(false, true)) # keine Wellen, Spieler unverwundbar (der Strom kommt unten an)
	finish("M1-CHECK")


func _run(main: Node) -> void:
	var manager: EnemyManager = main.get_node("EnemyManager")
	var spawner = main.get_node("EndlessSpawner")
	var arena = main.get_node("Arena")
	var player: CharacterBody3D = main.get_node("Player")
	var rig: CameraRig = player.get_node("CameraRig")
	var stats: Label = main.get_node("HUD/DebugStats")
	spawner.use_perf_test() # 100 Gegner, unabhängig von der Spielphase
	spawner.enabled = true # endloser Gegnerstrom (seit M4 im Spiel aus)
	var max_alive: int = spawner.max_alive
	var radius := manager.get_radius()

	print("--- F4-Anzeige ---")
	var f4 := InputEventKey.new()
	f4.physical_keycode = KEY_F4
	f4.pressed = true
	check("F4 -> debug_stats", InputMap.event_is_action(f4, "debug_stats"))

	print("--- Gegner kommen aus den Toren ---")
	await wait(1.0)
	check("Nach 1 s sind Gegner da", manager.get_count() > 0, "%d Gegner" % manager.get_count())
	var spawn_points: Array[Vector3] = arena.get_spawn_points(Balance.get_float("m1_stream.spawn_inset"))
	var all_near_gate := true
	for pos in manager.get_positions():
		var nearest := INF
		for point in spawn_points:
			nearest = minf(nearest, pos.distance_to(Vector2(point.x, point.z)))
		if nearest > 5.0:
			all_near_gate = false
	check("Alle neuen Gegner stehen noch nah an einem Tor", all_near_gate)

	print("--- 100 Gegner ---")
	spawner.spawn_interval = 0.03 # schneller auffüllen, damit der Test nicht ewig dauert
	var waited := 0.0
	while manager.get_count() < max_alive and waited < 15.0:
		await wait(0.25)
		waited += 0.25
	check("%d Gegner gleichzeitig" % max_alive, manager.get_count() == max_alive, "%d" % manager.get_count())
	var mages := manager.get_count(EnemyManager.Type.MAGE)
	var max_mages := Balance.get_int("m1_stream.perf_test.max_mages")
	check("Magier dabei (1 bis %d)" % max_mages, mages >= 1 and mages <= max_mages, "%d Magier" % mages)
	await wait(2.0)
	check("Strom hört bei %d auf" % max_alive, manager.get_count() == max_alive, "%d" % manager.get_count())

	print("--- Nach 12 s Verfolgen ---")
	await wait(10.0)
	# Rechenzeit der Gegner-Logik, in jedem der nächsten 120 Takte einzeln gemessen.
	# Der Median ist der typische Wert. Einzelne Ausreißer, z. B. weil andere Programme
	# gerade rechnen, verfälschen ihn nicht so wie einen Durchschnitt.
	var samples: Array[float] = []
	for i in 120:
		await get_tree().physics_frame
		samples.append(manager.last_update_ms)
	samples.sort()
	var logic_ms := samples[samples.size() / 2]
	var logic_worst := samples[samples.size() - 1]

	var positions := manager.get_positions()
	var types := manager.get_types()
	var player_pos := Vector2(player.global_position.x, player.global_position.z)
	var half: Vector2 = arena.get_half_size()
	var pillars: Array[Vector3] = arena.get_pillar_circles()
	var player_radius := Balance.get_float("player.body_radius")

	var outside := 0
	var in_pillar := 0
	var in_player := 0
	for pos in positions:
		if pow(pos.x / half.x, 2.0) + pow(pos.y / half.y, 2.0) > 1.0:
			outside += 1
		for circle in pillars:
			if pos.distance_to(Vector2(circle.x, circle.y)) < circle.z + radius - 0.02:
				in_pillar += 1
		if pos.distance_to(player_pos) < player_radius + radius - 0.02:
			in_player += 1
	check("Kein Gegner hinter der Mauer", outside == 0, "%d" % outside)
	check("Kein Gegner in einer Säule", in_pillar == 0, "%d" % in_pillar)
	check("Kein Gegner im Spieler", in_player == 0, "%d" % in_player)

	var worst_overlap := 0.0
	var overlapping_pairs := 0
	for i in positions.size():
		for j in range(i + 1, positions.size()):
			var overlap := radius * 2.0 - positions[i].distance_to(positions[j])
			if overlap > 0.05:
				overlapping_pairs += 1
			worst_overlap = maxf(worst_overlap, overlap)
	check("Keine Klumpen: Gegner überlappen höchstens 10 cm", worst_overlap < 0.10, "stärkste Überlappung %.1f cm, %d Paare über 5 cm" % [worst_overlap * 100.0, overlapping_pairs])

	var close_recruits := 0
	var mage_total := 0
	var mages_in_band := 0
	var stop_distance := radius + player_radius + Balance.get_float("steering.contact_gap")
	var band_min := Balance.get_float("enemies.mage.keep_distance_min")
	var band_max := Balance.get_float("enemies.mage.keep_distance_max")
	for i in positions.size():
		var distance := positions[i].distance_to(player_pos)
		if types[i] == EnemyManager.Type.RECRUIT and distance < stop_distance + 1.0:
			close_recruits += 1
		if types[i] == EnemyManager.Type.MAGE:
			mage_total += 1
			if distance > band_min - 1.0 and distance < band_max + 1.0:
				mages_in_band += 1
	check("Rekruten umzingeln den Spieler", close_recruits >= 6, "%d Rekruten in Nahkampf-Reichweite" % close_recruits)
	check("Magier halten %.0f–%.0f m Abstand" % [band_min, band_max], mage_total > 0 and mages_in_band >= ceili(mage_total * 0.75), "%d von %d" % [mages_in_band, mage_total])
	# Fabi (M2-Test 2): Magier stehen nie in der Gruppe, sondern dahinter.
	var avoid := Balance.get_float("enemies.mage.crowd_avoid_radius")
	var mages_clear := 0
	for i in positions.size():
		if types[i] != EnemyManager.Type.MAGE:
			continue
		var nearest := INF
		for j in positions.size():
			if types[j] == EnemyManager.Type.RECRUIT:
				nearest = minf(nearest, positions[i].distance_to(positions[j]))
		if nearest >= avoid * 0.5:
			mages_clear += 1
	check("Magier stehen nicht in der Menge (nächster Rekrut ≥ %.1f m)" % (avoid * 0.5), mage_total > 0 and mages_clear >= ceili(mage_total * 0.75), "%d von %d" % [mages_clear, mage_total])
	check("Gegner-Logik mit %d Gegnern unter 4 ms pro Takt (Median)" % max_alive, logic_ms < 4.0, "Median %.2f ms, schlechtester Takt %.2f ms, Budget pro Takt 16,7 ms" % [logic_ms, logic_worst])

	print("--- Spieler läuft weg, Gegner folgen ---")
	rig.set_yaw(deg_to_rad(90.0)) # Blick nach Westen
	Input.action_press("move_forward")
	await wait(2.0)
	Input.action_release("move_forward")
	await wait(3.0)
	player_pos = Vector2(player.global_position.x, player.global_position.z)
	positions = manager.get_positions()
	types = manager.get_types()
	close_recruits = 0
	for i in positions.size():
		if types[i] == EnemyManager.Type.RECRUIT and positions[i].distance_to(player_pos) < stop_distance + 1.0:
			close_recruits += 1
	check("Rekruten holen den Spieler wieder ein", close_recruits >= 6, "%d in Reichweite" % close_recruits)

	if not is_windowed():
		print("(ohne Fenster: Bildrate und Screenshot übersprungen)")
		return

	print("--- Bildrate und Screenshot ---")
	# Zu den Magiern drehen, leicht nach unten schauen: Menge vorne, Magier dahinter.
	var mage_center := Vector2.ZERO
	for i in positions.size():
		if types[i] == EnemyManager.Type.MAGE:
			mage_center += positions[i]
	mage_center /= maxf(1.0, float(mage_total))
	var to_mages := mage_center - player_pos
	rig.set_yaw(atan2(-to_mages.x, -to_mages.y))
	rig.set_pitch(deg_to_rad(-6.0))
	stats.visible = true
	await wait(1.0)
	var fps: float = await measure_fps(3.0)
	check("Bildrate mit %d Gegnern mindestens 60 FPS" % max_alive, fps >= 58.0, "%.0f FPS" % fps)
	await save_screenshot(Time.get_date_string_from_system() + "_m1_100-gegner.png")
