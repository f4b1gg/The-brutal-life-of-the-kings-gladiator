extends "res://tests/check_base.gd"
## Fähigkeiten-Check (dritter Playtest, 2026-12-28): 5 Plätze für lila Karten, Stufen, Tausch bei vollen
## Plätzen, Anzeige unten rechts, Übersicht im Pausenmenü und die Grenze für Blood Harvest.
## Starten: Godot --headless --path . res://tests/kit_check.tscn

var _main: Node
var _player: Player
var _cards: Upgrades
var _screen: CanvasLayer


func _ready() -> void:
	_main = load_main(false, true)
	_player = _main.get_node("Player")
	_cards = _player.upgrades
	_screen = _main.get_node("LevelUpScreen")
	await wait(0.3)
	_check_levels()
	_check_slots()
	await _check_swap()
	await _check_display()
	await _check_harvest()
	finish("KIT-CHECK")


func _check_levels() -> void:
	print("--- Stufen ---")
	_cards.reset()
	var missing := PackedStringArray()
	for id in _cards.get_ids():
		var card := _cards.get_card(id)
		if card["category"] != Upgrades.SKILL or int(card["max_level"]) == 1:
			continue
		# Jede Stufe muss etwas bringen: entweder ein Zuwachs in balance.json oder per_level in der CSV.
		if not Balance.has_value("transforms.%s.rank" % id) and float(card["per_level"]) == 1.0 and not Texts.t(String(card["name"]) + "_desc").contains("{value}"):
			missing.append(id)
	check("Jede Fähigkeit mit Stufen wird mit jeder Stufe besser", missing.is_empty(), ", ".join(missing))
	_cards.pick("shield_ricochet")
	var first := _cards.transform("shield_ricochet.targets")
	var text := _cards.get_description("shield_ricochet")
	_cards.pick("shield_ricochet")
	var grow := Balance.get_float("transforms.shield_ricochet.rank.targets")
	check("Stufe 2 von Ricochet: %.0f Ziele mehr, die Karte sagt genau das" % grow, is_equal_approx(_cards.transform("shield_ricochet.targets"), first + grow) and text.contains("+%.0f" % grow), text)
	var broken := PackedStringArray()
	for id in _cards.get_ids():
		_cards.pick(id)
		if _cards.get_description(id).contains("{") or _cards.get_description(id).contains("rank_"):
			broken.append(id)
	check("Alle Texte für die nächste Stufe sind vollständig", broken.is_empty(), ", ".join(broken))
	_cards.reset()


func _check_slots() -> void:
	print("--- Plätze ---")
	var slots := _cards.skill_slots()
	check("Es gibt %d Plätze" % slots, slots == 5)
	_fill()
	check("Alle Plätze voll: eine neue Fähigkeit muss tauschen, Ausbauen geht weiter", _cards.needs_swap("jupiter") and not _cards.needs_swap("sword_echo") and not _cards.needs_swap("cleave_damage"))
	_cards.rng.seed = 9
	var new_skills := 0
	for roll in 200:
		for id in _cards.roll_choices(3):
			new_skills += 1 if _cards.needs_swap(id) else 0
	check("Neue Fähigkeiten kommen dann noch, aber seltener", new_skills > 10 and new_skills < 150, "%d von 600 Karten" % new_skills)


func _check_swap() -> void:
	print("--- Tauschen ---")
	_cards.reset()
	_fill()
	_cards.pick("sword_echo") # Stufe 2
	await _open_with(PackedStringArray(["max_hp", "jupiter", "cleave_damage"]))
	var chosen: bool = _screen.choose(1)
	check("Neue Fähigkeit bei vollen Plätzen: Die Wahl fragt, welche weichen soll", chosen and _screen.is_open() and _screen.is_swapping() and _screen.get_choices() == _cards.get_skills() and not _cards.has("jupiter"), str(_screen.get_choices()))
	_screen.back()
	check("Zurück: die drei Karten von vorher", not _screen.is_swapping() and _screen.get_choices() == PackedStringArray(["max_hp", "jupiter", "cleave_damage"]))
	await _settle()
	_screen.choose(1)
	await _settle()
	var place := _cards.get_skills().find("sword_echo")
	_screen.choose(place)
	check("Getauscht: gleicher Platz, gleiche Stufe, die alte ist weg", _cards.get_skills().find("jupiter") == place and _cards.level_of("jupiter") == 2 and not _cards.has("sword_echo") and _cards.get_skills().size() == _cards.skill_slots() and not _screen.is_open(), str(_cards.get_skills()))
	await _open_with(PackedStringArray(["max_hp", "counter_art", "cleave_damage"]))
	_screen.choose(0)
	check("Andere Karten gehen ohne Tausch", _cards.has("max_hp") and not _screen.is_open())


func _check_display() -> void:
	print("--- Anzeige ---")
	_cards.reset()
	await frames(2)
	var bar: SkillBar = _main.skill_bar
	check("Die Liste liegt über dem ganzen Bild (sonst sieht man sie nicht)", bar.size.x > 800.0 and bar.size.y > 400.0 and bar.is_visible_in_tree(), str(bar.size))
	check("Ohne Fähigkeiten: 5 leere Plätze", ",".join(bar.get_rows()) == ",,,,")
	_cards.pick("jupiter")
	_cards.pick("sword_whirl")
	check("Genommene Fähigkeiten stehen in der Reihenfolge da", ",".join(bar.get_rows()) == "jupiter,sword_whirl,,,", str(bar.get_rows()))
	_cards.pick("max_hp")
	var text: String = _main.get_node("PauseMenu").get_build_text()
	check("Das Pausenmenü listet den ganzen Build", text.contains(_cards.get_title("jupiter")) and text.contains(_cards.get_title("max_hp")) and text.contains("1/3"), text.replace("\n", " | "))
	await frames(3)


func _check_harvest() -> void:
	print("--- Blood Harvest ---")
	_cards.reset()
	var manager: EnemyManager = _main.get_node("EnemyManager")
	manager.frozen = true
	for k in 3:
		_cards.pick("blood_harvest")
	_player.health.current = 20.0
	await _ticks(70)
	for k in 60:
		manager.spawn(EnemyManager.Type.RECRUIT, Vector3(-6.0 + k * 0.2, 0.0, -8.0), true)
	await _ticks(2)
	var all := PackedInt32Array(range(manager.get_count()))
	manager.hit(all, 1000.0, 0.0, PackedVector2Array([Vector2.ZERO]))
	await _ticks(5)
	var most := _cards.transform("blood_harvest.max_per_second")
	var healed := _player.health.current - 20.0
	check("60 Kills auf einmal heilen höchstens %.0f HP (Fabi: \"Ich glaube, ich kann gar nicht sterben\")" % most, healed > 0.5 and healed <= most * 1.15, "%.1f HP" % healed)


func _fill() -> void:
	for id in ["sword_crescent", "sword_echo", "sword_vortex", "corpse_blast", "blood_harvest"]:
		_cards.pick(id)


func _open_with(cards: PackedStringArray) -> void:
	_player.experience.pending = 1
	await _until(func() -> bool: return _screen.is_open(), 2.0)
	_screen._show_cards(cards)
	await _settle()


## Bis Klicks zählen (die Wahl nimmt sie erst nach einem Moment an).
func _settle() -> void:
	await _until(func() -> bool: return _screen.accepts_input(), 2.0)


func _until(condition: Callable, most: float) -> void:
	var end := Time.get_ticks_msec() + most * 1000.0
	while not condition.call() and Time.get_ticks_msec() < end:
		await get_tree().process_frame


func _ticks(count: int) -> void:
	for k in count:
		await get_tree().physics_frame
