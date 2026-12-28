extends CanvasLayer
## Hauptmenü: Der Gladiator steht in der leeren Arena, die Kamera kreist langsam um ihn.
## Knöpfe: Kämpfen, Narben, Einstellungen, Steuerung, Beenden. In der Narben-Ansicht dreht man ihn mit
## der Maus und sieht zu jeder Narbe Gegner, Run und Welle (KONZEPT §3 "Narben-Ansicht").
## Pausiert das Spiel, solange es offen ist.

signal fight_requested
signal endless_requested
signal settings_requested

enum View { TITLE, SCARS, CONTROLS }

var view := View.TITLE

var _stage: Node3D
var _camera: Camera3D
var _model: GladiatorModel
var _title_page: Control
var _scar_page: Control
var _control_page: Control
var _scar_list: VBoxContainer
var _tooltip: Label
var _best: Label
var _fight: Button
var _angle := 0.0
var _turning := false
var _turn := 0.0
var _distance := 4.4
var _shift := -1.15
var _height := 1.35
var _hidden: Array[Node] = []


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	layer = 15
	visible = false


## hide_nodes = alles, was im Menü nicht zu sehen sein soll (HUD, Hände).
func setup(hide_nodes: Array[Node]) -> void:
	_hidden = hide_nodes


func is_open() -> bool:
	return visible


func open() -> void:
	if _stage == null:
		_build()
	visible = true
	_stage.visible = true
	_model.refresh()
	_camera.current = true
	for node in _hidden:
		node.visible = false
	get_tree().paused = true
	if not Settings.autotest:
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	show_view(View.TITLE)


func close() -> void:
	visible = false
	if _stage != null:
		_stage.visible = false
		_camera.current = false
	for node in _hidden:
		node.visible = true


func show_view(next: View) -> void:
	view = next
	_title_page.visible = next == View.TITLE
	_scar_page.visible = next == View.SCARS
	_control_page.visible = next == View.CONTROLS
	_best.text = _record_text()
	_turn = 0.0
	if next == View.TITLE:
		_fight.grab_focus()
	elif next == View.SCARS:
		_fill_scars()


func _process(delta: float) -> void:
	if not visible:
		return
	var close_up := view == View.SCARS
	_angle += delta * (0.0 if close_up else 0.045)
	_distance = lerpf(_distance, 2.5 if close_up else 4.4, minf(1.0, delta * 4.0))
	_height = lerpf(_height, 1.25 if close_up else 1.3, minf(1.0, delta * 4.0))
	_shift = lerpf(_shift, -0.62 if close_up else -1.3, minf(1.0, delta * 4.0))
	if close_up:
		_model.rotation.y = lerp_angle(_model.rotation.y, _angle + PI + _turn, minf(1.0, delta * 9.0))
	else:
		_model.rotation.y = lerp_angle(_model.rotation.y, PI + 0.45 + sin(_angle) * 0.5, minf(1.0, delta * 3.0))
	var look := sin(_angle) * 0.5
	if close_up:
		look = _angle
	_camera.position = Vector3(sin(look) * _distance, _height + 0.1, cos(look) * _distance)
	_camera.look_at(Vector3(0.0, _height, 0.0))
	_camera.h_offset = _shift
	_update_tooltip()


func _unhandled_input(event: InputEvent) -> void:
	if not visible:
		return
	if event.is_action_pressed("pause") and view != View.TITLE:
		show_view(View.TITLE)
		Sfx.play("click")
	elif view == View.SCARS and event is InputEventMouseButton and (event as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT:
		_turning = event.is_pressed()
	elif view == View.SCARS and event is InputEventMouseMotion and _turning:
		_turn += (event as InputEventMouseMotion).relative.x * 0.009
	get_viewport().set_input_as_handled()


# --- Narben ---

## Infokasten an der Narbe, die am nächsten an der Maus liegt.
func _update_tooltip() -> void:
	_tooltip.visible = false
	if view != View.SCARS or _turning:
		return
	var mouse := _title_page.get_global_mouse_position()
	var best := 34.0
	for point in _model.points:
		var pos: Vector3 = _model.global_transform * (point["pos"] as Vector3)
		var normal: Vector3 = _model.global_basis * (point["normal"] as Vector3)
		if normal.dot(_camera.global_position - pos) <= 0.0:
			continue # zeigt gerade nach hinten
		var spot := _camera.unproject_position(pos)
		if spot.distance_to(mouse) < best:
			best = spot.distance_to(mouse)
			var scar: Dictionary = point["scar"]
			_tooltip.text = Texts.t("scar_info").format({"name": Texts.t("scar_" + scar["type"]), "part": point["part"], "run": scar["run"], "wave": scar["wave"]})
			_tooltip.visible = true
			_tooltip.position = spot + Vector2(18.0, -44.0)


func _fill_scars() -> void:
	for child in _scar_list.get_children():
		child.queue_free()
	_scar_list.add_child(_label(Texts.t("scars_hatred").format({"count": Save.hatred()}), 26, Color("#ff7a5c")))
	var most := Balance.get_int("scars.max_per_type")
	for type in Save.TYPES:
		var count := Save.scar_count(type)
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 14)
		var title := _label(Texts.t("enemy_" + type), 19, Color("#eadfc8") if count > 0 else Color("#8d8170"))
		title.custom_minimum_size.x = 170.0
		row.add_child(title)
		var marks := _label("I".repeat(count) + "·".repeat(most - count), 22, Color("#d2513c"))
		marks.custom_minimum_size.x = 74.0
		row.add_child(marks)
		row.add_child(_label(Texts.t("scars_protection").format({"percent": roundi(count * Balance.get_float("scars.damage_per_scar") * 100.0)}), 17, Color("#cbbd9f") if count > 0 else Color("#8d8170")))
		_scar_list.add_child(row)
	var hint := _label(Texts.t("scars_hint" if Save.hatred() > 0 else "scars_none").format({"wave": Balance.get_int("scars.min_wave")}), 16, Color("#cbbd9f"))
	hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	hint.custom_minimum_size.x = 400.0
	_scar_list.add_child(hint)


func _record_text() -> String:
	var text := _run_record()
	if int(Save.endless["time"]) > 0:
		var seconds := int(Save.endless["time"])
		text += "\n" + Texts.t("menu_endless_record").format({"time": "%d:%02d" % [seconds / 60, seconds % 60], "kills": Save.endless["kills"]})
	return text


func _run_record() -> String:
	if Save.runs == 0:
		return Texts.t("menu_first")
	return Texts.t("menu_record").format({"wave": Save.best["wave"], "kills": Save.best["kills"], "runs": Save.runs, "wins": Save.wins, "scars": Save.hatred()})


# --- Aufbau ---

func _build() -> void:
	_stage = Node3D.new()
	_stage.name = "MenuStage"
	add_child(_stage)
	_model = GladiatorModel.new()
	_stage.add_child(_model)
	_camera = Camera3D.new()
	_camera.fov = 44.0
	_stage.add_child(_camera)
	# Warmes Licht von der Seite, damit er sich vom Publikum abhebt.
	for lamp: Array in [[Vector3(2.4, 2.6, 2.2), Color("#ffc58a"), 2.6], [Vector3(-2.6, 2.4, -1.6), Color("#8fa6ff"), 2.2]]:
		var light := OmniLight3D.new()
		light.position = lamp[0]
		light.light_color = lamp[1]
		light.light_energy = lamp[2]
		light.omni_range = 7.0
		_stage.add_child(light)

	_title_page = _page()
	var shade := _shade(0.0, 0.46)
	_title_page.add_child(shade)
	var column := _column(_title_page, 90.0, 110.0, 520.0)
	var small := _label(Texts.t("menu_title_small"), 26, Color("#d8b678"))
	column.add_child(small)
	var big := _label(Texts.t("menu_title_big"), 66, Color("#ffe2ae"))
	big.add_theme_constant_override("line_spacing", -14)
	column.add_child(big)
	column.add_child(_gap(16.0))
	_fight = _button(Texts.t("menu_fight"), func() -> void:
		close()
		fight_requested.emit(), 28)
	column.add_child(_fight)
	column.add_child(_button(Texts.t("menu_endless"), func() -> void:
		close()
		endless_requested.emit()))
	column.add_child(_button(Texts.t("menu_scars"), show_view.bind(View.SCARS)))
	column.add_child(_button(Texts.t("menu_controls"), show_view.bind(View.CONTROLS)))
	column.add_child(_button(Texts.t("menu_settings"), func() -> void: settings_requested.emit()))
	column.add_child(_button(Texts.t("pause_quit"), get_tree().quit))
	column.add_child(_gap(10.0))
	_best = _label("", 17, Color("#cbbd9f"))
	column.add_child(_best)

	_scar_page = _page()
	_scar_page.add_child(_shade(0.0, 0.44))
	column = _column(_scar_page, 90.0, 120.0, 480.0)
	column.add_child(_label(Texts.t("menu_scars").to_upper(), 46, Color("#ffe2ae")))
	_scar_list = VBoxContainer.new()
	_scar_list.add_theme_constant_override("separation", 10)
	column.add_child(_scar_list)
	column.add_child(_gap(10.0))
	column.add_child(_button(Texts.t("menu_back"), show_view.bind(View.TITLE)))
	_tooltip = _label("", 18, Color("#ffe6ac"))
	_scar_page.add_child(_tooltip)

	_control_page = _page()
	_control_page.add_child(_shade(0.0, 0.62))
	column = _column(_control_page, 90.0, 90.0, 760.0)
	column.add_child(_label(Texts.t("menu_controls").to_upper(), 46, Color("#ffe2ae")))
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 26)
	grid.add_theme_constant_override("v_separation", 9)
	column.add_child(grid)
	var line := 1
	while Texts.has("controls_key%d" % line):
		var key := _label(Texts.t("controls_key%d" % line), 20, Color("#ffcf73"))
		key.custom_minimum_size.x = 150.0
		grid.add_child(key)
		var text := _label(Texts.t("controls_text%d" % line), 18, Color("#eadfc8"))
		text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		text.custom_minimum_size.x = 580.0
		grid.add_child(text)
		line += 1
	column.add_child(_gap(6.0))
	column.add_child(_button(Texts.t("menu_back"), show_view.bind(View.TITLE)))


func _page() -> Control:
	var page := Control.new()
	page.set_anchors_preset(Control.PRESET_FULL_RECT)
	page.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(page)
	return page


## Dunkler Verlauf links hinter der Schrift.
func _shade(from: float, to: float) -> TextureRect:
	var gradient := Gradient.new()
	gradient.set_color(0, Color(0.05, 0.02, 0.02, 0.86))
	gradient.set_color(1, Color(0.05, 0.02, 0.02, 0.0))
	gradient.add_point(0.6, Color(0.05, 0.02, 0.02, 0.7))
	var texture := GradientTexture2D.new()
	texture.gradient = gradient
	var rect := TextureRect.new()
	rect.texture = texture
	rect.anchor_left = from
	rect.anchor_right = to
	rect.anchor_bottom = 1.0
	rect.stretch_mode = TextureRect.STRETCH_SCALE
	rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return rect


func _column(page: Control, left: float, top: float, width: float) -> VBoxContainer:
	var column := VBoxContainer.new()
	column.position = Vector2(left, top)
	column.custom_minimum_size.x = width
	column.add_theme_constant_override("separation", 12)
	page.add_child(column)
	return column


func _button(text: String, action: Callable, font_size := 21) -> Button:
	var button := Button.new()
	button.text = text
	button.alignment = HORIZONTAL_ALIGNMENT_LEFT
	button.custom_minimum_size = Vector2(330.0, 46.0 if font_size < 25 else 58.0)
	button.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	button.add_theme_font_size_override("font_size", font_size)
	button.pressed.connect(action)
	return button


func _gap(height: float) -> Control:
	var gap := Control.new()
	gap.custom_minimum_size.y = height
	return gap


func _label(text: String, font_size: int, color: Color) -> Label:
	var label := Label.new()
	label.text = text
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", color)
	label.add_theme_color_override("font_outline_color", Color(0.05, 0.02, 0.02))
	label.add_theme_constant_override("outline_size", 6)
	return label
