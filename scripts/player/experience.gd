class_name Experience
extends Node
## Erfahrung und Level (M5, KONZEPT §3 "Level-up"). XP kommen aus den XP-Kugeln (scripts/pickups/xp_orbs.gd).
## Ein Level-up kostet level_base + level_step × (Level − 1) XP (balance.json unter "xp").
## Jedes Level-up wartet in "pending", bis die Kartenwahl (scripts/ui/level_up_screen.gd) eine Karte
## nimmt. Wer viele XP auf einmal sammelt, bekommt mehrere Kartenwahlen hintereinander.
## F2 (Debug, Aktion debug_level_up) löst sofort ein Level-up aus.

signal leveled_up(level: int)

var level := 1
## XP im aktuellen Level (zählen bis needed()).
var xp := 0.0
## Für Tests und den Run-Log: alle XP dieses Runs.
var total := 0.0
## Level-ups, für die noch keine Karte gewählt wurde.
var pending := 0
## Endlos-Modus: Ab diesem Level kostet jedes weitere Settings.level_growth mal mehr.
var growth_from := 1


## XP für das nächste Level-up.
func needed() -> float:
	return needed_for(level)


## XP, um von Level "from_level" auf das nächste zu kommen.
func needed_for(from_level: int) -> float:
	var base := Balance.get_float("xp.level_base") + Balance.get_float("xp.level_step") * (from_level - 1)
	return base * pow(Settings.level_growth, maxi(0, from_level - growth_from))


## Anteil bis zum nächsten Level (0..1, für die XP-Leiste).
func progress() -> float:
	return clampf(xp / needed(), 0.0, 1.0)


func add(amount: float) -> void:
	if amount <= 0.0:
		return
	xp += amount
	total += amount
	while xp >= needed():
		xp -= needed()
		level += 1
		pending += 1
		leveled_up.emit(level)


## Die Kartenwahl hat eine Karte genommen.
func consume_pending() -> void:
	pending = maxi(0, pending - 1)


## Debug (F2): genau so viele XP geben, wie bis zum nächsten Level fehlen.
func force_level_up() -> void:
	add(needed() - xp)


## Mehrere Level-ups auf einmal schenken (Test-Phasen Mid/Late starten mit Karten, Fabi 2026-12-08).
## Jedes wartet wie sonst in "pending" auf seine Kartenwahl.
func grant_level_ups(count: int) -> void:
	for i in count:
		level += 1
		pending += 1
		leveled_up.emit(level)


func reset() -> void:
	level = 1
	xp = 0.0
	total = 0.0
	pending = 0
	growth_from = 1


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("debug_level_up"):
		force_level_up()
		get_viewport().set_input_as_handled()
