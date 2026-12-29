extends "res://tests/check_base.gd"
## Check: Was das späte Spiel gefährlich macht (Fabi 2026-12-28, dritter Playtest).
##  teil1  Betäubungsschrei des Riesen: Kegel, lange betäubt, Meute stürzt sich drauf, Ausweichen,
##         Rage befreit, keine zweite lange Betäubung direkt danach, Schaden wächst im Endlos-Modus
##  teil2  Champion: standfest, Parade öffnet die Rüstung, Tornado hält ihn, Heilung und XP
##  teil3  Endlos-Modus: Themen der Stufen, Betäubung/Heilung/Level/Geschenke werden knapper
##
## Start: <Godot>_console.exe --headless --path . res://tests/elite_check.tscn -- teil1

var _main: Node
var _manager: EnemyManager
var _player: Player
var _health: Health
var _brain: GiantBrain


func _ready() -> void:
	Save.use_path("user://test_elite_%d.json" % OS.get_process_id())
	var args := OS.get_cmdline_user_args()
	_main = load_main(false, false, false, args.has("teil3"))
	_manager = _main.get_node("EnemyManager")
	_player = _main.get_node("Player")
	_health = _player.health
	await wait(0.3)
	if args.is_empty() or args.has("teil1"):
		await _check_shield_armor()
		await _check_bellow()
	if args.is_empty() or args.has("teil2"):
		await _check_champion()
	if args.has("teil3"):
		await _check_events()
	Save.wipe()
	finish("ELITE-CHECK")


# --- Schild-Panzerung ---

func _check_shield_armor() -> void:
	print("--- Mit dem Schild in der Hand tut jeder Treffer weniger weh ---")
	var hurt := {}
	for weapon: String in ["schwert", "schild"]:
		_player.equip(weapon)
		_health.current = _health.maximum
		_manager.player_hit.emit(20.0, EnemyManager.Type.RECRUIT, Vector3.ZERO)
		hurt[weapon] = _health.maximum - _health.current
	check("Schild: Treffer × %.1f" % Balance.get_float("shield.damage_taken"), is_equal_approx(hurt["schwert"], 20.0) and is_equal_approx(hurt["schild"], 20.0 * Balance.get_float("shield.damage_taken")), "%.0f statt %.0f" % [hurt["schild"], hurt["schwert"]])
	_player.equip("schwert")
	_health.current = _health.maximum
	await _ticks(2)


# --- Betäubungsschrei ---

func _check_bellow() -> void:
	print("--- Betäubungsschrei des Riesen ---")
	_manager.spawn(EnemyManager.Type.GIANT, Vector3(0.0, 0.0, -14.0), true)
	_brain = _manager._giant
	_brain.act = GiantBrain.Act.WALK
	await _begin(GiantBrain.Act.BELLOW, 7.0, 0.0)
	var cone := _brain._circle
	check("Vor dem Schrei wächst ein roter Kegel", cone.visible and is_equal_approx(cone.scale.x, _v("bellow.range")), "%.0f m, %.0f°" % [cone.scale.x, _v("bellow.arc_deg")])
	await _until(func() -> bool: return _brain.act == GiantBrain.Act.BELLOW_END, 4.0)
	await _ticks(2)
	check("Wer im Kegel steht, ist lange betäubt", _player.is_stunned() and _player.get_stun_left() > _v("bellow.stun") - 0.2, "%.1f s" % _player.get_stun_left())
	check("Er tut selbst nur wenig weh, die Meute ist die Gefahr", is_equal_approx(_health.maximum - _health.current, _v("bellow.damage")) and _manager.frenzy_left > 1.0, "%.0f Schaden, %.1f s Raserei" % [_health.maximum - _health.current, _manager.frenzy_left])
	await frames(2)
	check("Groß im Bild: STUNNED, mit Rage-Taste als Ausweg", _main.get_node("HUD/ImpactOverlay").get_shout().contains(Texts.t("callout_stunned")) and _main.get_node("HUD/ImpactOverlay").get_shout().contains("[" + Rage.key_name() + "]"), _main.get_node("HUD/ImpactOverlay").get_shout())
	press_action("rage")
	await _ticks(4)
	check("Rage reißt ihn aus der Betäubung", not _player.is_stunned() and _player.rage.is_active())
	_player.knock_back(Vector3.BACK, 0.1, 2.0)
	check("Direkt danach betäubt ihn nichts mehr lange", _player.get_stun_left() <= 0.2, "%.1f s" % _player.get_stun_left())
	await _reset()
	await _begin(GiantBrain.Act.BELLOW, 6.0, 0.0)
	await _until(func() -> bool: return _brain._time < _v("bellow.lock_time") - 0.05, 3.0)
	_place(6.0, 75.0)
	await _until(func() -> bool: return _brain.act == GiantBrain.Act.BELLOW_END, 2.0)
	await _ticks(2)
	check("Kurz vor dem Schrei zur Seite gelaufen: nichts passiert", _health.current == _health.maximum and not _player.is_stunned())
	await _reset()
	await _begin(GiantBrain.Act.BELLOW, 9.0, 0.0)
	await _until(func() -> bool: return _brain._time < 0.1, 3.0)
	press_action("thrust")
	await _until(func() -> bool: return _brain.act == GiantBrain.Act.BELLOW_END, 2.0)
	await _ticks(2)
	check("Mitten im Rechtsklick geht der Schrei durch ihn durch", _health.current == _health.maximum and not _player.is_stunned())
	await _reset()
	Settings.endless_damage = 2.0
	await _begin(GiantBrain.Act.STOMP, 3.0, 0.0)
	await _until(func() -> bool: return _brain.act == GiantBrain.Act.STOMP_END, 3.0)
	await _ticks(2)
	check("Im Endlos-Modus wächst sein Schaden mit, der Stampfer betäubt kurz", is_equal_approx(_health.maximum - _health.current, 2.0 * _v("power_share") * _v("stomp.damage")) and _player.is_stunned(), "%.0f Schaden, %.1f s" % [_health.maximum - _health.current, _player.get_stun_left()])
	Settings.endless_damage = 1.0
	_brain.forced = -1
	_brain._bellow_wait = -1.0
	_place(9.0, 0.0)
	await _until(func() -> bool: return _brain.act == GiantBrain.Act.WALK, 4.0)
	_brain._wait = 0.0
	_place(9.0, 0.0)
	check("Er wählt den Schrei auch von selbst", await _until(func() -> bool: return _brain.act == GiantBrain.Act.BELLOW, 3.0))
	_manager.clear()


func _begin(act: GiantBrain.Act, distance: float, side_deg: float) -> void:
	_brain.forced = act
	await _until(func() -> bool: return _brain.act == GiantBrain.Act.WALK, 5.0)
	_place(distance, side_deg)
	_brain._wait = 0.03
	await _until(func() -> bool: return _brain.act == act, 2.0)
	_place(distance, side_deg)
	await _ticks(3)


## Stellt den Spieler "distance" Meter vor den Riesen, um side_deg zur Seite versetzt.
func _place(distance: float, side_deg: float) -> void:
	var index := _manager.get_boss_index()
	var pos := _manager.get_positions()[index]
	var forward := Vector2(-sin(_brain._facing), -cos(_brain._facing))
	if side_deg == 0.0:
		forward = Vector2(0.0, 1.0)
		_brain._facing = PI
	var spot := pos + forward.rotated(deg_to_rad(side_deg)) * distance
	_player.global_position = Vector3(spot.x, 0.0, spot.y)
	_player.velocity = Vector3.ZERO
	_player.camera_rig.set_yaw(atan2(spot.x - pos.x, spot.y - pos.y))


func _reset() -> void:
	_player.stop_dash()
	_player.break_stun()
	_player._stun_guard = 0.0
	_player.rage.reset()
	_player.cooldowns.reset()
	_player.sword.reset()
	_manager.frenzy_left = 0.0
	if _brain != null:
		_brain.forced = GiantBrain.Act.SWING
		_brain._wait = 9.0
	await _ticks(4)
	_health.reset()


func _v(key: String) -> float:
	return Balance.get_float("giant." + key)


# --- Champion ---

func _check_champion() -> void:
	print("--- Champion ---")
	_brain = null
	await _reset()
	_player.global_position = Vector3.ZERO
	_player.camera_rig.set_yaw(0.0)
	var id := _manager.spawn(EnemyManager.Type.CHAMPION, Vector3(0.0, 0.0, -2.2), true)
	var figure := _manager._visuals[_at(id)]
	check("Er ist deutlich größer als die anderen", figure.scale.y > 1.25, "%.2f-fach, %.0f HP" % [figure.scale.y, _manager.get_healths()[_at(id)]])
	check("Er holt aus", await _until(func() -> bool: return _state(id) == EnemyManager.AttackState.WINDUP, 4.0))
	_manager.stun(_at(id), 1.0, Vector2.ZERO)
	_manager.hit(PackedInt32Array([_at(id)]), 50.0, 2.0, PackedVector2Array([Vector2.ZERO]))
	await _ticks(2)
	check("Treffer und Betäubung unterbrechen ihn dabei nicht", _state(id) == EnemyManager.AttackState.WINDUP)
	var hit := await _until(func() -> bool: return _health.current < _health.maximum, 3.0)
	check("Sein Schlag sitzt: %.0f Schaden" % _c("damage"), hit and is_equal_approx(_health.maximum - _health.current, _c("damage") * Settings.enemy_damage_factor()), "%.0f" % (_health.maximum - _health.current))
	_health.reset()
	await _until(func() -> bool: return _state(id) == EnemyManager.AttackState.IDLE or _state(id) == EnemyManager.AttackState.RECOVER, 3.0)
	_manager._poise.clear()
	_manager.stun(_at(id), 1.0, Vector2.ZERO)
	check("Sonst wankt er nur kurz", _manager.is_stunned(_at(id)) and _manager._attack_timers[_at(id)] < 0.5, "%.2f s statt 1 s" % _manager._attack_timers[_at(id)])
	await _until(func() -> bool: return not _manager.is_stunned(_at(id)), 2.0)
	_manager.stun(_at(id), 1.0, Vector2.ZERO)
	check("Danach ist er eine Weile standfest", not _manager.is_stunned(_at(id)))
	_player.global_position = Vector3.ZERO
	await _until(func() -> bool: return bool(_manager.get_attack_info(_at(id))["flashing"]) and _state(id) == EnemyManager.AttackState.WINDUP, 6.0)
	press_action("parry")
	check("Parade klappt", await _until(func() -> bool: return _manager.is_stunned(_at(id)), 1.5))
	check("Rüstung offen: lange betäubt und verwundbar", _manager._attack_timers[_at(id)] > 2.0 and is_equal_approx(_manager.get_exposure(_at(id)), _c("parry_exposure")), "%.1f s, Schaden × %.1f" % [_manager._attack_timers[_at(id)], _manager.get_exposure(_at(id))])
	_manager.clear()
	id = _manager.spawn(EnemyManager.Type.CHAMPION, Vector3(6.0, 0.0, -8.0), true)
	for k in 90:
		_manager.gather(Vector2(0.0, -8.0), 11.0, 0.2, 0.0, 1.5, 0.3)
		await get_tree().physics_frame
	check("Der Tornado zieht auch ihn", _manager.get_positions()[_at(id)].distance_to(Vector2(0.0, -8.0)) < 2.2 and _manager.is_stunned(_at(id)))
	_health.take_damage(40.0)
	var before := _health.current
	var orbs: Node = _main.get_node("XpOrbs")
	orbs.enabled = true
	_manager.hit(PackedInt32Array([_at(id)]), 5000.0, 0.0, PackedVector2Array([Vector2.ZERO]))
	await _ticks(3)
	check("Sein Tod heilt und bringt viel XP", _manager.get_count() == 0 and is_equal_approx(_health.current - before, _c("kill_heal")) and Balance.get_int("xp.per_enemy.champion") >= 10, "+%.0f HP, %d XP" % [_health.current - before, Balance.get_int("xp.per_enemy.champion")])


func _c(key: String) -> float:
	return Balance.get_float("enemies.champion." + key)


func _at(id: int) -> int:
	return _manager.index_of_id(id)


func _state(id: int) -> int:
	return _manager._attack_states[_at(id)] if _at(id) >= 0 else -1


# --- Endlos-Modus ---

func _check_events() -> void:
	print("--- Themen der Stufen ---")
	var endless: EndlessMode = _main.endless
	_health.invulnerable = true
	_main.start_endless()
	_player.experience.pending = 0
	get_tree().paused = false
	check("Vor Stufe %d gibt es kein Thema" % Balance.get_int("endless.events_from"), endless.event.is_empty() and Settings.spear_limit == 1 and Settings.healing == 1.0)
	var seen := {}
	var last := ""
	var twice := false
	endless.surge = Balance.get_int("endless.events_from") - 1
	for k in 40:
		endless.surge = 6
		endless._pick_event()
		seen[endless.event] = true
		twice = twice or endless.event == last
		last = endless.event
	check("Alle Themen kommen vor, nie zweimal dasselbe hintereinander", seen.size() == EndlessMode.EVENTS.size() and not twice, str(seen.keys()))
	await _start_surge(endless, "champions")
	var champions := _manager.get_count(EnemyManager.Type.CHAMPION)
	var banner: Dictionary = _main.get_node("HUD/WaveDisplay").get_state()
	check("Champions: Sie kommen sofort, das Banner sagt es", champions >= 3 and String(banner["banner"]).contains(Texts.t("event_champions")), "%d Champions, \"%s\"" % [champions, String(banner["banner"]).replace("\n", " / ")])
	await _start_surge(endless, "arrows")
	var archers := 0
	for k in 400:
		archers += 1 if endless._pick_type() == EnemyManager.Type.ARCHER else 0
	check("Pfeilregen: viel mehr Bogenschützen", archers > 40, "%d von 400" % archers)
	await _start_surge(endless, "spears")
	check("Speersturm: mehrere stürmen gleichzeitig", Settings.spear_limit == 4)
	await _start_surge(endless, "shields")
	var shields := 0
	for k in 400:
		shields += 1 if endless._pick_type() == EnemyManager.Type.SHIELD else 0
	check("Schildwall: jeder zweite hat einen Schild", shields > 140, "%d von 400" % shields)
	var damage := Settings.endless_damage
	var heal := Settings.healing
	await _start_surge(endless, "blood")
	check("Blutmond: schneller, härter, weniger Heilung", is_equal_approx(Settings.endless_damage, damage * Balance.get_float("endless.events.blood.damage")) and Settings.healing < heal * 0.6, "Schaden × %.2f, Heilung × %.2f" % [Settings.endless_damage, Settings.healing])
	print("--- Es wird jede Stufe knapper ---")
	endless.surge = 13
	endless._next_surge()
	check("Späte Stufen: Betäubungen wirken kürzer, der Kampf heilt weniger", Settings.stun_time < 0.6 and Settings.healing < 0.65, "Betäubung × %.2f, Heilung × %.2f" % [Settings.stun_time, Settings.healing])
	var harder := pow(1.0 + Balance.get_float("endless.toughness_per_surge"), 14 - Balance.get_int("endless.toughness_from"))
	check("Schlussphase: halten viel mehr aus, kaum noch wegzustoßen", endless.nightmare() == 7 and Settings.toughness > harder * 3.0 and is_equal_approx(Settings.grit, Balance.get_float("endless.nightmare_grit")), "Alptraum %d, Zähigkeit × %.1f statt × %.1f" % [endless.nightmare(), Settings.toughness, harder])
	var level := _player.experience.level
	check("Jedes Level kostet mehr als das davor", _player.experience.needed_for(level + 20) > _player.experience.needed_for(level) * 3.0, "%.0f, 20 Level später %.0f XP" % [_player.experience.needed_for(level), _player.experience.needed_for(level + 20)])
	var demand := _player.favor.demand()
	_player.favor.rewards += 5
	check("Jedes Geschenk macht das nächste teurer", _player.favor.demand() > demand * 1.5, "× %.2f nach fünf" % (_player.favor.demand() / demand))
	Settings.mode = "arena"
	_main.start_run()
	await _ticks(3)
	check("Ein normaler Run beginnt danach ohne diese Regeln", Settings.stun_time == 1.0 and Settings.healing == 1.0 and Settings.level_growth == 1.0 and Settings.spear_limit == 1 and _player.experience.growth_from == 1)


func _start_surge(endless: EndlessMode, event: String) -> void:
	_manager.clear()
	endless.surge = 6
	endless.forced_event = event
	endless._next_surge()
	endless.time = endless.surge * Balance.get_float("endless.surge_time") - 20.0
	await frames(3)


# --- Hilfen ---

func _until(done: Callable, seconds: float) -> bool:
	for k in int(seconds * Engine.physics_ticks_per_second):
		if done.call():
			return true
		await get_tree().physics_frame
	return done.call()


func _ticks(count: int) -> void:
	for k in count:
		await get_tree().physics_frame
