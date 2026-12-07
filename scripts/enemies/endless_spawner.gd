extends Node
## Endloser Gegnerstrom aus den 4 normalen Toren ("unendliche Welle", Fabis Wunsch, M1).
## Seit M4 kommen die Gegner im Spiel aus den Wellen (wave_spawner.gd). Der Strom bleibt für den
## Performance-Test im M1-Check (100 Gegner) und ist sonst aus.
## Rekruten und ein paar Magier kommen abwechselnd aus den Toren, bis max_alive erreicht ist.
## Wie viele, wie schnell und wie viele Magier, hängt von der Test-Spielphase ab (Settings.phase).

var max_alive: int
var spawn_interval: float # Sekunden zwischen zwei Gegnern (Tests dürfen das verkürzen)
var enabled := false # nur der M1-Check schaltet ihn an

var _manager: EnemyManager
var _spawn_points: Array[Vector3] = []
var _next_gate := 0
var _timer := 0.0
var _mage_chance: float
var _max_mages: int


func _ready() -> void:
	_apply_phase()


## Werte der aktuellen Spielphase übernehmen (Early: wenige Gegner, Late: viele).
func _apply_phase() -> void:
	max_alive = Settings.phase_int("max_alive")
	spawn_interval = Settings.phase_float("spawn_interval")
	_mage_chance = Settings.phase_float("mage_chance")
	_max_mages = Settings.phase_int("max_mages")


## Für den Performance-Test im M1-Check: 100 Gegner, egal welche Phase.
func use_perf_test() -> void:
	max_alive = Balance.get_int("m1_stream.perf_test.max_alive")
	spawn_interval = Balance.get_float("m1_stream.perf_test.spawn_interval")
	_mage_chance = Balance.get_float("m1_stream.perf_test.mage_chance")
	_max_mages = Balance.get_int("m1_stream.perf_test.max_mages")


func setup(manager: EnemyManager, arena: Node) -> void:
	_manager = manager
	_spawn_points = arena.get_spawn_points(Balance.get_float("m1_stream.spawn_inset"))


## Neuer Run: Der Strom beginnt wieder beim ersten Tor, mit den Werten der aktuellen Phase.
func reset() -> void:
	_apply_phase()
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
