extends Control
## Gunst des Publikums oben in der Mitte, unter dem Kill-Zähler (Experiment, KONZEPT §12 #17).
## Die Leiste zeigt 0 bis 120. Ein Strich markiert 100, dahinter liegt die Überladung (weiß).
## Unter 25 blinkt sie rot: Das Publikum langweilt sich, bei 0 schockt der König.
## Nach einem Geschenk steht kurz "The crowd cheers!" daneben. Zahlen in balance.json unter hud.favor.

var _favor: Favor


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	process_mode = Node.PROCESS_MODE_ALWAYS # auch auf dem Todesbildschirm die leere Leiste zeigen


func setup(favor: Favor) -> void:
	_favor = favor


## Für Tests: {"visible", "fill": 0..1 (Anteil an 120), "warning": blinkt rot?, "cheering": Jubel-Text?}.
func get_state() -> Dictionary:
	if _favor == null or not _favor.enabled:
		return {"visible": false, "fill": 0.0, "warning": false, "cheering": false}
	return {
		"visible": true,
		"fill": _favor.value / Balance.get_float("favor.max"),
		"warning": _favor.is_warning(),
		"cheering": _favor.since_reward < Balance.get_float("hud.favor.cheer_time"),
	}


func _process(_delta: float) -> void:
	queue_redraw()


func _draw() -> void:
	var state := get_state()
	if not state["visible"]:
		return
	var width := Balance.get_float("hud.favor.width_px")
	var height := Balance.get_float("hud.favor.height_px")
	var rect := Rect2((size.x - width) * 0.5, Balance.get_float("hud.favor.top_px"), width, height)
	var max_value := Balance.get_float("favor.max")
	var full_x := rect.position.x + width * Balance.get_float("favor.full") / max_value
	draw_rect(rect, Balance.get_color("hud.bar_back_color"))
	var color := Balance.get_color("hud.favor.color")
	if state["warning"]:
		var pulse := 0.5 + 0.5 * sin(Time.get_ticks_msec() * 0.001 * TAU * Balance.get_float("hud.favor.warning_pulse_hz"))
		color = color.lerp(Balance.get_color("hud.favor.warning_color"), 0.4 + 0.6 * pulse)
	var fill_x := rect.position.x + width * clampf(state["fill"], 0.0, 1.0)
	draw_rect(Rect2(rect.position, Vector2(minf(fill_x, full_x) - rect.position.x, height)), color)
	if fill_x > full_x:
		draw_rect(Rect2(full_x, rect.position.y, fill_x - full_x, height), Balance.get_color("hud.favor.overcharge_color"))
	draw_line(Vector2(full_x, rect.position.y - 2.0), Vector2(full_x, rect.end.y + 2.0), Balance.get_color("hud.favor.marker_color"), Balance.get_float("hud.favor.marker_width_px"))
	# Links "CROWD", rechts der Wert oder der Jubel.
	var font := ThemeDB.fallback_font
	var font_size := Balance.get_int("hud.favor.font_size")
	var gap := Balance.get_float("hud.favor.label_gap_px")
	var baseline := rect.position.y + height * 0.5 + font_size * 0.35
	var label := Texts.t("favor_label")
	var label_width := font.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1.0, font_size).x
	_draw_text(font, Vector2(rect.position.x - gap - label_width, baseline), label, font_size, Balance.get_color("hud.favor.warning_color") if state["warning"] else Color.WHITE)
	var right := Texts.t("favor_cheer") if state["cheering"] else str(floori(_favor.value))
	_draw_text(font, Vector2(rect.end.x + gap, baseline), right, font_size, Balance.get_color("hud.favor.gift_color") if state["cheering"] else Color.WHITE)


func _draw_text(font: Font, pos: Vector2, text: String, font_size: int, color: Color) -> void:
	draw_string_outline(font, pos, text, HORIZONTAL_ALIGNMENT_LEFT, -1.0, font_size, Balance.get_int("hud.favor.text_outline_px"), Balance.get_color("hud.favor.text_outline_color"))
	draw_string(font, pos, text, HORIZONTAL_ALIGNMENT_LEFT, -1.0, font_size, color)
