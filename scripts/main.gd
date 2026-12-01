extends Node3D
## Hauptszene: Arena, Spieler, HUD und Pausenmenü.
## Fängt die Maus ein, damit sie den Blick steuert (Esc gibt sie im Pausenmenü wieder frei).


func _ready() -> void:
	if not Settings.autotest:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func _unhandled_input(event: InputEvent) -> void:
	# Nach Alt+Tab: Ein Klick ins Fenster holt die Maus zurück.
	if event is InputEventMouseButton and event.is_pressed() and Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
