class_name Upgrades
extends Node
## Karten aus dem Level-up (M5, KONZEPT §3 "Level-up"). Die Karten stehen in data/upgrades.csv:
##   id, name (Text-Id in texts.csv), kategorie (werte/waffe/verhalten/rage), waffe_tag (alle/schwert/schild/hammer),
##   wert_pro_stufe, max_stufe, gewicht (wie oft sie im Vergleich angeboten wird).
## Jede Karte hat eine Stufe (0 = nicht gewählt). bonus("id") = Stufe × wert_pro_stufe.
## Die Systeme fragen ihren Bonus selbst ab (Laufen, Angriffstempo, Abklingzeiten, Schaden pro
## Fähigkeit, Sammelradius). Nur Max-HP wirkt sofort beim Wählen (Maximum und aktueller Wert steigen
## um denselben Betrag). Ein neuer Run setzt alle Stufen auf 0.
## Texte der Karte: "<name>" (Titel) und "<name>_desc" mit {value} (Wert pro Stufe) oder
## {percent} (Wert × 100, für Karten mit Anteilen wie 0,06 = 6 %).
## Waffenwahl (Fabi 2026-12-08): Angeboten werden nur Karten mit waffe_tag "alle" oder der Waffe des
## Runs (weapon, setzt Player.equip()).
## Verwandlungs-Karten (Fabi 2026-12-09, Kategorie verhalten, Stufe max. 1) ändern, wie eine Fähigkeit
## funktioniert. Die Waffe fragt has("id"), die Zahlen stehen in balance.json unter transforms.<id>.
## Vier Karten dieser Kategorie passen zu jeder Waffe (Fabi 2026-12-24, FRAGEN F-013): blood_frenzy
## (Rage), counter_art (Sword), retribution (Cooldowns), crowd_favorite (Favor).

const PATH := "res://data/upgrades.csv"
const COLUMNS: Array[String] = ["id", "name", "kategorie", "waffe_tag", "wert_pro_stufe", "max_stufe", "gewicht"]
## Kategorie für die Pflicht-Karte "Werte" und für "Waffe oder Verhalten" (KONZEPT: mindestens je eine).
const STAT := "werte"

## Eine Karte wurde gewählt (neue Stufe).
signal picked(id: String, level: int)

## Für Tests: fester Zufall.
var rng := RandomNumberGenerator.new()

## Waffe des Runs (waffe_tag): Karten anderer Waffen kommen nicht in die Auswahl.
var weapon := "schwert"

var _cards: Array[Dictionary] = []
var _by_id := {}
var _levels := {}
var _health: Health


func _ready() -> void:
	_load_csv()


func setup(health: Health) -> void:
	_health = health


## Neuer Run: alle Karten zurück auf Stufe 0.
func reset() -> void:
	_levels.clear()


## Passt die Karte zur Waffe des Runs?
func fits_weapon(id: String) -> bool:
	var tag: String = _by_id[id]["weapon_tag"]
	return tag == "alle" or tag == weapon


## Alle Karten, die mit der aktuellen Waffe angeboten werden können.
func get_available_ids() -> PackedStringArray:
	var ids := PackedStringArray()
	for card in _cards:
		if fits_weapon(card["id"]):
			ids.append(card["id"])
	return ids


func get_ids() -> PackedStringArray:
	var ids := PackedStringArray()
	for card in _cards:
		ids.append(card["id"])
	return ids


## Daten einer Karte: id, name, category, weapon_tag, per_level, max_level, weight.
func get_card(id: String) -> Dictionary:
	return _by_id.get(id, {})


func level_of(id: String) -> int:
	return _levels.get(id, 0)


func is_maxed(id: String) -> bool:
	return _by_id.has(id) and level_of(id) >= int(_by_id[id]["max_level"])


## Gesamter Bonus einer Karte (Stufe × Wert pro Stufe), 0 wenn nicht gewählt.
func bonus(id: String) -> float:
	if not _by_id.has(id):
		return 0.0
	return level_of(id) * float(_by_id[id]["per_level"])


## Titel, Wirkung und Stufe einer Karte als Text (für die Kartenwahl).
func get_title(id: String) -> String:
	return Texts.t(_by_id[id]["name"])


func get_description(id: String) -> String:
	var per := float(_by_id[id]["per_level"])
	var values := {"value": _format(per), "percent": _format(per * 100.0)}
	# Verwandlungs-Karten: Zahlen aus balance.json (transforms.<id>), z. B. {targets}.
	if Balance.has_value("transforms." + id):
		var extra: Dictionary = Balance.get_value("transforms." + id)
		for key: String in extra:
			values[key] = _format(float(extra[key]))
	return Texts.t(_by_id[id]["name"] + "_desc").format(values)


## Hat der Spieler diese Karte (Stufe 1 oder mehr)? Für Verwandlungs-Karten.
func has(id: String) -> bool:
	return level_of(id) > 0


## Alle gewählten Karten mit Stufe (für den Run-Log): {"max_hp": 2, ...}
func get_picked() -> Dictionary:
	return _levels.duplicate()


## Zieht "count" verschiedene Karten, die noch nicht ausgeschöpft sind:
## mindestens eine Werte-Karte und eine andere (Waffe oder Verhalten), der Rest nach Gewicht.
## Gibt es von einer Sorte keine mehr, füllen die anderen auf.
func roll_choices(count: int) -> PackedStringArray:
	var stats: Array[Dictionary] = []
	var others: Array[Dictionary] = []
	for card in _cards:
		if is_maxed(card["id"]) or not fits_weapon(card["id"]):
			continue
		if card["category"] == STAT:
			stats.append(card)
		else:
			others.append(card)
	var choices: Array[String] = []
	if count >= 2:
		_take_weighted(stats, choices)
		_take_weighted(others, choices)
	var rest: Array[Dictionary] = []
	rest.append_array(stats)
	rest.append_array(others)
	while choices.size() < count and _take_weighted(rest, choices):
		pass
	# Mischen, damit die Pflicht-Karten nicht immer links liegen.
	for i in range(choices.size() - 1, 0, -1):
		var j := rng.randi_range(0, i)
		var swap := choices[i]
		choices[i] = choices[j]
		choices[j] = swap
	return PackedStringArray(choices)


## Wählt eine Karte: Stufe +1, Max-HP wirkt sofort.
func pick(id: String) -> void:
	if not _by_id.has(id) or is_maxed(id):
		push_error("Karte kann nicht gewählt werden: " + id)
		return
	_levels[id] = level_of(id) + 1
	var per := float(_by_id[id]["per_level"])
	if id == "max_hp" and _health != null:
		_health.raise_maximum(per)
	picked.emit(id, _levels[id])


## Zieht eine Karte nach Gewicht aus "pool" (ohne die schon gewählten) und hängt sie an "choices".
## false = keine passende Karte mehr übrig.
func _take_weighted(pool: Array[Dictionary], choices: Array[String]) -> bool:
	var total := 0.0
	for card in pool:
		if not choices.has(card["id"]):
			total += float(card["weight"])
	if total <= 0.0:
		return false
	var roll := rng.randf() * total
	for card in pool:
		if choices.has(card["id"]):
			continue
		roll -= float(card["weight"])
		if roll <= 0.0:
			choices.append(card["id"])
			return true
	# Rundungsrest: die letzte freie Karte.
	for i in range(pool.size() - 1, -1, -1):
		if not choices.has(pool[i]["id"]):
			choices.append(pool[i]["id"])
			return true
	return false


func _format(value: float) -> String:
	if is_equal_approx(value, roundf(value)):
		return str(int(roundf(value)))
	return String.num(value, 2)


func _load_csv() -> void:
	var file := FileAccess.open(PATH, FileAccess.READ)
	if file == null:
		push_error("Karten-Datei fehlt: " + PATH)
		return
	var header := file.get_csv_line()
	var columns := {}
	for k in header.size():
		columns[header[k].strip_edges()] = k
	for key in COLUMNS:
		if not columns.has(key):
			push_error("upgrades.csv: Spalte fehlt: " + key)
			return
	while not file.eof_reached():
		var row := file.get_csv_line()
		if row.size() < header.size() or row[0].strip_edges().is_empty() or row[0].begins_with("#"):
			continue
		var card := {
			"id": row[columns["id"]].strip_edges(),
			"name": row[columns["name"]].strip_edges(),
			"category": row[columns["kategorie"]].strip_edges().to_lower(),
			"weapon_tag": row[columns["waffe_tag"]].strip_edges().to_lower(),
			"per_level": float(row[columns["wert_pro_stufe"]]),
			"max_level": int(row[columns["max_stufe"]]),
			"weight": float(row[columns["gewicht"]]),
		}
		_cards.append(card)
		_by_id[card["id"]] = card
