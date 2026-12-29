class_name ShockWaves
extends RefCounted
## Druckwellen, die vom Gladiator aus über den Sand laufen (Fabi 2026-12-28): die goldene Welle des
## Konters (Bogen, wird immer größer) und der Erdspalt des Hammers (gerade Linie nach vorne). Auch alles,
## was als Ring nach außen fliegt: Messer (knives), Klingen (blades), Geisterlegion (legion), Knall der
## Kuppel (nova). Dort steht "count" für die Zahl der sichtbaren Teile.
## Die Front läuft mit "speed" m/s bis "range" Meter. Wen sie erreicht, der wird genau einmal
## getroffen, weggestoßen und betäubt. Der Frontschild hilft dagegen nicht.
## Gehört zum Waffen-Knoten (sword.gd), der update() jeden Takt aufruft. Das Bild dazu malt CombatFx.

## Eine neue Welle läuft los (für Bild und Ton). Das Wörterbuch ändert sich jeden Takt ("front", und
## "before" = die Front im letzten Takt, damit das Bild gleitet).
signal launched(wave: Dictionary)
## Die Welle ist ausgelaufen, "hits" und "kills" stehen fest.
signal finished(wave: Dictionary)

var _sword: Sword
var _waves: Array[Dictionary] = []


func _init(sword: Sword) -> void:
	_sword = sword


## Startet eine Welle bei "center" (ohne Angabe: beim Spieler) in Richtung "dir" (ohne: Blickrichtung).
## Nötig: kind, range, speed, damage, knockback, stun, steal (Name für den Lebensraub im Rage).
## Mit "arc" (Grad) ein Bogen, mit "width" (halbe Breite in Metern) eine gerade Linie.
## hit = ids, die sie nicht mehr trifft.
func launch(wave: Dictionary) -> void:
	if not wave.has("center"):
		wave["center"] = _sword._player_flat()
	if not wave.has("dir"):
		wave["dir"] = _sword._forward_flat().normalized()
	if not wave.has("hit"):
		wave["hit"] = {}
	wave["front"] = 0.0
	wave["before"] = 0.0
	wave["hits"] = 0
	wave["kills"] = 0
	_waves.append(wave)
	launched.emit(wave)


func get_active() -> Array[Dictionary]:
	return _waves


func reset() -> void:
	_waves.clear()


func update(delta: float) -> void:
	for k in range(_waves.size() - 1, -1, -1):
		var wave := _waves[k]
		wave["before"] = wave["front"]
		wave["front"] = minf(wave["range"], wave["front"] + wave["speed"] * delta)
		_hit(wave)
		if wave["front"] >= wave["range"]:
			_waves.remove_at(k)
			finished.emit(wave)


func _hit(wave: Dictionary) -> void:
	var enemies := _sword._enemies
	var center: Vector2 = wave["center"]
	var dir: Vector2 = wave["dir"]
	var found: PackedInt32Array
	if wave.has("width"):
		found = enemies.find_near_segment(center, center + dir * float(wave["front"]), wave["width"])
	else:
		found = enemies.find_in_arc(center, dir, wave["front"], wave["arc"])
	var ids := enemies.get_ids()
	var already: Dictionary = wave["hit"]
	var targets := PackedInt32Array()
	var fresh: Array[int] = []
	for i in found:
		if not already.has(ids[i]):
			already[ids[i]] = true
			targets.append(i)
			fresh.append(ids[i])
	if targets.is_empty():
		return
	wave["hits"] += targets.size()
	wave["kills"] += enemies.hit(targets, wave["damage"], wave["knockback"], PackedVector2Array([center]))
	_sword._rage().on_damage_dealt(enemies.last_damage_dealt, wave["steal"])
	for id in fresh:
		enemies.stun(enemies.index_of_id(id), wave["stun"], center)
