extends "res://tests/check_base.gd"
## Automatischer Check für die Waffenwahl (Fabi 2026-12-08, KONZEPT §12 #24, Experiment-Zweig):
## Zweihandschwert, Rundschild und Kettenmesser. Seit Fabi 2026-12-09, vierte Runde: kein Tap, kein Aufladen, keine
## Ausdauer. LMB geht sofort los (halten = Dauerangriff), RMB hat eine Abklingzeit, Q = Ulti.
##  - Ausrüsten: Modell, Hände, Animationen und Karten wechseln mit der Waffe
##  - Rundschild: Schildwurf sofort und schnell (Hin- und Rückweg treffen, kommt zum Spieler zurück,
##    solange er fliegt keine Parade, Klicks werden gemerkt), Schildansturm (hält nicht an, schiebt zur
##    Seite, betäubt, Abklingzeit), Schildbeben (Q: Beben betäubt, dann fliegt der Schild von Gegner zu
##    Gegner), längeres Parierfenster
##  - Kettenmesser: Wurf durchbohrt alle auf der Linie, Kettenzug fast sofort (Kill = sofort wieder
##    bereit, Fehlwurf = kurze Abklingzeit), Todesreigen (Q: markieren, dann von Ziel zu Ziel ziehen)
##  - Level-up-Karten passen zur Waffe
##  - Waffenwahl-Bildschirm: pausiert, kurze Sperre, Tasten 1/2/3, Enter = letzte Waffe, Klick
##
## Start mit der Konsolen-Version von Godot (im Projektordner):
##   nur Logik, ohne Fenster:  <Godot>_console.exe --headless --path . res://tests/weapons_check.tscn
##   mit Fenster und Bildern:  <Godot>_console.exe --path . res://tests/weapons_check.tscn

const SHOT_PREFIX := "2026-12-09_r4_"

var _main: Node
var _manager: EnemyManager
var _player: Player
var _sword: Sword
var _cooldowns: Cooldowns
var _rig: CameraRig
var _cards: Upgrades
var _select: CanvasLayer


func _ready() -> void:
	_main = load_main(false, true) # keine Wellen, unverwundbar, Gunst und XP aus
	_manager = _main.get_node("EnemyManager")
	_player = _main.get_node("Player")
	_sword = _player.sword
	_cooldowns = _player.cooldowns
	_rig = _player.camera_rig
	_cards = _player.upgrades
	_select = _main.get_node("WeaponSelect")
	await wait(0.3)
	await _check_equip()
	await _check_shield_throw()
	await _check_shield_charge()
	await _check_shield_ult()
	await _check_shield_parry()
	await _check_knife_throw()
	await _check_chain_pull()
	await _check_knife_ult()
	_check_cards()
	await _check_select_screen()
	if is_windowed():
		await _screenshots()
	else:
		print("(ohne Fenster: Screenshots übersprungen)")
	_player.equip("schwert")
	finish("WEAPONS-CHECK")


func _check_equip() -> void:
	print("--- Ausrüsten ---")
	check("Ohne Wahl: Zweihandschwert", _sword.weapon == "schwert" and Settings.weapon == "schwert")
	check("Waffenwahl ist in Tests zu", not _select.is_open() and not get_tree().paused)
	for id: String in ["schild", "kette", "schwert"]:
		_player.equip(id)
		await frames(2)
		var model: String = Sword.WEAPONS[id]["model"]
		var shown := true
		for other in ["Sword", "Shield", "Knife"]:
			shown = shown and (_sword.get_node("Pivot/" + other) as Node3D).visible == (other == model)
		var animation := _sword.get_node("AnimationPlayer") as AnimationPlayer
		var expected := String(Sword.WEAPONS[id]["prefix"]) + "rest"
		check("%s: nur das eigene Modell sichtbar, Ruhehaltung \"%s\", Karten der Waffe" % [Texts.t("weapon_" + id), expected],
			shown and animation.current_animation == expected and _cards.weapon == id and _sword.weapon == id,
			"Animation " + animation.current_animation)
		check("%s: Kette nur beim Kettenmesser" % Texts.t("weapon_" + id), (_sword.get_node("Pivot/Chain") as Node3D).visible == (id == "kette"))
	var missing := PackedStringArray()
	var animation := _sword.get_node("AnimationPlayer") as AnimationPlayer
	for prefix in ["shield_", "knife_"]:
		for base in ["rest", "empty", "tap", "charge", "throw", "thrust", "parry", "counter"]:
			if not animation.has_animation(prefix + base):
				missing.append(prefix + base)
	check("Alle Haltungen für Schild und Messer vorhanden", missing.is_empty(), ", ".join(missing))


# --- Rundschild ---

func _check_shield_throw() -> void:
	print("--- Rundschild: Schildwurf ---")
	await _reset_scene("schild")
	var moves := _sword.get_moves() as ShieldMoves
	var near := _spawn_polar(4.0, 0.0)
	var far := _spawn_polar(8.0, 0.0)
	var damage := Balance.get_float("shield.throw.damage")
	var start := Time.get_ticks_msec()
	await _click()
	await wait(Balance.get_float("shield.throw.release_time") + 0.03)
	check("Ein Klick: Schild fliegt sofort (Hand leer)", _sword.is_weapon_away() and not (_sword.get_node("Pivot/Shield") as Node3D).visible)
	press_action("parry")
	await frames(3)
	check("Schild in der Luft: keine Parade", _sword.get_state() != Sword.State.PARRYING, str(_sword.get_state()))
	await _wait_until(func() -> bool: return moves.flight == ShieldMoves.Flight.BACK, 2.0)
	check("Hinweg trifft beide Gegner auf der Linie (je %.0f Schaden)" % damage, moves.hits_out == 2 and is_equal_approx(_hp_of(near), 100.0 - damage) and is_equal_approx(_hp_of(far), 100.0 - damage), "%d Treffer, %.0f / %.0f HP" % [moves.hits_out, _hp_of(near), _hp_of(far)])
	await _wait_until(func() -> bool: return not _sword.is_weapon_away(), 3.0)
	var flight := (Time.get_ticks_msec() - start) / 1000.0
	check("Rückweg trifft noch einmal", moves.hits_back >= 1, "%d Treffer" % moves.hits_back)
	check("Schnell wieder in der Hand (%.2f s für 2 × %.0f m)" % [flight, Balance.get_float("shield.throw.range")], not _sword.is_weapon_away() and flight < 1.0, "%.2f s" % flight)
	# Klick während des Flugs wird gemerkt: Der nächste Wurf geht los, sobald der Schild zurück ist.
	await _reset_scene("schild")
	moves = _sword.get_moves() as ShieldMoves
	await _click()
	await wait(0.25)
	await _click()
	check("(Vorbereitung) Klick, während der Schild fliegt", _sword.is_weapon_away())
	await _wait_until(func() -> bool: return not _sword.is_weapon_away(), 2.0)
	await _settle()
	await wait(Balance.get_float("shield.throw.release_time") + 0.03)
	check("Gemerkter Klick: Schild fliegt gleich wieder los", _sword.is_weapon_away() and moves.flight == ShieldMoves.Flight.OUT, str(moves.flight))
	await _wait_until(func() -> bool: return not _sword.is_weapon_away(), 3.0)
	# LMB halten = ein Wurf nach dem anderen.
	await _reset_scene("schild")
	moves = _sword.get_moves() as ShieldMoves
	_spawn_polar(6.0, 0.0)
	Input.action_press("attack")
	await wait(2.0)
	Input.action_release("attack")
	check("LMB 2 s halten: mindestens 2 Würfe hintereinander", moves.hits_out >= 2, "%d Treffer" % moves.hits_out)
	await _wait_until(func() -> bool: return not _sword.is_weapon_away(), 3.0)
	# Kommt auch zurück, wenn der Spieler inzwischen woanders steht.
	await _reset_scene("schild")
	moves = _sword.get_moves() as ShieldMoves
	await _click()
	await wait(0.2)
	_player.global_position += _rig.get_view_forward().cross(Vector3.UP).normalized() * 5.0
	await _wait_until(func() -> bool: return not _sword.is_weapon_away(), 4.0)
	var shield_pos := moves.get_position()
	var gap := Vector2(shield_pos.x, shield_pos.z).distance_to(Vector2(_player.global_position.x, _player.global_position.z))
	check("Schild findet den Spieler, auch wenn er zur Seite gelaufen ist", not _sword.is_weapon_away() and gap < 1.5, "Abstand beim Fangen %.2f m" % gap)


func _check_shield_charge() -> void:
	print("--- Rundschild: Schildansturm ---")
	await _reset_scene("schild")
	var moves := _sword.get_moves() as ShieldMoves
	var forward := _flat_forward()
	var side := forward.orthogonal()
	var start := Vector2(_player.global_position.x, _player.global_position.z)
	var ids: Array[int] = []
	var lateral_before: Array[float] = []
	for k in 3:
		var offset := 0.25 if k % 2 == 0 else -0.25
		var pos := start + forward * (2.5 + 2.5 * k) + side * offset
		ids.append(_manager.spawn(EnemyManager.Type.RECRUIT, Vector3(pos.x, 0.0, pos.y), true))
		lateral_before.append(absf((pos - start).dot(side)))
	var stunned_before := moves.stunned
	await _press_thrust()
	await _wait_until(func() -> bool: return not _player.is_dashing(), 2.0)
	var travelled := Vector2(_player.global_position.x, _player.global_position.z).distance_to(start)
	check("Ein Klick: Ansturm %.0f m, hält nicht am ersten Gegner" % Balance.get_float("shield.charge.distance"), travelled > Balance.get_float("shield.charge.distance") - 1.0, "%.1f m" % travelled)
	var all_hit := true
	var all_stunned := true
	var all_aside := true
	for k in ids.size():
		var index := _manager.index_of_id(ids[k])
		all_hit = all_hit and index >= 0 and _manager.get_healths()[index] < 100.0
		all_stunned = all_stunned and index >= 0 and _manager.is_stunned(index)
		if index >= 0:
			var lateral := absf((_manager.get_positions()[index] - start).dot(side))
			all_aside = all_aside and lateral > lateral_before[k] + 0.5
	check("Alle 3 Gegner auf dem Weg getroffen", all_hit)
	check("Alle 3 betäubt (%.1f s)" % Balance.get_float("shield.charge.stun"), all_stunned and moves.stunned - stunned_before == 3)
	check("Alle 3 zur Seite geschoben, nicht nach vorne", all_aside)
	check("Abklingzeit %.0f s läuft" % Balance.get_float("shield.charge.cooldown"), not _cooldowns.is_ready("rmb") and _cooldowns.time_left("rmb") > Balance.get_float("shield.charge.cooldown") - 1.0, "%.1f s" % _cooldowns.time_left("rmb"))
	var here := _player.global_position
	await _press_thrust()
	await wait(0.3)
	check("Während der Abklingzeit: kein zweiter Ansturm", _player.global_position.distance_to(here) < 1.0, "%.2f m" % _player.global_position.distance_to(here))


func _check_shield_ult() -> void:
	print("--- Rundschild: Schildbeben (Q) ---")
	await _reset_scene("schild")
	var moves := _sword.get_moves() as ShieldMoves
	var radius := moves.quake_radius()
	var ring: Array[int] = []
	for angle in [0.0, 70.0, 150.0, 220.0, 290.0]:
		ring.append(_spawn_polar(3.0 + ring.size() * 0.7, angle))
	var outside := _spawn_polar(radius + 2.0, 30.0)
	press_action("ultimate")
	await frames(3)
	check("Q: Schildbeben startet, unverwundbar", _sword.get_state() == Sword.State.ULTING and _sword.is_invulnerable())
	await wait(Balance.get_float("shield.ult.hit_time") + 0.05)
	var quake := Balance.get_float("shield.ult.damage")
	var all_stunned := true
	var all_hit := true
	for id in ring:
		var index := _manager.index_of_id(id)
		all_stunned = all_stunned and index >= 0 and _manager.is_stunned(index)
		all_hit = all_hit and is_equal_approx(_hp_of(id), 100.0 - quake)
	check("Beben trifft alle 5 rundherum (%.0f Schaden) und betäubt sie" % quake, all_hit and all_stunned and moves.quake_hits == 5, "%d getroffen" % moves.quake_hits)
	check("Außerhalb von %.0f m: nichts" % radius, is_equal_approx(_hp_of(outside), 100.0) and not _manager.is_stunned(_manager.index_of_id(outside)))
	await _wait_until(func() -> bool: return _sword.is_weapon_away(), 1.0)
	check("Phase 2: Der Schild fliegt los", _sword.is_weapon_away() and not _sword.is_invulnerable())
	await _wait_until(func() -> bool: return not _sword.is_weapon_away(), 4.0)
	var storm := Balance.get_float("shield.ult.storm_damage")
	var all_storm := true
	var hps := PackedStringArray()
	for id in ring:
		all_storm = all_storm and is_equal_approx(_hp_of(id), 100.0 - quake - storm)
		hps.append("%.0f" % _hp_of(id))
	check("Der Schild trifft jeden Betäubten (%.0f Schaden) und kommt zurück" % storm, all_storm and moves.storm_hits == 5 and not _sword.is_weapon_away(), "%d Treffer, HP %s" % [moves.storm_hits, " ".join(hps)])
	check("Abklingzeit der Ulti läuft (%.0f s)" % Balance.get_float("shield.ult.cooldown"), _cooldowns.time_left("ult") > Balance.get_float("shield.ult.cooldown") - 3.0, "%.1f s" % _cooldowns.time_left("ult"))


func _check_shield_parry() -> void:
	print("--- Rundschild: Parade ---")
	await _reset_scene("schwert")
	var sword_window := await _measure_parry_window()
	await _reset_scene("schild")
	var shield_window := await _measure_parry_window()
	var factor := Balance.get_float("shield.parry_window_factor")
	check("Parierfenster mit Schild ×%.1f (Schwert %.2f s, Schild %.2f s)" % [factor, sword_window, shield_window], absf(shield_window / sword_window - factor) < 0.15)


# --- Kettenmesser ---

func _check_knife_throw() -> void:
	print("--- Kettenmesser: Messerwurf ---")
	await _reset_scene("kette")
	var moves := _sword.get_moves() as KnifeMoves
	var ids: Array[int] = []
	for k in 4:
		ids.append(_spawn_polar(3.0 + 3.0 * k, 0.0))
	var damage := Balance.get_float("knife.throw.damage")
	await _click()
	await wait(0.3)
	var hit := PackedInt32Array()
	for id in ids:
		hit.append(1 if is_equal_approx(_hp_of(id), 100.0 - damage) else 0)
	check("Ein Klick: Wurf durchbohrt alle 4 Gegner auf der Linie (je %.0f Schaden)" % damage, hit == PackedInt32Array([1, 1, 1, 1]) and moves.throw_hits == 4, str(hit))
	await _wait_until(func() -> bool: return not _sword.is_weapon_away(), 2.0)
	check("Kette holt das Messer zurück", not _sword.is_weapon_away() and (_sword.get_node("Pivot/Knife") as Node3D).visible)
	await _reset_scene("kette")
	var close := _spawn_polar(1.2, 0.0)
	await _click()
	await wait(0.3)
	check("Trifft auch direkt vor der Brust (1,2 m)", _hp_of(close) < 100.0, "%.1f HP" % _hp_of(close))
	# LMB halten: ein Wurf nach dem anderen.
	await _reset_scene("kette")
	moves = _sword.get_moves() as KnifeMoves
	_spawn_polar(8.0, 0.0)
	Input.action_press("attack")
	await wait(1.5)
	Input.action_release("attack")
	await _wait_until(func() -> bool: return not _sword.is_weapon_away(), 2.0)
	check("LMB 1,5 s halten auf 8 m: mindestens 3 Würfe", moves.throw_hits >= 3, "%d" % moves.throw_hits)


func _check_chain_pull() -> void:
	print("--- Kettenmesser: Kettenzug ---")
	await _reset_scene("kette")
	var moves := _sword.get_moves() as KnifeMoves
	var forward := _flat_forward()
	var start := Vector2(_player.global_position.x, _player.global_position.z)
	var target := _spawn_polar(9.0, 0.0)
	var line_pos := start + forward * 4.5 + forward.orthogonal() * 0.15
	var on_line := _manager.spawn(EnemyManager.Type.RECRUIT, Vector3(line_pos.x, 0.0, line_pos.y), true)
	# Ziel vorher anschlagen, damit der Zug es tötet.
	var pull := moves.pull_damage()
	_manager.hit(PackedInt32Array([_manager.index_of_id(target)]), 100.0 - pull + 5.0, 0.0, PackedVector2Array([start]))
	var target_pos := _manager.get_positions()[_manager.index_of_id(target)]
	await wait(0.2)
	check("Ziel = Gegner am Fadenkreuz", moves.find_pull_target() == _manager.index_of_id(target))
	await _press_thrust()
	await wait(0.2)
	var reached := Vector2(_player.global_position.x, _player.global_position.z).distance_to(target_pos)
	check("Fast sofort: nach 0,2 s steht der Gladiator am Ziel (9 m)", reached < 1.6, "%.2f m vor dem Ziel" % reached)
	await _wait_until(func() -> bool: return not moves.is_pulling(), 2.0)
	check("Gegner auf dem Weg bekommt Schaden", _hp_of(on_line) > 0.0 and _hp_of(on_line) < 100.0, "%.1f HP" % _hp_of(on_line))
	check("Ziel stirbt am Ende des Zugs (%.0f Schaden)" % pull, _hp_of(target) < 0.0 and moves.pull_kills == 1)
	check("Kill mit dem Zug: Kettenzug sofort wieder bereit", moves.refunds == 1 and _cooldowns.is_ready("rmb"), "%.1f s" % _cooldowns.time_left("rmb"))
	# Ohne Kill: volle Abklingzeit.
	await _reset_scene("kette")
	moves = _sword.get_moves() as KnifeMoves
	var tough := _spawn_polar(6.0, 0.0)
	await _press_thrust()
	await _wait_until(func() -> bool: return not moves.is_pulling(), 2.0)
	check("Ohne Kill: %.0f Schaden, Abklingzeit %.1f s" % [pull, Balance.get_float("knife.pull.cooldown")], is_equal_approx(_hp_of(tough), 100.0 - pull) and _cooldowns.time_left("rmb") > Balance.get_float("knife.pull.cooldown") - 0.6, "%.1f s" % _cooldowns.time_left("rmb"))
	# Kein Ziel in Reichweite: Messer fliegt ins Leere, kurze Abklingzeit, der Gladiator bleibt stehen.
	await _reset_scene("kette")
	moves = _sword.get_moves() as KnifeMoves
	_spawn_polar(moves.pull_range() + 4.0, 0.0)
	var here := _player.global_position
	await _press_thrust()
	check("Fehlwurf: nur %.1f s Abklingzeit" % Balance.get_float("knife.pull.miss_cooldown"), _cooldowns.time_left("rmb") <= Balance.get_float("knife.pull.miss_cooldown") and not _cooldowns.is_ready("rmb"), "%.2f s" % _cooldowns.time_left("rmb"))
	await _wait_until(func() -> bool: return not moves.is_pulling(), 3.0)
	check("Ohne Ziel: Fehlwurf, kein Zug", moves.last_pull_target == -1 and _player.global_position.distance_to(here) < 0.3, "%.2f m bewegt" % _player.global_position.distance_to(here))


func _check_knife_ult() -> void:
	print("--- Kettenmesser: Todesreigen (Q) ---")
	await _reset_scene("kette")
	var moves := _sword.get_moves() as KnifeMoves
	press_action("ultimate")
	await frames(3)
	check("Kein Gegner vorne: Q macht nichts, keine Abklingzeit", _sword.get_state() == Sword.State.READY and _cooldowns.is_ready("ult"))
	var marked: Array[int] = [_spawn_polar(5.0, -20.0), _spawn_polar(9.0, 15.0), _spawn_polar(13.0, -5.0)]
	var behind := _spawn_polar(4.0, 180.0)
	var start := Time.get_ticks_msec()
	press_action("ultimate")
	await frames(3)
	var all_marked := true
	for id in marked:
		all_marked = all_marked and _manager.is_stunned(_manager.index_of_id(id))
	check("Q: die 3 Gegner vorne sind markiert (betäubt), unverwundbar", _sword.get_state() == Sword.State.ULTING and all_marked and _sword.is_invulnerable())
	check("Hinter dem Gladiator: nicht markiert", not _manager.is_stunned(_manager.index_of_id(behind)))
	await _wait_until(func() -> bool: return _sword.get_state() == Sword.State.READY, 4.0)
	var time := (Time.get_ticks_msec() - start) / 1000.0
	var all_dead := true
	for id in marked:
		all_dead = all_dead and _hp_of(id) < 0.0
	check("Die Kette zieht von Ziel zu Ziel: alle 3 tot (%.0f Schaden pro Ziel)" % moves.ult_damage(), all_dead and moves.dance_kills == 3, "%d Kills" % moves.dance_kills)
	check("Schnell: nach %.2f s vorbei (unter 1,5 s), danach verwundbar" % time, time < 1.5 and not _sword.is_invulnerable(), "%.2f s" % time)
	check("Hinter dem Gladiator: unverletzt", is_equal_approx(_hp_of(behind), 100.0))
	check("Abklingzeit der Ulti läuft (%.0f s)" % Balance.get_float("knife.ult.cooldown"), _cooldowns.time_left("ult") > Balance.get_float("knife.ult.cooldown") - 3.0, "%.1f s" % _cooldowns.time_left("ult"))


# --- Karten und Waffenwahl ---

func _check_cards() -> void:
	print("--- Level-up-Karten pro Waffe ---")
	for id: String in ["schwert", "schild", "kette"]:
		_player.equip(id)
		_cards.reset()
		var seen := {}
		var wrong := PackedStringArray()
		for roll in 300:
			for card in _cards.roll_choices(3):
				seen[card] = true
				var tag: String = _cards.get_card(card)["weapon_tag"]
				if tag != "alle" and tag != id and not wrong.has(card):
					wrong.append(card)
		var own := 0
		for card in _cards.get_ids():
			if _cards.get_card(card)["weapon_tag"] == id and seen.has(card):
				own += 1
		var own_total := 0
		for card in _cards.get_ids():
			if _cards.get_card(card)["weapon_tag"] == id:
				own_total += 1
		check("%s: nur passende Karten, alle %d eigenen kommen vor" % [Texts.t("weapon_" + id), own_total], wrong.is_empty() and own == own_total, ", ".join(wrong) + " eigene %d" % own)
	_cards.reset()
	_player.equip("schwert")


func _check_select_screen() -> void:
	print("--- Waffenwahl-Bildschirm ---")
	_select.open()
	await frames(2)
	check("Öffnet und pausiert das Spiel", _select.is_open() and get_tree().paused)
	check("Drei Waffen in fester Reihenfolge", _select.get_ids() == PackedStringArray(["schwert", "schild", "kette"]))
	check("Gleich nach dem Öffnen zählt kein Klick (Sperre)", not _select.choose(1) and _select.is_open())
	await wait(Balance.get_float("weapons.select_input_delay") + 0.1)
	_press_key(KEY_2)
	await frames(3)
	check("Taste 2 = Rundschild, Spiel läuft weiter", Settings.weapon == "schild" and _sword.weapon == "schild" and not _select.is_open() and not get_tree().paused)
	_select.open()
	await frames(2)
	var keys: Array[String] = []
	for button in _find_buttons(_select):
		keys.append((button.get_node("VBox/Key") as Label).text)
	check("Karte des Rundschilds zeigt \"%s\"" % Texts.t("weapon_last"), keys.size() == 3 and keys[1].contains(Texts.t("weapon_last")) and not keys[0].contains(Texts.t("weapon_last")), " | ".join(keys))
	await wait(Balance.get_float("weapons.select_input_delay") + 0.1)
	_press_key(KEY_ENTER)
	await frames(3)
	check("Enter = zuletzt gewählte Waffe (Rundschild)", Settings.weapon == "schild" and not _select.is_open())
	_select.open()
	await wait(Balance.get_float("weapons.select_input_delay") + 0.1)
	var buttons := _find_buttons(_select)
	buttons[2].pressed.emit()
	await frames(3)
	check("Klick auf die dritte Karte = Kettenmesser", Settings.weapon == "kette" and _sword.weapon == "kette" and not get_tree().paused)
	check("Esc öffnet während der Wahl kein Pausenmenü", await _escape_blocked())
	_player.equip("schwert")
	Settings.weapon = "schwert"


func _escape_blocked() -> bool:
	_select.open()
	await frames(2)
	press_action("pause")
	await frames(3)
	var blocked: bool = not _main.get_node("PauseMenu").visible
	await wait(Balance.get_float("weapons.select_input_delay") + 0.1)
	_select.choose(2)
	await frames(2)
	return blocked


func _screenshots() -> void:
	print("--- Screenshots ---")
	await _reset_scene("schwert")
	_manager.frozen = true
	for k in 5:
		_spawn_polar(7.0 + k * 0.8, -20.0 + k * 10.0)
	_select.open()
	await wait(0.4)
	await save_screenshot(SHOT_PREFIX + "waffenwahl.png")
	_select.choose(1)
	await wait(0.4)
	await save_screenshot(SHOT_PREFIX + "schild_in_der_hand.png")
	await _click()
	await wait(0.15)
	await save_screenshot(SHOT_PREFIX + "schildwurf.png")
	await _wait_until(func() -> bool: return not _sword.is_weapon_away(), 4.0)
	await _reset_scene("schild")
	for angle in [-30.0, 0.0, 30.0, 120.0, 240.0]:
		_spawn_polar(4.0, angle)
	press_action("ultimate")
	await wait(0.45)
	await save_screenshot(SHOT_PREFIX + "schildbeben.png")
	await _wait_until(func() -> bool: return not _sword.is_weapon_away(), 4.0)
	await _reset_scene("kette")
	_manager.frozen = true
	_spawn_polar(9.0, 0.0)
	for k in 4:
		_spawn_polar(7.0 + k * 0.8, -30.0 + k * 15.0)
	await wait(0.3)
	await save_screenshot(SHOT_PREFIX + "kettenmesser_in_der_hand.png")
	press_action("thrust")
	await wait(0.06)
	await save_screenshot(SHOT_PREFIX + "kettenzug.png")
	await _wait_until(func() -> bool: return not (_sword.get_moves() as KnifeMoves).is_pulling(), 3.0)
	await _reset_scene("kette")
	for k in 4:
		_spawn_polar(6.0 + k * 2.0, -30.0 + k * 20.0)
	press_action("ultimate")
	await wait(0.15)
	await save_screenshot(SHOT_PREFIX + "todesreigen.png")
	await _wait_until(func() -> bool: return _sword.get_state() == Sword.State.READY, 4.0)


# --- Hilfen ---

func _reset_scene(weapon: String) -> void:
	_manager.clear()
	_player.equip(weapon)
	_player.reset_for_run()
	_manager.frozen = true
	await wait(0.4)


func _flat_forward() -> Vector2:
	var forward := _rig.get_view_forward()
	return Vector2(forward.x, forward.z).normalized()


func _spawn_polar(distance: float, angle_deg: float, type: int = EnemyManager.Type.RECRUIT) -> int:
	var direction := _rig.get_view_forward().rotated(Vector3.UP, deg_to_rad(angle_deg))
	var pos := _player.global_position + direction * distance
	return _manager.spawn(type, Vector3(pos.x, 0.0, pos.z), true)


func _hp_of(id: int) -> float:
	var index := _manager.index_of_id(id)
	return -1.0 if index < 0 else _manager.get_healths()[index]


func _distance_to(id: int) -> float:
	var index := _manager.index_of_id(id)
	return _manager.get_positions()[index].distance_to(Vector2(_player.global_position.x, _player.global_position.z))


## Ein Klick als Eingabe-Ereignis (wie die echte Maus). Input.action_press() aus einem Skript meldet
## "gerade gedrückt" erst einen Takt später, das zählte sonst als zweiter, gemerkter Klick.
func _click() -> void:
	press_action("attack")
	await _settle()


func _press_thrust() -> void:
	press_action("thrust")
	await _settle()


func _measure_parry_window() -> float:
	var front := Vector2(_player.global_position.x, _player.global_position.z) + _flat_forward() * 1.5
	Input.action_press("parry")
	await get_tree().physics_frame
	Input.action_release("parry")
	var open_ticks := 0
	for tick in 120:
		await get_tree().physics_frame
		if _sword.is_parry_open(front):
			open_ticks += 1
		elif open_ticks > 0:
			break
	await wait(Balance.get_float("parry.fail_recover") + 0.2)
	return open_ticks / float(Engine.physics_ticks_per_second)


## Ein paar Physik-Takte warten, bis das Schwert eine gerade losgelassene Taste verarbeitet hat.
func _settle() -> void:
	for i in 3:
		await get_tree().physics_frame


func _wait_until(condition: Callable, timeout: float) -> void:
	var end := Time.get_ticks_msec() + int(timeout * 1000.0)
	while not condition.call() and Time.get_ticks_msec() < end:
		await get_tree().physics_frame


func _press_key(key: Key) -> void:
	for pressed in [true, false]:
		var event := InputEventKey.new()
		event.physical_keycode = key
		event.keycode = key
		event.pressed = pressed
		Input.parse_input_event(event)


func _find_buttons(node: Node) -> Array[Button]:
	var found: Array[Button] = []
	for child in node.get_children():
		if child is Button:
			found.append(child)
		found.append_array(_find_buttons(child))
	return found
