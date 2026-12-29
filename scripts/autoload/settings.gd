extends Node
## Spieler-Einstellungen: Sichtfeld und Mausempfindlichkeit.
## Werden in user://settings.cfg gespeichert und beim nächsten Start wieder geladen.
## Startwerte und Grenzen stehen in data/balance.json.
## Dazu die Test-Spielphase (Early/Mid/Late, Knöpfe im Pausenmenü): Sie wird nicht gespeichert,
## jedes Spiel beginnt mit phases.game_start (Checks: phases.default). Werte der Phase über phase_float()/phase_int().
## Seit M4 folgt die Phase im Run der Welle (WaveSpawner, waves.phase_by_wave). Der Knopf im
## Pausenmenü legt fest, mit welcher Phase (und damit ab welcher Welle) ein neuer Run beginnt.
## Seit 2026-12-08 gibt die Phase keinen Spieler-Schaden mehr (der wächst nur über Karten). Den
## Gegner-Schaden regelt die Welle: enemy_damage_factor() (waves.enemy_damage_by_wave).

signal changed
## Eine andere Spielphase wurde gewählt (main.gd startet dann den Run neu).
signal phase_changed

const PATH := "user://settings.cfg"

## Für automatische Tests: Maus nicht einfangen, nicht automatisch pausieren, nichts speichern.
var autotest := false

## Kamerastöße, Zeitlupe, Serien-Boni und Todessturz. Die Checks der alten Meilensteine schalten das
## aus (use_defaults), damit ihre Zeiten und Werte gleich bleiben.
var extras := true

var fov: float
var mouse_sensitivity: float
## Stärke der Kamerastöße (0 = aus, 1 = voll).
var shake := 1.0
## Lautstärke 0..1: alles zusammen und nur die Musik.
var volume := 0.8
## Vollbild (Fabi 2026-12-29). F11 oder Alt+Enter schaltet um, Knopf in den Einstellungen.
var fullscreen := true
var music_volume := 0.8
## Name der aktuellen Spielphase ("early", "mid" oder "late", siehe phases.order).
## Gleich hier gesetzt, damit sie auch gilt, bevor _ready() gelaufen ist. Das Spiel startet mit
## phases.game_start (Fabi 2026-12-09: Endgame testen), die Checks mit phases.default (use_defaults()).
var phase: String = String(Balance.get_value("phases.game_start"))
## Mit dieser Phase beginnt ein neuer Run (zuletzt im Pausenmenü gewählt).
var start_phase: String = String(Balance.get_value("phases.game_start"))
## Waffe des Runs (Fabi 2026-12-08): "schwert", "schild" oder "hammer" (weapons.order in balance.json).
## Wird nicht gespeichert, die Waffenwahl vor jedem Run schlägt die letzte vor.
var weapon: String = String(Balance.get_value("weapons.default"))
## Aktuelle Welle im Run (setzt der WaveSpawner, 0 = noch keine).
var run_wave := 0
## "arena" (Wellen und Riese) oder "endless" (EndlessMode, Knopf im Hauptmenü).
var mode := "arena"
## Setzt der Endlos-Modus: Gegner-Schaden, Anspruch des Publikums, zusätzliche gleichzeitige Angreifer.
var endless_damage := 1.0
var endless_demand := 1.0
var extra_tokens := 0
## So viel mehr halten die Gegner aus (Endlos-Modus, später Stufen). 1 = normal.
var toughness := 1.0
## So viel schneller laufen sie (Endlos-Modus).
var enemy_speed := 1.0
## So lange wirken Betäubungen noch (späte Stufen: kürzer), so viel heilt der Kampf noch, und um diesen
## Faktor kostet jedes Level mehr als das davor (Endlos-Modus).
var stun_time := 1.0
var healing := 1.0
var level_growth := 1.0
## So viele Speerkämpfer dürfen gleichzeitig stürmen.
var spear_limit := 1
## So sehr lassen sich die Gegner von Treffern nicht mehr aufhalten (0 = normal, 1 = laufen einfach weiter).
var grit := 0.0


func _ready() -> void:
	fov = Balance.get_float("camera.fov_default")
	mouse_sensitivity = Balance.get_float("mouse.sensitivity_default")
	_load()
	process_mode = Node.PROCESS_MODE_ALWAYS # F11 geht auch in der Pause


## Für automatische Tests: Startwerte aus balance.json statt der gespeicherten Werte des Spielers.
func use_defaults() -> void:
	fov = Balance.get_float("camera.fov_default")
	mouse_sensitivity = Balance.get_float("mouse.sensitivity_default")
	phase = String(Balance.get_value("phases.default"))
	start_phase = phase
	weapon = String(Balance.get_value("weapons.default"))
	run_wave = 0
	mode = "arena"
	extra_tokens = 0
	toughness = 1.0
	stun_time = 1.0
	healing = 1.0
	level_growth = 1.0
	spear_limit = 1
	grit = 0.0
	enemy_speed = 1.0
	extras = false
	shake = 1.0
	changed.emit()


## Alle Spielphasen in ihrer Reihenfolge (für die Knöpfe im Pausenmenü).
func get_phases() -> Array:
	return Balance.get_array("phases.order")


func set_phase(value: String) -> void:
	if not get_phases().has(value):
		push_error("Unbekannte Spielphase: " + value)
		return
	mode = "arena"
	phase = value
	start_phase = value
	phase_changed.emit()


## Phase im laufenden Run wechseln (die Welle hat gewechselt), ohne den Run neu zu starten.
func set_run_phase(value: String) -> void:
	if not get_phases().has(value):
		push_error("Unbekannte Spielphase: " + value)
		return
	phase = value


## Die Welle im Run hat gewechselt (WaveSpawner).
func set_run_wave(number: int) -> void:
	run_wave = number


## Schaden der Gegner als Faktor: steigt von Welle zu Welle (waves.enemy_damage_by_wave,
## die letzte Zahl gilt für alle weiteren Wellen, vor der ersten Welle die erste).
func enemy_damage_factor() -> float:
	if mode == "endless":
		return endless_damage
	var factors: Array = Balance.get_array("waves.enemy_damage_by_wave")
	return float(factors[clampi(run_wave - 1, 0, factors.size() - 1)])


## Ein Wert der aktuellen Spielphase, z. B. phase_int("max_tokens").
func phase_float(key: String) -> float:
	return Balance.get_float("phases.%s.%s" % [phase, key])


func phase_int(key: String) -> int:
	return Balance.get_int("phases.%s.%s" % [phase, key])


func set_fov(value: float) -> void:
	fov = clampf(value, Balance.get_float("camera.fov_min"), Balance.get_float("camera.fov_max"))
	_save()
	changed.emit()


func set_mouse_sensitivity(value: float) -> void:
	mouse_sensitivity = clampf(value, Balance.get_float("mouse.sensitivity_min"), Balance.get_float("mouse.sensitivity_max"))
	_save()
	changed.emit()


func set_volume(value: float) -> void:
	volume = clampf(value, 0.0, 1.0)
	_save()
	changed.emit()


func set_music_volume(value: float) -> void:
	music_volume = clampf(value, 0.0, 1.0)
	_save()
	changed.emit()


func set_shake(value: float) -> void:
	shake = clampf(value, 0.0, 1.0)
	_save()
	changed.emit()


func set_fullscreen(value: bool) -> void:
	fullscreen = value
	_save()
	apply_window()
	changed.emit()


## Startet Godot das Spiel eingebettet im Editor, gehört das Fenster dem Editor: Dort wird es nie Vollbild,
## außen herum bleibt es grau. Dann startet sich das Spiel als eigenes Fenster neu.
func apply_window(restart_if_embedded := true) -> void:
	if autotest or DisplayServer.get_name() == "headless":
		return
	if Engine.is_embedded_in_editor():
		if fullscreen and restart_if_embedded:
			OS.create_process(OS.get_executable_path(), ["--path", ProjectSettings.globalize_path("res://")])
			get_tree().quit()
		return
	var mode_wanted := DisplayServer.WINDOW_MODE_FULLSCREEN if fullscreen else DisplayServer.WINDOW_MODE_MAXIMIZED
	if DisplayServer.window_get_mode() != mode_wanted:
		DisplayServer.window_set_mode(mode_wanted)


func _input(event: InputEvent) -> void:
	var key := event as InputEventKey
	if key == null or not key.pressed or key.echo:
		return
	if key.physical_keycode == KEY_F11 or (key.physical_keycode == KEY_ENTER and key.alt_pressed):
		# Eingebettet ist es nie Vollbild, dort heißt F11 also immer: jetzt Vollbild.
		set_fullscreen(true if Engine.is_embedded_in_editor() else not fullscreen)
		get_viewport().set_input_as_handled()


func _load() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(PATH) != OK:
		return
	fov = clampf(float(cfg.get_value("view", "fov", fov)), Balance.get_float("camera.fov_min"), Balance.get_float("camera.fov_max"))
	mouse_sensitivity = clampf(float(cfg.get_value("mouse", "sensitivity", mouse_sensitivity)), Balance.get_float("mouse.sensitivity_min"), Balance.get_float("mouse.sensitivity_max"))
	volume = clampf(float(cfg.get_value("audio", "volume", volume)), 0.0, 1.0)
	music_volume = clampf(float(cfg.get_value("audio", "music", music_volume)), 0.0, 1.0)
	shake = clampf(float(cfg.get_value("view", "shake", shake)), 0.0, 1.0)
	fullscreen = bool(cfg.get_value("view", "fullscreen", fullscreen))


func _save() -> void:
	if autotest:
		return
	var cfg := ConfigFile.new()
	cfg.set_value("view", "fov", fov)
	cfg.set_value("mouse", "sensitivity", mouse_sensitivity)
	cfg.set_value("audio", "volume", volume)
	cfg.set_value("audio", "music", music_volume)
	cfg.set_value("view", "shake", shake)
	cfg.set_value("view", "fullscreen", fullscreen)
	cfg.save(PATH)
