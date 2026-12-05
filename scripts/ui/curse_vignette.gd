extends ColorRect
## Lila Bildrand, wenn ein Magier den Spieler verflucht (Experiment 2026-12-03). Der Fluch ist nicht
## ausweichbar, deshalb soll man ihn wenigstens deutlich spüren: kurz kräftig, dann blendet er aus.
## Solange man brennt, bleibt ein schwacher Rand. Gleicher Shader wie der Rage-Rand.
## Zahlen in balance.json unter hud.spells.

var _curses: Curses
var _strength := 0.0
var _material: ShaderMaterial


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	color = Color.WHITE
	_material = ShaderMaterial.new()
	_material.shader = load("res://shaders/rage_vignette.gdshader")
	_material.set_shader_parameter("tint", Balance.get_color("look.curse_color"))
	material = _material
	visible = false


func setup(curses: Curses) -> void:
	_curses = curses
	_curses.cursed.connect(func(_kind: int) -> void: _strength = maxf(_strength, Balance.get_float("hud.spells.curse_flash")))


## Für Tests: aktuelle Stärke des Bildrands (0 = unsichtbar).
func get_strength() -> float:
	return _strength


func _process(delta: float) -> void:
	if _curses == null:
		return
	var floor_strength := Balance.get_float("hud.spells.burn_glow") if _curses.is_active(Curses.Kind.BURN) else 0.0
	var fade := Balance.get_float("hud.spells.curse_flash") / Balance.get_float("hud.spells.curse_flash_time")
	_strength = maxf(floor_strength, move_toward(_strength, 0.0, fade * delta))
	visible = _strength > 0.001
	_material.set_shader_parameter("strength", _strength)
