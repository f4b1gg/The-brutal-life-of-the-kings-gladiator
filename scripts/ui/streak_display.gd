extends Control
## Kill-Serie rechts neben der Mitte: große Zahl, Name der Stufe, Tempo-Bonus und die Zeit bis zum
## nächsten nötigen Kill. Erscheint ab streak.show_from Kills.

const COLORS: Array[String] = ["#eadfc8", "#ffd27a", "#ff9d4a", "#ff6a35", "#ff3c2e", "#ff2450"]

var _streak: Streak
var _punch := 0.0
var _alpha := 0.0
var _count := 0
var _tier := 0
var _lost := 0.0


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func setup(streak: Streak) -> void:
	_streak = streak
	streak.tier_reached.connect(func(tier: int) -> void:
		_punch = 1.0
		Sfx.play("combo", 0.0, 1.0, tier - 1))
	streak.ended.connect(func(_final: int, _final_tier: int) -> void: _lost = 0.6)


func _process(delta: float) -> void:
	if _streak == null:
		return
	if _streak.count > _count:
		_punch = maxf(_punch, 0.35)
	_lost = maxf(0.0, _lost - delta)
	var shown := _streak.count >= Balance.get_int("streak.show_from")
	if _streak.count > 0:
		_count = _streak.count
		_tier = _streak.tier
	_alpha = move_toward(_alpha, 1.0 if shown else 0.0, delta * (8.0 if shown else 2.2))
	_punch = move_toward(_punch, 0.0, delta * 3.2)
	if _alpha <= 0.0 and _streak.count == 0:
		_count = 0
	queue_redraw()


func _draw() -> void:
	if _alpha <= 0.0:
		return
	var font := ThemeDB.fallback_font
	var color := Color(COLORS[clampi(_tier, 0, COLORS.size() - 1)])
	if _streak.count == 0:
		color = color.lerp(Color("#8d8170"), 0.7)
	color.a = _alpha
	var black := Color(0.0, 0.0, 0.0, _alpha)
	var center := Vector2(size.x * 0.875, size.y * 0.4)
	var font_size := roundi(54.0 + 6.0 * _tier + 34.0 * _punch)
	var text := str(_count)
	var width := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
	var pos := center + Vector2(-width * 0.5, 0.0)
	draw_string_outline(font, pos, text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, 12, black)
	draw_string(font, pos, text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, color)
	var title := Texts.t("streak_tier%d" % _tier)
	width = font.get_string_size(title, HORIZONTAL_ALIGNMENT_LEFT, -1, 22).x
	pos = center + Vector2(-width * 0.5, 30.0)
	draw_string_outline(font, pos, title, HORIZONTAL_ALIGNMENT_LEFT, -1, 22, 7, black)
	draw_string(font, pos, title, HORIZONTAL_ALIGNMENT_LEFT, -1, 22, color)
	if _streak.count > 0:
		var share := clampf(_streak.time_left / _streak.window(), 0.0, 1.0)
		draw_rect(Rect2(center.x - 62.0, center.y + 42.0, 124.0, 6.0), Color(0.0, 0.0, 0.0, 0.6 * _alpha))
		draw_rect(Rect2(center.x - 60.0, center.y + 43.0, 120.0 * share, 4.0), color)
	if _tier > 0:
		var bonus := Texts.t("streak_bonus").format({"percent": roundi(Balance.get_float("streak.tempo_per_tier") * _tier * 100.0)})
		width = font.get_string_size(bonus, HORIZONTAL_ALIGNMENT_LEFT, -1, 16).x
		pos = center + Vector2(-width * 0.5, 68.0)
		draw_string_outline(font, pos, bonus, HORIZONTAL_ALIGNMENT_LEFT, -1, 16, 5, black)
		draw_string(font, pos, bonus, HORIZONTAL_ALIGNMENT_LEFT, -1, 16, Color(0.93, 0.88, 0.78, _alpha))
