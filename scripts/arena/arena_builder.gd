extends Node3D
## Baut die Arena aus den Werten in data/balance.json (KONZEPT §3 "Arena"):
## ovaler Sandboden, geschlossener Mauerring, 4 normale Tore + 1 Riesentor, Säulen (alles mit Kollision).
## Ränge, Publikum, Fackeln und Königsloge (nur Optik) baut colosseum.gd, erreichbar über "colosseum".
##
## Himmelsrichtungen: Norden = −Z (Blickrichtung beim Start), Osten = +X.
## Winkel auf der Ellipse: 0° = Osten, 90° = Süden, 180° = Westen, 270° = Norden.

var _half_x: float # halbe Länge (Ost–West)
var _half_z: float # halbe Breite (Nord–Süd)
var colosseum: Colosseum


func _ready() -> void:
	_half_x = Balance.get_float("arena.half_length_x")
	_half_z = Balance.get_float("arena.half_width_z")
	_build_floor()
	_build_wall()
	for gate in Balance.get_array("arena.gates"):
		_build_gate(gate)
	for pillar in Balance.get_array("arena.pillars"):
		_build_pillar(pillar)
	colosseum = Colosseum.new()
	colosseum.name = "Colosseum"
	add_child(colosseum)
	colosseum.build(self)


## Liegt der Punkt innerhalb der Mauer-Innenseite?
func is_inside(pos: Vector3) -> bool:
	return pow(pos.x / _half_x, 2.0) + pow(pos.z / _half_z, 2.0) < 1.0


## Halbe Länge (x) und halbe Breite (y = z-Richtung) der Arena bis zur Mauer-Innenseite.
func get_half_size() -> Vector2:
	return Vector2(_half_x, _half_z)


## Spawn-Punkte vor den normalen Toren (ohne Riesentor), "inset" Meter in der Arena.
func get_spawn_points(inset: float) -> Array[Vector3]:
	var points: Array[Vector3] = []
	for gate in Balance.get_array("arena.gates"):
		if bool(gate.get("boss", false)):
			continue
		var angle := deg_to_rad(float(gate["angle_deg"]))
		points.append(ellipse_point(angle) + inward_normal(angle) * inset)
	return points


## Wie get_spawn_points, aber mit Namen: "east", "southeast", ... (Tor-Name ohne "Gate", klein).
## Für die Wellen in data/waves.csv.
func get_spawn_points_by_name(inset: float) -> Dictionary:
	var points := {}
	for gate in Balance.get_array("arena.gates"):
		if bool(gate.get("boss", false)):
			continue
		var angle := deg_to_rad(float(gate["angle_deg"]))
		points[String(gate["name"]).trim_prefix("Gate").to_lower()] = ellipse_point(angle) + inward_normal(angle) * inset
	return points


## Säulen als Kreise für die Gegner-Bewegung: Vector3(x, z, Radius).
func get_pillar_circles() -> Array[Vector3]:
	var circles: Array[Vector3] = []
	var radius := Balance.get_float("arena.pillar_radius")
	for pillar in Balance.get_array("arena.pillars"):
		circles.append(Vector3(float(pillar["x"]), float(pillar["z"]), radius))
	return circles


## Punkt auf der Ellipse. "grow" schiebt den Punkt nach außen (für die Mauermitte).
func ellipse_point(angle: float, grow: float = 0.0) -> Vector3:
	return Vector3((_half_x + grow) * cos(angle), 0.0, (_half_z + grow) * sin(angle))


## Richtung von der Mauer in die Arena hinein (Länge 1).
func inward_normal(angle: float) -> Vector3:
	var p := ellipse_point(angle)
	return -Vector3(p.x / (_half_x * _half_x), 0.0, p.z / (_half_z * _half_z)).normalized()


func _build_floor() -> void:
	var margin := Balance.get_float("arena.floor_margin")
	var thickness := Balance.get_float("arena.floor_thickness")
	var size := Vector3((_half_x + margin) * 2.0, thickness, (_half_z + margin) * 2.0)
	var body := StaticBody3D.new()
	body.name = "Floor"
	add_child(body)
	# Oberkante des Bodens liegt genau auf Höhe 0.
	Greybox.add_box(body, size, Transform3D(Basis(), Vector3(0.0, -thickness * 0.5, 0.0)), _sand_material(), true)


## Sand mit Flecken, Körnung und Rillen (Shader), damit man beim Laufen die Bewegung am Boden sieht.
func _sand_material() -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://shaders/sand.gdshader")
	mat.set_shader_parameter(&"sand", Balance.get_color("look.floor_color"))
	mat.set_shader_parameter(&"half_size", Vector2(_half_x, _half_z))
	return mat


## Mauerring aus vielen geraden Stücken entlang der Ellipse.
func _build_wall() -> void:
	var segments := Balance.get_int("arena.wall_segments")
	var height := Balance.get_float("arena.wall_height")
	var thickness := Balance.get_float("arena.wall_thickness")
	var mat := Colosseum.stone(Balance.get_color("look.wall_color"), 0)
	var body := StaticBody3D.new()
	body.name = "Wall"
	add_child(body)
	for i in segments:
		var p0 := ellipse_point(TAU * i / segments, thickness * 0.5)
		var p1 := ellipse_point(TAU * (i + 1) / segments, thickness * 0.5)
		var along := p1 - p0
		# Etwas länger als nötig, damit an den Knicken keine Lücken entstehen.
		var length := along.length() + thickness * 0.5
		var center := (p0 + p1) * 0.5 + Vector3.UP * height * 0.5
		var xform := Transform3D(Basis(Vector3.UP, atan2(-along.z, along.x)), center)
		Greybox.add_box(body, Vector3(length, height, thickness), xform, mat, true)


## Tor = dunkle Öffnung mit Rahmen an der Mauer-Innenseite (nur Optik, die Mauer dahinter ist zu).
## Ist das Tor höher als die Mauer (Riesentor), steht dahinter ein Torturm.
func _build_gate(gate: Dictionary) -> void:
	var angle := deg_to_rad(float(gate["angle_deg"]))
	var width := float(gate["width"])
	var height := float(gate["height"])
	var post := Balance.get_float("arena.gate_frame_width")
	var depth := Balance.get_float("arena.gate_frame_depth")
	var wall_height := Balance.get_float("arena.wall_height")
	var wall_thickness := Balance.get_float("arena.wall_thickness")

	# Eigenes Koordinatensystem pro Tor: X = entlang der Mauer, Z = in die Arena hinein.
	var inward := inward_normal(angle)
	var along := Vector3(inward.z, 0.0, -inward.x)
	var root := Node3D.new()
	root.name = String(gate["name"])
	root.transform = Transform3D(Basis(along, Vector3.UP, inward), ellipse_point(angle))
	add_child(root)

	var frame_mat := Colosseum.stone(Balance.get_color("look.gate_frame_color"), 1, Vector2(0.6, 0.5))
	# Dunkel und ohne Licht: Gegner tauchen daraus auf wie aus einem Gang.
	var opening_mat := StandardMaterial3D.new()
	opening_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	opening_mat.albedo_color = Color("#0c0908")
	var frame_height := height + post
	# Beim breiten Riesentor wölbt sich die Mauer etwas vor, darum steht die Öffnung weiter vorne.
	var front := 0.25 if frame_height > wall_height else 0.0
	Greybox.add_box(root, Vector3(width, height, depth * 0.25), Transform3D(Basis(), Vector3(0.0, height * 0.5, depth * 0.125 + front)), opening_mat)
	Greybox.add_box(root, Vector3(post, frame_height, depth), Transform3D(Basis(), Vector3(-(width + post) * 0.5, frame_height * 0.5, depth * 0.5)), frame_mat)
	Greybox.add_box(root, Vector3(post, frame_height, depth), Transform3D(Basis(), Vector3((width + post) * 0.5, frame_height * 0.5, depth * 0.5)), frame_mat)
	Greybox.add_box(root, Vector3(width + post * 2.0, post, depth), Transform3D(Basis(), Vector3(0.0, height + post * 0.5, depth * 0.5)), frame_mat)

	if frame_height > wall_height:
		var tower_height := frame_height + Balance.get_float("arena.gate_tower_extra_height")
		var tower_width := width + post * 2.0 + Balance.get_float("arena.gate_tower_margin") * 2.0
		var tower_depth := wall_thickness * 1.5
		var wall_mat := Colosseum.stone(Balance.get_color("look.wall_color"), 1)
		Greybox.add_box(root, Vector3(tower_width, tower_height, tower_depth), Transform3D(Basis(), Vector3(0.0, tower_height * 0.5, -tower_depth * 0.5)), wall_mat)


func _build_pillar(pillar: Dictionary) -> void:
	var radius := Balance.get_float("arena.pillar_radius")
	var height := Balance.get_float("arena.pillar_height")
	var body := StaticBody3D.new()
	body.name = "Pillar"
	body.position = Vector3(float(pillar["x"]), 0.0, float(pillar["z"]))
	add_child(body)

	var cylinder := CylinderMesh.new()
	cylinder.top_radius = radius
	cylinder.bottom_radius = radius
	cylinder.height = height
	var mesh_instance := MeshInstance3D.new()
	mesh_instance.mesh = cylinder
	mesh_instance.material_override = Colosseum.stone(Balance.get_color("look.pillar_color"), 2, Vector2(1.25, 0.9))
	mesh_instance.position.y = height * 0.5
	body.add_child(mesh_instance)
	# Sockel und Kapitell (nur Optik)
	for part: Array in [[Vector3(radius * 2.5, 0.35, radius * 2.5), 0.175], [Vector3(radius * 2.4, 0.4, radius * 2.4), height - 0.1], [Vector3(radius * 2.9, 0.25, radius * 2.9), height + 0.2]]:
		Greybox.add_box(body, part[0], Transform3D(Basis(), Vector3(0.0, part[1], 0.0)), Colosseum.stone(Balance.get_color("look.pillar_color"), 1, Vector2(3.0, 3.0)))

	var shape := CylinderShape3D.new()
	shape.radius = radius
	shape.height = height
	var collision := CollisionShape3D.new()
	collision.shape = shape
	collision.position.y = height * 0.5
	body.add_child(collision)
