extends "res://tests/check_base.gd"
## Werkzeug (kein Check): Wie viele Gegner verträgt das Spiel? Füllt die Arena auf 100, 200, 300 und 400
## und misst Bilder pro Sekunde, Rechenzeit pro Takt (Physik) und Zeichenzeit. Mit Fenster starten:
##   res://tests/crowd_perf.tscn -- [Anzahl ...]
## Der Spieler steht mitten in der Menge und schlägt um sich, wer stirbt, kommt sofort neu.

const MOST := {EnemyManager.Type.MAGE: 6, EnemyManager.Type.SHIELD: 40, EnemyManager.Type.SPEAR: 8, EnemyManager.Type.ARCHER: 9}


func _ready() -> void:
	var counts: Array[int] = []
	for arg in OS.get_cmdline_user_args():
		counts.append(int(arg))
	if counts.is_empty():
		counts = [100, 200, 300, 400]
	var main := load_main(false, true)
	Settings.extras = true
	var player: Player = main.get_node("Player")
	var manager: EnemyManager = main.get_node("EnemyManager")
	player.health.invulnerable = true
	player.equip("hammer")
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	await frames(20)
	for count in counts:
		var time := 0.0
		var frames_drawn := 0
		var physics := 0.0
		var worst := 0.0
		var ticks := Engine.get_physics_frames()
		var last := Time.get_ticks_usec()
		while time < 7.0:
			while manager.get_count() < count:
				var angle := randf() * TAU
				var type: int = [0, 0, 0, 2, 0, 3, 0, 5, 0, 0, 1][randi() % 11]
				# Nie mehr Besondere als im Endlos-Modus: Ein leerer Pool schreibt eine Warnung, und die allein
				# hält das Bild bis zu 0,2 s an.
				if type != 0 and manager.get_count(type) >= int(MOST[type]):
					type = 0
				if manager.spawn(type, Vector3(cos(angle) * randf_range(5.0, 24.0), 0.0, sin(angle) * randf_range(4.0, 14.0))) == 0:
					if manager.spawn(0, Vector3(cos(angle) * 12.0, 0.0, sin(angle) * 8.0)) == 0:
						break
			press_action("attack")
			if fmod(time, 3.0) < 0.02:
				press_action("tornado")
			await get_tree().process_frame
			var now := Time.get_ticks_usec()
			var step := (now - last) / 1000000.0
			last = now
			time += step
			if time > 2.0:
				frames_drawn += 1
				worst = maxf(worst, step)
				physics += Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS)
		print("PERF %d Gegner (wirklich %d): %.0f fps, laengstes Bild %.1f ms, Physik %.2f ms pro Takt, Zeichnen %d Aufrufe, %d Kills" % [count, manager.get_count(), frames_drawn / (time - 2.0), worst * 1000.0, physics / maxf(1.0, frames_drawn) * 1000.0, Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME), int(main.get_node("RunStats").kills)])
	get_tree().quit()
