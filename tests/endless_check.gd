extends "res://tests/check_base.gd"
## Check: Endlos-Modus (Fabi 2026-12-28). Karten zum Start, Gegner kommen immer schneller, Stufen,
## Riese ab Stufe 4 ohne Sieg-Bildschirm, eigene Bestwerte, keine Narbe, keine Wellen daneben.


func _ready() -> void:
	print("=== Endlos-Modus ===")
	Save.use_path("user://test_endless.json")
	Save.wipe()
	var main := load_main(true, true, false, true)
	var player: Player = main.get_node("Player")
	var manager: EnemyManager = main.get_node("EnemyManager")
	var endless: EndlessMode = main.endless
	await frames(5)
	for weapon in ["schwert", "schild", "hammer"]:
		player.equip(weapon)
		main.start_endless()
		var cards: Dictionary = player.upgrades.get_picked()
		var levels := 0
		var fitting := true
		for id: String in cards:
			levels += int(cards[id])
			fitting = fitting and player.upgrades.fits_weapon(id)
		check("%s: Late-Game-Karten zum Start, alle passen zur Waffe" % weapon, levels >= 18 and fitting, "%d Stufen, %d Karten" % [levels, cards.size()])
		check("%s: dazu freie Kartenwahlen, volles Leben mit den Max-HP-Karten" % weapon, player.experience.pending == Balance.get_int("endless.free_choices") and player.health.current == player.health.maximum and player.health.maximum > 100.0, "%d Wahlen, %.0f Leben" % [player.experience.pending, player.health.current])
	player.experience.pending = 0
	get_tree().paused = false
	var rates: Array[float] = []
	var limits: Array[int] = []
	for time: float in [0.0, 30.0, 60.0, 120.0, 400.0]:
		endless.time = time
		rates.append(endless.rate())
		limits.append(endless.max_alive())
	endless.time = 0.0
	check("Der Nachschub wächst exponentiell, bis zur Obergrenze", rates[1] > rates[0] * 1.8 and rates[2] > rates[1] * 1.8 and rates[3] > rates[2] * 3.0 and rates[4] == Balance.get_float("endless.rate_max"), "%s pro Sekunde, höchstens %s gleichzeitig" % [rates, limits])
	await wait(3.0)
	check("Die Gegner kommen von selbst, die normalen Wellen bleiben aus", manager.get_count() >= 3 and main.get_node("WaveSpawner").wave == 0, "%d Gegner, Welle %d" % [manager.get_count(), main.get_node("WaveSpawner").wave])
	var label: Dictionary = main.get_node("HUD/WaveDisplay").get_state()
	check("Oben stehen Zeit, Gegnerzahl und Nachschub", label["visible"] and String(label["text"]).begins_with("Endless 0:0"), label["text"])
	var damage := Settings.enemy_damage_factor()
	endless.time = 89.9
	await wait(0.3)
	check("Alle 30 Sekunden eine neue Stufe, ab Stufe 4 mit einem Riesen", endless.surge >= 3 and endless.giants == 1 or await _reach_giant(endless), "Stufe %d, %d Riesen" % [endless.surge, endless.giants])
	check("Mit jeder Stufe schlagen sie härter zu und mehr auf einmal", Settings.enemy_damage_factor() > damage and Settings.extra_tokens >= 3, "Schaden × %.2f, +%d Angreifer" % [Settings.enemy_damage_factor(), Settings.extra_tokens])
	endless.time = 200.0
	endless.surge = 7
	for k in 40:
		await wait(0.25)
		if manager.get_count() >= 200:
			break
	check("Nach 200 Sekunden wird die Arena richtig voll", manager.get_count() >= 200, "%d Gegner" % manager.get_count())
	var died := [false]
	manager.boss_died.connect(func(_pos: Vector3) -> void: died[0] = true)
	var boss := manager.get_boss_index()
	if boss >= 0:
		for k in 80:
			boss = manager.get_boss_index()
			if boss < 0:
				break
			manager.hit(PackedInt32Array([boss]), 900.0, 0.0, PackedVector2Array([Vector2.ZERO]))
			await get_tree().physics_frame
	await wait(0.4)
	check("Fällt der Riese, geht es einfach weiter (kein Sieg)", died[0] and not main.get_node("DeathScreen").is_open() and endless.active, "")
	main._finish_run("recruit", "")
	await wait(0.2)
	check("Am Ende eigene Bestwerte, keine Narbe, kein normaler Run", main.get_node("DeathScreen").is_open() and int(Save.endless["time"]) > 0 and Save.scars.is_empty() and Save.runs == 0, "%s, %d Narben, %d Runs" % [Save.endless, Save.scars.size(), Save.runs])
	get_tree().paused = false
	Settings.mode = "arena"
	main.start_run()
	await wait(0.5)
	check("Danach startet ein normaler Run wieder mit Welle 1", main.get_node("WaveSpawner").wave == 1 and not endless.active and Settings.extra_tokens == 0 and player.upgrades.get_picked().is_empty(), "Welle %d" % main.get_node("WaveSpawner").wave)
	Save.wipe()
	finish("ENDLOS-CHECK")


func _reach_giant(endless: EndlessMode) -> bool:
	endless.time = 90.1
	await wait(0.3)
	return endless.giants == 1
