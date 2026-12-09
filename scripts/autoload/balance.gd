extends Node
## Liest alle Spielwerte aus data/balance.json (KONZEPT §5: kein Zahlenwert im Code).
## Benutzung überall im Spiel: Balance.get_float("player.walk_speed")

const PATH := "res://data/balance.json"

var _data: Dictionary = {}


## Holt einen Wert über seinen Pfad, z. B. "camera.eye_height".
## Fehlt der Wert, gibt es eine deutliche Fehlermeldung statt eines stillen Fehlers.
func get_value(path: String) -> Variant:
	_ensure_loaded()
	var node: Variant = _data
	for key in path.split("."):
		if typeof(node) != TYPE_DICTIONARY or not node.has(key):
			push_error("Wert fehlt in balance.json: " + path)
			return null
		node = node[key]
	return node


## Gibt es den Wert? (ohne Fehlermeldung, für freiwillige Einträge)
func has_value(path: String) -> bool:
	_ensure_loaded()
	var node: Variant = _data
	for key in path.split("."):
		if typeof(node) != TYPE_DICTIONARY or not node.has(key):
			return false
		node = node[key]
	return true


func get_float(path: String) -> float:
	return float(get_value(path))


func get_int(path: String) -> int:
	return int(get_value(path))


func get_color(path: String) -> Color:
	return Color(String(get_value(path)))


func get_vec3(path: String) -> Vector3:
	var list: Array = get_value(path)
	return Vector3(float(list[0]), float(list[1]), float(list[2]))


func get_array(path: String) -> Array:
	return get_value(path)


func _ensure_loaded() -> void:
	if not _data.is_empty():
		return
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(PATH))
	if typeof(parsed) != TYPE_DICTIONARY:
		push_error("balance.json konnte nicht gelesen werden (Tippfehler im JSON?): " + PATH)
		return
	_data = parsed
