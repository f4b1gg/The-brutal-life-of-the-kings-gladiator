extends Control
## Fadenkreuz: kleiner Punkt in der Bildmitte (KONZEPT §4 HUD), mit dunklem Rand,
## damit er auf hellem Sand und dunklen Toren sichtbar bleibt.

var _radius: float
var _outline: float
var _color: Color
var _outline_color: Color


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_radius = Balance.get_float("hud.crosshair_radius_px")
	_outline = Balance.get_float("hud.crosshair_outline_px")
	_color = Balance.get_color("hud.crosshair_color")
	_outline_color = Balance.get_color("hud.crosshair_outline_color")
	resized.connect(queue_redraw)


func _draw() -> void:
	var center := size * 0.5
	draw_circle(center, _radius + _outline, _outline_color)
	draw_circle(center, _radius, _color)
