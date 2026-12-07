extends "res://tests/check_base.gd"
## Automatischer Check für Meilenstein M5 (KONZEPT §10), Experiment-Zweig: XP-Kugeln, Level-up und
## Kartenwahl aus data/upgrades.csv (erst Werte- und Waffen-Karten, KONZEPT §6 Schritt 9).
## Frustration, Berserker und Kill-Heal sind auf diesem Zweig durch Rage ersetzt (rage_check).
##  - Tote Gegner lassen XP-Kugeln fallen (Rekrut 1, Schildträger 4, Speerkämpfer 3, Magier 3)
##  - Kugeln im Sammelradius fliegen zum Spieler und geben XP, weiter weg bleiben sie liegen
##  - Level-up kostet level_base + level_step × (Level − 1), das Spiel pausiert, 3 verschiedene Karten,
##    mindestens 1 Werte- und 1 Waffen-Karte, Wahl mit 1/2/3 oder Klick, kurze Sperre gegen Fehlklicks
##  - jede Karte wirkt messbar, ausgeschöpfte Karten kommen nicht mehr, neuer Run setzt alles zurück
##  - Level-ups pro Run: ca. 10–12 (aus waves.csv berechnet)
##
## Start mit der Konsolen-Version von Godot (im Projektordner):
##   nur Logik, ohne Fenster:  <Godot>_console.exe --headless --path . res://tests/m5_check.tscn
##   mit Fenster und Bildern:  <Godot>_console.exe --path . res://tests/m5_check.tscn

var TICK := 1.0 / Engine.physics_ticks_per_second
var DELAY := Balance.get_float("level_up.input_delay")
var RADIUS := Balance.get_float("xp.pickup_radius")
var RECRUIT_HP := Balance.get_float("enemies.recruit.hp")

var _main: Node
var _manager: EnemyManager
var _player: Player
var _sword: Sword
var _health: Health
var _stamina: Stamina
var _rig: CameraRig
var _orbs: XpOrbs
var _xp: Experience
var _cards: Upgrades
var _screen: CanvasLayer
var _bar: Control
var _pause: CanvasLayer


func _ready() -> void:
	_main = load_main(false, true, false, true) # keine Wellen, unverwundbar, Gunst aus, XP an
	_manager = _main.get_node("EnemyManager")
	_player = _main.get_node("Player")
	_sword = _player.sword
	_health = _player.health
	_stamina = _player.stamina
	_rig = _player.camera_rig
	_orbs = _main.get_node("XpOrbs")
	_xp = _player.experience
	_cards = _player.upgrades
	_screen = _main.get_node("LevelUpScreen")
	_bar = _main.get_node("HUD/XpBar")
	_pause = _main.get_node("PauseMenu")
	_cards.rng.seed = 5
	await wait(0.3)
	_check_table()
	await _check_drops()
	await _check_pickup()
	await _check_level_up()
	await _check_choices()
	await _check_card_effects()
	await _check_reset()
	_check_run_estimate()
	if is_windowed():
		await _screenshots()
	else:
		print("(ohne Fenster: Screenshots und Bildrate übersprungen)")
	finish("M5-CHECK")


func _check_table() -> void:
	print("--- Karten aus upgrades.csv ---")
	var ids := _cards.get_ids()
	check("8 Karten geladen (6 Werte, 2 Waffe; Verhalten kommt in M6)", ids.size() == 8, ", ".join(ids))
	var stats := 0
	var weapons := 0
	var texts_ok := true
	for id in ids:
		var card := _cards.get_card(id)
		stats += 1 if card["category"] == "werte" else 0
		weapons += 1 if card["category"] == "waffe" else 0
		texts_ok = texts_ok and _cards.get_title(id) != card["name"] and not _cards.get_description(id).contains("{")
	check("Kategorien: %d Werte, %d Waffe" % [stats, weapons], stats == 6 and weapons == 2)
	check("Jede Karte hat Titel und Wirkungstext", texts_ok)
	check("Beispiel: \"%s\" = \"%s\"" % [_cards.get_title("move_speed"), _cards.get_description("move_speed")], _cards.get_description("move_speed") == "+6% running speed")


func _check_drops() -> void:
	print("--- XP-Kugeln fallen lassen ---")
	await _reset_scene()
	var expected := {EnemyManager.Type.RECRUIT: 1, EnemyManager.Type.SHIELD: 4, EnemyManager.Type.SPEAR: 3, EnemyManager.Type.MAGE: 3}
	var angle := -45.0
	for type: int in expected:
		var id := _spawn_polar(8.0, angle, type)
		var pos := _manager.get_positions()[_manager.index_of_id(id)]
		_kill(id)
		var orb := _orbs.get_orb(_orbs.get_count() - 1)
		var flat := Vector2(orb["position"].x, orb["position"].z)
		check("%s lässt eine Kugel mit %d XP fallen" % [XpOrbs.TYPE_KEYS[type], expected[type]], orb["value"] == expected[type] and flat.distance_to(pos) <= Balance.get_float("xp.scatter_radius") + 0.01, "Wert %d, %.2f m daneben" % [orb["value"], flat.distance_to(pos)])
		angle += 30.0
	await wait(1.0)
	check("Kugeln weit weg (8 m) bleiben liegen", _orbs.get_count() == 4 and is_zero_approx(_xp.total))
	var orb_y: float = (_orbs.get_orb(0)["position"] as Vector3).y
	check("Kugeln schweben über dem Boden", orb_y > 0.2 and orb_y < 0.7, "%.2f m" % orb_y)


func _check_pickup() -> void:
	print("--- Einsammeln ---")
	await _reset_scene()
	_spawn_orb(RADIUS + 0.5, 0.0, 3)
	await wait(0.6)
	check("Kugel %.1f m entfernt (Sammelradius %.1f m) bleibt liegen" % [RADIUS + 0.5, RADIUS], _orbs.get_count() == 1 and is_zero_approx(_xp.total))
	_spawn_orb(RADIUS - 0.3, 90.0, 1)
	await wait(0.6)
	check("Kugel im Sammelradius fliegt her und gibt 1 XP", _orbs.get_count() == 1 and is_equal_approx(_xp.total, 1.0) and is_equal_approx(_orbs.collected, 1.0), "XP %.0f, %d Kugeln" % [_xp.total, _orbs.get_count()])
	check("XP-Leiste zeigt den Fortschritt (1/%.0f)" % _xp.needed(), is_equal_approx(_bar.get_state()["fill"], 1.0 / _xp.needed()) and _bar.get_state()["text"] == "LV 1")
	_cards.pick("pickup_radius")
	await wait(0.6)
	check("Karte \"Pickup Radius\": dieselbe Kugel (%.1f m) kommt jetzt (Radius %.1f m)" % [RADIUS + 0.5, _orbs.get_pickup_radius()], _orbs.get_count() == 0 and is_equal_approx(_xp.total, 4.0), "XP %.0f" % _xp.total)
	# Echter Kill mit dem Schwert: die Kugel landet neben dem Spieler und wird gleich eingesammelt.
	await _reset_scene()
	var victim := _spawn_polar(1.4, 0.0)
	_manager.hit(PackedInt32Array([_manager.index_of_id(victim)]), RECRUIT_HP - 5.0, 0.0, PackedVector2Array([Vector2.ZERO]))
	await _click()
	await wait(0.8)
	check("Tap tötet einen Rekruten, seine Kugel wird eingesammelt (+1 XP)", _manager.index_of_id(victim) < 0 and is_equal_approx(_xp.total, 1.0), "XP %.0f" % _xp.total)


func _check_level_up() -> void:
	print("--- Level-up und Kartenwahl ---")
	await _reset_scene()
	var base := Balance.get_float("xp.level_base")
	var step := Balance.get_float("xp.level_step")
	check("Level 1 → 2 kostet %.0f XP, 2 → 3 kostet %.0f XP" % [base, base + step], is_equal_approx(_xp.needed(), base) and is_equal_approx(_xp.needed_for(2), base + step))
	_xp.add(base - 1.0)
	await frames(2)
	check("Knapp darunter: kein Level-up", _xp.level == 1 and not _screen.is_open())
	_xp.add(1.0)
	await frames(2)
	check("Genug XP: Level 2, Kartenwahl offen, Spiel pausiert", _xp.level == 2 and _screen.is_open() and get_tree().paused)
	var choices: PackedStringArray = _screen.get_choices()
	check("3 verschiedene Karten, mindestens 1 Werte- und 1 Waffen-Karte", _valid_choices(choices), ", ".join(choices))
	check("XP-Leiste blinkt, zeigt LV 2", _bar.get_state()["flash"] and _bar.get_state()["text"] == "LV 2")
	_press_key(KEY_1)
	await frames(2)
	check("In den ersten %.2f s zählt weder Taste noch Klick (Schutz vor Fehlklicks im Kampf)" % DELAY, _screen.is_open() and not _screen.choose(0) and _total_levels() == 0)
	_press_action("pause")
	await frames(2)
	check("Esc öffnet währenddessen kein Pausenmenü", not _pause.visible and _screen.is_open())
	await wait(DELAY)
	var wanted: String = choices[1]
	_press_key(KEY_2)
	await frames(2)
	check("Taste 2 nimmt die mittlere Karte (%s), Spiel läuft weiter" % wanted, _cards.level_of(wanted) == 1 and not _screen.is_open() and not get_tree().paused and _xp.pending == 0)

	print("--- Mehrere Level-ups auf einmal ---")
	_xp.add(_xp.needed() - _xp.xp + _xp.needed_for(3) + _xp.needed_for(4))
	await frames(2)
	check("Viele XP auf einmal: 3 Level-ups warten (Level %d)" % _xp.level, _xp.level == 5 and _xp.pending == 3 and _screen.is_open())
	var labels := PackedStringArray()
	for i in 3:
		labels.append(_screen.get_level_text())
		await wait(DELAY + 0.05)
		check("Auswahl %d: Klick auf die linke Karte geht" % (i + 1), _screen.choose(0))
		await frames(2)
	check("Überschrift zählt mit: %s" % ", ".join(labels), labels == PackedStringArray(["Level 3", "Level 4", "Level 5"]))
	check("Danach zu, alle 3 Karten gewählt (%d Stufen)" % _total_levels(), not _screen.is_open() and _xp.pending == 0 and _total_levels() == 4 and not get_tree().paused)

	print("--- Level-up während das Pausenmenü offen ist ---")
	_pause.open()
	_xp.force_level_up()
	await frames(3)
	check("Kartenwahl wartet, bis das Pausenmenü zu ist", not _screen.is_open() and _pause.visible)
	_pause.close()
	await frames(3)
	check("Pausenmenü zu: jetzt kommt die Kartenwahl", _screen.is_open())
	await wait(DELAY + 0.05)
	_screen.choose(0)
	await frames(2)

	print("--- F2 (Debug) ---")
	var level := _xp.level
	_press_action("debug_level_up")
	await frames(3)
	check("F2 löst ein Level-up aus", _xp.level == level + 1 and _screen.is_open())
	await wait(DELAY + 0.05)
	_screen.choose(0)
	await frames(2)


func _check_choices() -> void:
	print("--- Auswahl-Regeln ---")
	_cards.reset()
	var seen := {}
	var all_valid := true
	for roll in 300:
		var choices := _cards.roll_choices(3)
		all_valid = all_valid and _valid_choices(choices)
		for id in choices:
			seen[id] = true
	check("300 Auswahlen: immer 3 verschiedene, mindestens 1 Werte- und 1 Waffen-Karte", all_valid)
	check("Jede Karte kommt irgendwann vor", seen.size() == _cards.get_ids().size(), "%d von %d" % [seen.size(), _cards.get_ids().size()])
	for i in int(_cards.get_card("cleave_radius")["max_level"]):
		_cards.pick("cleave_radius")
	var offered := false
	var weapon_left := true
	for roll in 200:
		var choices := _cards.roll_choices(3)
		offered = offered or choices.has("cleave_radius")
		weapon_left = weapon_left and choices.has("cleave_damage")
	check("Ausgeschöpfte Karte (Cleave Radius 5/5) kommt nicht mehr", not offered)
	check("Die letzte Waffen-Karte kommt dann jedes Mal", weapon_left)
	for i in int(_cards.get_card("cleave_damage")["max_level"]):
		_cards.pick("cleave_damage")
	var choices := _cards.roll_choices(3)
	check("Keine Waffen-Karte mehr: 3 Werte-Karten füllen auf", choices.size() == 3 and not choices.has("cleave_damage"), ", ".join(choices))
	for id in _cards.get_ids():
		while not _cards.is_maxed(id):
			_cards.pick(id)
	_xp.force_level_up()
	await frames(3)
	check("Alles ausgeschöpft: Level-up ohne Kartenwahl, Spiel läuft", not _screen.is_open() and _xp.pending == 0 and not get_tree().paused)
	_cards.reset()


func _check_card_effects() -> void:
	print("--- Wirkung der Karten ---")
	await _reset_scene()
	_health.invulnerable = false
	_health.take_damage(30.0)
	_health.invulnerable = true
	_cards.pick("max_hp")
	check("Max HP: 100 → 120, aktuelles Leben 70 → 90", is_equal_approx(_health.maximum, 120.0) and is_equal_approx(_health.current, 90.0), "%.0f/%.0f" % [_health.current, _health.maximum])
	# Rage zündet nur durch einen Treffer: Die Karte hebt das Leben, auch wenn es danach unter 20 % liegt.
	var rage: Rage = _player.rage
	rage.state = Rage.State.COOLDOWN
	_health.invulnerable = false
	_health.take_damage(_health.current - 3.0)
	rage.state = Rage.State.READY
	rage.time_left = 0.0
	_cards.pick("max_hp")
	var after_card := rage.state
	_health.take_damage(1.0)
	_health.invulnerable = true
	check("Rage bereit, 3 HP: Karte Max HP (23/140) zündet keine Rage, der nächste Treffer schon", after_card == Rage.State.READY and rage.state == Rage.State.ACTIVE, "%.0f/%.0f" % [_health.current, _health.maximum])
	rage.reset()
	_stamina.current = 50.0
	_cards.pick("max_stamina")
	check("Max Stamina: 100 → 120, aktuelle Ausdauer +20", is_equal_approx(_stamina.maximum, 120.0) and is_equal_approx(_stamina.current, 70.0), "%.0f/%.0f" % [_stamina.current, _stamina.maximum])

	var regen := Balance.get_float("stamina.regen_per_second") + float(_cards.get_card("stamina_regen")["per_level"])
	_cards.pick("stamina_regen")
	_stamina.current = 10.0
	await wait(1.0)
	check("Stamina Regeneration: %.1f pro Sekunde" % regen, absf(_stamina.current - 10.0 - regen) < 0.4, "+%.2f" % (_stamina.current - 10.0))

	var walk := Balance.get_float("player.walk_speed")
	var normal := await _measure_walk()
	_cards.pick("move_speed")
	var faster := await _measure_walk()
	var factor := 1.0 + float(_cards.get_card("move_speed")["per_level"])
	check("Running Speed: %.2f → %.2f m/s" % [walk, walk * factor], absf(normal - walk) < 0.05 and absf(faster - walk * factor) < 0.05, "%.2f → %.2f m/s" % [normal, faster])

	await _reset_scene()
	var tap := Balance.get_float("sword.tap.interval")
	var tap_normal := await _measure_tap()
	_cards.pick("tap_speed")
	var tap_fast := await _measure_tap()
	var expected_tap := tap / (1.0 + float(_cards.get_card("tap_speed")["per_level"]))
	# Gemessen wird ab dem Loslassen (1–2 Takte Versatz), darum zählt der Unterschied der beiden Messungen.
	check("Tap Speed: Schlag %.2f s → %.2f s" % [tap, expected_tap], absf(tap_normal - tap) < 0.05 and absf((tap_normal - tap_fast) - (tap - expected_tap)) < 0.02, "%.3f → %.3f s" % [tap_normal, tap_fast])

	await _reset_scene()
	var reach := Balance.get_float("sword.cleave.radius_max")
	var bonus := float(_cards.get_card("cleave_radius")["per_level"])
	var target := _spawn_polar(reach + bonus * 0.5, 0.0)
	await _full_cleave()
	var missed := is_equal_approx(_hp(target), RECRUIT_HP)
	_cards.pick("cleave_radius")
	_stamina.current = _stamina.maximum
	await _full_cleave()
	check("Cleave Radius: Gegner auf %.1f m erst mit der Karte getroffen (%.1f → %.1f m)" % [reach + bonus * 0.5, reach, reach + bonus], missed and _hp(target) < RECRUIT_HP, "HP %.0f" % _hp(target))

	await _reset_scene()
	var near := _spawn_polar(3.0, 0.0)
	_cards.pick("cleave_damage")
	await _full_cleave()
	var damage := Balance.get_float("sword.cleave.damage_max") * (1.0 + float(_cards.get_card("cleave_damage")["per_level"]))
	check("Cleave Damage: voller Cleave macht %.0f statt %.0f" % [damage, Balance.get_float("sword.cleave.damage_max")], is_equal_approx(RECRUIT_HP - _hp(near), damage), "%.1f" % (RECRUIT_HP - _hp(near)))


func _check_reset() -> void:
	print("--- Neuer Run ---")
	_xp.add(30.0)
	_orbs.spawn(_player.global_position + Vector3(9.0, 0.0, 0.0), 2, false)
	await frames(2)
	_main.start_run()
	await frames(3)
	check("Neuer Run: Level 1, 0 XP, keine Karten, keine Kugeln, keine Kartenwahl", _xp.level == 1 and is_zero_approx(_xp.xp) and _total_levels() == 0 and _orbs.get_count() == 0 and not _screen.is_open() and not get_tree().paused)
	check("HP und Ausdauer wieder 100/100", is_equal_approx(_health.maximum, 100.0) and is_equal_approx(_health.current, 100.0) and is_equal_approx(_stamina.maximum, 100.0))


## Wie viele Level-ups bringt ein Run? Aus waves.csv: alle XP der Wellen, wenn man alles einsammelt.
func _check_run_estimate() -> void:
	print("--- Level-ups pro Run (aus waves.csv) ---")
	var waves: WaveSpawner = _main.get_node("WaveSpawner")
	var levels_by_wave := []
	var total := 0.0
	for wave in range(1, waves.get_wave_count() + 1):
		for group: Dictionary in waves.get_wave_groups(wave):
			total += group["count"] * Balance.get_float("xp.per_enemy." + XpOrbs.TYPE_KEYS[group["type"]])
		levels_by_wave.append(_levels_for(total))
	print("    XP gesamt %.0f, Level-ups nach Welle 1–8: %s" % [total, str(levels_by_wave)])
	check("Alle 8 Wellen: 10–14 Level-ups (Ziel ca. 10–12, nicht jede Kugel wird eingesammelt)", levels_by_wave[-1] >= 10 and levels_by_wave[-1] <= 14, "%d" % levels_by_wave[-1])
	check("Bis Welle 6: mindestens 8 Level-ups", levels_by_wave[5] >= 8, "%d" % levels_by_wave[5])


func _screenshots() -> void:
	print("--- Screenshots und Bildrate ---")
	await _reset_scene()
	for k in 14:
		var id := _spawn_polar(5.0 + (k % 4) * 1.3, -35.0 + k * 5.0, EnemyManager.Type.SHIELD if k % 5 == 0 else EnemyManager.Type.RECRUIT)
		_kill(id)
	await wait(1.0)
	await save_screenshot("2026-12-07_m5_xp-kugeln.png")
	_xp.force_level_up()
	await wait(0.6)
	await save_screenshot("2026-12-07_m5_kartenwahl.png")
	_screen.choose(1)
	await frames(2)
	# Bildrate: 60 Gegner laufen auf den Spieler zu, dazu 300 Kugeln am Boden.
	await _reset_scene()
	for k in 300:
		_spawn_orb(4.0 + (k % 15) * 1.5, k * 1.2, 1)
	for k in 60:
		_spawn_polar(12.0 + (k % 6) * 2.0, k * 6.0)
	_manager.frozen = false
	var fps := await measure_fps(3.0)
	check("Bildrate mit 60 Gegnern und 300 Kugeln: %.0f FPS (Ziel ≥ 60)" % fps, fps >= 60.0)
	_manager.frozen = true


# --- Hilfen ---

func _reset_scene() -> void:
	_manager.clear()
	_orbs.clear()
	_screen.reset()
	get_tree().paused = false
	_player.reset_for_run()
	_health.invulnerable = true
	_manager.frozen = true
	await wait(0.4)


func _spawn_polar(distance: float, angle_deg: float, type: int = EnemyManager.Type.RECRUIT) -> int:
	var direction := _rig.get_view_forward().rotated(Vector3.UP, deg_to_rad(angle_deg))
	var pos := _player.global_position + direction * distance
	return _manager.spawn(type, Vector3(pos.x, 0.0, pos.z), true)


func _spawn_orb(distance: float, angle_deg: float, value: int) -> void:
	var direction := _rig.get_view_forward().rotated(Vector3.UP, deg_to_rad(angle_deg))
	var pos := _player.global_position + direction * distance
	_orbs.spawn(Vector3(pos.x, 0.0, pos.z), value, false)


func _kill(id: int) -> void:
	_manager.hit(PackedInt32Array([_manager.index_of_id(id)]), 9999.0, 0.0, PackedVector2Array([Vector2.ZERO]))


func _hp(id: int) -> float:
	return _manager.get_healths()[_manager.index_of_id(id)]


func _total_levels() -> int:
	var total := 0
	for id in _cards.get_ids():
		total += _cards.level_of(id)
	return total


func _valid_choices(choices: PackedStringArray) -> bool:
	if choices.size() != 3:
		return false
	var stat := false
	var weapon := false
	for i in choices.size():
		if choices.find(choices[i]) != i:
			return false
		var category: String = _cards.get_card(choices[i])["category"]
		stat = stat or category == "werte"
		weapon = weapon or category == "waffe"
	return stat and weapon


## Level-ups für "total" XP nach der Formel aus balance.json.
func _levels_for(total: float) -> int:
	var levels := 0
	var level := 1
	while total >= _xp.needed_for(level):
		total -= _xp.needed_for(level)
		level += 1
		levels += 1
	return levels


func _press_key(key: Key) -> void:
	var event := InputEventKey.new()
	event.physical_keycode = key
	event.pressed = true
	Input.parse_input_event(event)
	var release := event.duplicate()
	release.pressed = false
	Input.parse_input_event(release)


func _press_action(action: String) -> void:
	var event := InputEventAction.new()
	event.action = action
	event.pressed = true
	Input.parse_input_event(event)
	var release := InputEventAction.new()
	release.action = action
	release.pressed = false
	Input.parse_input_event(release)


func _click() -> void:
	Input.action_press("attack")
	await wait(0.05)
	Input.action_release("attack")
	await get_tree().physics_frame
	await get_tree().physics_frame


## Voller Cleave: LMB über die volle Ladezeit halten, loslassen, Schlag abwarten.
func _full_cleave() -> void:
	await wait(0.2)
	Input.action_press("attack")
	await wait(Balance.get_float("sword.cleave.full_hold") + 0.15)
	Input.action_release("attack")
	await wait(0.5)


## Dauer eines Tap-Schlags: vom Loslassen bis das Schwert wieder bereit ist.
func _measure_tap() -> float:
	await wait(0.3)
	Input.action_press("attack")
	await get_tree().physics_frame
	Input.action_release("attack")
	await get_tree().physics_frame
	var time := 0.0
	while _sword.get_state() != Sword.State.READY and time < 2.0:
		await get_tree().physics_frame
		time += TICK
	return time


## Lauftempo: W halten, bis das Tempo erreicht ist.
func _measure_walk() -> float:
	Input.action_press("move_forward")
	await wait(0.5)
	var speed := Vector2(_player.velocity.x, _player.velocity.z).length()
	Input.action_release("move_forward")
	await wait(0.4)
	return speed
