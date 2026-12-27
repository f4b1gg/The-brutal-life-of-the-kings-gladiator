class_name CombatFx
extends Node3D
## Treffergefühl (KONZEPT §4 Juice): Blutspritzer und Flecken im Sand, Funken an Schild und Parade,
## Staub, Schwertspur, kurze Kamerastöße, winzige Zeitlupe bei großen Treffern, und das Publikum
## reagiert. Hört nur auf Signale, ändert keine Spielwerte. Teilchen laufen auf der Grafikkarte,
## jede Wolke kostet hier nur ein paar Aufrufe.

const STAINS := 260
const FLAGS := GPUParticles3D.EMIT_FLAG_POSITION | GPUParticles3D.EMIT_FLAG_ROTATION_SCALE | GPUParticles3D.EMIT_FLAG_VELOCITY | GPUParticles3D.EMIT_FLAG_COLOR

var _blood: GPUParticles3D
var _sparks: GPUParticles3D
var _dust: GPUParticles3D
var _stains: MultiMesh
var _stain_material: ShaderMaterial
var _next_stain := 0
var _slash: MeshInstance3D
var _slash_material: ShaderMaterial
var _slash_time := 0.0
var _slash_length := 0.2
var _flash: OmniLight3D
var _clock := 0.0
var _last_stop := -10.0
var _kills_in_frame := 0
var _hits_in_frame := 0

var _player: Player
var _enemies: EnemyManager
var _colosseum: Colosseum


func setup(player: Player, enemies: EnemyManager, colosseum: Colosseum) -> void:
	_player = player
	_enemies = enemies
	_colosseum = colosseum
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	_blood = _particles(2200, 0.75, _box_mesh(Vector3(0.022, 0.075, 0.022), _drop_material(false)), -15.0, true)
	_sparks = _particles(700, 0.42, _box_mesh(Vector3(0.014, 0.13, 0.014), _drop_material(true)), -11.0, true)
	_dust = _particles(500, 1.1, _dust_mesh(), 0.5, false)
	_create_stains()
	_create_slash()
	_flash = OmniLight3D.new()
	_flash.omni_range = 7.0
	_flash.light_energy = 0.0
	_flash.shadow_enabled = false
	add_child(_flash)
	enemies.enemy_struck.connect(_on_struck)
	enemies.attack_parried.connect(_on_parried)
	enemies.boss_event.connect(_on_boss_event)
	enemies.boss_died.connect(_on_boss_died)
	enemies.player_hit.connect(_on_player_hit)
	enemies.player_knocked.connect(func(_d: Vector3, _m: float, _s: float) -> void: player.camera_rig.kick(-4.0, 5.0))
	player.sword.acted.connect(_on_acted)
	player.rage.started.connect(func() -> void:
		player.camera_rig.kick(2.5, 0.0)
		player.camera_rig.push_fov(9.0)
		ring_of_dust(player.global_position, 3.5, 26))


## Neuer Run: Sand wieder sauber.
func clear() -> void:
	for k in STAINS:
		_stains.set_instance_custom_data(k, Color(0.0, -1000.0, 0.0, 0.0))


func _process(delta: float) -> void:
	if _player == null:
		return
	_clock += delta
	_stain_material.set_shader_parameter(&"now", _clock)
	if _slash.visible:
		_slash_time += delta
		var progress := _slash_time / _slash_length
		_slash_material.set_shader_parameter(&"progress", progress)
		_slash.visible = progress < 1.0
	_flash.light_energy = move_toward(_flash.light_energy, 0.0, delta * 26.0)
	# Viele Kills im selben Moment: winzige Zeitlupe und Kamerastoß, aber nicht dauernd.
	if _hits_in_frame > 0:
		_player.camera_rig.kick(-0.25 - 0.08 * minf(_hits_in_frame, 8.0), 0.0)
		if _kills_in_frame >= 3 and _clock - _last_stop > 0.7:
			_last_stop = _clock
			_player.sword.hitstop(0.05, 0.12)
	_hits_in_frame = 0
	_kills_in_frame = 0


# --- Signale ---

func _on_struck(pos: Vector3, direction: Vector3, type: int, killed: bool, blocked: bool) -> void:
	_hits_in_frame += 1
	var chest := pos + Vector3(0.0, 1.15, 0.0)
	if blocked:
		sparks(chest - direction * 0.35, -direction, 7, Color(1.0, 0.86, 0.6))
	else:
		blood(chest, direction, 26 if killed else 11, 1.4 if killed else 1.0)
	if killed:
		_kills_in_frame += 1
		stain(pos + direction * 0.7, randf_range(1.0, 1.7))
		_colosseum.cheer(0.05)
		_colosseum.king.react(0.1)
		if type != EnemyManager.Type.RECRUIT:
			_colosseum.cheer(0.08)
	elif randf() < 0.35 and not blocked:
		stain(pos + direction * randf_range(0.3, 0.9), randf_range(0.25, 0.55))


func _on_parried(pos: Vector3) -> void:
	var here := _player.global_position
	var to := (pos - here).normalized()
	var spot := here + to * 0.75 + Vector3.UP * 1.55
	sparks(spot, -to, 26, Color(1.0, 0.8, 0.4))
	_flash.global_position = spot
	_flash.light_color = Color(1.0, 0.8, 0.45)
	_flash.light_energy = 5.0
	_player.camera_rig.kick(1.4, randf_range(-1.6, 1.6))
	_colosseum.cheer(0.1)


func _on_player_hit(damage: float, _type: int, from: Vector3) -> void:
	var side: float = _player.camera_rig.to_view_flat(from).normalized().x
	_player.camera_rig.kick(-minf(3.0, 0.7 + damage * 0.1), side * minf(4.0, 1.0 + damage * 0.12))
	_colosseum.cheer(-0.04)


func _on_boss_event(kind: String, pos: Vector3) -> void:
	var rig := _player.camera_rig
	# Je näher er ist, desto mehr bebt es.
	var near := clampf(1.0 - pos.distance_to(_player.global_position) / 26.0, 0.1, 1.0)
	match kind:
		"step":
			rig.kick(-0.7 * near, randf_range(-0.4, 0.4) * near)
			puff(pos, 5, 1.6)
		"roar", "enrage":
			rig.shiver(1.5, 1.3 * near)
			ring_of_dust(pos, 5.0, 30)
			_colosseum.cheer(0.6)
			_colosseum.king.react(-0.6 if kind == "enrage" else 0.8)
		"swing":
			ring_of_dust(pos, 5.5, 18)
		"stomp":
			rig.kick(-6.0 * near, 2.0 * near)
			rig.shiver(0.35, 1.0 * near)
			ring_of_dust(pos, 9.0, 46)
			ring_of_dust(pos, 5.0, 26)
		"rock_hit":
			rig.kick(-3.0 * near, randf_range(-1.5, 1.5) * near)
			ring_of_dust(pos, 5.0, 26)
			for k in 14:
				var out := Vector3(randf_range(-1.0, 1.0), 0.0, randf_range(-1.0, 1.0))
				_blood.emit_particle(Transform3D(Basis.from_scale(Vector3.ONE * randf_range(2.0, 5.0)), pos + Vector3.UP * 0.3), out * 5.0 + Vector3.UP * randf_range(3.0, 7.0), Color(0.2, 0.17, 0.14), Color.WHITE, FLAGS)
		"stagger":
			sparks(pos + Vector3.UP * 2.6, (_player.global_position - pos).normalized(), 40, Color(1.0, 0.8, 0.4))
			_colosseum.cheer(0.4)
		"fall":
			rig.kick(-7.0 * near, 3.0)
			rig.shiver(0.6, 1.4 * near)
			for k in 3:
				ring_of_dust(pos + Vector3(randf_range(-1.5, 1.5), 0.0, randf_range(-1.5, 1.5)), 6.0 + 2.0 * k, 34)


## Der Riese fällt: eine halbe Sekunde Zeitlupe (KONZEPT Juice).
func _on_boss_died(pos: Vector3) -> void:
	_player.sword.hitstop(0.9, 0.18)
	for k in 5:
		blood(pos + Vector3.UP * (1.2 + 0.6 * k), Vector3(randf_range(-1.0, 1.0), 0.3, randf_range(-1.0, 1.0)), 40, 1.8)
		stain(pos + Vector3(randf_range(-1.5, 1.5), 0.0, randf_range(-1.5, 1.5)), 3.0)
	_colosseum.cheer(1.0)
	_colosseum.king.mood = King.Mood.BEATEN


func _on_acted(kind: String) -> void:
	var rig := _player.camera_rig
	var ground := _player.global_position
	match kind:
		"swing":
			_start_slash(0.24 / _player.sword.attack_speed(), false)
			rig.kick(0.0, 0.7)
		"counter":
			rig.kick(-1.2, 0.0)
			rig.push_fov(-5.0)
		"dash":
			rig.push_fov(8.0)
			puff(ground, 9, 1.5)
		"land":
			rig.kick(-2.6, 0.0)
			ring_of_dust(ground, 3.0, 20)
		"slam":
			_start_slash(0.3, true)
			rig.kick(-3.6, 1.5)
			ring_of_dust(ground, 4.5, 34)
		"throw":
			rig.kick(-0.5, -0.4)


# --- Effekte ---

func blood(pos: Vector3, direction: Vector3, count: int, power: float) -> void:
	for k in count:
		var spread := Vector3(randf_range(-1.0, 1.0), randf_range(-0.2, 1.3), randf_range(-1.0, 1.0))
		var velocity := (direction * randf_range(1.5, 5.0) + spread * 2.1) * power
		var shade := randf_range(0.55, 1.0)
		var size := randf_range(0.6, 1.7)
		_blood.emit_particle(Transform3D(Basis.from_scale(Vector3.ONE * size), pos + spread * 0.12), velocity, Color(0.2 * shade, 0.008 * shade, 0.008 * shade), Color.WHITE, FLAGS)


func sparks(pos: Vector3, direction: Vector3, count: int, color: Color) -> void:
	for k in count:
		var spread := Vector3(randf_range(-1.0, 1.0), randf_range(-0.6, 1.1), randf_range(-1.0, 1.0))
		_sparks.emit_particle(Transform3D(Basis.from_scale(Vector3.ONE * randf_range(0.5, 1.3)), pos), direction * randf_range(0.5, 3.0) + spread * 4.2, color, Color.WHITE, FLAGS)


func puff(pos: Vector3, count: int, size: float) -> void:
	for k in count:
		var spread := Vector3(randf_range(-1.0, 1.0), 0.0, randf_range(-1.0, 1.0))
		_dust.emit_particle(Transform3D(Basis.from_scale(Vector3.ONE * size * randf_range(0.6, 1.2)), pos + spread * 0.5 + Vector3.UP * 0.2), spread * 1.1 + Vector3.UP * randf_range(0.2, 1.0), Color(0.82, 0.72, 0.56, randf_range(0.18, 0.4)), Color.WHITE, FLAGS)


func ring_of_dust(center: Vector3, speed: float, count: int) -> void:
	for k in count:
		var angle := TAU * k / count + randf() * 0.2
		var out := Vector3(cos(angle), 0.0, sin(angle))
		_dust.emit_particle(Transform3D(Basis.from_scale(Vector3.ONE * randf_range(1.0, 1.9)), center + out * 0.7 + Vector3.UP * 0.2), out * speed * randf_range(0.8, 1.3) + Vector3.UP * randf_range(0.3, 1.2), Color(0.82, 0.72, 0.56, 0.4), Color.WHITE, FLAGS)


func stain(pos: Vector3, size: float) -> void:
	var height := 0.012 + 0.00005 * _next_stain
	_stains.set_instance_transform(_next_stain, Transform3D(Basis(Vector3.UP, randf() * TAU).scaled(Vector3(size, 1.0, size)), Vector3(pos.x, height, pos.z)))
	_stains.set_instance_custom_data(_next_stain, Color(randf(), _clock, randf_range(0.75, 1.0), 0.0))
	_next_stain = (_next_stain + 1) % STAINS


## tilt = der Bogen kommt von oben (Abschluss-Schlag), sonst quer von rechts nach links.
func _start_slash(length: float, from_above: bool) -> void:
	if _player.sword.weapon != "schwert":
		return
	_slash_length = length
	_slash_time = 0.0
	_slash.rotation = Vector3(deg_to_rad(randf_range(-6.0, 4.0)), 0.0, deg_to_rad(-82.0 if from_above else randf_range(-20.0, -8.0)))
	_slash_material.set_shader_parameter(&"tint", Color(1.0, 0.45, 0.25) if _player.rage.is_active() else Color(0.85, 0.92, 1.0))
	_slash_material.set_shader_parameter(&"progress", 0.0)
	_slash.visible = true


# --- Aufbau ---

func _particles(amount: int, lifetime: float, mesh: Mesh, gravity: float, stretch: bool) -> GPUParticles3D:
	var node := GPUParticles3D.new()
	var process := ShaderMaterial.new()
	process.shader = preload("res://shaders/fx_particles.gdshader")
	process.set_shader_parameter(&"gravity", gravity)
	process.set_shader_parameter(&"drag", 0.4 if stretch else 2.6)
	process.set_shader_parameter(&"size_start", 1.0 if stretch else 0.5)
	process.set_shader_parameter(&"size_end", 0.15 if stretch else 1.5)
	process.set_shader_parameter(&"fade", 0.0 if stretch else 1.0)
	process.set_shader_parameter(&"sticks", stretch)
	node.process_material = process
	node.amount = amount
	node.lifetime = lifetime
	node.local_coords = false
	node.fixed_fps = 0
	node.interpolate = false
	node.emitting = false
	node.visibility_aabb = AABB(Vector3(-60, -2, -60), Vector3(120, 30, 120))
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if stretch:
		node.transform_align = GPUParticles3D.TRANSFORM_ALIGN_Y_TO_VELOCITY
	node.draw_pass_1 = mesh
	add_child(node)
	return node


func _box_mesh(size: Vector3, material: Material) -> BoxMesh:
	var mesh := BoxMesh.new()
	mesh.size = size
	mesh.material = material
	return mesh


func _drop_material(glowing: bool) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.vertex_color_use_as_albedo = true
	material.roughness = 0.35
	if glowing:
		material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		material.albedo_color = Color(2.6, 2.6, 2.6)
	return material


func _dust_mesh() -> QuadMesh:
	var mesh := QuadMesh.new()
	mesh.size = Vector2(0.9, 0.9)
	var material := StandardMaterial3D.new()
	material.vertex_color_use_as_albedo = true
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	material.billboard_keep_scale = true
	material.particles_anim_h_frames = 1
	material.particles_anim_v_frames = 1
	material.particles_anim_loop = false
	material.shading_mode = BaseMaterial3D.SHADING_MODE_PER_VERTEX
	material.proximity_fade_enabled = true
	material.proximity_fade_distance = 0.4
	var gradient := Gradient.new()
	gradient.set_color(0, Color.WHITE)
	gradient.set_color(1, Color(1.0, 1.0, 1.0, 0.0))
	var texture := GradientTexture2D.new()
	texture.gradient = gradient
	texture.fill = GradientTexture2D.FILL_RADIAL
	texture.fill_from = Vector2(0.5, 0.5)
	texture.fill_to = Vector2(1.0, 0.5)
	material.albedo_texture = texture
	mesh.material = material
	return mesh


func _create_stains() -> void:
	_stains = MultiMesh.new()
	_stains.transform_format = MultiMesh.TRANSFORM_3D
	_stains.use_custom_data = true
	var plane := PlaneMesh.new()
	plane.size = Vector2.ONE
	_stain_material = ShaderMaterial.new()
	_stain_material.shader = preload("res://shaders/stain.gdshader")
	plane.material = _stain_material
	_stains.mesh = plane
	_stains.instance_count = STAINS
	for k in STAINS:
		_stains.set_instance_transform(k, Transform3D(Basis.from_scale(Vector3.ONE * 0.001), Vector3(0.0, -5.0, 0.0)))
	clear()
	var instance := MultiMeshInstance3D.new()
	instance.multimesh = _stains
	instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	instance.custom_aabb = AABB(Vector3(-32, -1, -22), Vector3(64, 2, 44))
	add_child(instance)


## Bogen (Kreisring-Ausschnitt) vor der Kamera, UV.x = entlang des Schlags, UV.y = nach außen.
func _create_slash() -> void:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var steps := 28
	for s in steps:
		for corner: Array in [[0, 0], [1, 0], [1, 1], [0, 0], [1, 1], [0, 1]]:
			var u := float(s + corner[0]) / steps
			var v := float(corner[1])
			var angle := lerpf(deg_to_rad(78.0), deg_to_rad(-78.0), u)
			var radius := lerpf(0.75, 1.75, v)
			tool.set_uv(Vector2(u, v))
			# Außen höher als innen (wie ein Trichter), sonst sähe man das Band nur von der Kante.
			tool.add_vertex(Vector3(sin(angle) * radius, lerpf(-0.62, -0.12, v), -cos(angle) * radius))
	_slash_material = ShaderMaterial.new()
	_slash_material.shader = preload("res://shaders/slash.gdshader")
	_slash_material.render_priority = 20
	_slash = MeshInstance3D.new()
	_slash.mesh = tool.commit()
	_slash.material_override = _slash_material
	_slash.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_slash.visible = false
	_player.camera_rig.get_camera().add_child(_slash)
