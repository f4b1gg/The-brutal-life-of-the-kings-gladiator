class_name GladiatorModel
extends EnemyFigure
## Der Gladiator des Spielers für Hauptmenü und Narben-Ansicht (im Spiel sieht man nur seine Hände).
## Trägt alle Narben aus Save an den Stellen aus data/scars.csv.

const SCAR_PATH := "res://data/scars.csv"
const ON_SHOULDER := {"rest": Vector3(-50, 142, 54)}

## Alle Narben als Punkte: [{"scar": Dictionary, "part": String, "pos": Vector3, "normal": Vector3}]
var points: Array[Dictionary] = []

var _scar_mesh: MeshInstance3D


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	_seed = 0.2
	_poses = ON_SHOULDER
	_body = _add_mesh("Body", Figures.body("gladiator", 0), self)
	_arm = Node3D.new()
	_arm.position = Figures.SHOULDER
	add_child(_arm)
	_weapon = _add_mesh("Weapon", Figures.weapon_arm("gladiator", 0), _arm)
	_scar_mesh = MeshInstance3D.new()
	add_child(_scar_mesh)
	reset()
	refresh()


func _process(delta: float) -> void:
	animate(delta, 0.0)


## Narben neu aufbauen (nach einem Tod).
func refresh() -> void:
	points.clear()
	var faces := Figures.body("gladiator", 0).get_faces()
	var slots := _read_slots()
	var used := {}
	var kit := MeshKit.new()
	for scar: Dictionary in Save.scars:
		var slot := int(used.get(scar["type"], 0)) + 1
		used[scar["type"]] = slot
		var place: Dictionary = slots.get("%s%d" % [scar["type"], slot], {})
		if place.is_empty():
			continue
		var angle := deg_to_rad(place["angle"])
		var out := Vector3(sin(angle), 0.0, -cos(angle))
		var hit := surface(faces, place["axis"], out)
		points.append({"scar": scar, "part": place["part"], "pos": hit[0], "normal": hit[1]})
		draw_scar(kit, scar["type"], hit[0], hit[1], place["length"], deg_to_rad(place["tilt"]))
	_scar_mesh.mesh = kit.build(Figures.material()) if not points.is_empty() else null


## Äußerster Punkt der Haut in Richtung "out" von der Achse aus gesehen.
static func surface(faces: PackedVector3Array, axis: Vector3, out: Vector3) -> Array:
	var best := axis + out * 0.1
	var normal := out
	var far := -1.0
	for f in range(0, faces.size(), 3):
		var hit: Variant = Geometry3D.ray_intersects_triangle(axis, out, faces[f], faces[f + 1], faces[f + 2])
		if hit != null and (hit as Vector3).distance_to(axis) > far and (hit as Vector3).distance_to(axis) < 0.4:
			best = hit
			far = best.distance_to(axis)
			normal = (faces[f + 1] - faces[f]).cross(faces[f + 2] - faces[f]).normalized()
	if normal.dot(out) < 0.0:
		normal = -normal
	return [best, normal]


static func draw_scar(kit: MeshKit, type: String, pos: Vector3, normal: Vector3, length: float, tilt: float) -> void:
	var side := Vector3.UP.cross(normal).normalized()
	var up := normal.cross(side).normalized()
	var along := (up * cos(tilt) + side * sin(tilt)).normalized()
	var across := normal.cross(along).normalized()
	var flesh := Color("#8c2f28")
	if type == "mage": # Brandnarbe: dunkle, geschmolzene Flecken
		for k in 6:
			var spread := (side * cos(TAU * k / 5.0) + up * sin(TAU * k / 5.0)) * length * (0.55 if k < 5 else 0.0)
			kit.ball(pos + spread, Vector3.ONE * length * (0.42 if k < 5 else 0.6) * 0.62, Color("#5e2a26") if k % 2 == 0 else Color("#a3483a"), MeshKit.Part.BODY, 6, 3)
		return
	var basis := Basis(across, along, normal)
	if type == "spear" or type == "archer": # Stich: Loch mit Kreuzschnitt
		kit.ball(pos, Vector3.ONE * 0.016, Color("#4a1512"), MeshKit.Part.BODY, 6, 3)
	var width := 0.026 if type == "giant" else 0.015
	for piece in 5: # Schnitt in Stücken, zur Spitze hin schmaler
		var t := (piece - 2) / 2.0
		kit.box(pos + along * t * length * 0.4, Vector3(width * (1.0 - 0.6 * absf(t)), length * 0.22, 0.014), flesh.lightened(0.12 * (piece % 2)), MeshKit.Part.BODY, basis)
	for stitch in 3: # Naht
		kit.box(pos + along * (stitch - 1) * length * 0.27 + normal * 0.004, Vector3(width * 2.8, 0.007, 0.012), Color("#2a1512"), MeshKit.Part.BODY, basis)


func _read_slots() -> Dictionary:
	var slots := {}
	var file := FileAccess.open(SCAR_PATH, FileAccess.READ)
	file.get_csv_line()
	while not file.eof_reached():
		var row := file.get_csv_line()
		if row.size() < 9:
			continue
		slots[row[0] + row[1]] = {"part": row[2], "axis": Vector3(float(row[3]), float(row[5]), float(row[4])), "angle": float(row[6]), "length": float(row[7]), "tilt": float(row[8])}
	return slots
