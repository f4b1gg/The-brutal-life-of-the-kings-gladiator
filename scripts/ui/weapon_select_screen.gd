extends CanvasLayer
## Waffenwahl vor jedem Run (Fabi 2026-12-08, KONZEPT §12 #24): 3 Karten nebeneinander (Zweihandschwert,
## Rundschild, Kriegshammer), das Spiel pausiert. Wählen per Klick oder Taste 1 / 2 / 3,
## Enter nimmt die zuletzt gewählte Waffe (Settings.weapon, steht als "last pick" auf der Karte).
##  - main.gd öffnet die Wahl bei jedem neuen Run (Spielstart, Neustart nach dem Tod, neue Test-Phase).
##  - Die ersten weapons.select_input_delay Sekunden zählen Klicks und Tasten nicht (Doppelklick vom
##    Todesbildschirm). Die Knöpfe nehmen keinen Tastatur-Fokus, damit die Leertaste nichts auswählt.
##  - Nach der Wahl: Player.equip(), Spiel läuft weiter. Warten Start-Kartenwahlen (Test-Phase Mid/Late),
##    öffnet sich danach die Kartenwahl, schon mit den Karten der gewählten Waffe.
## Läuft auch bei Pause (process_mode = Always). Aussehen wie die Level-up-Karten (level_up.*),
## Größe und Farben pro Waffe unter weapons.* in balance.json.

signal weapon_chosen(id: String)

const KEYS: Array[int] = [KEY_1, KEY_2, KEY_3, KEY_4, KEY_5]

var _player: Player
var _ids := PackedStringArray()
var _open_time := 0.0
var _root: Control
var _buttons: Array[Button] = []


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	visible = false
	for id in Balance.get_value("weapons.order"):
		_ids.append(String(id))
	_build()


func setup(player: Player) -> void:
	_player = player


func is_open() -> bool:
	return visible


## Für Tests: die Waffen von links nach rechts.
func get_ids() -> PackedStringArray:
	return _ids


## Für Tests: Nimmt die Auswahl gerade Klicks und Tasten an?
func accepts_input() -> bool:
	return visible and _open_time >= Balance.get_float("weapons.select_input_delay")


func open() -> void:
	_open_time = 0.0
	_root.modulate.a = 0.0
	for i in _buttons.size():
		_fill_card(_buttons[i], i, _ids[i])
	visible = true
	get_tree().paused = true
	if not Settings.autotest:
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


## Nimmt die Waffe an Stelle "index" (0 = links). false = geht gerade nicht (zu, zu früh).
func choose(index: int) -> bool:
	if not accepts_input() or index < 0 or index >= _ids.size():
		return false
	var id := _ids[index]
	Settings.weapon = id
	_player.equip(id)
	weapon_chosen.emit(id)
	close()
	return true


## Enter: die zuletzt gewählte Waffe.
func choose_last() -> bool:
	return choose(_ids.find(Settings.weapon))


func close() -> void:
	visible = false
	get_tree().paused = false
	if not Settings.autotest:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func _process(delta: float) -> void:
	if not visible:
		return
	_open_time += delta
	_root.modulate.a = clampf(_open_time / Balance.get_float("level_up.fade_time"), 0.0, 1.0)
	var accepting := accepts_input()
	for button in _buttons:
		button.disabled = not accepting


func _unhandled_input(event: InputEvent) -> void:
	if not visible:
		return
	if event is InputEventKey and event.is_pressed() and not event.is_echo():
		var key := (event as InputEventKey).physical_keycode
		var index := KEYS.find(key)
		if index >= 0:
			choose(index)
		elif key == KEY_ENTER or key == KEY_KP_ENTER:
			choose_last()
		# Solange die Wahl offen ist, gehen Tasten nicht an das Spiel (z. B. Esc ins Pausenmenü).
		get_viewport().set_input_as_handled()


func _fill_card(button: Button, index: int, id: String) -> void:
	var color := Balance.get_color("weapons.colors." + id)
	button.get_node("VBox/Stripe").color = color
	(button.get_node("VBox/Name") as Label).text = Texts.t("weapon_" + id)
	var role: Label = button.get_node("VBox/Role")
	role.text = Texts.t("weapon_%s_role" % id)
	role.add_theme_color_override("font_color", color)
	var kit: KitView = button.get_node("VBox/Kit")
	kit.color = color
	kit.weapon = id
	(button.get_node("VBox/Extra") as Label).text = Texts.t("weapon_%s_extra" % id)
	var key_label: Label = button.get_node("VBox/Key")
	key_label.text = "[%d]" % (index + 1)
	if id == Settings.weapon:
		key_label.text += "   " + Texts.t("weapon_last")
		key_label.add_theme_color_override("font_color", Balance.get_color("weapons.last_color"))
	else:
		key_label.add_theme_color_override("font_color", Color.WHITE)
	var style: StyleBoxFlat = button.get_theme_stylebox("hover")
	style.border_color = color


func _build() -> void:
	var dim := ColorRect.new()
	dim.color = Balance.get_color("level_up.dim_color")
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(dim)
	_root = CenterContainer.new()
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(_root)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", Balance.get_int("level_up.spacing_px"))
	_root.add_child(column)
	column.add_child(_label(Texts.t("weapon_select_title"), Balance.get_int("level_up.title_font_size"), Balance.get_color("level_up.title_color")))
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", Balance.get_int("level_up.card_gap_px"))
	column.add_child(row)
	for i in _ids.size():
		var button := _create_card()
		button.pressed.connect(func() -> void: choose(i))
		row.add_child(button)
		_buttons.append(button)
	# Das kann jede Waffe: Parade, Tornado, Rage.
	column.add_child(_label(Texts.t("weapon_select_shared"), Balance.get_int("weapons.role_font_size"), Balance.get_color("level_up.hint_color")))
	var shared := KitView.new()
	shared.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	column.add_child(shared)
	column.add_child(_label(Texts.t("weapon_select_hint"), Balance.get_int("level_up.hint_font_size"), Balance.get_color("level_up.hint_color")))


func _create_card() -> Button:
	var button := Button.new()
	button.custom_minimum_size = Vector2(Balance.get_float("weapons.card_width_px"), Balance.get_float("weapons.card_height_px"))
	button.focus_mode = Control.FOCUS_NONE
	var back := Balance.get_color("level_up.card_back_color")
	var hover := Balance.get_color("level_up.card_hover_color")
	button.add_theme_stylebox_override("normal", _card_style(back, Balance.get_color("level_up.card_border_color")))
	button.add_theme_stylebox_override("hover", _card_style(hover, Color.WHITE))
	button.add_theme_stylebox_override("pressed", _card_style(hover, Color.WHITE))
	button.add_theme_stylebox_override("disabled", _card_style(back, Balance.get_color("level_up.card_disabled_border_color")))
	var padding := Balance.get_float("level_up.card_padding_px")
	var box := VBoxContainer.new()
	box.name = "VBox"
	box.set_anchors_preset(Control.PRESET_FULL_RECT)
	box.offset_left = padding
	box.offset_right = -padding
	box.offset_top = padding
	box.offset_bottom = -padding
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_theme_constant_override("separation", Balance.get_int("level_up.spacing_px") / 2)
	button.add_child(box)
	var stripe := ColorRect.new()
	stripe.name = "Stripe"
	stripe.custom_minimum_size = Vector2(0.0, Balance.get_float("hud.xp.height_px"))
	stripe.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(stripe)
	for part in [["Name", "weapons.name_font_size"], ["Role", "weapons.role_font_size"], ["Kit", ""], ["Extra", "weapons.line_font_size"], ["Key", "level_up.card_key_font_size"]]:
		if part[0] == "Kit": # Fähigkeiten der Waffe mit Bild und Taste
			var kit := KitView.new("schwert")
			kit.name = "Kit"
			box.add_child(kit)
			continue
		var label := _label("", Balance.get_int(part[1]), Color.WHITE)
		label.name = part[0]
		label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		label.mouse_filter = Control.MOUSE_FILTER_IGNORE
		if part[0] == "Extra":
			label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
			label.size_flags_vertical = Control.SIZE_EXPAND_FILL
		box.add_child(label)
	return button


func _card_style(background: Color, border: Color) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = background
	style.border_color = border
	style.set_border_width_all(2)
	style.set_corner_radius_all(6)
	return style


func _label(text: String, font_size: int, color: Color) -> Label:
	var label := Label.new()
	label.text = text
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", color)
	label.add_theme_color_override("font_outline_color", Color.BLACK)
	label.add_theme_constant_override("outline_size", Balance.get_int("level_up.outline_px"))
	return label
