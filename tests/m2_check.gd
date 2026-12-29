extends "res://tests/check_base.gd"
## Automatischer Check für Meilenstein M2 (KONZEPT §10): Schwert mit sichtbaren Händen, HP, Tod und
## Neustart. Seit Fabi 2026-12-09, vierte Runde gibt es keinen Tap, kein Aufladen und keine Ausdauer mehr:
##  - LMB = Cleave mit voller Kraft sofort beim Klicken, halten = Dauerangriff, Klicks werden gemerkt.
##  - RMB = Stoß-Dash durch die Menge (trifft jeden auf der Bahn) mit Abklingzeit, ein Klick kurz vor
##    dem Ende der Abklingzeit wird gemerkt.
##  - Q = Klingensturm: wirbeln (trifft rundherum), dann Abschluss-Schlag, die ganze Zeit unverwundbar.
## Tote Gegner kippen um, ein Kill-Zähler zählt mit. Seit M3 greifen Rekruten mit Ausholen an
## (Details: m3_check).
##
## Start mit der Konsolen-Version von Godot (im Projektordner):
##   nur Logik, ohne Fenster:  <Godot>_console.exe --headless --path . res://tests/m2_check.tscn
##   mit Fenster und Bildern:  <Godot>_console.exe --path . res://tests/m2_check.tscn

var RECRUIT_HP := Balance.get_float("enemies.recruit.hp")
var MAGE_HP := Balance.get_float("enemies.mage.hp")
var SHIELD_HP := Balance.get_float("enemies.shield.hp")
var CLEAVE := Balance.get_float("sword.cleave.damage")
var RADIUS := Balance.get_float("sword.cleave.radius")
var INTERVAL := Balance.get_float("sword.cleave.interval")
var THRUST := Balance.get_float("sword.thrust.damage")
var DASH := Balance.get_float("sword.thrust.distance")
var THRUST_COOLDOWN := Balance.get_float("sword.thrust.cooldown")
var BUFFER := Balance.get_float("cooldowns.input_buffer")
var ULT_COOLDOWN := Balance.get_float("sword.ult.cooldown")
var SPIN_TIME := Balance.get_float("sword.ult.spin_time")
var TICK := Balance.get_float("sword.ult.tick")
var TICK_DAMAGE := Balance.get_float("sword.ult.tick_damage")
var SLAM_DAMAGE := Balance.get_float("sword.ult.slam_damage")
const SECOND_HIT := 15.0

var _main: Node
var _manager: EnemyManager
var _player: Player
var _sword: Sword
var _cooldowns: Cooldowns
var _health: Health
var _rig: CameraRig
var _death_screen: Node


func _ready() -> void:
	_main = load_main(false) # kein Gegnerstrom: Der Test stellt Gegner selbst hin
	_manager = _main.get_node("EnemyManager")
	_player = _main.get_node("Player")
	_sword = _player.sword
	_cooldowns = _player.cooldowns
	_health = _player.health
	_rig = _player.camera_rig
	_death_screen = _main.get_node("DeathScreen")
	await _run()
	finish("M2-CHECK")


func _run() -> void:
	await wait(0.3)
	print("--- Start ---")
	check("Volle HP (%.0f)" % _health.maximum, is_equal_approx(_health.current, _health.maximum))
	check("Rechtsklick und Ulti sind bereit", _cooldowns.is_ready("rmb") and _cooldowns.is_ready("ult"))
	check("Schwert in der Hand", _sword.get_state() == Sword.State.READY and _sword.get_node("Pivot/Sword").visible)
	check("Linke Maustaste -> attack", _mouse_triggers(MOUSE_BUTTON_LEFT, "attack"))
	check("Rechte Maustaste -> thrust", _mouse_triggers(MOUSE_BUTTON_RIGHT, "thrust"))
	check("Taste Q -> ultimate", _key_triggers(KEY_Q, "ultimate") and Sword.ult_key_name() == "Q")

	print("--- Cleave (LMB): ein Klick, volle Kraft ---")
	await _reset_scene()
	var front := _spawn_polar(2.0, 0.0)
	var left := _spawn_polar(3.0, 50.0)
	var right := _spawn_polar(RADIUS - 0.3, -60.0)
	var back := _spawn_polar(2.0, 180.0)
	var outside := _spawn_polar(RADIUS + 0.8, 0.0)
	await _click()
	await wait(0.15)
	var after_cleave := RECRUIT_HP - CLEAVE
	check("Ein Klick trifft sofort alle im Bogen vorne bis %.1f m (%.0f Schaden)" % [RADIUS, CLEAVE], is_equal_approx(_hp_of(front), after_cleave) and is_equal_approx(_hp_of(left), after_cleave) and is_equal_approx(_hp_of(right), after_cleave), "%.1f / %.1f / %.1f HP" % [_hp_of(front), _hp_of(left), _hp_of(right)])
	check("… tötet aber nicht (Gegner nicht mit einem Treffer tot)", _hp_of(front) > 0.0)
	check("Hinter dem Spieler bleibt stehen", is_equal_approx(_hp_of(back), RECRUIT_HP))
	check("Außerhalb von %.1f m bleibt stehen" % RADIUS, is_equal_approx(_hp_of(outside), RECRUIT_HP))
	check("Kein Aufladen mehr: die Klinge glüht nicht", is_zero_approx(_blade_glow()))
	await wait(INTERVAL)

	print("--- LMB halten = Dauerangriff ---")
	await _reset_scene()
	var swings_before := _sword.swings
	Input.action_press("attack")
	await wait(INTERVAL * 3.0 - 0.1)
	Input.action_release("attack")
	var swung := _sword.swings - swings_before
	check("%.2f s halten = 3 Schläge (alle %.2f s einer)" % [INTERVAL * 3.0 - 0.1, INTERVAL], swung == 3, "%d Schläge" % swung)
	await wait(INTERVAL)

	print("--- Schnelles Klicken ---")
	await _reset_scene()
	swings_before = _sword.swings
	await _click()
	await wait(0.1)
	await _click() # zweiter Klick, während der erste Schlag noch läuft
	await wait(0.15)
	check("Zweiter Klick wartet, bis der erste Schlag fertig ist", _sword.swings - swings_before == 1, "%d Schläge" % (_sword.swings - swings_before))
	await wait(INTERVAL)
	check("… und wird dann ausgeführt (Klick wird gemerkt)", _sword.swings - swings_before == 2, "%d Schläge" % (_sword.swings - swings_before))
	await wait(INTERVAL)

	print("--- Stoß (RMB) mit Abklingzeit ---")
	await _reset_scene()
	var start := _flat(_player.global_position)
	var thrust_ms := Time.get_ticks_msec()
	await _press_thrust()
	await wait(0.5)
	var moved := _flat(_player.global_position).distance_to(start)
	check("Ein Klick: Dash %.1f m nach vorne (kein Aufladen)" % DASH, absf(moved - DASH) < 0.3, "%.2f m" % moved)
	check("… in Blickrichtung", _flat(_player.global_position - Vector3(start.x, 0.0, start.z)).normalized().dot(_rig.get_view_forward()) > 0.99)
	check("Danach wieder bereit, der Stoß klingt ab", _sword.get_state() == Sword.State.READY and not _cooldowns.is_ready("rmb"))
	start = _flat(_player.global_position)
	await _press_thrust()
	await wait(0.4)
	check("Während der Abklingzeit: kein zweiter Dash", _flat(_player.global_position).distance_to(start) < 0.05)
	await _wait_rmb_ready(THRUST_COOLDOWN + 1.0)
	var cooldown_time := (Time.get_ticks_msec() - thrust_ms) / 1000.0
	check("Abklingzeit ca. %.1f s" % THRUST_COOLDOWN, absf(cooldown_time - THRUST_COOLDOWN) < 0.15, "%.2f s" % cooldown_time)
	start = _flat(_player.global_position)
	await _press_thrust()
	await wait(0.5)
	check("Danach geht der nächste Stoß", absf(_flat(_player.global_position).distance_to(start) - DASH) < 0.3)

	print("--- RMB kurz vor Ende der Abklingzeit wird gemerkt ---")
	_player.global_position = Vector3(0.0, _player.global_position.y, 0.0) # zurück zur Mitte, sonst bremst die Mauer
	while _cooldowns.time_left("rmb") > BUFFER * 0.5:
		await get_tree().physics_frame
	start = _flat(_player.global_position)
	await _press_thrust()
	check("Noch in der Abklingzeit gedrückt: noch kein Dash", _flat(_player.global_position).distance_to(start) < 0.05 and not _cooldowns.is_ready("rmb"))
	await wait(BUFFER * 0.5 + 0.5)
	moved = _flat(_player.global_position).distance_to(start)
	check("… sobald sie um ist, geht der Stoß von selbst los", absf(moved - DASH) < 0.3, "%.2f m" % moved)

	print("--- Stoß läuft durch die Menge ---")
	await _reset_scene()
	var row: Array[int] = [_spawn_polar(2.0, 0.0), _spawn_polar(3.5, 4.0), _spawn_polar(5.0, -4.0)]
	start = _flat(_player.global_position)
	await _press_thrust()
	await wait(0.6)
	moved = _flat(_player.global_position).distance_to(start)
	var all_hit := true
	for row_id in row:
		all_hit = all_hit and is_equal_approx(_hp_of(row_id), RECRUIT_HP - THRUST)
	check("Alle drei auf der Bahn getroffen (je %.0f Schaden)" % THRUST, all_hit, "%.0f / %.0f / %.0f HP" % [_hp_of(row[0]), _hp_of(row[1]), _hp_of(row[2])])
	check("Der Dash hält nicht an (%.1f m)" % DASH, absf(moved - DASH) < 0.5, "%.2f m" % moved)
	await _reset_scene()
	var mage := _spawn_polar(4.0, 0.0, EnemyManager.Type.MAGE)
	await _press_thrust()
	await wait(0.5)
	check("Der Stoß tötet einen Magier (%.0f ≥ %.0f HP)" % [THRUST, MAGE_HP], _hp_of(mage) < 0.0, "%.1f HP" % _hp_of(mage))

	print("--- Kombo: Cleave, RMB während des Schlags ---")
	await _reset_scene()
	var victim := _spawn_polar(2.0, 0.0)
	await _click()
	await wait(0.1)
	check("Cleave: Rekrut überlebt (%.0f HP übrig)" % (RECRUIT_HP - CLEAVE), is_equal_approx(_hp_of(victim), RECRUIT_HP - CLEAVE), "%.1f HP" % _hp_of(victim))
	await _press_thrust()
	check("RMB wartet, bis der Schlag fertig ist", _sword.get_state() == Sword.State.SWINGING)
	await wait(INTERVAL + 0.4)
	check("… dann trifft der Stoß (%.0f HP übrig)" % (RECRUIT_HP - CLEAVE - THRUST), is_equal_approx(_hp_of(victim), RECRUIT_HP - CLEAVE - THRUST), "%.1f HP" % _hp_of(victim))

	print("--- Klingensturm (Q) ---")
	await _reset_scene()
	var circle: Array[int] = []
	for angle in [0.0, 90.0, 180.0, 270.0]:
		circle.append(_spawn_polar(2.0, angle))
	var big := _spawn_polar(2.6, 45.0, EnemyManager.Type.SHIELD)
	var storm := _sword.get_sword_ult()
	press_action("ultimate")
	await frames(3)
	check("Q startet den Klingensturm", _sword.get_state() == Sword.State.ULTING and storm.phase == SwordUlt.Phase.SPIN)
	check("Unverwundbar während der Ulti", _sword.is_invulnerable())
	check("Abklingzeit der Ulti läuft (%.0f s)" % ULT_COOLDOWN, absf(_cooldowns.time_left("ult") - ULT_COOLDOWN) < 0.2, "%.1f s" % _cooldowns.time_left("ult"))
	await wait(SPIN_TIME * 0.5)
	check("Der Wirbel trifft rundherum, auch hinter dem Spieler", _hp_of(circle[2]) < RECRUIT_HP and _hp_of(circle[0]) < RECRUIT_HP, "%.0f / %.0f HP" % [_hp_of(circle[0]), _hp_of(circle[2])])
	await wait(SPIN_TIME * 0.5 + 0.1)
	var all_dead := true
	for circle_id in circle:
		all_dead = all_dead and _hp_of(circle_id) < 0.0
	check("Rekruten (%.0f HP) sterben im Wirbel (alle %.2f s %.0f Schaden)" % [RECRUIT_HP, TICK, TICK_DAMAGE], all_dead)
	check("%d bis %d Wirbel-Treffer in %.1f s" % [int(SPIN_TIME / TICK), int(SPIN_TIME / TICK) + 1, SPIN_TIME], storm.ticks >= int(SPIN_TIME / TICK) and storm.ticks <= int(SPIN_TIME / TICK) + 1, "%d" % storm.ticks)
	var expected_big := SHIELD_HP - storm.ticks * TICK_DAMAGE - SLAM_DAMAGE
	# Wirbel und Abschluss zusammen reichen inzwischen auch für ihn (_hp_of gibt -1 für Tote).
	check("Abschluss-Schlag trifft den Schildträger (%s)" % ("tot" if expected_big <= 0.0 else "%.0f HP übrig" % expected_big), storm.slam_hits == 1 and (_hp_of(big) < 0.0 if expected_big <= 0.0 else is_equal_approx(_hp_of(big), expected_big)), "%.0f HP" % _hp_of(big))
	await wait(Balance.get_float("sword.ult.slam_recover") + 0.1)
	check("Danach wieder bereit und nicht mehr unverwundbar", _sword.get_state() == Sword.State.READY and not _sword.is_invulnerable())
	press_action("ultimate")
	await frames(3)
	check("Q während der Abklingzeit: nichts passiert", _sword.get_state() == Sword.State.READY)

	print("--- Anzeigen am Fadenkreuz und Ulti-Leiste ---")
	await _reset_scene()
	var indicator: Node = _main.get_node("HUD/CombatIndicator")
	check("RMB bereit: kein Bogen", not indicator.get_state()["rmb_visible"])
	await _press_thrust()
	await wait(0.6)
	var shown: Dictionary = indicator.get_state()
	check("Nach dem Stoß: Bogen rechts füllt sich mit der Abklingzeit", shown["rmb_cooling"] and shown["rmb_fill"] > 0.1 and shown["rmb_fill"] < 0.5, "%.2f" % shown["rmb_fill"])
	await _wait_rmb_ready(THRUST_COOLDOWN)
	await frames(2)
	check("Wieder bereit: Bogen blinkt kurz", indicator.get_state()["rmb_flash"])
	await wait(Balance.get_float("hud.indicator.flash_time") + 0.1)
	check("… und ist dann weg", not indicator.get_state()["rmb_visible"])
	var bars: Node = _main.get_node("HUD/StatusBars")
	var ult_state: Dictionary = bars.get_ult_state()
	check("Ulti-Leiste: bereit, voll, Taste und Name daneben", ult_state["ready"] and is_equal_approx(ult_state["fill"], 1.0) and ult_state["text"] == "Q  " + Texts.t("ult_schwert"), str(ult_state))
	_cooldowns.start("ult", 10.0)
	await frames(2)
	ult_state = bars.get_ult_state()
	check("Ulti klingt ab: Leiste fast leer, Sekunden daneben", not ult_state["ready"] and ult_state["fill"] < 0.05 and ult_state["text"].ends_with("10s"), str(ult_state))
	_cooldowns.start("ult", 0.05)
	await wait(0.15)
	check("Ulti wird bereit: Bogen links blinkt", indicator.get_state()["ult_flash"])

	print("--- Tote Gegner kippen um ---")
	await _reset_scene()
	var doomed := _spawn_polar(1.5, 0.0)
	var doomed_index := _manager.index_of_id(doomed)
	var corpse: Node3D = _manager._visuals[doomed_index]
	_manager.hit(PackedInt32Array([doomed_index]), 999.0, 0.0, PackedVector2Array([Vector2(_player.global_position.x, _player.global_position.z)]))
	check("Tot: zählt sofort nicht mehr als Gegner", _manager.get_count() == 0)
	check("… bleibt aber sichtbar und kippt um", _manager.get_dying_count() == 1 and corpse.visible)
	await wait(Balance.get_float("enemies.death.fall_time") + 0.1)
	var corpse_up := corpse.global_basis.y.normalized()
	check("Liegt nach dem Umkippen (Körper fast waagerecht)", corpse_up.dot(Vector3.UP) < 0.2, "%.0f° gekippt" % rad_to_deg(acos(clampf(corpse_up.dot(Vector3.UP), -1.0, 1.0))))
	check("… vom Spieler weg gefallen", _flat(corpse_up).dot(_rig.get_view_forward()) > 0.7)
	await wait(Balance.get_float("enemies.death.lie_time") + Balance.get_float("enemies.death.sink_time") + 0.2)
	check("Danach verschwunden, Modell zurück im Pool", _manager.get_dying_count() == 0 and not corpse.visible)
	var reborn := _spawn_polar(3.0, 0.0)
	var reborn_visual: Node3D = _manager._visuals[_manager.index_of_id(reborn)]
	check("Wiederverwendetes Modell steht wieder aufrecht", reborn_visual == corpse and reborn_visual.global_basis.y.normalized().dot(Vector3.UP) > 0.99)

	print("--- Kill-Zähler ---")
	await _reset_scene()
	var counter: Node = _main.get_node("HUD/KillCounter")
	counter.reset()
	var trio: Array[int] = []
	for k in 3:
		trio.append(_manager.index_of_id(_spawn_polar(2.0 + k * 0.7, -20.0 + k * 20.0)))
	_manager.hit(PackedInt32Array(trio), 999.0, 0.0, PackedVector2Array([Vector2.ZERO]))
	await frames(2)
	check("Drei Kills auf einmal: Zähler 3, daneben +3", counter.get_state()["total"] == 3 and counter.get_state()["burst"] == 3, str(counter.get_state()))
	await wait(0.6)
	_manager.hit(PackedInt32Array([_manager.index_of_id(_spawn_polar(2.0, 0.0))]), 999.0, 0.0, PackedVector2Array([Vector2.ZERO]))
	await frames(2)
	check("Späterer Kill: Zähler 4, neues +1", counter.get_state()["total"] == 4 and counter.get_state()["burst"] == 1, str(counter.get_state()))
	await wait(1.5)
	check("+N verschwindet wieder", counter.get_state()["burst"] == 0)

	print("--- HP-Leiste über dem Kopf ---")
	await _reset_scene()
	var id := _spawn_polar(2.0, 0.0)
	var bar := _bar_of(id)
	check("Ungetroffener Gegner: keine HP-Leiste", not bar["visible"])
	await _click()
	await wait(0.3)
	bar = _bar_of(id)
	check("Nach dem Treffer: HP-Leiste sichtbar", bar["visible"])
	check("Rot zeigt die restlichen HP (%.0f von %.0f)" % [RECRUIT_HP - CLEAVE, RECRUIT_HP], is_equal_approx(bar["health"], (RECRUIT_HP - CLEAVE) / RECRUIT_HP), "%.2f" % bar["health"])
	check("Weißer Streifen zeigt den Schaden (bis %.0f von %.0f)" % [RECRUIT_HP, RECRUIT_HP], is_equal_approx(bar["ghost"], 1.0), "%.2f" % bar["ghost"])
	await wait(1.8)
	bar = _bar_of(id)
	check("Weißer Streifen schrumpft nach ca. 1 s weg", is_equal_approx(bar["ghost"], bar["health"]), "%.2f / %.2f" % [bar["ghost"], bar["health"]])
	# Fabis Test: Ein zweiter Treffer darf nur das neue Stück weiß zeigen, nicht bis zum vollen Balken.
	var before_second: float = bar["health"]
	_manager.hit(PackedInt32Array([_manager.index_of_id(id)]), SECOND_HIT, 0.0, PackedVector2Array([Vector2.ZERO]))
	await frames(2)
	bar = _bar_of(id)
	check("Zweiter Treffer: Weiß reicht nur bis zum alten HP-Stand, nicht bis voll", is_equal_approx(bar["ghost"], before_second) and bar["ghost"] < 0.99, "Weiß bis %.2f, Rot %.2f" % [bar["ghost"], bar["health"]])
	check("… und Rot zeigt die neuen HP", is_equal_approx(bar["health"], (RECRUIT_HP - CLEAVE - SECOND_HIT) / RECRUIT_HP), "%.2f" % bar["health"])

	print("--- Schwert-Haltung und Sichtfeld ---")
	await _reset_scene()
	var camera: Camera3D = _rig.get_node("Pitch/Camera3D")
	var screen := get_viewport().get_visible_rect().size
	var blade := _sword.get_node("Pivot/Sword/Blade") as Node3D
	var tip_local := Vector3(0.0, 0.55, 0.0) # Klingenspitze relativ zur Klingenmitte
	var tip_screen := camera.unproject_position(blade.global_transform * tip_local)
	check("Ruhehaltung: Klingenspitze ragt aus dem Bild", not Rect2(Vector2.ZERO, screen).has_point(tip_screen), "Spitze bei %s" % tip_screen)
	var closest := INF
	for part in ["Pivot/Sword/Guard", "Pivot/Sword/Blade", "Pivot/RightHand", "Pivot/LeftHand"]:
		for k in 11:
			var node := _sword.get_node(part) as Node3D
			var point := node.global_transform * Vector3(0.0, -0.55 + k * 0.11 if part.ends_with("Blade") else 0.0, 0.0)
			closest = minf(closest, camera.unproject_position(point).distance_to(screen * 0.5))
	check("Ruhehaltung: Bildmitte bleibt frei (mind. 150 px)", closest > 150.0, "%.0f px" % closest)
	var hand := _sword.get_node("Pivot/RightHand") as Node3D
	# Gegenprobe: Ein Punkt in der Welt (3 m rechts, 10 m vorne) muss sich mit dem Sichtfeld verschieben.
	var world_point := camera.global_position + camera.global_basis.x * 3.0 - camera.global_basis.z * 10.0
	var at_default := camera.unproject_position(hand.global_position)
	var world_default := camera.unproject_position(world_point)
	Settings.set_fov(Balance.get_float("camera.fov_max"))
	await frames(2)
	var at_wide := camera.unproject_position(hand.global_position)
	var world_wide := camera.unproject_position(world_point)
	Settings.set_fov(Balance.get_float("camera.fov_min"))
	await frames(2)
	var at_narrow := camera.unproject_position(hand.global_position)
	Settings.use_defaults()
	check("Gegenprobe: Die Welt zoomt mit dem Sichtfeld", world_default.distance_to(world_wide) > 30.0, "%.0f px" % world_default.distance_to(world_wide))
	check("Schwert sitzt bei jedem Sichtfeld gleich im Bild (80/95/110°)", at_default.distance_to(at_wide) < 1.0 and at_default.distance_to(at_narrow) < 1.0, "Abweichung %.2f / %.2f px" % [at_default.distance_to(at_wide), at_default.distance_to(at_narrow)])

	print("--- Gegner-Angriffe, Tod und Neustart ---")
	await _reset_scene()
	for angle in [0.0, 60.0, 120.0, 180.0, 240.0, 300.0]:
		_spawn_polar(0.95, angle)
	_manager.frozen = false # sie sollen nach dem Rage-Schrei wieder herankommen
	# Nach 1,2 s haben die ersten Token-Halter getroffen, aber nie mehr als max_tokens (Phase Early: 3).
	var tokens := Settings.phase_int("max_tokens")
	var hit_damage := Balance.get_float("enemies.recruit.damage") * Settings.enemy_damage_factor()
	await wait(1.2)
	var lost := _health.maximum - _health.current
	check("Nach 1,2 s: getroffen, aber höchstens %d Treffer (Token)" % tokens, lost >= hit_damage - 0.01 and lost <= tokens * hit_damage + 0.01, "%.0f HP verloren" % lost)
	# Bis zum Tod (Rage bricht unterwegs aus und wirft sie kurz zurück, rettet aber nicht ohne Treffer).
	var waited := 0.0
	while not _death_screen.is_open() and waited < 20.0:
		await wait(0.25)
		waited += 0.25
	check("HP 0 → Todesbildschirm", _death_screen.is_open(), "nach %.1f s weiteren Sekunden" % waited)
	check("Spiel steht still", get_tree().paused)
	await wait(0.6)
	var restart_start := Time.get_ticks_msec()
	_press_any_key()
	await frames(3)
	var restart_ms := Time.get_ticks_msec() - restart_start
	check("Taste startet neuen Run in unter 3 s", not _death_screen.is_open() and not get_tree().paused, "%d ms" % restart_ms)
	check("Neuer Run: volle HP, Rechtsklick und Ulti bereit", is_equal_approx(_health.current, _health.maximum) and _cooldowns.is_ready("rmb") and _cooldowns.is_ready("ult"))
	check("Neuer Run: keine Gegner, Spieler am Start", _manager.get_count() == 0 and _flat(_player.global_position).length() < 0.05)

	if not is_windowed():
		print("(ohne Fenster: Screenshots übersprungen)")
		return

	print("--- Screenshots ---")
	var date := Time.get_date_string_from_system()
	await _reset_scene()
	var shown_ids: Array[int] = []
	for k in 5:
		shown_ids.append(_spawn_polar(3.5 + k * 0.8, -20.0 + k * 10.0))
	# Zwei Gegner anschlagen: HP-Leiste mit weißem Schadens-Streifen.
	for k in [1, 3]:
		_manager.hit(PackedInt32Array([_manager.index_of_id(shown_ids[k])]), CLEAVE, 0.0, PackedVector2Array([Vector2.ZERO]))
	await wait(0.3)
	await save_screenshot(date + "_m2_schwert.png")
	Input.action_press("attack")
	await wait(0.08)
	await save_screenshot(date + "_m2_cleave.png")
	Input.action_release("attack")
	await wait(INTERVAL + 0.2)
	Input.action_press("thrust")
	await wait(0.07)
	await save_screenshot(date + "_m2_stoss.png")
	Input.action_release("thrust")
	await wait(0.8)
	await _reset_scene()
	for angle in [-40.0, -10.0, 20.0, 50.0]:
		_spawn_polar(2.5, angle)
	press_action("ultimate")
	await wait(0.5)
	await save_screenshot(date + "_m2_klingensturm.png")
	await wait(SPIN_TIME + 0.6)
	# Mehrere auf einmal töten: Sie kippen um, oben zählt der Kill-Zähler mit.
	var fallen: Array[int] = []
	for k in 5:
		fallen.append(_manager.index_of_id(_spawn_polar(3.0 + k * 0.6, -30.0 + k * 15.0)))
	_manager.hit(PackedInt32Array(fallen), 999.0, 0.0, PackedVector2Array([Vector2(_player.global_position.x, _player.global_position.z)]))
	await wait(0.25)
	await save_screenshot(date + "_m2_umkippen-und-kills.png")
	await wait(1.5)
	_health.take_damage(_health.maximum)
	await frames(3)
	await save_screenshot(date + "_m2_tod.png")


# --- Hilfen ---

func _reset_scene() -> void:
	_manager.clear()
	_player.reset_for_run()
	_manager.frozen = true
	await wait(0.4)


## Gegner (Standard: Rekrut) "distance" Meter vom Spieler entfernt, "angle_deg" Grad links der Blickrichtung (negativ = rechts).
func _spawn_polar(distance: float, angle_deg: float, type: int = EnemyManager.Type.RECRUIT) -> int:
	var direction := _rig.get_view_forward().rotated(Vector3.UP, deg_to_rad(angle_deg))
	var pos := _player.global_position + direction * distance
	return _manager.spawn(type, Vector3(pos.x, 0.0, pos.z), true)


## HP des Gegners mit dieser id, oder -1, wenn er tot ist.
func _hp_of(id: int) -> float:
	var index := _manager.index_of_id(id)
	return -1.0 if index < 0 else _manager.get_healths()[index]


func _bar_of(id: int) -> Dictionary:
	return _manager.get_bar_state(_manager.index_of_id(id))


func _distance_to(id: int) -> float:
	var index := _manager.index_of_id(id)
	return _manager.get_positions()[index].distance_to(Vector2(_player.global_position.x, _player.global_position.z))


func _blade_glow() -> float:
	var blade := _sword.get_node("Pivot/Sword/Blade") as MeshInstance3D
	return (blade.get_surface_override_material(0) as StandardMaterial3D).emission_energy_multiplier


func _click() -> void:
	await _hold_attack(0.05)


func _hold_attack(seconds: float) -> void:
	Input.action_press("attack")
	await wait(seconds)
	Input.action_release("attack")
	await get_tree().physics_frame
	await get_tree().physics_frame


func _press_thrust() -> void:
	Input.action_press("thrust")
	await get_tree().physics_frame
	await get_tree().physics_frame
	Input.action_release("thrust")
	await get_tree().physics_frame


## Wartet, bis der Rechtsklick wieder bereit ist (höchstens "timeout" Sekunden).
func _wait_rmb_ready(timeout: float) -> void:
	var start := Time.get_ticks_msec()
	while not _cooldowns.is_ready("rmb") and Time.get_ticks_msec() - start < timeout * 1000.0:
		await get_tree().physics_frame


func _key_triggers(key: Key, action: String) -> bool:
	var event := InputEventKey.new()
	event.physical_keycode = key
	event.pressed = true
	return InputMap.event_is_action(event, action)


func _press_any_key() -> void:
	for pressed in [true, false]:
		var event := InputEventKey.new()
		event.physical_keycode = KEY_SPACE
		event.pressed = pressed
		Input.parse_input_event(event)


func _mouse_triggers(button: MouseButton, action: String) -> bool:
	var event := InputEventMouseButton.new()
	event.button_index = button
	event.pressed = true
	return InputMap.event_is_action(event, action)


func _flat(v: Vector3) -> Vector3:
	return Vector3(v.x, 0.0, v.z)
