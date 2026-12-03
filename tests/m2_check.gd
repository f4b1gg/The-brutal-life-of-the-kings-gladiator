extends "res://tests/check_base.gd"
## Automatischer Check für Meilenstein M2 (KONZEPT §10): Schwert mit sichtbaren Händen,
## Ausdauer, HP, Tod und Neustart.
## Abnahme: Ausdauer leer → Cleave und Stoß gesperrt, Tap geht immer.
## Seit Fabis zweitem M2-Test: Rekruten sterben nicht mehr an einem Treffer (3 Taps, oder voller
## Cleave + Stoß). Der Wurf ist raus, RMB ist jetzt der Stoß-Dash: hält am ersten Gegner an und trifft
## nur ihn, voll aufgeladen tötet er einen Magier. Tote Gegner kippen um, ein Kill-Zähler zählt mit,
## der Tap trifft mit der Schneide. Seit M3 greifen Rekruten mit Ausholen an (Details: m3_check).
##
## Start mit der Konsolen-Version von Godot (im Projektordner):
##   nur Logik, ohne Fenster:  <Godot>_console.exe --headless --path . res://tests/m2_check.tscn
##   mit Fenster und Bildern:  <Godot>_console.exe --path . res://tests/m2_check.tscn

var RECRUIT_HP := Balance.get_float("enemies.recruit.hp")
var MAGE_HP := Balance.get_float("enemies.mage.hp")
var TAP := Balance.get_float("sword.tap.damage")
var CLEAVE_MAX := Balance.get_float("sword.cleave.damage_max")
var THRUST_MIN := Balance.get_float("sword.thrust.damage_min")
var THRUST_MAX := Balance.get_float("sword.thrust.damage_max")
var DASH_MIN := Balance.get_float("sword.thrust.distance_min")
var DASH_MAX := Balance.get_float("sword.thrust.distance_max")
var THRUST_FULL := Balance.get_float("sword.thrust.full_hold")
var THRUST_COST := Balance.get_float("sword.thrust.stamina_cost")
const SECOND_HIT := 15.0

var _main: Node
var _manager: EnemyManager
var _player: Player
var _sword: Sword
var _stamina: Stamina
var _health: Health
var _rig: CameraRig
var _death_screen: Node


func _ready() -> void:
	_main = load_main(false) # kein Gegnerstrom: Der Test stellt Gegner selbst hin
	_manager = _main.get_node("EnemyManager")
	_player = _main.get_node("Player")
	_sword = _player.sword
	_stamina = _player.stamina
	_health = _player.health
	_rig = _player.camera_rig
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
	check("Rechte Maustaste -> thrust", _mouse_triggers(MOUSE_BUTTON_RIGHT, "thrust"))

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

	print("--- Tap trifft mit der Schneide, nicht mit der flachen Seite ---")
	await _reset_scene()
	var tap_blade := _sword.get_node("Pivot/Sword/Blade") as Node3D
	Input.action_press("attack")
	await get_tree().physics_frame
	Input.action_release("attack")
	# Den Schwung kurz vor dem Treffer (0,15 s nach dem Auslösen) vermessen.
	await wait(0.09)
	var blade_before := tap_blade.global_position
	await wait(0.04)
	var swing := (tap_blade.global_position - blade_before).normalized()
	var flat_side := tap_blade.global_basis.z.normalized() # Die Klinge ist in z ganz dünn: z zeigt aus der flachen Seite
	check("Tap: Klinge bewegt sich mit der Schneide voran", absf(swing.dot(flat_side)) < 0.5, "Anteil flache Seite %.2f (0 = Schneide, 1 = flach)" % absf(swing.dot(flat_side)))
	await wait(0.4)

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
	var before_blocked := _flat(_player.global_position)
	await _press_thrust()
	await wait(0.3)
	check("Stoß gesperrt (kein Dash)", _flat(_player.global_position).distance_to(before_blocked) < 0.05 and _sword.get_state() != Sword.State.THRUSTING)

	print("--- Stoß getippt ---")
	await _reset_scene()
	var start := _flat(_player.global_position)
	await _press_thrust()
	await wait(0.5)
	var moved := _flat(_player.global_position).distance_to(start)
	check("Getippter Stoß: Dash %.1f m nach vorne" % DASH_MIN, absf(moved - DASH_MIN) < 0.3, "%.2f m" % moved)
	check("… in Blickrichtung", _flat(_player.global_position - Vector3(start.x, 0.0, start.z)).normalized().dot(_rig.get_view_forward()) > 0.99)
	check("Stoß kostet %.0f Ausdauer" % THRUST_COST, _stamina.current > 100.0 - THRUST_COST - 1.0 and _stamina.current < 100.0 - THRUST_COST + 6.0, "%.1f" % _stamina.current)
	check("Danach wieder bereit", _sword.get_state() == Sword.State.READY)
	# Keine Abklingzeit (Fabi): Stöße gehen direkt hintereinander, solange die Ausdauer reicht.
	start = _flat(_player.global_position)
	for k in 2:
		await _press_thrust()
		await wait(0.4)
	moved = _flat(_player.global_position).distance_to(start)
	check("Keine Abklingzeit: 2 Stöße direkt hintereinander = %.1f m" % (2.0 * DASH_MIN), absf(moved - 2.0 * DASH_MIN) < 0.5, "%.2f m" % moved)

	print("--- Stoß voll aufgeladen ---")
	await _reset_scene()
	start = _flat(_player.global_position)
	Input.action_press("thrust")
	await wait(THRUST_FULL * 0.5)
	check("Beim Aufladen bewegt sich der Spieler noch nicht", _flat(_player.global_position).distance_to(start) < 0.05)
	check("Klinge glüht beim Aufladen", _blade_glow() > 0.0)
	await wait(THRUST_FULL * 0.5 + 0.1)
	Input.action_release("thrust")
	await wait(0.6)
	moved = _flat(_player.global_position).distance_to(start)
	check("Voll aufgeladen: Dash %.1f m" % DASH_MAX, absf(moved - DASH_MAX) < 0.4, "%.2f m" % moved)

	print("--- Stoß hält am ersten Gegner an und trifft nur ihn ---")
	await _reset_scene()
	var first := _spawn_polar(4.0, 0.0)
	var behind_first := _spawn_polar(5.5, 0.0)
	start = _flat(_player.global_position)
	await _hold_thrust(THRUST_FULL + 0.1)
	await wait(0.6)
	moved = _flat(_player.global_position).distance_to(start)
	check("Erster Gegner getroffen (%.0f Schaden, Rekrut überlebt)" % THRUST_MAX, is_equal_approx(_hp_of(first), RECRUIT_HP - THRUST_MAX), "%.1f HP" % _hp_of(first))
	check("Gegner dahinter unverletzt (kein Durchstoßen)", is_equal_approx(_hp_of(behind_first), RECRUIT_HP))
	check("Dash hält vor ihm an statt %.1f m weit" % DASH_MAX, moved > 2.0 and moved < 4.0, "%.2f m" % moved)

	print("--- Voller Stoß tötet einen Magier, getippter macht wenig Schaden ---")
	await _reset_scene()
	var mage := _spawn_polar(5.0, 0.0, EnemyManager.Type.MAGE)
	await _hold_thrust(THRUST_FULL + 0.1)
	await wait(0.5)
	check("Voll aufgeladener Stoß tötet den Magier (%.0f ≥ %.0f HP)" % [THRUST_MAX, MAGE_HP], _hp_of(mage) < 0.0, "%.1f HP" % _hp_of(mage))
	await _reset_scene()
	var near_one := _spawn_polar(2.0, 0.0)
	await _press_thrust()
	await wait(0.4)
	check("Getippter Stoß: %.0f Schaden" % THRUST_MIN, is_equal_approx(_hp_of(near_one), RECRUIT_HP - THRUST_MIN), "%.1f HP" % _hp_of(near_one))

	print("--- Kombo: voller Cleave, dann Stoß ---")
	await _reset_scene()
	var victim := _spawn_polar(2.0, 0.0)
	Input.action_press("attack")
	await wait(1.25)
	Input.action_release("attack")
	await wait(0.15)
	check("Voller Cleave: Rekrut überlebt (%.0f HP übrig)" % (RECRUIT_HP - CLEAVE_MAX), is_equal_approx(_hp_of(victim), RECRUIT_HP - CLEAVE_MAX), "%.1f HP" % _hp_of(victim))
	# RMB noch während des Cleaves drücken und halten: wird gemerkt und danach aufgeladen.
	Input.action_press("thrust")
	await wait(0.4 + THRUST_FULL)
	Input.action_release("thrust")
	await wait(0.6)
	check("RMB während des Cleaves wird gemerkt, voller Stoß trifft danach (%.0f HP übrig)" % (RECRUIT_HP - CLEAVE_MAX - THRUST_MAX), is_equal_approx(_hp_of(victim), RECRUIT_HP - CLEAVE_MAX - THRUST_MAX), "%.1f HP" % _hp_of(victim))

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
	_manager.hit(PackedInt32Array([_manager.index_of_id(id)]), SECOND_HIT, 0.0, PackedVector2Array([Vector2.ZERO]))
	await frames(2)
	bar = _bar_of(id)
	check("Zweiter Treffer: Weiß reicht nur bis zum alten HP-Stand, nicht bis voll", is_equal_approx(bar["ghost"], before_second) and bar["ghost"] < 0.99, "Weiß bis %.2f, Rot %.2f" % [bar["ghost"], bar["health"]])
	check("… und Rot zeigt die neuen HP", is_equal_approx(bar["health"], (RECRUIT_HP - TAP - SECOND_HIT) / RECRUIT_HP), "%.2f" % bar["health"])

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
	check("Stoß bereit: kein Bogen", not indicator.get_state()["thrust_visible"])
	Input.action_press("thrust")
	await wait(0.4)
	check("RMB halten: Bogen rechts lädt auf", indicator.get_state()["thrust_charging"])
	await wait(THRUST_FULL - 0.4 + 0.1)
	check("Voll aufgeladen: Bogen meldet voll und blinkt", indicator.get_state()["thrust_full"] and indicator.get_state()["flashing"])
	Input.action_release("thrust")
	await wait(0.6)
	await wait(0.3)
	check("Nach dem Stoß: Bogen weg (keine Abklingzeit)", not indicator.get_state()["thrust_visible"])
	_stamina.current = 5.0
	await frames(2)
	check("Zu wenig Ausdauer: Bogen sichtbar (rot)", indicator.get_state()["thrust_visible"])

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
	var hit_damage := Balance.get_float("enemies.recruit.damage") * Settings.phase_float("enemy_damage")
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
	Input.action_press("thrust")
	await wait(THRUST_FULL + 0.1)
	await save_screenshot(date + "_m2_stoss-aufladen.png")
	Input.action_release("thrust")
	await wait(0.07)
	await save_screenshot(date + "_m2_stoss.png")
	await wait(0.8)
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


func _hold_thrust(seconds: float) -> void:
	Input.action_press("thrust")
	await wait(seconds)
	Input.action_release("thrust")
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
