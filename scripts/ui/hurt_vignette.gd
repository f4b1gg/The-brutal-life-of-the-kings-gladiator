extends ColorRect
## Der Bildrand wird kurz dunkelrot, wenn der Gladiator Schaden nimmt, je mehr Schaden, desto kräftiger.
## Gleicher Shader wie der Rage-Bildrand, aber dunkler (helles Rot bleibt für Warnungen).

var _strength := 0.0
var _material: ShaderMaterial
var _last := -1.0


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	color = Color.WHITE
	_material = ShaderMaterial.new()
	_material.shader = load("res://shaders/rage_vignette.gdshader")
	_material.set_shader_parameter("tint", Color(0.36, 0.0, 0.0))
	_material.set_shader_parameter("inner", 0.38)
	material = _material
	visible = false


func setup(health: Health) -> void:
	_last = health.current
	health.changed.connect(func(current: float, maximum: float) -> void:
		if current < _last:
			_strength = clampf(_strength + 0.22 + (_last - current) / maximum * 3.0, 0.0, 0.95)
		_last = current)


func _process(delta: float) -> void:
	_strength = move_toward(_strength, 0.0, delta * 1.7)
	visible = _strength > 0.001
	_material.set_shader_parameter("strength", _strength)
