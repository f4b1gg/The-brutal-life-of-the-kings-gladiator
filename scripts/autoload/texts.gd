extends Node
## Liest alle Spieltexte aus data/texts.csv (Spalten: id, en). Spieltexte sind Englisch.
## Benutzung: Texts.t("pause_title")

const PATH := "res://data/texts.csv"
const LANGUAGE := "en"

var _texts: Dictionary = {}


func t(id: String) -> String:
	_ensure_loaded()
	if not _texts.has(id):
		push_warning("Text fehlt in texts.csv: " + id)
		return id
	return _texts[id]


## Gibt es diesen Text? (Für Listen mit offener Länge, z. B. die Zeilen der Waffenkarten.)
func has(id: String) -> bool:
	_ensure_loaded()
	return _texts.has(id)


func _ensure_loaded() -> void:
	if not _texts.is_empty():
		return
	var file := FileAccess.open(PATH, FileAccess.READ)
	if file == null:
		push_error("texts.csv konnte nicht geöffnet werden: " + PATH)
		return
	var header := file.get_csv_line()
	var column := header.find(LANGUAGE)
	while not file.eof_reached():
		var row := file.get_csv_line()
		if row.size() <= column or row[0].strip_edges().is_empty():
			continue
		_texts[row[0].strip_edges()] = row[column]
