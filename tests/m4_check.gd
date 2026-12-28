extends "res://tests/check_base.gd"
## Automatischer Check für Meilenstein M4 (KONZEPT §10): Wellen aus CSV, 4 Gegnertypen, Tore.
##  - 8 feste Wellen aus data/waves.csv, ohne Pause hintereinander (≤ 10 % übrig oder Zeit um)
##  - höchstens waves.max_alive Gegner gleichzeitig (seit Fabi 2026-12-09, vierte Runde: 90), aus den 4 normalen Toren
##  - Schildträger: Frontschild halbiert den Linksklick (seit der vierten Runde (2026-12-09) statt des Taps), Konter geht
##    durch, halber Rückstoß, 20 Schaden alle 1,5 s
##  - Speerkämpfer: hält Abstand, stürmt nur im Sichtfeld (nie von hinten), verfolgt den Spieler (nur Rechtsklick oder Parade rettet, seit 2026-12-10),
##    pariert = 2 s betäubt, vorbei = 1 s Erholung, 5 s Abklingzeit
##  - seit Fabi 2026-12-09: Speerkämpfer stürmen nacheinander (keine Phalanx mehr), Magier kommen in
##    jeder Welle vor den Speerkämpfern, schmaler Pfeil am Bildrand zu einem wartenden Speerkämpfer
##  - in Welle 5 ohne Parade mitten in die Menge laufen und nur LMB halten → tot in unter 8 s
##    (vorher 5 s; seit der vierten Runde (2026-12-09) ist der Spieler stärker, die Masse macht es schwer)
##
## Start mit der Konsolen-Version von Godot (im Projektordner):
##   nur Logik, ohne Fenster:  <Godot>_console.exe --headless --path . res://tests/m4_check.tscn
##   mit Fenster und Bildern:  <Godot>_console.exe --path . res://tests/m4_check.tscn

var TICK := 1.0 / Engine.physics_ticks_per_second
var CONTACT := Balance.get_float("player.body_radius") + Balance.get_float("enemy_size.body_radius") + Balance.get_float("steering.contact_gap")
var CLEAVE := Balance.get_float("sword.cleave.damage")
var SHIELD_HP := Balance.get_float("enemies.shield.hp")
var SPEAR_HP := Balance.get_float("enemies.spear.hp")
var CHARGE_RANGE := CONTACT + Balance.get_float("enemies.spear.charge.hit_gap")
var CHARGE_SPEED := Balance.get_float("enemies.spear.charge.speed")
const DEATH_TIME := 10.0 # Sekunden: so schnell stirbt man in Welle 5 ohne Parade (seit 2026-12-10, vorher 8)

var _main: Node
var _manager: EnemyManager
var _waves: WaveSpawner
var _player: Player
var _sword: Sword
var _health: Health
var _rig: CameraRig
var _display: Control


func _ready() -> void:
	_main = load_main(true, true) # Wellen an, Spieler zunächst unverwundbar
	_manager = _main.get_node("EnemyManager")
	_waves = _main.get_node("WaveSpawner")
	_player = _main.get_node("Player")
	_sword = _player.sword
	_health = _player.health
	_rig = _player.camera_rig
	_display = _main.get_node("HUD/WaveDisplay")
	await wait(0.5)
	# Vier unabhängige Teile. Mit "-- teil1" bis "-- teil4" läuft nur dieser, so kann man alle
	# gleichzeitig starten (zusammen dauert der Check sonst fast 2 Minuten).
	var args := OS.get_cmdline_user_args()
	var everything := not (args.has("teil1") or args.has("teil2") or args.has("teil3") or args.has("teil4"))
	if everything or args.has("teil1"):
		_check_csv()
		await _check_wave_flow()
		await _check_all_waves()
		await _check_phase_buttons()
	_waves.enabled = false # ab hier stellt der Test die Gegner selbst hin
	if everything or args.has("teil2"):
		await _check_shield()
		await _check_spear_distance()
		await _check_spear_charge()
	if everything or args.has("teil4"):
		await _check_spear_order()
		await _check_spear_arrow()
	if everything or args.has("teil3"):
		await _check_wave5_death()
	if everything and is_windowed():
		await _screenshots()
	else:
		print("(ohne Fenster: Screenshots übersprungen)")
	finish("M4-CHECK")


func _check_csv() -> void:
	print("--- Wellen aus waves.csv ---")
	check("8 Wellen geladen", _waves.get_wave_count() == 8, "%d" % _waves.get_wave_count())
	var early_ok := true
	var first_spear := 99
	var first_mage := 99
	var spears_spread := true
	var first_spear_time := {}
	var first_mage_time := {}
	for number in range(1, _waves.get_wave_count() + 1):
		for group: Dictionary in _waves.get_wave_groups(number):
			var type: int = group["type"]
			if number <= 2 and type != EnemyManager.Type.RECRUIT and type != EnemyManager.Type.SHIELD:
				early_ok = false
			if type == EnemyManager.Type.SPEAR:
				first_spear = mini(first_spear, number)
				first_spear_time[number] = minf(first_spear_time.get(number, INF), group["time"])
				if group["count"] > 1 and group["interval"] < 3.0:
					spears_spread = false
			if type == EnemyManager.Type.MAGE:
				first_mage = mini(first_mage, number)
				first_mage_time[number] = minf(first_mage_time.get(number, INF), group["time"])
	check("Welle 1–2 nur Rekruten und Schildträger", early_ok)
	check("Speerkämpfer und Hofmagier ab Welle 3", first_spear == 3 and first_mage == 3, "Speer %d, Magier %d" % [first_spear, first_mage])
	check("Speerkämpfer kommen einzeln (mindestens 3 s Abstand)", spears_spread)
	var mages_first := true
	for number: int in first_spear_time:
		if first_mage_time.get(number, INF) >= first_spear_time[number]:
			mages_first = false
	check("In jeder Welle kommen die Magier vor den Speerkämpfern", mages_first, "%s / %s" % [first_mage_time, first_spear_time])


func _check_wave_flow() -> void:
	print("--- Wellen laufen ---")
	check("Welle 1 läuft von selbst, Phase Early", _waves.wave == 1 and Settings.phase == "early", "Welle %d, %s" % [_waves.wave, Settings.phase])
	var state: Dictionary = _display.get_state()
	check("Anzeige oben: \"Wave 1/8\" mit Zeit", state["visible"] and String(state["text"]).begins_with("Wave 1/8"), state["text"])
	check("Banner \"WAVE 1\" in der Bildmitte", state["banner_visible"] and state["banner"] == "WAVE 1", state["banner"])

	# Alle Gruppen von Welle 1 sofort schicken, dann prüfen, woher sie kommen.
	await _fast_forward_spawns()
	var gates: Dictionary = _main.get_node("Arena").get_spawn_points_by_name(Balance.get_float("waves.spawn_inset"))
	var used := {}
	var all_near := true
	for pos in _manager.get_positions():
		var best := ""
		var best_distance := INF
		for gate_name: String in gates:
			var point: Vector3 = gates[gate_name]
			var distance := pos.distance_to(Vector2(point.x, point.z))
			if distance < best_distance:
				best_distance = distance
				best = gate_name
		used[best] = true
		if best_distance > 3.0:
			all_near = false
	check("Welle 1 komplett da: %d Gegner" % _waves.get_wave_total(1), _manager.get_count() == _waves.get_wave_total(1), "%d" % _manager.get_count())
	check("Alle stehen an einem Tor, alle 4 normalen Tore benutzt", all_near and used.size() == 4, "%d Tore" % used.size())

	# ≤ 10 % übrig: nächste Welle sofort.
	var total := _waves.get_wave_total(1)
	var allowed := int(floor(total * Balance.get_float("waves.next_at_alive_fraction")))
	await _kill_wave(1, allowed + 1)
	check("Noch %d von %d am Leben (mehr als 10 %%): Welle 1 läuft weiter" % [allowed + 1, total], _waves.wave == 1)
	await _kill_wave(1, allowed)
	check("Nur noch %d am Leben (10 %%): Welle 2 startet sofort" % allowed, _waves.wave == 2, "Welle %d" % _waves.wave)
	check("Erste Gegner von Welle 2 sind schon unterwegs (keine Pause)", _waves.get_alive_in_wave(2) > 0, "%d" % _waves.get_alive_in_wave(2))

	# Zeit abgelaufen: nächste Welle, auch wenn noch viele leben.
	await _fast_forward_spawns()
	_waves.wave_time = Balance.get_float("waves.max_wave_time") - 0.05
	await wait(0.15)
	check("Nach %.0f s kommt Welle 3, auch wenn noch Gegner leben" % Balance.get_float("waves.max_wave_time"), _waves.wave == 3 and _waves.get_alive_in_wave(2) > 0, "Welle %d" % _waves.wave)

	# Höchstens max_alive gleichzeitig.
	_manager.clear()
	_waves.start_wave(8)
	await _fast_forward_spawns()
	var max_alive := Balance.get_int("waves.max_alive")
	check("Welle 8 (%d Gegner): höchstens %d gleichzeitig, der Rest wartet" % [_waves.get_wave_total(8), max_alive], _manager.get_count() == max_alive and _waves.is_spawning(8), "%d" % _manager.get_count())
	_manager.hit(PackedInt32Array(range(10)), 9999.0, 0.0, PackedVector2Array([Vector2.ZERO]))
	await _frames_physics(3)
	check("10 getötet: die Tore füllen wieder auf %d auf" % max_alive, _manager.get_count() == max_alive, "%d" % _manager.get_count())
	check("Welle 8: Phase Late", Settings.phase == "late", Settings.phase)
	_waves.start_wave(4)
	check("Welle 4: Phase Mid", Settings.phase == "mid", Settings.phase)

	# F1 überspringt eine Welle.
	var f1 := InputEventKey.new()
	f1.physical_keycode = KEY_F1
	f1.pressed = true
	check("F1 -> debug_skip_wave", InputMap.event_is_action(f1, "debug_skip_wave"))
	var press := InputEventAction.new()
	press.action = "debug_skip_wave"
	press.pressed = true
	Input.parse_input_event(press)
	# Tasten kommen mit dem nächsten Bild an. Unter Last laufen mehrere Physik-Takte pro Bild.
	for k in 5:
		await get_tree().process_frame
	await _frames_physics(2)
	var release := InputEventAction.new()
	release.action = "debug_skip_wave"
	Input.parse_input_event(release)
	for k in 2:
		await get_tree().process_frame
	check("F1: Welle 4 -> Welle 5", _waves.wave == 5, "Welle %d" % _waves.wave)

	# Gunst: Schonzeit in jeder neuen Welle.
	var favor := _player.favor
	favor.enabled = true
	favor._grace_left = 0.0
	await _frames_physics(2)
	var draining_before := favor.is_draining()
	_waves.start_wave(6)
	await _frames_physics(2)
	check("Gunst: neue Welle gibt wieder %.0f s Schonzeit" % Balance.get_float("favor.grace_time"), draining_before and not favor.is_draining() and favor._grace_left > Balance.get_float("favor.grace_time") - 0.1)
	favor.enabled = false


func _check_all_waves() -> void:
	print("--- Alle 8 Wellen hintereinander ---")
	_main.start_run()
	await _frames_physics(2)
	var no_pause := true
	var reached := 1
	for number in range(1, _waves.get_wave_count() + 1):
		for attempt in 10:
			if _waves.wave != number:
				break
			await _fast_forward_spawns()
			await _kill_wave(number, 0)
		if number < _waves.get_wave_count():
			if _waves.wave != number + 1:
				no_pause = false
				break
			reached = number + 1
			if _waves.get_alive_in_wave(number + 1) == 0:
				no_pause = false # die neue Welle schickt sofort ihre ersten Gegner
	check("Welle 1 bis 8 laufen ohne Pause durch", no_pause and reached == _waves.get_wave_count(), "bis Welle %d" % reached)
	check("Nach Welle 8: Riesentor öffnet sich (Banner)", _waves.all_cleared and _display.get_state()["banner"] == Texts.t("wave_final_banner"), _display.get_state()["banner"])
	check("Anzeige oben: \"%s\"" % Texts.t("wave_final"), _display.get_state()["text"] == Texts.t("wave_final"))


func _check_phase_buttons() -> void:
	print("--- Phasen-Knöpfe im Pausenmenü ---")
	var menu := _main.get_node("PauseMenu")
	menu.press_phase("mid")
	await _frames_physics(2)
	check("Mid: neuer Run startet bei Welle %d (Phase Mid)" % _waves.first_wave_of_phase("mid"), _waves.wave == _waves.first_wave_of_phase("mid") and Settings.phase == "mid", "Welle %d, %s" % [_waves.wave, Settings.phase])
	_waves.start_wave(7)
	_main.start_run() # wie nach dem Tod
	await _frames_physics(2)
	check("Nach Welle 7 neu gestartet: wieder bei Welle %d (die gewählte Phase bleibt)" % _waves.first_wave_of_phase("mid"), _waves.wave == _waves.first_wave_of_phase("mid") and Settings.phase == "mid", "Welle %d, %s" % [_waves.wave, Settings.phase])
	menu.press_phase("early")
	await _frames_physics(2)
	check("Early: wieder Welle 1", _waves.wave == 1 and Settings.phase == "early")


func _check_shield() -> void:
	print("--- Schildträger ---")
	await _reset_scene()
	var id := _spawn_polar(1.4, 0.0, EnemyManager.Type.SHIELD)
	await wait(0.3)
	check("Schildträger hat %.0f HP und einen Schild" % SHIELD_HP, is_equal_approx(_hp(id), SHIELD_HP) and _visual(id).get_node("Shield").visible)
	await _click()
	await wait(0.25)
	var front := CLEAVE * Balance.get_float("enemies.shield.front_lmb_factor")
	check("Cleave von vorne: Schild halbiert (%.0f statt %.0f)" % [front, CLEAVE], is_equal_approx(SHIELD_HP - _hp(id), front), "%.1f" % (SHIELD_HP - _hp(id)))
	await wait(Balance.get_float("sword.cleave.interval"))
	var before := _hp(id)
	var away := _manager.get_positions()[_index(id)] - _player_flat()
	_manager.set_facing(_index(id), away) # Rücken zum Spieler
	await _click()
	await wait(0.25)
	check("Cleave in den Rücken: voller Schaden (%.0f)" % CLEAVE, is_equal_approx(before - _hp(id), CLEAVE), "%.1f" % (before - _hp(id)))

	# Dreht sich langsam.
	_manager.set_facing(_index(id), away)
	await wait(0.5)
	var to_player := (_player_flat() - _manager.get_positions()[_index(id)]).normalized()
	var angle := rad_to_deg(_manager.get_facing(_index(id)).angle_to(to_player))
	var expected := 180.0 - Balance.get_float("enemies.shield.turn_speed_deg") * 0.5
	check("Dreht sich nur %.0f°/s zum Spieler (nach 0,5 s noch ca. %.0f° weg)" % [Balance.get_float("enemies.shield.turn_speed_deg"), expected], absf(absf(angle) - expected) < 12.0, "%.0f°" % absf(angle))

	# Konter ignoriert den Schild.
	await _reset_scene()
	id = _spawn_polar(CONTACT, 0.0, EnemyManager.Type.SHIELD)
	await _wait_windup_left(id, 0.1)
	await _parry()
	await wait(0.1)
	await _click()
	await wait(0.35)
	var counter := Balance.get_float("sword.counter.damage")
	var left := -1.0 if _index(id) < 0 else _manager.get_healths()[_index(id)]
	check("Parade + Konter (%.0f Schaden): voller Schaden auch von vorne durch den Schild" % counter, is_equal_approx(maxf(0.0, left), maxf(0.0, Balance.get_float("enemies.shield.hp") - counter)), "%.0f HP" % left)

	# Halber Rückstoß.
	await _reset_scene()
	var recruit := _spawn_polar(3.0, 30.0)
	var shield := _spawn_polar(3.0, -30.0, EnemyManager.Type.SHIELD)
	var start_r := _manager.get_positions()[_index(recruit)]
	var start_s := _manager.get_positions()[_index(shield)]
	_manager.hit(PackedInt32Array([_index(recruit), _index(shield)]), 1.0, 2.0, PackedVector2Array([_player_flat()]))
	await wait(0.6)
	var moved_r := _manager.get_positions()[_index(recruit)].distance_to(start_r)
	var moved_s := _manager.get_positions()[_index(shield)].distance_to(start_s)
	check("Halber Rückstoß (Rekrut %.1f m, Schildträger %.1f m)" % [moved_r, moved_s], absf(moved_s - moved_r * 0.5) < 0.15)

	# Schlag: 20 Schaden alle 1,5 s.
	await _reset_scene()
	id = _spawn_polar(CONTACT, 0.0, EnemyManager.Type.SHIELD)
	var hits := await _record_hits(3.6)
	var damage := Balance.get_float("enemies.shield.damage")
	var cycle := Balance.get_float("enemies.shield.windup") + Balance.get_float("enemies.shield.recover")
	check("Schlägt %.0f pro Treffer" % damage, hits.size() >= 2 and is_equal_approx(hits[0]["damage"], damage), str(hits))
	check("alle %.1f s" % cycle, hits.size() >= 2 and absf(hits[1]["time"] - hits[0]["time"] - cycle) < 0.05, str(hits))

	# Tempo.
	await _reset_scene()
	_manager.frozen = false
	id = _spawn_polar(15.0, 0.0, EnemyManager.Type.SHIELD)
	await wait(0.5)
	var d0 := _distance_to(id)
	await wait(1.0)
	check("Läuft %.1f m/s" % Balance.get_float("enemies.shield.speed"), absf(d0 - _distance_to(id) - Balance.get_float("enemies.shield.speed")) < 0.25, "%.2f m/s" % (d0 - _distance_to(id)))


func _check_spear_distance() -> void:
	print("--- Speerkämpfer: Abstand, nie von hinten ---")
	await _reset_scene()
	_manager.frozen = false
	var id := _spawn_polar(20.0, 180.0, EnemyManager.Type.SPEAR) # hinter dem Spieler
	var charged_behind := false
	for frame in int(4.0 / TICK):
		await get_tree().physics_frame
		var state: int = _manager.get_spear_info(_index(id))["state"]
		if state == EnemyManager.AttackState.CHARGE_WINDUP or state == EnemyManager.AttackState.CHARGING:
			charged_behind = true
	var distance := _distance_to(id)
	var keep_min := Balance.get_float("enemies.spear.keep_distance_min")
	var keep_max := Balance.get_float("enemies.spear.keep_distance_max")
	check("Hält %.0f–%.0f m Abstand" % [keep_min, keep_max], distance >= keep_min - 0.3 and distance <= keep_max + 0.3, "%.1f m" % distance)
	check("Hinter dem Spieler stürmt er nie los", not charged_behind)
	_rig.set_yaw(_rig.get_yaw() + PI) # umdrehen: jetzt im Sichtfeld
	var started := false
	for frame in int(0.5 / TICK):
		await get_tree().physics_frame
		if _manager.get_spear_info(_index(id))["state"] == EnemyManager.AttackState.CHARGE_WINDUP:
			started = true
			break
	check("Im Sichtfeld senkt er den Speer (golden)", started and _manager.get_attack_info(_index(id))["flashing"])
	_rig.set_yaw(_rig.get_yaw() + PI) # wieder wegdrehen, bevor er losstürmt
	await wait(Balance.get_float("enemies.spear.charge.windup") + 0.1)
	var state_after: int = _manager.get_spear_info(_index(id))["state"]
	check("Weggedreht: Wer den Speer gesenkt hat, stürmt trotzdem (Fabi 2026-12-28, er trifft immer)", state_after == EnemyManager.AttackState.CHARGING)


func _check_spear_charge() -> void:
	print("--- Speerkämpfer: Ansturm ---")
	# Treffer: 25 Schaden und 2 m Rückstoß.
	await _reset_scene()
	var id := _spawn_polar(10.0, 0.0, EnemyManager.Type.SPEAR)
	var start := _player.global_position
	var watch := await _watch_charge(id, 4.0)
	var damage := Balance.get_float("enemies.spear.charge.damage")
	check("Speer senken %.1f s, dann Ansturm" % Balance.get_float("enemies.spear.charge.windup"), watch["windup"] >= 0.0 and absf(watch["charge"] - watch["windup"] - Balance.get_float("enemies.spear.charge.windup")) < 0.05, str(watch))
	var run_time := (10.0 - CHARGE_RANGE) / CHARGE_SPEED + Balance.get_float("parry.late_grace") # Treffer zählt nach der Kulanz
	check("Stürmt %.0f m/s (Treffer nach ca. %.2f s Ansturm)" % [CHARGE_SPEED, run_time], watch["hit"] > 0.0 and absf(watch["hit"] - watch["charge"] - run_time) < 0.08, "%.2f s" % (watch["hit"] - watch["charge"]))
	check("Ansturm trifft: %.0f Schaden" % damage, is_equal_approx(_health.maximum - _health.current, damage), "%.0f" % (_health.maximum - _health.current))
	await wait(0.4)
	var pushed := Vector2(_player.global_position.x - start.x, _player.global_position.z - start.z).length()
	check("und wirft den Spieler ca. %.0f m zurück" % Balance.get_float("enemies.spear.charge.push"), absf(pushed - Balance.get_float("enemies.spear.charge.push")) < 0.3, "%.2f m" % pushed)
	var info := _manager.get_spear_info(_index(id))
	check("Danach Abklingzeit %.0f s, kämpft wie ein Rekrut" % Balance.get_float("enemies.spear.charge.cooldown"), info["charged"] and info["wait"] > Balance.get_float("enemies.spear.charge.cooldown") - 0.6)

	# Abklingzeit: im Abstand und im Sichtfeld, trotzdem kein neuer Ansturm vor Ablauf.
	_health.invulnerable = true
	var pos := _player.global_position + _rig.get_view_forward() * 10.0
	_manager.get_positions()[_index(id)] = Vector2(pos.x, pos.z)
	_teleport_enemy(id, Vector2(pos.x, pos.z))
	var again := -1.0
	var time := 0.0
	while time < 6.0:
		await get_tree().physics_frame
		time += TICK
		if _manager.get_spear_info(_index(id))["state"] == EnemyManager.AttackState.CHARGE_WINDUP:
			again = time
			break
	check("Nächster Ansturm erst nach der Abklingzeit", again > info["wait"] - 0.1, "nach %.2f s (Rest war %.2f s)" % [again, info["wait"]])

	# Verfolgt (Fabi 2026-12-10): Der Spieler geht zur Seite, er lenkt nach und trifft trotzdem.
	await _reset_scene()
	id = _spawn_polar(10.0, 0.0, EnemyManager.Type.SPEAR)
	await _wait_spear_state(id, EnemyManager.AttackState.CHARGING, 3.0)
	var direction: Vector2 = _manager.get_spear_info(_index(id))["direction"]
	_player.global_position += Vector3(-direction.y, 0.0, direction.x) * 3.0
	check("Verfolgt: Spieler 3 m zur Seite, trotzdem getroffen", await _wait_player_hit(2.0))

	# Weglaufen hilft nicht: Der Spieler läuft mit voller Geschwindigkeit weg und wird eingeholt.
	await _reset_scene()
	id = _spawn_polar(10.0, 0.0, EnemyManager.Type.SPEAR)
	await _wait_spear_state(id, EnemyManager.AttackState.CHARGING, 3.0)
	var walk := Balance.get_float("player.walk_speed")
	var caught := false
	for frame in int(3.0 / TICK):
		var away := (_player_flat() - _manager.get_positions()[_index(id)]).normalized()
		_player.global_position += Vector3(away.x, 0.0, away.y) * walk * TICK
		await get_tree().physics_frame
		if _health.current < _health.maximum:
			caught = true
			break
	check("Weglaufen mit %.0f m/s hilft nicht (er stürmt %.0f m/s)" % [walk, CHARGE_SPEED], caught)

	# Ausweichen mit Rechtsklick: Stoß-Dash zur Seite, während er stürmt.
	var overrun := Balance.get_float("enemies.spear.charge.dodge_overrun")
	await _reset_scene()
	id = _spawn_polar(10.0, 0.0, EnemyManager.Type.SPEAR)
	await _wait_spear_state(id, EnemyManager.AttackState.CHARGING, 3.0)
	await wait(0.15)
	var dodged_before := _manager.charges_dodged
	var dodge_spot := _player_flat()
	await _dash_sideways(id, false)
	await _wait_spear_state(id, EnemyManager.AttackState.CHARGE_RECOVER, 3.0)
	var passed := _manager.get_positions()[_index(id)].distance_to(dodge_spot)
	check("Rechtsklick-Dash zur Seite im Ansturm: er verliert sein Ziel, kein Treffer", _manager.charges_dodged == dodged_before + 1 and is_equal_approx(_health.current, _health.maximum), "HP %.0f" % _health.current)
	check("Er stürmt zur alten Stelle und höchstens %.0f m weiter" % overrun, absf(passed - overrun) < 1.0, "%.2f m hinter der Stelle" % passed)
	var recover_start := Engine.get_physics_frames()
	await _wait_spear_state(id, EnemyManager.AttackState.IDLE, 3.0)
	var recover := (Engine.get_physics_frames() - recover_start) * TICK # Spielzeit, nicht die echte Uhr
	check("Danach %.1f s Erholung (Zeit für den Linksklick)" % Balance.get_float("enemies.spear.charge.miss_recover"), absf(recover - Balance.get_float("enemies.spear.charge.miss_recover")) < 0.1, "%.2f s" % recover)

	# Zu früh ausweichen hilft nicht (Fabi 2026-12-28): Er zielt erst beim Losstürmen, und nur wer
	# während des Ansturms wegdasht oder pariert, entkommt.
	await _reset_scene()
	id = _spawn_polar(10.0, 0.0, EnemyManager.Type.SPEAR)
	await _wait_spear_state(id, EnemyManager.AttackState.CHARGE_WINDUP, 3.0)
	await wait(0.2)
	dodged_before = _manager.charges_dodged
	await _dash_sideways(id, true)
	check("Rechtsklick schon beim Speer-Senken: zu früh, er trifft trotzdem", await _wait_player_hit(3.0) and _manager.charges_dodged == dodged_before, "HP %.0f" % _health.current)

	# Ohne Rechtsklick hilft auch ein anderer Schritt nicht: Hüpfer zur Seite in letzter Sekunde.
	await _reset_scene()
	id = _spawn_polar(10.0, 0.0, EnemyManager.Type.SPEAR)
	await _wait_contact_in(id, 0.15)
	direction = _manager.get_spear_info(_index(id))["direction"]
	_player.global_position += Vector3(-direction.y, 0.0, direction.x) * 1.5
	check("Letzter Schritt zur Seite ohne Rechtsklick: trotzdem getroffen", await _wait_player_hit(1.0))

	# Parade: 2 s betäubt, Konter tötet.
	await _reset_scene()
	id = _spawn_polar(10.0, 0.0, EnemyManager.Type.SPEAR)
	await _wait_contact_in(id, 0.08)
	await _parry()
	await wait(0.1)
	var stunned := _manager.is_stunned(_index(id))
	var stun_left: float = _manager.get_attack_info(_index(id))["time_left"]
	check("Pariert: kein Schaden, %.1f s betäubt" % Balance.get_float("enemies.spear.charge.parry_stun"), stunned and is_equal_approx(_health.current, _health.maximum) and stun_left > Balance.get_float("enemies.spear.charge.parry_stun") - 0.25, "noch %.2f s" % stun_left)
	await _click()
	await wait(0.35)
	check("Konter danach tötet ihn (%.0f HP)" % SPEAR_HP, _index(id) < 0)

	# Läuft durch die eigenen Leute.
	await _reset_scene()
	_spawn_polar(5.0, 0.0) # Rekrut genau in der Bahn
	id = _spawn_polar(10.0, 0.0, EnemyManager.Type.SPEAR)
	watch = await _watch_charge(id, 4.0)
	check("Läuft durch einen Rekruten in der Bahn hindurch und trifft", watch["hit"] > 0.0 and absf(watch["hit"] - watch["charge"] - run_time) < 0.1, str(watch))

	# Stich danach: 10 Schaden alle 1,2 s.
	await _reset_scene()
	id = _spawn_polar(CONTACT, 0.0, EnemyManager.Type.SPEAR)
	_manager._charged[_index(id)] = 1
	var hits := await _record_hits(3.0)
	var stab := Balance.get_float("enemies.spear.damage")
	var cycle := Balance.get_float("enemies.spear.windup") + Balance.get_float("enemies.spear.recover")
	check("Im Nahkampf: Stich %.0f Schaden alle %.1f s" % [stab, cycle], hits.size() >= 2 and is_equal_approx(hits[0]["damage"], stab) and absf(hits[1]["time"] - hits[0]["time"] - cycle) < 0.05, str(hits))


## Fabi 2026-12-09: Es stürmt immer nur einer, der nächste frühestens charge_gap Sekunden nach dem
## Ende des letzten Ansturms (vorher stürmten bis zu 5 als Phalanx gleichzeitig).
func _check_spear_order() -> void:
	print("--- Speerkämpfer nacheinander ---")
	await _reset_scene()
	_health.invulnerable = true
	var ids: Array[int] = []
	for angle in [-6.0, -2.0, 2.0, 6.0]:
		ids.append(_spawn_polar(10.0, angle, EnemyManager.Type.SPEAR))
	var first := -1
	for frame in int(3.0 / TICK):
		first = _charging_spear(ids)
		if first >= 0:
			break
		await get_tree().physics_frame
	await _frames_physics(3)
	check("Nur einer senkt den Speer, die anderen 3 warten", first >= 0 and _count_charging(ids) == 1, "%d" % _count_charging(ids))
	var together := false
	var time := 0.0
	while time < 4.0 and _count_charging(ids) > 0:
		if _count_charging(ids) > 1:
			together = true
		await get_tree().physics_frame
		time += TICK
	var gap := Balance.get_float("enemies.spear.charge.charge_gap")
	var next := -1.0
	time = 0.0
	while time < gap + 2.0:
		await get_tree().physics_frame
		time += TICK
		if _count_charging(ids) > 0:
			next = time
			break
	check("Nie zwei gleichzeitig, der nächste stürmt %.0f s nach dem Ende des Ansturms" % gap, not together and next >= gap - 0.05 and next < gap + 0.5, "%.2f s" % next)
	await wait(2.0)


## Speerkämpfer hinter dem Spieler stürmt nicht los, aber ein schmaler Pfeil zeigt auf ihn.
func _check_spear_arrow() -> void:
	print("--- Pfeil zum wartenden Speerkämpfer ---")
	await _reset_scene()
	var threats: Control = _main.get_node("HUD/ThreatIndicator")
	var id := _spawn_polar(10.0, 180.0, EnemyManager.Type.SPEAR)
	await wait(Balance.get_float("enemies.spear.charge.first_wait") + 0.2)
	var arrows: Array[Vector2] = threats.get_spear_arrows()
	var state: int = _manager.get_spear_info(_index(id))["state"]
	check("Speerkämpfer hinter dem Spieler wartet (kein Ansturm von hinten)", state == EnemyManager.AttackState.IDLE, str(state))
	check("Schmaler Pfeil zeigt nach unten (hinter dir)", arrows.size() == 1 and arrows[0].y > 0.9, str(arrows))
	_face(_manager.get_positions()[_index(id)])
	await _frames_physics(3)
	state = _manager.get_spear_info(_index(id))["state"]
	check("Hingedreht: er senkt den Speer, der Pfeil verschwindet", state == EnemyManager.AttackState.CHARGE_WINDUP and threats.get_spear_arrows().is_empty(), str(state))
	await _reset_scene()


func _charging_spear(ids: Array[int]) -> int:
	for id in ids:
		var state: int = _manager.get_spear_info(_index(id))["state"]
		if state == EnemyManager.AttackState.CHARGE_WINDUP or state == EnemyManager.AttackState.CHARGING:
			return id
	return -1


func _count_charging(ids: Array[int]) -> int:
	var count := 0
	for id in ids:
		if _index(id) < 0:
			continue
		var state: int = _manager.get_spear_info(_index(id))["state"]
		if state == EnemyManager.AttackState.CHARGE_WINDUP or state == EnemyManager.AttackState.CHARGING:
			count += 1
	return count


func _check_wave5_death() -> void:
	print("--- Welle 5: ohne Parade mitten in die Menge, nur LMB halten ---")
	# KONZEPT §10 (geschrieben vor dem Rage-Experiment): tot in unter 5 s. Seit Fabi 2026-12-09, vierte Runde (keine
	# Ausdauer, LMB mit voller Kraft) ist der Spieler stärker, darum 8 s. Seit Fabi 2026-12-10 machen Gegner
	# kleinere Treffer und höchstens 2 kommen gleichzeitig an (mehr Kontrolle, Zeit für Rage): 10 s (DEATH_TIME). Rage ist der eine
	# Rettungsanker pro 25 s, darum zwei Läufe: Rage schon verbraucht, und Rage noch bereit.
	var result := await _crowd_run(false)
	check("Rage schon verbraucht: tot nach %.1f s (Ziel: unter %.0f s, %d Gegner in der Arena)" % [result["time"], DEATH_TIME, result["crowd"]], result["died"] and result["time"] < DEATH_TIME)
	result = await _crowd_run(true)
	var after_rage: float = result["time"] - result["rage_end"] if result["rage_end"] >= 0.0 else 0.0
	check("Rage noch bereit: Rage rettet nur auf Zeit, danach tot in unter %.0f s (tot nach %.1f s, %.1f s nach Rage-Ende)" % [DEATH_TIME, result["time"], after_rage], result["died"] and after_rage < DEATH_TIME)


## Welle 5 läuft 12 s (Spieler unverwundbar, die Menge kreist ihn ein). Dann läuft er in die Mitte
## der Menge, bleibt dort und hält nur LMB (Dauer-Cleave auf den Nächsten), ohne Parade.
## {"died", "time", "crowd", "rage_end": Sekunde, in der Rage endete (-1 = lief bis zum Tod oder gar nicht)}.
func _crowd_run(rage_ready: bool) -> Dictionary:
	_manager.clear()
	_manager.frozen = false # vorherige Tests haben die Gegner eingefroren
	_main.start_run()
	_waves.enabled = true
	_waves.start_wave(5)
	_health.invulnerable = true
	await wait(12.0)
	var crowd := _manager.get_count()
	if not rage_ready:
		_player.rage.state = Rage.State.COOLDOWN
		_player.rage.time_left = Balance.get_float("rage.cooldown")
	_health.invulnerable = false
	var died := false
	var start := Time.get_ticks_msec()
	var time := 0.0
	var rage_end := -1.0
	var was_raging := false
	var activations_before := _player.rage.activations
	while time < 20.0:
		var center := Vector2.ZERO
		var count := 0
		var nearest := Vector2.ZERO
		var nearest_distance := INF
		for pos in _manager.get_positions():
			var distance := pos.distance_to(_player_flat())
			if distance < 8.0:
				center += pos
				count += 1
			if distance < nearest_distance:
				nearest_distance = distance
				nearest = pos
		if count > 0:
			center /= count
		if count > 0 and center.distance_to(_player_flat()) > 1.0:
			_face(center)
			Input.action_press("move_forward")
		else:
			Input.action_release("move_forward")
			if nearest_distance < INF:
				_face(nearest)
		# Seit Fabi 2026-12-08 bricht Rage nicht mehr von selbst aus: Der Test-Bot drückt E, sobald es geht.
		if rage_ready and _player.rage.can_activate():
			press_action("rage")
		Input.action_press("attack") # gehalten = Dauerangriff
		await wait(0.15)
		time = (Time.get_ticks_msec() - start) / 1000.0
		var raging := _player.rage.state == Rage.State.ACTIVE
		if was_raging and not raging:
			rage_end = time
		was_raging = raging
		if not _health.is_alive():
			died = true
			break
	Input.action_release("move_forward")
	Input.action_release("attack")
	print("    (Lauf %s Rage: %s nach %.1f s, Rage %d× ausgelöst, Rage-Ende bei %.1f s)" % ["mit" if rage_ready else "ohne", "tot" if died else "lebt", time, _player.rage.activations - activations_before, rage_end])
	_main.start_run()
	_waves.enabled = false
	_manager.clear()
	await wait(0.3)
	return {"died": died, "time": time, "crowd": crowd, "rage_end": rage_end}


func _screenshots() -> void:
	print("--- Screenshots ---")
	await _reset_scene()
	_health.invulnerable = true
	for angle in [-14.0, -7.0, 0.0, 7.0, 14.0]:
		_spawn_polar(11.0, angle, EnemyManager.Type.SPEAR)
	for angle in [-35.0, 35.0]:
		_spawn_polar(3.0, angle, EnemyManager.Type.SHIELD)
	await _wait_spear_state(_manager.get_ids()[0], EnemyManager.AttackState.CHARGE_WINDUP, 3.0)
	await wait(0.4)
	await save_screenshot("2026-12-09_m4_speer_nacheinander.png")
	await _reset_scene()
	_health.invulnerable = true
	_manager.frozen = false
	_main.start_run()
	_health.invulnerable = true
	_waves.enabled = true
	_waves.start_wave(6)
	await wait(14.0)
	# Zur Menge drehen (Mitte aller Gegner), damit man Schildträger, Speerkämpfer und Rekruten sieht.
	var center := Vector2.ZERO
	for pos in _manager.get_positions():
		center += pos
	if _manager.get_count() > 0:
		_face(center / _manager.get_count())
	await wait(0.3)
	await save_screenshot("2026-12-07_m4_welle.png")
	_waves.enabled = false


# --- Hilfen ---

func _reset_scene() -> void:
	_manager.clear()
	Settings.set_run_wave(0) # Grundschaden der Gegner (Welle 1), auch nach den Wellen-Tests
	_player.reset_for_run()
	_health.invulnerable = false
	_manager.frozen = true
	await wait(0.4)


## Gegner (Standard: Rekrut) "distance" Meter vom Spieler entfernt, "angle_deg" Grad links der Blickrichtung.
func _spawn_polar(distance: float, angle_deg: float, type: int = EnemyManager.Type.RECRUIT) -> int:
	var direction := _rig.get_view_forward().rotated(Vector3.UP, deg_to_rad(angle_deg))
	var pos := _player.global_position + direction * distance
	return _manager.spawn(type, Vector3(pos.x, 0.0, pos.z), true)


func _index(id: int) -> int:
	return _manager.index_of_id(id)


func _hp(id: int) -> float:
	return _manager.get_healths()[_index(id)]


func _visual(id: int) -> Node3D:
	return _manager._visuals[_index(id)]


func _player_flat() -> Vector2:
	return Vector2(_player.global_position.x, _player.global_position.z)


func _distance_to(id: int) -> float:
	return _manager.get_positions()[_index(id)].distance_to(_player_flat())


## Blick waagerecht zu diesem Punkt drehen.
func _face(point: Vector2) -> void:
	var to := point - _player_flat()
	if to.length_squared() < 0.0001:
		return
	_rig.set_yaw(atan2(-to.x, -to.y))


func _teleport_enemy(id: int, pos: Vector2) -> void:
	_manager._positions[_index(id)] = pos


## Schickt alle wartenden Gruppen sofort (keine Wartezeit, kein Abstand) und wartet zwei Takte.
func _fast_forward_spawns() -> void:
	for job: Dictionary in _waves._jobs:
		job["delay"] = 0.0
		job["interval"] = 0.0
		job["timer"] = 0.0
	await _frames_physics(2)


## Nimmt alle Gegner der Welle bis auf "leave" sofort heraus (ohne Umkippen: Der Test räumt hunderte
## Gegner in Sekunden ab, die umkippenden Modelle würden sonst den Pool leeren) und wartet zwei Takte.
func _kill_wave(number: int, leave: int) -> void:
	_waves._prune(number)
	var ids: PackedInt32Array = _waves._wave_ids.get(number, PackedInt32Array())
	var targets := PackedInt32Array()
	for k in maxi(0, ids.size() - leave):
		targets.append(_manager.index_of_id(ids[k]))
	targets.sort()
	for k in range(targets.size() - 1, -1, -1):
		_manager.despawn(targets[k])
	await _frames_physics(2)


func _frames_physics(count: int) -> void:
	for k in count:
		await get_tree().physics_frame


## Ein Klick als Eingabe-Ereignis (wie die echte Maus). Input.action_press() aus einem Skript meldet
## "gerade gedrückt" erst einen Takt später, das zählte sonst als zweiter, gemerkter Klick.
func _click() -> void:
	press_action("attack")
	await _frames_physics(3)


func _parry() -> void:
	Input.action_press("parry")
	await get_tree().physics_frame
	await get_tree().physics_frame
	Input.action_release("parry")


## Wartet, bis der Gegner ausholt und höchstens noch "seconds" bis zum Schlag hat.
func _wait_windup_left(id: int, seconds: float) -> void:
	for frame in int(4.0 / TICK):
		var info := _manager.get_attack_info(_index(id))
		if info["state"] == EnemyManager.AttackState.WINDUP and info["time_left"] <= seconds:
			return
		await get_tree().physics_frame
	check("(Hilfe) Gegner hat ausgeholt", false)


func _wait_spear_state(id: int, state: int, timeout: float) -> void:
	for frame in int(timeout / TICK):
		if _index(id) >= 0 and _manager.get_spear_info(_index(id))["state"] == state:
			return
		await get_tree().physics_frame
	check("(Hilfe) Speerkämpfer erreicht Zustand %d" % state, false)


## Wartet höchstens "timeout" Sekunden auf einen Treffer am Spieler. true = getroffen.
func _wait_player_hit(timeout: float) -> bool:
	var before := _health.current
	for frame in int(timeout / TICK):
		await get_tree().physics_frame
		if _health.current < before:
			return true
	return false


## Stoß-Dash (Rechtsklick) quer zum Speerkämpfer. look_back: danach wieder zu ihm schauen (beim Speer-
## Senken, sonst stürmt er nicht los, weil er nicht mehr im Sichtfeld steht).
func _dash_sideways(id: int, look_back: bool) -> void:
	var spear_pos := _manager.get_positions()[_index(id)]
	var to_spear := spear_pos - _player_flat()
	_face(_player_flat() + Vector2(-to_spear.y, to_spear.x))
	await get_tree().physics_frame
	press_action("thrust")
	await _frames_physics(2)
	if look_back:
		_face(spear_pos)


## Wartet, bis der stürmende Speerkämpfer in höchstens "seconds" ankommt.
func _wait_contact_in(id: int, seconds: float) -> void:
	for frame in int(5.0 / TICK):
		var info := _manager.get_spear_info(_index(id))
		if info["state"] == EnemyManager.AttackState.CHARGING and (_distance_to(id) - CHARGE_RANGE) / CHARGE_SPEED <= seconds:
			return
		await get_tree().physics_frame
	check("(Hilfe) Speerkämpfer stürmt heran", false)


## Zeiten ab Beobachtungsbeginn: Speer senken, Losstürmen, Treffer (-1 = nicht passiert).
func _watch_charge(id: int, timeout: float) -> Dictionary:
	var result := {"windup": -1.0, "charge": -1.0, "hit": -1.0}
	var health_before := _health.current
	var time := 0.0
	while time < timeout:
		await get_tree().physics_frame
		time += TICK
		var index := _index(id)
		if index < 0:
			break
		var state: int = _manager.get_spear_info(index)["state"]
		if state == EnemyManager.AttackState.CHARGE_WINDUP and result["windup"] < 0.0:
			result["windup"] = time
		if state == EnemyManager.AttackState.CHARGING and result["charge"] < 0.0:
			result["charge"] = time
		if _health.current < health_before:
			result["hit"] = time
			break
	return result


## Schreibt jeden Treffer am Spieler mit: [{"time": s, "damage": d}].
func _record_hits(seconds: float) -> Array[Dictionary]:
	var hits: Array[Dictionary] = []
	var last := _health.current
	var time := 0.0
	while time < seconds:
		await get_tree().physics_frame
		time += TICK
		if _health.current < last:
			hits.append({"time": snappedf(time, 0.001), "damage": snappedf(last - _health.current, 0.01)})
			last = _health.current
	return hits
