class_name EnemyFigure
extends Node3D
## Aussehen und Bewegung eines Gegners: Körper, Waffenarm und (beim Schildträger) der Schild.
## Der EnemyManager sagt nur noch "so schnell läufst du" und "so steht die Waffe", den Rest
## (Schritte, Ellbogen, Aufblitzen, Zusammensacken) macht die Figur über den Shader figure.gdshader.

const STRIDE := 5.2 # Schrittphase pro Meter
const HIT_FLASH_TIME := 0.14

## Haltungen des Waffenarms pro Art: Schulter, Ellbogen, Handgelenk in Grad (+ = nach oben).
const POSES := {
	"sword": {
		"rest": Vector3(-62, 58, 42), "raised": Vector3(72, 62, 30), "strike": Vector3(4, 0, -12),
		"stunned": Vector3(-80, 8, -30), "charge": Vector3(-62, 58, 42),
	},
	"bow": {
		"rest": Vector3(-66, 34, 20), "raised": Vector3(70, 30, 10), "strike": Vector3(4, 0, 0),
		"stunned": Vector3(-80, 8, -10), "charge": Vector3(-66, 34, 20), "aim": Vector3(3, 0, 0),
	},
	"spear": {
		"rest": Vector3(-58, 60, 68), "raised": Vector3(-20, 60, -20), "strike": Vector3(-5, 0, 0),
		"stunned": Vector3(-78, 10, 10), "charge": Vector3(-46, 42, -6),
	},
}

var _body: MeshInstance3D
var _arm: Node3D
var _weapon: MeshInstance3D
var _shield: MeshInstance3D
var _poses: Dictionary = {}
var _phase := 0.0
var _amount := 0.0 # 0 = steht, 1 = rennt
var _arms_up := 0.0
var _seed := 0.0
## Bogenschütze: so weit ist der Bogen gespannt (0 bis 1).
var draw_amount := 0.0
var _gold := 0.0
var _hit_left := 0.0
## So weit hinter seinem Platz sieht man ihn noch (er läuft gerade aus dem Tor), nur Optik.
var emerge := Vector3.ZERO
## Tempo, bei dem die Schritte voll ausgreifen, und Schrittlänge (der Riese macht größere Schritte).
var run_speed := 3.2
## Wie stark der Körper beim goldenen Aufblitzen mitleuchtet (die Waffe leuchtet immer voll).
var body_gold := 1.0
var stride_factor := 1.0
## Neigung nach vorne (−) oder hinten (+) und Größe, setzt der EnemyManager.
var lean := 0.0
var size := Basis.IDENTITY
var _pose := Vector3.ZERO # Schulter, Ellbogen, Handgelenk (Bogenmaß)


## Baut die Figur. kind = "recruit", "shield", "spear", "archer" oder "mage".
func build(kind: String, variant: int) -> void:
	_seed = randf()
	_body = _add_mesh("Body", Figures.body(kind, variant), self)
	_body.set_instance_shader_parameter(&"tint", Color.WHITE.darkened(randf() * 0.22))
	if kind == "mage":
		return
	_poses = POSES[{"spear": "spear", "archer": "bow"}.get(kind, "sword")]
	_arm = Node3D.new()
	_arm.name = "Arm"
	_arm.position = Figures.SHOULDER
	# Der Arm bewegt sich in jedem Bild, nicht nur im Physik-Takt.
	_arm.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_child(_arm)
	_weapon = _add_mesh("Weapon", Figures.weapon_arm(kind, variant), _arm)
	if kind == "shield":
		_shield = _add_mesh("Shield", Figures.shield(), self)
		_shield.position = Balance.get_vec3("enemies.shield_board.offset")
	if kind == "champion":
		size = Basis.from_scale(Vector3.ONE * Balance.get_float("enemies.champion.size"))
		scale = size.get_scale()
		stride_factor = 0.8
	reset()


func _add_mesh(node_name: String, mesh: Mesh, parent: Node3D) -> MeshInstance3D:
	var instance := MeshInstance3D.new()
	instance.name = node_name
	instance.mesh = mesh
	# Der Shader bewegt die Glieder über die Ruheform hinaus.
	instance.extra_cull_margin = 0.8
	parent.add_child(instance)
	return instance


func reset() -> void:
	emerge = Vector3.ZERO
	lean = 0.0
	_phase = randf() * TAU
	_amount = 0.0
	_arms_up = 0.0
	draw_amount = 0.0
	_gold = 0.0
	_hit_left = 0.0
	if _arm != null:
		set_pose("rest", "rest", 0.0)
	_push()


## Winkel der Waffe zur Waagerechten (Bogenmaß, + = nach oben).
func get_weapon_angle() -> float:
	return _pose.x + _pose.y + _pose.z


## Versatz beim Herauslaufen aus dem Tor, wird pro Physik-Takt kleiner.
func step_emerge(delta: float) -> Vector3:
	emerge = emerge.move_toward(Vector3.ZERO, delta * 4.2)
	return emerge


## Haltung zwischen zwei Posen (progress 0 bis 1).
func set_pose(from: String, to: String, progress: float) -> void:
	if _arm == null:
		return
	var pose: Vector3 = (_poses[from] as Vector3).lerp(_poses[to], progress)
	_pose = pose * (PI / 180.0)


## Magier: Arme heben (0 = hängen, 1 = nach vorne oben).
func set_arms_up(amount: float) -> void:
	_arms_up = amount * 1.75


func set_gold(on: bool) -> void:
	_gold = 1.0 if on else 0.0


func flash_hit() -> void:
	_hit_left = HIT_FLASH_TIME


## Jedes Bild: Schritte im Tempo des Gegners, Aufblitzen ausblenden.
func animate(delta: float, speed: float) -> void:
	_amount = move_toward(_amount, clampf(speed / run_speed, 0.0, 1.15), delta * 7.0)
	_phase = fposmod(_phase + speed * STRIDE * stride_factor * delta / maxf(1.0, speed / 4.5), TAU)
	_hit_left = maxf(0.0, _hit_left - delta)
	_push()


## Beim Umfallen: Glieder erschlaffen (progress 0 bis 1).
func go_limp(progress: float, delta: float) -> void:
	_hit_left = maxf(0.0, _hit_left - delta)
	_amount = lerpf(_amount, 0.35, minf(1.0, delta * 8.0))
	_arms_up = lerpf(0.0, 1.9, progress)
	if _arm != null:
		set_pose("rest", "raised", progress * 0.9)
	_push()


func _push() -> void:
	var white := _hit_left / HIT_FLASH_TIME
	_body.set_instance_shader_parameter(&"gait", Vector4(_phase, _amount, _arms_up, _seed))
	_body.set_instance_shader_parameter(&"look", Vector4(_gold * body_gold, white, 0.0, 0.0))
	if _arm != null:
		_arm.rotation.x = _pose.x + sin(_phase + PI) * 0.22 * _amount
		_weapon.set_instance_shader_parameter(&"look", Vector4(_gold, white, _pose.y, _pose.z))
	if _shield != null:
		_shield.set_instance_shader_parameter(&"look", Vector4(_gold, white, 0.0, 0.0))
