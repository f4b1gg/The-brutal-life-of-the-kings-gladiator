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
## So oft wurde die Parade versucht. Zusammen mit parries sieht man, ob das Zeitfenster passt.
var parry_tries := 0
var arrows_back := 0
## So viele hat der stärkste Konter auf einmal getötet.
var best_counter := 0
var ults := 0
var gifts := 0
var cards: Array[String] = []
## Gegnertyp des letzten Treffers ("" = noch keiner), daraus wird die Narbe.
var last_hit := ""

var _player: Player
# Zählerstand beim Start des Runs (Schwert und Rage zählen seit Spielstart).
var _counters_before := 0
var _rages_before := 0
var _tornados_before := 0
var _executions_before := 0
var endless: EndlessMode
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
	player.sword.countered.connect(func(count: int) -> void: best_counter = maxi(best_counter, count))
	player.sword.acted.connect(_on_acted)
	enemies.arrow_reflected.connect(func(_pos: Vector3) -> void: arrows_back += 1)
	gifts_node.picked_up.connect(func() -> void: gifts += 1)


func _on_acted(kind: String) -> void:
	match kind:
		"parry":
			parry_tries += 1
		"ult":
			ults += 1


func reset() -> void:
	time = 0.0
	kills = 0
	kills_by_type = {}
	hits_taken = 0
	damage_taken = 0.0
	damage_by_type = {}
	parries = 0
	parry_tries = 0
	arrows_back = 0
	best_counter = 0
	ults = 0
	if _player != null:
		_counters_before = _player.sword.counters
		_rages_before = _player.rage.activations
		_tornados_before = _player.sword.tornado.casts
		_executions_before = _player.sword.executions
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
		"parries": parries, "parry_tries": parry_tries, "arrows_back": arrows_back, "counters": _player.sword.counters - _counters_before, "best_counter": best_counter,
		"ults": ults, "gifts": gifts, "level": _player.experience.level, "weapon": Settings.weapon,
		"cards": _player.upgrades.get_picked(), "hits_taken": hits_taken, "damage_taken": roundi(damage_taken), "damage_by_type": damage_by_type,
		"rages": _player.rage.activations - _rages_before, "tornados": _player.sword.tornado.casts - _tornados_before,
		"executions": _player.sword.executions - _executions_before,
		"mode": Settings.mode, "surge": endless.surge if endless != null else 0, "peak": endless.peak if endless != null else 0,
	}
