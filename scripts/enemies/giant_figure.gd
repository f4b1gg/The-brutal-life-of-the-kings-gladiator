class_name GiantFigure
extends EnemyFigure
## Der Riese des Königs: dieselbe Bauweise wie die Gegner (gleicher Shader), nur viel größer,
## mit Keule im rechten Arm und einem Felsbrocken, den er mit links stemmt.

const SIZE := 2.7
const GIANT_SHOULDER := Vector3(0.37, 1.36, 0.0)
const CLUB_POSES := {
	"rest": Vector3(-66, 36, 16), "side": Vector3(6, 24, 4), "strike": Vector3(-14, 4, -4), "high": Vector3(98, 34, 14),
	"stunned": Vector3(-82, 6, -14), "raised": Vector3(98, 34, 14), "charge": Vector3(-66, 36, 16),
}

var _rock: MeshInstance3D


func build(_kind: String, _variant: int) -> void:
	scale = Vector3.ONE * SIZE
	run_speed = 2.2
	stride_factor = 1.0 / 2.3
	_seed = 0.37
	body_gold = 0.22 # sonst füllt Gold den halben Bildschirm
	_body = _add_mesh("Body", Figures.body("giant", 0), self)
	_poses = CLUB_POSES
	_arm = Node3D.new()
	_arm.name = "Arm"
	_arm.position = GIANT_SHOULDER
	_arm.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_child(_arm)
	_weapon = _add_mesh("Weapon", Figures.weapon_arm("giant", 0), _arm)
	_weapon.extra_cull_margin = 3.0
	_body.extra_cull_margin = 3.0
	_rock = MeshInstance3D.new()
	_rock.mesh = Figures.rock()
	_rock.position = Vector3(-0.36, 2.02, -0.12)
	_rock.scale = Vector3.ONE / SIZE
	_rock.visible = false
	add_child(_rock)
	reset()


func reset() -> void:
	super()
	if _rock != null:
		_rock.visible = false


## Fällt um: Arme an den Seiten, die Keule rutscht aus der Haltung.
func go_limp(progress: float, delta: float) -> void:
	super(progress, delta)
	_rock.visible = false
	_arms_up = 0.35 * progress
	set_pose("stunned", "rest", progress * 0.4)
	_push()


## Fels über dem Kopf (0 = Arm hängt, 1 = gestemmt).
func hold_rock(amount: float, shown: bool) -> void:
	_arms_up = amount * 2.75
	_rock.visible = shown


func get_rock_position() -> Vector3:
	return _rock.global_position


## Schrittphase, damit das Gehirn jeden Fußtritt hört.
func get_phase() -> float:
	return _phase
