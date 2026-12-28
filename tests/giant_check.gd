extends "res://tests/check_base.gd"
## Check für den Endgegner (Riese): kommt nach der letzten Welle, drei Angriffe, Parade betäubt ihn,
## alle Waffen treffen ihn, Schieben und Betäuben wirkt nicht, Wut unter der Hälfte, Sieg.
## Seit 2026-12-28 dazu: Haltungs-Leiste, Zusammenbruch, Gnadenstoß, zurückgeworfene Felsen, goldene
## Bodenwelle, Sprung (Fabi: "Stance-Meter, das man brechen muss", mehr Gefahr).

var _main: Node
var _manager: EnemyManager
var _player: Player
var _boss: BossFight
var _brain: GiantBrain
var _won := 0
var _events := {}


func _ready() -> void:
	print("Check Riese")
	_main = load_main(false)
	_manager = _main.get_node("EnemyManager")
	_player = _main.get_node("Player")
	_boss = _main.get_node("BossFight")
	_boss.enabled = true
	_boss.won.connect(func() -> void: _won += 1)
	_manager.boss_event.connect(func(kind: String, _pos: Vector3) -> void: _events[kind] = int(_events.get(kind, 0)) + 1)
	await frames(3)
	# Die letzte Welle ist geschafft: Der Riese kommt aus seinem Tor.
	_main.get_node("WaveSpawner").all_waves_cleared.emit()
	check("Nach der letzten Welle beginnt der Endkampf", _boss.phase == BossFight.Phase.WAITING and _manager.get_boss_index() < 0)
	_boss._left = 0.1
	await wait(0.4)
	_brain = _manager._giant
	check("Riese ist da, volle Lebensleiste", _manager.get_boss_index() >= 0 and _manager.get_boss_info()["health"] == 1.0)
	_boss.phase = BossFight.Phase.NONE # keine Rekruten in diesem Teil
	var start_z := _manager.get_positions()[_index()].y
	await wait(2.0)
	check("Er läuft aus dem Tor in die Arena", _manager.get_positions()[_index()].y > start_z + 2.0, "%.1f m" % (_manager.get_positions()[_index()].y - start_z))
	await _until(func() -> bool: return _brain.act == GiantBrain.Act.WALK, 6.0)
	check("Danach brüllt er und greift an", int(_events.get("roar", 0)) == 1 and int(_events.get("step", 0)) >= 2, str(_events))

	await _check_swing()
	await _check_stomp()
	await _check_rock()
	await _check_rock_back()
	await _check_wave()
	await _check_leap()
	await _check_body()
	await _check_stance()
	await _check_death()
	finish("Riese")


func _check_swing() -> void:
	var health := _player.health
	health.reset()
	await _attack(GiantBrain.Act.SWING, 4.2)
	await wait(Balance.get_float("parry.late_grace") + 0.05) # Kulanz der Parade
	check("Keulenschwung trifft", is_equal_approx(health.maximum - health.current, _v("swing.damage")), "%.0f Schaden" % (health.maximum - health.current))
	# Parieren kurz vor dem Einschlag
	health.reset()
	await _begin(GiantBrain.Act.SWING, 4.2)
	await _until(func() -> bool: return _brain.act == GiantBrain.Act.SWING and _brain._time < 0.1, 3.0)
	press_action("parry")
	await wait(0.35)
	check("Parade: kein Schaden, Riese betäubt", health.current == health.maximum and _manager.is_stunned(_index()))
	var before: float = _manager.get_boss_info()["health"]
	_place(3.6)
	await wait(0.1)
	press_action("attack")
	await wait(0.5)
	check("Konter trifft den Riesen", _manager.get_boss_info()["health"] < before and _player.sword.counters == 1, "%.1f %%" % (100.0 * (before - _manager.get_boss_info()["health"])))
	await _until(func() -> bool: return not _manager.is_stunned(_index()), 4.0)


func _check_stomp() -> void:
	var health := _player.health
	health.reset()
	await _begin(GiantBrain.Act.STOMP, 3.5)
	await _until(func() -> bool: return _brain.act == GiantBrain.Act.STOMP and _brain._time < 0.1, 4.0)
	press_action("parry")
	await wait(0.4)
	check("Stampfer trifft, Parade hilft nicht", is_equal_approx(health.maximum - health.current, _v("stomp.damage")), "%.0f Schaden" % (health.maximum - health.current))
	health.reset()
	await _attack(GiantBrain.Act.STOMP, 6.5)
	check("Außerhalb des roten Kreises passiert nichts", health.current == health.maximum)


func _check_rock() -> void:
	var health := _player.health
	health.reset()
	var hits := int(_events.get("rock_hit", 0))
	await _attack(GiantBrain.Act.THROW, 11.0)
	await _until(func() -> bool: return int(_events.get("rock_hit", 0)) > hits, 3.0)
	await frames(2)
	check("Felswurf trifft, wer stehen bleibt", is_equal_approx(health.maximum - health.current, _v("rock.damage")), "%.0f Schaden" % (health.maximum - health.current))
	health.reset()
	hits = int(_events.get("rock_hit", 0))
	await _attack(GiantBrain.Act.THROW, 11.0)
	_player.global_position.x += 4.0
	await _until(func() -> bool: return int(_events.get("rock_hit", 0)) > hits, 3.0)
	await frames(2)
	check("Wer aus dem Kreis läuft, wird nicht getroffen", health.current == health.maximum)


func _check_rock_back() -> void:
	var health := _player.health
	health.reset()
	var before: float = _manager.get_boss_info()["health"]
	var stance := _brain.stance
	await _begin(GiantBrain.Act.THROW, 11.0)
	await _until(func() -> bool: return _brain.act == GiantBrain.Act.THROW, 2.0)
	_place(11.0)
	await _until(func() -> bool: return not _brain._rocks.is_empty() and _brain._rocks[0]["length"] - _brain._rocks[0]["time"] < 0.2, 5.0)
	press_action("parry")
	await wait(0.9)
	check("Felsen parieren: kein Schaden, er fliegt zurück und trifft ihn", _brain.rocks_returned >= 1 and health.current == health.maximum and _manager.get_boss_info()["health"] < before, "%.1f %% Leben, Haltung %.0f → %.0f" % [100.0 * (before - _manager.get_boss_info()["health"]), stance, _brain.stance])
	check("Das kostet ihn viel Haltung", _brain.stance >= stance + _v("stance.rock") * 0.7)
	await _calm()


func _check_wave() -> void:
	var health := _player.health
	health.reset()
	await _attack(GiantBrain.Act.WAVE, 8.0)
	await _until(func() -> bool: return health.current < health.maximum, 2.5)
	check("Goldene Bodenwelle trifft, wer stehen bleibt", is_equal_approx(health.maximum - health.current, _v("wave.damage")), "%.0f Schaden" % (health.maximum - health.current))
	await _calm()
	health.reset()
	await _attack(GiantBrain.Act.WAVE, 8.0)
	await _until(func() -> bool: return _brain._rings.is_empty() or _brain.incoming_time(Vector2(_player.global_position.x, _player.global_position.z)) < 0.12, 3.0)
	press_action("parry")
	await wait(0.6)
	check("Parade: Die Welle läuft vorbei", health.current == health.maximum and _brain.ring_hits >= 1, "%.0f Schaden" % (health.maximum - health.current))
	await _calm()


func _check_leap() -> void:
	var health := _player.health
	health.reset()
	await _attack(GiantBrain.Act.LEAP, 12.0)
	await wait(Balance.get_float("parry.late_grace") + 0.05)
	check("Sprung: Er landet auf dem, der weit weg stehen bleibt", _brain.leaps >= 1 and health.current < health.maximum and _manager.get_positions()[_index()].distance_to(Vector2(_player.global_position.x, _player.global_position.z)) < 5.0, "%.0f Schaden" % (health.maximum - health.current))
	await _calm()


## Haltung brechen, Gnadenstoß.
func _check_stance() -> void:
	_player.health.invulnerable = true
	await _calm()
	_brain.stance = 0.0
	var before: float = _manager.get_boss_info()["health"]
	_manager.hit(PackedInt32Array([_index()]), 100.0, 0.0, PackedVector2Array([Vector2.ZERO]))
	var normal: float = before - _manager.get_boss_info()["health"]
	check("Solange er steht, prallt viel ab (%.0f %% Schaden)" % (_v("stance.armor") * 100.0), is_equal_approx(normal * _v("hp"), 100.0 * _v("stance.armor")), "%.0f von 100" % (normal * _v("hp")))
	_manager.shake_boss(_brain.get_stance_max() - _brain.stance + 1.0)
	await frames(3)
	var info := _manager.get_boss_info()
	check("Haltung voll: Er bricht zusammen", info["broken"] and info["execute"] and int(_events.get("break", 0)) == 1)
	before = info["health"]
	_manager.hit(PackedInt32Array([_index()]), 100.0, 0.0, PackedVector2Array([Vector2.ZERO]))
	check("Auf den Knien nimmt er mehr Schaden als sonst", (before - _manager.get_boss_info()["health"]) * _v("hp") > 100.0, "%.0f von 100" % ((before - _manager.get_boss_info()["health"]) * _v("hp")))
	_place(4.0)
	await frames(3)
	before = _manager.get_boss_info()["health"]
	press_action("attack")
	await wait(1.0)
	var taken: float = before - _manager.get_boss_info()["health"]
	check("Linksklick: Gnadenstoß kostet ihn mindestens %.0f %% seines Lebens" % (_v("execute.share") * 100.0), _player.sword.executions == 1 and taken >= _v("execute.share"), "%.0f %%" % (100.0 * taken))
	await _until(func() -> bool: return not _brain.broken, 6.0)
	check("Danach steht er wieder auf, die nächste Haltung ist größer", not _brain.broken and _brain.stance < 10.0 and _brain.get_stance_max() > _v("stance.max"), "%.0f" % _brain.get_stance_max())


## Ruhe zwischen zwei Prüfungen: nichts fliegt mehr, er geht nur.
func _calm() -> void:
	_brain.forced = GiantBrain.Act.SWING
	await _until(func() -> bool: return _brain.act == GiantBrain.Act.WALK, 6.0)
	_brain._wait = 9.0
	await _until(func() -> bool: return _brain._rocks.is_empty() and _brain._rings.is_empty(), 4.0)


func _check_body() -> void:
	_player.health.invulnerable = true
	_brain.forced = GiantBrain.Act.THROW # steht meistens
	_place(3.4)
	await frames(2)
	var center := Vector2(_player.global_position.x, _player.global_position.z)
	var forward := (_manager.get_positions()[_index()] - center).normalized()
	check("Schwert-Bogen erreicht ihn auch auf 3,4 m", _manager.find_in_arc(center, forward, 2.6, 120.0).has(_index()))
	var pos := _manager.get_positions()[_index()]
	_manager.stun(_index(), 2.0, center)
	_manager.hit(PackedInt32Array([_index()]), 10.0, 5.0, PackedVector2Array([center]))
	_manager.carry(_index(), pos + Vector2(5.0, 0.0))
	check("Betäuben, Schieben und Mitschleifen prallen ab", not _manager.is_stunned(_index()) and _manager.get_positions()[_index()].distance_to(pos) < 0.2)
	# Der Spieler kann nicht durch ihn hindurchlaufen.
	_place(2.6)
	await frames(2)
	_player.start_dash(Vector3(forward.x, 0.0, forward.y), 6.0, 30.0)
	await wait(0.4)
	var after := Vector2(_player.global_position.x, _player.global_position.z).distance_to(_manager.get_positions()[_index()])
	check("Der Spieler läuft gegen ihn, nicht durch ihn", after > 1.2, "%.2f m Abstand" % after)
	# Rekruten im Stampfer fliegen weg.
	var spot := _manager.get_positions()[_index()] + Vector2(2.4, 0.0)
	_manager.spawn(EnemyManager.Type.RECRUIT, Vector3(spot.x, 0.0, spot.y))
	await _attack(GiantBrain.Act.STOMP, 7.0)
	var recruit := _manager._types.find(EnemyManager.Type.RECRUIT)
	check("Sein Stampfer wirft auch die eigenen Leute um", recruit >= 0 and _manager.is_stunned(recruit))


func _check_death() -> void:
	_brain.forced = -1
	Settings.extras = true # der Siegesbildschirm kommt erst nach ein paar Sekunden
	_manager.hit(PackedInt32Array([_index()]), (_manager.get_boss_info()["health"] * _v("hp") - _v("hp") * 0.45) / _v("stance.armor"), 0.0, PackedVector2Array([Vector2.ZERO]))
	await _until(func() -> bool: return _brain.enraged, 5.0)
	# Der Schlag war so groß, dass auch die Haltung bricht. Hier geht es nur um die Wut.
	if _brain.broken:
		_brain._time = 0.0
		await _until(func() -> bool: return not _brain.broken and _brain.act == GiantBrain.Act.WALK, 6.0)
	check("Unter der Hälfte wird er wütend", _brain.enraged and int(_events.get("enrage", 0)) == 1)
	await _attack(GiantBrain.Act.THROW, 11.0)
	check("Wütend wirft er drei Felsen", _brain._rocks.size() == 3)
	_boss.phase = BossFight.Phase.FIGHTING
	_boss._add_left = 0.0
	await wait(0.2)
	check("Rekruten laufen im Endkampf nach", _manager.get_count() >= 2, "%d Gegner" % _manager.get_count())
	_manager.hit(PackedInt32Array([_index()]), 99999.0, 0.0, PackedVector2Array([Vector2(_player.global_position.x, _player.global_position.z)]))
	await wait(0.3)
	check("Riese tot: gewonnen, alle anderen geben auf", _won == 1 and _manager.get_count() == 0 and _boss.phase == BossFight.Phase.OVER)
	await wait(1.6)
	check("Er kracht zu Boden und bleibt liegen", int(_events.get("fall", 0)) == 1)
	_main.start_run()
	await frames(3)
	check("Neuer Run räumt alles auf", _manager.get_count() == 0 and not _boss.is_fighting() and _manager.get_boss_info().is_empty())


func _begin(act: GiantBrain.Act, distance: float) -> void:
	_brain.forced = act
	await _until(func() -> bool: return _brain.act == GiantBrain.Act.WALK, 5.0)
	_place(distance)
	_brain._wait = 0.05


## Lässt den Riesen genau diesen Angriff machen, der Spieler steht "distance" Meter vor ihm.
func _attack(act: GiantBrain.Act, distance: float) -> void:
	await _begin(act, distance)
	await _until(func() -> bool: return _brain.act == act, 2.0)
	_place(distance)
	await _until(func() -> bool: return _brain.act == act + 1, 4.0)
	_brain.forced = GiantBrain.Act.SWING
	_brain._wait = 9.0
	await frames(2)


func _place(distance: float) -> void:
	var pos := _manager.get_positions()[_index()]
	var out := -pos.normalized() if pos.length() > 1.0 else Vector2(0.0, 1.0)
	var spot := pos + out * distance
	_player.global_position = Vector3(spot.x, 0.0, spot.y)
	_player.velocity = Vector3.ZERO
	_player.camera_rig.set_yaw(atan2(out.x, out.y))


func _index() -> int:
	return _manager.get_boss_index()


func _until(condition: Callable, seconds: float) -> void:
	var left := seconds
	while left > 0.0 and not condition.call():
		await get_tree().physics_frame
		left -= 1.0 / Engine.physics_ticks_per_second


func _v(key: String) -> float:
	return Balance.get_float("giant." + key)
