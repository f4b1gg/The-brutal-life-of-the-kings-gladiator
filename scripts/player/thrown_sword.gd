class_name ThrownSword
extends Node3D
## Das geworfene Schwert in der Welt (KONZEPT §3 "Wurf"):
## fliegt geradeaus zum Punkt unter dem Fadenkreuz, ohne Reichweitengrenze (48 m/s) →
## 40 Schaden beim Einschlag → steckt 0,8 s im Boden, in einer Säule oder in der Mauer →
## fliegt zurück in die Hand und trifft alles auf dem Weg mit 15 Schaden.
## Zielt man über die Mauer, fliegt es hinaus und kommt sofort zurück.
## Hat man auf einen Gegner gezielt, fliegt es ihm nach (er kann während des Flugs weiterlaufen).

signal returned

enum Phase { IDLE, FLYING, STUCK, RETURNING }
## Was das Schwert trifft (sucht Sword.find_throw_target() aus).
enum Target { ENEMY, GROUND, SURFACE, OVER_WALL }

@onready var _model: Node3D = $Sword

var _phase := Phase.IDLE
var _enemies: EnemyManager
var _sword: Sword
var _timer := 0.0
var _kind := Target.GROUND
var _target := Vector3.ZERO # dort trifft die Spitze auf
var _enemy_id := 0
var _enemy_offset := Vector3.ZERO # Trefferpunkt relativ zum Fußpunkt des Gegners
var _flight_dir := Vector3.FORWARD
var _drop_from := Vector3.ZERO
var _drop_from_rotation := Quaternion.IDENTITY
var _stuck_position := Vector3.ZERO
var _stuck_rotation := Quaternion.IDENTITY
var _hit_ids := {}
var _tip_length: float


func _ready() -> void:
	visible = false
	var blade := $Sword/Blade as MeshInstance3D
	_tip_length = blade.position.y + (blade.mesh as BoxMesh).size.y * 0.5


func setup(enemies: EnemyManager, sword: Sword) -> void:
	_enemies = enemies
	_sword = sword


## Wirft das Schwert von "from" (Hand) zum Ziel aus Sword.find_throw_target().
func launch(from: Vector3, target: Dictionary) -> void:
	_phase = Phase.FLYING
	_timer = 0.0
	_kind = target["kind"]
	_target = target["point"]
	_enemy_id = target["enemy_id"]
	if _kind == Target.ENEMY:
		var index := _enemies.index_of_id(_enemy_id)
		if index >= 0:
			var foot := _enemies.get_positions()[index]
			_enemy_offset = _target - Vector3(foot.x, 0.0, foot.y)
	global_position = from
	if _target.distance_squared_to(from) > 0.000001:
		_flight_dir = (_target - from).normalized()
	_point_tip_along(_flight_dir)
	visible = true
	reset_physics_interpolation()


func cancel() -> void:
	_phase = Phase.IDLE
	visible = false


func is_busy() -> bool:
	return _phase != Phase.IDLE


## Wo die Klingenspitze gerade ist.
func get_tip_position() -> Vector3:
	return _model.global_transform * Vector3(0.0, _tip_length, 0.0)


func _physics_process(delta: float) -> void:
	match _phase:
		Phase.FLYING:
			_fly(delta)
		Phase.STUCK:
			_timer += delta
			# Kurz einsinken: von der Aufprall-Haltung in die steckende Haltung.
			var t := minf(1.0, _timer / Balance.get_float("sword.throw.drop_time"))
			global_position = _drop_from.lerp(_stuck_position, t)
			_model.quaternion = _drop_from_rotation.slerp(_stuck_rotation, t)
			if _timer >= Balance.get_float("sword.throw.stuck_time"):
				_start_return()
		Phase.RETURNING:
			_return(delta)


## Geradeaus fliegen, bis die Spitze den Zielpunkt erreicht.
func _fly(delta: float) -> void:
	if _kind == Target.ENEMY:
		var index := _enemies.index_of_id(_enemy_id)
		if index >= 0:
			var foot := _enemies.get_positions()[index]
			_target = Vector3(foot.x, 0.0, foot.y) + _enemy_offset
	var tip := global_position + _flight_dir * _tip_length
	var to_target := _target - tip
	var step := Balance.get_float("sword.throw.speed") * delta
	# Ziel erreicht (oder schon hinter uns, z. B. bei einem Gegner direkt vor der Nase).
	if to_target.length() <= step or to_target.dot(_flight_dir) <= 0.0:
		global_position = _target - _flight_dir * _tip_length
		_impact()
		return
	_flight_dir = to_target.normalized()
	_point_tip_along(_flight_dir)
	global_position += _flight_dir * step


func _impact() -> void:
	if _kind == Target.OVER_WALL:
		_start_return()
		return
	# Schaden rund um den Einschlag, aber nur, wenn er auf Körperhöhe der Gegner liegt.
	if _target.y <= Balance.get_float("enemies.hit_height"):
		var center := Vector2(_target.x, _target.z)
		var targets := _enemies.find_in_circle(center, Balance.get_float("sword.throw.impact_radius"))
		if not targets.is_empty():
			_enemies.hit(targets, Balance.get_float("sword.throw.impact_damage"), 0.0, PackedVector2Array([center]))
	# Steckende Haltung: Bei Mauer und Säule in Flugrichtung, sonst schräg nach unten in den Sand
	# (nach einem Gegner-Treffer fällt es vor ihm in den Boden).
	var stick_point := _target
	var stick_dir := _flight_dir
	if _kind != Target.SURFACE:
		stick_point.y = 0.0
		var flat := Vector3(_flight_dir.x, 0.0, _flight_dir.z).normalized()
		stick_dir = (flat * Balance.get_float("sword.throw.ground_stick_tilt") + Vector3.DOWN).normalized()
	_stuck_position = stick_point - stick_dir * (_tip_length - Balance.get_float("sword.throw.stick_depth"))
	_stuck_rotation = Quaternion(Vector3.UP, stick_dir)
	_drop_from = global_position
	_drop_from_rotation = _model.quaternion
	_phase = Phase.STUCK
	_timer = 0.0


func _start_return() -> void:
	_phase = Phase.RETURNING
	_hit_ids.clear()


## Rückweg zur Hand. Jeder Gegner nahe der Strecke wird einmal getroffen und zur Seite gestoßen.
func _return(delta: float) -> void:
	var previous := global_position
	var hand := _sword.get_hand_position()
	var to_hand := hand - previous
	var step := Balance.get_float("sword.throw.return_speed") * delta
	var arrived := to_hand.length() <= step
	var next := hand if arrived else previous + to_hand.normalized() * step
	_hit_along(Vector2(previous.x, previous.z), Vector2(next.x, next.z))
	global_position = next
	_point_tip_along(previous - next) # Griff voran, Spitze hinterher
	if arrived:
		_phase = Phase.IDLE
		visible = false
		returned.emit()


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
