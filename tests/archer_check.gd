extends "res://tests/check_base.gd"
## Automatischer Check für die Bogenschützen (Fabi 2026-12-28, scripts/enemies/archers.gd):
##  - halten Abstand, zielen mit goldenem Blitz, der Pfeil trifft und macht Schaden
##  - Parade schickt den Pfeil zurück und tötet den Schützen (Ruf "RETURN TO SENDER")
##  - Ausweichen mit dem Rechtsklick lässt ihn vorbeifliegen
##  - Säule dazwischen oder Blick weg: kein Schuss. Treffer unterbricht das Zielen
##  - höchstens max_aiming zielen gleichzeitig
##
## Start: <Godot>_console.exe --headless --path . res://tests/archer_check.tscn

var _main: Node
var _manager: EnemyManager
var _archers: Archers
var _player: Player
var _sword: Sword
var _health: Health
var _rig: CameraRig


func _ready() -> void:
	_main = load_main(false)
	_manager = _main.get_node("EnemyManager")
	_archers = _manager.archers
	_player = _main.get_node("Player")
	_sword = _player.sword
	_health = _player.health
	_rig = _player.camera_rig
	await wait(0.3)
	await _check_shot()
	await _check_reflect()
	await _check_dodge()
	await _check_blocked()
	await _check_group()
	finish("ARCHER-CHECK")


func _check_shot() -> void:
	print("--- Zielen und Schuss ---")
	await _reset()
	var id := _spawn(12.0)
	check("Schütze zielt (Bogen hoch)", await _until(func() -> bool: return _state(id) == EnemyManager.AttackState.AIMING, 4.0))
	var start := Time.get_ticks_msec()
	var flashed := false
	while _archers.shots == 0 and Time.get_ticks_msec() - start < 3000:
		flashed = flashed or _manager.get_attack_info(_manager.index_of_id(id))["flashing"]
		await get_tree().physics_frame
	var aimed := (Time.get_ticks_msec() - start) / 1000.0
	var aim := Balance.get_float("enemies.archer.aim_time")
	check("Er zielt %.1f s und blitzt vorher golden" % aim, flashed and absf(aimed - aim) < 0.15, "%.2f s" % aimed)
	check("Der Pfeil ist unterwegs", _archers.get_arrows().size() == 1)
	var hit := await _until(func() -> bool: return _health.current < _health.maximum, 2.0)
	var damage := Balance.get_float("enemies.archer.damage")
	check("Ohne Reaktion: Treffer, %.0f Schaden" % damage, hit and is_equal_approx(_health.maximum - _health.current, damage), "%.0f HP" % _health.current)
	var distance := _manager.get_positions()[_manager.index_of_id(id)].distance_to(_flat())
	check("Er hält Abstand", distance > Balance.get_float("enemies.archer.keep_distance_min") - 1.0, "%.1f m" % distance)


func _check_reflect() -> void:
	print("--- Parade schickt den Pfeil zurück ---")
	await _reset()
	var id := _spawn(12.0)
	var between := _spawn(6.0, 0.0, EnemyManager.Type.RECRUIT)
	_manager.stun(_manager.index_of_id(between), 30.0, _flat())
	var before := _archers.reflected
	await _until(func() -> bool: return _arrow_close(5.0), 6.0)
	press_action("parry")
	check("Pfeil pariert", await _until(func() -> bool: return _archers.reflected == before + 1, 1.0))
	check("Kein Schaden, Konter bereit", is_equal_approx(_health.current, _health.maximum) and _sword.get_counter_time() > 0.0)
	check("Der Pfeil tötet den Schützen", await _until(func() -> bool: return _manager.index_of_id(id) < 0, 1.5))
	check("Wer dazwischen steht, wird mit durchbohrt", _manager.index_of_id(between) < 0)
	await wait(0.3)
	check("Der Pfeil ist danach weg", _archers._arrows.is_empty())
	# Zu spät gedrückt: Die Kulanz rettet auch hier.
	await _reset()
	_spawn(12.0)
	before = _archers.reflected
	await _until(func() -> bool: return _archers._arrows.size() > 0 and _archers._arrows[0]["late"] >= 0.0, 6.0)
	press_action("parry")
	await wait(0.2)
	check("Knapp zu spät gedrückt: trotzdem zurückgeschlagen", _archers.reflected == before + 1 and is_equal_approx(_health.current, _health.maximum))


func _check_dodge() -> void:
	print("--- Ausweichen mit dem Rechtsklick ---")
	await _reset()
	_spawn(12.0)
	await _until(func() -> bool: return _arrow_close(4.0), 6.0)
	press_action("thrust")
	await wait(0.7)
	check("Stoß durch den Pfeil: kein Schaden", is_equal_approx(_health.current, _health.maximum), "%.0f HP" % _health.current)
	print("--- Treffer unterbricht das Zielen ---")
	await _reset()
	var id := _spawn(12.0)
	await _until(func() -> bool: return _state(id) == EnemyManager.AttackState.AIMING, 4.0)
	var shots := _archers.shots
	_manager.hit(PackedInt32Array([_manager.index_of_id(id)]), 5.0, 0.0, PackedVector2Array([_flat()]))
	check("Getroffen: Er setzt ab", _state(id) != EnemyManager.AttackState.AIMING)
	await wait(Balance.get_float("enemies.archer.aim_time"))
	check("Der Schuss fällt aus", _archers.shots == shots)


func _check_blocked() -> void:
	print("--- Kein Schuss von hinten oder durch eine Säule ---")
	await _reset()
	var shots := _archers.shots
	_spawn(12.0, 180.0)
	await wait(4.0)
	check("Schütze im Rücken: schießt nicht", _archers.shots == shots, "%d Schüsse" % (_archers.shots - shots))
	var center := _manager._pillar_centers[0]
	var out := center.normalized()
	check("Säule in der Linie blockiert", _archers._blocked_at(center - out * 4.0, center + out * 4.0) > 0.0)
	check("Freie Bahn daneben", _archers._blocked_at(center - out * 4.0 + out.orthogonal() * 3.0, center + out * 4.0 + out.orthogonal() * 3.0) < 0.0)


func _check_group() -> void:
	print("--- Viele Schützen ---")
	await _reset()
	_health.invulnerable = true
	for k in 6:
		_spawn(12.0, -25.0 + k * 10.0)
	var most := 0
	var times: Array[float] = []
	var seen := _archers.shots
	var clock := 0.0
	while clock < 7.0:
		await get_tree().physics_frame
		clock += 1.0 / Engine.physics_ticks_per_second
		var aiming := 0
		for i in _manager.get_count():
			aiming += 1 if _manager._attack_states[i] == EnemyManager.AttackState.AIMING else 0
		most = maxi(most, aiming)
		while seen < _archers.shots:
			seen += 1
			times.append(clock)
	var closest := 99.0
	for k in range(1, times.size()):
		closest = minf(closest, times[k] - times[k - 1])
	_health.invulnerable = false
	check("6 Schützen: höchstens %d zielen gleichzeitig" % Balance.get_int("enemies.archer.max_aiming"), most == Balance.get_int("enemies.archer.max_aiming"), "%d" % most)
	check("Zwischen zwei Schüssen bleibt Zeit für eine Parade", times.size() >= 4 and closest > Balance.get_float("enemies.archer.shot_gap") - 0.05, "%d Schüsse, kleinster Abstand %.2f s" % [times.size(), closest])


# --- Hilfen ---

func _reset() -> void:
	_manager.clear()
	_player.reset_for_run()
	_health.reset()
	_manager.frozen = false
	_player.global_position = Vector3(0.0, _player.global_position.y, 6.0)
	_rig.set_yaw(0.0)
	_rig.set_pitch(0.0)
	await wait(0.4)


func _spawn(distance: float, angle_deg: float = 0.0, type: int = EnemyManager.Type.ARCHER) -> int:
	var forward := _rig.get_view_forward().rotated(Vector3.UP, deg_to_rad(angle_deg))
	return _manager.spawn(type, _player.global_position + forward * distance, true)


func _state(id: int) -> int:
	return _manager.get_attack_info(_manager.index_of_id(id))["state"]


func _flat() -> Vector2:
	return Vector2(_player.global_position.x, _player.global_position.z)


func _arrow_close(meters: float) -> bool:
	for arrow in _archers.get_arrows():
		if (arrow["pos"] as Vector2).distance_to(_flat()) < meters:
			return true
	return false


func _until(condition: Callable, timeout: float) -> bool:
	var end := Time.get_ticks_msec() + int(timeout * 1000.0)
	while Time.get_ticks_msec() < end:
		if condition.call():
			return true
		await get_tree().physics_frame
	return condition.call()
