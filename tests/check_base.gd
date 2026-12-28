extends Node
## Gemeinsame Hilfen für die Meilenstein-Checks (tests/mX_check.gd):
## Ergebnis-Zeilen, Warten, Screenshots und das Endergebnis mit Exit-Code.

const SCREENSHOT_DIR := "res://docs/screenshots/"
const SCREENSHOT_TIMEOUT_MS := 2000

var _failures := 0
var _script_errors := ErrorCounter.new()
var _frame_drawn := false


## Lädt die Hauptszene im Test-Modus (Maus nicht einfangen, nichts speichern).
## spawner_enabled = false: keine Wellen (der Test platziert Gegner selbst). Den endlosen Strom
## (EndlessSpawner) schaltet nur der M1-Check an.
## invulnerable = true: Der Spieler nimmt keinen Schaden (für Tests ohne Tod).
## favor = true: Gunst des Publikums aktiv (sinkt, füllt sich, Schock bei 0). Standard aus, damit
## lange Tests nicht am Schock enden und kein Geschenk die Schadenswerte verändert.
## leveling = true: Tote Gegner lassen XP-Kugeln fallen (M5). Standard aus, damit keine Kartenwahl
## mitten im Test das Spiel pausiert und keine Karte die Werte verändert.
func load_main(spawner_enabled: bool = true, invulnerable: bool = false, favor: bool = false, leveling: bool = false) -> Node:
	Settings.autotest = true
	Settings.use_defaults() # unabhängig davon, was der Spieler im Pausenmenü eingestellt hat
	var main: Node = load("res://scenes/main.tscn").instantiate()
	add_child(main)
	main.get_node("WaveSpawner").enabled = spawner_enabled
	main.get_node("EndlessSpawner").enabled = false
	main.get_node("BossFight").enabled = false # Endkampf nur in tests/giant_check.tscn
	main.get_node("Player/Health").invulnerable = invulnerable
	main.get_node("Player/Favor").enabled = favor
	main.get_node("XpOrbs").enabled = leveling
	return main


## Zählt Skriptfehler. Ohne das würde ein Check, der mittendrin abbricht, trotzdem "bestanden" melden,
## weil die übersprungenen Prüfungen einfach fehlen (so passiert am 2026-12-28 beim Magier-Check).
class ErrorCounter extends Logger:
	var count := 0

	func _log_error(_function: String, _file: String, _line: int, _code: String, _rationale: String, _editor_notify: bool, error_type: int, _backtraces: Array[ScriptBacktrace]) -> void:
		if error_type == ERROR_TYPE_SCRIPT:
			count += 1


func _init() -> void:
	OS.add_logger(_script_errors)


func _exit_tree() -> void:
	OS.remove_logger(_script_errors)


func finish(check_name: String) -> void:
	print("")
	if _script_errors.count > 0:
		_failures += _script_errors.count
		print("  FEHLER  %d Skriptfehler (siehe oben), ein Teil der Prüfungen fehlt" % _script_errors.count)
	if _failures == 0:
		print("%s: BESTANDEN" % check_name)
	else:
		print("%s: FEHLGESCHLAGEN (%d Fehler)" % [check_name, _failures])
	get_tree().quit(1 if _failures > 0 else 0)


func check(label: String, ok: bool, detail: String = "") -> void:
	var line := ("  OK      " if ok else "  FEHLER  ") + label
	if not detail.is_empty():
		line += "  (" + detail + ")"
	print(line)
	if not ok:
		_failures += 1


func is_windowed() -> bool:
	return DisplayServer.get_name() != "headless"


func wait(seconds: float) -> void:
	await get_tree().create_timer(seconds).timeout


func frames(count: int) -> void:
	for i in count:
		await get_tree().process_frame


## Drückt eine Aktion (z. B. "rage" = Taste E) einmal kurz, als Eingabe-Ereignis. Danach selbst
## ein paar Frames warten, bis das Spiel es verarbeitet hat.
func press_action(action: String) -> void:
	var event := InputEventAction.new()
	event.action = action
	event.pressed = true
	Input.parse_input_event(event)
	var release := InputEventAction.new()
	release.action = action
	release.pressed = false
	Input.parse_input_event(release)


## Misst die Bildrate über "seconds" Sekunden.
func measure_fps(seconds: float) -> float:
	var count := 0
	var start := Time.get_ticks_msec()
	while Time.get_ticks_msec() - start < seconds * 1000.0:
		await get_tree().process_frame
		count += 1
	return count * 1000.0 / float(Time.get_ticks_msec() - start)


## Speichert das aktuelle Bild nach docs/screenshots/.
## Wartet auf ein frisch gezeichnetes Bild, aber höchstens 2 s. Ist das Fenster minimiert
## oder verdeckt, zeichnet Godot nichts, und ohne diese Grenze würde der Test ewig warten.
func save_screenshot(file_name: String) -> void:
	_frame_drawn = false
	RenderingServer.frame_post_draw.connect(_on_frame_drawn, CONNECT_ONE_SHOT)
	var start := Time.get_ticks_msec()
	while not _frame_drawn and Time.get_ticks_msec() - start < SCREENSHOT_TIMEOUT_MS:
		await get_tree().process_frame
	if not _frame_drawn:
		RenderingServer.frame_post_draw.disconnect(_on_frame_drawn)
		check("Screenshot " + file_name, false, "Fenster hat kein Bild gezeichnet (minimiert oder verdeckt?)")
		return
	var image := get_viewport().get_texture().get_image()
	var error := image.save_png(ProjectSettings.globalize_path(SCREENSHOT_DIR + file_name))
	check("Screenshot gespeichert: " + file_name, error == OK)


func _on_frame_drawn() -> void:
	_frame_drawn = true
