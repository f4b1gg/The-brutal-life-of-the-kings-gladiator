extends Node
## NUR FÜR M1: endloser Gegnerstrom aus den 4 normalen Toren ("unendliche Welle", Fabis Wunsch).
## Rekruten und ein paar Magier kommen abwechselnd aus den Toren, bis max_alive erreicht ist.
## Wird in M4 durch die festen Wellen aus data/waves.csv ersetzt.

var max_alive: int
var spawn_interval: float # Sekunden zwischen zwei Gegnern (Tests dürfen das verkürzen)
var enabled := true # Tests schalten den Strom ab, um Gegner selbst zu platzieren

var _manager: EnemyManager
var _spawn_points: Array[Vector3] = []
var _next_gate := 0
var _timer := 0.0
var _mage_chance: float
var _max_mages: int


func _ready() -> void:
	max_alive = Balance.get_int("m1_stream.max_alive")
	spawn_interval = Balance.get_float("m1_stream.spawn_interval")
	_mage_chance = Balance.get_float("m1_stream.mage_chance")
	_max_mages = Balance.get_int("m1_stream.max_mages")


func setup(manager: EnemyManager, arena: Node) -> void:
	_manager = manager
	_spawn_points = arena.get_spawn_points(Balance.get_float("m1_stream.spawn_inset"))


## Neuer Run: Der Strom beginnt wieder beim ersten Tor.
func reset() -> void:
	_timer = 0.0
	_next_gate = 0


func _physics_process(delta: float) -> void:
	if not enabled or _manager == null or _spawn_points.is_empty():
		return
	if _manager.get_count() >= max_alive:
		_timer = spawn_interval
		return
	_timer -= delta
	while _timer <= 0.0 and _manager.get_count() < max_alive:
		_spawn_one()
		_timer += spawn_interval


func _spawn_one() -> void:
	var type := EnemyManager.Type.RECRUIT
	if _manager.get_count(EnemyManager.Type.MAGE) < _max_mages and randf() < _mage_chance:
		type = EnemyManager.Type.MAGE
	_manager.spawn(type, _spawn_points[_next_gate])
	_next_gate = (_next_gate + 1) % _spawn_points.size()
