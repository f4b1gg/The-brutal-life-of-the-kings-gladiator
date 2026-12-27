extends SceneTree
## Baut ui/theme.tres und ui/font.tres (Aussehen aller Menüs). Aufruf im Projektordner:
## Godot --headless --path . --script tools/make_theme.gd

func _init() -> void:
	# Schrift aus Windows (nichts heruntergeladen). Fehlt sie, nimmt Godot seine eigene.
	var font := SystemFont.new()
	font.font_names = PackedStringArray(["Palatino Linotype", "Book Antiqua", "Constantia", "Georgia", "serif"])
	font.font_weight = 700
	font.multichannel_signed_distance_field = false
	font.subpixel_positioning = TextServer.SUBPIXEL_POSITIONING_DISABLED
	ResourceSaver.save(font, "res://ui/font.tres")
	var theme := Theme.new()
	theme.default_font = load("res://ui/font.tres")
	theme.default_font_size = 18
	var bone := Color("#eadfc8")
	theme.set_color("font_color", "Label", bone)
	for state: Array in [["normal", "#241812e6", "#7a5a30"], ["hover", "#4a2a18f2", "#e2b45c"], ["pressed", "#6b2417f2", "#ffd98a"], ["focus", "#00000000", "#e2b45c"], ["disabled", "#1b1512b0", "#4a3a28"]]:
		var box := _box(Color(state[1]), Color(state[2]), 2)
		if state[0] == "focus":
			box.draw_center = false
		theme.set_stylebox(state[0], "Button", box)
	theme.set_color("font_color", "Button", bone)
	theme.set_color("font_hover_color", "Button", Color("#ffe6ac"))
	theme.set_color("font_pressed_color", "Button", Color.WHITE)
	theme.set_color("font_focus_color", "Button", Color("#ffe6ac"))
	theme.set_color("font_disabled_color", "Button", Color("#8d8170"))
	theme.set_stylebox("panel", "PanelContainer", _box(Color("#17100cee"), Color("#7a5a30"), 2, 20.0))
	theme.set_stylebox("panel", "Panel", _box(Color("#17100cee"), Color("#7a5a30"), 2, 20.0))
	var track := _box(Color("#3a2a1e"), Color("#7a5a30"), 1, 4.0)
	track.content_margin_top = 4.0
	track.content_margin_bottom = 4.0
	theme.set_stylebox("slider", "HSlider", track)
	var filled := _box(Color("#b8862f"), Color("#e2b45c"), 1, 4.0)
	theme.set_stylebox("grabber_area", "HSlider", filled)
	theme.set_stylebox("grabber_area_highlight", "HSlider", filled)
	ResourceSaver.save(theme, "res://ui/theme.tres")
	quit()


func _box(back: Color, border: Color, width: int, margin := 10.0) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = back
	box.border_color = border
	box.set_border_width_all(width)
	box.set_corner_radius_all(3)
	box.set_content_margin_all(margin)
	box.content_margin_top = margin * 0.6
	box.content_margin_bottom = margin * 0.6
	return box
