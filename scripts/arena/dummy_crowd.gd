extends Node3D
## NUR FÜR M0: Stehende Gegner-Attrappen in Gegnergröße (Kopf auf ca. 1,7 m).
## Damit lässt sich prüfen, dass man über die Köpfe der Menge auf die Magier dahinter blickt.
## Wird in M1 durch echte Gegner ersetzt.


func _ready() -> void:
	var rows := Balance.get_int("m0_dummies.recruit_rows")
	var columns := Balance.get_int("m0_dummies.recruit_columns")
	var spacing := Balance.get_float("m0_dummies.recruit_spacing")
	var first_row_z := Balance.get_float("m0_dummies.first_row_z")
	var recruit_mat := Greybox.material(Balance.get_color("look.recruit_color"))
	for row in rows:
		# Jede zweite Reihe ist um eine halbe Lücke versetzt, wie in einer echten Menge.
		var shift := spacing * 0.5 * (row % 2)
		for column in columns:
			var x := (column - (columns - 1) * 0.5) * spacing + shift
			_spawn_dummy(Vector3(x, 0.0, first_row_z - row * spacing), recruit_mat)

	var mage_count := Balance.get_int("m0_dummies.mage_count")
	var mage_spacing := Balance.get_float("m0_dummies.mage_spacing")
	var mage_mat := Greybox.material(Balance.get_color("look.mage_color"))
	for i in mage_count:
		var x := (i - (mage_count - 1) * 0.5) * mage_spacing
		_spawn_dummy(Vector3(x, 0.0, Balance.get_float("m0_dummies.mage_row_z")), mage_mat)


func _spawn_dummy(pos: Vector3, mat: Material) -> void:
	var body_radius := Balance.get_float("enemy_size.body_radius")
	var body_height := Balance.get_float("enemy_size.body_height")
	var head_radius := Balance.get_float("enemy_size.head_radius")

	var dummy := StaticBody3D.new()
	dummy.name = "Dummy"
	dummy.position = pos
	add_child(dummy)

	var capsule := CapsuleMesh.new()
	capsule.radius = body_radius
	capsule.height = body_height
	var body_mesh := MeshInstance3D.new()
	body_mesh.mesh = capsule
	body_mesh.material_override = mat
	body_mesh.position.y = body_height * 0.5
	dummy.add_child(body_mesh)

	var sphere := SphereMesh.new()
	sphere.radius = head_radius
	sphere.height = head_radius * 2.0
	var head_mesh := MeshInstance3D.new()
	head_mesh.mesh = sphere
	head_mesh.material_override = mat
	head_mesh.position.y = Balance.get_float("enemy_size.head_center_height")
	dummy.add_child(head_mesh)

	var shape := CapsuleShape3D.new()
	shape.radius = body_radius
	shape.height = body_height
	var collision := CollisionShape3D.new()
	collision.shape = shape
	collision.position.y = body_height * 0.5
	dummy.add_child(collision)
