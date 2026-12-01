extends "res://tests/check_base.gd"
## Automatischer Check für Meilenstein M2 (KONZEPT §10): Schwert mit sichtbaren Händen,
## Ausdauer, HP, Tod und Neustart.
## Abnahme: Jeder Angriff tötet Rekruten. Ausdauer leer → Cleave und Wurf gesperrt, Tap geht immer.
##
## Start mit der Konsolen-Version von Godot (im Projektordner):
##   nur Logik, ohne Fenster:  <Godot>_console.exe --headless --path . res://tests/m2_check.tscn
##   mit Fenster und Bildern:  <Godot>_console.exe --path . res://tests/m2_check.tscn

const RECRUIT_HP := 20.0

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
	check("Tap trifft: 20 → 8 HP", is_equal_approx(_hp_of(id), RECRUIT_HP - 12.0), "%.1f HP" % _hp_of(id))
	check("Tap stößt ca. 0,5 m zurück", absf(_distance_to(id) - start_distance - 0.5) < 0.1, "%.2f m" % (_distance_to(id) - start_distance))
	check("Tap kostet keine Ausdauer", _stamina.current >= _stamina.maximum - 0.01)
	await _click()
	await wait(0.5)
	check("Zweiter Tap tötet den Rekruten", _hp_of(id) < 0.0)

	print("--- Schnelles Klicken ---")
	await _reset_scene()
	id = _spawn_polar(1.1, 0.0)
	await _click()
	await wait(0.05)
	await _click() # zweiter Klick, während der erste Schlag noch läuft
	await wait(0.2)
	check("Zweiter Klick wartet, bis der erste Schlag fertig ist", is_equal_approx(_hp_of(id), RECRUIT_HP - 12.0), "%.1f HP" % _hp_of(id))
	await wait(0.5)
	check("… und wird dann ausgeführt (Klick wird gemerkt)", _hp_of(id) < 0.0)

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
	check("Cleave tötet alle im Bogen vorne bis 4,5 m", _hp_of(front) < 0.0 and _hp_of(left) < 0.0 and _hp_of(right) < 0.0)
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
	check("Minimaler Cleave (0,7 s) tötet bei 2,8 m", _hp_of(near) < 0.0)
	check("… aber nicht bei 3,8 m (Radius wächst mit dem Aufladen)", is_equal_approx(_hp_of(far), RECRUIT_HP))

	print("--- Kurz gehalten = Tap ---")
	await _reset_scene()
	id = _spawn_polar(1.4, 0.0)
	await _hold_attack(0.3)
	await wait(0.3)
	check("0,3 s gehalten ist ein Tap (12 Schaden)", is_equal_approx(_hp_of(id), RECRUIT_HP - 12.0))
	check("… und kostet keine Ausdauer", _stamina.current >= _stamina.maximum - 0.01)

	print("--- Ausdauer leer ---")
	await _reset_scene()
	var close := _spawn_polar(1.4, 0.0)
	var mid := _spawn_polar(2.6, 10.0)
	_stamina.current = 10.0
	await _hold_attack(1.25)
	await wait(0.3)
	check("Cleave gesperrt: Gegner bei 2,6 m unverletzt", is_equal_approx(_hp_of(mid), RECRUIT_HP))
	check("Tap geht trotzdem: Gegner bei 1,4 m getroffen", is_equal_approx(_hp_of(close), RECRUIT_HP - 12.0))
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
	check("Wurf tötet den Rekruten bei 6 m (40 Schaden)", _hp_of(target) < 0.0)
	check("Flug ignoriert Gegner auf dem Hinweg", is_equal_approx(_hp_of(on_line), RECRUIT_HP))
	check("Wurf kostet 20 Ausdauer", _stamina.current > 79.0 and _stamina.current < 86.0, "%.1f" % _stamina.current)
	check("Schwert steckt in der Welt, Hand ist leer", _sword.get_state() == Sword.State.THROWN and _thrown.visible and not _sword.get_node("Pivot/Sword").visible)
	var stuck_distance := _flat(_thrown.global_position - _player.global_position).length()
	check("Schwert steckt beim Ziel", absf(stuck_distance - 5.7) < 1.0, "%.1f m" % stuck_distance)
	await _click()
	await wait(0.2)
	check("Faustschlag ohne Schwert: 6 Schaden", is_equal_approx(_hp_of(side), RECRUIT_HP - 6.0), "%.1f HP" % _hp_of(side))
	await wait(1.0)
	check("Schwert ist zurück in der Hand", _sword.get_state() == Sword.State.READY and _sword.get_node("Pivot/Sword").visible and not _thrown.visible)
	check("Rückweg trifft Gegner auf der Linie (15 Schaden)", is_equal_approx(_hp_of(on_line), RECRUIT_HP - 15.0), "%.1f HP" % _hp_of(on_line))
	await _press_throw()
	await wait(0.2)
	check("Wurf hat Abklingzeit (4 s)", _sword.get_state() != Sword.State.THROWN, "noch %.1f s" % _sword.get_throw_cooldown())
	while _sword.get_throw_cooldown() > 0.0:
		await get_tree().physics_frame
	await _press_throw()
	await wait(0.2)
	check("Nach der Abklingzeit geht der Wurf wieder", _sword.get_state() == Sword.State.THROWN)

	print("--- Wurf ins Leere ---")
	await _reset_scene()
	_rig.set_pitch(deg_to_rad(10.0)) # leicht nach oben: kein Boden, kein Gegner in 12 m
	await _press_throw()
	await wait(0.45)
	stuck_distance = _flat(_thrown.global_position - _player.global_position).length()
	check("Landet 12 m geradeaus auf dem Boden", absf(stuck_distance - 12.0) < 1.0, "%.1f m" % stuck_distance)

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
	for k in 5:
		_spawn_polar(3.5 + k * 0.8, -20.0 + k * 10.0)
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


## Rekrut "distance" Meter vom Spieler entfernt, "angle_deg" Grad links der Blickrichtung (negativ = rechts).
func _spawn_polar(distance: float, angle_deg: float) -> int:
	var direction := _rig.get_view_forward().rotated(Vector3.UP, deg_to_rad(angle_deg))
	var pos := _player.global_position + direction * distance
	return _manager.spawn(EnemyManager.Type.RECRUIT, Vector3(pos.x, 0.0, pos.z), true)


## HP des Gegners mit dieser id, oder -1, wenn er tot ist.
func _hp_of(id: int) -> float:
	var index := _manager.index_of_id(id)
	return -1.0 if index < 0 else _manager.get_healths()[index]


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
