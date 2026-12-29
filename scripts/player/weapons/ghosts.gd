class_name Ghosts
extends RefCounted
## Geister, die von selbst jagen (Fabi 2026-12-29, einzigartige Fähigkeiten): Geisterklingen des Schwerts
## (Karte Phantom Blades), Geisterschilde nach einer Parade (Retaliation) und rachsüchtige Seelen
## (Vengeful Souls). Jeder schwebt "delay" Sekunden, sucht sich dann den nächsten Gegner, den noch kein
## anderer jagt, fliegt hin, trifft ihn und alle, die dicht daneben stehen, und vergeht.
## Gehört zum Waffen-Knoten (sword.gd), der update() jeden Takt aufruft. Das Bild malt SpecialFx.

enum Kind { BLADE, SHIELD, SOUL }

## Ein Geist hat getroffen (für Bild und Ton).
signal struck(kind: int, world_pos: Vector3)

const MOST := 48
const LIFE := 3.5 # Sekunden, dann vergeht er auch ohne Treffer
const SEARCHES := 6 # so viele Geister suchen pro Takt höchstens ein neues Ziel

## Jeder Eintrag: kind, pos, before (Ort im letzten Takt), vel, delay, age, target (id), Werte.
var list: Array[Dictionary] = []
## Für Tests: getroffene Gegner und beschworene Geister.
var hits := 0
var summoned := 0

var _sword: Sword


func _init(sword: Sword) -> void:
	_sword = sword


func reset() -> void:
	list.clear()


## Beschwört einen Geist bei "pos". values: damage, speed, delay, reach, stun (Zahlen aus balance.json).
## drift = Meter pro Sekunde, mit denen er beim Schweben aufsteigt.
func summon(kind: Kind, pos: Vector3, values: Dictionary, drift := Vector3.ZERO) -> void:
	if list.size() >= MOST:
		return
	summoned += 1
	list.append({"kind": kind, "pos": pos, "before": pos, "vel": drift, "delay": values["delay"], "age": 0.0, "target": -1,
		"damage": values["damage"], "speed": values["speed"], "reach": values["reach"], "stun": values["stun"]})


## Ein Fächer aus "count" Geistern links und rechts über dem Gladiator, gut im Bild.
func summon_fan(kind: Kind, count: int, values: Dictionary) -> void:
	var player := _sword._player
	var forward := _sword._forward_flat().normalized()
	var ahead := Vector3(forward.x, 0.0, forward.y)
	var right := ahead.cross(Vector3.UP)
	for k in count:
		var side := -1.0 if k % 2 == 0 else 1.0
		var row := k / 2
		var pos := player.global_position + ahead * (1.5 - 0.12 * row) + right * side * (0.75 + 0.42 * row) + Vector3.UP * (2.05 + 0.18 * row)
		var one := values.duplicate()
		one["delay"] = float(values["delay"]) + 0.05 * k
		summon(kind, pos, one, Vector3.UP * 0.35)


func update(delta: float) -> void:
	if list.is_empty():
		return
	var enemies := _sword._enemies
	var searches := 0
	for k in range(list.size() - 1, -1, -1):
		var ghost := list[k]
		ghost["age"] += delta
		ghost["before"] = ghost["pos"]
		if ghost["delay"] > 0.0:
			ghost["delay"] -= delta
			ghost["pos"] += ghost["vel"] * delta
			continue
		if ghost["age"] > LIFE:
			list.remove_at(k)
			continue
		var index := enemies.index_of_id(ghost["target"])
		if index < 0 and searches < SEARCHES:
			searches += 1
			index = _find_target(ghost)
			ghost["target"] = enemies.get_ids()[index] if index >= 0 else -1
		if index < 0:
			ghost["pos"] += Vector3.UP * delta * 0.3 # keiner da: er schwebt und wartet
			continue
		var spot := enemies.get_positions()[index]
		var way: Vector3 = Vector3(spot.x, 1.25, spot.y) - ghost["pos"]
		var speed: float = ghost["speed"]
		if way.length() <= speed * delta + 0.45:
			ghost["pos"] += way
			list.remove_at(k)
			_strike(ghost, spot)
			continue
		# Erst ein Bogen, dann immer genauer aufs Ziel.
		ghost["vel"] = (ghost["vel"] as Vector3).lerp(way.normalized() * speed, 1.0 - exp(-delta * (7.0 + 14.0 * float(ghost["age"]))))
		ghost["pos"] += ghost["vel"] * delta


func _strike(ghost: Dictionary, spot: Vector2) -> void:
	hits += _sword.strike_circle(spot, 0.45, ghost["damage"], 0.7, ghost["stun"], "ghost", spot - Vector2(ghost["vel"].x, ghost["vel"].z).normalized())
	struck.emit(ghost["kind"], ghost["pos"])


## Nächster Gegner um den Gladiator. Wen schon andere jagen, der zählt als weiter weg.
func _find_target(ghost: Dictionary) -> int:
	var enemies := _sword._enemies
	var hunted := {}
	for other in list:
		if int(other["target"]) >= 0:
			hunted[other["target"]] = int(hunted.get(other["target"], 0)) + 1
	var here := Vector2(ghost["pos"].x, ghost["pos"].z)
	var positions := enemies.get_positions()
	var ids := enemies.get_ids()
	var best := -1
	var best_distance := INF
	for i in enemies.find_in_circle(_sword._player_flat(), ghost["reach"]):
		var distance := positions[i].distance_squared_to(here) + 60.0 * int(hunted.get(ids[i], 0))
		if distance < best_distance:
			best_distance = distance
			best = i
	return best
