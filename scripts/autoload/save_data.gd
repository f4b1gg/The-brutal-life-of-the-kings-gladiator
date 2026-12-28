extends Node
## Spielstand über den Tod hinaus (KONZEPT §3 "Hass und Narben"), Autoload "Save":
## Narben (Gegnertyp, Run-Nummer, Welle, Datum), Bestwerte, Siege und schon gelernte Hinweise.
## Gespeichert in user://save.json, dazu eine Zeile pro Run in user://runs.jsonl (zum Auswerten).
## In automatischen Tests wird nichts gelesen und nichts geschrieben, außer der Test setzt use_path().

const TYPES: Array[String] = ["recruit", "shield", "spear", "archer", "mage", "giant"]

signal changed

var scars: Array = [] # [{"type", "run", "wave", "date"}]
var runs := 0
var wins := 0
var best := {"wave": 0, "kills": 0, "streak": 0}
## Bestwerte des Endlos-Modus (Sekunden und Kills).
var endless := {"time": 0, "kills": 0}
var hints: Array = [] # Namen der Hinweise, die der Spieler schon ausgeführt hat
## Für Tests: Narben wirken trotz Settings.autotest.
var force := false

var _path := "user://save.json"
var _log_path := "user://runs.jsonl"


func _ready() -> void:
	_load()


## Für Tests: eigene Datei benutzen (und von vorne anfangen).
func use_path(path: String) -> void:
	_path = path
	_log_path = path + ".runs"
	force = true
	_clear()
	_load()


func scar_count(type: String) -> int:
	var count := 0
	for scar: Dictionary in scars:
		if scar["type"] == type:
			count += 1
	return count


## Hass auf den König = Anzahl aller Narben (0 bis 25).
func hatred() -> int:
	return scars.size()


## Schaden dieses Gegnertyps als Faktor: Jede Narbe von ihm härtet ab.
func damage_factor(type: String) -> float:
	if Settings.autotest and not force:
		return 1.0
	return 1.0 - Balance.get_float("scars.damage_per_scar") * scar_count(type)


## Tod durch diesen Gegnertyp. true = eine neue Narbe (nicht bei zu frühem Tod, höchstens 5 pro Typ).
func add_scar(type: String, wave: int) -> bool:
	if not TYPES.has(type) or wave < Balance.get_int("scars.min_wave") or scar_count(type) >= Balance.get_int("scars.max_per_type"):
		return false
	scars.append({"type": type, "run": runs, "wave": wave, "date": Time.get_date_string_from_system()})
	changed.emit()
	return true


## Ein Run ist zu Ende. Gibt die Namen der neuen Bestwerte zurück ("wave", "kills", "streak").
## Endlos-Läufe haben eigene Bestwerte ("time", "kills") und zählen nicht als Run der Geschichte.
func finish_run(result: Dictionary) -> Array[String]:
	if result.get("mode", "arena") == "endless":
		var better: Array[String] = []
		for key: String in endless:
			if int(result[key]) > int(endless[key]):
				endless[key] = int(result[key])
				better.append(key)
		return better
	runs += 1
	if result.get("won", false):
		wins += 1
	var records: Array[String] = []
	for key: String in best:
		if int(result.get(key, 0)) > int(best[key]):
			best[key] = int(result[key])
			records.append(key)
	return records


## Zeile für die Auswertung der Runs.
func log_run(result: Dictionary) -> void:
	if Settings.autotest and not force:
		return
	var file := FileAccess.open(_log_path, FileAccess.READ_WRITE if FileAccess.file_exists(_log_path) else FileAccess.WRITE)
	if file != null:
		file.seek_end()
		file.store_line(JSON.stringify(result))


func learn_hint(hint: String) -> void:
	if not hints.has(hint):
		hints.append(hint)
		save()


func save() -> void:
	changed.emit()
	if Settings.autotest and not force:
		return
	var file := FileAccess.open(_path, FileAccess.WRITE)
	if file != null:
		file.store_string(JSON.stringify({"scars": scars, "runs": runs, "wins": wins, "best": best, "endless": endless, "hints": hints}, "\t"))


## Alles vergessen (Knopf in den Narben).
func wipe() -> void:
	_clear()
	save()


func _clear() -> void:
	scars = []
	runs = 0
	wins = 0
	best = {"wave": 0, "kills": 0, "streak": 0}
	endless = {"time": 0, "kills": 0}
	hints = []


func _load() -> void:
	if not FileAccess.file_exists(_path):
		return
	var data: Variant = JSON.parse_string(FileAccess.get_file_as_string(_path))
	if not data is Dictionary:
		push_warning("save.json ist beschädigt, starte mit leerem Spielstand")
		return
	for scar: Variant in data.get("scars", []):
		if scar is Dictionary and TYPES.has(scar.get("type", "")):
			scars.append({"type": scar["type"], "run": int(scar.get("run", 0)), "wave": int(scar.get("wave", 0)), "date": str(scar.get("date", ""))})
	runs = int(data.get("runs", 0))
	wins = int(data.get("wins", 0))
	for key: String in best:
		best[key] = int(data.get("best", {}).get(key, 0))
	for key: String in endless:
		endless[key] = int(data.get("endless", {}).get(key, 0))
	hints = data.get("hints", [])
