extends "res://tests/check_base.gd"
## Automatischer Check für M6 (Experiment-Zweig, Fabi 2026-12-09):
##  - Verwandlungs-Karten (KONZEPT §12 #27): Sprungschlag und durchbohrender Stoß (Schwert), Ricochet
##    Shield und Bulldozer (Schild), Fan of Knives und Chain Reaction (Kettenmesser), dazu die Karte
##    "Chain Pull Charge Speed" (Höchststufe = sofort voll)
##  - HP-Leisten: andere Farbe, wenn ein voller Kettenzug den Gegner tötet (nur Kettenmesser)
##  - Hofmagier aus der Ferne: Schutzschild auf einen anderen Magier, Sprint-Segen für Rekruten
##  - Speer-Ansturm betäubt den Spieler (nicht laufen, nicht angreifen, nicht parieren)
##  - Spielstart im Endgame (late mit 13 Kartenwahlen), Checks starten weiter in early
##  - dritte Runde (Fabi 2026-12-09): Blink Chain (Kettenzug wie ein Teleport), Lade-Karten für LMB und
##    RMB bei allen Waffen (RMB auf Höchststufe = sofort beim Drücken, kurzer Klick bleibt ein Tap),
##    grüne Leiste auch bei unverletzten Gegnern, Magier segnen Speerkämpfer
##
## Start mit der Konsolen-Version von Godot (im Projektordner):
##   nur Logik, ohne Fenster:  <Godot>_console.exe --headless --path . res://tests/m6_check.tscn
##   mit Fenster und Bildern:  <Godot>_console.exe --path . res://tests/m6_check.tscn

const SHOT_PREFIX := "2026-12-09_"
const NEW_CARDS := {
	"chain_charge": "kette", "shield_ricochet": "schild", "shield_bulldozer": "schild",
	"sword_leap": "schwert", "sword_pierce": "schwert", "knife_fan": "kette", "knife_chain": "kette",
	"knife_blink": "kette", "thrust_charge": "schwert", "shield_throw_charge": "schild",
	"shield_charge_charge": "schild", "knife_throw_charge": "kette",
}

var _main: Node
var _manager: EnemyManager
var _player: Player
var _sword: Sword
var _stamina: Stamina
var _rig: CameraRig
var _cards: Upgrades


func _ready() -> void:
	_main = load_main(false, true) # keine Wellen, unverwundbar, Gunst und XP aus
	_manager = _main.get_node("EnemyManager")
	_player = _main.get_node("Player")
	_sword = _player.sword
	_stamina = _player.stamina
	_rig = _player.camera_rig
	_cards = _player.upgrades
	await wait(0.3)
	_check_cards()
	_check_endgame_start()
	await _check_leap()
	await _check_pierce()
	await _check_ricochet()
	await _check_bulldozer()
	await _check_chain_charge()
	await _check_fan()
	await _check_chain_reaction()
	await _check_blink()
	await _check_charge_cards()
	await _check_kill_color()
	await _check_ward()
	await _check_sprint()
	await _check_spear_stun()
	await _check_empower()
	if is_windowed():
		await _screenshots()
	else:
		print("(ohne Fenster: Screenshots übersprungen)")
	_manager.forced_ranged_spell = ""
	_player.equip("schwert")
	finish("M6-CHECK")


func _check_cards() -> void:
	print("--- Karten ---")
	var wrong := PackedStringArray()
	for id: String in NEW_CARDS:
		var card := _cards.get_card(id)
		if card.is_empty() or card["weapon_tag"] != NEW_CARDS[id]:
			wrong.append(id)
		elif not id.ends_with("_charge") and (card["category"] != "verhalten" or int(card["max_level"]) != 1):
			wrong.append(id + " (verhalten, Stufe 1)")
	check("%d neue Karten mit passender Waffe, Verwandlungen nur Stufe 1" % NEW_CARDS.size(), wrong.is_empty(), ", ".join(wrong))
	var ricochet := _cards.get_description("shield_ricochet")
	var leap := _cards.get_description("sword_leap")
	check("Kartentexte holen ihre Zahlen aus balance.json", ricochet.contains("5") and leap.contains("6 m") and leap.contains("40") and _cards.get_description("chain_charge").contains("25"), ricochet + " | " + leap)
	_cards.weapon = "kette"
	var foreign := 0
	for roll in 40:
		for id in _cards.roll_choices(3):
			if not _cards.fits_weapon(id):
				foreign += 1
	check("Kettenmesser bekommt keine Schild- oder Schwert-Verwandlung angeboten", foreign == 0, "%d fremde" % foreign)
	_cards.weapon = _sword.weapon


func _check_endgame_start() -> void:
	print("--- Endgame-Start ---")
	check("Das Spiel startet in late (Endgame testen)", String(Balance.get_value("phases.game_start")) == "late")
	check("late gibt 13 Kartenwahlen (so viele wie ein ganzer Run)", Balance.get_int("phases.late.start_level_ups") == 13)
	check("Checks starten weiter in early", Settings.phase == "early" and Settings.start_phase == "early", Settings.phase)


# --- Schwert ---

func _check_leap() -> void:
	print("--- Sprungschlag ---")
	await _reset_scene("schwert", ["sword_leap"])
	_look_at_floor(3.0)
	var start := _player.global_position
	var goal := _sword.get_leap_target()
	var goal_distance := Vector2(goal.x - start.x, goal.z - start.z).length()
	check("Ziel = Punkt unter dem Fadenkreuz (3 m)", absf(goal_distance - 3.0) < 0.15, "%.2f m" % goal_distance)
	var near := _spawn_at(3.4, 0.0)
	var side := _spawn_at(3.0, 2.0)
	var far := _spawn_at(12.0, 0.0)
	Input.action_press("attack")
	await wait(Balance.get_float("sword.cleave.full_hold") + 0.05)
	Input.action_release("attack")
	var top := start.y
	for tick in int(0.8 * Engine.physics_ticks_per_second):
		await get_tree().physics_frame
		top = maxf(top, _player.global_position.y)
	var moved := Vector2(_player.global_position.x - start.x, _player.global_position.z - start.z).length()
	var damage := Balance.get_float("transforms.sword_leap.damage")
	check("Voller Cleave wird zum Sprung (springt hoch und landet beim Ziel)", _sword.leaps == 1 and top - start.y > 0.1 and absf(moved - 3.0) < 0.6, "%d Sprünge, %.2f m hoch, %.2f m weit" % [_sword.leaps, top - start.y, moved])
	check("Schockwelle trifft alle um den Landepunkt mit %.0f Schaden" % damage, is_equal_approx(100.0 - _hp_of(near), damage) and is_equal_approx(100.0 - _hp_of(side), damage), "%.1f / %.1f" % [100.0 - _hp_of(near), 100.0 - _hp_of(side)])
	check("Gegner weit weg bleibt heil", is_equal_approx(_hp_of(far), 100.0))
	# Nach oben schauen: höchstens max_distance geradeaus.
	_rig.set_pitch(0.0)
	await get_tree().physics_frame
	goal = _sword.get_leap_target()
	var here := _player.global_position
	check("Ohne Boden im Fadenkreuz: Sprung max. %.0f m geradeaus" % Balance.get_float("transforms.sword_leap.max_distance"), absf(Vector2(goal.x - here.x, goal.z - here.z).length() - Balance.get_float("transforms.sword_leap.max_distance")) < 0.05)
	# Nicht voll aufgeladen: normaler Cleave.
	await wait(0.3)
	await _hold_attack(Balance.get_float("sword.cleave.min_hold") + 0.05)
	await wait(0.6)
	check("Nicht voll aufgeladen: normaler Cleave, kein Sprung", _sword.leaps == 1, "%d Sprünge" % _sword.leaps)


func _check_pierce() -> void:
	print("--- Durchbohrender Stoß ---")
	await _reset_scene("schwert", ["sword_pierce"])
	var row: Array[int] = [_spawn_at(2.0, 0.0), _spawn_at(3.5, 0.1), _spawn_at(5.0, -0.1)]
	var start := _player.global_position
	await _hold_thrust(Balance.get_float("sword.thrust.full_hold") + 0.05)
	await wait(0.8)
	var all_hit := true
	for id in row:
		all_hit = all_hit and _hp_of(id) < 100.0
	var moved := Vector2(_player.global_position.x - start.x, _player.global_position.z - start.z).length()
	check("Stoß trifft alle 3 in der Reihe", all_hit and _sword.pierce_hits == 3, "%d Treffer" % _sword.pierce_hits)
	check("Stoß hält nicht am ersten Gegner an", moved > Balance.get_float("sword.thrust.distance_max") * 0.8, "%.2f m" % moved)


# --- Rundschild ---

func _check_ricochet() -> void:
	print("--- Ricochet Shield ---")
	await _reset_scene("schild", ["shield_ricochet"])
	var moves := _sword.get_moves() as ShieldMoves
	var chain: Array[int] = [_spawn_at(4.0, 0.0), _spawn_at(4.0, 3.0), _spawn_at(4.0, 6.0), _spawn_at(7.0, 6.0)]
	var decoy := _spawn_at(4.0, -12.0)
	await _hold_attack(Balance.get_float("shield.throw.full_hold") + 0.05)
	await wait(0.3)
	await _wait_until(func() -> bool: return not _sword.is_weapon_away(), 5.0)
	var all_hit := true
	for id in chain:
		all_hit = all_hit and _hp_of(id) < 100.0
	check("Schild springt von Gegner zu Gegner (alle 4 getroffen, 3 Sprünge)", all_hit and moves.bounces == 3, "%d Sprünge" % moves.bounces)
	check("Gegner weiter als %.0f m vom letzten Ziel bleibt heil" % Balance.get_float("transforms.shield_ricochet.radius"), is_equal_approx(_hp_of(decoy), 100.0))
	check("Schild kommt danach zurück in die Hand", not _sword.is_weapon_away())


func _check_bulldozer() -> void:
	print("--- Bulldozer ---")
	await _reset_scene("schild", ["shield_bulldozer"])
	var moves := _sword.get_moves() as ShieldMoves
	var pushed: Array[int] = [_spawn_at(2.0, -0.4), _spawn_at(2.2, 0.5)]
	var start := _player.global_position
	await _hold_thrust(Balance.get_float("shield.charge.full_hold") + 0.05)
	await _settle()
	await _wait_until(func() -> bool: return not _player.is_dashing(), 2.0)
	var ahead := 100.0
	for id in pushed:
		ahead = minf(ahead, _forward_of(id, start))
	var player_ahead := _forward_of_point(_player.global_position, start)
	check("Ansturm schiebt die Gegner vor sich her", ahead > player_ahead, "Gegner %.2f m, Spieler %.2f m" % [ahead, player_ahead])
	await wait(0.6)
	var flung_ahead := 100.0
	var stunned := true
	for id in pushed:
		flung_ahead = minf(flung_ahead, _forward_of(id, start))
		stunned = stunned and _manager.is_stunned(_manager.index_of_id(id))
	var expected := Balance.get_float("shield.charge.damage_max") + Balance.get_float("transforms.shield_bulldozer.end_damage")
	check("Am Ende fliegen sie weg und sind betäubt", moves.flung == 2 and flung_ahead > ahead + 1.0 and stunned, "%d weg, %.2f → %.2f m" % [moves.flung, ahead, flung_ahead])
	check("Schaden: Ansturm + Wegschleudern = %.0f" % expected, is_equal_approx(100.0 - _hp_of(pushed[0]), expected), "%.1f" % (100.0 - _hp_of(pushed[0])))


# --- Kettenmesser ---

func _check_chain_charge() -> void:
	print("--- Chain Pull Charge Speed ---")
	await _reset_scene("kette", ["chain_charge", "chain_charge"])
	check("2 Stufen: Kettenzug in halber Zeit voll", is_equal_approx(_sword.rmb_full_hold(), Balance.get_float("knife.pull.full_hold") * 0.5), "%.2f s" % _sword.rmb_full_hold())
	await _reset_scene("kette", ["chain_charge", "chain_charge", "chain_charge", "chain_charge"])
	var id := _spawn_at(6.0, 0.0)
	await _hold_thrust(0.03)
	await _settle()
	await _wait_until(func() -> bool: return not (_sword.get_moves() as KnifeMoves).is_pulling(), 2.0)
	var damage := 100.0 - _hp_of(id)
	check("Höchststufe: nur antippen, trotzdem voller Schaden (%.0f)" % Balance.get_float("knife.pull.damage_max"), _sword.rmb_full_hold() == 0.0 and is_equal_approx(damage, Balance.get_float("knife.pull.damage_max")), "%.1f" % damage)


func _check_fan() -> void:
	print("--- Fan of Knives ---")
	await _reset_scene("kette", ["knife_fan"])
	var moves := _sword.get_moves() as KnifeMoves
	var angle := deg_to_rad(Balance.get_float("transforms.knife_fan.angle_deg"))
	var center := _spawn_at(8.0, 0.0)
	var left := _spawn_at(8.0 * cos(angle), -8.0 * sin(angle))
	var right := _spawn_at(8.0 * cos(angle), 8.0 * sin(angle))
	await _click()
	await wait(0.4)
	var tap := Balance.get_float("knife.tap.damage")
	var side := tap * Balance.get_float("transforms.knife_fan.side_damage_factor")
	check("Mittleres Messer: %.0f Schaden" % tap, is_equal_approx(100.0 - _hp_of(center), tap), "%.1f" % (100.0 - _hp_of(center)))
	check("Seiten-Messer treffen links und rechts (%.1f Schaden)" % side, is_equal_approx(100.0 - _hp_of(left), side) and is_equal_approx(100.0 - _hp_of(right), side) and moves.fan_hits == 2, "%.1f / %.1f" % [100.0 - _hp_of(left), 100.0 - _hp_of(right)])


func _check_chain_reaction() -> void:
	print("--- Chain Reaction ---")
	await _reset_scene("kette", ["knife_chain"])
	var moves := _sword.get_moves() as KnifeMoves
	var targets: Array[int] = [_spawn_at(4.0, 0.0), _spawn_at(7.0, 0.5), _spawn_at(11.0, 3.0)]
	for id in targets:
		_weaken(id, 90.0) # 10 HP übrig: ein Kettenzug tötet
	await _hold_thrust(Balance.get_float("knife.pull.full_hold") + 0.05)
	await wait(0.2)
	await _wait_until(func() -> bool: return not moves.is_pulling(), 4.0)
	var dead := 0
	for id in targets:
		if _manager.index_of_id(id) < 0:
			dead += 1
	check("Kill mit dem Kettenzug: Kette springt weiter (3 Kills, 2 Sprünge)", dead == 3 and moves.pull_kills == 3 and moves.chain_jumps == 2, "%d tot, %d Sprünge" % [dead, moves.chain_jumps])
	check("Sprünge sind kostenlos (Ausdauer wieder voll)", _stamina.current >= _stamina.maximum - 1.0, "%.1f" % _stamina.current)


func _check_kill_color() -> void:
	print("--- HP-Leiste: tot mit einem Kettenzug ---")
	await _reset_scene("kette", [])
	var full := Balance.get_float("knife.pull.damage_max")
	var healthy := _spawn_at(8.0, 0.0)
	var weak := _spawn_at(8.0, 2.0)
	var armored := _spawn_at(8.0, -2.0)
	_weaken(weak, 100.0 - (full - 5.0)) # bleibt mit 5 HP weniger als ein voller Zug
	# Mit Segen armor zählen seine HP so, als hätte er 1,25 volle Züge (ohne Karte zu viel, mit Karte nicht).
	_weaken(armored, 100.0 - full * 1.25 * Balance.get_float("mage_spells.armor.damage_taken_factor"))
	_manager.apply_buff(_manager.index_of_id(armored), EnemyManager.Buff.ARMOR)
	await _settle()
	check("Unverletzter Gegner ohne Markierung: keine Leiste", not _manager._bars[_manager.index_of_id(healthy)].visible)
	check("Kill-Schwelle = voller Kettenzug (%.0f)" % full, is_equal_approx(_manager.kill_threshold, full), "%.1f" % _manager.kill_threshold)
	check("Gegner mit %.0f HP: andere Farbe" % (full - 5.0), _marked(weak))
	check("Gesunder Gegner und Gegner mit Segen armor: rot", not _marked(healthy) and not _marked(armored))
	_cards.pick("chain_damage") # +50 %: jetzt reicht es auch durch den Segen
	await _settle()
	check("Karte Chain Damage hebt die Schwelle (Segen armor jetzt auch)", _marked(armored), "%.1f" % _manager.kill_threshold)
	check("Ein voller Zug tötet jetzt auch einen unverletzten Rekruten: grüne Leiste ohne Vortreffer", _marked(healthy) and _manager._bars[_manager.index_of_id(healthy)].visible)
	_player.equip("schwert")
	await _settle()
	check("Mit dem Schwert keine Kill-Farbe (unverletzter Gegner: Leiste wieder weg)", _manager.kill_threshold == 0.0 and not _marked(weak) and not _manager._bars[_manager.index_of_id(healthy)].visible)


func _check_blink() -> void:
	print("--- Blink Chain ---")
	await _reset_scene("kette", ["knife_blink"])
	var moves := _sword.get_moves() as KnifeMoves
	var reach := Balance.get_float("knife.pull.range") + Balance.get_float("transforms.knife_blink.extra_range")
	check("Reichweite %.0f m, RMB immer sofort voll" % reach, is_equal_approx(moves.pull_range(), reach) and _sword.rmb_full_hold() == 0.0)
	var start := _player.global_position
	var id := _spawn_at(15.0, 0.0) # weiter als die normale Reichweite (12 m)
	_weaken(id, 50.0)
	press_action("thrust")
	var time := 0.0
	while time < 1.0 and _manager.index_of_id(id) >= 0:
		await get_tree().physics_frame
		time += 1.0 / Engine.physics_ticks_per_second
	var moved := Vector2(_player.global_position.x - start.x, _player.global_position.z - start.z).length()
	check("Ein Klick: 15 m zum Gegner gezogen und getötet in unter 0,3 s", _manager.index_of_id(id) < 0 and time < 0.3 and moved > 12.0, "%.2f s, %.1f m" % [time, moved])
	await _wait_until(func() -> bool: return not moves.is_pulling(), 1.0)
	check("Kill gibt die Ausdauer zurück (gleich weiter zum nächsten)", _stamina.current >= _stamina.maximum - 1.0, "%.1f" % _stamina.current)


func _check_charge_cards() -> void:
	print("--- Lade-Karten ---")
	# RMB auf Höchststufe: geht beim Drücken sofort los (wie ein Ausweichen), bei allen drei Waffen.
	for weapon: String in ["schwert", "schild"]:
		var card: String = Sword.WEAPONS[weapon]["rmb_charge_card"]
		var levels: Array = []
		for k in int(_cards.get_card(card)["max_level"]):
			levels.append(card)
		await _reset_scene(weapon, levels)
		Input.action_press("thrust")
		await _settle()
		var state := _sword.get_state()
		Input.action_release("thrust")
		check("%s: Karte \"%s\" voll = RMB sofort beim Drücken" % [weapon, _cards.get_title(card)], _sword.rmb_full_hold() == 0.0 and state == Sword.State.THRUSTING, str(state))
		await wait(1.2)
	# LMB: lädt schneller, ein kurzer Klick bleibt ein Tap.
	await _reset_scene("kette", ["knife_throw_charge", "knife_throw_charge", "knife_throw_charge", "knife_throw_charge", "knife_throw_charge"])
	var moves := _sword.get_moves() as KnifeMoves
	var factor := 1.0 + 5.0 * float(_cards.get_card("knife_throw_charge")["per_level"])
	var guard := Balance.get_float("charge_cards.tap_guard")
	check("Schneller Laden: min. Haltezeit (%.2f s) jetzt kürzer als der Tap-Schutz (%.2f s)" % [Balance.get_float("knife.throw.min_hold") / factor, guard], Balance.get_float("knife.throw.min_hold") / factor < guard)
	var near := _spawn_at(5.0, 0.0)
	var quick_before := moves.quick_hits
	var heavy_before := moves.throw_hits
	await _hold_attack(guard - 0.05)
	await wait(0.5)
	check("Kurzer Klick (%.2f s) bleibt ein Schnellwurf" % (guard - 0.05), moves.quick_hits == quick_before + 1 and moves.throw_hits == heavy_before, "%d / %d" % [moves.quick_hits - quick_before, moves.throw_hits - heavy_before])
	await _wait_until(func() -> bool: return not _sword.is_weapon_away(), 2.0)
	var hp := _hp_of(near)
	var full_time := Balance.get_float("knife.throw.full_hold") / factor
	await _hold_attack(maxf(full_time, guard) + 0.04)
	await wait(0.5)
	var expected := Balance.get_float("knife.throw.damage_max")
	check("Nach nur %.2f s Halten: voller schwerer Wurf (%.0f Schaden)" % [maxf(full_time, guard) + 0.04, expected], is_equal_approx(hp - _hp_of(near), expected), "%.1f" % (hp - _hp_of(near)))
	await _wait_until(func() -> bool: return not _sword.is_weapon_away(), 2.0)


# --- Hofmagier ---

func _check_ward() -> void:
	print("--- Magier: Schutzschild ---")
	await _reset_scene("schwert", [])
	var caster := _spawn_at(10.0, 0.0, EnemyManager.Type.MAGE)
	var other := _spawn_at(12.0, 4.0, EnemyManager.Type.MAGE)
	_manager._cast_wait[_manager.index_of_id(other)] = 100.0 # zaubert im Test nicht selbst
	_manager.forced_ranged_spell = "ward"
	_manager.start_cast(_manager.index_of_id(caster))
	await wait(Balance.get_float("mage_spells.cast_time") + 0.2)
	var index := _manager.index_of_id(other)
	check("Magier legt einen Schutzschild auf den anderen Magier (Blase sichtbar)", _manager.is_warded(index) and _manager._ward_nodes[index].visible and not _manager.is_warded(_manager.index_of_id(caster)))
	var factor := Balance.get_float("mage_spells.ward.damage_taken_factor")
	var hp := _hp_of(other)
	_hit_from_player(other, 10.0)
	check("Treffer aus der Ferne: nur %.0f %% Schaden" % (factor * 100.0), is_equal_approx(hp - _hp_of(other), 10.0 * factor), "%.2f" % (hp - _hp_of(other)))
	for k in Balance.get_int("mage_spells.ward.break_hits") - 1:
		_hit_from_player(other, 1.0)
	check("Nach %d Fern-Treffern platzt der Schild" % Balance.get_int("mage_spells.ward.break_hits"), not _manager.is_warded(_manager.index_of_id(other)))
	hp = _hp_of(other)
	_hit_from_player(other, 5.0)
	check("Danach voller Schaden", is_equal_approx(hp - _hp_of(other), 5.0))
	# Aus der Nähe: voller Schaden, Schild platzt sofort.
	_manager.apply_ward(_manager.index_of_id(other))
	var spawn_position := _player.global_position
	var pos := _manager.get_positions()[_manager.index_of_id(other)]
	_player.global_position = Vector3(pos.x, spawn_position.y, pos.y) - _rig.get_view_forward() * 3.0
	await get_tree().physics_frame
	hp = _hp_of(other)
	_hit_from_player(other, 5.0)
	check("Treffer aus der Nähe: voller Schaden, Schild platzt", is_equal_approx(hp - _hp_of(other), 5.0) and not _manager.is_warded(_manager.index_of_id(other)))
	_player.global_position = spawn_position
	# Nur ein Magier: kein Schild möglich, er flucht.
	await _reset_scene("schwert", [])
	var curses := [0]
	var on_curse := func(_kind: int, _from: Vector3) -> void: curses[0] += 1
	_manager.player_cursed.connect(on_curse)
	var alone := _spawn_at(10.0, 0.0, EnemyManager.Type.MAGE)
	_manager.start_cast(_manager.index_of_id(alone))
	await wait(Balance.get_float("mage_spells.cast_time") + 0.2)
	_manager.player_cursed.disconnect(on_curse)
	check("Allein kein Schild: der Magier flucht stattdessen", curses[0] == 1 and not _manager.is_warded(_manager.index_of_id(alone)), "%d Flüche" % curses[0])
	_manager.forced_ranged_spell = ""


func _check_sprint() -> void:
	print("--- Magier: Sprint-Segen ---")
	await _reset_scene("schwert", [])
	var mage := _spawn_at(12.0, 0.0, EnemyManager.Type.MAGE)
	var group: Array[int] = [_spawn_at(12.0, 2.5), _spawn_at(13.5, -2.0), _spawn_at(10.5, 3.0)]
	var near := _spawn_at(3.0, 0.0)
	var far := _spawn_at(0.0, -14.0)
	_manager.forced_ranged_spell = "sprint"
	_manager.start_cast(_manager.index_of_id(mage))
	await wait(Balance.get_float("mage_spells.cast_time") + 0.2)
	var sprinting := 0
	for id in group:
		if _manager.get_buff(_manager.index_of_id(id)) == EnemyManager.Buff.SPRINT:
			sprinting += 1
	check("Die 3 Rekruten am Magier bekommen den Sprint-Segen", sprinting == 3, "%d" % sprinting)
	check("Rekrut beim Spieler und Rekrut weit weg nicht", _manager.get_buff(_manager.index_of_id(near)) != EnemyManager.Buff.SPRINT and _manager.get_buff(_manager.index_of_id(far)) != EnemyManager.Buff.SPRINT)
	var before_fast := _distance_to(group[0])
	var before_slow := _distance_to(far)
	_manager.frozen = false
	await wait(1.0)
	_manager.frozen = true
	var fast := before_fast - _distance_to(group[0])
	var slow := before_slow - _distance_to(far)
	check("Gesegnete Rekruten rennen deutlich schneller auf den Spieler zu", fast > slow * 1.4 and fast > 1.0, "%.2f m statt %.2f m" % [fast, slow])
	_manager.forced_ranged_spell = ""


# --- Speer ---

func _check_spear_stun() -> void:
	print("--- Speer-Ansturm betäubt ---")
	await _reset_scene("schwert", [])
	var spear := _spawn_at(2.0, 0.0, EnemyManager.Type.SPEAR)
	var index := _manager.index_of_id(spear)
	_manager._charge_dirs[index] = -_flat_forward()
	var got := [-1.0]
	var on_knock := func(_direction: Vector3, _distance: float, stun: float) -> void: got[0] = stun
	_manager.player_knocked.connect(on_knock)
	_manager._charge_contact(index, Vector2(_player.global_position.x, _player.global_position.z))
	_manager.player_knocked.disconnect(on_knock)
	var stun := Balance.get_float("enemies.spear.charge.player_stun")
	check("Treffer meldet %.1f s Betäubung" % stun, is_equal_approx(got[0], stun) and _player.is_stunned(), "%.2f" % got[0])
	_manager.clear() # der Speerkämpfer soll nicht nachstechen
	await wait(0.25) # Rückstoß ist vorbei
	var lines: PackedStringArray = _main.get_node("HUD/StatusBars").get_curse_lines()
	check("Anzeige \"Stunned\" links unten", lines.size() > 0 and lines[0].begins_with("Stunned"), ", ".join(lines))
	var here := _player.global_position
	Input.action_press("move_forward")
	await wait(0.3)
	Input.action_release("move_forward")
	check("Betäubt: Laufen geht nicht", Vector2(_player.global_position.x - here.x, _player.global_position.z - here.z).length() < 0.1)
	await _click()
	press_action("parry")
	await _settle()
	check("Betäubt: kein Angriff, keine Parade", _sword.get_state() == Sword.State.READY, str(_sword.get_state()))
	await _wait_until(func() -> bool: return not _player.is_stunned(), 2.0)
	await _click()
	await frames(2)
	check("Nach der Betäubung geht der Angriff wieder", _sword.get_state() == Sword.State.SWINGING, str(_sword.get_state()))
	await wait(0.6)


func _check_empower() -> void:
	print("--- Magier segnen Speerkämpfer ---")
	await _reset_scene("schwert", [])
	var mage := _spawn_at(13.0, 0.0, EnemyManager.Type.MAGE)
	var spears: Array[int] = [_spawn_at(12.0, 3.0, EnemyManager.Type.SPEAR), _spawn_at(12.0, -3.0, EnemyManager.Type.SPEAR)]
	var far := _spawn_at(0.0, 14.0, EnemyManager.Type.SPEAR)
	_manager.forced_ranged_spell = "empower"
	_manager.forced_buff = EnemyManager.Buff.FURY
	_manager.start_cast(_manager.index_of_id(mage))
	await wait(Balance.get_float("mage_spells.cast_time") + 0.2)
	var blessed := 0
	for id in spears:
		var index := _manager.index_of_id(id)
		if _manager.get_buff(index) == EnemyManager.Buff.FURY and _manager.is_buff_ring_visible(index):
			blessed += 1
	check("Die %d Speerkämpfer am Magier bekommen einen Segen (blauer Ring)" % Balance.get_int("mage_spells.empower.count"), blessed == 2 and _manager.get_buff(_manager.index_of_id(far)) == EnemyManager.Buff.NONE, "%d" % blessed)
	var index := _manager.index_of_id(spears[0])
	_manager._charge_dirs[index] = -_flat_forward()
	var got := [0.0]
	var on_hit := func(damage: float, _type: int, _from: Vector3) -> void: got[0] = damage
	_manager.player_hit.connect(on_hit)
	_manager._charge_contact(index, Vector2(_player.global_position.x, _player.global_position.z))
	_manager.player_hit.disconnect(on_hit)
	var expected := Balance.get_float("enemies.spear.charge.damage") * Settings.enemy_damage_factor() * Balance.get_float("mage_spells.fury.damage_factor")
	check("Segen fury: Ansturm macht %.1f Schaden" % expected, is_equal_approx(got[0], expected), "%.1f" % got[0])
	_manager.forced_ranged_spell = ""
	_manager.forced_buff = -1
	_manager.clear()
	await wait(1.2) # Betäubung vorbei


func _screenshots() -> void:
	await _reset_scene("kette", [])
	_rig.set_pitch(-0.05)
	var full := Balance.get_float("knife.pull.damage_max")
	for k in 5:
		var id := _spawn_at(6.0 + k * 0.8, -3.0 + k * 1.5)
		_weaken(id, 100.0 - full + 15.0 if k % 2 == 0 else 20.0) # abwechselnd "tot mit einem Zug" und rot
	var mage := _spawn_at(11.0, 1.0, EnemyManager.Type.MAGE)
	_manager.apply_ward(_manager.index_of_id(mage))
	_spawn_at(13.0, -3.0, EnemyManager.Type.MAGE)
	await wait(0.4)
	await save_screenshot(SHOT_PREFIX + "m6_killfarbe_schutzschild.png")
	# Dritte Runde: grüne Leisten ohne Vortreffer (mit Karte Chain Damage) und Pfeil zum wartenden Speerkämpfer.
	await _reset_scene("kette", ["chain_damage"])
	_rig.set_pitch(-0.05)
	for k in 4:
		_spawn_at(7.0 + k * 0.7, -3.0 + k * 2.0)
	_spawn_at(9.0, 0.5, EnemyManager.Type.SHIELD) # 200 HP: bleibt ohne Leiste
	_spawn_at(-8.0, -6.0, EnemyManager.Type.SPEAR) # hinten links, wartet auf seinen Ansturm
	await wait(Balance.get_float("enemies.spear.charge.first_wait") + 0.3)
	await save_screenshot(SHOT_PREFIX + "m6_gruene_leisten_speerpfeil.png")


# --- Hilfen ---

func _reset_scene(weapon: String, card_ids: Array) -> void:
	_manager.clear()
	_player.equip(weapon)
	_player.reset_for_run()
	_manager.frozen = true
	_rig.set_pitch(0.0)
	for id: String in card_ids:
		_cards.pick(id)
	_stamina.current = _stamina.maximum
	await wait(0.4)


## Ein paar Physik-Takte warten (Schwert und Gegner rechnen im Physik-Takt).
func _settle() -> void:
	for i in 3:
		await get_tree().physics_frame


## Schaut so weit nach unten, dass das Fadenkreuz "distance" Meter vor dem Spieler auf dem Boden liegt.
func _look_at_floor(distance: float) -> void:
	var height: float = (_rig.get_aim_ray()["origin"] as Vector3).y - _player.global_position.y
	var angle := atan(height / distance)
	_rig.set_pitch(-angle)
	if (_rig.get_aim_ray()["direction"] as Vector3).y > 0.0:
		_rig.set_pitch(angle)


func _flat_forward() -> Vector2:
	var forward := _rig.get_view_forward()
	return Vector2(forward.x, forward.z).normalized()


## Gegner "ahead" Meter vor und "right" Meter rechts vom Spieler (Blickrichtung).
func _spawn_at(ahead: float, right: float, type: int = EnemyManager.Type.RECRUIT) -> int:
	var forward := _rig.get_view_forward()
	var side := forward.cross(Vector3.UP).normalized()
	var pos := _player.global_position + forward * ahead + side * right
	return _manager.spawn(type, Vector3(pos.x, 0.0, pos.z), true)


func _weaken(id: int, damage: float) -> void:
	_hit_from_player(id, damage)


func _hit_from_player(id: int, damage: float) -> void:
	_manager.hit(PackedInt32Array([_manager.index_of_id(id)]), damage, 0.0, PackedVector2Array([Vector2(_player.global_position.x, _player.global_position.z)]))


func _marked(id: int) -> bool:
	return _manager.is_kill_marked(_manager.index_of_id(id))


func _hp_of(id: int) -> float:
	var index := _manager.index_of_id(id)
	return -1.0 if index < 0 else _manager.get_healths()[index]


func _distance_to(id: int) -> float:
	var index := _manager.index_of_id(id)
	return _manager.get_positions()[index].distance_to(Vector2(_player.global_position.x, _player.global_position.z))


## Wie weit liegt Gegner "id" vor dem Startpunkt (entlang der Blickrichtung)?
func _forward_of(id: int, start: Vector3) -> float:
	var p := _manager.get_positions()[_manager.index_of_id(id)]
	return _forward_of_point(Vector3(p.x, 0.0, p.y), start)


func _forward_of_point(point: Vector3, start: Vector3) -> float:
	return Vector2(point.x - start.x, point.z - start.z).dot(_flat_forward())


func _click() -> void:
	await _hold_attack(0.05)


func _hold_attack(seconds: float) -> void:
	Input.action_press("attack")
	await wait(seconds)
	Input.action_release("attack")
	await get_tree().physics_frame
	await get_tree().physics_frame


func _hold_thrust(seconds: float) -> void:
	Input.action_press("thrust")
	await wait(seconds)
	Input.action_release("thrust")
	await get_tree().physics_frame


func _wait_until(condition: Callable, timeout: float) -> void:
	var end := Time.get_ticks_msec() + int(timeout * 1000.0)
	while not condition.call() and Time.get_ticks_msec() < end:
		await get_tree().physics_frame
