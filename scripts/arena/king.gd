class_name King
extends Node3D
## Der König in seiner Loge über dem Riesentor. Man sieht ihn nur aus der Ferne, darum zeigt er
## seine Laune über große Bewegungen (docs/STORY.md): erst klatscht er, dann läuft er unruhig hin und
## her, am Ende tobt er mit erhobenen Armen.

enum Mood { PLEASED, NERVOUS, FURIOUS, BEATEN }

var mood := Mood.PLEASED

var _body: MeshInstance3D
var _time := 0.0
var _excited := 0.0
var _home := Vector3.ZERO


func build() -> void:
	_home = position
	var kit := MeshKit.new()
	var skin := Color(Figures.SKIN[3])
	var robe := Color(Figures.ROYAL)
	var fur := Color("#e6dcc6")
	var gold := Color("#c9a24e")
	gold.a = 0.9
	kit.stack(Vector3.ZERO, [[0.02, 0.42, 0.42], [0.12, 0.4, 0.4], [0.7, 0.32, 0.28], [1.05, 0.27, 0.22], [1.32, 0.25, 0.17], [1.45, 0.09, 0.08]], 10, robe, MeshKit.Part.CLOTH, Basis(), [fur, robe, robe.lightened(0.05), robe, robe])
	kit.stack(Vector3.ZERO, [[1.24, 0.33, 0.24], [1.36, 0.3, 0.22], [1.47, 0.12, 0.12]], 10, fur)
	kit.box(Vector3(0.0, 0.8, -0.27), Vector3(0.12, 1.1, 0.03), gold, MeshKit.Part.CLOTH, Basis(Vector3.RIGHT, -0.1))
	Figures._head(kit, skin)
	kit.stack(Vector3(0.0, 1.48, -0.055), [[-0.09, 0.02, 0.02], [0.0, 0.07, 0.06], [0.06, 0.08, 0.055]], 7, Color("#8d8577"))
	kit.stack(Vector3(0.0, 1.55, 0.05), [[0.0, 0.09, 0.07], [0.13, 0.105, 0.085]], 7, Color("#8d8577"))
	kit.stack(Vector3(0.0, 1.7, 0.0), [[0.0, 0.112, 0.128], [0.075, 0.122, 0.138]], 9, gold)
	for s in 7:
		var angle := TAU * s / 7.0
		var dir := Vector3(cos(angle) * 0.115, 0.0, sin(angle) * 0.13)
		kit.limb(Vector3(0.0, 1.76, 0.0) + dir, Vector3(0.0, 1.88, 0.0) + dir * 1.1, 0.028, 0.004, gold, MeshKit.Part.BODY, 4)
	for side: float in [-1.0, 1.0]:
		var part := MeshKit.Part.ARM_R if side > 0.0 else MeshKit.Part.ARM_L
		kit.limb(Vector3(0.25 * side, 1.36, 0.0), Vector3(0.31 * side, 1.08, -0.02), 0.085, 0.08, robe, part)
		kit.limb(Vector3(0.31 * side, 1.08, -0.02), Vector3(0.24 * side, 0.86, -0.14), 0.075, 0.1, robe.darkened(0.1), part)
		kit.ball(Vector3(0.24 * side, 0.82, -0.16), Vector3(0.045, 0.055, 0.05), skin, part, 6, 4)
	_body = MeshInstance3D.new()
	_body.mesh = kit.build(Figures.material())
	_body.scale = Vector3.ONE * 1.15
	_body.extra_cull_margin = 1.0
	add_child(_body)
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF


## Etwas Aufregendes ist passiert (Kills, Geschenke): kurz stärker bewegen.
func react(amount: float) -> void:
	_excited = clampf(_excited + amount, 0.0, 1.0)


func _process(delta: float) -> void:
	if _body == null:
		return
	_time += delta
	_excited = move_toward(_excited, 0.0, delta * 0.5)
	var arms := 0.0
	var walk := 0.0
	var offset := Vector3.ZERO
	var turn := 0.0
	match mood:
		Mood.PLEASED: # klatscht gemessen
			arms = 1.15 + sin(_time * (5.0 + 6.0 * _excited)) * (0.08 + 0.14 * _excited)
		Mood.NERVOUS: # läuft an der Brüstung hin und her
			var pace := sin(_time * 0.7)
			offset.x = pace * 1.9
			turn = -PI * 0.5 * signf(cos(_time * 0.7)) * 0.8
			walk = absf(cos(_time * 0.7))
			arms = 0.3 + 0.8 * _excited
		Mood.FURIOUS: # brüllt und fuchtelt
			arms = 2.3 + sin(_time * 9.0) * 0.45
			offset.y = absf(sin(_time * 5.0)) * 0.1
			offset.x = sin(_time * 1.3) * 0.5
		Mood.BEATEN: # sinkt zusammen, Hände vors Gesicht
			arms = 2.0
			offset.y = -0.45
	position = _home + offset
	_body.rotation.y = lerp_angle(_body.rotation.y, turn, minf(1.0, delta * 5.0))
	_body.rotation.x = lerpf(_body.rotation.x, -0.45 if mood == Mood.BEATEN else 0.0, minf(1.0, delta * 3.0))
	_body.set_instance_shader_parameter(&"gait", Vector4(_time * 6.0, walk * 0.5, arms, 0.3))
