extends CanvasLayer
## Pausenmenü (Esc) mit Reglern für Sichtfeld und Mausempfindlichkeit (KONZEPT §10, M0).
## Dazu die Test-Spielphasen Early / Mid / Late (Fabi 2026-12-03): Ein Klick schließt das Menü und
## startet einen neuen Run mit der Stärke dieser Phase (Werte in balance.json unter "phases").
## Läuft auch weiter, wenn das Spiel pausiert ist (process_mode = Always).
## Später kommt hier die Narben-Ansicht dazu (M7).

signal menu_requested

@onready var _title: Label = %Title
@onready var _fov_label: Label = %FovLabel
@onready var _fov_slider: HSlider = %FovSlider
@onready var _fov_value: Label = %FovValue
@onready var _sensitivity_label: Label = %SensitivityLabel
@onready var _sensitivity_slider: HSlider = %SensitivitySlider
@onready var _sensitivity_value: Label = %SensitivityValue
@onready var _phase_label: Label = %PhaseLabel
@onready var _phase_buttons: HBoxContainer = %PhaseButtons
@onready var _phase_hint: Label = %PhaseHint
@onready var _resume_button: Button = %ResumeButton
@onready var _quit_button: Button = %QuitButton

var _refresh_extra: Array[Callable] = []
var _upgrades: Upgrades
var _build: RichTextLabel
var _build_panel: PanelContainer
var _from_menu := false # als Einstellungen aus dem Hauptmenü geöffnet
var _menu_button: Button


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	visible = false

	_title.text = Texts.t("pause_title")
	_fov_label.text = Texts.t("pause_fov")
	_sensitivity_label.text = Texts.t("pause_mouse_sensitivity")
	_phase_label.text = Texts.t("pause_phase")
	_phase_hint.text = Texts.t("pause_phase_hint")
	_resume_button.text = Texts.t("pause_resume")
	_create_phase_buttons()
	_create_extra_sliders()
	_quit_button.text = Texts.t("pause_quit")
	_menu_button = Button.new()
	_menu_button.text = Texts.t("menu_button")
	_menu_button.pressed.connect(func() -> void:
		visible = false
		menu_requested.emit())
	_quit_button.get_parent().add_child(_menu_button)
	_quit_button.get_parent().move_child(_menu_button, _quit_button.get_index())

	_fov_slider.min_value = Balance.get_float("camera.fov_min")
	_fov_slider.max_value = Balance.get_float("camera.fov_max")
	_fov_slider.step = Balance.get_float("camera.fov_step")
	_fov_slider.value = Settings.fov
	_sensitivity_slider.min_value = Balance.get_float("mouse.sensitivity_min")
	_sensitivity_slider.max_value = Balance.get_float("mouse.sensitivity_max")
	_sensitivity_slider.step = Balance.get_float("mouse.sensitivity_step")
	_sensitivity_slider.value = Settings.mouse_sensitivity
	_update_value_labels()

	_fov_slider.value_changed.connect(_on_fov_changed)
	_sensitivity_slider.value_changed.connect(_on_sensitivity_changed)
	_resume_button.pressed.connect(close)
	_quit_button.pressed.connect(get_tree().quit)


## Alle Karten des Runs links neben dem Menü ("Your Build"), damit man in Ruhe nachsehen kann, was man hat.
func setup(upgrades: Upgrades) -> void:
	_upgrades = upgrades
	_build_panel = PanelContainer.new()
	_build_panel.position = Vector2(40.0, 90.0)
	_build_panel.custom_minimum_size = Vector2(400.0, 0.0)
	_build_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_build_panel)
	var margin := MarginContainer.new()
	for side in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 16)
	_build_panel.add_child(margin)
	_build = RichTextLabel.new()
	_build.bbcode_enabled = true
	_build.fit_content = true
	_build.scroll_active = false
	_build.autowrap_mode = TextServer.AUTOWRAP_OFF # sonst rechnet es erst mit Breite 0 und wird riesig hoch
	_build.custom_minimum_size = Vector2(330.0, 0.0)
	_build.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_build.add_theme_font_size_override("normal_font_size", 20)
	_build.add_theme_font_size_override("bold_font_size", 20)
	margin.add_child(_build)


## Text der Übersicht: Fähigkeiten zuerst, dann der Rest, mit Stufe.
func get_build_text() -> String:
	var lines := PackedStringArray(["[font_size=26]%s[/font_size]" % Texts.t("build_title")])
	var picked := _upgrades.get_picked()
	if picked.is_empty():
		lines.append(Texts.t("build_empty"))
	for category in ["verhalten", "waffe", "rage", "werte"]:
		var color := "#" + Balance.get_color("level_up.%s_color" % category).to_html(false)
		for id: String in picked:
			var card := _upgrades.get_card(id)
			if card["category"] == category:
				lines.append("[color=%s]%s[/color]  %d/%d" % [color, _upgrades.get_title(id), picked[id], card["max_level"]])
	return "\n".join(lines)


func _unhandled_input(event: InputEvent) -> void:
	# Hat jemand anderes pausiert (z. B. der Todesbildschirm), bleibt das Menü zu.
	if not visible and get_tree().paused:
		return
	if visible and _from_menu and event is InputEventKey and not event.is_action_pressed("pause"):
		return
	if event.is_action_pressed("pause"):
		if visible:
			close()
		else:
			open()
		get_viewport().set_input_as_handled()


func _notification(what: int) -> void:
	# Wer mit Alt+Tab rausgeht, findet das Spiel pausiert wieder.
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT and not visible and not get_tree().paused and not Settings.autotest:
		open()


## from_menu = nur Einstellungen (das Hauptmenü bleibt dahinter offen).
func open(from_menu := false) -> void:
	_from_menu = from_menu
	_title.text = Texts.t("menu_settings" if from_menu else "pause_title")
	_resume_button.text = Texts.t("menu_back" if from_menu else "pause_resume")
	for part: Control in [_menu_button, _quit_button, _phase_label, _phase_buttons, _phase_hint]:
		part.visible = not from_menu
	# Regler zeigen immer die aktuellen Einstellungen, auch wenn sie anderswo geändert wurden.
	_fov_slider.set_value_no_signal(Settings.fov)
	_sensitivity_slider.set_value_no_signal(Settings.mouse_sensitivity)
	_update_value_labels()
	for refresh in _refresh_extra:
		refresh.call()
	_update_phase_buttons()
	if _build_panel != null:
		_build_panel.visible = not from_menu
		_build.text = get_build_text()
		_build_panel.reset_size()
	visible = true
	get_tree().paused = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_resume_button.grab_focus()


func close() -> void:
	visible = false
	if _from_menu:
		return
	get_tree().paused = false
	if not Settings.autotest:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


## Regler für Lautstärke, Musik und Kamera-Wackeln (Zeilen wie die beiden festen Regler, per Code gebaut).
func _create_extra_sliders() -> void:
	var before := _phase_label.get_parent()
	for row: Array in [
		["pause_volume", func() -> float: return Settings.volume, Settings.set_volume],
		["pause_music", func() -> float: return Settings.music_volume, Settings.set_music_volume],
		["pause_shake", func() -> float: return Settings.shake, Settings.set_shake],
	]:
		var box := HBoxContainer.new()
		box.add_theme_constant_override("separation", 12)
		var label := Label.new()
		label.text = Texts.t(row[0])
		label.custom_minimum_size.x = 200
		var slider := HSlider.new()
		slider.max_value = 1.0
		slider.step = 0.05
		slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		slider.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		var value := Label.new()
		value.custom_minimum_size.x = 64
		value.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		var show_value := func() -> void:
			var amount: float = (row[1] as Callable).call()
			slider.set_value_no_signal(amount)
			value.text = "%d%%" % roundi(amount * 100.0)
		slider.value_changed.connect(func(amount: float) -> void:
			(row[2] as Callable).call(amount)
			show_value.call())
		for part: Control in [label, slider, value]:
			box.add_child(part)
		before.get_parent().add_child(box)
		before.get_parent().move_child(box, before.get_index())
		show_value.call()
		_refresh_extra.append(show_value)
	_create_fullscreen_row(before)


## Zeile "Fullscreen (F11)" mit einem Knopf An/Aus.
func _create_fullscreen_row(before: Node) -> void:
	var box := HBoxContainer.new()
	box.add_theme_constant_override("separation", 12)
	var label := Label.new()
	label.text = Texts.t("pause_fullscreen")
	label.custom_minimum_size.x = 200
	var button := Button.new()
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var show_value := func() -> void: button.text = Texts.t("pause_on" if Settings.fullscreen and not Engine.is_embedded_in_editor() else "pause_off")
	button.pressed.connect(func() -> void: Settings.set_fullscreen(Engine.is_embedded_in_editor() or not Settings.fullscreen))
	Settings.changed.connect(show_value)
	box.add_child(label)
	box.add_child(button)
	before.get_parent().add_child(box)
	before.get_parent().move_child(box, before.get_index())
	show_value.call()
	_refresh_extra.append(show_value)


## Ein Knopf pro Phase. Der Knopf der aktuellen Phase ist gedrückt.
func _create_phase_buttons() -> void:
	var group := ButtonGroup.new()
	for phase: String in Settings.get_phases():
		var button := Button.new()
		button.name = phase
		button.text = Texts.t("phase_" + phase)
		button.toggle_mode = true
		button.button_group = group
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		button.pressed.connect(_on_phase_pressed.bind(phase))
		_phase_buttons.add_child(button)
	_update_phase_buttons()


func _update_phase_buttons() -> void:
	for button: Button in _phase_buttons.get_children():
		button.set_pressed_no_signal(button.name == Settings.phase)


## Für Tests: Klick auf den Knopf einer Phase.
func press_phase(phase: String) -> void:
	(_phase_buttons.get_node(phase) as Button).pressed.emit()


func _on_phase_pressed(phase: String) -> void:
	close()
	Settings.set_phase(phase) # main.gd startet daraufhin einen neuen Run


func _on_fov_changed(value: float) -> void:
	Settings.set_fov(value)
	_update_value_labels()


func _on_sensitivity_changed(value: float) -> void:
	Settings.set_mouse_sensitivity(value)
	_update_value_labels()


func _update_value_labels() -> void:
	_fov_value.text = "%d°" % roundi(Settings.fov)
	_sensitivity_value.text = "%.2f" % Settings.mouse_sensitivity
