extends CanvasLayer
## Ende eines Runs: Tod oder Sieg (KONZEPT §3 "Tod und Neustart"). Zeigt Todesursache, Welle, Zeit, Kills,
## längste Serie und Paraden, neue Bestwerte und die neue Narbe. Beliebige Taste → sofort ein neuer Run,
## der Knopf darunter führt ins Hauptmenü.

signal restart_requested
signal menu_requested

@onready var _title: Label = %Title
@onready var _hint: Label = %Hint
@onready var _dim: ColorRect = $Dim

var _restart_delay_ms: float
var _opened_at := 0
var _details: VBoxContainer
var _menu_button: Button


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	visible = false
	_title.text = Texts.t("death_title")
	_hint.text = Texts.t("death_hint")
	_restart_delay_ms = Balance.get_float("death.restart_delay") * 1000.0
	_details = VBoxContainer.new()
	_details.add_theme_constant_override("separation", 8)
	_details.alignment = BoxContainer.ALIGNMENT_CENTER
	var box := _title.get_parent()
	box.add_child(_details)
	box.move_child(_details, _title.get_index() + 1)
	_menu_button = Button.new()
	_menu_button.text = Texts.t("menu_button")
	_menu_button.focus_mode = Control.FOCUS_NONE # die Leertaste soll neu starten, nicht ins Menü
	_menu_button.custom_minimum_size = Vector2(240.0, 42.0)
	_menu_button.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_menu_button.pressed.connect(func() -> void: menu_requested.emit())
	box.add_child(_menu_button)


## title = eigene Überschrift (z. B. Gunst auf 0: "The crowd grew bored"), leer = "You died".
## result = RunStats.result() (leer = nur die Überschrift), scar = Typ der neuen Narbe ("" = keine).
func open(title: String = "", result: Dictionary = {}, scar: String = "", records: Array[String] = []) -> void:
	_title.text = title if not title.is_empty() else Texts.t("death_title")
	var won: bool = result.get("won", false)
	_title.add_theme_color_override("font_color", Color("#ffd76a") if won else Color("#ff5a45"))
	_dim.color = Color(0.1, 0.06, 0.0, 0.62) if won else Color(0.16, 0.0, 0.0, 0.68)
	_fill(result, scar, records)
	visible = true
	_opened_at = Time.get_ticks_msec()
	get_tree().paused = true
	if not Settings.autotest:
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


func close() -> void:
	visible = false


func is_open() -> bool:
	return visible


func _fill(result: Dictionary, scar: String, records: Array[String]) -> void:
	for child in _details.get_children():
		child.queue_free()
	if result.is_empty():
		return
	_details.add_child(_label(Texts.t("end_cause_" + result["cause"]), 24, Color("#eadfc8")))
	var panel := PanelContainer.new()
	panel.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	var grid := GridContainer.new()
	grid.columns = 3
	grid.add_theme_constant_override("h_separation", 26)
	grid.add_theme_constant_override("v_separation", 5)
	panel.add_child(grid)
	var seconds := int(result["time"])
	var endless: bool = result.get("mode", "arena") == "endless"
	var clock := "%d:%02d" % [seconds / 60, seconds % 60]
	var rows: Array = [
		["end_wave", str(result["wave"]), "wave"], ["end_time", clock, ""], ["end_kills", str(result["kills"]), "kills"],
		["end_streak", str(result["streak"]), "streak"], ["end_parries", str(result["parries"]), ""], ["end_level", str(result["level"]), ""],
	]
	if endless:
		rows = [
			["end_time", clock, "time"], ["end_kills", str(result["kills"]), "kills"], ["end_surge", str(result["surge"]), ""],
			["end_peak", str(result["peak"]), ""], ["end_streak", str(result["streak"]), ""], ["end_parries", str(result["parries"]), ""], ["end_level", str(result["level"]), ""],
		]
	for row: Array in rows:
		var key := _label(Texts.t(row[0]), 20, Color("#cbbd9f"))
		key.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
		key.custom_minimum_size.x = 210.0
		grid.add_child(key)
		var value := _label(row[1], 22, Color.WHITE)
		value.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		value.custom_minimum_size.x = 90.0
		grid.add_child(value)
		var tag := _label(Texts.t("end_record") if records.has(row[2]) and (Save.runs > 1 or endless) else "", 16, Color("#ffd76a"))
		tag.custom_minimum_size.x = 100.0
		grid.add_child(tag)
	_details.add_child(panel)
	if endless:
		return
	if not scar.is_empty():
		_details.add_child(_label(Texts.t("end_scar").format({"name": Texts.t("scar_" + scar)}), 26, Color("#ff7a5c")))
		_details.add_child(_label(Texts.t("end_scar_effect").format({"type": Texts.t("enemy_" + scar), "percent": roundi((1.0 - Save.damage_factor(scar)) * 100.0)}), 18, Color("#eadfc8")))
	elif not result["won"] and int(result["wave"]) < Balance.get_int("scars.min_wave"):
		_details.add_child(_label(Texts.t("end_no_scar").format({"wave": Balance.get_int("scars.min_wave")}), 17, Color("#a99c84")))
	if not result["won"]:
		_details.add_child(_label(Texts.t("end_hatred").format({"count": Save.hatred()}), 20, Color("#d8b678")))
	else:
		_details.add_child(_label(Texts.t("end_victory_more"), 20, Color("#d8b678")))


func _label(text: String, font_size: int, color: Color) -> Label:
	var label := Label.new()
	label.text = text
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", color)
	label.add_theme_color_override("font_outline_color", Color.BLACK)
	label.add_theme_constant_override("outline_size", 5)
	return label


func _unhandled_input(event: InputEvent) -> void:
	if not visible:
		return
	var pressed := (event is InputEventKey and event.is_pressed() and not event.is_echo()) or (event is InputEventMouseButton and event.is_pressed())
	# Kurze Sperre, damit ein Klick, der noch vom Kämpfen kommt, nicht sofort neu startet.
	if pressed and Time.get_ticks_msec() - _opened_at >= _restart_delay_ms:
		get_viewport().set_input_as_handled()
		restart_requested.emit()
