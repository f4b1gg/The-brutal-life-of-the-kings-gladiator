class_name Greybox
extends RefCounted
## Hilfsfunktionen für Graukasten-Formen. Alles wird per Code erzeugt, es gibt keine Asset-Dateien.


## Einfarbiges, mattes Material.
static func material(color: Color) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.roughness = Balance.get_float("look.roughness")
	return mat


## Setzt einen Quader unter "parent". Mit Kollision muss parent ein StaticBody3D sein.
static func add_box(parent: Node3D, size: Vector3, xform: Transform3D, mat: Material, with_collision: bool = false) -> void:
	var box := BoxMesh.new()
	box.size = size
	var mesh_instance := MeshInstance3D.new()
	mesh_instance.mesh = box
	mesh_instance.material_override = mat
	mesh_instance.transform = xform
	parent.add_child(mesh_instance)
	if with_collision:
		var shape := BoxShape3D.new()
		shape.size = size
		var collision := CollisionShape3D.new()
		collision.shape = shape
		collision.transform = xform
		parent.add_child(collision)
