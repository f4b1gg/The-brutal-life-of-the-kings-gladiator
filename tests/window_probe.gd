extends Node
## Werkzeug: Prüft das echte Fenster (Vollbild und zurück), ohne Einstellungen zu speichern.
## Starten (mit Fenster): Godot --path . res://tests/window_probe.tscn

func _ready() -> void:
	Settings.fullscreen = true
	Settings.apply_window()
	await get_tree().create_timer(0.7).timeout
	print("Vollbild: Modus %d, Fenster %s, Bildschirm %s, Bildfläche %s" % [DisplayServer.window_get_mode(), DisplayServer.window_get_size(), DisplayServer.screen_get_size(), get_viewport().get_visible_rect().size])
	Settings.fullscreen = false
	Settings.apply_window()
	await get_tree().create_timer(0.7).timeout
	print("Fenster: Modus %d, Fenster %s, Bildfläche %s" % [DisplayServer.window_get_mode(), DisplayServer.window_get_size(), get_viewport().get_visible_rect().size])
	get_tree().quit()
