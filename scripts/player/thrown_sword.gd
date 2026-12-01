class_name ThrownSword
extends Node3D
## Das geworfene Schwert in der Welt (KONZEPT §3 "Wurf"):
## fliegt 0,25 s zum Ziel → 40 Schaden beim Einschlag → steckt 0,8 s im Boden →
## fliegt in 0,3 s zurück in die Hand und trifft alles auf dem Weg mit 15 Schaden.

signal returned

enum Phase { IDLE, FLYING, STUCK, RETURNING }

@onready var _model: Node3D = $Sword

var _phase := Phase.IDLE
var _enemies: EnemyManager
var _sword: Sword
var _timer := 0.0
var _start := Vector3.ZERO
var _target := Vector3.ZERO
var _return_from := Vector3.ZERO
var _hit_ids := {}
var _tip_length: float


func _ready() -> void:
	visible = false
	var blade := $Sword/Blade as MeshInstance3D
	_tip_length = blade.position.y + (blade.mesh as BoxMesh).size.y * 0.5


func setup(enemies: EnemyManager, sword: Sword) -> void:
	_enemies = enemies
	_sword = sword


func launch(from: Vector3, target: Vector3) -> void:
	_phase = Phase.FLYING
	_timer = 0.0
	_start = from
	_target = target
	global_position = from
	_point_tip_along(target - from)
	visible = true
	reset_physics_interpolation()


func cancel() -> void:
	_phase = Phase.IDLE
	visible = false


func is_busy() -> bool:
	return _phase != Phase.IDLE


func _physics_process(delta: float) -> void:
	match _phase:
		Phase.FLYING:
			_timer += delta
			var progress := minf(1.0, _timer / Balance.get_float("sword.throw.flight_time"))
			global_position = _start.lerp(_target, progress)
			if progress >= 1.0:
				_impact()
		Phase.STUCK:
			_timer += delta
			if _timer >= Balance.get_float("sword.throw.stuck_time"):
				_phase = Phase.RETURNING
				_timer = 0.0
				_return_from = global_position
				_hit_ids.clear()
		Phase.RETURNING:
			_timer += delta
			var progress := minf(1.0, _timer / Balance.get_float("sword.throw.return_time"))
			var previous := global_position
			var next := _return_from.lerp(_sword.get_hand_position(), progress)
			_hit_along(Vector2(previous.x, previous.z), Vector2(next.x, next.z))
			global_position = next
			_point_tip_along(previous - next) # Griff voran, Spitze hinterher
			if progress >= 1.0:
				_phase = Phase.IDLE
				visible = false
				returned.emit()


func _impact() -> void:
	var targets := _enemies.find_in_circle(Vector2(_target.x, _target.z), Balance.get_float("sword.throw.impact_radius"))
	if not targets.is_empty():
		_enemies.hit(targets, Balance.get_float("sword.throw.impact_damage"), 0.0, PackedVector2Array([Vector2(_target.x, _target.z)]))
	# Im Boden stecken: Spitze schräg nach unten, ein Stück tief im Sand.
	var flight := _target - _start
	var down := (Vector3(flight.x, 0.0, flight.z).normalized() * 0.35 + Vector3.DOWN).normalized()
	_point_tip_along(down)
	global_position = _target - down * (_tip_length - Balance.get_float("sword.throw.stick_depth"))
	_phase = Phase.STUCK
	_timer = 0.0


## Rückweg: Jeder Gegner nahe der Strecke wird einmal getroffen und zur Seite gestoßen.
func _hit_along(a: Vector2, b: Vector2) -> void:
	var found := _enemies.find_near_segment(a, b, Balance.get_float("sword.throw.return_hit_width"))
	var ids := _enemies.get_ids()
	var positions := _enemies.get_positions()
	var targets := PackedInt32Array()
	var push_from := PackedVector2Array()
	for i in found:
		if _hit_ids.has(ids[i]):
			continue
		_hit_ids[ids[i]] = true
		targets.append(i)
		push_from.append(Geometry2D.get_closest_point_to_segment(positions[i], a, b))
	if not targets.is_empty():
		_enemies.hit(targets, Balance.get_float("sword.throw.return_damage"), Balance.get_float("sword.throw.return_knockback"), push_from)


## Dreht das Modell so, dass die Klinge (lokal +Y) in "direction" zeigt.
func _point_tip_along(direction: Vector3) -> void:
	if direction.length_squared() < 0.000001:
		return
	_model.quaternion = Quaternion(Vector3.UP, direction.normalized())
