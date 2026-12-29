class_name SpecialFx
extends Node3D
## Bilder zu den einzigartigen Fähigkeiten (Fabi 2026-12-29): Geisterklingen, Geisterschilde, Seelen,
## Messer, Schnitte in der Luft, Blitzketten, geworfene Waffen, Klingenregen, Kranz, Phalanx, Schild
## unter den Füßen, Kuppel und Blitzableiter. Nur Optik, die Treffer rechnen Signature, Ghosts und
## ShockWaves. Gehört zu CombatFx.
## Alles Durchscheinende wird jedes Bild neu in wenige große Stapel gemalt (_put, _line): Das kostet nur
## vier Zeichen-Aufträge, egal wie viel gerade fliegt.

const MOST := {"blade": 190, "shield": 70, "soul": 60, "line": 300}
const STEEL_GLOW := Color(0.62, 0.8, 1.0)
const GOLD := Color(1.0, 0.8, 0.38)
const LEGION := Color(0.42, 0.68, 1.0)
const SPIRIT := Color(0.3, 0.95, 0.85)
const LIGHTNING := Color(0.72, 0.6, 1.0)

var _stacks := {} # Name -> MultiMesh
var _used := {} # Name -> so viele in diesem Bild
var _lines: Array[Dictionary] = [] # {"a", "b", "age", "life", "width", "tint"}
var _waves: Array[Dictionary] = [] # {"wave", "fade", "turn"}
var _falling: Array[Dictionary] = [] # {"at", "age", "lean"}
var _hammer: Node3D
var _sword_model: Node3D
var _sled: MeshInstance3D
var _rods: Array[Node3D] = []
var _dome: MeshInstance3D
var _dome_material: ShaderMaterial
var _dome_power := 0.0
var _dome_pulse := 0.0
var _light: OmniLight3D
var _last_thrown := Vector3.ZERO
var _was_thrown := false
var _clock := 0.0
var _dust_left := 0.0

var _player: Player
var _special: Signature
var _ghosts: Ghosts
var _fx: CombatFx


func setup(player: Player, fx: CombatFx) -> void:
	_player = player
	_fx = fx
	_special = player.sword.special
	_ghosts = player.sword.ghosts
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	_stack("blade", _blade_mesh(), preload("res://shaders/ghost.gdshader"))
	_stack("shield", WeaponModels.flying_shield(), preload("res://shaders/ghost.gdshader"))
	_stack("soul", _soul_mesh(), preload("res://shaders/ghost.gdshader"))
	var quad := QuadMesh.new()
	quad.size = Vector2.ONE
	_stack("line", quad, preload("res://shaders/cut.gdshader"))
	_build_weapons()
	player.sword.cut.connect(func(from: Vector3, to: Vector3, power: float) -> void:
		line(from, to, 0.34 + 0.16 * power, 0.16 * power + 0.1, STEEL_GLOW if power < 2.0 else Color(1.0, 0.92, 0.8)))
	player.sword.arced.connect(arc)
	_ghosts.struck.connect(_on_ghost_struck)


func clear() -> void:
	_lines.clear()
	_waves.clear()
	_falling.clear()
	_dome_power = 0.0


# --- Von außen ---

## Leuchtende Linie von a nach b, die schnell aufzieht und dann vergeht.
func line(a: Vector3, b: Vector3, life: float, width: float, tint: Color) -> void:
	if _lines.size() >= MOST["line"] - 70:
		_lines.pop_front()
	_lines.append({"a": a, "b": b, "age": 0.0, "life": life, "width": width, "tint": tint})


## Gezackter Blitz zwischen zwei Punkten.
func arc(from: Vector3, to: Vector3) -> void:
	var way := to - from
	var steps := clampi(int(way.length() / 1.1), 3, 9)
	for strand in 2:
		var before := from
		for s in range(1, steps + 1):
			var at := from + way * float(s) / steps
			if s < steps:
				at += Vector3(randf_range(-1.0, 1.0), randf_range(-0.8, 0.9), randf_range(-1.0, 1.0)) * (0.32 + 0.2 * strand)
			line(before, at, randf_range(0.14, 0.24), 0.34 - 0.14 * strand, LIGHTNING)
			before = at
	_fx.sparks(to, Vector3.UP, 5, Color(0.8, 0.75, 1.0))


## Welle aus Messern, Klingen oder Schilden (kind knives, blades, legion).
func show_wave(wave: Dictionary) -> void:
	_waves.append({"wave": wave, "fade": 1.0, "turn": randf() * TAU, "age": 0.0})


func is_wave(kind: String) -> bool:
	return kind == "knives" or kind == "blades" or kind == "legion"


## Die Kuppel hat jemanden abgewiesen.
func pulse_dome() -> void:
	_dome_pulse = 1.0


func _on_ghost_struck(kind: int, pos: Vector3) -> void:
	match kind:
		Ghosts.Kind.BLADE:
			var side := Vector3(randf_range(-1.0, 1.0), randf_range(-0.7, 0.7), randf_range(-1.0, 1.0)).normalized()
			line(pos - side * 1.1, pos + side * 1.1, 0.26, 0.2, STEEL_GLOW)
		Ghosts.Kind.SHIELD:
			_fx.sparks(pos, Vector3.UP, 12, Color(0.7, 0.85, 1.0))
			_fx.puff(pos - Vector3.UP * 0.6, 2, 1.0)
		Ghosts.Kind.SOUL:
			_fx.sparks(pos, Vector3.UP, 7, SPIRIT)


# --- Jedes Bild ---

func _process(delta: float) -> void:
	if _player == null:
		return
	_clock += delta
	for key: String in _used:
		_used[key] = 0
	var between := Engine.get_physics_interpolation_fraction()
	var here := _player.get_global_transform_interpolated().origin
	_draw_ghosts(between)
	_draw_waves(delta, between)
	_draw_rain(delta)
	_draw_halo(here, between)
	_draw_wall(between)
	_draw_dome(delta, here)
	_draw_thrown(delta, between)
	_draw_sled(delta, here)
	_draw_rods()
	_draw_lines(delta)
	for key: String in _stacks:
		(_stacks[key] as MultiMesh).visible_instance_count = _used[key]


func _draw_ghosts(between: float) -> void:
	for ghost in _ghosts.list:
		var pos: Vector3 = (ghost["before"] as Vector3).lerp(ghost["pos"], between)
		var vel: Vector3 = ghost["vel"]
		var born := minf(1.0, float(ghost["age"]) * 7.0)
		var hunting: bool = ghost["delay"] <= 0.0
		match int(ghost["kind"]):
			Ghosts.Kind.BLADE:
				# Schwebend steht die Klinge aufrecht, beim Jagen zeigt die Spitze nach vorne.
				_put("blade", _pointing(vel if hunting and vel.length() > 2.0 else Vector3.UP + vel * 0.1, _clock * 3.0).scaled(Vector3.ONE * 0.95 * born), pos, STEEL_GLOW, 0.85)
			Ghosts.Kind.SHIELD:
				var flat := Basis(Vector3.UP, _clock * 18.0) if hunting else Basis.from_euler(Vector3(PI * 0.5, _player.camera_rig.get_yaw(), 0.0), EULER_ORDER_YXZ)
				_put("shield", flat.scaled(Vector3.ONE * 1.25 * born), pos, GOLD, 0.7)
			Ghosts.Kind.SOUL:
				_put("soul", _pointing(vel if vel.length() > 0.5 else Vector3.UP, 0.0).scaled(Vector3.ONE * born), pos, SPIRIT, 0.8)
		if hunting and vel.length() > 4.0:
			_segment(pos - vel.normalized() * minf(2.2, vel.length() * 0.07), pos, 0.22, GOLD if ghost["kind"] == Ghosts.Kind.SHIELD else (SPIRIT if ghost["kind"] == Ghosts.Kind.SOUL else STEEL_GLOW), 0.7)


func _draw_waves(delta: float, between: float) -> void:
	for k in range(_waves.size() - 1, -1, -1):
		var entry := _waves[k]
		var wave: Dictionary = entry["wave"]
		entry["age"] += delta
		var front := lerpf(wave["before"], wave["front"], between)
		if wave["front"] >= wave["range"]:
			entry["fade"] -= delta * 6.0
			if entry["fade"] <= 0.0:
				_waves.remove_at(k)
				continue
		var center: Vector2 = wave["center"]
		var count: int = wave["count"]
		var legion: bool = wave["kind"] == "legion"
		var rise := smoothstep(0.0, 0.16, float(entry["age"]))
		if legion:
			# Je weiter außen, desto mehr Schilde stehen im Kreis, damit die Reihe dicht bleibt.
			count = clampi(int(TAU * (front + 1.6) / 2.1), 7, 34)
		for s in count:
			var angle: float = entry["turn"] + TAU * s / count
			var out := Vector3(cos(angle), 0.0, sin(angle))
			if legion:
				var march := absf(sin(float(entry["age"]) * 11.0 + s)) * 0.09
				var at := Vector3(center.x, 0.0, center.y) + out * (front + 0.9) + Vector3.UP * (lerpf(-0.9, 0.98, rise) + march)
				_put("shield", _pointing(out + Vector3.UP * 0.12, 0.0) * Basis.from_scale(Vector3(2.9, 2.4, 2.9)), at, LEGION, 0.5 * entry["fade"])
				if randf() < delta * 5.0:
					_fx.puff(Vector3(at.x, 0.0, at.z), 1, 1.4)
			else:
				var small: bool = wave["kind"] == "knives"
				var at := Vector3(center.x, 1.15, center.y) + out * front
				_put("blade", _pointing(out, 0.0).scaled(Vector3.ONE * (0.46 if small else 1.05)), at, GOLD if small else STEEL_GLOW, 0.95 * entry["fade"])
				_segment(at - out * minf(front, 1.6 if small else 2.4), at, 0.12 if small else 0.24, GOLD if small else STEEL_GLOW, 0.6 * entry["fade"])


func _draw_rain(delta: float) -> void:
	for rain in _special.rains:
		var center: Vector2 = rain["pos"]
		var radius: float = rain["radius"]
		var wanted := delta * 62.0
		while wanted > 0.0 and randf() < wanted and _falling.size() < 110:
			wanted -= 1.0
			var out := Vector2.from_angle(randf() * TAU) * radius * sqrt(randf())
			_falling.append({"at": Vector3(center.x + out.x, 0.0, center.y + out.y), "age": 0.0, "lean": Vector3(randf_range(-0.22, 0.22), -1.0, randf_range(-0.22, 0.22)).normalized(), "landed": false})
	for k in range(_falling.size() - 1, -1, -1):
		var blade := _falling[k]
		blade["age"] += delta
		var age: float = blade["age"]
		if age > 0.85:
			_falling.remove_at(k)
			continue
		var lean: Vector3 = blade["lean"]
		var way := maxf(0.0, 1.0 - age / 0.2) * 11.0
		var at: Vector3 = blade["at"] - lean * (way + 0.42)
		_put("blade", _pointing(lean, 0.0).scaled(Vector3.ONE * 1.25), at, STEEL_GLOW, 0.95 * (1.0 - smoothstep(0.5, 0.85, age)))
		if way > 0.0:
			_segment(at - lean * 3.0, at, 0.2, STEEL_GLOW, 0.7)
		elif not blade["landed"]:
			blade["landed"] = true
			if randf() < 0.5:
				_fx.puff(blade["at"], 2, 0.9)
				_fx.sparks(blade["at"] + Vector3.UP * 0.1, Vector3.UP, 3, STEEL_GLOW)


func _draw_halo(here: Vector3, between: float) -> void:
	if _special.halo.is_empty():
		return
	var halo := _special.halo
	var total := _player.upgrades.transform("blade_halo.time")
	var count := int(_player.upgrades.transform("blade_halo.blades"))
	var reach := _player.upgrades.transform("blade_halo.radius") * 0.78 * smoothstep(0.0, 0.3, total - float(halo["left"]))
	var turn := lerpf(halo.get("before", halo["angle"]), halo["angle"], between)
	for k in count:
		var angle := -turn + TAU * k / count
		var out := Vector3(cos(angle), 0.0, sin(angle))
		var along := Vector3(sin(angle), 0.0, -cos(angle))
		var at := here + out * reach + Vector3.UP * (1.05 + 0.16 * sin(_clock * 2.4 + k * 1.7))
		_put("blade", _pointing(along + out * 0.55, 0.0).scaled(Vector3.ONE * 1.1), at, STEEL_GLOW, 0.9)
		_segment(at - along * 1.5 - out * 0.12, at, 0.2, STEEL_GLOW, 0.5)


func _draw_wall(between: float) -> void:
	if _special.wall.is_empty():
		return
	var wall := _special.wall
	var dir: Vector2 = wall["dir"]
	var front := lerpf(wall["before"], wall["front"], between)
	var center: Vector2 = wall["from"] + dir * front
	var side := dir.orthogonal()
	var half := _player.upgrades.transform("phalanx.half_width")
	var count := int(half * 2.0 / 1.0) + 1
	var ahead := Vector3(dir.x, 0.0, dir.y)
	var rise := smoothstep(0.0, 1.6, front)
	for k in count:
		var x := lerpf(-half, half, float(k) / maxf(1.0, count - 1))
		var spot := center + side * x
		var march := absf(sin(_clock * 12.0 + k * 0.9)) * 0.08
		for row in 2:
			_put("shield", _pointing(ahead + Vector3.UP * 0.1, 0.0) * Basis.from_scale(Vector3(2.7, 2.3, 2.7)), Vector3(spot.x, lerpf(-0.9, 0.95, rise) + march, spot.y) - ahead * 0.55 * row + Vector3.UP * 0.75 * row, LEGION, 0.62 - 0.27 * row)
	if randf() < 0.6:
		var spot := center + side * randf_range(-half, half)
		_fx.puff(Vector3(spot.x, 0.0, spot.y), 1, 1.7)


func _draw_dome(delta: float, here: Vector3) -> void:
	var on := not _special.dome.is_empty()
	_dome_power = move_toward(_dome_power, 1.0 if on else 0.0, delta * (7.0 if on else 12.0))
	_dome_pulse = move_toward(_dome_pulse, 0.0, delta * 3.5)
	_dome.visible = _dome_power > 0.0
	if not _dome.visible:
		return
	_dome.position = here
	_dome.scale = Vector3.ONE * _player.upgrades.transform("aegis.radius") * lerpf(0.4, 1.0, _dome_power)
	_dome.rotation.y = _clock * 0.35
	var charge := float(_special.dome.get("charge", 0)) / _player.upgrades.transform("aegis.most")
	_dome_material.set_shader_parameter(&"power", _dome_power * (0.55 + 0.6 * charge))
	_dome_material.set_shader_parameter(&"pulse", _dome_pulse)
	_dome_material.set_shader_parameter(&"tint", GOLD.lerp(Color(1.0, 0.45, 0.2), charge))


## Geworfener Hammer oder geworfenes Schwert, mit einem Schweif aus Licht.
func _draw_thrown(delta: float, between: float) -> void:
	var away := _special.is_away()
	var hammer := _player.sword.weapon == "hammer"
	_hammer.visible = away and hammer
	_sword_model.visible = away and not hammer
	_light.light_energy = move_toward(_light.light_energy, 2.2 if away else 0.0, delta * 20.0)
	if not away:
		_was_thrown = false
		return
	var pos := _special.before.lerp(_special.pos, between)
	var tint := LIGHTNING if hammer else Color(1.0, 0.72, 0.42)
	_light.position = pos
	_light.light_color = tint
	var way := _special.pos - _special.before
	if _was_thrown and pos.distance_to(_last_thrown) > 0.05:
		line(_last_thrown, pos, 0.26, 0.42 if hammer else 0.3, tint)
		if hammer and randf() < 0.4:
			arc(pos, pos + Vector3(randf_range(-1.4, 1.4), randf_range(-1.0, 1.0), randf_range(-1.4, 1.4)))
	_was_thrown = true
	_last_thrown = pos
	var node := _hammer if hammer else _sword_model
	node.position = pos
	if _special.thrown == Signature.Thrown.STAY:
		if hammer: # schwebt und dreht sich langsam, Blitze zucken herum
			node.basis = Basis(Vector3.UP, _clock * 9.0) * Basis.from_scale(Vector3.ONE * 1.5)
			if randf() < delta * 26.0:
				arc(pos + Vector3.UP * 0.4, pos + Vector3(randf_range(-2.4, 2.4), -1.0, randf_range(-2.4, 2.4)))
		else: # steckt im Sand und zittert nach
			node.basis = _pointing(Vector3(0.2 + 0.05 * sin(_clock * 60.0) * maxf(0.0, 1.0 - fmod(_clock, 1.0)), -1.0, 0.12), 0.0)
		return
	if way.length_squared() < 0.0001:
		return
	if hammer:
		# Er überschlägt sich, der Kopf voran.
		var flat := way.normalized()
		var side := flat.cross(Vector3.UP).normalized()
		node.basis = Basis(side, -_clock * 24.0) * _pointing(flat, 0.0) * Basis.from_scale(Vector3.ONE * 1.5)
	else:
		node.basis = _pointing(way if _special.thrown == Signature.Thrown.OUT else -way, _clock * 14.0)


## Schild-Surfen: Er steht auf dem Schild, vorne hebt er sich leicht aus dem Sand.
func _draw_sled(delta: float, here: Vector3) -> void:
	_sled.visible = _special.surfing
	if not _sled.visible:
		return
	var ahead := Vector3(_special.surf_dir.x, 0.0, _special.surf_dir.y)
	var side := ahead.cross(Vector3.UP).normalized()
	var turn := _special.surf_dir.angle_to(_player.sword._forward_flat())
	_sled.position = here + ahead * 1.05 + Vector3.UP * (0.24 + 0.03 * sin(_clock * 31.0))
	_sled.basis = Basis(side, 0.16) * Basis(ahead, -clampf(turn, -0.6, 0.6)) * Basis(Vector3.UP, _clock * 2.0) * Basis.from_scale(Vector3(3.1, 2.4, 3.1))
	_dust_left -= delta
	if _dust_left <= 0.0:
		_dust_left = 0.02
		for k: float in [-1.0, 1.0]:
			_fx.puff(here + ahead * 1.3 + side * k * 0.9, 1, 1.3)
			_fx.sparks(here + ahead * 1.7 + side * k * 0.8 + Vector3.UP * 0.1, side * k * 2.0 + Vector3.UP - ahead * 2.0, 2, Color(1.0, 0.78, 0.4))


func _draw_rods() -> void:
	while _rods.size() < _special.rods.size():
		_rods.append(_new_rod())
	for k in _rods.size():
		var node := _rods[k]
		node.visible = k < _special.rods.size()
		if not node.visible:
			continue
		var rod := _special.rods[k]
		var at: Vector2 = rod["pos"]
		# Er schlägt von oben ein und versinkt am Ende.
		var drop := maxf(0.0, 1.0 - float(rod["age"]) / 0.12) * 9.0
		node.position = Vector3(at.x, drop - 2.8 * (1.0 - smoothstep(0.0, 0.4, float(rod["left"]))), at.y)
		if randf() < 0.12:
			var top := node.position + Vector3.UP * 2.6
			arc(top, top + Vector3(randf_range(-1.0, 1.0), randf_range(-1.6, 0.3), randf_range(-1.0, 1.0)))


func _draw_lines(delta: float) -> void:
	for k in range(_lines.size() - 1, -1, -1):
		var one := _lines[k]
		one["age"] += delta
		var progress: float = one["age"] / one["life"]
		if progress >= 1.0:
			_lines.remove_at(k)
			continue
		var a: Vector3 = one["a"]
		var b: Vector3 = one["b"]
		var drawn := minf(1.0, float(one["age"]) / 0.05)
		_segment(a, a.lerp(b, drawn), float(one["width"]) * (1.0 - progress * progress), one["tint"], 1.0 - progress)


# --- Malen ---

## Ein Stück in den Stapel "key".
func _put(key: String, turn: Basis, pos: Vector3, tint: Color, alpha: float) -> void:
	var slot: int = _used[key]
	if slot >= MOST[key]:
		return
	_used[key] = slot + 1
	var stack: MultiMesh = _stacks[key]
	stack.set_instance_transform(slot, Transform3D(turn, pos))
	stack.set_instance_custom_data(slot, Color(tint.r, tint.g, tint.b, alpha))


## Leuchtstreifen von a nach b, zur Kamera gedreht.
func _segment(a: Vector3, b: Vector3, width: float, tint: Color, alpha: float) -> void:
	var way := b - a
	var middle := (a + b) * 0.5
	var view := _player.camera_rig.get_camera().global_position - middle
	var across := way.cross(view)
	if across.length_squared() < 0.000001:
		return
	across = across.normalized()
	_put("line", Basis(way, across * width, way.cross(across).normalized()), middle, tint, alpha)


## Drehung, bei der die y-Achse (Klingenspitze, Schildbuckel) nach "way" zeigt.
func _pointing(way: Vector3, roll: float) -> Basis:
	var up := way.normalized()
	var side := up.cross(Vector3.FORWARD if absf(up.z) < 0.9 else Vector3.RIGHT).normalized()
	return Basis(side, up, side.cross(up)) * Basis(Vector3.UP, roll)


# --- Aufbau ---

func _stack(key: String, mesh: Mesh, shader: Shader) -> void:
	var stack := MultiMesh.new()
	stack.transform_format = MultiMesh.TRANSFORM_3D
	stack.use_custom_data = true
	stack.mesh = mesh
	stack.instance_count = MOST[key]
	stack.visible_instance_count = 0
	_stacks[key] = stack
	_used[key] = 0
	var instance := MultiMeshInstance3D.new()
	instance.multimesh = stack
	var material := ShaderMaterial.new()
	material.shader = shader
	instance.material_override = material
	instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	instance.custom_aabb = AABB(Vector3(-40, -4, -40), Vector3(80, 34, 80))
	add_child(instance)


## Geisterklinge: Länge 1,3 m, Mitte im Ursprung, Spitze oben.
func _blade_mesh() -> ArrayMesh:
	var kit := MeshKit.new()
	kit.blade(Vector3(0.0, -0.3, 0.0), Vector3(0.0, 0.7, 0.0), Vector3(0.09, 0.0, 0.0), 0.03, Color.WHITE, 0, 0.2)
	kit.box(Vector3(0.0, -0.32, 0.0), Vector3(0.3, 0.05, 0.05), Color.WHITE)
	kit.limb(Vector3(0.0, -0.34, 0.0), Vector3(0.0, -0.56, 0.0), 0.022, 0.018, Color.WHITE, 0, 5)
	kit.ball(Vector3(0.0, -0.59, 0.0), Vector3(0.035, 0.035, 0.035), Color.WHITE, 0, 6, 4)
	return kit.build()


## Seele: runder Kopf mit langem Schweif nach unten.
func _soul_mesh() -> ArrayMesh:
	var kit := MeshKit.new()
	kit.stack(Vector3.ZERO, [[-0.95, 0.005, 0.005], [-0.45, 0.06, 0.06], [-0.1, 0.13, 0.13], [0.06, 0.15, 0.15], [0.18, 0.1, 0.1], [0.24, 0.01, 0.01]], 9, Color.WHITE)
	return kit.build()


func _build_weapons() -> void:
	_hammer = Node3D.new()
	for part: Array in [[WeaponModels.hammer_shaft(), 0.0], [WeaponModels.hammer_head(), 0.7]]:
		_hammer.add_child(_part(part[0], WeaponModels.world_material(part[1], 0.45), Vector3(0.0, -0.45, 0.0)))
	var runes := StandardMaterial3D.new()
	runes.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	runes.albedo_color = Color(1.9, 1.3, 3.2)
	_hammer.add_child(_part(WeaponModels.hammer_runes(), runes, Vector3(0.0, -0.45, 0.0)))
	_sword_model = Node3D.new()
	_sword_model.add_child(_part(WeaponModels.sword_blade(), WeaponModels.world_material(0.75, 0.3), Vector3(0.0, 0.25, 0.0)))
	_sword_model.add_child(_part(WeaponModels.guard(), WeaponModels.world_material(0.6, 0.4), Vector3(0.0, -0.33, 0.0)))
	_sword_model.add_child(_part(WeaponModels.grip(0.26), WeaponModels.world_material(0.0, 0.8), Vector3(0.0, -0.48, 0.0)))
	_sword_model.add_child(_part(WeaponModels.pommel(), WeaponModels.world_material(0.6, 0.4), Vector3(0.0, -0.63, 0.0)))
	for node: Node3D in [_hammer, _sword_model]:
		node.visible = false
		add_child(node)
	_sled = _part(WeaponModels.flying_shield(), WeaponModels.world_material(0.2, 0.5), Vector3.ZERO)
	_sled.visible = false
	add_child(_sled)
	_dome = MeshInstance3D.new()
	var ball := SphereMesh.new()
	ball.radius = 1.0
	ball.height = 2.0
	ball.radial_segments = 48
	ball.rings = 24
	_dome.mesh = ball
	_dome_material = ShaderMaterial.new()
	_dome_material.shader = preload("res://shaders/dome.gdshader")
	_dome.material_override = _dome_material
	_dome.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_dome.visible = false
	add_child(_dome)
	_light = OmniLight3D.new()
	_light.omni_range = 6.0
	_light.light_energy = 0.0
	_light.shadow_enabled = false
	add_child(_light)


func _part(mesh: Mesh, material: Material, pos: Vector3) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	node.mesh = mesh
	node.material_override = material
	node.position = pos
	return node


## Blitzableiter: Eisenstange mit Ringen und einer glühenden Kugel obendrauf.
func _new_rod() -> Node3D:
	var node := Node3D.new()
	var kit := MeshKit.new()
	var iron := Color("#5a6068")
	kit.limb(Vector3(0.0, -0.4, 0.0), Vector3(0.0, 2.5, 0.0), 0.075, 0.035, iron, 0, 7)
	for y: float in [0.5, 1.2, 1.9]:
		kit.stack(Vector3(0.0, y, 0.0), [[0.0, 0.11, 0.11], [0.05, 0.13, 0.13], [0.1, 0.11, 0.11]], 8, Color("#a9772f"))
	node.add_child(_part(kit.build(), WeaponModels.world_material(0.6, 0.45), Vector3.ZERO))
	var ball := SphereMesh.new()
	ball.radius = 0.17
	ball.height = 0.34
	ball.radial_segments = 14
	ball.rings = 7
	var glow := StandardMaterial3D.new()
	glow.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	glow.albedo_color = Color(2.2, 1.7, 3.6)
	node.add_child(_part(ball, glow, Vector3(0.0, 2.6, 0.0)))
	var light := OmniLight3D.new()
	light.position.y = 2.6
	light.omni_range = 7.0
	light.light_color = LIGHTNING
	light.light_energy = 1.6
	light.shadow_enabled = false
	node.add_child(light)
	add_child(node)
	return node
