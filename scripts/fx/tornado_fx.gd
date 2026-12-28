class_name TornadoFx
extends Node3D
## Bild zum Tornado (scripts/player/weapons/tornado.gd): drei ineinander drehende Trichter aus Staub,
## Steine, die mitfliegen, ein Sog am Boden, der die Reichweite zeigt, und Staubwolken. Mit der Karte
## Fire Tornado brennt er. Nur Optik, folgt jedes Bild der echten Position.

const HEIGHT := 7.0
const ROCKS := 46

var _tornado: Tornado
var _fx: CombatFx
var _layers: Array[MeshInstance3D] = []
var _ground: MeshInstance3D
var _rocks: MultiMesh
var _light: OmniLight3D
var _fade := 0.0
var _clock := 0.0
var _dust_left := 0.0


func setup(tornado: Tornado, fx: CombatFx) -> void:
	_tornado = tornado
	_fx = fx
	visible = false
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	for k in 3:
		var layer := MeshInstance3D.new()
		layer.mesh = _funnel(0.55 + 0.32 * k, 1.5 + 0.75 * k)
		var material := ShaderMaterial.new()
		material.shader = preload("res://shaders/tornado.gdshader")
		material.set_shader_parameter(&"speed", 1.25 - 0.25 * k)
		material.set_shader_parameter(&"seed", 3.7 * k)
		material.render_priority = 3 - k
		layer.material_override = material
		layer.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(layer)
		_layers.append(layer)
	_ground = MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(2.0, 2.0)
	_ground.mesh = plane
	var swirl := ShaderMaterial.new()
	swirl.shader = preload("res://shaders/swirl.gdshader")
	_ground.material_override = swirl
	_ground.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_ground)
	_rocks = MultiMesh.new()
	_rocks.transform_format = MultiMesh.TRANSFORM_3D
	var kit := MeshKit.new()
	kit.stack(Vector3.ZERO, [[-0.12, 0.05, 0.06], [0.0, 0.13, 0.11], [0.12, 0.04, 0.05]], 5, Color("#6d5a42"))
	_rocks.mesh = kit.build(WeaponModels.world_material(0.0, 0.95))
	_rocks.instance_count = ROCKS
	var instance := MultiMeshInstance3D.new()
	instance.multimesh = _rocks
	instance.custom_aabb = AABB(Vector3(-10, 0, -10), Vector3(20, 9, 20))
	add_child(instance)
	_light = OmniLight3D.new()
	_light.omni_range = 11.0
	_light.position.y = 2.2
	_light.shadow_enabled = false
	add_child(_light)


func clear() -> void:
	_fade = 0.0
	visible = false


func _process(delta: float) -> void:
	if _tornado == null:
		return
	_fade = move_toward(_fade, 1.0 if _tornado.active else 0.0, delta * (6.0 if _tornado.active else 2.6))
	visible = _fade > 0.0
	if not visible:
		return
	_clock += delta
	var goal := Vector3(_tornado.pos.x, 0.0, _tornado.pos.y)
	position = goal if _fade < 0.2 and _tornado.active else position.lerp(goal, 1.0 - exp(-delta * 25.0))
	var burning := _tornado.is_burning()
	var grow := smoothstep(0.0, 1.0, _fade)
	for k in 3:
		var layer := _layers[k]
		layer.rotation.y = -_clock * (9.0 - 2.0 * k)
		layer.scale = Vector3(lerpf(0.35, 1.0, grow), lerpf(0.3, 1.0, grow), lerpf(0.35, 1.0, grow))
		var material := layer.material_override as ShaderMaterial
		material.set_shader_parameter(&"fade", grow * (0.95 - 0.2 * k))
		material.set_shader_parameter(&"glow", 1.0 if burning else 0.0)
		material.set_shader_parameter(&"tint", Color(0.75, 0.2, 0.05) if burning else Color(0.42, 0.32, 0.21))
		material.set_shader_parameter(&"hot", Color(1.0, 0.62, 0.18) if burning else Color(0.86, 0.72, 0.5))
	var reach := _tornado.radius()
	_ground.position.y = 0.045
	_ground.scale = Vector3(reach, 1.0, reach)
	var sand := _ground.material_override as ShaderMaterial
	sand.set_shader_parameter(&"fade", grow * 0.75)
	sand.set_shader_parameter(&"tint", Color(1.0, 0.5, 0.16) if burning else Color(0.97, 0.87, 0.66))
	_light.light_color = Color(1.0, 0.5, 0.2) if burning else Color(1.0, 0.86, 0.62)
	_light.light_energy = grow * (4.5 if burning else 0.8)
	for k in ROCKS:
		var share := fmod(k * 0.618, 1.0)
		var height := 0.3 + 5.2 * fmod(share + _clock * (0.12 + 0.1 * fmod(k * 0.37, 1.0)), 1.0)
		var out := (0.9 + height * 0.42 + 0.7 * sin(k * 2.3)) * lerpf(2.0, 1.0, grow)
		var angle := -_clock * (7.0 - height * 0.55) + k * 2.4
		var size := (0.5 + 0.9 * fmod(k * 0.29, 1.0)) * grow
		_rocks.set_instance_transform(k, Transform3D(Basis.from_euler(Vector3(_clock * 5.0 + k, _clock * 4.0, k)).scaled(Vector3.ONE * maxf(0.001, size)), Vector3(cos(angle) * out, height, sin(angle) * out)))
	_dust_left -= delta
	if _dust_left <= 0.0 and _tornado.active:
		_dust_left = 0.05
		var angle := randf() * TAU
		_fx.puff(position + Vector3(cos(angle), 0.0, sin(angle)) * randf_range(0.6, 2.4), 2, 1.9)
		if burning:
			_fx.sparks(position + Vector3(cos(angle) * 1.2, randf_range(0.3, 2.5), sin(angle) * 1.2), Vector3.UP, 4, Color(1.0, 0.6, 0.2))


## Trichter: unten schmal, oben weit.
func _funnel(bottom: float, top: float) -> ArrayMesh:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var around := 24
	var levels := 12
	for y in levels:
		for s in around:
			for corner: Array in [[0, 0], [1, 0], [1, 1], [0, 0], [1, 1], [0, 1]]:
				var u := float(s + corner[0]) / around
				var v := float(y + corner[1]) / levels
				var size := lerpf(bottom, top, pow(v, 1.5))
				tool.set_uv(Vector2(u, v))
				tool.add_vertex(Vector3(cos(u * TAU) * size, v * HEIGHT, sin(u * TAU) * size))
	return tool.commit()
