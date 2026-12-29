extends Control
## Wellen-Anzeige (M4, KONZEPT §4 HUD: "oben Mitte Welle"): oben links neben dem Kill-Zähler
## "Wave 3/8" und die Zeit, bis die nächste Welle spätestens kommt. Beim Start einer Welle steht
## groß "WAVE 3" in der Bildmitte. Nach der letzten Welle: "The Giant's gate opens..." (Riese in M7).
## Zahlen in balance.json unter hud.wave, Texte in texts.csv.

var _spawner: WaveSpawner
var _endless: EndlessMode
var _label: Label
var _banner: Label
var _banner_left := 0.0


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_label = _make_label(Balance.get_int("hud.wave.font_size"), Balance.get_color("hud.wave.color"))
	_banner = _make_label(Balance.get_int("hud.wave.banner_font_size"), Balance.get_color("hud.wave.banner_color"))
	_label.visible = false
	_banner.visible = false


func setup(spawner: WaveSpawner, endless: EndlessMode = null) -> void:
	_spawner = spawner
	_endless = endless
	if endless != null:
		endless.surged.connect(_on_surged)
	spawner.wave_started.connect(_on_wave_started)
	spawner.all_waves_cleared.connect(_on_all_cleared)


## Neuer Run: kein Banner mehr vom alten Run.
func reset() -> void:
	_banner_left = 0.0
	_banner.visible = false


## Für Tests: {"visible": Zeile oben sichtbar?, "text": Zeile oben, "banner": großer Text, "banner_visible": bool}
func get_state() -> Dictionary:
	return {"visible": _label.visible, "text": _label.text, "banner": _banner.text, "banner_visible": _banner.visible}


func _on_wave_started(number: int) -> void:
	_show_banner(Texts.t("wave_banner").format({"wave": number}), Balance.get_color("hud.wave.banner_color"))


## "SURGE 7" und darunter das Thema der Stufe, z. B. "ARROW RAIN" (EndlessMode.event), oder der Riese.
func _on_surged(number: int) -> void:
	var step := _endless.nightmare()
	var text := Texts.t("endless_banner").format({"surge": number}) if step == 0 else Texts.t("endless_banner_nightmare").format({"step": step})
	if not _endless.event.is_empty():
		text += "\n" + Texts.t("event_" + _endless.event)
	elif _endless.giant_now:
		text += "\n" + Texts.t("event_giant")
	_show_banner(text, Balance.get_color("hud.wave.final_color"))


func _on_all_cleared() -> void:
	_show_banner(Texts.t("wave_final_banner"), Balance.get_color("hud.wave.final_color"))


func _show_banner(text: String, color: Color) -> void:
	_banner.text = text
	_banner.add_theme_color_override("font_color", color)
	_banner_left = Balance.get_float("hud.wave.banner_time")


func _process(delta: float) -> void:
	var endless := _endless != null and _endless.active
	var active: bool = endless or (_spawner != null and _spawner.enabled and _spawner.wave > 0)
	_label.visible = active
	if active:
		if endless:
			# Endlos-Modus: Zeit, lebende Gegner und Nachschub pro Sekunde.
			var time := int(_endless.time)
			_label.text = Texts.t("endless_label").format({"time": "%d:%02d" % [time / 60, time % 60], "alive": _endless._manager.get_count(), "rate": "%.0f" % _endless.rate() if _endless.rate() >= 10.0 else "%.1f" % _endless.rate()})
		elif _spawner.all_cleared:
			_label.text = Texts.t("wave_final")
		else:
			var seconds := ceili(_spawner.get_time_left())
			_label.text = Texts.t("wave_label").format({
				"wave": _spawner.wave,
				"count": _spawner.get_wave_count(),
				"time": "%d:%02d" % [seconds / 60, seconds % 60],
			})
		var label_size := _label.get_minimum_size()
		_label.position = Vector2(size.x * 0.5 - Balance.get_float("hud.wave.right_edge_offset_px") - label_size.x, Balance.get_float("hud.wave.top_px"))
	_banner_left = maxf(0.0, _banner_left - delta)
	_banner.visible = _banner_left > 0.0
	if _banner.visible:
		_banner.modulate.a = clampf(_banner_left / Balance.get_float("hud.wave.banner_fade"), 0.0, 1.0)
		var banner_size := _banner.get_minimum_size()
		_banner.position = Vector2((size.x - banner_size.x) * 0.5, size.y * Balance.get_float("hud.wave.banner_y_fraction") - banner_size.y * 0.5)


func _make_label(font_size: int, color: Color) -> Label:
	var label := Label.new()
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", color)
	label.add_theme_color_override("font_outline_color", Color.BLACK)
	label.add_theme_constant_override("outline_size", Balance.get_int("hud.wave.outline_px"))
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	add_child(label)
	return label
