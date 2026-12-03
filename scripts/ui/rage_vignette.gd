extends ColorRect
## Roter Bildrand im Rage (KONZEPT Juice: Berserker-Ausbruch mit rotem Bildrand und Herzschlag).
## Beim Ausbruch kurz kräftig, dann gleichmäßig mit leichtem Herzschlag-Pulsieren, am Ende blendet er aus.
## Gezeichnet vom Shader shaders/rage_vignette.gdshader. Zahlen in balance.json unter hud.rage.

var _rage: Rage
var _strength := 0.0
var _burst_left := 0.0
var _material: ShaderMaterial


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	color = Color.WHITE
	_material = ShaderMaterial.new()
	_material.shader = load("res://shaders/rage_vignette.gdshader")
	_material.set_shader_parameter("tint", Balance.get_color("hud.rage.vignette_color"))
	material = _material
	visible = false


func setup(rage: Rage) -> void:
	_rage = rage
	_rage.started.connect(func() -> void: _burst_left = Balance.get_float("hud.rage.vignette_burst_time"))


## Für Tests: aktuelle Stärke des Bildrands (0 = unsichtbar).
func get_strength() -> float:
	return _strength


func _process(delta: float) -> void:
	if _rage == null:
		return
	var target := 0.0
	if _rage.is_active():
		var beat := 0.5 + 0.5 * sin(Time.get_ticks_msec() * 0.001 * TAU * Balance.get_float("hud.rage.heartbeat_hz"))
		target = Balance.get_float("hud.rage.vignette_strength") + beat * Balance.get_float("hud.rage.heartbeat_amount")
	if _burst_left > 0.0:
		_burst_left -= delta
		target = maxf(target, Balance.get_float("hud.rage.vignette_burst"))
	if target >= _strength:
		_strength = target
	else:
		_strength = move_toward(_strength, target, delta / Balance.get_float("hud.rage.vignette_fade_time"))
	visible = _strength > 0.001
	_material.set_shader_parameter("strength", _strength)
