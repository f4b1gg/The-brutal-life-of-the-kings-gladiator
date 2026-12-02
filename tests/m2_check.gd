extends "res://tests/check_base.gd"
## Automatischer Check für Meilenstein M2 (KONZEPT §10): Schwert mit sichtbaren Händen,
## Ausdauer, HP, Tod und Neustart.
## Abnahme: Ausdauer leer → Cleave und Wurf gesperrt, Tap geht immer.
## Seit Fabis zweitem M2-Test: Rekruten sterben nicht mehr an einem Treffer, sondern an
## 3 Taps oder an der Kombo voller Cleave + Rückweg. Ein Wurf tötet einen Magier (Einschlag + Rückweg).
##
## Start mit der Konsolen-Version von Godot (im Projektordner):
##   nur Logik, ohne Fenster:  <Godot>_console.exe --headless --path . res://tests/m2_check.tscn
##   mit Fenster und Bildern:  <Godot>_console.exe --path . res://tests/m2_check.tscn

var RECRUIT_HP := Balance.get_float("enemies.recruit.hp")
var MAGE_HP := Balance.get_float("enemies.mage.hp")
var TAP := Balance.get_float("sword.tap.damage")
var FIST := Balance.get_float("sword.fist.damage")
var CLEAVE_MAX := Balance.get_float("sword.cleave.damage_max")
var IMPACT := Balance.get_float("sword.throw.impact_damage")
var RETURN_DAMAGE := Balance.get_float("sword.throw.return_damage")

var _main: Node
var _manager: EnemyManager
var _player: Player
var _sword: Sword
var _stamina: Stamina
var _health: Health
var _rig: CameraRig
var _thrown: ThrownSword
var _death_screen: Node


func _ready() -> void:
	_main = load_main(false) # kein Gegnerstrom: Der Test stellt Gegner selbst hin
	_manager = _main.get_node("EnemyManager")
	_player = _main.get_node("Player")
	_sword = _player.sword
	_stamina = _player.stamina
	_health = _player.health
	_rig = _player.camera_rig
	_thrown = _main.get_node("ThrownSword")
	_death_screen = _main.get_node("DeathScreen")
	await _run()
	finish("M2-CHECK")


func _run() -> void:
	await wait(0.3)
	print("--- Start ---")
	check("Volle HP (%.0f)" % _health.maximum, is_equal_approx(_health.current, _health.maximum))
	check("Volle Ausdauer (%.0f)" % _stamina.maximum, is_equal_approx(_stamina.current, _stamina.maximum))
	check("Schwert in der Hand", _sword.get_state() == Sword.State.READY and _sword.get_node("Pivot/Sword").visible)
	check("Linke Maustaste -> attack", _mouse_triggers(MOUSE_BUTTON_LEFT, "attack"))
	check("Rechte Maustaste -> throw", _mouse_triggers(MOUSE_BUTTON_RIGHT, "throw"))

	print("--- Tap-Schlag ---")
	await _reset_scene()
	# 1,1 m: Nach dem Rückstoß (0,5 m) steht er noch in Tap-Reichweite (1,8 m).
	var id := _spawn_polar(1.1, 0.0)
	var start_distance := _distance_to(id)
	await _click()
	await wait(0.5)
	check("Tap trifft: %.0f → %.0f HP" % [RECRUIT_HP, RECRUIT_HP - TAP], is_equal_approx(_hp_of(id), RECRUIT_HP - TAP), "%.1f HP" % _hp_of(id))
	check("Tap stößt ca. 0,5 m zurück", absf(_distance_to(id) - start_distance - 0.5) < 0.1, "%.2f m" % (_distance_to(id) - start_distance))
	check("Tap kostet keine Ausdauer", _stamina.current >= _stamina.maximum - 0.01)
	# Der Rekrut darf wieder herankommen (Rückstoß 0,5 m pro Tap, Reichweite 1,8 m).
	_manager.frozen = false
	var taps_needed := ceili(RECRUIT_HP / TAP)
	for k in taps_needed - 1:
		check("Nach %d Tap(s) lebt er noch" % (k + 1), _hp_of(id) > 0.0, "%.1f HP" % _hp_of(id))
		await wait(0.3)
		await _click()
		await wait(0.4)
	check("%d Taps töten den Rekruten (nicht schon einer)" % taps_needed, taps_needed >= 2 and _hp_of(id) < 0.0, "%.1f HP" % _hp_of(id))
	_manager.frozen = true

	print("--- Schnelles Klicken ---")
	await _reset_scene()
	id = _spawn_polar(1.1, 0.0)
	await _click()
	await wait(0.05)
	await _click() # zweiter Klick, während der erste Schlag noch läuft
	await wait(0.2)
	check("Zweiter Klick wartet, bis der erste Schlag fertig ist", is_equal_approx(_hp_of(id), RECRUIT_HP - TAP), "%.1f HP" % _hp_of(id))
	await wait(0.5)
	check("… und wird dann ausgeführt (Klick wird gemerkt)", is_equal_approx(_hp_of(id), RECRUIT_HP - 2.0 * TAP), "%.1f HP" % _hp_of(id))

	print("--- Tap trifft nur vorne und in Reichweite ---")
	await _reset_scene()
	var too_far := _spawn_polar(3.0, 0.0)
	var behind := _spawn_polar(1.4, 180.0)
	await _click()
	await wait(0.4)
	check("3 m entfernt: kein Treffer (Reichweite 1,8 m)", is_equal_approx(_hp_of(too_far), RECRUIT_HP))
	check("Hinter dem Spieler: kein Treffer", is_equal_approx(_hp_of(behind), RECRUIT_HP))

	print("--- Cleave voll aufgeladen ---")
	await _reset_scene()
	var front := _spawn_polar(2.0, 0.0)
	var left := _spawn_polar(3.5, 45.0)
	var right := _spawn_polar(4.2, -60.0)
	var back := _spawn_polar(2.0, 180.0)
	var outside := _spawn_polar(5.5, 0.0)
	Input.action_press("attack")
	await wait(1.0)
	check("Klinge glüht, wenn der Cleave bereit ist", _blade_glow() > 0.0, "Leuchtkraft %.2f" % _blade_glow())
	await wait(0.25)
	Input.action_release("attack")
	await wait(0.3)
	var after_cleave := RECRUIT_HP - CLEAVE_MAX
	check("Voller Cleave trifft alle im Bogen vorne bis 4,5 m (%.0f Schaden)" % CLEAVE_MAX, is_equal_approx(_hp_of(front), after_cleave) and is_equal_approx(_hp_of(left), after_cleave) and is_equal_approx(_hp_of(right), after_cleave), "%.1f / %.1f / %.1f HP" % [_hp_of(front), _hp_of(left), _hp_of(right)])
	check("… aber tötet nicht (Gegner nicht mit einem Treffer tot)", _hp_of(front) > 0.0)
	check("Hinter dem Spieler bleibt stehen", is_equal_approx(_hp_of(back), RECRUIT_HP))
	check("Außerhalb von 4,5 m bleibt stehen", is_equal_approx(_hp_of(outside), RECRUIT_HP))
	check("Cleave kostet 30 Ausdauer", _stamina.current > 69.0 and _stamina.current < 76.0, "%.1f" % _stamina.current)
	check("Klinge glüht nach dem Schlag nicht mehr", is_zero_approx(_blade_glow()))

	print("--- Cleave knapp aufgeladen ---")
	await _reset_scene()
	var near := _spawn_polar(2.8, 0.0)
	var far := _spawn_polar(3.8, 0.0)
	await _hold_attack(0.7)
	await wait(0.3)
	check("Minimaler Cleave (0,7 s) trifft bei 2,8 m", _hp_of(near) > 0.0 and _hp_of(near) < RECRUIT_HP, "%.1f HP" % _hp_of(near))
	check("… aber nicht bei 3,8 m (Radius wächst mit dem Aufladen)", is_equal_approx(_hp_of(far), RECRUIT_HP))

	print("--- Kurz gehalten = Tap ---")
	await _reset_scene()
	id = _spawn_polar(1.4, 0.0)
	await _hold_attack(0.3)
	await wait(0.3)
	check("0,3 s gehalten ist ein Tap (%.0f Schaden)" % TAP, is_equal_approx(_hp_of(id), RECRUIT_HP - TAP))
	check("… und kostet keine Ausdauer", _stamina.current >= _stamina.maximum - 0.01)

	print("--- Ausdauer leer ---")
	await _reset_scene()
	var close := _spawn_polar(1.4, 0.0)
	var mid := _spawn_polar(2.6, 10.0)
	_stamina.current = 10.0
	await _hold_attack(1.25)
	await wait(0.3)
	check("Cleave gesperrt: Gegner bei 2,6 m unverletzt", is_equal_approx(_hp_of(mid), RECRUIT_HP))
	check("Tap geht trotzdem: Gegner bei 1,4 m getroffen", is_equal_approx(_hp_of(close), RECRUIT_HP - TAP))
	check("Keine Ausdauer abgezogen", _stamina.current >= 10.0, "%.1f" % _stamina.current)
	_stamina.current = 10.0
	await _press_throw()
	await wait(0.2)
	check("Wurf gesperrt", _sword.get_state() != Sword.State.THROWN)

	print("--- Wurf ---")
	await _reset_scene()
	var target := _spawn_polar(6.0, 0.0)
	var on_line := _spawn_polar(3.0, 0.0)
	var side := _spawn_polar(1.4, 40.0)
	# Flach zielen: Der Strahl geht über den Kopf des Rekruten bei 3 m (knapp 2 m hoch)
	# und trifft den bei 6 m am Kopf. So wirft man über die Menge.
	_rig.set_pitch(-atan(0.08))
	await _press_throw()
	await wait(0.45)
	check("Wurf trifft den Rekruten bei 6 m (%.0f Schaden)" % IMPACT, is_equal_approx(_hp_of(target), RECRUIT_HP - IMPACT), "%.1f HP" % _hp_of(target))
	check("Flug ignoriert Gegner auf dem Hinweg", is_equal_approx(_hp_of(on_line), RECRUIT_HP))
	check("Wurf kostet 20 Ausdauer", _stamina.current > 79.0 and _stamina.current < 86.0, "%.1f" % _stamina.current)
	check("Schwert steckt in der Welt, Hand ist leer", _sword.get_state() == Sword.State.THROWN and _thrown.visible and not _sword.get_node("Pivot/Sword").visible)
	var stuck_distance := _flat(_thrown.global_position - _player.global_position).length()
	check("Schwert steckt beim Ziel", absf(stuck_distance - 5.7) < 1.0, "%.1f m" % stuck_distance)
	await _click()
	await wait(0.2)
	check("Faustschlag ohne Schwert: %.0f Schaden" % FIST, is_equal_approx(_hp_of(side), RECRUIT_HP - FIST), "%.1f HP" % _hp_of(side))
	await wait(1.0)
	check("Schwert ist zurück in der Hand", _sword.get_state() == Sword.State.READY and _sword.get_node("Pivot/Sword").visible and not _thrown.visible)
	check("Rückweg trifft Gegner auf der Linie (%.0f Schaden)" % RETURN_DAMAGE, is_equal_approx(_hp_of(on_line), RECRUIT_HP - RETURN_DAMAGE), "%.1f HP" % _hp_of(on_line))
	await _press_throw()
	await wait(0.2)
	check("Wurf hat Abklingzeit (4 s)", _sword.get_state() != Sword.State.THROWN, "noch %.1f s" % _sword.get_throw_cooldown())
	while _sword.get_throw_cooldown() > 0.0:
		await get_tree().physics_frame
	await _press_throw()
	await wait(0.2)
	check("Nach der Abklingzeit geht der Wurf wieder", _sword.get_state() == Sword.State.THROWN)

	print("--- Kombos: Gegner sterben nicht an einem Treffer ---")
	await _reset_scene()
	var mage := _spawn_polar(8.0, 0.0, EnemyManager.Type.MAGE)
	_rig.set_pitch(-atan(1.0 / 8.0)) # auf den Bauch des Magiers in 8 m
	await _press_throw()
	await wait(0.4)
	check("Wurf-Einschlag allein lässt den Magier leben (%.0f von %.0f HP)" % [MAGE_HP - IMPACT, MAGE_HP], is_equal_approx(_hp_of(mage), MAGE_HP - IMPACT), "%.1f HP" % _hp_of(mage))
	await wait(1.6)
	check("Einschlag + Rückweg töten den Magier (ein Wurf pro Magier)", _hp_of(mage) < 0.0, "%.1f HP" % _hp_of(mage))
	await _reset_scene()
	var victim := _spawn_polar(2.0, 0.0)
	Input.action_press("attack")
	await wait(1.25)
	Input.action_release("attack")
	await wait(0.5)
	check("Voller Cleave: Rekrut überlebt (%.0f HP übrig)" % (RECRUIT_HP - CLEAVE_MAX), is_equal_approx(_hp_of(victim), RECRUIT_HP - CLEAVE_MAX), "%.1f HP" % _hp_of(victim))
	# Flach in die Mauer (20 m) werfen: Der Hinflug geht über seinen Kopf, der Rückweg durch ihn durch.
	while _sword.get_state() != Sword.State.READY:
		await get_tree().physics_frame
	_rig.set_pitch(-atan(1.2 / 20.0))
	await _press_throw()
	await wait(0.6)
	check("Wurf in die Mauer, Hinflug fliegt über ihn hinweg", _sword.get_state() == Sword.State.THROWN and is_equal_approx(_hp_of(victim), RECRUIT_HP - CLEAVE_MAX), "%.1f HP" % _hp_of(victim))
	while _sword.get_state() == Sword.State.THROWN:
		await get_tree().physics_frame
	check("Voller Cleave + Rückweg töten den Rekruten", _hp_of(victim) < 0.0, "%.1f HP" % _hp_of(victim))

	print("--- Wurf ohne Reichweitengrenze ---")
	await _reset_scene()
	# 5° nach oben: Der Strahl trifft die Mauer 20 m geradeaus in knapp 4 m Höhe (Mauer 5 m hoch).
	_rig.set_pitch(deg_to_rad(5.0))
	var aim := _rig.get_aim_ray()
	var wall_point: Vector3 = aim["origin"] + aim["direction"] * (20.0 / cos(deg_to_rad(5.0)))
	await _press_throw()
	await wait(0.8)
	var tip := _thrown.get_tip_position()
	check("Fliegt geradeaus bis zur Mauer (20 m) und steckt dort", _thrown.visible and _flat(tip).length() > 19.5, "Spitze bei %.1f m" % _flat(tip).length())
	check("… genau an der Stelle unter dem Fadenkreuz (auch nach oben)", tip.distance_to(wall_point) < 0.6, "%.2f m daneben, Höhe %.1f m" % [tip.distance_to(wall_point), tip.y])
	await wait(1.2)
	check("Kommt von der Mauer zurück in die Hand", _sword.get_state() == Sword.State.READY)

	print("--- Wurf über die Mauer ---")
	await _reset_scene()
	_rig.set_pitch(deg_to_rad(20.0))
	await _press_throw()
	var highest := 0.0
	var start_ms := Time.get_ticks_msec()
	while _sword.get_state() == Sword.State.THROWN and Time.get_ticks_msec() - start_ms < 3000:
		highest = maxf(highest, _thrown.global_position.y)
		await get_tree().physics_frame
	var back_after := (Time.get_ticks_msec() - start_ms) / 1000.0
	check("Fliegt nach oben über die Mauer (5 m)", highest > 5.0, "höchster Punkt %.1f m" % highest)
	check("Bleibt nicht stecken, kommt sofort zurück", back_after < 1.5, "%.2f s" % back_after)

	print("--- Wurf auf einen laufenden Gegner ---")
	await _reset_scene()
	_manager.frozen = false
	var runner := _spawn_polar(16.0, 0.0)
	_rig.set_pitch(-atan(1.2 / 16.0)) # auf den Bauch des Rekruten in 16 m
	var runner_start := _distance_to(runner)
	await _press_throw()
	await wait(0.6)
	_manager.frozen = true
	check("Schwert fliegt ihm nach und trifft trotzdem (%.0f Schaden)" % IMPACT, is_equal_approx(_hp_of(runner), RECRUIT_HP - IMPACT), "%.1f HP" % _hp_of(runner))
	var landed := _flat(_thrown.global_position - _player.global_position).length()
	check("… und steckt dort, wo er inzwischen war (nicht beim alten Zielpunkt)", landed < runner_start - 1.0, "%.1f m statt %.1f m" % [landed, runner_start])

	print("--- HP-Leiste über dem Kopf ---")
	await _reset_scene()
	id = _spawn_polar(1.1, 0.0)
	var bar := _bar_of(id)
	check("Ungetroffener Gegner: keine HP-Leiste", not bar["visible"])
	await _click()
	await wait(0.3)
	bar = _bar_of(id)
	check("Nach dem Treffer: HP-Leiste sichtbar", bar["visible"])
	check("Rot zeigt die restlichen HP (%.0f von %.0f)" % [RECRUIT_HP - TAP, RECRUIT_HP], is_equal_approx(bar["health"], (RECRUIT_HP - TAP) / RECRUIT_HP), "%.2f" % bar["health"])
	check("Weißer Streifen zeigt den Schaden (bis %.0f von %.0f)" % [RECRUIT_HP, RECRUIT_HP], is_equal_approx(bar["ghost"], 1.0), "%.2f" % bar["ghost"])
	await wait(1.8)
	bar = _bar_of(id)
	check("Weißer Streifen schrumpft nach ca. 1 s weg", is_equal_approx(bar["ghost"], bar["health"]), "%.2f / %.2f" % [bar["ghost"], bar["health"]])
	# Fabis Test: Ein zweiter Treffer darf nur das neue Stück weiß zeigen, nicht bis zum vollen Balken.
	var before_second: float = bar["health"]
	_manager.hit(PackedInt32Array([_manager.index_of_id(id)]), RETURN_DAMAGE, 0.0, PackedVector2Array([Vector2.ZERO]))
	await frames(2)
	bar = _bar_of(id)
	check("Zweiter Treffer: Weiß reicht nur bis zum alten HP-Stand, nicht bis voll", is_equal_approx(bar["ghost"], before_second) and bar["ghost"] < 0.99, "Weiß bis %.2f, Rot %.2f" % [bar["ghost"], bar["health"]])
	check("… und Rot zeigt die neuen HP", is_equal_approx(bar["health"], (RECRUIT_HP - TAP - RETURN_DAMAGE) / RECRUIT_HP), "%.2f" % bar["health"])

	print("--- Anzeigen am Fadenkreuz ---")
	await _reset_scene()
	var indicator: Node = _main.get_node("HUD/CombatIndicator")
	Input.action_press("attack")
	await wait(0.3)
	var shown: Dictionary = indicator.get_state()
	check("Halten: Lade-Ring erscheint", shown["charge_visible"] and not shown["charge_ready"])
	await wait(0.4)
	shown = indicator.get_state()
	check("Ab 0,6 s: Ring meldet bereit und blinkt", shown["charge_ready"] and shown["flashing"])
	await wait(0.6)
	shown = indicator.get_state()
	check("Ab 1,2 s: Ring meldet volle Ladung", shown["charge_full"])
	Input.action_release("attack")
	await wait(0.6)
	check("Nach dem Schlag: kein Ring mehr", not indicator.get_state()["charge_visible"])
	_stamina.current = 10.0
	Input.action_press("attack")
	await wait(0.8)
	shown = indicator.get_state()
	check("Zu wenig Ausdauer: Ring meldet nie bereit", shown["charge_visible"] and not shown["charge_ready"])
	Input.action_release("attack")
	await wait(0.5)
	await _reset_scene()
	_rig.set_pitch(deg_to_rad(-25.0))
	check("Wurf bereit: kein Abklingzeit-Bogen", not indicator.get_state()["throw_visible"])
	await _press_throw()
	await wait(0.3)
	check("Nach dem Wurf: Abklingzeit-Bogen sichtbar", indicator.get_state()["throw_visible"])
	while _sword.get_throw_cooldown() > 0.0:
		await get_tree().physics_frame
	await frames(2)
	check("Abklingzeit vorbei: Bogen blinkt", indicator.get_state()["flashing"])
	await wait(0.4)
	check("… und verschwindet dann", not indicator.get_state()["throw_visible"])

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

	print("--- Kontaktschaden, Tod und Neustart ---")
	await _reset_scene()
	for angle in [0.0, 60.0, 120.0, 180.0, 240.0, 300.0]:
		_spawn_polar(0.95, angle)
	await wait(1.1)
	check("Höchstens 4 Rekruten treffen gleichzeitig: 100 → 68", is_equal_approx(_health.current, 68.0), "%.0f HP" % _health.current)
	await wait(3.5)
	check("HP 0 → Todesbildschirm", _death_screen.is_open(), "%.0f HP" % _health.current)
	check("Spiel steht still", get_tree().paused)
	await wait(0.6)
	var restart_start := Time.get_ticks_msec()
	_press_any_key()
	await frames(3)
	var restart_ms := Time.get_ticks_msec() - restart_start
	check("Taste startet neuen Run in unter 3 s", not _death_screen.is_open() and not get_tree().paused, "%d ms" % restart_ms)
	check("Neuer Run: volle HP und Ausdauer", is_equal_approx(_health.current, _health.maximum) and is_equal_approx(_stamina.current, _stamina.maximum))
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
		_manager.hit(PackedInt32Array([_manager.index_of_id(shown_ids[k])]), TAP, 0.0, PackedVector2Array([Vector2.ZERO]))
	await wait(0.3)
	await save_screenshot(date + "_m2_schwert.png")
	Input.action_press("attack")
	await wait(1.1)
	await save_screenshot(date + "_m2_cleave-aufladen.png")
	Input.action_release("attack")
	await wait(0.6)
	_rig.set_pitch(deg_to_rad(-25.0))
	await _press_throw()
	await wait(0.6)
	await save_screenshot(date + "_m2_wurf.png")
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


func _press_throw() -> void:
	Input.action_press("throw")
	await get_tree().physics_frame
	await get_tree().physics_frame
	Input.action_release("throw")
	await get_tree().physics_frame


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
