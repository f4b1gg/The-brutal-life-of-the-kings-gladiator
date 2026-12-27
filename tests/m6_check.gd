extends "res://tests/check_base.gd"
## Automatischer Check für M6 (Experiment-Zweig, Fabi 2026-12-09, Umbau vierte Runde 2026-12-09):
##  - Verwandlungs-Karten (KONZEPT §12 #27), seit der vierten Runde (2026-12-09) drei pro Waffe (LMB, RMB, Ulti):
##    Schwert: Sprungschlag, Wirbelstoß, Vortex. Schild: Ricochet Shield, Bulldozer (am Ende betäubt),
##    Nachbeben. Kettenmesser: Fan of Knives, Chain Reaction, Endloser Reigen.
##  - die 7 letzten M6-Karten (Fabi 2026-12-24): Blutrausch, Konterkunst, Vergeltung und Liebling der
##    Massen für alle Waffen, dazu je eine zweite RMB-Karte: Blutspur, Schockwelle, Würgekette
##  - Abklingzeit-Karten für den Rechtsklick: auf Höchststufe keine Abklingzeit mehr
##  - HP-Leisten: andere Farbe, wenn ein Kettenzug den Gegner tötet (nur Kettenmesser)
##  - Hofmagier aus der Ferne: Schutzschild auf einen anderen Magier, Sprint-Segen für Rekruten,
##    Segen für Speerkämpfer
##  - Speer-Ansturm betäubt den Spieler (nicht laufen, nicht angreifen, nicht parieren)
##  - Spielstart im Endgame (late mit 13 Kartenwahlen), Checks starten weiter in early
##
## Start mit der Konsolen-Version von Godot (im Projektordner):
##   nur Logik, ohne Fenster:  <Godot>_console.exe --headless --path . res://tests/m6_check.tscn
##   mit Fenster und Bildern:  <Godot>_console.exe --path . res://tests/m6_check.tscn
##   nur die neuen Bilder:     <Godot>_console.exe --path . res://tests/m6_check.tscn -- nur_bilder

const SHOT_PREFIX := "2026-12-09_r4_"
const SHOT_PREFIX_NEW := "2026-12-24_"
const TRANSFORMS := {
	"sword_leap": "schwert", "sword_whirl": "schwert", "sword_vortex": "schwert", "sword_bloodtrail": "schwert",
	"shield_ricochet": "schild", "shield_bulldozer": "schild", "shield_aftershock": "schild", "shield_shockwave": "schild",
	"knife_fan": "kette", "knife_chain": "kette", "knife_endless": "kette", "knife_strangle": "kette",
}
## Verhaltens-Karten für jede Waffe und ihre Höchststufe.
const FOR_ALL := {"blood_frenzy": 3, "counter_art": 1, "retribution": 2, "crowd_favorite": 3}

var _main: Node
var _manager: EnemyManager
var _player: Player
var _sword: Sword
var _cooldowns: Cooldowns
var _rig: CameraRig
var _cards: Upgrades


func _ready() -> void:
	_main = load_main(false, true) # keine Wellen, unverwundbar, Gunst und XP aus
	_manager = _main.get_node("EnemyManager")
	_player = _main.get_node("Player")
	_sword = _player.sword
	_cooldowns = _player.cooldowns
	_rig = _player.camera_rig
	_cards = _player.upgrades
	await wait(0.3)
	if is_windowed() and OS.get_cmdline_user_args().has("nur_bilder"):
		await _screenshots_new_cards()
		finish("M6-BILDER")
		return
	_check_cards()
	_check_endgame_start()
	await _check_leap()
	await _check_whirl()
	await _check_vortex()
	await _check_ricochet()
	await _check_bulldozer()
	await _check_aftershock()
	await _check_fan()
	await _check_chain_reaction()
	await _check_endless()
	await _check_blood_trail()
	await _check_shockwave()
	await _check_strangle()
	await _check_blood_frenzy()
	await _check_counter_art()
	await _check_retribution()
	await _check_crowd_favorite()
	await _check_cooldown_cards()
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
	for id: String in TRANSFORMS:
		var card := _cards.get_card(id)
		if card.is_empty() or card["weapon_tag"] != TRANSFORMS[id]:
			wrong.append(id)
		elif card["category"] != "verhalten" or int(card["max_level"]) != 1:
			wrong.append(id + " (verhalten, Stufe 1)")
	check("%d Verwandlungs-Karten (4 pro Waffe) mit passender Waffe, nur Stufe 1" % TRANSFORMS.size(), wrong.is_empty(), ", ".join(wrong))
	var wrong_all := PackedStringArray()
	for id: String in FOR_ALL:
		var card := _cards.get_card(id)
		if card.is_empty() or card["weapon_tag"] != "alle" or card["category"] != "verhalten" or int(card["max_level"]) != FOR_ALL[id]:
			wrong_all.append(id)
	check("%d Verhaltens-Karten für jede Waffe" % FOR_ALL.size(), wrong_all.is_empty(), ", ".join(wrong_all))
	var broken := PackedStringArray()
	for id: String in FOR_ALL.keys() + TRANSFORMS.keys():
		if _cards.get_title(id).begins_with("card_") or _cards.get_description(id).contains("{") or _cards.get_description(id).begins_with("card_"):
			broken.append(id)
	check("Alle haben Titel und Text ohne offene Platzhalter", broken.is_empty(), ", ".join(broken))
	var all_transforms := 0
	for id in _cards.get_ids():
		all_transforms += 1 if _cards.get_card(id)["category"] == "verhalten" else 0
	check("Keine alten Verwandlungen mehr (Piercing Thrust, Blink Chain)", all_transforms == TRANSFORMS.size() + FOR_ALL.size(), "%d" % all_transforms)
	var ricochet := _cards.get_description("shield_ricochet")
	var leap := _cards.get_description("sword_leap")
	var vortex := _cards.get_description("sword_vortex")
	var endless := _cards.get_description("knife_endless")
	check("Kartentexte holen ihre Zahlen aus balance.json", ricochet.contains("5") and leap.contains("6 m") and leap.contains("40") and vortex.contains("9 m") and endless.contains("20"), ricochet + " | " + leap + " | " + vortex + " | " + endless)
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
	check("Das Spiel startet in early (Welle 1, seit 2026-12-27)", String(Balance.get_value("phases.game_start")) == "early")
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
	await _click()
	var top := start.y
	for tick in int(0.8 * Engine.physics_ticks_per_second):
		await get_tree().physics_frame
		top = maxf(top, _player.global_position.y)
	var moved := Vector2(_player.global_position.x - start.x, _player.global_position.z - start.z).length()
	var damage := Balance.get_float("transforms.sword_leap.damage")
	check("Ein Klick wird zum Sprung (springt hoch und landet beim Ziel)", _sword.leaps == 1 and top - start.y > 0.1 and absf(moved - 3.0) < 0.6, "%d Sprünge, %.2f m hoch, %.2f m weit" % [_sword.leaps, top - start.y, moved])
	check("Schockwelle trifft alle um den Landepunkt mit %.0f Schaden" % damage, is_equal_approx(100.0 - _hp_of(near), damage) and is_equal_approx(100.0 - _hp_of(side), damage), "%.1f / %.1f" % [100.0 - _hp_of(near), 100.0 - _hp_of(side)])
	check("Gegner weit weg bleibt heil", is_equal_approx(_hp_of(far), 100.0))
	# Nach oben schauen: höchstens max_distance geradeaus.
	_rig.set_pitch(0.0)
	await get_tree().physics_frame
	goal = _sword.get_leap_target()
	var here := _player.global_position
	check("Ohne Boden im Fadenkreuz: Sprung max. %.0f m geradeaus" % Balance.get_float("transforms.sword_leap.max_distance"), absf(Vector2(goal.x - here.x, goal.z - here.z).length() - Balance.get_float("transforms.sword_leap.max_distance")) < 0.05)
	await _wait_ready()
	await _click()
	await wait(0.8)
	check("Jeder Klick springt (2 Sprünge)", _sword.leaps == 2, "%d Sprünge" % _sword.leaps)


func _check_whirl() -> void:
	print("--- Wirbelstoß ---")
	await _reset_scene("schwert", ["sword_whirl"])
	var distance := Balance.get_float("sword.thrust.distance")
	var radius := Balance.get_float("transforms.sword_whirl.radius")
	var beside := _spawn_at(distance, radius - 1.0) # neben dem Endpunkt, nicht auf der Bahn
	var behind := _spawn_at(distance + radius - 1.0, -0.3) # hinter dem Endpunkt
	var far := _spawn_at(distance, radius + 2.0)
	await _press_thrust()
	await wait(0.8)
	var damage := Balance.get_float("sword.thrust.damage") * Balance.get_float("transforms.sword_whirl.damage_factor")
	check("Am Ende des Stoßes: ein Wirbel", _sword.whirls == 1, "%d" % _sword.whirls)
	check("Wirbel trifft alle im Umkreis %.1f m (%.0f Schaden)" % [radius, damage], is_equal_approx(100.0 - _hp_of(beside), damage) and _hp_of(behind) < 100.0 and _sword.whirl_hits >= 2, "%.1f HP, %d Treffer" % [_hp_of(beside), _sword.whirl_hits])
	check("Weiter weg bleibt heil", is_equal_approx(_hp_of(far), 100.0))


func _check_vortex() -> void:
	print("--- Vortex ---")
	await _reset_scene("schwert", ["sword_vortex"])
	var storm := _sword.get_sword_ult()
	var spin_radius := Balance.get_float("sword.ult.radius")
	var pulled := _spawn_at(7.0, 0.0)
	var outside := _spawn_at(0.0, Balance.get_float("transforms.sword_vortex.radius") + 2.0)
	var before := _distance_to(pulled)
	var outside_before := _distance_to(outside)
	press_action("ultimate")
	await wait(Balance.get_float("sword.ult.spin_time") * 0.8)
	check("Der Sturm zieht den Gegner von %.0f m in den Wirbel (Radius %.1f m)" % [before, spin_radius], _distance_to(pulled) < spin_radius and _hp_of(pulled) < 100.0, "%.2f m, %.0f HP" % [_distance_to(pulled), _hp_of(pulled)])
	check("Außerhalb von %.0f m: kein Sog" % Balance.get_float("transforms.sword_vortex.radius"), absf(_distance_to(outside) - outside_before) < 0.05)
	await _wait_ready()
	check("(Ulti vorbei)", storm.phase == SwordUlt.Phase.NONE)


# --- Rundschild ---

func _check_ricochet() -> void:
	print("--- Ricochet Shield ---")
	await _reset_scene("schild", ["shield_ricochet"])
	var moves := _sword.get_moves() as ShieldMoves
	var chain: Array[int] = [_spawn_at(4.0, 0.0), _spawn_at(4.0, 3.0), _spawn_at(4.0, 6.0), _spawn_at(7.0, 6.0)]
	var decoy := _spawn_at(4.0, -12.0)
	await _click()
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
	await _press_thrust()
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
	var expected := Balance.get_float("shield.charge.damage") + Balance.get_float("transforms.shield_bulldozer.end_damage")
	check("Am Ende fliegen sie weg und sind betäubt", moves.flung == 2 and flung_ahead > ahead + 1.0 and stunned, "%d weg, %.2f → %.2f m" % [moves.flung, ahead, flung_ahead])
	check("Schaden: Ansturm + Wegschleudern = %.0f" % expected, is_equal_approx(100.0 - _hp_of(pushed[0]), expected), "%.1f" % (100.0 - _hp_of(pushed[0])))
	var end_stun := Balance.get_float("transforms.shield_bulldozer.end_stun")
	await wait(end_stun - 0.6 - 0.25)
	check("Noch %.1f s nach dem Wegschleudern betäubt (Zeit für den Linksklick)" % (end_stun - 0.25), _manager.is_stunned(_manager.index_of_id(pushed[0])))


func _check_aftershock() -> void:
	print("--- Nachbeben ---")
	await _reset_scene("schild", ["shield_aftershock"])
	var moves := _sword.get_moves() as ShieldMoves
	_spawn_at(3.0, 0.0)
	_spawn_at(0.0, 3.5)
	var count := Balance.get_int("transforms.shield_aftershock.aftershocks")
	var interval := Balance.get_float("transforms.shield_aftershock.interval")
	press_action("ultimate")
	await wait(Balance.get_float("shield.ult.hit_time") + interval * count + 0.3)
	check("Schildbeben + %d Nachbeben im Abstand von %.1f s" % [count, interval], moves.quakes == 1 + count and moves.quake_hits == 2 * (1 + count), "%d Beben, %d Treffer" % [moves.quakes, moves.quake_hits])
	await _wait_until(func() -> bool: return not _sword.is_weapon_away(), 3.0)


# --- Kettenmesser ---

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
	var throw := Balance.get_float("knife.throw.damage")
	var side := throw * Balance.get_float("transforms.knife_fan.side_damage_factor")
	check("Mittleres Messer: %.0f Schaden" % throw, is_equal_approx(100.0 - _hp_of(center), throw), "%.1f" % (100.0 - _hp_of(center)))
	check("Seiten-Messer treffen links und rechts (%.1f Schaden)" % side, is_equal_approx(100.0 - _hp_of(left), side) and is_equal_approx(100.0 - _hp_of(right), side) and moves.fan_hits == 2, "%.1f / %.1f" % [100.0 - _hp_of(left), 100.0 - _hp_of(right)])


func _check_chain_reaction() -> void:
	print("--- Chain Reaction ---")
	await _reset_scene("kette", ["knife_chain"])
	var moves := _sword.get_moves() as KnifeMoves
	var targets: Array[int] = [_spawn_at(4.0, 0.0), _spawn_at(7.0, 0.5), _spawn_at(11.0, 3.0)]
	for id in targets:
		_weaken(id, 90.0) # 10 HP übrig: ein Kettenzug tötet
	await _press_thrust()
	await wait(0.2)
	await _wait_until(func() -> bool: return not moves.is_pulling(), 4.0)
	var dead := 0
	for id in targets:
		if _manager.index_of_id(id) < 0:
			dead += 1
	check("Kill mit dem Kettenzug: Kette springt weiter (3 Kills, 2 Sprünge)", dead == 3 and moves.pull_kills == 3 and moves.chain_jumps == 2, "%d tot, %d Sprünge" % [dead, moves.chain_jumps])
	check("Danach ist der Kettenzug sofort wieder bereit", _cooldowns.is_ready("rmb"), "%.1f s" % _cooldowns.time_left("rmb"))


func _check_endless() -> void:
	print("--- Endloser Reigen ---")
	await _reset_scene("kette", ["knife_endless"])
	var moves := _sword.get_moves() as KnifeMoves
	var front: Array[int] = [_spawn_at(5.0, 0.0), _spawn_at(8.0, 1.0)]
	var extra: Array[int] = [_spawn_at(-4.0, 1.0), _spawn_at(-3.0, -5.0)] # hinter dem Gladiator: nicht markiert
	var far := _spawn_at(-Balance.get_float("transforms.knife_endless.radius") - 6.0, 0.0)
	press_action("ultimate")
	await _settle()
	await _wait_until(func() -> bool: return _sword.get_state() == Sword.State.READY, 5.0)
	var dead := 0
	for id in front + extra:
		dead += 1 if _manager.index_of_id(id) < 0 else 0
	check("Jeder Kill markiert den nächsten Gegner: auch die 2 hinter dem Gladiator sterben", dead == 4 and moves.dance_kills == 4, "%d tot" % dead)
	check("Weiter weg als %.0f m: bleibt heil" % Balance.get_float("transforms.knife_endless.radius"), is_equal_approx(_hp_of(far), 100.0))


# --- Die 7 letzten M6-Karten (2026-12-24) ---

func _check_blood_trail() -> void:
	print("--- Blutspur ---")
	var trail := _sword.get_trail()
	await _reset_scene("schwert", [])
	await _press_thrust()
	await wait(0.5)
	check("Ohne Karte: keine Spur", trail.get_count() == 0)
	await _reset_scene("schwert", ["sword_bloodtrail"])
	var start := _player.global_position
	var walker := _spawn_at(3.0, 0.0) # steht auf der Bahn, der Stoß schiebt ihn zur Seite
	await _press_thrust()
	await _wait_until(func() -> bool: return not _player.is_dashing(), 2.0)
	check("Stoß hinterlässt eine Spur über die ganze Strecke", trail.get_count() == 1 and trail._trails[0]["a"].distance_to(trail._trails[0]["b"]) > Balance.get_float("sword.thrust.distance") - 0.6, "%d, %.1f m" % [trail.get_count(), trail._trails[0]["a"].distance_to(trail._trails[0]["b"])])
	_manager.clear()
	var forward := _flat_forward()
	var on_trail := _manager.spawn(EnemyManager.Type.SHIELD, start + Vector3(forward.x, 0.0, forward.y) * 3.0, true)
	var side := Vector3(-forward.y, 0.0, forward.x)
	var beside := _manager.spawn(EnemyManager.Type.SHIELD, start + Vector3(forward.x, 0.0, forward.y) * 3.0 + side * 2.5, true)
	var hp := Balance.get_float("enemies.shield.hp")
	var duration := Balance.get_float("transforms.sword_bloodtrail.duration")
	var tick := Balance.get_float("transforms.sword_bloodtrail.tick")
	var damage := Balance.get_float("transforms.sword_bloodtrail.damage")
	# Zweite Spur an derselben Stelle: Darf den Schaden nicht verdoppeln.
	trail.begin(start)
	trail.extend_to(_player.global_position)
	await wait(duration + 0.4)
	var ticks := roundi((hp - _hp_of(on_trail)) / damage)
	check("Wer auf der Spur steht: alle %.1f s %.0f Schaden, %.0f s lang (2 Spuren übereinander zählen einfach)" % [tick, damage, duration], absi(ticks - roundi(duration / tick)) <= 1 and is_equal_approx(hp - _hp_of(on_trail), ticks * damage), "%.0f Schaden, %d Takte" % [hp - _hp_of(on_trail), ticks])
	check("Daneben (2,5 m): kein Schaden", is_equal_approx(_hp_of(beside), hp))
	check("Danach ist die Spur weg", trail.get_count() == 0)
	_cards.pick("thrust_damage")
	check("Karte Thrust Damage macht auch die Spur stärker", is_equal_approx(trail.tick_damage(), damage * (1.0 + _cards.bonus("thrust_damage"))), "%.1f" % trail.tick_damage())
	check("(Gegner auf der Bahn bekam den Stoß)", walker >= 0 and _sword.thrust_hits > 0)


func _check_shockwave() -> void:
	print("--- Schockwelle ---")
	await _reset_scene("schild", ["shield_shockwave"])
	var moves := _sword.get_moves() as ShieldMoves
	var distance := Balance.get_float("shield.charge.distance")
	var radius := Balance.get_float("transforms.shield_shockwave.radius")
	var near := _spawn_at(distance, radius - 1.2) # neben dem Endpunkt, nicht auf der Bahn
	var far := _spawn_at(distance, radius + 2.5)
	var rammed := _spawn_at(distance - 1.5, 0.3) # vom Ansturm getroffen: bleibt so lange betäubt wie vorher
	var near_before := _manager.get_positions()[_manager.index_of_id(near)]
	var far_before := _manager.get_positions()[_manager.index_of_id(far)]
	await _press_thrust()
	await _wait_until(func() -> bool: return moves.shockwaves > 0, 2.0)
	var near_index := _manager.index_of_id(near)
	check("Am Ende des Ansturms: eine Schockwelle, Gegner im Umkreis %.0f m betäubt" % radius, moves.shockwaves == 1 and _manager.is_stunned(near_index) and not _manager.is_stunned(_manager.index_of_id(far)), "%d Wellen, %d Treffer" % [moves.shockwaves, moves.shockwave_hits])
	var stun_left: float = _manager._attack_timers[_manager.index_of_id(rammed)]
	check("Wer schon vom Ansturm betäubt ist, bleibt länger betäubt als die Welle (%.1f s)" % Balance.get_float("transforms.shield_shockwave.stun"), stun_left > Balance.get_float("transforms.shield_shockwave.stun") + 0.1, "noch %.2f s" % stun_left)
	await wait(0.6)
	var pushed := _manager.get_positions()[_manager.index_of_id(near)].distance_to(near_before)
	var push := Balance.get_float("transforms.shield_shockwave.push")
	check("Er fliegt ca. %.1f m weg, ohne Schaden" % push, absf(pushed - push) < 0.4 and is_equal_approx(_hp_of(near), 100.0), "%.2f m, %.0f HP" % [pushed, _hp_of(near)])
	check("Weiter weg passiert nichts", _manager.get_positions()[_manager.index_of_id(far)].distance_to(far_before) < 0.05)
	# Zusammen mit Bulldozer: beides wirkt.
	await _reset_scene("schild", ["shield_shockwave", "shield_bulldozer"])
	var flung := moves.flung
	var waves := moves.shockwaves
	var carried := _spawn_at(3.0, 0.0)
	await _press_thrust()
	await _wait_until(func() -> bool: return moves.shockwaves > waves, 2.0)
	check("Zusammen mit Bulldozer: Gegner fliegt weg und bleibt %.0f s betäubt" % Balance.get_float("transforms.shield_bulldozer.end_stun"), moves.flung == flung + 1 and _manager._attack_timers[_manager.index_of_id(carried)] > Balance.get_float("transforms.shield_bulldozer.end_stun") - 0.1)
	await _wait_ready()


func _check_strangle() -> void:
	print("--- Würgekette ---")
	await _reset_scene("kette", ["knife_strangle"])
	var moves := _sword.get_moves() as KnifeMoves
	var duration := Balance.get_float("transforms.knife_strangle.duration")
	var tough := _spawn_at(6.0, 0.0, EnemyManager.Type.SHIELD)
	await _press_thrust()
	await _wait_until(func() -> bool: return moves.binds > 0, 2.0)
	check("Ziel überlebt den Kettenzug: gefesselt, Kettenringe sichtbar", moves.binds == 1 and _manager.is_stunned(_manager.index_of_id(tough)) and moves.is_bound(tough))
	await wait(duration - 0.3)
	check("Nach %.1f s noch gefesselt" % (duration - 0.3), _manager.is_stunned(_manager.index_of_id(tough)) and moves.is_bound(tough))
	await wait(0.6)
	check("Nach %.1f s wieder frei" % duration, not _manager.is_stunned(_manager.index_of_id(tough)) and not moves.is_bound(tough))
	await _reset_scene("kette", ["knife_strangle"])
	var weak := _spawn_at(6.0, 0.0)
	_weaken(weak, 90.0)
	var binds := moves.binds
	await _press_thrust()
	await wait(0.5)
	check("Stirbt das Ziel, gibt es nichts zu fesseln", _manager.index_of_id(weak) < 0 and moves.binds == binds)


func _check_blood_frenzy() -> void:
	print("--- Blutrausch ---")
	await _reset_scene("schwert", ["blood_frenzy", "blood_frenzy", "blood_frenzy"])
	var rage: Rage = _player.rage
	var per_kill := _cards.bonus("blood_frenzy")
	var cap := Balance.get_float("transforms.blood_frenzy.max_extra")
	_kill(_spawn_at(5.0, 0.0))
	check("Kill ohne Rage: nichts passiert", rage.state == Rage.State.READY and is_zero_approx(rage.extended))
	_start_rage()
	var before := rage.time_left
	_kill(_spawn_at(5.0, 0.0))
	check("Kill im Rage: +%.2f s (Stufe 3)" % per_kill, is_equal_approx(rage.time_left - before, per_kill), "%.2f s" % (rage.time_left - before))
	var bar: Dictionary = _main.get_node("HUD/StatusBars").get_rage_state()
	check("Rage-Leiste läuft nicht über den Rand", float(bar["fill"]) <= 1.0, "%.2f" % bar["fill"])
	before = rage.time_left - rage.extended
	for k in 30:
		_kill(_spawn_at(5.0, 0.0))
	check("Viele Kills: höchstens +%.0f s pro Rage" % cap, is_equal_approx(rage.extended, cap) and is_equal_approx(rage.time_left - before, cap), "+%.2f s" % rage.extended)
	rage.reset()


func _check_counter_art() -> void:
	print("--- Konterkunst ---")
	var hp := Balance.get_float("enemies.shield.hp")
	var damage := Balance.get_float("sword.counter.damage")
	for with_card: bool in [false, true]:
		await _reset_scene("schwert", ["counter_art"] if with_card else [])
		var stabbed := _spawn_at(1.2, 0.0, EnemyManager.Type.SHIELD)
		var beside := _spawn_at(0.3, 1.6, EnemyManager.Type.SHIELD)
		var far := _spawn_at(0.0, 4.5, EnemyManager.Type.SHIELD)
		_manager.stun(_manager.index_of_id(stabbed), 2.0, Vector2(_player.global_position.x, _player.global_position.z))
		await _settle()
		_sword._counter_left = Balance.get_float("parry.counter_window")
		await _click()
		await wait(0.4)
		if not with_card:
			check("Ohne Karte trifft der Konter nur sein Ziel", is_equal_approx(hp - _hp_of(stabbed), damage) and is_equal_approx(_hp_of(beside), hp), "%.0f / %.0f" % [hp - _hp_of(stabbed), hp - _hp_of(beside)])
			continue
		var wave := damage * Balance.get_float("transforms.counter_art.damage_factor")
		check("Mit Karte: Ziel einmal %.0f Schaden, Gegner daneben %.0f" % [damage, wave], is_equal_approx(hp - _hp_of(stabbed), damage) and is_equal_approx(hp - _hp_of(beside), wave) and _sword.counter_wave_hits == 1, "%.0f / %.0f" % [hp - _hp_of(stabbed), hp - _hp_of(beside)])
		check("Weiter weg (4,5 m): kein Schaden", is_equal_approx(_hp_of(far), hp))


func _check_retribution() -> void:
	print("--- Vergeltung ---")
	await _reset_scene("schwert", [])
	var from := Vector2(_player.global_position.x, _player.global_position.z) + _flat_forward()
	_cooldowns.start("rmb", 2.5)
	_sword._parry_left = 0.2
	_sword.try_parry(from)
	check("Ohne Karte ändert eine Parade die Abklingzeit nicht", is_equal_approx(_cooldowns.time_left("rmb"), 2.5), "%.2f s" % _cooldowns.time_left("rmb"))
	await _reset_scene("schwert", ["retribution"])
	var cut := _cards.bonus("retribution")
	_cooldowns.start("rmb", 2.5)
	_sword._parry_left = 0.2
	_sword.try_parry(from)
	check("Abgewehrter Schlag: Rechtsklick %.0f s schneller bereit" % cut, is_equal_approx(_cooldowns.time_left("rmb"), 2.5 - cut), "%.2f s" % _cooldowns.time_left("rmb"))
	_sword.try_parry(from)
	_sword.try_parry(from)
	check("Mehrere Schläge in einer Parade zählen einzeln, nie unter 0", _cooldowns.is_ready("rmb"), "%.2f s" % _cooldowns.time_left("rmb"))
	await wait(0.2)


func _check_crowd_favorite() -> void:
	print("--- Liebling der Massen ---")
	await _reset_scene("schwert", [])
	var favor: Favor = _player.favor
	favor.enabled = true
	favor.value = 50.0
	favor.add(10.0)
	check("Ohne Karte: +10 Gunst sind +10", is_equal_approx(favor.value, 60.0), "%.1f" % favor.value)
	_cards.pick("crowd_favorite")
	favor.value = 50.0
	favor.add(10.0)
	check("Mit Karte: +%.0f %%" % (_cards.bonus("crowd_favorite") * 100.0), is_equal_approx(favor.value, 50.0 + 10.0 * (1.0 + _cards.bonus("crowd_favorite"))), "%.1f" % favor.value)
	favor.value = 50.0
	_kill(_spawn_at(5.0, 0.0))
	var expected := (Balance.get_float("favor.gain_hit") + Balance.get_float("favor.gain_kill")) * (1.0 + _cards.bonus("crowd_favorite"))
	check("Gilt auch für einen echten Kill (Treffer + Kill = %.0f)" % expected, is_equal_approx(favor.value - 50.0, expected), "%.2f" % (favor.value - 50.0))
	favor.enabled = false
	favor.reset()


func _check_cooldown_cards() -> void:
	print("--- Abklingzeit-Karten für den Rechtsklick ---")
	for weapon: String in ["schild", "kette"]:
		var card: String = Sword.WEAPONS[weapon]["rmb_cooldown_card"]
		await _reset_scene(weapon, [])
		var base := _sword.rmb_cooldown()
		while not _cards.is_maxed(card):
			_cards.pick(card)
		check("%s: Karte \"%s\" voll ausgebaut = keine Abklingzeit (vorher %.1f s)" % [Texts.t("weapon_" + weapon), _cards.get_title(card), base], base > 0.0 and is_zero_approx(_sword.rmb_cooldown()), "%.2f s" % _sword.rmb_cooldown())


func _check_kill_color() -> void:
	print("--- HP-Leiste: tot mit einem Kettenzug ---")
	await _reset_scene("kette", [])
	var full := Balance.get_float("knife.pull.damage")
	var healthy := _spawn_at(8.0, 0.0)
	var weak := _spawn_at(8.0, 2.0)
	var armored := _spawn_at(8.0, -2.0)
	_weaken(weak, 100.0 - (full - 5.0)) # bleibt mit 5 HP weniger als ein Zug
	# Mit Segen armor zählen seine HP so, als hätte er 1,25 Züge (ohne Karte zu viel, mit Karte nicht).
	_weaken(armored, 100.0 - full * 1.25 * Balance.get_float("mage_spells.armor.damage_taken_factor"))
	_manager.apply_buff(_manager.index_of_id(armored), EnemyManager.Buff.ARMOR)
	await _settle()
	check("Unverletzter Gegner ohne Markierung: keine Leiste", not _manager._bars[_manager.index_of_id(healthy)].visible)
	check("Kill-Schwelle = Kettenzug (%.0f)" % full, is_equal_approx(_manager.kill_threshold, full), "%.1f" % _manager.kill_threshold)
	check("Gegner mit %.0f HP: andere Farbe" % (full - 5.0), _marked(weak))
	check("Gesunder Gegner und Gegner mit Segen armor: rot", not _marked(healthy) and not _marked(armored))
	_cards.pick("chain_damage") # +50 %: jetzt reicht es auch durch den Segen
	await _settle()
	check("Karte Chain Damage hebt die Schwelle (Segen armor jetzt auch)", _marked(armored), "%.1f" % _manager.kill_threshold)
	check("Ein Zug tötet jetzt auch einen unverletzten Rekruten: grüne Leiste ohne Vortreffer", _marked(healthy) and _manager._bars[_manager.index_of_id(healthy)].visible)
	_player.equip("schwert")
	await _settle()
	check("Mit dem Schwert keine Kill-Farbe (unverletzter Gegner: Leiste wieder weg)", _manager.kill_threshold == 0.0 and not _marked(weak) and not _manager._bars[_manager.index_of_id(healthy)].visible)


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
	var full := Balance.get_float("knife.pull.damage")
	for k in 5:
		var id := _spawn_at(6.0 + k * 0.8, -3.0 + k * 1.5)
		_weaken(id, 100.0 - full + 15.0 if k % 2 == 0 else 20.0) # abwechselnd "tot mit einem Zug" und rot
	var mage := _spawn_at(11.0, 1.0, EnemyManager.Type.MAGE)
	_manager.apply_ward(_manager.index_of_id(mage))
	_spawn_at(13.0, -3.0, EnemyManager.Type.MAGE)
	await wait(0.4)
	await save_screenshot(SHOT_PREFIX + "m6_killfarbe_schutzschild.png")
	await _reset_scene("schwert", ["sword_vortex"])
	_rig.set_pitch(-0.15)
	for k in 6:
		_spawn_at(4.0 + (k % 3) * 1.5, -4.0 + k * 1.6)
	press_action("ultimate")
	await wait(0.9)
	await save_screenshot(SHOT_PREFIX + "m6_vortex.png")
	await _wait_ready()
	await _screenshots_new_cards()


func _screenshots_new_cards() -> void:
	# Blutspur: nach dem Stoß umdrehen, die Gegner stehen auf der Spur.
	await _reset_scene("schwert", ["sword_bloodtrail"])
	for k in 5:
		_spawn_at(1.5 + k * 1.2, -0.4 + 0.8 * (k % 2))
	await _press_thrust()
	await _wait_until(func() -> bool: return not _player.is_dashing(), 2.0)
	var yaw := _rig.get_yaw()
	_rig.set_yaw(yaw + PI)
	_rig.set_pitch(-0.3)
	await wait(0.3)
	await save_screenshot(SHOT_PREFIX_NEW + "karte_blutspur.png")
	_rig.set_yaw(yaw)
	# Schockwelle: Ring am Ende des Ansturms, die Gegner fliegen weg.
	await _reset_scene("schild", ["shield_shockwave"])
	_rig.set_pitch(-0.3)
	for k in 8:
		_spawn_at(11.0 + (k % 3), -3.5 + k)
	await _press_thrust()
	var moves := _sword.get_moves() as ShieldMoves
	await _wait_until(func() -> bool: return moves.shockwaves > 0, 2.0)
	await wait(0.2)
	await save_screenshot(SHOT_PREFIX_NEW + "karte_schockwelle.png")
	# Würgekette: Schildträger mit Kettenringen.
	await _reset_scene("kette", ["knife_strangle"])
	_rig.set_pitch(-0.1)
	_spawn_at(6.0, 0.0, EnemyManager.Type.SHIELD)
	await _press_thrust()
	await wait(0.2)
	_player.global_position -= _rig.get_view_forward() * 2.0 # etwas zurück, damit man ihn ganz sieht
	await wait(0.2)
	await save_screenshot(SHOT_PREFIX_NEW + "karte_wuergekette.png")
	# Kartenwahl mit den neuen Karten.
	await _reset_scene("schwert", [])
	var screen := _main.get_node("LevelUpScreen")
	for id: String in ["blood_frenzy", "counter_art", "sword_bloodtrail"]:
		check("Kartentext %s" % id, not _cards.get_description(id).is_empty(), _cards.get_description(id))
	_player.experience.force_level_up()
	await frames(3)
	screen._choices = PackedStringArray(["blood_frenzy", "counter_art", "sword_leap"]) # sword_leap hat den längsten Text
	for k in 3:
		screen._fill_card(screen._buttons[k], k, screen._choices[k])
	await wait(0.5)
	await save_screenshot(SHOT_PREFIX_NEW + "karten_neu.png")
	screen.choose(0)
	await frames(2)


# --- Hilfen ---

func _reset_scene(weapon: String, card_ids: Array) -> void:
	_manager.clear()
	_player.equip(weapon)
	_player.reset_for_run()
	_manager.frozen = true
	_rig.set_pitch(0.0)
	for id: String in card_ids:
		_cards.pick(id)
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


func _kill(id: int) -> void:
	_hit_from_player(id, 10000.0)


## Leben unter die Schwelle drücken und Rage auslösen (wie Taste E).
func _start_rage() -> void:
	var health: Health = _player.health
	health.invulnerable = false
	health.take_damage(health.maximum * 0.85)
	health.invulnerable = true
	_player.rage.activate()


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


## Ein Klick als Eingabe-Ereignis (wie die echte Maus). Input.action_press() aus einem Skript meldet
## "gerade gedrückt" erst einen Takt später, das zählte sonst als zweiter, gemerkter Klick.
func _click() -> void:
	press_action("attack")
	await _settle()


func _press_thrust() -> void:
	press_action("thrust")
	await _settle()


func _wait_ready() -> void:
	await _wait_until(func() -> bool: return _sword.get_state() == Sword.State.READY and not _sword.is_weapon_away(), 6.0)


func _wait_until(condition: Callable, timeout: float) -> void:
	var end := Time.get_ticks_msec() + int(timeout * 1000.0)
	while not condition.call() and Time.get_ticks_msec() < end:
		await get_tree().physics_frame
