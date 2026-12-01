extends CharacterBody3D
## Spieler (KONZEPT §3 "Spieler"): Laufen mit WASD relativ zur Blickrichtung.
## Den Blick (Maus) steuert das Kamera-Modul CameraRig. Kein Springen (KONZEPT §2).

@onready var camera_rig: CameraRig = $CameraRig

var _walk_speed: float
var _backward_factor: float
var _acceleration: float
var _deceleration: float
var _gravity: float


func _ready() -> void:
	_walk_speed = Balance.get_float("player.walk_speed")
	_backward_factor = Balance.get_float("player.backward_speed_factor")
	_acceleration = Balance.get_float("player.acceleration")
	_deceleration = Balance.get_float("player.deceleration")
	_gravity = float(ProjectSettings.get_setting("physics/3d/default_gravity"))
	_create_collision_shape()
	global_position = Balance.get_vec3("player.spawn_position")
	reset_physics_interpolation()
	camera_rig.set_yaw(deg_to_rad(Balance.get_float("player.spawn_yaw_deg")))
	camera_rig.follow(self)


func _physics_process(delta: float) -> void:
	if not is_on_floor():
		velocity.y -= _gravity * delta

	# x = links/rechts, y = vor (negativ) / zurück (positiv)
	var input := Input.get_vector("move_left", "move_right", "move_forward", "move_back")
	var speed := _walk_speed
	if input.y > 0.0:
		# Rückwärts ist langsamer (KONZEPT: 80 %). Schräg rückwärts liegt dazwischen.
		speed *= lerpf(1.0, _backward_factor, input.y / input.length())

	var direction := Basis(Vector3.UP, camera_rig.get_yaw()) * Vector3(input.x, 0.0, input.y)
	var rate := _acceleration if input != Vector2.ZERO else _deceleration
	var flat := Vector3(velocity.x, 0.0, velocity.z).move_toward(direction * speed, rate * delta)
	velocity.x = flat.x
	velocity.z = flat.z
	move_and_slide()


## Kapsel-Körper aus balance.json (1,3-mal so groß wie ein Gegner).
func _create_collision_shape() -> void:
	var shape := CapsuleShape3D.new()
	shape.radius = Balance.get_float("player.body_radius")
	shape.height = Balance.get_float("player.body_height")
	var collision := CollisionShape3D.new()
	collision.name = "CollisionShape3D"
	collision.shape = shape
	collision.position.y = shape.height * 0.5
	add_child(collision)
