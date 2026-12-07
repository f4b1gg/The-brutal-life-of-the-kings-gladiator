extends Control
## XP-Leiste (M5, KONZEPT §4 HUD): dünn am unteren Bildrand über die ganze Breite, füllt sich bis zum
## nächsten Level-up. Rechts darüber das Level ("LV 3"). Nach einem Level-up blinkt sie kurz hell.
## Werte in balance.json unter hud.xp.

var _experience: Experience
var _flash_left := 0.0


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	# Auch bei Pause zeichnen (Kartenwahl, Todesbildschirm).
	process_mode = Node.PROCESS_MODE_ALWAYS


func setup(experience: Experience) -> void:
	_experience = experience
	experience.leveled_up.connect(func(_level: int) -> void: _flash_left = Balance.get_float("hud.xp.flash_time"))


## Für Tests: was die Leiste gerade zeigt.
func get_state() -> Dictionary:
	if _experience == null:
		return {}
	return {"fill": _experience.progress(), "text": _text(), "flash": _flash_left > 0.0}


func _process(delta: float) -> void:
	_flash_left = maxf(0.0, _flash_left - delta)
	queue_redraw()


func _draw() -> void:
	if _experience == null:
		return
	var height := Balance.get_float("hud.xp.height_px")
	var rect := Rect2(0.0, size.y - height, size.x, height)
	draw_rect(rect, Balance.get_color("hud.xp.back_color"))
	var color := Balance.get_color("hud.xp.color")
	if _flash_left > 0.0:
		color = color.lerp(Balance.get_color("hud.xp.flash_color"), _flash_left / Balance.get_float("hud.xp.flash_time"))
	draw_rect(Rect2(rect.position, Vector2(rect.size.x * _experience.progress(), height)), color)
	var font := ThemeDB.fallback_font
	var font_size := Balance.get_int("hud.xp.font_size")
	var text := _text()
	var width := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1.0, font_size).x
	var pos := Vector2(size.x - Balance.get_float("hud.xp.label_right_px") - width, rect.position.y - Balance.get_float("hud.xp.label_gap_px"))
	draw_string_outline(font, pos, text, HORIZONTAL_ALIGNMENT_LEFT, -1.0, font_size, Balance.get_int("hud.xp.outline_px"), Color.BLACK)
	draw_string(font, pos, text, HORIZONTAL_ALIGNMENT_LEFT, -1.0, font_size, Balance.get_color("hud.xp.text_color"))


func _text() -> String:
	return Texts.t("xp_level").format({"level": _experience.level})
