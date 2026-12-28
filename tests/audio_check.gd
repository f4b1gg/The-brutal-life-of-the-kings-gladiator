extends "res://tests/check_base.gd"
## Check: Geräusche und Musik (Sfx, GameAudio). Prüft, dass jede Datei da ist und dass die richtigen
## Ereignisse Töne auslösen. Hören muss man es selbst, hier zählen nur die Zähler (Sfx.counts).


func _ready() -> void:
	var main := load_main(false, true)
	Sfx.force = true
	AudioServer.set_bus_mute(0, true) # der Check ist stumm
	var player: Player = main.get_node("Player")
	var manager: EnemyManager = main.get_node("EnemyManager")
	for sound: String in Sfx.SOUNDS:
		if Sfx._streams[sound].is_empty():
			check("Datei fehlt: " + sound, false)
	check("alle %d Geräusche geladen" % Sfx.SOUNDS.size(), Sfx._streams.size() == Sfx.SOUNDS.size())
	await frames(5)
	var audio: GameAudio = main.get_node("GameAudio")
	check("Musik und Publikum laufen", audio._music.playing and audio._crowd_calm.playing)
	for k in 6:
		manager.spawn(EnemyManager.Type.RECRUIT, player.global_position + Vector3(-1.5 + k * 0.6, 0.0, -2.2), true)
	await frames(3)
	player.camera_rig.set_yaw(0.0)
	Sfx.counts.clear()
	press_action("attack")
	await wait(0.4)
	check("Schwung zu hören", Sfx.counts.get("swing", 0) >= 1)
	check("Treffer zu hören (%d)" % Sfx.counts.get("hit", 0), Sfx.counts.get("hit", 0) >= 2)
	check("höchstens 6 Treffer-Töne auf einmal", Sfx.counts.get("hit", 0) <= 6)
	var info := PackedInt32Array(range(manager.get_count()))
	manager.hit(info, 500.0, 0.0, PackedVector2Array([Vector2.ZERO]))
	await wait(0.1)
	check("Kill zu hören", Sfx.counts.get("kill", 0) >= 1)
	press_action("parry")
	await wait(Balance.get_float("parry.window") + 0.2)
	check("Fehlparade zu hören", Sfx.counts.get("parry_fail", 0) == 1)
	Sfx.stop_all()
	finish("Ton-Check")
