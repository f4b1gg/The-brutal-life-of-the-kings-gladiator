extends Node
## Spieler-Einstellungen: Sichtfeld und Mausempfindlichkeit.
## Werden in user://settings.cfg gespeichert und beim nächsten Start wieder geladen.
## Startwerte und Grenzen stehen in data/balance.json.

signal changed

const PATH := "user://settings.cfg"

## Für automatische Tests: Maus nicht einfangen, nicht automatisch pausieren, nichts speichern.
var autotest := false

var fov: float
var mouse_sensitivity: float


func _ready() -> void:
	fov = Balance.get_float("camera.fov_default")
	mouse_sensitivity = Balance.get_float("mouse.sensitivity_default")
	_load()


## Für automatische Tests: Startwerte aus balance.json statt der gespeicherten Werte des Spielers.
func use_defaults() -> void:
	fov = Balance.get_float("camera.fov_default")
	mouse_sensitivity = Balance.get_float("mouse.sensitivity_default")
	changed.emit()


func set_fov(value: float) -> void:
	fov = clampf(value, Balance.get_float("camera.fov_min"), Balance.get_float("camera.fov_max"))
	_save()
	changed.emit()


func set_mouse_sensitivity(value: float) -> void:
	mouse_sensitivity = clampf(value, Balance.get_float("mouse.sensitivity_min"), Balance.get_float("mouse.sensitivity_max"))
	_save()
	changed.emit()


func _load() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(PATH) != OK:
		return
	fov = clampf(float(cfg.get_value("view", "fov", fov)), Balance.get_float("camera.fov_min"), Balance.get_float("camera.fov_max"))
	mouse_sensitivity = clampf(float(cfg.get_value("mouse", "sensitivity", mouse_sensitivity)), Balance.get_float("mouse.sensitivity_min"), Balance.get_float("mouse.sensitivity_max"))


func _save() -> void:
	if autotest:
		return
	var cfg := ConfigFile.new()
	cfg.set_value("view", "fov", fov)
	cfg.set_value("mouse", "sensitivity", mouse_sensitivity)
	cfg.save(PATH)
