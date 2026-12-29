extends CanvasLayer
## Kartenwahl beim Level-up (M5, KONZEPT §3 "Level-up"): 3 Karten nebeneinander, das Spiel pausiert.
## Wählen per Klick oder Taste 1 / 2 / 3. Mindestens eine Werte- und eine Waffen-Karte (Upgrades).
##  - Öffnet sich von selbst, sobald ein Level-up wartet (Experience.pending) und das Spiel nicht schon
##    von etwas anderem pausiert ist (Pausenmenü, Todesbildschirm). Dann wartet es, bis das vorbei ist.
##  - Die ersten input_delay Sekunden zählen Klicks und Tasten nicht: Wer gerade kämpft und klickt,
##    soll nicht aus Versehen eine Karte nehmen. Die Knöpfe nehmen keinen Tastatur-Fokus, damit die
##    Leertaste (Parade) nichts auswählt.
##  - Warten mehrere Level-ups, kommt nach der Wahl gleich die nächste Auswahl.
##  - Fähigkeiten (lila) brauchen einen Platz. Sind alle voll, fragt die Wahl danach, welche weichen soll:
##    Die Karten zeigen dann die eigenen Fähigkeiten, darunter "Back" (oder Rechtsklick).
##  - Das erste Level-up jedes Runs ist die Wahl des besonderen Angriffs (Taste R, Fabi 2026-12-29).
## Läuft auch bei Pause (process_mode = Always). Aussehen und Zahlen in balance.json unter "level_up".

signal card_chosen(id: String)

const KEYS: Array[int] = [KEY_1, KEY_2, KEY_3, KEY_4, KEY_5]

var _experience: Experience
var _upgrades: Upgrades
var _choices := PackedStringArray()
var _open_time := 0.0
var _root: Control
var _level_label: Label
var _row: HBoxContainer
var _buttons: Array[Button] = []
var _title: Label
var _slots_label: Label
var _back: Button
var _hint: Label
var _swap_for := "" # diese neue Fähigkeit wartet darauf, dass eine alte weicht
var _offer := PackedStringArray() # die Karten vor dem Tausch


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	visible = false
	_build()


func setup(experience: Experience, upgrades: Upgrades) -> void:
	_experience = experience
	_upgrades = upgrades


func is_open() -> bool:
	return visible


## Für Tests: die angebotenen Karten (Ids, von links nach rechts).
func get_choices() -> PackedStringArray:
	return _choices


## Für Tests: die Überschrift mit dem Level, das diese Karte bringt ("Level 3").
func get_level_text() -> String:
	return _level_label.text


## Für Tests: Nimmt die Auswahl gerade Klicks und Tasten an?
func accepts_input() -> bool:
	return visible and _open_time >= Balance.get_float("level_up.input_delay")


## Nimmt die Karte an Stelle "index" (0 = links). false = geht gerade nicht (zu, zu früh, kein Platz).
func choose(index: int) -> bool:
	if not accepts_input() or index < 0 or index >= _choices.size():
		return false
	var id := _choices[index]
	if _swap_for.is_empty() and _upgrades.needs_swap(id):
		_offer = _choices
		_swap_for = id
		_show_cards(_upgrades.get_skills())
		_open_time = Balance.get_float("level_up.input_delay") * 0.6
		return true
	if _swap_for.is_empty():
		_upgrades.pick(id)
	else:
		_upgrades.swap(id, _swap_for)
		id = _swap_for
		_swap_for = ""
	_experience.consume_pending()
	card_chosen.emit(id)
	if _experience.pending > 0 and _roll():
		# Nächste Auswahl: blendet neu ein, wieder mit kurzer Sperre gegen Doppelklicks.
		_open_time = 0.0
	else:
		close()
	return true


## Doch nichts tauschen: zurück zu den Karten.
func back() -> void:
	if _swap_for.is_empty():
		return
	_swap_for = ""
	_show_cards(_offer)


func is_swapping() -> bool:
	return not _swap_for.is_empty()


func close() -> void:
	visible = false
	_swap_for = ""
	_choices = PackedStringArray()
	get_tree().paused = false
	if not Settings.autotest:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


## Neuer Run: Fenster zu, ohne das Spiel fortzusetzen (das macht main.gd selbst).
func reset() -> void:
	visible = false
	_swap_for = ""
	_choices = PackedStringArray()


func _process(delta: float) -> void:
	if visible:
		_open_time += delta
		_root.modulate.a = clampf(_open_time / Balance.get_float("level_up.fade_time"), 0.0, 1.0)
		var accepting := accepts_input()
		for button in _buttons:
			button.disabled = not accepting
		return
	if _experience != null and _experience.pending > 0 and not get_tree().paused:
		_open()


func _open() -> void:
	if not _roll():
		# Alle Karten ausgeschöpft: Level-ups verfallen ohne Auswahl.
		_experience.pending = 0
		return
	_open_time = 0.0
	_root.modulate.a = 0.0
	visible = true
	get_tree().paused = true
	if not Settings.autotest:
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


## Zieht neue Karten und füllt die Knöpfe. false = keine Karte mehr übrig.
func _roll() -> bool:
	_choices = _upgrades.roll_choices(Balance.get_int("level_up.cards"))
	if _choices.is_empty():
		return false
	_swap_for = ""
	_show_cards(_choices)
	return true


func _show_cards(ids: PackedStringArray) -> void:
	_choices = ids
	var swapping := is_swapping()
	var signatures := not swapping and not ids.is_empty()
	for id in ids:
		signatures = signatures and _upgrades.get_card(id)["category"] == Upgrades.SIGNATURE
	_title.text = Texts.t("level_up_swap_title") if swapping else Texts.t("level_up_signature_title" if signatures else "level_up_title")
	_level_label.text = Texts.t("level_up_swap").format({"name": _upgrades.get_title(_swap_for)}) if swapping else Texts.t("level_up_level").format({"level": _experience.level - _experience.pending + 1})
	if signatures:
		_level_label.text = Texts.t("level_up_signature").format({"key": Sword.key_name_of("special")})
	_slots_label.visible = not signatures
	_slots_label.text = Texts.t("level_up_slots").format({"count": _upgrades.get_skills().size(), "max": _upgrades.skill_slots()})
	_back.visible = swapping
	_hint.text = Texts.t("level_up_hint").format({"keys": " / ".join(range(1, _choices.size() + 1).map(func(n: int) -> String: return str(n)))})
	for i in _buttons.size():
		var button := _buttons[i]
		button.visible = i < _choices.size()
		if button.visible:
			_fill_card(button, i, _choices[i])


func _unhandled_input(event: InputEvent) -> void:
	if not visible:
		return
	if is_swapping() and event is InputEventMouseButton and event.is_pressed() and (event as InputEventMouseButton).button_index == MOUSE_BUTTON_RIGHT:
		back()
		get_viewport().set_input_as_handled()
		return
	if event is InputEventKey and event.is_pressed() and not event.is_echo():
		var index := KEYS.find((event as InputEventKey).physical_keycode)
		if index >= 0:
			choose(index)
			get_viewport().set_input_as_handled()


func _fill_card(button: Button, index: int, id: String) -> void:
	var card := _upgrades.get_card(id)
	var category: String = card["category"]
	var color := Balance.get_color("level_up.%s_color" % category)
	button.get_node("VBox/Stripe").color = color
	var category_label: Label = button.get_node("VBox/Category")
	category_label.text = Texts.t("level_up_category_" + category)
	category_label.add_theme_color_override("font_color", color)
	(button.get_node("VBox/Title") as Label).text = _upgrades.get_title(id)
	(button.get_node("VBox/Text") as Label).text = _upgrades.get_description(id)
	var rank: Label = button.get_node("VBox/Rank")
	rank.text = Texts.t("level_up_rank").format({"rank": _upgrades.level_of(id) + (0 if is_swapping() else 1), "max": card["max_level"]})
	rank.add_theme_color_override("font_color", Balance.get_color("level_up.rank_color"))
	if is_swapping():
		(button.get_node("VBox/Text") as Label).text = _upgrades.get_full_description(id)
	elif _upgrades.needs_swap(id):
		rank.text = Texts.t("level_up_replaces")
		rank.add_theme_color_override("font_color", color)
	elif category == Upgrades.SIGNATURE and not _upgrades.has(id) and not _upgrades.get_signature().is_empty():
		rank.text = Texts.t("level_up_signature_swap").format({"name": _upgrades.get_title(_upgrades.get_signature())})
		rank.add_theme_color_override("font_color", color)
	elif category == Upgrades.FUSION:
		rank.text = ""
	var icon: Control = button.get_node("VBox/Icon")
	icon.visible = category in [Upgrades.SKILL, Upgrades.SIGNATURE, Upgrades.FUSION]
	icon.set_meta(&"tint", color)
	icon.set_meta(&"skill", id)
	icon.queue_redraw()
	(button.get_node("VBox/Key") as Label).text = "[%d]" % (index + 1)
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
	_title = _label(Texts.t("level_up_title"), Balance.get_int("level_up.title_font_size"), Balance.get_color("level_up.title_color"))
	column.add_child(_title)
	_level_label = _label("", Balance.get_int("level_up.level_font_size"), Color.WHITE)
	column.add_child(_level_label)
	_row = HBoxContainer.new()
	_row.alignment = BoxContainer.ALIGNMENT_CENTER
	_row.add_theme_constant_override("separation", Balance.get_int("level_up.card_gap_px"))
	column.add_child(_row)
	for i in maxi(Balance.get_int("level_up.cards"), Balance.get_int("level_up.skill_slots")):
		var button := _create_card()
		button.pressed.connect(func() -> void: choose(i))
		_row.add_child(button)
		_buttons.append(button)
	_slots_label = _label("", Balance.get_int("level_up.hint_font_size"), Balance.get_color("level_up.verhalten_color"))
	column.add_child(_slots_label)
	_back = Button.new()
	_back.text = Texts.t("level_up_back")
	_back.focus_mode = Control.FOCUS_NONE
	_back.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_back.custom_minimum_size = Vector2(220.0, 44.0)
	_back.pressed.connect(back)
	column.add_child(_back)
	_hint = _label("", Balance.get_int("level_up.hint_font_size"), Balance.get_color("level_up.hint_color"))
	column.add_child(_hint)


func _create_card() -> Button:
	var button := Button.new()
	button.custom_minimum_size = Vector2(Balance.get_float("level_up.card_width_px"), Balance.get_float("level_up.card_height_px"))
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
	for part in [["Category", "card_rank_font_size"], ["Title", "card_title_font_size"], ["Text", "card_text_font_size"], ["Rank", "card_rank_font_size"], ["Key", "card_key_font_size"]]:
		var label := _label("", Balance.get_int("level_up." + part[1]), Color.WHITE)
		label.name = part[0]
		label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		label.mouse_filter = Control.MOUSE_FILTER_IGNORE
		if part[0] == "Title": # Bild der Fähigkeit über dem Namen
			var icon := Control.new()
			icon.name = "Icon"
			icon.custom_minimum_size = Vector2(0.0, 58.0)
			icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
			icon.draw.connect(func() -> void: SkillIcons.draw_skill(icon, icon.get_meta(&"skill", ""), icon.size * 0.5, 27.0, (icon.get_meta(&"tint", Color.WHITE) as Color).lightened(0.15)))
			box.add_child(icon)
		if part[0] == "Text":
			label.size_flags_vertical = Control.SIZE_EXPAND_FILL
		if part[0] == "Rank":
			label.add_theme_color_override("font_color", Balance.get_color("level_up.rank_color"))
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
