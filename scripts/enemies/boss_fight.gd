class_name BossFight
extends Node
## Ablauf des Endkampfs: Sind alle Wellen geschafft, öffnet sich das Riesentor, der Riese kommt heraus.
## Während des Kampfs laufen einzelne Rekruten nach (für Gunst, Rage und Konter). Fällt der Riese,
## legen alle anderen die Waffen nieder und der Run ist gewonnen.
## Zahlen in balance.json unter "giant". Verhalten des Riesen: giant_brain.gd.
## Test-Taste F5: springt sofort zum Endkampf.

signal started
signal won

enum Phase { NONE, WAITING, FIGHTING, OVER }

## Die Checks der Wellen schalten den Endkampf aus.
var enabled := true
var phase := Phase.NONE

var _manager: EnemyManager
var _spawner: WaveSpawner
var _arena: Node
var _left := 0.0
var _add_left := 0.0
var _gates: Array = []


func setup(manager: EnemyManager, spawner: WaveSpawner, arena: Node) -> void:
	_manager = manager
	_spawner = spawner
	_arena = arena
	_gates = arena.get_spawn_points_by_name(Balance.get_float("waves.spawn_inset")).keys()
	spawner.all_waves_cleared.connect(_on_waves_cleared)
	manager.boss_died.connect(_on_boss_died)


func reset() -> void:
	phase = Phase.NONE


func is_fighting() -> bool:
	return phase == Phase.WAITING or phase == Phase.FIGHTING


func _on_waves_cleared() -> void:
	if enabled:
		start(Balance.get_float("giant.gate_delay"))


func start(delay: float) -> void:
	phase = Phase.WAITING
	_left = delay
	Settings.set_run_wave(_spawner.get_wave_count() + 1) # Gunst: eigener Wert für den Kampf gegen den Riesen
	started.emit()


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.is_pressed() and not event.is_echo() and (event as InputEventKey).physical_keycode == KEY_F5 and enabled and not is_fighting():
		_spawner.stop()
		start(1.5)


func _physics_process(delta: float) -> void:
	match phase:
		Phase.WAITING:
			_left -= delta
			if _left <= 0.0:
				phase = Phase.FIGHTING
				_add_left = Balance.get_float("giant.adds_first")
				_arena.colosseum.open_gate("giant", 7.0)
				var spot := Vector3(0.0, 0.0, -_arena.get_half_size().y + 1.6)
				_manager.spawn(EnemyManager.Type.GIANT, spot, true, Vector3(0.0, 0.0, -5.0))
		Phase.FIGHTING:
			_add_left -= delta
			if _add_left <= 0.0:
				_add_left = Balance.get_float("giant.adds_interval")
				if _manager.get_count() - 1 < Balance.get_int("giant.adds_max"):
					var gate: String = _gates[randi() % _gates.size()]
					var points: Dictionary = _arena.get_spawn_points_by_name(Balance.get_float("waves.spawn_inset"))
					var spot: Vector3 = points[gate]
					_arena.colosseum.open_gate(gate)
					var type := EnemyManager.Type.RECRUIT if randf() > 0.12 else EnemyManager.Type.SHIELD
					_manager.spawn(type, spot, false, spot.normalized() * 2.6)


func _on_boss_died(_world_pos: Vector3) -> void:
	if phase == Phase.OVER:
		return
	phase = Phase.OVER
	_manager.rout()
	won.emit()
