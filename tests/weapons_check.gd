extends "res://tests/check_base.gd"
## Automatischer Check für die Waffenwahl (Fabi 2026-12-08, KONZEPT §12 #24, Experiment-Zweig):
## Zweihandschwert, Rundschild und Kettenmesser.
##  - Ausrüsten: Modell, Hände, Animationen und Karten wechseln mit der Waffe
##  - Rundschild: Schildschlag, Schildwurf (Hin- und Rückweg treffen, kommt zum Spieler zurück, solange
##    er fliegt kein Angriff und keine Parade), Schildansturm (hält nicht an, schiebt zur Seite, betäubt),
##    längeres Parierfenster
##  - Kettenmesser: Tap = Schnellwurf auf Distanz (erster Gegner, kostenlos, flüssiges Dauerklicken),
##    schwerer Wurf durchbohrt 2 (Karte +1), Kettenzug zum Ziel am Fadenkreuz (trifft unterwegs, Kill gibt
##    Ausdauer zurück), Fehlwurf ohne Ziel
##  - Level-up-Karten passen zur Waffe
##  - Waffenwahl-Bildschirm: pausiert, kurze Sperre, Tasten 1/2/3, Enter = letzte Waffe, Klick
##
## Start mit der Konsolen-Version von Godot (im Projektordner):
##   nur Logik, ohne Fenster:  <Godot>_console.exe --headless --path . res://tests/weapons_check.tscn
##   mit Fenster und Bildern:  <Godot>_console.exe --path . res://tests/weapons_check.tscn

const SHOT_PREFIX := "2026-12-09_"

var _main: Node
var _manager: EnemyManager
var _player: Player
var _sword: Sword
var _stamina: Stamina
var _rig: CameraRig
var _cards: Upgrades
var _select: CanvasLayer


func _ready() -> void:
	_main = load_main(false, true) # keine Wellen, unverwundbar, Gunst und XP aus
	_manager = _main.get_node("EnemyManager")
	_player = _main.get_node("Player")
	_sword = _player.sword
	_stamina = _player.stamina
	_rig = _player.camera_rig
	_cards = _player.upgrades
	_select = _main.get_node("WeaponSelect")
	await wait(0.3)
	await _check_equip()
	await _check_shield_bash()
	await _check_shield_throw()
	await _check_shield_charge()
	await _check_shield_parry()
	await _check_knife_tap()
	await _check_knife_throw()
	await _check_chain_pull()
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
		for base in ["rest", "empty", "tap", "charge", "throw", "thrust_charge", "thrust", "parry", "counter"]:
			if not animation.has_animation(prefix + base):
				missing.append(prefix + base)
	check("Alle Haltungen für Schild und Messer vorhanden", missing.is_empty(), ", ".join(missing))


# --- Rundschild ---

func _check_shield_bash() -> void:
	print("--- Rundschild: Schildschlag ---")
	await _reset_scene("schild")
	var id := _spawn_polar(1.6, 0.0)
	var before := _distance_to(id)
	var stamina_before := _stamina.current
	await _click()
	await wait(0.3)
	var damage := 100.0 - _hp_of(id)
	check("Tap trifft mit %.0f Schaden" % Balance.get_float("shield.bash.damage"), is_equal_approx(damage, Balance.get_float("shield.bash.damage")), "%.1f" % damage)
	check("Schildschlag stößt weit zurück (mehr als der Schwert-Tap)", _distance_to(id) - before > Balance.get_float("sword.tap.knockback"), "%.2f m" % (_distance_to(id) - before))
	check("Tap kostet keine Ausdauer", is_equal_approx(_stamina.current, stamina_before))


func _check_shield_throw() -> void:
	print("--- Rundschild: Schildwurf ---")
	await _reset_scene("schild")
	var moves := _sword.get_moves() as ShieldMoves
	var near := _spawn_polar(4.0, 0.0)
	var far := _spawn_polar(8.0, 0.0)
	var out_before := moves.hits_out
	var back_before := moves.hits_back
	Input.action_press("attack")
	await wait(Balance.get_float("shield.throw.full_hold") + 0.05)
	Input.action_release("attack")
	await wait(Balance.get_float("shield.throw.release_time") + 0.1)
	check("Schild fliegt (Hand leer, Modell in der Hand weg)", _sword.is_weapon_away() and not (_sword.get_node("Pivot/Shield") as Node3D).visible)
	check("Wurf kostet %.0f Ausdauer (abzüglich Nachladen)" % Balance.get_float("shield.throw.stamina_cost"), absf(_stamina.maximum - _stamina.current - Balance.get_float("shield.throw.stamina_cost")) < 3.0, "%.1f" % (_stamina.maximum - _stamina.current))
	# Solange er fliegt: kein Angriff, keine Parade.
	await _wait_until(func() -> bool: return _sword.get_state() == Sword.State.READY, 1.0)
	await _click()
	var no_attack := _sword.get_state() == Sword.State.READY
	press_action("parry")
	await frames(3)
	check("Schild in der Luft: kein Tap, keine Parade", no_attack and _sword.get_state() != Sword.State.PARRYING, str(_sword.get_state()))
	await _wait_until(func() -> bool: return moves.flight == ShieldMoves.Flight.BACK, 2.0)
	check("Hinweg trifft beide Gegner auf der Linie", moves.hits_out - out_before == 2 and _hp_of(near) < 100.0 and _hp_of(far) < 100.0, "%d Treffer" % (moves.hits_out - out_before))
	await _wait_until(func() -> bool: return not _sword.is_weapon_away(), 3.0)
	check("Rückweg trifft noch einmal", moves.hits_back - back_before >= 1, "%d Treffer" % (moves.hits_back - back_before))
	check("Schild ist zurück in der Hand", not _sword.is_weapon_away() and (_sword.get_node("Pivot/Shield") as Node3D).visible)
	# Kommt auch zurück, wenn der Spieler inzwischen woanders steht.
	await _reset_scene("schild")
	moves = _sword.get_moves() as ShieldMoves
	await _hold_attack(Balance.get_float("shield.throw.full_hold") + 0.05)
	await wait(0.4)
	_player.global_position += _rig.get_view_forward().cross(Vector3.UP).normalized() * 5.0
	await _wait_until(func() -> bool: return not _sword.is_weapon_away(), 4.0)
	var shield_pos := moves.get_position()
	var gap := Vector2(shield_pos.x, shield_pos.z).distance_to(Vector2(_player.global_position.x, _player.global_position.z))
	check("Schild findet den Spieler, auch wenn er zur Seite gelaufen ist", not _sword.is_weapon_away() and gap < 1.5, "Abstand beim Fangen %.2f m" % gap)
	await _click()
	await wait(0.1)
	check("Nach dem Fangen geht der Tap wieder", _sword.get_state() == Sword.State.SWINGING, str(_sword.get_state()))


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
	Input.action_press("thrust")
	await wait(Balance.get_float("shield.charge.full_hold") + 0.05)
	Input.action_release("thrust")
	await _settle()
	await _wait_until(func() -> bool: return not _player.is_dashing(), 2.0)
	var travelled := Vector2(_player.global_position.x, _player.global_position.z).distance_to(start)
	check("Ansturm hält nicht am ersten Gegner (%.0f m voll geladen)" % Balance.get_float("shield.charge.distance_max"), travelled > Balance.get_float("shield.charge.distance_max") - 1.0, "%.1f m" % travelled)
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
	check("Alle 3 betäubt (%.1f s voll geladen)" % Balance.get_float("shield.charge.stun_max"), all_stunned and moves.stunned - stunned_before == 3)
	check("Alle 3 zur Seite geschoben, nicht nach vorne", all_aside)


func _check_shield_parry() -> void:
	print("--- Rundschild: Parade ---")
	await _reset_scene("schwert")
	var sword_window := await _measure_parry_window()
	await _reset_scene("schild")
	var shield_window := await _measure_parry_window()
	var factor := Balance.get_float("shield.parry_window_factor")
	check("Parierfenster mit Schild ×%.1f (Schwert %.2f s, Schild %.2f s)" % [factor, sword_window, shield_window], absf(shield_window / sword_window - factor) < 0.15)


# --- Kettenmesser ---

func _check_knife_tap() -> void:
	print("--- Kettenmesser: Schnellwurf (Tap) ---")
	await _reset_scene("kette")
	var moves := _sword.get_moves() as KnifeMoves
	var near := _spawn_polar(9.0, 0.0)
	var behind := _spawn_polar(12.0, 0.0)
	var stamina_before := _stamina.current
	await _click()
	await wait(0.3)
	var damage := 100.0 - _hp_of(near)
	check("Tap wirft das Messer: trifft aus 9 m mit %.0f Schaden" % Balance.get_float("knife.tap.damage"), is_equal_approx(damage, Balance.get_float("knife.tap.damage")), "%.1f" % damage)
	check("Schnellwurf trifft nur den ersten Gegner auf der Linie", is_equal_approx(_hp_of(behind), 100.0))
	check("Schnellwurf kostet keine Ausdauer", is_equal_approx(_stamina.current, stamina_before))
	check("Messer ist gleich wieder in der Hand", not _sword.is_weapon_away())
	await _reset_scene("kette")
	var close := _spawn_polar(1.2, 0.0)
	await _click()
	await wait(0.3)
	check("Trifft auch direkt vor der Brust (1,2 m)", _hp_of(close) < 100.0, "%.1f HP" % _hp_of(close))
	# Dauerklicken: Der Klick während des Flugs wird gemerkt, das Messer fliegt gleich wieder.
	await _reset_scene("kette")
	moves = _sword.get_moves() as KnifeMoves
	_spawn_polar(8.0, 0.0)
	var before := moves.quick_hits
	var end := Time.get_ticks_msec() + 1300
	while Time.get_ticks_msec() < end:
		Input.action_press("attack")
		await get_tree().physics_frame
		await get_tree().physics_frame
		Input.action_release("attack")
		await wait(0.05)
	await wait(0.4)
	var expected := int(1.3 / Balance.get_float("knife.tap.interval")) - 1
	check("Dauerklicken aus 8 m: mindestens %d Schnellwürfe in 1,3 s" % expected, moves.quick_hits - before >= expected, "%d" % (moves.quick_hits - before))


func _check_knife_throw() -> void:
	print("--- Kettenmesser: Messerwurf ---")
	await _reset_scene("kette")
	var moves := _sword.get_moves() as KnifeMoves
	var ids: Array[int] = []
	for k in 4:
		ids.append(_spawn_polar(3.0 + 2.0 * k, 0.0))
	await _hold_attack(Balance.get_float("knife.throw.full_hold") + 0.05)
	await wait(0.6)
	var hit := PackedInt32Array()
	for id in ids:
		hit.append(1 if _hp_of(id) < 100.0 else 0)
	check("Wurf durchbohrt genau die %d nächsten Gegner" % int(Balance.get_float("knife.throw.pierce")), hit == PackedInt32Array([1, 1, 0, 0]), str(hit))
	check("Voller Wurf: %.0f Schaden" % Balance.get_float("knife.throw.damage_max"), is_equal_approx(100.0 - _hp_of(ids[0]), Balance.get_float("knife.throw.damage_max")), "%.1f" % (100.0 - _hp_of(ids[0])))
	await _wait_until(func() -> bool: return not _sword.is_weapon_away(), 2.0)
	check("Kette holt das Messer zurück", not _sword.is_weapon_away() and (_sword.get_node("Pivot/Knife") as Node3D).visible)
	# Karte "Knife Throw Pierce": einer mehr.
	await _reset_scene("kette")
	_cards.pick("knife_throw_pierce")
	moves = _sword.get_moves() as KnifeMoves
	ids.clear()
	for k in 4:
		ids.append(_spawn_polar(3.0 + 2.0 * k, 0.0))
	var before := moves.throw_hits
	await _hold_attack(Balance.get_float("knife.throw.full_hold") + 0.05)
	await wait(0.6)
	check("Mit Karte \"%s\": %d Gegner durchbohrt" % [_cards.get_title("knife_throw_pierce"), moves.throw_hits - before], moves.throw_hits - before == 3)
	_cards.reset()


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
	_manager.hit(PackedInt32Array([_manager.index_of_id(target)]), 70.0, 0.0, PackedVector2Array([start]))
	var target_pos := _manager.get_positions()[_manager.index_of_id(target)]
	await wait(0.2)
	var stamina_before := _stamina.current
	check("Ziel = Gegner am Fadenkreuz", moves.find_pull_target() == _manager.index_of_id(target))
	await _hold_thrust(Balance.get_float("knife.pull.full_hold") + 0.05)
	await _settle()
	await _wait_until(func() -> bool: return not moves.is_pulling(), 3.0)
	var reached := Vector2(_player.global_position.x, _player.global_position.z).distance_to(target_pos)
	check("Kette zieht den Gladiator zum Ziel", reached < 1.6, "%.2f m vor dem Ziel" % reached)
	check("Gegner auf dem Weg bekommt Schaden", _hp_of(on_line) > 0.0 and _hp_of(on_line) < 100.0, "%.1f HP" % _hp_of(on_line))
	check("Ziel stirbt am Ende des Zugs", _hp_of(target) < 0.0 and moves.pull_kills >= 1)
	check("Kill mit dem Zug: Ausdauer zurück", moves.refunds >= 1 and _stamina.current >= stamina_before - 1.0, "%.1f → %.1f" % [stamina_before, _stamina.current])
	# Kein Ziel in Reichweite: Messer fliegt ins Leere, Ausdauer ist weg, der Gladiator bleibt stehen.
	await _reset_scene("kette")
	_spawn_polar(moves.pull_range() + 4.0, 0.0)
	var here := _player.global_position
	await _hold_thrust(0.1)
	await _settle()
	check("Fehlwurf kostet die Ausdauer", _stamina.current < _stamina.maximum - Balance.get_float("knife.pull.stamina_cost") * 0.8, "%.1f" % _stamina.current)
	await _wait_until(func() -> bool: return not moves.is_pulling(), 3.0)
	check("Ohne Ziel: Fehlwurf, kein Zug", moves.last_pull_target == -1 and _player.global_position.distance_to(here) < 0.3, "%.2f m bewegt" % _player.global_position.distance_to(here))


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
	Input.action_press("attack")
	await wait(Balance.get_float("shield.throw.full_hold") + 0.05)
	Input.action_release("attack")
	await wait(0.3)
	await save_screenshot(SHOT_PREFIX + "schildwurf.png")
	await _wait_until(func() -> bool: return not _sword.is_weapon_away(), 4.0)
	await _reset_scene("kette")
	_manager.frozen = true
	_spawn_polar(9.0, 0.0)
	for k in 4:
		_spawn_polar(7.0 + k * 0.8, -30.0 + k * 15.0)
	await wait(0.3)
	await save_screenshot(SHOT_PREFIX + "kettenmesser_in_der_hand.png")
	Input.action_press("thrust")
	await wait(Balance.get_float("knife.pull.full_hold") + 0.05)
	Input.action_release("thrust")
	await wait(0.12)
	await save_screenshot(SHOT_PREFIX + "kettenzug.png")
	await _wait_until(func() -> bool: return not (_sword.get_moves() as KnifeMoves).is_pulling(), 3.0)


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


func _click() -> void:
	await _hold_attack(0.05)


func _hold_attack(seconds: float) -> void:
	Input.action_press("attack")
	await wait(seconds)
	Input.action_release("attack")
	await get_tree().physics_frame
	await get_tree().physics_frame


func _hold_thrust(seconds: float) -> void:
	Input.action_press("thrust")
	await wait(seconds)
	Input.action_release("thrust")
	await get_tree().physics_frame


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
