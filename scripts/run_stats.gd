class_name RunStats
extends Node
## Zählt mit, was in einem Run passiert (für den Todes- und Siegesbildschirm und runs.jsonl).

var time := 0.0
var kills := 0
var kills_by_type := {}
var hits_taken := 0
var damage_taken := 0.0
var damage_by_type := {}
var parries := 0
var gifts := 0
var cards: Array[String] = []
## Gegnertyp des letzten Treffers ("" = noch keiner), daraus wird die Narbe.
var last_hit := ""

var _player: Player
var _spawner: WaveSpawner


func setup(player: Player, enemies: EnemyManager, spawner: WaveSpawner, gifts_node: CrowdGifts) -> void:
	_player = player
	_spawner = spawner
	enemies.enemy_killed.connect(func(type: int, _pos: Vector3) -> void:
		kills += 1
		var key: String = XpOrbs.TYPE_KEYS[type]
		kills_by_type[key] = int(kills_by_type.get(key, 0)) + 1)
	enemies.player_hit.connect(func(damage: float, type: int, _from: Vector3) -> void:
		var key: String = XpOrbs.TYPE_KEYS.get(type, "")
		last_hit = key
		hits_taken += 1
		damage_taken += damage
		damage_by_type[key] = snappedf(float(damage_by_type.get(key, 0.0)) + damage, 0.1))
	player.sword.parried.connect(func() -> void: parries += 1)
	gifts_node.picked_up.connect(func() -> void: gifts += 1)


func reset() -> void:
	time = 0.0
	kills = 0
	kills_by_type = {}
	hits_taken = 0
	damage_taken = 0.0
	damage_by_type = {}
	parries = 0
	gifts = 0
	cards.clear()
	last_hit = ""


func _physics_process(delta: float) -> void:
	time += delta


## cause = Gegnertyp, "favor" oder "victory".
func result(cause: String) -> Dictionary:
	return {
		"date": Time.get_datetime_string_from_system(), "run": Save.runs + 1, "won": cause == "victory", "cause": cause,
		"wave": _spawner.wave, "time": roundi(time), "kills": kills, "kills_by_type": kills_by_type, "streak": _player.streak.best,
		"parries": parries, "counters": _player.sword.counters, "gifts": gifts, "level": _player.experience.level, "weapon": Settings.weapon,
		"cards": _player.upgrades.get_picked(), "hits_taken": hits_taken, "damage_taken": roundi(damage_taken), "damage_by_type": damage_by_type,
		"rages": _player.rage.activations,
	}
