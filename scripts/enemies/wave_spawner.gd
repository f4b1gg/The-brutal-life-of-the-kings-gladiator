class_name WaveSpawner
extends Node
## Wellen (M4, KONZEPT §3 "Wellen"): feste Wellen aus data/waves.csv, die Gegner kommen aus den
## 4 normalen Toren. Gleiche Zusammensetzung in jedem Run, damit man die Muster lernen kann.
##
## Jede Zeile der CSV ist eine Gruppe: In Welle "welle", "zeit_s" Sekunden nach ihrem Start, kommen
## "anzahl" Gegner vom Typ "gegner_typ" (recruit, shield, spear, mage, archer) aus Tor "tor" (east, southeast,
## southwest, west oder all = reihum aus allen 4), alle "intervall_s" Sekunden einer
## (0 = alle auf einmal, z. B. eine Phalanx Speerkämpfer).
## Die nächste Welle startet ohne Pause, sobald höchstens 10 % der aktuellen Welle leben (und alle
## ihre Gegner da waren) oder ihre Zeit abläuft. Höchstens max_alive Gegner gleichzeitig, sonst
## warten die Tore. Nach der letzten Welle öffnet sich das Riesentor (der Riese selbst kommt in M7).
## Bis es Level-ups gibt (M5), folgt die Test-Phase (Stärke des Spielers) der Welle (phase_by_wave).
## Zahlen in balance.json unter "waves". F1 überspringt eine Welle (Debug).

## Eine neue Welle hat begonnen (für Anzeige und Gunst-Schonzeit).
signal wave_started(number: int)
## Die letzte Welle ist geschafft: Das Riesentor öffnet sich.
signal all_waves_cleared

const PATH := "res://data/waves.csv"
const TYPE_NAMES := {
	"recruit": EnemyManager.Type.RECRUIT,
	"shield": EnemyManager.Type.SHIELD,
	"spear": EnemyManager.Type.SPEAR,
	"mage": EnemyManager.Type.MAGE,
	"archer": EnemyManager.Type.ARCHER,
	"champion": EnemyManager.Type.CHAMPION,
}

## Tests schalten die Wellen ab, um Gegner selbst zu platzieren.
var enabled := true
## Aktuelle Welle (1 bis get_wave_count()), 0 = noch keine gestartet.
var wave := 0
## Sekunden seit dem Start der aktuellen Welle.
var wave_time := 0.0
## Alle Wellen geschafft (Riesentor offen).
var all_cleared := false

var _manager: EnemyManager
var _gates := {} # Name -> Spawn-Punkt vor dem Tor
var _gate_names: Array = []
var _arena: Node
var _groups := {} # Welle -> Array[Dictionary] (Zeilen der CSV)
var _wave_count := 0
var _jobs: Array[Dictionary] = [] # Gruppen, die noch Gegner schicken
var _wave_ids := {} # Welle -> PackedInt32Array der ids, die noch leben könnten
var _wave_total := {} # Welle -> Gesamtzahl Gegner laut CSV
var _next_gate := 0 # für "all": reihum


func _ready() -> void:
	_load_csv()


func setup(manager: EnemyManager, arena: Node) -> void:
	_manager = manager
	_arena = arena
	_gates = arena.get_spawn_points_by_name(Balance.get_float("waves.spawn_inset"))
	_gate_names = _gates.keys()
	for number: int in _groups:
		for group: Dictionary in _groups[number]:
			if group["gate"] != "all" and not _gates.has(group["gate"]):
				push_error("waves.csv: unbekanntes Tor in Welle %d: %s" % [number, group["gate"]])
				group["gate"] = "all"


## Neuer Run: zurück zur ersten Welle der gewählten Start-Phase (Pausenmenü), alles vergessen.
## Die Welle startet im nächsten Physik-Takt (wenn die Wellen an sind).
func reset() -> void:
	wave = 0
	wave_time = 0.0
	all_cleared = false
	_jobs.clear()
	_wave_ids.clear()
	_next_gate = 0
	Settings.set_run_phase(Settings.start_phase)
	Settings.set_run_wave(0)


## Endkampf: keine weiteren Wellen, die lebenden Gegner bleiben.
func stop() -> void:
	all_cleared = true
	_jobs.clear()
	if wave == 0:
		wave = _wave_count


func get_wave_count() -> int:
	return _wave_count


## Erste Welle, in der die Spielphase "phase" gilt (Pausenmenü-Knöpfe).
func first_wave_of_phase(phase: String) -> int:
	var phases: Array = Balance.get_array("waves.phase_by_wave")
	var index := phases.find(phase)
	return index + 1 if index >= 0 else 1


## Spielphase einer Welle (waves.phase_by_wave, die letzte gilt für alle weiteren).
func phase_of_wave(number: int) -> String:
	var phases: Array = Balance.get_array("waves.phase_by_wave")
	return String(phases[clampi(number - 1, 0, phases.size() - 1)])


## Die Gruppen einer Welle aus der CSV: [{"time", "type", "count", "gate", "interval"}].
func get_wave_groups(number: int) -> Array:
	return _groups.get(number, [])


## Gesamtzahl der Gegner einer Welle laut CSV.
func get_wave_total(number: int) -> int:
	return _wave_total.get(number, 0)


## So viele Gegner der Welle "number" leben noch.
func get_alive_in_wave(number: int) -> int:
	_prune(number)
	var ids: PackedInt32Array = _wave_ids.get(number, PackedInt32Array())
	return ids.size()


## Schickt die Welle "number" noch Gegner?
func is_spawning(number: int) -> bool:
	for job in _jobs:
		if job["wave"] == number:
			return true
	return false


## Sekunden, bis die nächste Welle spätestens kommt.
func get_time_left() -> float:
	return maxf(0.0, Balance.get_float("waves.max_wave_time") - wave_time)


## Startet Welle "number" sofort (Gruppen der alten Welle laufen weiter). Die Spielphase folgt der Welle.
func start_wave(number: int) -> void:
	wave = number
	wave_time = 0.0
	_wave_ids[number] = PackedInt32Array()
	for group: Dictionary in get_wave_groups(number):
		var job := group.duplicate()
		job["wave"] = number
		job["left"] = group["count"]
		job["delay"] = group["time"]
		job["timer"] = 0.0
		_jobs.append(job)
	Settings.set_run_phase(phase_of_wave(number))
	Settings.set_run_wave(number) # Gegner-Schaden der Welle
	wave_started.emit(number)


## Debug (F1): sofort die nächste Welle.
func skip_wave() -> void:
	if all_cleared:
		return
	_advance()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("debug_skip_wave") and enabled and wave > 0:
		skip_wave()
		get_viewport().set_input_as_handled()


func _physics_process(delta: float) -> void:
	if not enabled or Settings.mode != "arena" or _manager == null or _gates.is_empty() or _wave_count == 0:
		return
	if wave == 0:
		start_wave(first_wave_of_phase(Settings.start_phase))
	wave_time += delta
	_run_jobs(delta)
	if not all_cleared and _is_wave_done():
		_advance()


func _advance() -> void:
	if wave < _wave_count:
		start_wave(wave + 1)
	else:
		all_cleared = true
		all_waves_cleared.emit()


## Welle geschafft: Zeit abgelaufen, oder alle ihre Gegner waren da und höchstens 10 % leben noch.
func _is_wave_done() -> bool:
	if wave_time >= Balance.get_float("waves.max_wave_time"):
		return true
	if is_spawning(wave):
		return false
	return get_alive_in_wave(wave) <= get_wave_total(wave) * Balance.get_float("waves.next_at_alive_fraction")


## Lässt die Gruppen Gegner schicken. Sind schon max_alive Gegner da, warten die Tore.
func _run_jobs(delta: float) -> void:
	var max_alive := Balance.get_int("waves.max_alive")
	for k in range(_jobs.size() - 1, -1, -1):
		var job: Dictionary = _jobs[k]
		if job["delay"] > 0.0:
			job["delay"] -= delta
			continue
		job["timer"] -= delta
		while job["timer"] <= 0.0 and job["left"] > 0 and _manager.get_count() < max_alive:
			_spawn(job)
			job["left"] -= 1
			job["timer"] += job["interval"]
		if job["left"] <= 0:
			_jobs.remove_at(k)


func _spawn(job: Dictionary) -> void:
	var gate: String = job["gate"]
	if gate == "all":
		gate = _gate_names[_next_gate]
		_next_gate = (_next_gate + 1) % _gate_names.size()
	# Das Gitter geht hoch und der Gegner läuft aus dem dunklen Gang.
	var spot: Vector3 = _gates[gate]
	_arena.colosseum.open_gate(gate)
	var id := _manager.spawn(job["type"], spot, false, spot.normalized() * 2.6)
	if id != 0:
		_wave_ids[job["wave"]].append(id)


## Tote aus der Liste der Welle streichen.
func _prune(number: int) -> void:
	if not _wave_ids.has(number):
		return
	var alive := PackedInt32Array()
	for id in _wave_ids[number]:
		if _manager.index_of_id(id) >= 0:
			alive.append(id)
	_wave_ids[number] = alive


func _load_csv() -> void:
	var file := FileAccess.open(PATH, FileAccess.READ)
	if file == null:
		push_error("Wellen-Datei fehlt: " + PATH)
		return
	var header := file.get_csv_line()
	var columns := {}
	for k in header.size():
		columns[header[k].strip_edges()] = k
	for key in ["welle", "zeit_s", "gegner_typ", "anzahl", "tor", "intervall_s"]:
		if not columns.has(key):
			push_error("waves.csv: Spalte fehlt: " + key)
			return
	while not file.eof_reached():
		var row := file.get_csv_line()
		if row.size() < header.size() or row[0].strip_edges().is_empty() or row[0].begins_with("#"):
			continue
		var type_name := row[columns["gegner_typ"]].strip_edges().to_lower()
		var gate := row[columns["tor"]].strip_edges().to_lower()
		if not TYPE_NAMES.has(type_name):
			push_error("waves.csv: unbekannter Gegnertyp: " + type_name)
			continue
		var number := int(row[columns["welle"]])
		var group := {
			"time": float(row[columns["zeit_s"]]),
			"type": TYPE_NAMES[type_name],
			"count": int(row[columns["anzahl"]]),
			"gate": gate,
			"interval": float(row[columns["intervall_s"]]),
		}
		if not _groups.has(number):
			_groups[number] = []
			_wave_total[number] = 0
		_groups[number].append(group)
		_wave_total[number] += group["count"]
		_wave_count = maxi(_wave_count, number)
