extends Control
## Lebensleiste des Riesen oben in der Mitte: Name, rote Leiste, weißer Streifen für frischen Schaden
## und eine Marke bei der Hälfte (dort wird er wütend).

const WIDTH := 620.0
const HEIGHT := 16.0

var _enemies: EnemyManager
var _shown := 0.0
var _ghost := 1.0
var _health := 1.0


func setup(enemies: EnemyManager) -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_enemies = enemies


func _process(delta: float) -> void:
	if _enemies == null:
		return
	var info := _enemies.get_boss_info()
	_shown = move_toward(_shown, 0.0 if info.is_empty() else 1.0, delta * 1.5)
	if info.is_empty():
		_health = 0.0
	else:
		_health = info["health"]
		if _shown < 0.1:
			_ghost = 1.0
	_ghost = maxf(_health, _ghost - delta * 0.25)
	visible = _shown > 0.0
	queue_redraw()


func _draw() -> void:
	var left := (size.x - WIDTH) * 0.5
	var top := 92.0
	var alpha := _shown
	draw_rect(Rect2(left - 3.0, top - 3.0, WIDTH + 6.0, HEIGHT + 6.0), Color(0.05, 0.03, 0.03, 0.85 * alpha))
	draw_rect(Rect2(left, top, WIDTH, HEIGHT), Color(0.2, 0.05, 0.05, alpha))
	draw_rect(Rect2(left, top, WIDTH * _ghost, HEIGHT), Color(0.95, 0.9, 0.85, alpha))
	draw_rect(Rect2(left, top, WIDTH * _health, HEIGHT), Color(0.74, 0.13, 0.1, alpha))
	draw_rect(Rect2(left, top, WIDTH * _health, HEIGHT * 0.35), Color(1.0, 0.5, 0.4, 0.25 * alpha))
	draw_rect(Rect2(left + WIDTH * Balance.get_float("giant.rage_below") - 1.0, top - 3.0, 2.0, HEIGHT + 6.0), Color(1.0, 0.85, 0.5, alpha))
	var font := get_theme_default_font()
	var text := Texts.t("boss_name")
	var width := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 22).x
	var spot := Vector2((size.x - width) * 0.5, top - 10.0)
	draw_string_outline(font, spot, text, HORIZONTAL_ALIGNMENT_LEFT, -1, 22, 6, Color(0, 0, 0, alpha))
	draw_string(font, spot, text, HORIZONTAL_ALIGNMENT_LEFT, -1, 22, Color(1.0, 0.86, 0.6, alpha))
