extends "res://tests/check_base.gd"
## Automatischer Check für Meilenstein M3 (KONZEPT §10): Gegner-Angriffe mit Vorwarnung,
## Angriffs-Token, Bildrand-Pfeile, Parade, Konter.
## Abnahme: Parade blockt mehrere gleichzeitige Treffer von vorne; Fehlparade wird spürbar bestraft;
## Konter tötet Rekruten mit einem Schlag; jeder Angriff von außerhalb des Sichtfelds wird vorher
## per Pfeil und Ton angezeigt.
##
## Start mit der Konsolen-Version von Godot (im Projektordner):
##   nur Logik, ohne Fenster:  <Godot>_console.exe --headless --path . res://tests/m3_check.tscn
##   mit Fenster und Bildern:  <Godot>_console.exe --path . res://tests/m3_check.tscn

var RECRUIT_HP := Balance.get_float("enemies.recruit.hp")
var DAMAGE := Balance.get_float("enemies.recruit.damage")
var WINDUP := Balance.get_float("enemy_attacks.windup")
var WARN := Balance.get_float("enemy_attacks.warn_time")
var EXTRA := Balance.get_float("enemy_attacks.outside_view_extra")
var TOKENS := 0 # Angriffs-Token der Phase Early, gesetzt in _ready() nach load_main() (vorher gilt noch die Spielstart-Phase)
var COUNTER := Balance.get_float("sword.counter.damage")
var TICK := 1.0 / Engine.physics_ticks_per_second
## Ein Treffer zählt erst nach der Kulanz der Parade (seit 2026-12-28).
var LATE := Balance.get_float("parry.late_grace")
const CONTACT := 0.95 # Meter: so nah stehen die Test-Gegner, sie holen sofort aus

var _main: Node
var _manager: EnemyManager
var _player: Player
var _sword: Sword
var _health: Health
var _cooldowns: Cooldowns
var _rig: CameraRig
var _threats: Control
var _sounds: Node
var _indicator: Control


func _ready() -> void:
	_main = load_main(false) # kein Gegnerstrom: Der Test stellt Gegner selbst hin
	TOKENS = Settings.phase_int("max_tokens")
	_manager = _main.get_node("EnemyManager")
	_player = _main.get_node("Player")
	_sword = _player.sword
	_health = _player.health
	_cooldowns = _player.cooldowns
	_rig = _player.camera_rig
	_threats = _main.get_node("HUD/ThreatIndicator")
	_sounds = _main.get_node("AttackWarningSounds")
	_indicator = _main.get_node("HUD/CombatIndicator")
	await _run()
	finish("M3-CHECK")


func _run() -> void:
	await wait(0.3)
	print("--- Eingabe ---")
	check("Leertaste -> parry", _key_triggers(KEY_SPACE, "parry"))

	print("--- Ausholen mit goldener Vorwarnung ---")
	await _reset_scene()
	var id := _spawn_polar(CONTACT, 0.0)
	var timeline := await _watch_attack(id, 2.0)
	check("Rekrut vorne holt aus (Waffe geht hoch)", timeline["max_weapon"] > 1.0, "%.0f°" % rad_to_deg(timeline["max_weapon"]))
	check("Ausholen im Sichtfeld dauert %.1f s" % WINDUP, absf(timeline["hit"] - timeline["windup"] - WINDUP - LATE) < 0.04, "%.2f s, davon %.2f s Kulanz" % [timeline["hit"] - timeline["windup"], LATE])
	check("Blitzt %.1f s vor dem Treffer golden" % WARN, timeline["flash"] >= 0.0 and absf(timeline["hit"] - timeline["flash"] - WARN - LATE) < 0.04, "%.2f s" % (timeline["hit"] - timeline["flash"]))
	check("Treffer: %.0f Schaden" % DAMAGE, is_equal_approx(_health.current, _health.maximum - DAMAGE), "%.0f HP" % _health.current)
	check("Nach dem Schlag blitzt er nicht mehr", not _info(id)["flashing"])
	check("Im Sichtfeld: kein Pfeil, kein Warnton", timeline["max_arrows"] == 0 and timeline["sounds"] == 0)
	check("Treffer-Bogen am Bildrand oben (Treffer kam von vorne)", _threats.get_hit_arcs().size() == 1 and _threats.get_hit_arcs()[0].y < -0.95)

	print("--- Zurückweichen: Schlag geht ins Leere ---")
	await _reset_scene()
	id = _spawn_polar(CONTACT, 0.0)
	await _wait_windup_left(id, 0.3)
	_player.global_position -= _rig.get_view_forward() * 1.5
	await wait(0.4)
	check("Spieler 1,5 m zurück: kein Schaden", is_equal_approx(_health.current, _health.maximum), "%.0f HP" % _health.current)

	print("--- Angriffs-Token: höchstens %d gleichzeitig ---" % TOKENS)
	await _reset_scene()
	_health.invulnerable = true
	var ring: Array[int] = []
	for k in 8:
		ring.append(_spawn_polar(CONTACT, k * 45.0))
	var most := 0
	var attacked := {}
	for frame in int(4.0 / TICK):
		await get_tree().physics_frame
		var busy := 0
		for ring_id in ring:
			var state: int = _info(ring_id)["state"]
			if state == EnemyManager.AttackState.WINDUP or state == EnemyManager.AttackState.RECOVER:
				busy += 1
			if state == EnemyManager.AttackState.WINDUP:
				attacked[ring_id] = true
		most = maxi(most, busy)
	_health.invulnerable = false
	check("8 Rekruten im Kreis: nie mehr als %d greifen gleichzeitig an" % TOKENS, most == TOKENS, "max. %d" % most)
	check("Die Token wandern: alle 8 kommen in 4 s dran", attacked.size() == 8, "%d von 8" % attacked.size())

	print("--- Außerhalb des Sichtfelds: länger ausholen, Pfeil und Warnton ---")
	await _reset_scene()
	id = _spawn_polar(CONTACT, 180.0) # genau hinter dem Spieler
	timeline = await _watch_attack(id, 2.0)
	check("Von hinten: Ausholen %.1f s länger (%.1f s)" % [EXTRA, WINDUP + EXTRA], absf(timeline["hit"] - timeline["windup"] - WINDUP - EXTRA - LATE) < 0.04, "%.2f s" % (timeline["hit"] - timeline["windup"]))
	check("Pfeil zeigt nach unten (hinter dir), die ganze Zeit des Ausholens", timeline["arrow_frames"] >= int((WINDUP + EXTRA) / TICK) - 2 and timeline["arrow_dir"].y > 0.95, "%d Takte, Richtung %s" % [timeline["arrow_frames"], timeline["arrow_dir"]])
	check("Warnton gespielt (einmal)", timeline["sounds"] == 1)
	check("Treffer-Bogen unten (Treffer kam von hinten)", _threats.get_hit_arcs().size() == 1 and _threats.get_hit_arcs()[0].y > 0.95)
	await _reset_scene()
	id = _spawn_polar(CONTACT, -90.0) # rechts
	timeline = await _watch_attack(id, 2.0)
	check("Von rechts: Pfeil zeigt nach rechts", timeline["arrow_dir"].x > 0.95, "%s" % timeline["arrow_dir"])
	await _reset_scene()
	id = _spawn_polar(CONTACT, 180.0)
	await _wait_windup_left(id, WINDUP)
	var arrows_before: int = _threats.get_arrows().size()
	_rig.set_yaw(_rig.get_yaw() + PI) # umdrehen: Jetzt steht er im Bild
	await get_tree().physics_frame
	check("Umgedreht: Der Pfeil verschwindet, man sieht ihn ja", arrows_before == 1 and _threats.get_arrows().is_empty())

	print("--- Jeder Angriff von außerhalb des Sichtfelds wird angezeigt (8 Rekruten, Blick dreht sich) ---")
	await _reset_scene()
	_health.invulnerable = true
	_manager.frozen = false
	for k in 8:
		_spawn_polar(3.0, k * 45.0)
	var sounds_before: int = _sounds.played
	var requested_before: int = _sounds.requested
	var warnings_before := _manager.warnings_sent
	var missing := 0
	var checked := 0
	var outside_windups := 0
	for frame in int(6.0 / TICK):
		_rig.set_yaw(_rig.get_yaw() + deg_to_rad(40.0) * TICK)
		await get_tree().physics_frame
		var arrows: Array[Vector2] = _threats.get_arrows()
		for threat in _manager.get_threats():
			if _rig.is_in_view(threat["position"]):
				continue
			checked += 1
			if not _has_arrow_towards(arrows, threat["position"]):
				missing += 1
	outside_windups = _manager.warnings_sent - warnings_before
	_health.invulnerable = false
	check("Jeder ausholende Gegner außerhalb des Sichtfelds hat einen Pfeil in seine Richtung", checked > 60 and missing == 0, "%d Takte geprüft, %d ohne Pfeil" % [checked, missing])
	var tones: int = _sounds.played - sounds_before
	check("Jeder Angriff von außerhalb meldet einen Warnton (kurz hintereinander teilen sie sich einen)", outside_windups > 3 and _sounds.requested - requested_before == outside_windups and tones >= 1 and tones <= outside_windups, "%d Angriffe, %d Töne" % [outside_windups, tones])

	# Fabi 2026-12-10: Höchstens max_salvo Schläge kommen im selben Moment an (vorher beliebig viele).
	var salvo := Balance.get_int("enemy_attacks.max_salvo")
	var gap := Balance.get_float("enemy_attacks.strike_gap")
	print("--- Höchstens %d Schläge in einer Salve ---" % salvo)
	await _reset_scene()
	for angle in [-35.0, 0.0, 35.0]:
		_spawn_polar(CONTACT, angle)
	var landed: Array[float] = []
	var last := _health.current
	var clock := 0.0
	while clock < 2.0 and landed.size() < 3:
		await get_tree().physics_frame
		clock += TICK
		if _health.current < last:
			for k in int(round((last - _health.current) / DAMAGE)):
				landed.append(clock)
			last = _health.current
	check("3 holen gleichzeitig aus: %d treffen zusammen, der dritte mindestens %.1f s später" % [salvo, gap], landed.size() >= 3 and is_equal_approx(landed[0], landed[salvo - 1]) and landed[salvo] - landed[0] >= gap - TICK, str(landed))

	print("--- Parade blockt mehrere gleichzeitige Treffer von vorne ---")
	await _reset_scene()
	var trio: Array[int] = [_spawn_polar(CONTACT, -20.0), _spawn_polar(CONTACT, 20.0)] # eine volle Salve
	await _wait_windup_left(trio[1], 0.1)
	var parries_before := _sword.parries
	var slowest := await _parry_and_watch_time_scale(0.4)
	check("%d Schläge gleichzeitig, eine Parade: alle pariert" % trio.size(), _sword.parries - parries_before == trio.size(), "%d pariert" % (_sword.parries - parries_before))
	check("Kein Schaden", is_equal_approx(_health.current, _health.maximum), "%.0f HP" % _health.current)
	check("Alle betäubt", trio.all(func(t: int) -> bool: return _manager.is_stunned(_manager.index_of_id(t))))
	check("Hitstop: Spiel friert kurz ein", slowest < 0.5, "Tempo %.2f" % slowest)
	check("Parade kostet nichts (Rechtsklick und Ulti bleiben bereit)", _cooldowns.is_ready("rmb") and _cooldowns.is_ready("ult"))
	check("Konterfenster offen, goldener Ring am Fadenkreuz", _sword.get_counter_time() > 0.0 and _indicator.get_state()["counter_visible"])
	await wait(0.4)
	var pushed := Balance.get_float("parry.knockback") + Balance.get_float("parry.pulse_push")
	check("Betäubte taumeln nur ca. %.1f m zurück (bleiben für den Konter vorne)" % pushed, absf(_distance_to(trio[1]) - CONTACT - pushed) < 0.25, "%.2f m" % _distance_to(trio[1]))
	await wait(Balance.get_float("parry.stun_time"))
	check("Nach der Betäubung geht es weiter (nicht mehr betäubt)", not _manager.is_stunned(_manager.index_of_id(trio[1])))

	print("--- Parierbogen: von überall (seit 2026-12-28) ---")
	await _reset_scene()
	id = _spawn_polar(CONTACT, 80.0) # links, außerhalb des Sichtfelds, aber im Parierbogen
	await _wait_windup_left(id, 0.1)
	parries_before = _sword.parries
	await _parry()
	await wait(0.2)
	check("Von links (80°, außerhalb des Bildes): pariert", _sword.parries == parries_before + 1 and is_equal_approx(_health.current, _health.maximum))
	await _reset_scene()
	id = _spawn_polar(CONTACT, 180.0)
	await _wait_windup_left(id, 0.1)
	await _parry()
	await wait(0.2)
	check("Von hinten: auch pariert, kein Schaden", _manager.is_stunned(_manager.index_of_id(id)) and is_equal_approx(_health.current, _health.maximum), "%.0f HP" % _health.current)

	print("--- Parade verzeiht Fehler (Fabi 2026-12-28) ---")
	# Zu spät: Der Schlag ist schon angekommen, die Taste rettet trotzdem noch.
	await _reset_scene()
	id = _spawn_polar(CONTACT, 0.0)
	for frame in int(3.0 / TICK):
		await get_tree().physics_frame
		if _info(id)["state"] == EnemyManager.AttackState.RECOVER:
			break
	await wait(LATE * 0.35)
	check("Schlag ist angekommen, der Schaden wartet noch", is_equal_approx(_health.current, _health.maximum))
	parries_before = _sword.parries
	await _parry()
	await wait(0.2)
	check("Knapp zu spät gedrückt: trotzdem pariert, kein Schaden", _sword.parries == parries_before + 1 and is_equal_approx(_health.current, _health.maximum) and _manager.is_stunned(_manager.index_of_id(id)))
	# Zu früh: gleich beim Aufblitzen.
	await _reset_scene()
	id = _spawn_polar(CONTACT, 0.0)
	await _wait_flashing(id)
	parries_before = _sword.parries
	await _parry()
	await wait(WARN + 0.1)
	check("Sofort beim goldenen Blitz gedrückt: pariert", _sword.parries == parries_before + 1 and is_equal_approx(_health.current, _health.maximum))
	# Mitten im eigenen Schlag: Der Hieb sitzt noch, dann pariert er sofort (Schlag von hinten).
	await _reset_scene()
	id = _spawn_polar(CONTACT, 180.0)
	await _wait_windup_left(id, 0.2)
	var victim := _spawn_polar(2.0, 0.0)
	press_action("attack")
	await get_tree().physics_frame
	await get_tree().physics_frame
	check("(Vorbereitung) Das Schwert schwingt", _sword.get_state() == Sword.State.SWINGING)
	parries_before = _sword.parries
	press_action("parry")
	await wait(0.4)
	check("Leertaste mitten im Schlag: pariert, und der eigene Hieb zählt trotzdem", _sword.parries == parries_before + 1 and is_equal_approx(_health.current, _health.maximum) and _info(id)["state"] != EnemyManager.AttackState.RECOVER and _manager.get_healths()[_manager.index_of_id(victim)] < RECRUIT_HP, "%d pariert, %.0f HP" % [_sword.parries - parries_before, _health.current])
	# i-frames: Direkt nach der Parade trifft nichts, auch kein roter Schlag.
	await _reset_scene()
	id = _spawn_polar(CONTACT, 0.0)
	var third := _spawn_polar(CONTACT, 150.0)
	await _wait_windup_left(id, 0.05)
	await _parry()
	await wait(0.1)
	check("Druckwelle: Wer daneben steht, ist auch betäubt", _manager.is_stunned(_manager.index_of_id(third)))
	check("Direkt danach unverwundbar", _sword.is_invulnerable())
	await wait(Balance.get_float("parry.iframes") + 0.05)
	check("Nach %.1f s wieder verwundbar" % Balance.get_float("parry.iframes"), not _sword.is_invulnerable())

	print("--- Konter ---")
	await _reset_scene()
	id = _spawn_polar(CONTACT, 0.0)
	await _wait_windup_left(id, 0.1)
	await _parry()
	await wait(0.1)
	var counters_before := _sword.counters
	await _click()
	await wait(0.3)
	# Fabi 2026-12-28 (zweiter Playtest): Ein Konter tötet früh im Spiel noch keinen, zwei auf dieselben schon.
	check("LMB im Konterfenster: Konter macht %.0f Schaden, der Rekrut (%.0f HP) überlebt den ersten knapp" % [COUNTER, RECRUIT_HP], _sword.counters == counters_before + 1 and is_equal_approx(_manager.get_healths()[_manager.index_of_id(id)], RECRUIT_HP - COUNTER))
	check("Konterfenster danach zu", _sword.get_counter_time() <= 0.0)
	# Die goldene Welle räumt die Reihen dahinter (Fabi 2026-12-28: Flächenschaden auf die hinteren Gegner).
	await _reset_scene()
	id = _spawn_polar(CONTACT, 0.0)
	var rows: Array[int] = []
	for distance in [3.0, 4.5, 6.0]:
		for angle in [-30.0, 0.0, 30.0]:
			rows.append(_spawn_polar(distance, angle))
	var behind := _spawn_polar(3.5, 180.0)
	var kills: Array[int] = []
	_sword.countered.connect(func(count: int) -> void: kills.append(count))
	await _wait_windup_left(id, 0.1)
	await _parry()
	await wait(0.1)
	await _click()
	await wait(0.9)
	var wave := Balance.get_float("sword.counter.wave.damage")
	var hurt := rows.filter(func(r: int) -> bool: return _manager.index_of_id(r) >= 0 and is_equal_approx(_manager.get_healths()[_manager.index_of_id(r)], RECRUIT_HP - wave)).size()
	check("Erster Konter: Die Welle trifft alle 9 in den Reihen dahinter (%.0f Schaden), tötet aber keinen" % wave, hurt == 9 and kills == [0], "%d von 9, Kills %s" % [hurt, kills])
	check("Wer im Rücken steht, bleibt verschont", is_equal_approx(_manager.get_healths()[_manager.index_of_id(behind)], RECRUIT_HP))
	_sword._counter_left = Balance.get_float("parry.counter_window")
	await _click()
	await wait(0.9)
	var fallen := rows.filter(func(r: int) -> bool: return _manager.index_of_id(r) < 0).size()
	check("Zweiter Konter auf dieselben: alle 9 tot, der Konter meldet 10 Kills", fallen == 9 and kills == [0, 10], "%d von 9, Kills %s" % [fallen, kills])
	await _reset_scene()
	id = _spawn_polar(CONTACT, 0.0)
	await _wait_windup_left(id, 0.1)
	await _parry()
	await wait(Balance.get_float("parry.counter_window") + 0.05)
	counters_before = _sword.counters
	await _click()
	await wait(0.3)
	check("Konterfenster abgelaufen: kein Konter mehr, Rekrut lebt", _sword.counters == counters_before and _manager.index_of_id(id) >= 0)

	print("--- Fehlparade ---")
	await _reset_scene()
	await _parry()
	await wait(Balance.get_float("parry.window") + 0.03)
	check("Nichts pariert: Erholung", _sword.get_state() == Sword.State.PARRY_RECOVER)
	Input.action_press("move_forward")
	await wait(0.1)
	var slow := _flat_speed()
	await wait(Balance.get_float("parry.fail_recover"))
	var normal := _flat_speed()
	var slow_factor := Balance.get_float("parry.fail_move_factor")
	Input.action_release("move_forward")
	var walk := Balance.get_float("player.walk_speed")
	check("Während der Erholung langsamer (%.1f m/s)" % (walk * slow_factor), absf(slow - walk * slow_factor) < 0.3, "%.2f m/s" % slow)
	check("Danach wieder volles Tempo (%.1f m/s)" % walk, absf(normal - walk) < 0.3, "%.2f m/s" % normal)
	await _reset_scene()
	await _parry()
	await wait(Balance.get_float("parry.window") + 0.03)
	await _click()
	check("Während der Erholung: LMB macht keinen Angriff", _sword.get_state() == Sword.State.PARRY_RECOVER)
	await wait(Balance.get_float("parry.fail_recover"))
	check("Danach bereit, der Klick wird nicht nachgeholt", _sword.get_state() == Sword.State.READY)
	await _parry()
	check("Kein Cooldown: Gleich wieder parieren geht", _sword.get_state() == Sword.State.PARRYING)

	if not is_windowed():
		print("(ohne Fenster: Screenshots übersprungen)")
		return

	print("--- Screenshots ---")
	var date := Time.get_date_string_from_system()
	await _reset_scene()
	_health.invulnerable = true
	var shown: Array[int] = []
	for k in 3:
		shown.append(_spawn_polar(CONTACT + 0.6 * k, -25.0 + 25.0 * k))
	await _wait_flashing(shown[0])
	await save_screenshot(date + "_m3_ausholen-golden.png")
	await _reset_scene()
	_spawn_polar(CONTACT, 180.0)
	_spawn_polar(CONTACT, -100.0)
	await wait(0.4)
	await save_screenshot(date + "_m3_pfeile.png")
	await wait(1.2)
	await save_screenshot(date + "_m3_treffer-bogen.png")
	await _reset_scene()
	trio = [_spawn_polar(CONTACT, -35.0), _spawn_polar(CONTACT, 0.0), _spawn_polar(CONTACT, 35.0)]
	await _wait_windup_left(trio[1], 0.1)
	Input.action_press("parry")
	await wait(0.05)
	Input.action_release("parry")
	await wait(0.15)
	await save_screenshot(date + "_m3_parade-konterfenster.png")
	_health.invulnerable = false


# --- Hilfen ---

func _reset_scene() -> void:
	_manager.clear()
	_player.reset_for_run()
	_threats.clear()
	_health.invulnerable = false
	_manager.frozen = true
	await wait(0.4)


## Gegner (Standard: Rekrut) "distance" Meter vom Spieler entfernt, "angle_deg" Grad links der Blickrichtung (negativ = rechts).
func _spawn_polar(distance: float, angle_deg: float, type: int = EnemyManager.Type.RECRUIT) -> int:
	var direction := _rig.get_view_forward().rotated(Vector3.UP, deg_to_rad(angle_deg))
	var pos := _player.global_position + direction * distance
	return _manager.spawn(type, Vector3(pos.x, 0.0, pos.z), true)


func _info(id: int) -> Dictionary:
	return _manager.get_attack_info(_manager.index_of_id(id))


func _distance_to(id: int) -> float:
	var index := _manager.index_of_id(id)
	return _manager.get_positions()[index].distance_to(Vector2(_player.global_position.x, _player.global_position.z))


## Beobachtet einen Angriff Takt für Takt, bis der Spieler getroffen wird (oder "timeout" um ist).
## Zeiten in Sekunden ab Beobachtungsbeginn: Beginn des Ausholens, Beginn des Aufblitzens, Treffer.
func _watch_attack(id: int, timeout: float) -> Dictionary:
	var result := {"windup": -1.0, "flash": -1.0, "hit": -1.0, "max_weapon": -10.0, "max_arrows": 0, "arrow_frames": 0, "arrow_dir": Vector2.ZERO, "sounds": 0}
	var health_before := _health.current
	var sounds_before: int = _sounds.played
	var time := 0.0
	while time < timeout:
		await get_tree().physics_frame
		time += TICK
		var index := _manager.index_of_id(id)
		var info := _manager.get_attack_info(index)
		if info["state"] == EnemyManager.AttackState.WINDUP and result["windup"] < 0.0:
			result["windup"] = time
		if info["flashing"] and result["flash"] < 0.0:
			result["flash"] = time
		result["max_weapon"] = maxf(result["max_weapon"], _manager.get_weapon_angle(index))
		var arrows: Array[Vector2] = _threats.get_arrows()
		result["max_arrows"] = maxi(result["max_arrows"], arrows.size())
		if arrows.size() > 0:
			result["arrow_frames"] += 1
			result["arrow_dir"] = arrows[0]
		if _health.current < health_before:
			result["hit"] = time
			break
	result["sounds"] = _sounds.played - sounds_before
	return result


## Wartet, bis der Gegner ausholt und höchstens noch "seconds" bis zum Schlag hat.
func _wait_windup_left(id: int, seconds: float) -> void:
	for frame in int(3.0 / TICK):
		var info := _info(id)
		if info["state"] == EnemyManager.AttackState.WINDUP and info["time_left"] <= seconds:
			return
		await get_tree().physics_frame
	check("(Hilfe) Gegner hat ausgeholt", false)


func _wait_flashing(id: int) -> void:
	for frame in int(3.0 / TICK):
		if _info(id)["flashing"]:
			return
		await get_tree().physics_frame


func _parry() -> void:
	Input.action_press("parry")
	await get_tree().physics_frame
	Input.action_release("parry")
	await get_tree().physics_frame


## Pariert und schaut dabei jedes Bild auf das Spieltempo (Hitstop läuft in echter Zeit).
func _parry_and_watch_time_scale(seconds: float) -> float:
	var slowest := 1.0
	Input.action_press("parry")
	var start := Time.get_ticks_msec()
	var released := false
	while Time.get_ticks_msec() - start < seconds * 1000.0:
		await get_tree().process_frame
		slowest = minf(slowest, Engine.time_scale)
		if not released and Time.get_ticks_msec() - start > 30:
			Input.action_release("parry")
			released = true
	if not released:
		Input.action_release("parry")
	return slowest


## Ein Klick als Eingabe-Ereignis (wie die echte Maus). Input.action_press() aus einem Skript meldet
## "gerade gedrückt" erst einen Takt später, das zählte sonst als zweiter, gemerkter Klick.
func _click() -> void:
	press_action("attack")
	await get_tree().physics_frame
	await get_tree().physics_frame
	await get_tree().physics_frame


func _flat_speed() -> float:
	return Vector2(_player.velocity.x, _player.velocity.z).length()


## Gibt es einen Pfeil, der (auf 20° genau) zu diesem Punkt zeigt? Unabhängig vom HUD nachgerechnet:
## Winkel zwischen Blickrichtung und Gegner, rechts = positiv.
func _has_arrow_towards(arrows: Array[Vector2], world_pos: Vector3) -> bool:
	var forward := _rig.get_view_forward()
	var offset := world_pos - _player.global_position
	var angle := atan2(forward.cross(Vector3(offset.x, 0.0, offset.z)).y * -1.0, forward.dot(Vector3(offset.x, 0.0, offset.z)))
	var expected := Vector2(sin(angle), -cos(angle))
	for arrow in arrows:
		if arrow.angle_to(expected) < deg_to_rad(20.0) and arrow.angle_to(expected) > -deg_to_rad(20.0):
			return true
	return false


func _key_triggers(key: Key, action: String) -> bool:
	var event := InputEventKey.new()
	event.physical_keycode = key
	event.pressed = true
	return InputMap.event_is_action(event, action)
