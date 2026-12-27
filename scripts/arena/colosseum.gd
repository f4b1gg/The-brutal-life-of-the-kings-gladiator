class_name Colosseum
extends Node3D
## Alles, was die Arena nach Kolosseum aussehen lässt: Ränge mit tausenden Zuschauern, Säulengang,
## Banner, Fackeln, Fallgitter in den Toren und die Königsloge über dem Riesentor.
## Nur Optik: Kollision, Tore und Maße kommen weiter aus arena_builder.gd.
## Das Publikum reagiert über cheer(): Kills, Paraden und Geschenke heben die Stimmung.

## Ein Fallgitter geht hoch.
signal gate_opened(world_pos: Vector3)

const ROWS := 13
const ROW_DEPTH := 1.15
const ROW_HEIGHT := 0.72
const FIRST_ROW_OUT := 1.7
const FIRST_ROW_Y := 5.35
const SEGMENTS := 96
const SEAT_WIDTH := 0.72
const SECTORS := 8
const LOGE_HALF_ANGLE := 0.2 # so breit ist die Lücke in den Rängen über dem Riesentor (Bogenmaß)
const CLOTHES: Array[String] = ["#c9b996", "#b5a27d", "#a8593f", "#7d6a4a", "#8a8f7a", "#6f7f8c", "#9b7a5a", "#d8cfb8", "#8c5a4a", "#5f6b58", "#7a5f7f"]
const SKIN: Array[String] = ["#c08a63", "#9c6a48", "#7a4f35", "#d2a07a"]

## Aktuelle Stimmung des Publikums (0 = still, 1 = tobt).
var mood := 0.12
var king: King

var _arena: Node
var _crowd_material: ShaderMaterial
var _flame_material: ShaderMaterial
var _lights: Array[OmniLight3D] = []
var _grates := {} # Tor-Name ("east", ..., "giant") -> {"node", "open", "height"}
var _rng := RandomNumberGenerator.new()


static func stone(color: Color, mode: int, block := Vector2(1.25, 0.55)) -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://shaders/stone.gdshader")
	mat.set_shader_parameter(&"albedo", color)
	mat.set_shader_parameter(&"mode", mode)
	mat.set_shader_parameter(&"block", block)
	return mat


func build(arena: Node) -> void:
	_arena = arena
	_rng.seed = 7
	_build_stands()
	_build_crowd()
	_build_arcade()
	_build_banners()
	_build_gates()
	_build_loge()


## Hebt die Stimmung um "amount" (höchstens bis 1). Sie sinkt danach von selbst wieder.
func cheer(amount: float) -> void:
	mood = clampf(mood + amount, 0.0, 1.0)


## Fallgitter hochziehen (ein Gegner kommt heraus). Schließt sich nach kurzer Zeit wieder.
func open_gate(gate: String, seconds := 1.4) -> void:
	if _grates.has(gate):
		if _grates[gate]["open"] <= 0.0:
			gate_opened.emit((_grates[gate]["node"] as Node3D).global_position)
		_grates[gate]["open"] = maxf(_grates[gate]["open"], seconds)


## Fackellicht (0 = Tag, 1 = Nacht).
func set_torches(power: float) -> void:
	for light in _lights:
		light.light_energy = 0.6 + 3.4 * power
	_crowd_material.set_shader_parameter(&"glow", 0.05 * power)


func _process(delta: float) -> void:
	mood = move_toward(mood, 0.12, delta * 0.16)
	_crowd_material.set_shader_parameter(&"cheer", mood)
	for gate: String in _grates:
		var entry: Dictionary = _grates[gate]
		entry["open"] = maxf(0.0, entry["open"] - delta)
		var node: Node3D = entry["node"]
		var goal: float = entry["height"] * 0.94 if entry["open"] > 0.0 else 0.0
		node.position.y = move_toward(node.position.y, goal, delta * (9.0 if goal > 0.0 else 3.5))


func _near_loge(angle: float, half := LOGE_HALF_ANGLE) -> bool:
	return absf(wrapf(angle - PI * 1.5, -PI, PI)) < half


# --- Ränge und Publikum ---

func _build_stands() -> void:
	var kit := MeshKit.new()
	var tread := Color("#cfc6b6")
	var riser := Color("#a79c8b")
	for s in SEGMENTS:
		var a0 := TAU * s / SEGMENTS
		var a1 := TAU * (s + 1) / SEGMENTS
		if _near_loge((a0 + a1) * 0.5):
			continue
		var stairs := s % 12 == 5
		for r in ROWS:
			var near := FIRST_ROW_OUT + ROW_DEPTH * r
			var y := FIRST_ROW_Y + ROW_HEIGHT * r
			var below := y - ROW_HEIGHT if r > 0 else 4.0
			var p0: Vector3 = _arena.ellipse_point(a0, near)
			var p1: Vector3 = _arena.ellipse_point(a1, near)
			var q0: Vector3 = _arena.ellipse_point(a0, near + ROW_DEPTH)
			var q1: Vector3 = _arena.ellipse_point(a1, near + ROW_DEPTH)
			var up := Vector3.UP * y
			var inside := (q0 + q1) * 0.5 + Vector3.UP * (y - 3.0)
			var shade := 0.18 if stairs else 0.0
			kit.quad(p0 + up, p1 + up, q1 + up, q0 + up, inside, tread.darkened(shade), 0)
			kit.quad(p0 + up, p1 + up, p1 + Vector3.UP * below, p0 + Vector3.UP * below, inside, riser.darkened(shade), 0)
		# Mauerkrone zwischen Arena und erstem Rang
		var c0: Vector3 = _arena.ellipse_point(a0, -0.12)
		var c1: Vector3 = _arena.ellipse_point(a1, -0.12)
		var d0: Vector3 = _arena.ellipse_point(a0, FIRST_ROW_OUT)
		var d1: Vector3 = _arena.ellipse_point(a1, FIRST_ROW_OUT)
		var top := Vector3.UP * 5.12
		var core := (c0 + d1) * 0.5 + Vector3.UP * 3.0
		kit.quad(c0 + top, c1 + top, d1 + top, d0 + top, core, tread, 0)
		kit.quad(c0 + top, c1 + top, c1 + Vector3.UP * 4.8, c0 + Vector3.UP * 4.8, core, tread.lightened(0.1), 0)
		kit.quad(c0 + Vector3.UP * 4.8, c1 + Vector3.UP * 4.8, _arena.ellipse_point(a1, 0.05) + Vector3.UP * 4.8, _arena.ellipse_point(a0, 0.05) + Vector3.UP * 4.8, core + Vector3.UP * 4.0, riser, 0)
	_add(kit.build(stone(Color("#bdb09c"), 0, Vector2(1.4, 0.72))), self)


func _build_crowd() -> void:
	_crowd_material = ShaderMaterial.new()
	_crowd_material.shader = preload("res://shaders/crowd.gdshader")
	var mesh := _spectator_mesh()
	var seats: Array = []
	for k in SECTORS:
		seats.append([])
	for r in ROWS:
		var out := FIRST_ROW_OUT + ROW_DEPTH * (r + 0.55)
		var y := FIRST_ROW_Y + ROW_HEIGHT * r
		var angle := _rng.randf() * 0.02
		while angle < TAU:
			var p: Vector3 = _arena.ellipse_point(angle, out)
			var step := SEAT_WIDTH / maxf(1.0, Vector2(p.x * 0.75, p.z * 1.35).length())
			var segment := int(angle / TAU * SEGMENTS)
			if segment % 12 != 5 and not _near_loge(angle, LOGE_HALF_ANGLE + 0.03) and _rng.randf() < 0.88:
				var inward: Vector3 = _arena.inward_normal(angle)
				var basis := Basis(Vector3.UP, atan2(-inward.x, -inward.z) + _rng.randf_range(-0.25, 0.25))
				var size := _rng.randf_range(0.92, 1.12)
				seats[int(angle / TAU * SECTORS) % SECTORS].append(Transform3D(basis.scaled(Vector3(size, size, size)), p + Vector3.UP * y))
			angle += step * _rng.randf_range(0.9, 1.15)
	for list: Array in seats:
		var multi := MultiMesh.new()
		multi.transform_format = MultiMesh.TRANSFORM_3D
		multi.use_custom_data = true
		multi.mesh = mesh
		multi.instance_count = list.size()
		for k in list.size():
			multi.set_instance_transform(k, list[k])
			var cloth := Color(CLOTHES[_rng.randi() % CLOTHES.size()]).darkened(_rng.randf() * 0.25)
			multi.set_instance_custom_data(k, Color(cloth.r, cloth.g, cloth.b, _rng.randf()))
		var instance := MultiMeshInstance3D.new()
		instance.multimesh = multi
		instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		instance.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
		add_child(instance)


## Ein Zuschauer: Oberkörper im Umhang, Kopf und zwei Arme (sitzt bzw. steht hinter der Kante).
func _spectator_mesh() -> ArrayMesh:
	var kit := MeshKit.new()
	var skin := Color(SKIN[0])
	kit.stack(Vector3.ZERO, [[0.0, 0.24, 0.2], [0.35, 0.21, 0.16], [0.64, 0.22, 0.14], [0.74, 0.08, 0.07]], 6, Color.WHITE)
	kit.stack(Vector3(0.0, 0.88, 0.0), [[-0.13, 0.05, 0.06], [-0.02, 0.095, 0.11], [0.08, 0.08, 0.095]], 6, skin, MeshKit.Part.GLOW)
	kit.stack(Vector3(0.0, 0.88, 0.01), [[0.04, 0.1, 0.115], [0.12, 0.055, 0.065]], 6, Color("#3a281c"), MeshKit.Part.GLOW)
	for side: float in [-1.0, 1.0]:
		kit.limb(Vector3(0.22 * side, 0.62, 0.0), Vector3(0.27 * side, 0.12, -0.05), 0.05, 0.035, skin, MeshKit.Part.ARM_R if side > 0.0 else MeshKit.Part.ARM_L, 4)
	return kit.build(_crowd_material)


## Säulengang mit Dach hinter der letzten Reihe, darüber Fahnen.
func _build_arcade() -> void:
	var kit := MeshKit.new()
	var base := FIRST_ROW_Y + ROW_HEIGHT * (ROWS - 1)
	var out := FIRST_ROW_OUT + ROW_DEPTH * ROWS
	var light := Color("#d6ccba")
	var dark := Color("#5b5046")
	var flag_mesh := _cloth_mesh(Vector2(2.2, 1.1), true)
	for s in SEGMENTS:
		var a0 := TAU * s / SEGMENTS
		var a1 := TAU * (s + 1) / SEGMENTS
		var p0: Vector3 = _arena.ellipse_point(a0, out)
		var p1: Vector3 = _arena.ellipse_point(a1, out)
		var b0: Vector3 = _arena.ellipse_point(a0, out + 2.6)
		var b1: Vector3 = _arena.ellipse_point(a1, out + 2.6)
		var core := (p0 + b1) * 0.5
		# Boden, Rückwand im Schatten, Gebälk und Dach
		kit.quad(p0 + Vector3.UP * base, p1 + Vector3.UP * base, b1 + Vector3.UP * base, b0 + Vector3.UP * base, core + Vector3.UP * (base - 2.0), light.darkened(0.2), 0)
		kit.quad(b0 + Vector3.UP * base, b1 + Vector3.UP * base, b1 + Vector3.UP * (base + 5.0), b0 + Vector3.UP * (base + 5.0), core * 1.4 + Vector3.UP * (base + 2.0), dark, 0)
		var beam := core + Vector3.UP * (base + 4.7)
		kit.quad(p0 + Vector3.UP * (base + 4.1), p1 + Vector3.UP * (base + 4.1), p1 + Vector3.UP * (base + 5.3), p0 + Vector3.UP * (base + 5.3), beam, light, 0)
		kit.quad(p0 + Vector3.UP * (base + 5.3), p1 + Vector3.UP * (base + 5.3), b1 + Vector3.UP * (base + 5.9), b0 + Vector3.UP * (base + 5.9), beam, light.darkened(0.1), 0)
		kit.quad(p0 + Vector3.UP * (base + 4.1), p1 + Vector3.UP * (base + 4.1), b1 + Vector3.UP * (base + 4.1), b0 + Vector3.UP * (base + 4.1), beam, dark, 0)
		var foot := p0 + Vector3.UP * base
		kit.limb(foot, foot + Vector3.UP * 4.15, 0.3, 0.25, light, 0, 7)
		kit.box(foot + Vector3.UP * 3.98, Vector3(0.75, 0.25, 0.75), light, 0, Basis(Vector3.UP, -a0))
		if s % 6 == 0:
			var pole := b0 + Vector3.UP * (base + 5.6)
			kit.limb(pole, pole + Vector3.UP * 4.0, 0.07, 0.05, Color("#6b4a2c"), 0, 5)
			var flag := _add(flag_mesh, self)
			flag.position = pole + Vector3.UP * 3.35
			flag.rotation.y = 0.5 + _rng.randf() * 0.25
			flag.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_add(kit.build(stone(Color("#bdb09c"), 0, Vector2(1.6, 0.8))), self)


func _cloth_mesh(size: Vector2, flag: bool) -> QuadMesh:
	var mesh := QuadMesh.new()
	mesh.size = size
	mesh.subdivide_width = 8
	mesh.subdivide_depth = 8
	if flag:
		mesh.center_offset = Vector3(size.x * 0.5, 0.0, 0.0)
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://shaders/banner.gdshader")
	mat.set_shader_parameter(&"flag", flag)
	mat.set_shader_parameter(&"sway", 0.3 if flag else 0.09)
	mat.set_shader_parameter(&"emblem", not flag)
	mesh.material = mat
	return mesh


## Banner des Königs an der Arenamauer, zwischen den Toren.
func _build_banners() -> void:
	var mesh := _cloth_mesh(Vector2(1.7, 3.3), false)
	for degrees: float in [22, 38, 82, 98, 142, 158, 202, 222, 242, 298, 318, 338]:
		var angle := deg_to_rad(degrees)
		var inward: Vector3 = _arena.inward_normal(angle)
		var banner := _add(mesh, self)
		banner.transform = Transform3D(Basis(Vector3(inward.z, 0.0, -inward.x), Vector3.UP, inward), _arena.ellipse_point(angle) + inward * 0.22 + Vector3.UP * 3.0)
		var rod := MeshKit.new()
		rod.limb(Vector3(-1.0, 1.68, -0.04), Vector3(1.0, 1.68, -0.04), 0.045, 0.045, Color("#6b4a2c"))
		_add(rod.build(_plain()), banner)


func _plain() -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.vertex_color_is_srgb = true
	mat.roughness = 0.8
	return mat


# --- Tore ---

## Fallgitter und Fackeln für jedes Tor aus arena.gates.
func _build_gates() -> void:
	_flame_material = ShaderMaterial.new()
	_flame_material.shader = preload("res://shaders/flame.gdshader")
	for gate: Dictionary in Balance.get_array("arena.gates"):
		var boss := bool(gate.get("boss", false))
		var width := float(gate["width"])
		var height := float(gate["height"])
		var angle := deg_to_rad(float(gate["angle_deg"]))
		var inward: Vector3 = _arena.inward_normal(angle)
		var root := Node3D.new()
		root.transform = Transform3D(Basis(Vector3(inward.z, 0.0, -inward.x), Vector3.UP, inward), _arena.ellipse_point(angle))
		add_child(root)
		# Gitter: dicke Eisenstäbe mit Spitzen, verschwindet beim Öffnen hinter dem Torsturz.
		var kit := MeshKit.new()
		var iron := Color("#4a4c50")
		var bars := maxi(5, int(width / 0.42))
		var bar := 0.045 if not boss else 0.09
		for b in bars + 1:
			var x := -width * 0.5 + width * b / bars
			kit.limb(Vector3(x, 0.12, 0.0), Vector3(x, height, 0.0), bar, bar, iron, 0, 5)
			kit.limb(Vector3(x, 0.12, 0.0), Vector3(x, -0.02, 0.0), bar, 0.005, iron, 0, 5)
		for r in int(height / 0.7):
			kit.box(Vector3(0.0, 0.5 + r * 0.7, 0.0), Vector3(width, bar * 1.6, bar * 1.2), iron.darkened(0.1))
		var grate := Node3D.new()
		root.add_child(grate)
		var iron_material := _plain()
		iron_material.metallic = 0.6
		iron_material.roughness = 0.55
		_add(kit.build(iron_material), grate).position.z = 0.2 if not boss else 0.55
		var key := "giant" if boss else String(gate["name"]).trim_prefix("Gate").to_lower()
		_grates[key] = {"node": grate, "open": 0.0, "height": height}
		# Verdeckt das hochgezogene Gitter: Torsturz mit Wappenstein.
		var lintel := Vector3(width + 1.6, 0.9 if not boss else 1.2, 0.75)
		var lintel_mesh := BoxMesh.new()
		lintel_mesh.size = lintel
		var stone_material := stone(Color("#8d8172"), 1, Vector2(1.0, 0.45))
		var beam := _add(lintel_mesh, root)
		beam.material_override = stone_material
		beam.position = Vector3(0.0, height + lintel.y * 0.5, 0.3 if not boss else 0.5)
		for side: float in [-1.0, 1.0]:
			_torch(root, Vector3(side * (width * 0.5 + 1.15), 2.5 if not boss else 3.4, 0.35), 1.0 if not boss else 1.9)
		var light := OmniLight3D.new()
		light.position = Vector3(0.0, 3.4 if not boss else 5.0, 1.8)
		light.light_color = Color("#ff9a4a")
		light.omni_range = 11.0 if not boss else 18.0
		light.shadow_enabled = false
		light.light_specular = 0.2
		root.add_child(light)
		_lights.append(light)


func _torch(parent: Node3D, pos: Vector3, size: float) -> void:
	var kit := MeshKit.new()
	kit.limb(Vector3(0.0, -0.45, -0.2), Vector3(0.0, 0.0, 0.0), 0.045, 0.055, Color("#4a3526"))
	kit.stack(Vector3(0.0, 0.0, 0.0), [[-0.06, 0.07, 0.07], [0.1, 0.13, 0.13]], 7, Color("#3c3d42"))
	var holder := _add(kit.build(_plain()), parent)
	holder.position = pos
	holder.scale = Vector3.ONE * size
	var quad := QuadMesh.new()
	quad.size = Vector2(0.55, 0.95)
	quad.center_offset = Vector3(0.0, 0.45, 0.0)
	quad.material = _flame_material
	var flame := _add(quad, holder)
	flame.position.y = 0.05
	flame.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


# --- Königsloge ---

## Turm über dem Riesentor mit Balkon, Baldachin, Thron, König und zwei Wachen.
func _build_loge() -> void:
	var angle := PI * 1.5
	var inward: Vector3 = _arena.inward_normal(angle)
	var root := Node3D.new()
	root.name = "Loge"
	root.transform = Transform3D(Basis(Vector3(inward.z, 0.0, -inward.x), Vector3.UP, inward), _arena.ellipse_point(angle))
	add_child(root)
	var floor_y := 10.2
	var stone_material := stone(Color("#a89a86"), 1, Vector2(1.3, 0.6))
	var blocks := [
		[Vector3(15.0, floor_y, 8.0), Vector3(0.0, floor_y * 0.5, -4.75)], # Turm
		[Vector3(11.0, 0.5, 9.0), Vector3(0.0, floor_y - 0.1, -3.4)], # Balkonplatte
		[Vector3(11.0, 0.85, 0.3), Vector3(0.0, floor_y + 0.55, 0.95)], # Brüstung
		[Vector3(0.3, 0.85, 4.0), Vector3(-5.35, floor_y + 0.55, -0.9)],
		[Vector3(0.3, 0.85, 4.0), Vector3(5.35, floor_y + 0.55, -0.9)],
		[Vector3(15.0, 9.0, 1.0), Vector3(0.0, floor_y + 4.5, -7.5)], # Rückwand
		[Vector3(1.4, 9.0, 5.0), Vector3(-6.8, floor_y + 2.5, -5.0)],
		[Vector3(1.4, 9.0, 5.0), Vector3(6.8, floor_y + 2.5, -5.0)],
		[Vector3(4.6, 0.35, 3.2), Vector3(0.0, floor_y + 0.3, -3.6)], # Podest
		[Vector3(6.6, 0.7, 1.6), Vector3(0.0, floor_y + 0.45, -0.2)], # Stufe des Königs
	]
	for block: Array in blocks:
		var box := BoxMesh.new()
		box.size = block[0]
		var part := _add(box, root)
		part.material_override = stone_material
		part.position = block[1]
	var kit := MeshKit.new()
	var purple := Color(Figures.ROYAL)
	var wood := Color("#5a3b26")
	var gold := Color("#b08d4a")
	for x: float in [-3.6, 3.6]:
		for z: float in [0.2, -5.6]:
			kit.limb(Vector3(x, floor_y, z), Vector3(x, floor_y + 5.0, z), 0.13, 0.11, wood)
			kit.ball(Vector3(x, floor_y + 5.15, z), Vector3(0.22, 0.22, 0.22), gold)
	# Baldachin: spitzes Zeltdach mit Fransen
	var peak := Vector3(0.0, floor_y + 6.8, -2.7)
	var corners: Array[Vector3] = [Vector3(-4.0, floor_y + 4.9, 0.6), Vector3(4.0, floor_y + 4.9, 0.6), Vector3(4.0, floor_y + 4.9, -6.0), Vector3(-4.0, floor_y + 4.9, -6.0)]
	for c in 4:
		var a := corners[c]
		var b := corners[(c + 1) % 4]
		var under := Vector3(0.0, floor_y + 3.0, -2.7)
		kit.tri(a, b, peak, under, purple.darkened(0.1 * (c % 2)), 0)
		for f in 10:
			var from := a.lerp(b, f / 10.0)
			var to := a.lerp(b, (f + 1) / 10.0)
			kit.tri(from, to, (from + to) * 0.5 + Vector3.DOWN * 0.6, under, purple.darkened(0.2) if f % 2 == 0 else Color(Figures.BONE), 0)
	# Thron
	var seat := Vector3(0.0, floor_y + 0.45, -4.1)
	kit.box(seat + Vector3(0.0, 0.45, 0.0), Vector3(1.3, 0.9, 1.0), wood)
	kit.box(seat + Vector3(0.0, 1.5, -0.45), Vector3(1.5, 3.0, 0.22), wood.darkened(0.15))
	kit.box(seat + Vector3(0.0, 1.7, -0.32), Vector3(1.0, 1.9, 0.06), purple)
	for side: float in [-1.0, 1.0]:
		kit.box(seat + Vector3(side * 0.68, 1.1, 0.05), Vector3(0.18, 0.18, 1.0), gold)
		kit.ball(seat + Vector3(side * 0.68, 3.1, -0.45), Vector3(0.16, 0.2, 0.16), gold)
	var cloth := _plain()
	cloth.cull_mode = BaseMaterial3D.CULL_DISABLED
	_add(kit.build(cloth), root)
	# Großes Tuch an der Brüstung
	var drape := _add(_cloth_mesh(Vector2(5.0, 1.5), false), root)
	drape.position = Vector3(0.0, floor_y - 0.05, 1.15)
	king = King.new()
	root.add_child(king)
	king.position = Vector3(0.0, floor_y + 0.85, -0.2) # steht auf einer Stufe, damit man ihn von unten sieht
	king.rotation.y = PI # schaut in die Arena
	king.build()
	for side: float in [-1.0, 1.0]:
		var guard := EnemyFigure.new()
		root.add_child(guard)
		guard.build("spear", 1)
		guard.position = Vector3(side * 2.6, floor_y + 0.6, -0.4)
		guard.scale = Vector3.ONE * 1.25
		guard.rotation.y = PI


func _add(mesh: Mesh, parent: Node3D) -> MeshInstance3D:
	var instance := MeshInstance3D.new()
	instance.mesh = mesh
	instance.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	parent.add_child(instance)
	return instance
