class_name Upgrades
extends Node
## Karten aus dem Level-up (M5, KONZEPT §3 "Level-up"). Die Karten stehen in data/upgrades.csv:
##   id, name (Text-Id in texts.csv), kategorie (werte/waffe/verhalten/rage/signatur/fusion), waffe_tag (alle/schwert/schild/hammer),
##   wert_pro_stufe, max_stufe, gewicht (wie oft sie im Vergleich angeboten wird).
## Jede Karte hat eine Stufe (0 = nicht gewählt). bonus("id") = Stufe × wert_pro_stufe.
## Die Systeme fragen ihren Bonus selbst ab (Laufen, Angriffstempo, Abklingzeiten, Schaden pro
## Fähigkeit, Sammelradius). Nur Max-HP wirkt sofort beim Wählen (Maximum und aktueller Wert steigen
## um denselben Betrag). Ein neuer Run setzt alle Stufen auf 0.
## Texte der Karte: "<name>" (Titel) und "<name>_desc" mit {value} (Wert pro Stufe) oder
## {percent} (Wert × 100, für Karten mit Anteilen wie 0,06 = 6 %).
## Waffenwahl (Fabi 2026-12-08): Angeboten werden nur Karten mit waffe_tag "alle" oder der Waffe des
## Runs (weapon, setzt Player.equip()).
## Fähigkeiten (lila Karten, Kategorie verhalten) ändern, wie das Spiel sich spielt. Die Waffe fragt
## has("id"), die Zahlen stehen in balance.json unter transforms.<id> und kommen über transform("id.key"):
## Unter "rank" steht, was jede weitere Stufe dazugibt.
## Man hat nur level_up.skill_slots Plätze dafür (Fabi 2026-12-28, dritter Playtest: "Vielleicht sollten
## wir die Menge an Special-Fähigkeiten eingrenzen", vorher war Lila immer die beste Wahl). Sind alle
## Plätze voll, kann eine neue Fähigkeit eine alte ersetzen (swap) und übernimmt deren Stufe.
## Seit dem vierten Playtest (Fabi 2026-12-29: "an sich sind die Stats scheißegal") stehen nur noch
## Fähigkeiten zur Wahl:
##   signatur  besonderer Angriff auf Taste R (Signature), genau einer. Der erste Level-up fragt danach.
##   verhalten lila Fähigkeiten auf den Plätzen
##   fusion    goldene Karte, sobald man beide Fähigkeiten aus transforms.<id>.needs hat (kein Platz nötig)
## Die alten Werte-Karten (werte, waffe, rage) wachsen von selbst mit jedem Level mit (grow(),
## level_up.growth in balance.json).

const PATH := "res://data/upgrades.csv"
const COLUMNS: Array[String] = ["id", "name", "kategorie", "waffe_tag", "wert_pro_stufe", "max_stufe", "gewicht"]
## Fähigkeiten: belegen einen Platz im HUD.
const SKILL := "verhalten"
## Besonderer Angriff auf Taste R: genau einer.
const SIGNATURE := "signatur"
## Belohnung für zwei passende Fähigkeiten.
const FUSION := "fusion"

## Diese Zahlen zeigt die Karte in Prozent.
const PERCENT_KEYS: Array[String] = ["boost", "damage_factor", "heal"]

## Eine Karte wurde gewählt (neue Stufe).
signal picked(id: String, level: int)

## Für Tests: fester Zufall.
var rng := RandomNumberGenerator.new()

## Waffe des Runs (waffe_tag): Karten anderer Waffen kommen nicht in die Auswahl.
var weapon := "schwert"
## So viele Level sind die Werte schon mitgewachsen.
var growth := 0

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
	growth = 0


## Ein Level mehr: Leben, Schaden, Tempo und Abklingzeiten werden von selbst ein bisschen besser.
func grow(levels := 1) -> void:
	var before := bonus("max_hp")
	growth += levels
	if _health != null:
		_health.raise_maximum(bonus("max_hp") - before)


## Der besondere Angriff auf Taste R ("" = noch keiner).
func get_signature() -> String:
	for id: String in _levels:
		if _by_id[id]["category"] == SIGNATURE:
			return id
	return ""


func get_fusions() -> PackedStringArray:
	var ids := PackedStringArray()
	for id: String in _levels:
		if _by_id[id]["category"] == FUSION:
			ids.append(id)
	return ids


## Hat man alles, was diese Fusion braucht?
func can_fuse(id: String) -> bool:
	for needed: String in Balance.get_array("transforms.%s.needs" % id):
		if not has(needed):
			return false
	return true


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


## Die Fähigkeiten des Spielers in der Reihenfolge, in der er sie genommen hat.
func get_skills() -> PackedStringArray:
	var ids := PackedStringArray()
	for id: String in _levels:
		if _by_id[id]["category"] == SKILL:
			ids.append(id)
	return ids


func skill_slots() -> int:
	return Balance.get_int("level_up.skill_slots")


## Ist das eine neue Fähigkeit, für die erst eine andere weichen muss?
func needs_swap(id: String) -> bool:
	return _by_id[id]["category"] == SKILL and not has(id) and get_skills().size() >= skill_slots()


## Tauscht eine Fähigkeit gegen eine neue. Die neue übernimmt die Stufe der alten (soweit sie geht).
func swap(old: String, new_id: String) -> void:
	if not has(old) or not _by_id.has(new_id) or has(new_id):
		push_error("Tausch geht nicht: %s gegen %s" % [old, new_id])
		return
	var level := mini(level_of(old), int(_by_id[new_id]["max_level"]))
	# An derselben Stelle einsetzen, damit im HUD nichts verrutscht.
	var next := {}
	for id: String in _levels:
		if id == old:
			next[new_id] = level
		else:
			next[id] = _levels[id]
	_levels = next
	for id in get_fusions(): # fehlt jetzt eine Hälfte, zerfällt die Fusion
		if not can_fuse(id):
			_levels.erase(id)
	picked.emit(new_id, level)


## Zahl einer Fähigkeit aus balance.json (transforms.<id>.<key>), mit dem Zuwachs ihrer Stufe.
func transform(path: String) -> float:
	var value := Balance.get_float("transforms." + path)
	var id := path.get_slice(".", 0)
	var level := level_of(id)
	if level > 1:
		var step := "transforms.%s.rank.%s" % [id, path.get_slice(".", 1)]
		if Balance.has_value(step):
			value += Balance.get_float(step) * (level - 1)
	return value


## Daten einer Karte: id, name, category, weapon_tag, per_level, max_level, weight.
func get_card(id: String) -> Dictionary:
	return _by_id.get(id, {})


func level_of(id: String) -> int:
	return _levels.get(id, 0)


func is_maxed(id: String) -> bool:
	return _by_id.has(id) and level_of(id) >= int(_by_id[id]["max_level"])


## Gesamter Bonus einer Karte (Stufe × Wert pro Stufe), 0 wenn nicht gewählt. Werte-Karten zählen dazu,
## wie weit sie mitgewachsen sind.
func bonus(id: String) -> float:
	if not _by_id.has(id):
		return 0.0
	var level := float(level_of(id))
	if growth > 0 and Balance.has_value("level_up.growth." + id):
		level = minf(_by_id[id]["max_level"], level + growth * Balance.get_float("level_up.growth." + id))
	return level * float(_by_id[id]["per_level"])


## Titel, Wirkung und Stufe einer Karte als Text (für die Kartenwahl).
func get_title(id: String) -> String:
	return Texts.t(_by_id[id]["name"])


## Text der Karte. Fähigkeiten, die man schon hat, zeigen nur, was die nächste Stufe besser macht.
func get_description(id: String) -> String:
	if has(id) and Balance.has_value("transforms.%s.rank" % id):
		return _rank_text(id)
	return get_full_description(id)


func _rank_text(id: String) -> String:
	var steps: Dictionary = Balance.get_value("transforms.%s.rank" % id)
	var lines := PackedStringArray()
	for key: String in steps:
		var step := float(steps[key])
		lines.append(Texts.t("rank_" + key).format({"value": ("+" if step > 0.0 else "-") + _format(absf(step) * (100.0 if key in PERCENT_KEYS else 1.0))}))
	return "\n".join(lines)


func get_full_description(id: String) -> String:
	var per := float(_by_id[id]["per_level"])
	var values := {"value": _format(per), "percent": _format(per * 100.0)}
	# Verwandlungs-Karten: Zahlen aus balance.json (transforms.<id>), z. B. {targets}.
	if Balance.has_value("transforms." + id):
		var extra: Dictionary = Balance.get_value("transforms." + id)
		for key: String in extra:
			if key != "rank" and key != "needs":
				values[key] = _format(float(extra[key]))
				values[key + "_percent"] = _format(float(extra[key]) * 100.0)
	return Texts.t(_by_id[id]["name"] + "_desc").format(values)


## Hat der Spieler diese Karte (Stufe 1 oder mehr)? Für Verwandlungs-Karten.
func has(id: String) -> bool:
	return level_of(id) > 0


## Alle gewählten Karten mit Stufe (für den Run-Log): {"max_hp": 2, ...}
func get_picked() -> Dictionary:
	return _levels.duplicate()


## Zieht "count" verschiedene Karten. Wer noch keinen besonderen Angriff hat, wählt zuerst den (alle
## Karten sind dann signatur). Danach: eine mögliche Fusion kommt sicher, dazu mindestens eine neue
## Fähigkeit und ab zwei eigenen mindestens eine zum Ausbauen, der Rest nach Gewicht.
func roll_choices(count: int) -> PackedStringArray:
	var special: Array[Dictionary] = []
	var fusions: Array[Dictionary] = []
	var fresh: Array[Dictionary] = []
	var known: Array[Dictionary] = []
	for source in _cards:
		var id: String = source["id"]
		if is_maxed(id) or not fits_weapon(id):
			continue
		var card := source.duplicate()
		match card["category"]:
			SIGNATURE:
				if get_signature().is_empty():
					special.append(card)
				elif has(id):
					known.append(card)
				else: # ein anderer Angriff auf R ersetzt den alten
					card["weight"] = float(card["weight"]) * Balance.get_float("level_up.swap_weight") * 0.5
					fresh.append(card)
			FUSION:
				if can_fuse(id):
					fusions.append(card)
			SKILL:
				if has(id):
					known.append(card)
				else:
					if needs_swap(id): # Plätze voll: neue Fähigkeiten kommen noch, aber seltener
						card["weight"] = float(card["weight"]) * Balance.get_float("level_up.swap_weight")
					fresh.append(card)
	var choices: Array[String] = []
	if not special.is_empty():
		while choices.size() < count and _take_weighted(special, choices):
			pass
	else:
		for card in known:
			card["weight"] = float(card["weight"]) * Balance.get_float("level_up.known_weight")
		_take_weighted(fusions, choices)
		_take_weighted(fresh, choices)
		if known.size() >= 2 and choices.size() < count:
			_take_weighted(known, choices)
		var rest: Array[Dictionary] = []
		rest.append_array(fresh)
		rest.append_array(known)
		while choices.size() < count and _take_weighted(rest, choices):
			pass
	# Mischen, damit die sicheren Karten nicht immer links liegen.
	for i in range(choices.size() - 1, 0, -1):
		var j := rng.randi_range(0, i)
		var other := choices[i]
		choices[i] = choices[j]
		choices[j] = other
	return PackedStringArray(choices)


## Wählt eine Karte: Stufe +1. Ein anderer besonderer Angriff ersetzt den alten und übernimmt die Stufe.
func pick(id: String) -> void:
	if not _by_id.has(id) or is_maxed(id):
		push_error("Karte kann nicht gewählt werden: " + id)
		return
	var old := get_signature()
	if _by_id[id]["category"] == SIGNATURE and not old.is_empty() and old != id:
		swap(old, id)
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
