class_name Streak
extends Node
## Serie: Kills kurz hintereinander. Jeder Kill hält sie am Leben (window Sekunden, bei hohen Stufen
## kürzer). Ab bestimmten Zahlen steigt die Stufe: Der Gladiator schlägt und läuft schneller.
## Idee aus F-012 (Fabi 2026-12-24): mehr Tempo in ruhigen Phasen. Zahlen in balance.json unter "streak".
## In den alten Checks aus (Settings.extras).

signal tier_reached(tier: int)
signal ended(count: int, tier: int)

var count := 0
var tier := 0
var best := 0
var time_left := 0.0


func setup(enemies: EnemyManager) -> void:
	enemies.enemy_killed.connect(func(_type: int, _pos: Vector3) -> void: add())
	enemies.player_hit.connect(func(_damage: float, _type: int, _from: Vector3) -> void: time_left = maxf(0.0, time_left - Balance.get_float("streak.hit_penalty")))


func reset() -> void:
	count = 0
	tier = 0
	best = 0
	time_left = 0.0


func add() -> void:
	if not Settings.extras:
		return
	count += 1
	best = maxi(best, count)
	time_left = window()
	var steps := Balance.get_array("streak.tiers")
	if tier < steps.size() and count >= int(steps[tier]):
		tier += 1
		tier_reached.emit(tier)


## So lange darf es bis zum nächsten Kill dauern.
func window() -> float:
	return Balance.get_float("streak.window") - Balance.get_float("streak.window_per_tier") * tier


## Tempo als Faktor (Angriffe und Laufen).
func tempo() -> float:
	return 1.0 + Balance.get_float("streak.tempo_per_tier") * tier


func _physics_process(delta: float) -> void:
	if count == 0:
		return
	time_left -= delta
	if time_left <= 0.0:
		var final := count
		var final_tier := tier
		count = 0
		tier = 0
		ended.emit(final, final_tier)
