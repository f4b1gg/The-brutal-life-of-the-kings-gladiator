class_name GroundFx
extends Node3D
## Alles, was über den Sand läuft oder in ihn einschlägt: goldene Druckwellen (Konter, Parade), der
## Erdspalt des Hammers mit Felszacken, Risse im Boden und Blitze. Nur Optik, die Treffer rechnet
## ShockWaves bzw. HammerMoves. Gehört zu CombatFx.

const ROCKS := 140
const CRACKS := 60
const BOLTS := 22
const WAVES := 18

var _wave_mesh: ArrayMesh
var _waves: Array[Dictionary] = [] # {"node", "material", "wave" (von ShockWaves) oder "speed", "range", "front", "fade"}
var _spare_waves: Array[MeshInstance3D] = []
var _discs: Array[MeshInstance3D] = []
var _rocks: MultiMesh
var _rock_data: Array[Dictionary] = []
var _next_rock := 0
var _cracks: MultiMesh
var _crack_material: ShaderMaterial
var _next_crack := 0
var _bolts: Array[MeshInstance3D] = []
var _bolt_left := PackedFloat32Array()
var _next_bolt := 0
var _light: OmniLight3D
var _clock := 0.0
var _fx: CombatFx


func setup(fx: CombatFx) -> void:
	_fx = fx
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	_wave_mesh = _build_wave_mesh()
	for k in WAVES:
		var node := MeshInstance3D.new()
		node.mesh = _wave_mesh
		var material := ShaderMaterial.new()
		material.shader = preload("res://shaders/ground_wave.gdshader")
		node.material_override = material
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		node.visible = false
		add_child(node)
		_spare_waves.append(node)
	_create_rocks()
	_create_cracks()
	for k in BOLTS:
		var bolt := MeshInstance3D.new()
		bolt.mesh = _bolt_mesh(k)
		bolt.material_override = _bolt_material()
		bolt.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		bolt.visible = false
		add_child(bolt)
		_bolts.append(bolt)
		_bolt_left.append(0.0)
	_light = OmniLight3D.new()
	_light.omni_range = 11.0
	_light.light_energy = 0.0
	_light.shadow_enabled = false
	add_child(_light)


func clear() -> void:
	if _light == null:
		return # noch nicht aufgebaut
	for k in range(_waves.size() - 1, -1, -1):
		_end_wave(k)
	for k in ROCKS:
		_rock_data[k]["age"] = 100.0
		_rocks.set_instance_transform(k, Transform3D(Basis.from_scale(Vector3.ONE * 0.001), Vector3(0.0, -5.0, 0.0)))
	for k in CRACKS:
		_cracks.set_instance_custom_data(k, Color(0.0, -1000.0, 0.0, 0.0))
	for k in BOLTS:
		_bolt_left[k] = 0.0
		_bolts[k].visible = false
	_light.light_energy = 0.0


# --- Druckwellen ---

## Welle von ShockWaves: Das Bild folgt der echten Front, was leuchtet, trifft auch.
func show_wave(wave: Dictionary) -> void:
	if wave["kind"] == "fissure":
		_waves.append({"wave": wave, "last": 0.0, "fade": 1.0})
		return
	if wave["kind"] == "disc":
		_waves.append({"wave": wave, "disc": _take_disc()})
		return
	var center: Vector2 = wave["center"]
	var dir: Vector2 = wave["dir"]
	var entry := _take_wave(Vector3(center.x, 0.0, center.y), dir, wave["arc"], wave.get("color", Color(1.0, 0.66, 0.2)))
	if not entry.is_empty():
		entry["wave"] = wave
		if wave["kind"] == "legion":
			entry["fade"] = 0.5 # die Schilde sind das Bild, der Ring nur ein Schein darunter
		if wave["kind"] == "counter" or wave["kind"] == "nova":
			_flash(Vector3(center.x, 1.2, center.y) + Vector3(dir.x, 0.0, dir.y) * 2.0, Color(1.0, 0.7, 0.3), 9.0)


## Ein Ring, der sich von selbst ausbreitet (Parade, Himmelsfall): rein zur Schau.
func ring(center: Vector3, radius: float, seconds: float, color: Color) -> void:
	var entry := _take_wave(center, Vector2.UP, 360.0, color)
	if not entry.is_empty():
		entry["speed"] = radius / maxf(0.05, seconds)
		entry["range"] = radius
		entry["front"] = 0.0


## Druckwelle nur nach vorne (Schrei des Riesen): Kegel von arc_deg Grad in Richtung "dir".
func cone(center: Vector3, dir: Vector3, arc_deg: float, radius: float, seconds: float, color: Color) -> void:
	var entry := _take_wave(center, Vector2(dir.x, dir.z), arc_deg, color)
	if not entry.is_empty():
		entry["speed"] = radius / maxf(0.05, seconds)
		entry["range"] = radius
		entry["front"] = 0.0


func _take_wave(center: Vector3, dir: Vector2, arc_deg: float, color: Color) -> Dictionary:
	if _spare_waves.is_empty():
		return {}
	var node: MeshInstance3D = _spare_waves.pop_back()
	node.position = Vector3(center.x, 0.03, center.z)
	node.rotation = Vector3(0.0, atan2(-dir.x, -dir.y), 0.0)
	node.scale = Vector3(0.01, 1.0, 0.01)
	node.visible = true
	var material := node.material_override as ShaderMaterial
	material.set_shader_parameter(&"tint", color)
	material.set_shader_parameter(&"half_arc", 100.0 if arc_deg >= 359.0 else deg_to_rad(arc_deg) * 0.5)
	material.set_shader_parameter(&"fade", 1.0)
	var entry := {"node": node, "material": material, "fade": 1.0}
	_waves.append(entry)
	return entry


## Geisterschild (Karte Twin Shields): durchscheinender Schild, der mit seiner Welle mitfliegt.
func _take_disc() -> MeshInstance3D:
	for disc in _discs:
		if not disc.visible:
			disc.visible = true
			return disc
	var disc := MeshInstance3D.new()
	disc.mesh = WeaponModels.flying_shield()
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	material.albedo_color = Color(0.45, 0.65, 1.0, 0.55)
	disc.material_override = material
	disc.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(disc)
	_discs.append(disc)
	return disc


func _end_wave(k: int) -> void:
	if _waves[k].has("disc"):
		(_waves[k]["disc"] as MeshInstance3D).visible = false
	if _waves[k].has("node"):
		var node: MeshInstance3D = _waves[k]["node"]
		node.visible = false
		_spare_waves.append(node)
	_waves.remove_at(k)


func _process(delta: float) -> void:
	_clock += delta
	if _crack_material != null:
		_crack_material.set_shader_parameter(&"now", _clock)
	for k in range(_waves.size() - 1, -1, -1):
		_update_wave(k, delta)
	_update_rocks(delta)
	for k in BOLTS:
		if _bolt_left[k] > 0.0:
			_bolt_left[k] -= delta
			_bolts[k].visible = _bolt_left[k] > 0.0 and fmod(_bolt_left[k], 0.07) > 0.018 # flackert
	_light.light_energy = move_toward(_light.light_energy, 0.0, delta * 34.0)


func _update_wave(k: int, delta: float) -> void:
	var entry := _waves[k]
	var front: float
	var reach: float
	if entry.has("wave"):
		var wave: Dictionary = entry["wave"]
		front = lerpf(wave["before"], wave["front"], Engine.get_physics_interpolation_fraction())
		if wave["front"] >= wave["range"]:
			front = wave["range"]
		reach = wave["range"]
		if wave["kind"] == "disc":
			var disc: MeshInstance3D = entry["disc"]
			var at: Vector2 = wave["center"] + (wave["dir"] as Vector2) * front
			disc.position = Vector3(at.x, 1.3, at.y)
			disc.rotate_y(delta * 20.0)
			if front >= reach:
				_end_wave(k)
			return
		if wave["kind"] == "fissure":
			_grow_fissure(entry, wave)
			if front >= reach:
				_waves.remove_at(k)
			return
	else:
		entry["front"] += entry["speed"] * delta
		front = minf(entry["front"], entry["range"])
		reach = entry["range"]
	var node: MeshInstance3D = entry["node"]
	node.scale = Vector3(maxf(0.01, front), lerpf(1.5, 0.7, front / reach), maxf(0.01, front))
	if front >= reach:
		entry["fade"] -= delta * 5.0
		if entry["fade"] <= 0.0:
			_end_wave(k)
			return
	(entry["material"] as ShaderMaterial).set_shader_parameter(&"fade", entry["fade"] * lerpf(1.0, 0.55, front / reach))


# --- Erdspalt: Felszacken schießen nacheinander aus dem Boden ---

func _grow_fissure(entry: Dictionary, wave: Dictionary) -> void:
	var center: Vector2 = wave["center"]
	var dir: Vector2 = wave["dir"]
	while entry["last"] < wave["front"]:
		entry["last"] += 0.42
		# Zacken links und rechts vom Spalt, abwechselnd, dazwischen glüht der Riss.
		entry["side"] = -float(entry.get("side", 1.0))
		var way := float(entry["last"])
		var spread := float(wave["width"]) * lerpf(0.5, 1.0, minf(1.0, way / 4.0))
		var at := center + dir * way + dir.orthogonal() * float(entry["side"]) * spread * randf_range(0.75, 1.15)
		rock(Vector3(at.x, 0.0, at.y), randf_range(0.6, 1.15))
		if randf() < 0.4:
			var middle := center + dir * way
			crack(Vector3(middle.x, 0.0, middle.y), 2.6, 1.0)
			_fx.dirt(Vector3(middle.x, 0.0, middle.y), 7, 0.9)
		_fx.puff(Vector3(at.x, 0.0, at.y), 2, 1.3)


func rock(pos: Vector3, size: float) -> void:
	_rock_data[_next_rock] = {"pos": pos, "size": size, "age": 0.0, "turn": Basis.from_euler(Vector3(randf_range(-0.35, 0.35), randf() * TAU, randf_range(-0.35, 0.35)))}
	_next_rock = (_next_rock + 1) % ROCKS


func _update_rocks(delta: float) -> void:
	for k in ROCKS:
		var data := _rock_data[k]
		if data["age"] > 2.2:
			continue
		data["age"] += delta
		var age: float = data["age"]
		var up := minf(1.0, age / 0.07)
		var gone := smoothstep(1.3, 2.1, age)
		var size: float = data["size"]
		if age > 2.2:
			size = 0.001
		_rocks.set_instance_transform(k, Transform3D((data["turn"] as Basis).scaled(Vector3.ONE * size), (data["pos"] as Vector3) + Vector3.UP * (-1.0 * size * (1.0 - up) - 1.0 * size * gone)))


# --- Risse und Blitze ---

## Risse im Sand, size = Durchmesser in Metern, glow = so stark glühen sie am Anfang (0 bis 1).
func crack(pos: Vector3, size: float, glow := 0.0) -> void:
	_cracks.set_instance_transform(_next_crack, Transform3D(Basis(Vector3.UP, randf() * TAU).scaled(Vector3(size, 1.0, size)), Vector3(pos.x, 0.03 + 0.0004 * _next_crack, pos.z)))
	_cracks.set_instance_custom_data(_next_crack, Color(randf(), _clock, glow, 0.0))
	_next_crack = (_next_crack + 1) % CRACKS


func bolt(pos: Vector3) -> void:
	var node := _bolts[_next_bolt]
	node.position = pos
	node.rotation.y = randf() * TAU
	node.visible = true
	_bolt_left[_next_bolt] = randf_range(0.16, 0.26)
	_next_bolt = (_next_bolt + 1) % BOLTS
	crack(pos, 2.4, 1.0)
	_flash(pos + Vector3.UP * 1.5, Color(0.75, 0.7, 1.0), 12.0)


func _flash(pos: Vector3, color: Color, energy: float) -> void:
	_light.position = pos
	_light.light_color = color
	_light.light_energy = energy


# --- Aufbau ---

## Ganzer Kreis mit Radius 1: Wand (UV2.x = 0, UV.y = Höhe) und Bodenstreifen (UV2.x = 1).
func _build_wave_mesh() -> ArrayMesh:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var steps := 72
	for part in 2:
		for s in steps:
			for corner: Array in [[0, 0], [1, 0], [1, 1], [0, 0], [1, 1], [0, 1]]:
				var u := float(s + corner[0]) / steps
				var v := float(corner[1])
				var angle := (u - 0.5) * TAU
				var out := Vector3(-sin(angle), 0.0, -cos(angle))
				tool.set_uv(Vector2(u, v))
				tool.set_uv2(Vector2(float(part), 0.0))
				tool.add_vertex(out + Vector3.UP * v if part == 0 else out * lerpf(0.55, 1.0, v) + Vector3.UP * 0.02)
	return tool.commit()


func _create_rocks() -> void:
	var kit := MeshKit.new()
	var stone := Color("#7d6b52")
	kit.stack(Vector3.ZERO, [[-0.35, 0.34, 0.3], [0.25, 0.24, 0.2, 0.05], [0.7, 0.1, 0.12, 0.12], [0.95, 0.01, 0.01, 0.17]], 5, stone)
	kit.stack(Vector3(0.24, 0.0, -0.1), [[-0.3, 0.17, 0.17], [0.3, 0.1, 0.1, -0.05], [0.5, 0.01, 0.01, -0.08]], 5, stone.darkened(0.15))
	_rocks = MultiMesh.new()
	_rocks.transform_format = MultiMesh.TRANSFORM_3D
	_rocks.mesh = kit.build(WeaponModels.world_material(0.0, 0.95))
	_rocks.instance_count = ROCKS
	for k in ROCKS:
		_rock_data.append({"age": 100.0})
	var instance := MultiMeshInstance3D.new()
	instance.multimesh = _rocks
	instance.custom_aabb = AABB(Vector3(-32, -2, -22), Vector3(64, 5, 44))
	add_child(instance)


func _create_cracks() -> void:
	_cracks = MultiMesh.new()
	_cracks.transform_format = MultiMesh.TRANSFORM_3D
	_cracks.use_custom_data = true
	var plane := PlaneMesh.new()
	plane.size = Vector2.ONE
	_crack_material = ShaderMaterial.new()
	_crack_material.shader = preload("res://shaders/crack.gdshader")
	plane.material = _crack_material
	_cracks.mesh = plane
	_cracks.instance_count = CRACKS
	for k in CRACKS:
		_cracks.set_instance_transform(k, Transform3D(Basis.from_scale(Vector3.ONE * 0.001), Vector3(0.0, -5.0, 0.0)))
		_cracks.set_instance_custom_data(k, Color(0.0, -1000.0, 0.0, 0.0))
	var instance := MultiMeshInstance3D.new()
	instance.multimesh = _cracks
	instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	instance.custom_aabb = AABB(Vector3(-32, -1, -22), Vector3(64, 2, 44))
	add_child(instance)


## Gezackter Blitz vom Himmel bis zum Boden mit ein paar Ästen.
func _bolt_mesh(number: int) -> ArrayMesh:
	var random := RandomNumberGenerator.new()
	random.seed = 77 + number
	var kit := MeshKit.new()
	var from := Vector3(random.randf_range(-3.0, 3.0), 26.0, random.randf_range(-3.0, 3.0))
	var steps := 12
	var previous := from
	for s in range(1, steps + 1):
		var share := float(s) / steps
		var at := from.lerp(Vector3.ZERO, share)
		if s < steps:
			at += Vector3(random.randf_range(-0.8, 0.8), 0.0, random.randf_range(-0.8, 0.8)) * (1.0 - share * 0.6)
		kit.limb(previous, at, 0.075, 0.07, Color.WHITE, 0, 4)
		if random.randf() < 0.3:
			var tip := at + Vector3(random.randf_range(-1.8, 1.8), random.randf_range(-2.2, -0.8), random.randf_range(-1.8, 1.8))
			if tip.y > 0.2:
				kit.limb(at, tip, 0.04, 0.012, Color.WHITE, 0, 4)
		previous = at
	return kit.build()


func _bolt_material() -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.albedo_color = Color(2.4, 2.2, 4.0)
	material.disable_fog = true
	return material
