extends "res://tests/check_base.gd"
## Check zum Ausbau nach dem zweiten Playtest (Fabi 2026-12-28): Tornado mit Karten, Sichelwelle,
## Echo, Bloodrush, Schwung, Schockring und Geisterschilde des Schilds, explodierende Leichen, Blitze,
## Heilung pro Kill, Fähigkeiten-Leiste, Alarm der Schützen und Speerkämpfer, sofortige Parade beim
## Hineinrennen. Aufteilen: -- teil1 (Tornado, Leiste) oder -- teil2 (Waffen, Karten, Alarm).

var _main: Node
var _player: Player
var _manager: EnemyManager
var _sword: Sword
var _cards: Upgrades
var _tornado: Tornado


func _ready() -> void:
	var args := OS.get_cmdline_user_args()
	print("=== Sturm-Check: Tornado, neue Karten, Alarm ===")
	_main = load_main(false, true)
	_player = _main.get_node("Player")
	_manager = _main.get_node("EnemyManager")
	_sword = _player.sword
	_cards = _player.upgrades
	_tornado = _sword.tornado
	await wait(0.3)
	if not args.has("teil2"):
		await _check_tornado()
		await _check_tornado_cards()
		await _check_bar()
	if not args.has("teil1"):
		await _check_sword()
		await _check_shield()
		await _check_kill_cards()
		await _check_alarm()
		await _check_run_in()
	finish("STURM-CHECK")


# --- Tornado ---

func _check_tornado() -> void:
	print("--- Tornado ---")
	await _reset("schwert")
	var near: Array[int] = []
	for k in 12:
		near.append(_spawn(6.0 + (k % 3) * 1.6, (k % 6 - 2.5) * 1.8))
	var outside := _spawn(9.0, 14.0)
	await _ticks(3)
	_look_down(8.0)
	var hits := _manager.get_count()
	press_action("tornado")
	await _ticks(3)
	check("Taste %s wirft den Tornado, die Abklingzeit läuft" % Tornado.key_name(), _tornado.active and not _player.cooldowns.is_ready("tornado"), "%.0f s" % _player.cooldowns.time_left("tornado"))
	press_action("attack")
	await _ticks(3)
	check("Man kann dabei weiterschlagen", _sword.get_state() != Sword.State.READY and _tornado.active)
	await wait(0.7)
	var high := 0.0
	for id in near:
		high = maxf(high, _manager.get_figure_position(_index(id)).y)
	var stunned := near.filter(func(id: int) -> bool: return _index(id) >= 0 and _manager.is_stunned(_index(id))).size()
	check("Alle im Umkreis sind gefangen und bleiben am Boden (Fabi: \"nicht in die Luft ziehen\")", stunned == 12 and high < 0.3 and not near.any(func(id: int) -> bool: return _manager.is_lifted(_index(id))), "%d von 12 gefangen, höchster %.2f m" % [stunned, high])
	await _until(func() -> bool: return not _tornado.active, 4.0)
	var spread := 0.0
	for id in near:
		spread = maxf(spread, _manager.get_positions()[_index(id)].distance_to(_tornado.pos))
	check("Am Ende stehen alle auf einem Haufen", spread < 3.4, "höchstens %.1f m von der Mitte (vorher bis 6 m)" % spread)
	check("Der Wirbel macht keinen Schaden (nur ranziehen)", near.slice(1).all(func(id: int) -> bool: return _hp(id) == 100.0 or _hp(id) == 100.0 - _sword.lmb_damage()), "%.0f HP" % _hp(near[1]))
	check("Danach sind sie noch kurz betäubt (Zeit für den Schlag)", _manager.is_stunned(_index(near[3])))
	check("Wer zu weit weg steht, bleibt stehen", _hp(outside) == 100.0 and not _manager.is_stunned(_index(outside)))
	press_action("tornado")
	await wait(0.6)
	check("Während der Abklingzeit geht kein zweiter", _tornado.casts == 1 and hits > 0)
	# Genau dorthin, wo man hinzielt, auch wenn eine Säule im Weg steht (Fabi 2026-12-29: "hat sich nicht bewegt").
	await _reset("schwert")
	var pillar: Dictionary = Balance.get_array("arena.pillars")[0]
	var column := Vector3(pillar["x"], 0.0, pillar["z"])
	var way := column.normalized()
	_player.global_position = column - way * 5.0
	_player.camera_rig.set_yaw(atan2(-way.x, -way.z))
	_look_down(9.5)
	await _ticks(2)
	var aimed := _sword.get_leap_target(Balance.get_float("tornado.range"))
	press_action("tornado")
	await wait(0.7)
	check("Fliegt über eine Säule hinweg genau zum Punkt unter dem Fadenkreuz", _tornado.active and _tornado.pos.distance_to(_tornado.get_goal()) < 0.1 and _tornado.pos.distance_to(Vector2(aimed.x, aimed.z)) < 1.2 and _tornado.pos.distance_to(Vector2(column.x, column.z)) > 3.0, "%s, gezielt %s" % [_tornado.pos, aimed])
	# Mitten in Ansturm und Zauber.
	await _reset("schwert")
	_manager.frozen = false
	var spear := _spawn(10.0, 0.0, EnemyManager.Type.SPEAR)
	await _until(func() -> bool: return _manager.get_spear_info(_index(spear))["state"] == EnemyManager.AttackState.CHARGE_WINDUP, 4.0)
	_look_down(9.0)
	press_action("tornado")
	await wait(0.6)
	check("Bricht den Ansturm eines Speerkämpfers ab", _manager.is_stunned(_index(spear)))


func _check_tornado_cards() -> void:
	print("--- Tornado-Karten ---")
	await _reset("schwert", ["tornado_radius", "tornado_cooldown"])
	check("Wide Tornado +%.0f m, Storm Caller −%.0f %%" % [_cards.bonus("tornado_radius"), _cards.bonus("tornado_cooldown") * 100.0], is_equal_approx(_tornado.radius(), Balance.get_float("tornado.radius") + 1.0) and is_equal_approx(_tornado.cooldown(), Balance.get_float("tornado.cooldown") * 0.85), "%.1f m, %.1f s" % [_tornado.radius(), _tornado.cooldown()])
	await _reset("schwert", ["tornado_prey", "tornado_slip"])
	var held := _spawn(7.0, 0.5)
	var free := _spawn(-9.0, 0.0)
	await _ticks(3)
	_look_down(7.0)
	_player.cooldowns.start("rmb", 5.0)
	press_action("tornado")
	await wait(1.0)
	check("Slipstream: Rechtsklick ist sofort wieder bereit", _player.cooldowns.is_ready("rmb"))
	_manager.hit(PackedInt32Array([_index(held), _index(free)]), 20.0, 0.0, PackedVector2Array([Vector2.ZERO]))
	var more := 1.0 + Balance.get_float("transforms.tornado_prey.boost")
	check("Easy Prey: Gefangene nehmen ×%.1f Schaden, andere nicht" % more, is_equal_approx(_hp(held), 100.0 - 20.0 * more) and is_equal_approx(_hp(free), 80.0), "%.0f und %.0f HP" % [_hp(held), _hp(free)])
	await _until(func() -> bool: return not _tornado.active, 4.0)
	await wait(Balance.get_float("tornado.hold") + 0.3)
	var before := _hp(held)
	_manager.hit(PackedInt32Array([_index(held)]), 10.0, 0.0, PackedVector2Array([Vector2.ZERO]))
	check("Danach wieder normaler Schaden", is_equal_approx(before - _hp(held), 10.0), "%.0f" % (before - _hp(held)))


func _check_bar() -> void:
	print("--- Fähigkeiten-Leiste ---")
	await _reset("schwert")
	var bar: AbilityBar = _main.get_node("HUD/AbilityBar")
	var keys: Array = AbilityBar.SLOTS.map(func(slot: String) -> String: return bar.get_slot(slot)["key"])
	check("Vier Felder mit den richtigen Tasten, alle bereit", keys == ["RMB", "F", "Q", "E"] and AbilityBar.SLOTS.all(func(slot: String) -> bool: return bar.get_slot(slot)["ready"]), str(keys))
	check("Ohne Gegner kein Hinweis", bar.get_prompt().is_empty())
	for k in 12:
		_spawn(3.0 + k % 3, (k % 4 - 1.5) * 1.3)
	await wait(5.4)
	check("Q lange bereit und viele Gegner nah: großer Hinweis (in Fabis Runs wurde Q nie benutzt)", bar.get_prompt() == "ult", bar.get_prompt())
	press_action("ultimate")
	await wait(0.3)
	check("Benutzt: Hinweis weg, das Feld läuft ab", bar.get_prompt() != "ult" and not bar.get_slot("ult")["ready"] and bar.get_slot("ult")["seconds"] > 20.0, "%.0f s" % bar.get_slot("ult")["seconds"])
	await _until(func() -> bool: return _sword.get_state() == Sword.State.READY, 5.0)


# --- Waffen ---

func _check_sword() -> void:
	print("--- Schwert ---")
	await _reset("schwert")
	var far := _spawn(7.0, 0.0)
	await _ticks(3)
	await _swing()
	check("Ohne Karte und Serie: keine Sichelwelle", _sword.crescents == 0 and _hp(far) == 100.0)
	Settings.extras = true
	for k in 3:
		await _swing()
	await wait(0.4)
	check("Der dritte Schwung der Serie schickt eine Sichelwelle durch die Menge", _sword.crescents == 1 and _hp(far) < 100.0, "%d Wellen, %.0f HP auf 7 m" % [_sword.crescents, _hp(far)])
	Settings.extras = false
	await _reset("schwert", ["sword_crescent"])
	far = _spawn(7.0, 0.0)
	await _ticks(3)
	var before := _sword.crescents
	await _swing()
	await wait(0.4)
	check("Crescent Moon: jeder Schwung", _sword.crescents == before + 1 and _hp(far) < 100.0, "%.0f HP" % _hp(far))
	await _reset("schwert", ["sword_echo"])
	var close := _spawn(2.0, 0.0)
	await _ticks(3)
	await _swing()
	await wait(0.3)
	var expected := 100.0 - _sword.lmb_damage() * (1.0 + Balance.get_float("transforms.sword_echo.damage_factor"))
	check("Echo Blade: zweiter Treffer kurz danach", is_equal_approx(_hp(close), expected), "%.1f HP" % _hp(close))
	# Schwung: Treffer machen schneller, eine Pause setzt zurück.
	await _reset("schwert")
	Settings.extras = true
	_spawn(2.0, 0.0, EnemyManager.Type.SHIELD)
	await _ticks(3)
	for k in 3:
		await _swing()
	var fast := _sword.momentum_factor()
	_manager.clear()
	await wait(Balance.get_float("sword.combo_reset") + 0.7)
	await _swing()
	check("Momentum: Treffer ohne Pause machen das Schwert schneller, danach von vorne", fast > 1.09 and _sword.momentum_factor() < fast, "×%.2f → ×%.2f" % [fast, _sword.momentum_factor()])
	Settings.extras = false
	for with_card: bool in [false, true]:
		await _reset("schwert", ["sword_rush"] if with_card else [])
		for k in 4:
			_manager._healths[_index(_spawn(2.0 + k, 0.0))] = 5.0
		await _ticks(3)
		press_action("thrust")
		await wait(0.7)
		check("Bloodrush: Stoß durch die Menge ist sofort wieder bereit" if with_card else "Ohne Bloodrush klingt der Stoß normal ab", _player.cooldowns.is_ready("rmb") == with_card)


func _check_shield() -> void:
	print("--- Schild ---")
	await _reset("schild", ["shield_burst"])
	var reach := Balance.get_float("shield.throw.range")
	var beside := _spawn(reach, 2.4)
	var off := _spawn(reach * 0.5, 3.5)
	await _ticks(3)
	_player.camera_rig.set_pitch(0.0)
	var moves: ShieldMoves = _sword._moves
	press_action("attack")
	await wait(1.5)
	check("Shatterpoint: Schockring am weitesten Punkt trifft auch, wer daneben steht", moves.bursts == 1 and _hp(beside) < 100.0 and _hp(off) == 100.0, "%.0f HP neben dem Ziel" % _hp(beside))
	await _reset("schild", ["shield_twin"])
	var angle := deg_to_rad(Balance.get_float("transforms.shield_twin.angle_deg"))
	var left := _spawn(cos(angle) * 7.0, -sin(angle) * 7.0)
	var right := _spawn(cos(angle) * 7.0, sin(angle) * 7.0)
	await _ticks(3)
	press_action("attack")
	await wait(1.4)
	check("Twin Shields: Geisterschilde treffen links und rechts", _hp(left) < 100.0 and _hp(right) < 100.0, "%.0f / %.0f HP" % [_hp(left), _hp(right)])


func _check_kill_cards() -> void:
	print("--- Karten bei Kills ---")
	var powers := _player.kill_powers
	await _reset("schwert", ["corpse_blast", "corpse_blast", "corpse_blast"])
	_cards._by_id["corpse_blast"]["per_level"] = 1.0 # für den Test immer
	for k in 10:
		var id := _spawn(4.0, k * 1.2 - 5.0)
		_manager._healths[_index(id)] = 30.0
	await _ticks(3)
	_kill_first()
	await wait(0.5)
	check("Volatile Corpses: Kettenreaktion durch die ganze Reihe", _manager.get_count() == 0 and powers.blasts >= 10, "%d übrig, %d Explosionen" % [_manager.get_count(), powers.blasts])
	_cards._by_id["corpse_blast"]["per_level"] = 0.12
	await _reset("schwert", ["jupiter"])
	var needed := powers.kills_per_bolt()
	var target := _spawn(5.0, 0.0, EnemyManager.Type.SHIELD)
	for k in needed:
		_spawn(8.0, k * 1.2 - 7.0)
	for k in needed:
		var index := _manager._types.find(EnemyManager.Type.RECRUIT)
		_manager.hit(PackedInt32Array([index]), 1000.0, 0.0, PackedVector2Array([Vector2.ZERO]))
	await wait(0.2)
	check("Wrath of Jupiter: nach %d Kills schlägt ein Blitz ein" % needed, powers.bolts == 1 and _hp(target) < Balance.get_float("enemies.shield.hp"), "%.0f HP" % _hp(target))
	_cards.pick("jupiter")
	check("Nächste Stufe: weniger Kills pro Blitz", powers.kills_per_bolt() == needed - 3, "%d" % powers.kills_per_bolt())
	await _reset("schwert", ["blood_harvest", "blood_harvest"])
	_player.health.current = 50.0
	_spawn(4.0, 0.0)
	_kill_first()
	check("Blood Harvest: ein Kill heilt", is_equal_approx(_player.health.current, 50.0 + _cards.bonus("blood_harvest")), "%.1f HP" % _player.health.current)


# --- Alarm und Parade ---

func _check_alarm() -> void:
	print("--- Alarm ---")
	var threats: Control = _main.get_node("HUD/ThreatIndicator")
	for type: int in [EnemyManager.Type.ARCHER, EnemyManager.Type.SPEAR]:
		await _reset("schwert")
		_manager.frozen = false
		var rang := [0]
		var ring := func(_pos: Vector3) -> void: rang[0] += 1
		var alarm: Signal = _manager.archer_ready if type == EnemyManager.Type.ARCHER else _manager.spear_charging
		alarm.connect(ring)
		_spawn(12.0, 0.0, type)
		await _until(func() -> bool: return rang[0] > 0, 6.0)
		await _ticks(1)
		check("%s: Alarmton und Ausrufezeichen über dem Kopf" % ("Bogenschütze" if type == EnemyManager.Type.ARCHER else "Speerkämpfer"), rang[0] == 1 and threats.get_alarm_marks().size() == 1)
		alarm.disconnect(ring)


## Fabi: "dass man in die Gegner reinrennen kann und direkt parryen kann".
func _check_run_in() -> void:
	print("--- Hineinrennen und parieren ---")
	await _reset("schwert")
	_player.health.invulnerable = false
	_manager.frozen = false
	for k in 5:
		_spawn(9.0, (k - 2) * 1.0)
	Input.action_press("move_forward")
	var glowed := -1.0
	var time := 0.0
	while time < 4.0 and glowed < 0.0:
		await get_tree().physics_frame
		time += 1.0 / 60.0
		if _manager._flashing.count(1) > 0:
			glowed = time
	var gap := INF
	for pos in _manager.get_positions():
		gap = minf(gap, pos.distance_to(Vector2(_player.global_position.x, _player.global_position.z)))
	check("Sie leuchten schon, bevor man bei ihnen ankommt", glowed > 0.0 and gap > 1.0, "nach %.2f s, noch %.1f m weg" % [glowed, gap])
	var parries := _sword.parries
	var tick := Engine.get_physics_frames()
	press_action("parry")
	while _sword.parries == parries and Engine.get_physics_frames() - tick < 30:
		await get_tree().physics_frame
	Input.action_release("move_forward")
	var delay := (Engine.get_physics_frames() - tick) / 60.0
	check("Leertaste beim Leuchten: Parade sofort", _sword.parries > parries and delay <= 0.07, "nach %.2f s" % delay)
	check("Kein Schaden", _player.health.current == _player.health.maximum)
	# Eine Spur zu früh: Er holt aus, leuchtet aber noch nicht.
	await _reset("schwert")
	_manager.frozen = false
	_spawn(1.6, 0.0)
	await _until(func() -> bool: return _manager._attack_states[0] == EnemyManager.AttackState.WINDUP, 2.0)
	parries = _sword.parries
	press_action("parry")
	var glow := -1
	var hit_at := -1
	for k in 30:
		await get_tree().physics_frame
		if glow < 0 and (_manager._flashing[0] == 1 or _sword.parries > parries):
			glow = k
		if hit_at < 0 and _sword.parries > parries:
			hit_at = k
	check("Etwas zu früh gedrückt: Die Parade zählt, sobald er aufleuchtet", hit_at >= 0 and hit_at - glow <= 3, "%d Takte nach dem Leuchten" % (hit_at - glow))
	_player.health.invulnerable = true


# --- Hilfen ---

func _reset(weapon: String, cards: Array = []) -> void:
	_manager.clear()
	_player.equip(weapon)
	_player.reset_for_run()
	_manager.frozen = true
	_player.camera_rig.set_pitch(0.0)
	_player.camera_rig.set_yaw(0.0)
	_player.global_position = Vector3(0.0, _player.global_position.y, 10.0)
	_tornado.casts = 0
	_player.kill_powers.blasts = 0
	_player.kill_powers.bolts = 0
	for id: String in cards:
		_cards.pick(id)
	await wait(0.4)


func _spawn(ahead: float, right: float, type: int = EnemyManager.Type.RECRUIT) -> int:
	var forward := _player.camera_rig.get_view_forward()
	var side := forward.cross(Vector3.UP).normalized()
	var pos := _player.global_position + forward * ahead + side * right
	return _manager.spawn(type, Vector3(pos.x, 0.0, pos.z), true)


func _look_down(distance: float) -> void:
	_player.camera_rig.set_pitch(-atan(1.65 / distance))


func _swing() -> void:
	press_action("attack")
	await _ticks(3)
	await _until(func() -> bool: return _sword.get_state() == Sword.State.READY, 2.0)


func _kill_first() -> void:
	_manager.hit(PackedInt32Array([0]), 1000.0, 0.0, PackedVector2Array([Vector2.ZERO]))


func _index(id: int) -> int:
	return _manager.index_of_id(id)


func _hp(id: int) -> float:
	return -1.0 if _index(id) < 0 else _manager.get_healths()[_index(id)]


func _ticks(count: int) -> void:
	for k in count:
		await get_tree().physics_frame


func _until(condition: Callable, seconds: float) -> void:
	var left := seconds
	while left > 0.0 and not condition.call():
		await get_tree().physics_frame
		left -= 1.0 / 60.0
