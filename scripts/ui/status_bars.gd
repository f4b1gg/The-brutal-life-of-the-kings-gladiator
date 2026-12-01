extends Control
## Leisten unten links (KONZEPT §4 HUD): HP-Leiste (rot), darunter die Ausdauer-Leiste.
## Später kommen darüber die Frustration-Leiste (M5) und in der HP-Leiste der
## dunkelrote, zurückholbare Abschnitt (Heil-Reserve, M5) dazu.

var _health: Health
var _stamina: Stamina
var _margin: float
var _width: float
var _hp_height: float
var _stamina_height: float
var _spacing: float
var _hp_color: Color
var _stamina_color: Color
var _back_color: Color


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	# Auch bei Pause weiterzeichnen, damit der Todesbildschirm die leere HP-Leiste zeigt.
	process_mode = Node.PROCESS_MODE_ALWAYS
	_margin = Balance.get_float("hud.bar_margin_px")
	_width = Balance.get_float("hud.bar_width_px")
	_hp_height = Balance.get_float("hud.hp_bar_height_px")
	_stamina_height = Balance.get_float("hud.stamina_bar_height_px")
	_spacing = Balance.get_float("hud.bar_spacing_px")
	_hp_color = Balance.get_color("hud.hp_color")
	_stamina_color = Balance.get_color("hud.stamina_color")
	_back_color = Balance.get_color("hud.bar_back_color")


func setup(health: Health, stamina: Stamina) -> void:
	_health = health
	_stamina = stamina


func _process(_delta: float) -> void:
	queue_redraw()


func _draw() -> void:
	if _health == null or _stamina == null:
		return
	var stamina_rect := Rect2(_margin, size.y - _margin - _stamina_height, _width, _stamina_height)
	var hp_rect := Rect2(_margin, stamina_rect.position.y - _spacing - _hp_height, _width, _hp_height)
	_draw_bar(hp_rect, _health.current / _health.maximum, _hp_color)
	_draw_bar(stamina_rect, _stamina.current / _stamina.maximum, _stamina_color)


func _draw_bar(rect: Rect2, fraction: float, color: Color) -> void:
	draw_rect(rect, _back_color)
	draw_rect(Rect2(rect.position, Vector2(rect.size.x * clampf(fraction, 0.0, 1.0), rect.size.y)), color)
