extends Control
## Lebensleiste des Riesen oben in der Mitte: Name, rote Leiste, weißer Streifen für frischen Schaden
## und eine Marke bei der Hälfte (dort wird er wütend).
## Darunter seine Haltung (Fabi 2026-12-28): goldene Leiste, füllt sich von der Mitte nach außen. Voll =
## er bricht zusammen, dann läuft sie ab, und in der Bildmitte steht der Hinweis auf den Gnadenstoß.

const WIDTH := 620.0
const HEIGHT := 16.0

var _enemies: EnemyManager
var _shown := 0.0
var _ghost := 1.0
var _health := 1.0
var _stance := 0.0
var _stance_jump := 0.0 # blitzt, wenn die Haltung einen Schlag abbekommt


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
		var next: float = info["stance"]
		if next > _stance + 0.05:
			_stance_jump = 1.0
		_stance = next
	_stance_jump = maxf(0.0, _stance_jump - delta * 3.0)
	_ghost = maxf(_health, _ghost - delta * 0.25)
	visible = _shown > 0.0
	queue_redraw()


func _draw() -> void:
	var left := (size.x - WIDTH) * 0.5
	var top := 114.0 # unter der Leiste des Publikums
	var alpha := _shown
	draw_rect(Rect2(left - 3.0, top - 3.0, WIDTH + 6.0, HEIGHT + 6.0), Color(0.05, 0.03, 0.03, 0.85 * alpha))
	draw_rect(Rect2(left, top, WIDTH, HEIGHT), Color(0.2, 0.05, 0.05, alpha))
	draw_rect(Rect2(left, top, WIDTH * _ghost, HEIGHT), Color(0.95, 0.9, 0.85, alpha))
	draw_rect(Rect2(left, top, WIDTH * _health, HEIGHT), Color(0.74, 0.13, 0.1, alpha))
	draw_rect(Rect2(left, top, WIDTH * _health, HEIGHT * 0.35), Color(1.0, 0.5, 0.4, 0.25 * alpha))
	draw_rect(Rect2(left + WIDTH * Balance.get_float("giant.rage_below") - 1.0, top - 3.0, 2.0, HEIGHT + 6.0), Color(1.0, 0.85, 0.5, alpha))
	var font := get_theme_default_font()
	_draw_stance(font, left, top + HEIGHT + 7.0, alpha)
	var text := Texts.t("boss_name")
	var width := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 22).x
	var spot := Vector2((size.x - width) * 0.5, top - 10.0)
	draw_string_outline(font, spot, text, HORIZONTAL_ALIGNMENT_LEFT, -1, 22, 6, Color(0, 0, 0, alpha))
	draw_string(font, spot, text, HORIZONTAL_ALIGNMENT_LEFT, -1, 22, Color(1.0, 0.86, 0.6, alpha))


func _draw_stance(font: Font, left: float, top: float, alpha: float) -> void:
	var info := _enemies.get_boss_info()
	var broken: bool = not info.is_empty() and info["broken"]
	var share := _stance
	var color := Color(1.0, 0.76, 0.26).lerp(Color(1.0, 0.45, 0.15), _stance)
	var pulse := 0.5 + 0.5 * sin(Time.get_ticks_msec() * 0.012)
	if broken:
		share = clampf(float(info["down_left"]) / Balance.get_float("giant.stance.down_time"), 0.0, 1.0)
		color = Color(1.0, 0.95, 0.75).lerp(Color(1.0, 0.7, 0.2), pulse)
	color = color.lerp(Color.WHITE, _stance_jump * 0.8)
	color.a = alpha
	var half := WIDTH * 0.5 * share
	draw_rect(Rect2(left - 3.0, top - 3.0, WIDTH + 6.0, 9.0 + 6.0), Color(0.05, 0.03, 0.03, 0.85 * alpha))
	draw_rect(Rect2(left, top, WIDTH, 9.0), Color(0.22, 0.16, 0.06, alpha))
	draw_rect(Rect2(left + WIDTH * 0.5 - half, top, half * 2.0, 9.0), color)
	var label := Texts.t("boss_stance")
	draw_string_outline(font, Vector2(left + WIDTH + 12.0, top + 10.0), label, HORIZONTAL_ALIGNMENT_LEFT, -1, 15, 5, Color(0, 0, 0, alpha))
	draw_string(font, Vector2(left + WIDTH + 12.0, top + 10.0), label, HORIZONTAL_ALIGNMENT_LEFT, -1, 15, color)
	if info.is_empty() or not info["execute"] or not _can_click():
		return
	var text := Texts.t("boss_execute")
	var font_size := 38 + roundi(4.0 * pulse)
	var width := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
	var spot := Vector2((size.x - width) * 0.5, size.y * 0.66)
	draw_string_outline(font, spot, text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, 12, Color.BLACK)
	draw_string(font, spot, text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, Color(1.0, 0.82, 0.35))


## Während der Gnadenstoß schon läuft, braucht es die Aufforderung nicht mehr.
func _can_click() -> bool:
	var player := _enemies.player as Player
	return player == null or player.sword.get_state() == Sword.State.READY
