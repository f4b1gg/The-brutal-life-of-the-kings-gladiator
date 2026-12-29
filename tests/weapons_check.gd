extends "res://tests/check_base.gd"
## Automatischer Check für die Waffenwahl (Fabi 2026-12-08, KONZEPT §12 #24, Experiment-Zweig):
## Zweihandschwert, Rundschild und Kriegshammer (seit 2026-12-28 statt Kettenmesser). Seit Fabi 2026-12-09, vierte Runde: kein Tap, kein Aufladen, keine
## Ausdauer. LMB geht sofort los (halten = Dauerangriff), RMB hat eine Abklingzeit, Q = Ulti.
##  - Ausrüsten: Modell, Hände, Animationen und Karten wechseln mit der Waffe
##  - Rundschild: Schildwurf sofort und schnell (Hin- und Rückweg treffen, kommt zum Spieler zurück,
##    solange er fliegt keine Parade, Klicks werden gemerkt), Schildansturm (hält nicht an, schiebt zur
##    Seite, betäubt, Abklingzeit), Schildbeben (Q: Beben betäubt, dann fliegt der Schild von Gegner zu
##    Gegner), längeres Parierfenster
##  - Schwert: Dreier-Kombo, jeder Schlag hat seine eigene Bewegung und startet sie neu
##  - Kriegshammer: Bodenschlag (Fläche, Rückstoß, Betäubung, jeder dritte reißt den Erdspalt auf),
##    Hammersprung (Punkt unter dem Fadenkreuz, in der Luft unverwundbar, Abklingzeit), Himmelsfall
##    (Q: alle in die Luft, dann zu Boden)
##  - Level-up-Karten passen zur Waffe
##  - Waffenwahl-Bildschirm: pausiert, kurze Sperre, Tasten 1/2/3, Enter = letzte Waffe, Klick
##
## Start mit der Konsolen-Version von Godot (im Projektordner):
##   nur Logik, ohne Fenster:  <Godot>_console.exe --headless --path . res://tests/weapons_check.tscn
##   mit Fenster und Bildern:  <Godot>_console.exe --path . res://tests/weapons_check.tscn

const SHOT_PREFIX := "2026-12-28_"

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
	# "-- teil1" (Schild) und "-- teil2" (Hammer) laufen gleichzeitig, ohne Angabe läuft alles.
	var args := OS.get_cmdline_user_args()
	if not args.has("teil2"):
		await _check_equip()
		await _check_shield_throw()
		await _check_shield_charge()
		await _check_shield_ult()
		await _check_shield_parry()
	if not args.has("teil1"):
		await _check_sword_combo()
		await _check_smash()
		await _check_leap()
		await _check_skyfall()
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
	for id: String in ["schild", "hammer", "schwert"]:
		_player.equip(id)
		await frames(2)
		var model: String = Sword.WEAPONS[id]["model"]
		var shown := true
		for other in ["Sword", "Shield", "Hammer"]:
			shown = shown and (_sword.get_node("Pivot/" + other) as Node3D).visible == (other == model)
		var animation := _sword.get_node("AnimationPlayer") as AnimationPlayer
		var expected := String(Sword.WEAPONS[id]["prefix"]) + "rest"
		check("%s: nur das eigene Modell sichtbar, Ruhehaltung \"%s\", Karten der Waffe" % [Texts.t("weapon_" + id), expected],
			shown and animation.current_animation == expected and _cards.weapon == id and _sword.weapon == id,
			"Animation " + animation.current_animation)
	var missing := PackedStringArray()
	var animation := _sword.get_node("AnimationPlayer") as AnimationPlayer
	var needed := {
		"": ["rest", "cleave", "cleave2", "cleave3", "thrust", "parry", "parry_hit", "counter"],
		"shield_": ["rest", "empty", "throw", "thrust", "parry", "parry_hit", "counter"],
		"hammer_": ["rest", "smash", "smash2", "smash3", "leap_up", "leap_hang", "leap_down", "lift", "skyfall", "parry", "parry_hit", "counter"],
	}
	for prefix: String in needed:
		for base: String in needed[prefix]:
			if not animation.has_animation(prefix + base):
				missing.append(prefix + base)
	check("Alle Bewegungen der drei Waffen vorhanden", missing.is_empty(), ", ".join(missing))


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
	await _wait_until(func() -> bool: return moves.flight == ShieldMoves.Flight.BACK, 2.0)
	check("Hinweg trifft beide Gegner auf der Linie (je %.0f Schaden)" % damage, moves.hits_out == 2 and is_equal_approx(_hp_of(near), 100.0 - damage) and is_equal_approx(_hp_of(far), 100.0 - damage), "%d Treffer, %.0f / %.0f HP" % [moves.hits_out, _hp_of(near), _hp_of(far)])
	await _wait_until(func() -> bool: return not _sword.is_weapon_away(), 3.0)
	var flight := (Time.get_ticks_msec() - start) / 1000.0
	check("Rückweg trifft noch einmal", moves.hits_back >= 1, "%d Treffer" % moves.hits_back)
	check("Schnell wieder in der Hand (%.2f s für 2 × %.0f m)" % [flight, Balance.get_float("shield.throw.range")], not _sword.is_weapon_away() and flight < 1.0, "%.2f s" % flight)
	# Parade während des Flugs (Fabi 2026-12-28: muss immer gehen): Er ist sofort wieder in der Hand.
	await _reset_scene("schild")
	await _click()
	await wait(Balance.get_float("shield.throw.release_time") + 0.1)
	var in_air := _sword.is_weapon_away()
	press_action("parry")
	await frames(3)
	check("Leertaste mit dem Schild in der Luft: sofort zurück in der Hand und Parade", in_air and _sword.get_state() == Sword.State.PARRYING and not _sword.is_weapon_away() and (_sword.get_node("Pivot/Shield") as Node3D).visible, str(_sword.get_state()))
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


# --- Schwert ---

func _check_sword_combo() -> void:
	print("--- Schwert: jeder Schlag ist zu sehen (Fabi 2026-12-28) ---")
	Settings.extras = true
	await _reset_scene("schwert")
	var animation := _sword.get_node("AnimationPlayer") as AnimationPlayer
	var pivot := _sword.get_node("Pivot") as Node3D
	var seen := PackedStringArray()
	var travelled := PackedFloat32Array()
	for k in 4:
		press_action("attack")
		await _settle()
		seen.append(animation.current_animation)
		# Wie weit schwingt die Klinge wirklich? (Drehung des Schwerts zwischen zwei Bildern, aufsummiert)
		var turned := 0.0
		var last := pivot.quaternion
		var end := Time.get_ticks_msec() + int(Balance.get_float("sword.cleave.interval") * 1000.0)
		while Time.get_ticks_msec() < end:
			await get_tree().process_frame
			turned += rad_to_deg(last.angle_to(pivot.quaternion))
			last = pivot.quaternion
		travelled.append(turned)
		await _wait_until(func() -> bool: return _sword.get_state() == Sword.State.READY, 1.0)
	check("Vier Schläge hintereinander: Kombo 1, 2, 3 und wieder 1", seen == PackedStringArray(["cleave", "cleave2", "cleave3", "cleave"]), ", ".join(seen))
	var smallest := travelled[0]
	for value in travelled:
		smallest = minf(smallest, value)
	check("Bei jedem Schlag schwingt die Klinge weit (kein Luftschlag)", smallest > 120.0, str(travelled))
	await wait(Balance.get_float("sword.combo_reset") + 0.1)
	press_action("attack")
	await _settle()
	check("Nach einer Pause beginnt die Kombo von vorne", animation.current_animation == "cleave", animation.current_animation)
	Settings.extras = false


# --- Kriegshammer ---

func _check_smash() -> void:
	print("--- Kriegshammer: Bodenschlag ---")
	Settings.extras = true # die Dreier-Kombo gehört zu den Extras
	await _reset_scene("hammer")
	var moves := _sword.get_moves() as HammerMoves
	var damage := Balance.get_float("hammer.smash.damage")
	var front := _spawn_polar(2.0, 0.0)
	var side := _spawn_polar(2.6, 45.0)
	var row := _spawn_polar(9.0, 0.0) # erst der Erdspalt kommt so weit
	var away := _spawn_polar(3.0, 180.0)
	await _click()
	await wait(Balance.get_float("hammer.smash.hit_time") + 0.08)
	check("Bodenschlag trifft alle im Kreis davor (je %.0f Schaden) und betäubt sie" % damage, moves.smash_hits == 2 and is_equal_approx(_hp_of(front), 100.0 - damage) and is_equal_approx(_hp_of(side), 100.0 - damage) and _manager.is_stunned(_manager.index_of_id(front)), "%d Treffer" % moves.smash_hits)
	check("Dahinter und weit vorne passiert nichts", is_equal_approx(_hp_of(row), 100.0) and is_equal_approx(_hp_of(away), 100.0))
	Input.action_press("attack")
	await _wait_until(func() -> bool: return moves.smashes >= 3, 4.0)
	Input.action_release("attack")
	await wait(0.7)
	check("Der dritte Schlag reißt den Erdspalt auf, er läuft bis zu den hinteren", moves.fissures == 1 and _hp_of(row) < 100.0, "%d Spalte, %.0f HP" % [moves.fissures, _hp_of(row)])
	Settings.extras = false


func _check_leap() -> void:
	print("--- Kriegshammer: Hammersprung ---")
	await _reset_scene("hammer")
	var moves := _sword.get_moves() as HammerMoves
	var start := _player.global_position
	var damage := moves.leap_damage()
	_rig.set_pitch(0.0) # waagerecht: volle Reichweite
	var distance := moves.leap_range()
	var under := _spawn_polar(distance, 5.0)
	var beside := _spawn_polar(distance + 2.0, -10.0)
	var passed := _spawn_polar(3.0, 0.0)
	var highest := 0.0
	var air := 0
	await _press_thrust()
	check("In der Luft unverwundbar", _sword.is_invulnerable() and moves.is_airborne())
	var began := Time.get_ticks_msec()
	while moves.is_airborne() and Time.get_ticks_msec() - began < 3000:
		highest = maxf(highest, _player.global_position.y - start.y)
		air += 1
		await get_tree().physics_frame
	var way := Vector2(_player.global_position.x - start.x, _player.global_position.z - start.z).length()
	check("Springt bis zum Zielpunkt (%.0f m weit, %.1f m hoch)" % [distance, highest], absf(way - distance) < 0.8 and distance >= 14.0 and highest > 5.0, "%.1f m" % way)
	check("Er ist lang genug oben, um zu zielen (gut eine Sekunde)", air / 60.0 > 1.1 and air / 60.0 < 1.8, "%.2f s in der Luft" % (air / 60.0))
	check("Einschlag: beide am Landeplatz getroffen (%.0f Schaden)" % damage, moves.leap_hits == 2 and is_equal_approx(_hp_of(under), 100.0 - damage) and is_equal_approx(_hp_of(beside), 100.0 - damage), "%d Treffer" % moves.leap_hits)
	check("Übersprungene Gegner bleiben heil", is_equal_approx(_hp_of(passed), 100.0))
	var cooldown := Balance.get_float("hammer.leap.cooldown")
	check("Abklingzeit läuft (%.1f s)" % cooldown, _cooldowns.time_left("rmb") > cooldown - 1.9 and _cooldowns.time_left("rmb") <= cooldown, "%.1f s" % _cooldowns.time_left("rmb"))
	await _wait_until(func() -> bool: return _sword.get_state() == Sword.State.READY, 2.0)
	await wait(0.4)
	check("Danach wieder am Boden und verwundbar", absf(_player.global_position.y - start.y) < 0.05 and not _sword.is_invulnerable(), "%.2f m" % (_player.global_position.y - start.y))
	# Blick nach unten: kurzer Sprung genau dorthin.
	await _reset_scene("hammer")
	start = _player.global_position
	_rig.set_pitch(-0.45)
	var goal := _sword.get_leap_target(moves.leap_range())
	await _press_thrust()
	await _wait_until(func() -> bool: return _sword.get_state() == Sword.State.READY, 3.0)
	way = Vector2(_player.global_position.x - goal.x, _player.global_position.z - goal.z).length()
	check("Blick nach unten: landet unter dem Fadenkreuz", way < 0.9 and Vector2(goal.x - start.x, goal.z - start.z).length() < 6.0, "%.2f m daneben" % way)
	# In der Luft umentscheiden: Er springt nach vorne los, dreht sich oben um 70 Grad und klickt.
	await _reset_scene("hammer")
	start = _player.global_position
	_rig.set_pitch(-0.2)
	await _press_thrust()
	await _wait_until(func() -> bool: return moves.is_aiming(), 2.0)
	check("Oben schwebt er und zielt noch", moves.is_aiming() and _player.global_position.y - start.y > 5.0, "%.1f m hoch" % (_player.global_position.y - start.y))
	_rig.set_yaw(_rig.get_yaw() + deg_to_rad(70.0))
	await wait(0.15)
	var turned := moves.get_goal()
	var shown := Vector2(turned.x - start.x, turned.y - start.z)
	await _click()
	var clicked := Engine.get_physics_frames()
	await _wait_until(func() -> bool: return not moves.is_airborne(), 2.0)
	var fall := (Engine.get_physics_frames() - clicked) / 60.0
	way = Vector2(_player.global_position.x - turned.x, _player.global_position.z - turned.y).length()
	check("Ein Klick stürzt sofort auf das neue Ziel", way < 0.6 and fall < 0.5 and absf(shown.angle_to(Vector2(0.0, -1.0))) > 0.4, "%.2f m daneben, nach %.2f s" % [way, fall])


func _check_skyfall() -> void:
	print("--- Kriegshammer: Himmelsfall (Q) ---")
	await _reset_scene("hammer")
	var moves := _sword.get_moves() as HammerMoves
	var ids: Array[int] = [_spawn_polar(3.0, 0.0), _spawn_polar(6.0, 120.0), _spawn_polar(8.0, -100.0)]
	var far := _spawn_polar(moves.ult_radius() + 2.0, 40.0)
	press_action("ultimate")
	await wait(Balance.get_float("hammer.ult.lift_time") * 0.6)
	var flying := ids.filter(func(id: int) -> bool: return _manager.is_lifted(_manager.index_of_id(id))).size()
	check("Alle im Umkreis schweben, der Gladiator ist unverwundbar", flying == 3 and _sword.is_invulnerable() and not _manager.is_lifted(_manager.index_of_id(far)), "%d in der Luft" % flying)
	await _wait_until(func() -> bool: return _sword.get_state() == Sword.State.READY, 4.0)
	var dead := ids.filter(func(id: int) -> bool: return _hp_of(id) < 0.0).size()
	check("Der Hammer schmettert sie zu Boden: alle 3 tot (%.0f Schaden)" % moves.ult_damage(), dead == 3 and is_equal_approx(_hp_of(far), 100.0), "%d tot" % dead)
	check("Danach verwundbar, Abklingzeit der Ulti läuft", not _sword.is_invulnerable() and _cooldowns.time_left("ult") > Balance.get_float("hammer.ult.cooldown") - 3.0, "%.1f s" % _cooldowns.time_left("ult"))
	var shield_man := _spawn_polar(2.0, 0.0)
	await wait(0.2)
	check("Neue Gegner stehen am Boden", not _manager.is_lifted(_manager.index_of_id(shield_man)))


# --- Karten und Waffenwahl ---

func _check_cards() -> void:
	print("--- Level-up-Karten pro Waffe ---")
	for id: String in ["schwert", "schild", "hammer"]:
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
	check("Drei Waffen in fester Reihenfolge", _select.get_ids() == PackedStringArray(["schwert", "schild", "hammer"]))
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
	check("Klick auf die dritte Karte = Kriegshammer", Settings.weapon == "hammer" and _sword.weapon == "hammer" and not get_tree().paused)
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
	await _reset_scene("hammer")
	_manager.frozen = true
	for k in 6:
		_spawn_polar(4.0 + (k % 3), -30.0 + k * 12.0)
	await wait(0.3)
	await save_screenshot(SHOT_PREFIX + "hammer_in_der_hand.png")
	press_action("thrust")
	await wait(0.3)
	await save_screenshot(SHOT_PREFIX + "hammersprung.png")
	await _wait_until(func() -> bool: return _sword.get_state() == Sword.State.READY, 3.0)
	await _reset_scene("hammer")
	for k in 6:
		_spawn_polar(4.0 + (k % 3) * 1.5, -40.0 + k * 16.0)
	press_action("ultimate")
	await wait(0.7)
	await save_screenshot(SHOT_PREFIX + "himmelsfall.png")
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
