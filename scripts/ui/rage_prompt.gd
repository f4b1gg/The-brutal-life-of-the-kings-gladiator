extends Control
## Hinweis in der Bildmitte: Bei wenig Leben (rage.low_hp) erinnert er pulsierend daran, dass der Rage
## bereit ist ("Press E to unleash RAGE"). Auslösen geht seit Fabi 2026-12-28 jederzeit.
## Werte in balance.json unter hud.rage_prompt.

var _rage: Rage


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func setup(rage: Rage) -> void:
	_rage = rage


## Für Tests: Steht der Hinweis gerade da, und was steht drin?
func get_state() -> Dictionary:
	return {"visible": _is_shown(), "text": _text()}


func _process(_delta: float) -> void:
	queue_redraw()


func _draw() -> void:
	if not _is_shown():
		return
	var font := ThemeDB.fallback_font
	var font_size := Balance.get_int("hud.rage_prompt.font_size")
	var text := _text()
	var width := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1.0, font_size).x
	var pos := Vector2((size.x - width) * 0.5, size.y * Balance.get_float("hud.rage_prompt.y_fraction"))
	var pulse := 0.5 + 0.5 * sin(Time.get_ticks_msec() * 0.001 * TAU * Balance.get_float("hud.rage_prompt.pulse_hz"))
	var color := Balance.get_color("hud.rage_prompt.color")
	color.a = lerpf(Balance.get_float("hud.rage_prompt.pulse_min_alpha"), 1.0, pulse)
	draw_string_outline(font, pos, text, HORIZONTAL_ALIGNMENT_LEFT, -1.0, font_size, Balance.get_int("hud.rage_prompt.outline_px"), Color(0.0, 0.0, 0.0, color.a))
	draw_string(font, pos, text, HORIZONTAL_ALIGNMENT_LEFT, -1.0, font_size, color)


func _is_shown() -> bool:
	return _rage != null and _rage.can_activate() and _rage.is_low()


func _text() -> String:
	return Texts.t("rage_prompt").format({"key": Rage.key_name()})
