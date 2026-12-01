extends Node
## Automatischer Check für Meilenstein M0 (KONZEPT §10).
## Prüft: Augenhöhe, Sichtfeld, Tastenbelegung, Laufen (vor/zurück/schräg/seitlich),
## sofortigen Maus-Blick, Blick-Grenzen, Mauer, Pausenmenü mit Reglern.
## Mit Fenster zusätzlich: Bildrate messen und Screenshots nach docs/screenshots/ speichern.
##
## Start mit der Konsolen-Version von Godot (im Projektordner):
##   nur Logik, ohne Fenster:  <Godot>_console.exe --headless --path . res://tests/m0_check.tscn
##   mit Fenster und Bildern:  <Godot>_console.exe --path . res://tests/m0_check.tscn

const SCREENSHOT_DIR := "res://docs/screenshots/"

var _failures := 0


func _ready() -> void:
	Settings.autotest = true
	var main: Node = load("res://scenes/main.tscn").instantiate()
	add_child(main)
	await _run(main)
	print("")
	if _failures == 0:
		print("M0-CHECK: BESTANDEN")
	else:
		print("M0-CHECK: FEHLGESCHLAGEN (%d Fehler)" % _failures)
	get_tree().quit(1 if _failures > 0 else 0)


func _run(main: Node) -> void:
	var player: CharacterBody3D = main.get_node("Player")
	var rig: CameraRig = player.get_node("CameraRig")
	var camera: Camera3D = rig.get_node("Pitch/Camera3D")
	var arena = main.get_node("Arena")
	var pause_menu = main.get_node("PauseMenu")
	await _wait(0.5)

	print("--- Kamera ---")
	var eye := Balance.get_float("camera.eye_height")
	_check("Augenhöhe %.2f m" % eye, absf(camera.global_position.y - eye) < 0.02, "gemessen %.3f m" % camera.global_position.y)
	var head_top := Balance.get_float("enemy_size.head_center_height") + Balance.get_float("enemy_size.head_radius")
	_check("Blick über die Gegner-Köpfe (Kopf oben bei %.2f m)" % head_top, camera.global_position.y > head_top + 0.3, "%.2f m darüber" % (camera.global_position.y - head_top))
	_check("Sichtfeld wird waagerecht gemessen", camera.keep_aspect == Camera3D.KEEP_WIDTH)
	_check("Sichtfeld = Einstellung (%.0f°)" % Settings.fov, is_equal_approx(camera.fov, Settings.fov))
	_check("Ego-Kamera ist aktiv", camera.current)

	print("--- Tasten ---")
	var keys := {"move_forward": KEY_W, "move_left": KEY_A, "move_back": KEY_S, "move_right": KEY_D, "pause": KEY_ESCAPE}
	for action in keys:
		var key: Key = keys[action]
		var event := InputEventKey.new()
		event.physical_keycode = key
		event.pressed = true
		_check("%s -> %s" % [OS.get_keycode_string(key), action], InputMap.event_is_action(event, action))

	print("--- Laufen ---")
	var speed := Balance.get_float("player.walk_speed")
	var back_speed := speed * Balance.get_float("player.backward_speed_factor")
	rig.set_yaw(deg_to_rad(-90.0)) # Blick nach Osten, dort ist Platz
	var forward := rig.get_view_forward()
	var right := forward.cross(Vector3.UP)
	var v: Vector3 = await _walk(player, ["move_forward"], 0.5)
	_check("Vorwärts %.1f m/s" % speed, absf(v.length() - speed) < 0.1, "gemessen %.2f m/s" % v.length())
	_check("Läuft in Blickrichtung", v.normalized().dot(forward) > 0.99)
	_check("Bleibt ohne Taste stehen", _flat(player.velocity).length() < 0.05)
	v = await _walk(player, ["move_back"], 0.5)
	_check("Rückwärts %.1f m/s (80 %%)" % back_speed, absf(v.length() - back_speed) < 0.1, "gemessen %.2f m/s" % v.length())
	_check("Rückwärts läuft entgegen der Blickrichtung", v.normalized().dot(forward) < -0.99)
	v = await _walk(player, ["move_left"], 0.5)
	_check("Links läuft nach links", v.normalized().dot(-right) > 0.99)
	v = await _walk(player, ["move_forward", "move_right"], 0.5)
	_check("Schräg nicht schneller als geradeaus", absf(v.length() - speed) < 0.1, "gemessen %.2f m/s" % v.length())

	print("--- Blick ---")
	var yaw_before := rig.get_yaw()
	var view_before := -camera.global_basis.z
	rig.apply_look(Vector2(100.0, 0.0))
	var expected := 100.0 * Balance.get_float("mouse.degrees_per_pixel") * Settings.mouse_sensitivity
	var turned := rad_to_deg(yaw_before - rig.get_yaw())
	_check("100 Pixel Maus = %.1f° Drehung" % expected, absf(turned - expected) < 0.01, "gedreht %.2f°" % turned)
	var view_after := -camera.global_basis.z
	var camera_turned := rad_to_deg(view_before.angle_to(view_after))
	_check("Kamera dreht im selben Moment mit (keine Verzögerung)", absf(camera_turned - expected) < 0.01, "%.2f°" % camera_turned)
	_check("Maus nach rechts dreht nach rechts", view_after.dot(view_before.cross(Vector3.UP)) > 0.0)
	var pitch_max := Balance.get_float("camera.pitch_max_deg")
	var pitch_min := Balance.get_float("camera.pitch_min_deg")
	rig.apply_look(Vector2(0.0, -100000.0))
	_check("Blick nach oben endet bei %.0f°" % pitch_max, is_equal_approx(rad_to_deg(rig.get_pitch()), pitch_max))
	rig.apply_look(Vector2(0.0, 100000.0))
	_check("Blick nach unten endet bei %.0f°" % pitch_min, is_equal_approx(rad_to_deg(rig.get_pitch()), pitch_min))
	rig.set_pitch(0.0)

	print("--- Mauer ---")
	player.global_position = Vector3.ZERO
	player.reset_physics_interpolation()
	rig.set_yaw(deg_to_rad(-90.0))
	await _walk(player, ["move_forward"], 6.0)
	var pos := player.global_position
	_check("Mauer hält den Spieler in der Arena", arena.is_inside(pos), "Position x=%.2f z=%.2f" % [pos.x, pos.z])
	_check("Spieler kommt bis an die Mauer", pos.x > Balance.get_float("arena.half_length_x") - 2.0, "x=%.2f" % pos.x)
	_check("Kamera bleibt auf dem Spieler", _flat(rig.global_position - pos).length() < 0.05)

	print("--- Pausenmenü ---")
	_press_key(KEY_ESCAPE)
	await _frames(3)
	_check("Esc öffnet das Pausenmenü", pause_menu.visible)
	_check("Esc pausiert das Spiel", get_tree().paused)
	var fov_before := Settings.fov
	var sensitivity_before := Settings.mouse_sensitivity
	var fov_slider: HSlider = pause_menu.get_node("%FovSlider")
	var fov_min := Balance.get_float("camera.fov_min")
	var fov_max := Balance.get_float("camera.fov_max")
	_check("Sichtfeld-Regler %.0f–%.0f°" % [fov_min, fov_max], is_equal_approx(fov_slider.min_value, fov_min) and is_equal_approx(fov_slider.max_value, fov_max))
	fov_slider.value = fov_max
	await _frames(1)
	_check("Sichtfeld-Regler ändert die Kamera sofort", is_equal_approx(camera.fov, fov_max), "Kamera %.1f°" % camera.fov)
	var sensitivity_slider: HSlider = pause_menu.get_node("%SensitivitySlider")
	var sensitivity_max := Balance.get_float("mouse.sensitivity_max")
	_check("Empfindlichkeits-Regler %.2f–%.2f" % [Balance.get_float("mouse.sensitivity_min"), sensitivity_max], is_equal_approx(sensitivity_slider.min_value, Balance.get_float("mouse.sensitivity_min")) and is_equal_approx(sensitivity_slider.max_value, sensitivity_max))
	sensitivity_slider.value = sensitivity_max
	_check("Empfindlichkeits-Regler wirkt", is_equal_approx(Settings.mouse_sensitivity, sensitivity_max))
	var paused_pos := player.global_position
	Input.action_press("move_back")
	await _wait(0.3)
	Input.action_release("move_back")
	_check("Während der Pause bewegt sich nichts", player.global_position.distance_to(paused_pos) < 0.01)
	_press_key(KEY_ESCAPE)
	await _frames(3)
	_check("Esc schließt das Menü und das Spiel läuft weiter", not pause_menu.visible and not get_tree().paused)
	Settings.set_fov(fov_before)
	Settings.set_mouse_sensitivity(sensitivity_before)
	_press_key(KEY_ESCAPE)
	await _frames(3)
	_check("Regler zeigen beim Öffnen die aktuellen Einstellungen", is_equal_approx(fov_slider.value, Settings.fov) and is_equal_approx(sensitivity_slider.value, Settings.mouse_sensitivity), "Regler %.0f° / %.2f" % [fov_slider.value, sensitivity_slider.value])
	_press_key(KEY_ESCAPE)
	await _frames(3)

	if DisplayServer.get_name() == "headless":
		print("(ohne Fenster: Bildrate und Screenshots übersprungen)")
		return

	print("--- Bildrate und Screenshots ---")
	player.global_position = Balance.get_vec3("player.spawn_position")
	player.reset_physics_interpolation()
	rig.set_yaw(deg_to_rad(Balance.get_float("player.spawn_yaw_deg")))
	rig.set_pitch(0.0)
	await _wait(1.0)
	var frames := 0
	var start := Time.get_ticks_msec()
	while Time.get_ticks_msec() - start < 2000:
		await get_tree().process_frame
		frames += 1
	var fps := frames * 1000.0 / float(Time.get_ticks_msec() - start)
	_check("Bildrate mindestens 60 FPS (VSync an)", fps >= 58.0, "%.0f FPS" % fps)
	var date := Time.get_date_string_from_system()
	await _save_screenshot(date + "_m0_ego-blick.png")
	pause_menu.open()
	await _frames(2)
	await _save_screenshot(date + "_m0_pausenmenue.png")
	pause_menu.close()


## Hält Tasten gedrückt, misst danach die Laufgeschwindigkeit (waagerecht) und lässt wieder los.
func _walk(player: CharacterBody3D, actions: Array, seconds: float) -> Vector3:
	for action in actions:
		Input.action_press(action)
	await _wait(seconds)
	var velocity := _flat(player.velocity)
	for action in actions:
		Input.action_release(action)
	await _wait(0.3)
	return velocity


func _press_key(key: Key) -> void:
	for pressed in [true, false]:
		var event := InputEventKey.new()
		event.physical_keycode = key
		event.pressed = pressed
		Input.parse_input_event(event)


func _save_screenshot(file_name: String) -> void:
	await RenderingServer.frame_post_draw
	var image := get_viewport().get_texture().get_image()
	var error := image.save_png(ProjectSettings.globalize_path(SCREENSHOT_DIR + file_name))
	_check("Screenshot gespeichert: " + file_name, error == OK)


func _flat(v: Vector3) -> Vector3:
	return Vector3(v.x, 0.0, v.z)


func _wait(seconds: float) -> void:
	await get_tree().create_timer(seconds).timeout


func _frames(count: int) -> void:
	for i in count:
		await get_tree().process_frame


func _check(label: String, ok: bool, detail: String = "") -> void:
	var line := ("  OK      " if ok else "  FEHLER  ") + label
	if not detail.is_empty():
		line += "  (" + detail + ")"
	print(line)
	if not ok:
		_failures += 1
