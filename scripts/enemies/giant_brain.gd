class_name GiantBrain
extends RefCounted
## Verhalten des Riesen (KONZEPT §3 "Endgegner"). Der Riese steht wie jeder Gegner in den Listen des
## EnemyManager (darum wirken alle Waffen auf ihn), aber Laufen und Angriffe entscheidet dieses Skript:
##   Keulenschwung: golden, weiter Bogen vor ihm, parierbar. Später zwei oder drei hintereinander.
##   Stampfer: roter Kreis um ihn, ausweichen. Schleudert alles weg, auch die eigenen Leute.
##   Felswurf: goldener Kreis am Boden, wenn man auf Abstand bleibt. Parade = der Fels fliegt zurück!
##   Bodenwelle: Er schmettert die Keule in den Sand, ein goldener Ring läuft durch die ganze Arena.
##   Riesensprung: Wer zu weit wegläuft, dem springt er hinterher (roter Kreis, wegdashen).
##   Betäubungsschrei (BELLOW, Fabi 2026-12-28, dritter Playtest: "Wenn der Boss einen stunt, dann ist es
##   almost always GG"): Er holt tief Luft, ein roter Kegel wächst vor ihm. Wer beim Schrei darin steht,
##   ist lange betäubt, und die ganze Meute stürzt sich auf ihn (EnemyManager.frenzy_left). Zur Seite aus
##   dem Kegel laufen, hinter ihn, oder im richtigen Moment dashen. Rage (E) reißt einen wieder heraus.
## Im Endlos-Modus wächst sein Schaden mit jeder Stufe (power()), und jeder weitere Riese ist wilder (fury).
## Unter der Hälfte seines Lebens wird er wütend: schneller, kürzere Pausen, drei Felsen auf einmal.
##
## Haltung (Fabi 2026-12-28: "Ein Stance-Meter, das man brechen muss"): Solange er steht, schluckt seine
## Haut den größten Teil des Schadens (armor). Jede Parade, jeder zurückgeworfene Fels, jeder Konter und
## jeder Treffer füllt die goldene Leiste (add_stance). Ist sie voll, bricht er zusammen (BROKEN): Er kniet
## ein paar Sekunden, nimmt viel mehr Schaden, und ein Linksklick aus der Nähe ist der Gnadenstoß
## (execute: ein großes Stück seines Lebens auf einmal). Danach steht er wütender auf, und die nächste
## Leiste ist etwas länger. Zahlen in balance.json unter "giant".

enum Act { ENTER, ROAR, WALK, SWING, SWING_END, STOMP, STOMP_END, THROW, THROW_END, WAVE, WAVE_END, LEAP, LEAP_END, BELLOW, BELLOW_END }

var act := Act.ENTER
var enraged := false
## Für Tests: wie oft jeder Angriff angekommen ist oder ins Leere ging.
var swings := 0
var stomps := 0
var throws := 0
var leaps := 0
var ring_hits := 0
var bellows := 0
var bellow_hits := 0
## Der wievielte Riese im Endlos-Modus ist das (0 = der erste)? Ab dem zweiten schlägt er Kombos.
var fury := 0
var rocks_returned := 0
var executions := 0
## Haltung: 0 = steht fest, get_stance_max() = bricht zusammen.
var stance := 0.0
var broken := false
## So oft ist er schon zusammengebrochen (macht ihn gefährlicher).
var breaks := 0
## Für Tests: dieser Angriff kommt immer (-1 = er entscheidet selbst).
var forced := -1

var _manager: EnemyManager
var _time := 0.0
var _length := 1.0
var _wait := 0.0
var _last := Act.WALK
var _same := 0
var _facing := 0.0
var _step_side := 0
var _throw_target := Vector2.ZERO
var _rocks: Array[Dictionary] = [] # {"mesh", "circle", "from", "to", "time", "length"}, "back" = fliegt zurück
var _rings: Array[Dictionary] = [] # Bodenwellen: {"center", "front", "hit"}
var _combo_left := 0 # so viele Schwünge folgen noch
var _side := 1.0 # Seite, von der die Keule kommt
var _leap_from := Vector2.ZERO
var _leap_to := Vector2.ZERO
var _stance_wait := 0.0 # so lange sinkt die Haltungs-Leiste noch nicht
var _executed := false
var _executing := false
var _kneel := 0.0 # 1 = kniet
var _bellow_wait := 0.0 # bis zum nächsten Betäubungsschrei
var _far_time := 0.0 # so lange ist der Spieler schon zu weit weg
var _pending: Array[Array] = [] # Schaden, der erst am Ende des Takts zählt: [Schaden, Herkunft]
var _circle: MeshInstance3D
var _arc: MeshInstance3D
var _circle_material: ShaderMaterial


func _init(manager: EnemyManager) -> void:
	_manager = manager
	_circle_material = ShaderMaterial.new()
	_circle_material.shader = preload("res://shaders/telegraph.gdshader")
	_circle_material.render_priority = 5
	_circle = _make_mark(Color(1.0, 0.13, 0.06))
	_arc = _make_mark(Color(1.0, 0.72, 0.12))


## Der Riese betritt die Arena.
func begin(index: int) -> void:
	enraged = false
	_last = Act.WALK
	_same = 0
	_wait = 0.0
	stance = 0.0
	broken = false
	breaks = 0
	_executed = false
	_combo_left = 0
	_far_time = 0.0
	_bellow_wait = _v("bellow.first_wait")
	_pending.clear()
	_facing = _manager._facings[index]
	_start(Act.ENTER, _v("enter_time"))


## Kampf vorbei (tot oder neuer Run): Warnflächen und Felsen weg.
func end() -> void:
	_circle.visible = false
	_arc.visible = false
	for rock in _rocks:
		rock["mesh"].queue_free()
		rock["circle"].queue_free()
	_rocks.clear()
	_rings.clear()
	_pending.clear()
	broken = false
	stance = 0.0


## Roter bzw. goldener Pfeil am Bildrand: {} = gerade keine Gefahr.
func get_threat(index: int) -> Dictionary:
	if act != Act.STOMP and act != Act.THROW and act != Act.WAVE and act != Act.LEAP and act != Act.BELLOW:
		return {}
	var pos := _manager._positions[index]
	return {"position": Vector3(pos.x, 2.5, pos.y), "parryable": act == Act.THROW or act == Act.WAVE, "time_left": _time}


# --- Haltung ---

func get_stance_max() -> float:
	return _v("stance.max") * (1.0 + _v("stance.growth") * breaks)


## So viel von einem Treffer kommt an: Im Stehen schluckt seine Haut das meiste, am Boden tut alles mehr weh.
## Jeder Treffer rüttelt an der Haltung.
func take(damage: float) -> float:
	if _executing:
		return damage
	if broken:
		return damage * _v("stance.broken_factor")
	add_stance(damage * _v("stance.per_damage"))
	return damage * _v("stance.armor")


func add_stance(amount: float) -> void:
	if broken or act == Act.ENTER or amount <= 0.0:
		return
	stance = minf(get_stance_max(), stance + amount)
	_stance_wait = _v("stance.hold")
	# Zusammenbrechen erst in update(): Mitten in einer Treffer-Rechnung ändert sich hier nichts.


func can_execute() -> bool:
	return broken and not _executed


## Gnadenstoß: ein großes Stück seines Lebens auf einmal, an der dicken Haut vorbei.
func execute(i: int, extra: float) -> void:
	if not can_execute():
		return
	_executed = true
	executions += 1
	var pos := _manager._positions[i]
	var from := Vector2(_manager.player.global_position.x, _manager.player.global_position.z)
	_manager.boss_event.emit("execute", _ground(pos))
	_manager._attack_timers[i] = minf(_manager._attack_timers[i], _v("execute.down_time"))
	_executing = true
	_manager.hit(PackedInt32Array([i]), _v("execute.share") * _v("hp") + extra, 0.0, PackedVector2Array([from]))
	_executing = false


func _break(i: int) -> void:
	broken = true
	_executed = false
	breaks += 1
	_combo_left = 0
	_circle.visible = false
	_arc.visible = false
	_manager._set_flash(i, false)
	_manager._attack_states[i] = EnemyManager.AttackState.STUNNED
	_manager._attack_timers[i] = _v("stance.down_time")
	_manager.boss_event.emit("break", _ground(_manager._positions[i]))


## Er steht wieder auf und brüllt.
func _rise(i: int) -> void:
	broken = false
	stance = 0.0
	_manager._attack_states[i] = EnemyManager.AttackState.IDLE
	_manager._attack_timers[i] = 0.0
	_start(Act.ROAR, _v("roar_time") * 0.6)
	_manager.boss_event.emit("roar", _ground(_manager._positions[i]))


## Leuchtet seine Keule gerade, und steht der Spieler darin? Dann zählt die Parade sofort.
func can_be_parried(i: int, player_pos: Vector2) -> bool:
	return act == Act.SWING and _in_swing(_manager._positions[i], player_pos, 1.0, 20.0)


## Leertaste gedrückt: Felsen kurz vor dem Einschlag fliegen zurück, eine nahe Bodenwelle bricht.
func parry_near(player_pos: Vector2) -> int:
	var count := 0
	for rock in _rocks:
		if rock.has("back") or rock["length"] - rock["time"] > _v("rock.parry_time") or player_pos.distance_to(rock["to"]) > _v("rock.radius") + 0.5:
			continue
		if _manager.defender.try_parry(rock["to"]):
			_return_rock(rock)
			count += 1
	for ring in _rings:
		if not ring["hit"] and absf(player_pos.distance_to(ring["center"]) - float(ring["front"])) < _v("wave.parry_reach") and _manager.defender.try_parry(ring["center"]):
			_parry_ring(ring, player_pos)
			count += 1
	return count


## Zeit, bis der nächste goldene Fels oder Ring ankommt (so lange bleibt die Parade offen).
func incoming_time(player_pos: Vector2) -> float:
	var longest := 0.0
	for rock in _rocks:
		if not rock.has("back") and player_pos.distance_to(rock["to"]) <= _v("rock.radius") + 1.0:
			longest = maxf(longest, rock["length"] - rock["time"])
	for ring in _rings:
		var gap := player_pos.distance_to(ring["center"]) - float(ring["front"])
		if not ring["hit"] and gap > 0.0:
			longest = maxf(longest, gap / _v("wave.speed"))
	return longest


## Am Ende des Takts (EnemyManager._update): zurückgeworfene Felsen treffen jetzt. Vorher ginge es nicht,
## weil sein Tod die Listen verschiebt, während noch gerechnet wird.
func flush() -> void:
	while not _pending.is_empty():
		var entry: Array = _pending.pop_front()
		var i := _manager.get_boss_index()
		if i >= 0:
			_manager.hit(PackedInt32Array([i]), entry[0], 0.0, PackedVector2Array([entry[1]]))


func update(i: int, delta: float, player_pos: Vector2) -> void:
	_update_rocks(delta, player_pos)
	_update_rings(delta, player_pos)
	var figure := _manager._visuals[i] as GiantFigure
	var pos := _manager._positions[i]
	var to_player := player_pos - pos
	var distance := to_player.length()
	_manager._velocities[i] = Vector2.ZERO
	if not broken and stance >= get_stance_max():
		_break(i)
	_stance_wait -= delta
	if not broken and _stance_wait <= 0.0:
		stance = maxf(0.0, stance - _v("stance.decay") * delta)
	if broken and _manager._attack_states[i] != EnemyManager.AttackState.STUNNED:
		_rise(i)
	if _manager._attack_states[i] == EnemyManager.AttackState.STUNNED:
		_circle.visible = false
		_arc.visible = false
		figure.hold_rock(0.0, false)
		figure.set_pose("rest", "stunned", 1.0)
		if broken:
			# Er kniet: tief im Sand, vornüber gebeugt, schwankt.
			_kneel = move_toward(_kneel, 1.0, delta * 3.5)
			_show(figure, i, -0.34 * _kneel, 0.0, sin(_manager._clock * 3.0) * 0.05, -0.95 * _kneel, delta)
		else:
			_show(figure, i, 0.18, 0.0, sin(_manager._clock * 5.0) * 0.07, 0.0, delta)
		act = Act.WALK
		_wait = 0.35
		return
	_kneel = move_toward(_kneel, 0.0, delta * 3.0)
	_bellow_wait -= delta
	_far_time = _far_time + delta if distance > _v("leap.min_distance") else 0.0
	if not enraged and _manager._healths[i] < _manager._max_hp[EnemyManager.Type.GIANT] * _v("rage_below") and act == Act.WALK:
		enraged = true
		_start(Act.ROAR, _v("roar_time"))
		_manager.boss_event.emit("enrage", _ground(pos))
	_time -= delta
	var progress := clampf(1.0 - _time / _length, 0.0, 1.0)
	match act:
		Act.ENTER:
			# Aus dem Tor in die Arena stapfen, danach brüllen.
			_walk(i, Vector2(0.0, 1.0) if absf(pos.x) < 4.0 else -pos.normalized(), _v("speed") * 1.1, delta)
			figure.set_pose("rest", "rest", 1.0)
			_show(figure, i, 0.0, 0.0, 0.0, 0.0, delta)
			if _time <= 0.0:
				_start(Act.ROAR, _v("roar_time"))
				_manager.boss_event.emit("roar", _ground(pos))
		Act.ROAR:
			_turn(to_player, _v("turn_speed"), delta)
			var open := sin(progress * PI)
			figure.set_pose("rest", "high", smoothstep(0.0, 0.35, progress) - smoothstep(0.7, 1.0, progress))
			figure.hold_rock(open * 0.8, false)
			_show(figure, i, open * 0.24, 0.0, sin(_manager._clock * 40.0) * 0.012 * open, 0.0, delta)
			if _time <= 0.0:
				_wait = 0.4
				_start(Act.WALK, 1.0)
		Act.WALK:
			_wait -= delta
			_turn(to_player, _v("turn_speed"), delta)
			if distance > _v("stop_distance"):
				_walk(i, to_player / distance, _v("speed") * (_v("rage_speed") if enraged else 1.0), delta)
			figure.hold_rock(0.0, false)
			figure.set_pose("rest", "rest", 1.0)
			_show(figure, i, -0.05, 0.0, 0.0, 0.0, delta)
			if _wait <= 0.0:
				_choose(i, distance, player_pos)
		Act.SWING:
			_manager._attack_timers[i] = maxf(0.0, _time)
			if _time > 0.28:
				_turn(to_player, _v("swing.turn_speed"), delta)
			var sweep := clampf((0.13 - _time) / 0.13, 0.0, 1.0)
			figure.set_pose("rest", "side", smoothstep(0.0, 0.45, progress))
			_show(figure, i, -0.06, _side * lerpf(-1.35 * smoothstep(0.0, 0.55, progress), -0.1, sweep), 0.0, 0.0, delta)
			_manager._set_flash(i, _time <= _v("swing.warn_time"))
			_place(_arc, pos, _v("swing.reach"), progress, _facing, deg_to_rad(_v("swing.arc_deg")) * 0.5)
			if _time <= 0.0:
				_swing(i, player_pos)
		Act.SWING_END:
			figure.set_pose("side", "strike", minf(1.0, progress * 4.0))
			var follow := lerpf(-0.1, 1.3, 1.0 - pow(1.0 - minf(1.0, progress * 3.0), 3.0))
			_show(figure, i, -0.12, _side * follow * (1.0 if _combo_left > 0 else 1.0 - smoothstep(0.55, 1.0, progress)), 0.0, 0.0, delta)
			if _time <= 0.0:
				if _combo_left > 0:
					_combo_left -= 1
					_side = -_side # Rückhand: kommt von der anderen Seite und schneller
					_begin_swing(i, _v("swing.combo_windup"))
				else:
					_side = 1.0
					_after_attack()
		Act.STOMP:
			_turn(to_player, _v("turn_speed") * 0.4, delta)
			var jump := clampf((0.5 - _time) / 0.5, 0.0, 1.0)
			figure.set_pose("rest", "high", smoothstep(0.0, 0.5, progress))
			figure.hold_rock(smoothstep(0.0, 0.5, progress) * 0.8, false)
			_show(figure, i, 0.16 * smoothstep(0.0, 0.5, progress) * (1.0 - jump), 0.0, 0.0, 4.0 * jump * (1.0 - jump) * _v("stomp.jump_height"), delta)
			_place(_circle, pos, _v("stomp.radius"), progress, 0.0, 4.0)
			if _time <= 0.0:
				_stomp(i, player_pos)
		Act.STOMP_END:
			figure.set_pose("strike", "rest", smoothstep(0.4, 1.0, progress))
			figure.hold_rock(0.0, false)
			_show(figure, i, -0.3 * (1.0 - smoothstep(0.3, 1.0, progress)), 0.0, 0.0, 0.0, delta)
			if _time <= 0.0:
				_after_attack()
		Act.THROW:
			_turn(to_player, _v("turn_speed"), delta)
			figure.hold_rock(smoothstep(0.0, 0.35, progress), progress > 0.12)
			figure.set_pose("rest", "rest", 1.0)
			_show(figure, i, 0.2 * smoothstep(0.3, 0.9, progress), 0.25 * progress, 0.0, 0.0, delta)
			if _time > 0.12:
				_throw_target = player_pos
			_place(_arc, _throw_target, _v("rock.radius"), progress * 0.4, 0.0, 4.0)
			if _time <= 0.0:
				_throw(i, player_pos)
		Act.WAVE:
			_turn(to_player, _v("turn_speed"), delta)
			figure.set_pose("rest", "high", smoothstep(0.0, 0.5, progress))
			figure.hold_rock(smoothstep(0.0, 0.5, progress) * 0.8, false)
			_manager._set_flash(i, _time <= _v("wave.warn_time"))
			_show(figure, i, 0.26 * smoothstep(0.0, 0.7, progress), 0.0, 0.0, 0.0, delta)
			if _time <= 0.0:
				_slam_wave(i)
		Act.WAVE_END:
			figure.set_pose("strike", "rest", smoothstep(0.5, 1.0, progress))
			figure.hold_rock(0.0, false)
			_show(figure, i, -0.42 * (1.0 - smoothstep(0.4, 1.0, progress)), 0.0, 0.0, 0.0, delta)
			if _time <= 0.0:
				_after_attack()
		Act.BELLOW:
			# Tief Luft holen: Er bäumt sich auf und dreht sich mit, bis kurz vor dem Schrei.
			if _time > _v("bellow.lock_time"):
				_turn(to_player, _v("bellow.turn_speed"), delta)
			var breath := smoothstep(0.0, 0.8, progress)
			figure.set_pose("rest", "side", breath * 0.75)
			figure.hold_rock(breath * 0.55, false)
			_show(figure, i, 0.34 * breath, 0.0, sin(_manager._clock * 34.0) * 0.012 * breath, 0.12 * breath, delta)
			_place(_circle, pos, _v("bellow.range"), progress, _facing, deg_to_rad(_v("bellow.arc_deg")) * 0.5)
			if _time <= 0.0:
				_bellow(i, player_pos)
		Act.BELLOW_END:
			var shout := 1.0 - smoothstep(0.55, 1.0, progress)
			figure.set_pose("strike", "rest", smoothstep(0.55, 1.0, progress))
			figure.hold_rock(shout * 0.9, false)
			_show(figure, i, -0.34 * shout, 0.0, sin(_manager._clock * 60.0) * 0.022 * shout, 0.0, delta)
			if _time <= 0.0:
				_after_attack()
		Act.LEAP:
			# Erst in die Knie, dann durch die Luft. Der Kreis läuft mit, bis er abspringt.
			_turn(to_player, _v("turn_speed"), delta)
			var air := _v("leap.air_time")
			var flying := clampf((air - _time) / air, 0.0, 1.0)
			if _time > air:
				_leap_from = pos
				_leap_to = _landing(player_pos)
				_show(figure, i, -0.2 * smoothstep(0.0, 1.0, (_length - _time) / maxf(0.01, _length - air)), 0.0, 0.0, -0.4, delta)
			else:
				_manager._positions[i] = _leap_from.lerp(_leap_to, flying)
				_show(figure, i, 0.1, 0.0, 0.0, 4.0 * flying * (1.0 - flying) * _v("leap.height"), delta)
			figure.set_pose("rest", "high", smoothstep(0.0, 0.5, progress))
			figure.hold_rock(smoothstep(0.0, 0.5, progress) * 0.8, false)
			_place(_circle, _leap_to, _v("leap.radius"), progress, 0.0, 4.0)
			if _time <= 0.0:
				_land(i, player_pos)
		Act.LEAP_END:
			figure.set_pose("strike", "rest", smoothstep(0.5, 1.0, progress))
			figure.hold_rock(0.0, false)
			_show(figure, i, -0.36 * (1.0 - smoothstep(0.4, 1.0, progress)), 0.0, 0.0, -0.3 * (1.0 - smoothstep(0.1, 0.5, progress)), delta)
			if _time <= 0.0:
				_after_attack()
		Act.THROW_END:
			figure.hold_rock(1.0 - smoothstep(0.0, 0.3, progress), false)
			_show(figure, i, -0.2 * (1.0 - progress), -0.2 * (1.0 - progress), 0.0, 0.0, delta)
			if _time <= 0.0:
				_after_attack()
	_push_player(_manager._positions[i])


# --- Entscheiden ---

func _choose(i: int, distance: float, player_pos: Vector2) -> void:
	var next := Act.SWING
	if forced >= 0:
		next = forced as Act
	elif _far_time > _v("leap.patience") or (distance > _v("leap.min_distance") and randf() < _v("leap.chance")):
		next = Act.LEAP # Weglaufen hilft nicht (Fabi 2026-12-28: "Man hält einfach die ganze Zeit Abstand")
	elif _bellow_wait <= 0.0 and distance < _v("bellow.range") - 2.0:
		next = Act.BELLOW
	elif distance > _v("rock.min_distance"):
		next = Act.THROW if _is_free_shot() and (_last == Act.WAVE or randf() < 0.55) else Act.WAVE
	elif distance > _v("swing.reach") - 0.4:
		if randf() < 0.45 and _last != Act.WAVE:
			next = Act.WAVE
		else:
			_wait = 0.35
			return # noch ein Stück heranlaufen
	elif randf() < _v("stomp.chance") or _crowded(i):
		next = Act.STOMP
	if forced < 0 and next == _last and _same >= 2 and (next == Act.SWING or next == Act.STOMP):
		next = Act.STOMP if next == Act.SWING else Act.SWING
	_same = _same + 1 if next == _last else 1
	_last = next
	match next:
		Act.SWING:
			_side = 1.0
			_combo_left = mini(2, breaks + mini(1, fury) + (1 if enraged else 0)) if forced < 0 else 0
			_begin_swing(i, _v("swing.windup"))
			_manager.boss_event.emit("grunt", _ground(_manager._positions[i]))
		Act.BELLOW:
			_bellow_wait = _v("bellow.cooldown") * (_v("rage_pause") if enraged or fury >= 2 else 1.0)
			_start(next, _v("bellow.windup") * (_v("rage_windup") if enraged else 1.0))
			_manager.boss_event.emit("inhale", _ground(_manager._positions[i]))
		Act.WAVE:
			_start(next, _v("wave.windup") * (_v("rage_windup") if enraged else 1.0))
			_manager.boss_event.emit("grunt", _ground(_manager._positions[i]))
		Act.LEAP:
			_far_time = 0.0
			_leap_from = _manager._positions[i]
			_leap_to = _landing(player_pos)
			_start(next, _v("leap.windup") + _v("leap.air_time"))
			_manager.boss_event.emit("leap", _ground(_manager._positions[i]))
		Act.STOMP:
			_start(next, _v("stomp.windup") * (_v("rage_windup") if enraged else 1.0))
			_manager.boss_event.emit("grunt", _ground(_manager._positions[i]))
		Act.THROW:
			_throw_target = player_pos
			_start(next, _v("rock.windup") * (_v("rage_windup") if enraged else 1.0))
			_manager.boss_event.emit("grunt", _ground(_manager._positions[i]))


func _begin_swing(i: int, windup: float) -> void:
	_start(Act.SWING, windup)
	_manager._attack_states[i] = EnemyManager.AttackState.WINDUP
	_manager._attack_timers[i] = _time
	_manager._attack_lengths[i] = _time
	var chest := Vector3(_manager._positions[i].x, 2.5, _manager._positions[i].y)
	if _manager.view != null and not _manager.view.is_in_view(chest):
		_manager.attack_warned.emit(chest, true)


func _after_attack() -> void:
	_wait = _v("pause") * (_v("rage_pause") if enraged else 1.0)
	_start(Act.WALK, 1.0)


## Drängen sich viele kleine Gegner und der Spieler um ihn? Dann stampft er eher.
func _crowded(i: int) -> bool:
	return _manager.find_in_circle(_manager._positions[i], 3.0).size() > 6


func _is_free_shot() -> bool:
	return _rocks.is_empty()


# --- Angriffe ---

func _swing(i: int, player_pos: Vector2) -> void:
	swings += 1
	_arc.visible = false
	_manager._set_flash(i, false)
	_manager._attack_states[i] = EnemyManager.AttackState.IDLE
	_start(Act.SWING_END, _v("swing.combo_gap") if _combo_left > 0 else _v("swing.recover"))
	var pos := _manager._positions[i]
	var from := _ground(pos)
	_manager.boss_event.emit("swing", from)
	var forward := Vector2(-sin(_facing), -cos(_facing))
	_fling(i, _v("swing.reach"), _v("swing.arc_deg"), forward, _v("swing.push"))
	var offset := player_pos - pos
	if not _in_swing(pos, player_pos, 0.0, 0.0):
		return
	if _manager.defender != null and _manager.defender.try_parry(pos):
		_manager._parried(i, 0.0, player_pos)
		return
	if _is_safe():
		return
	_manager.land_blow(i, _v("swing.damage") * power(), 0.0, offset.normalized() if offset.length_squared() > 0.0001 else Vector2.DOWN, _v("swing.push"), _v("swing.stun"))


# --- Betäubungsschrei ---

func _bellow(i: int, player_pos: Vector2) -> void:
	bellows += 1
	_circle.visible = false
	_start(Act.BELLOW_END, _v("bellow.recover"))
	var pos := _manager._positions[i]
	_manager.boss_event.emit("bellow", _ground(pos))
	if not in_bellow(pos, player_pos) or _is_safe():
		return
	bellow_hits += 1
	_manager.frenzy_left = _v("bellow.stun") + 0.4
	_hurt(_v("bellow.damage"), _ground(pos), player_pos - pos, 0.6, _v("bellow.stun"))


func in_bellow(pos: Vector2, player_pos: Vector2) -> bool:
	var offset := player_pos - pos
	var forward := Vector2(-sin(_facing), -cos(_facing))
	return offset.length() <= _v("bellow.range") and absf(forward.angle_to(offset)) <= deg_to_rad(_v("bellow.arc_deg")) * 0.5


## Blickrichtung des Riesen (für Effekte: Dorthin rollt die Druckwelle).
func get_forward() -> Vector3:
	return Vector3(-sin(_facing), 0.0, -cos(_facing))


## Schaden-Faktor: in der Arena 1, im Endlos-Modus wie bei allen Gegnern höher von Stufe zu Stufe.
## (Bis zum dritten Playtest wuchs nur ihr Schaden, er war nach 4 Minuten "gar keine Gefahr".)
func power() -> float:
	return clampf(Settings.endless_damage * _v("power_share"), 1.0, _v("power_max"))


## Steht der Spieler im Bogen des Keulenschwungs (mit so viel Zugabe in Metern und Grad)?
func _in_swing(pos: Vector2, player_pos: Vector2, more: float, more_deg: float) -> bool:
	var offset := player_pos - pos
	var forward := Vector2(-sin(_facing), -cos(_facing))
	return offset.length() <= _v("swing.reach") + more and absf(forward.angle_to(offset)) <= deg_to_rad(_v("swing.arc_deg") + more_deg) * 0.5


## Sein Keulenschwung wurde pariert (ruft der EnemyManager): Er taumelt kurz, und die Haltung leidet.
func stagger(i: int) -> void:
	_arc.visible = false
	_combo_left = 0
	_side = 1.0
	add_stance(_v("stance.parry"))
	_manager._set_flash(i, false)
	_manager._attack_states[i] = EnemyManager.AttackState.STUNNED
	_manager._attack_timers[i] = _v("parry_stun")
	_manager.boss_event.emit("stagger", _ground(_manager._positions[i]))


# --- Bodenwelle: ein goldener Ring läuft durch die Arena ---

func _slam_wave(i: int) -> void:
	_manager._set_flash(i, false)
	_start(Act.WAVE_END, _v("wave.recover") * (_v("rage_pause") if enraged else 1.0))
	var forward := Vector2(-sin(_facing), -cos(_facing))
	var center := _manager._positions[i] + forward * 1.6
	_rings.append({"center": center, "front": 0.0, "hit": false})
	_manager.boss_event.emit("wave", _ground(center))
	_fling(i, 3.0, 360.0, Vector2.RIGHT, 2.0)


func _update_rings(delta: float, player_pos: Vector2) -> void:
	for k in range(_rings.size() - 1, -1, -1):
		var ring := _rings[k]
		var before: float = ring["front"]
		ring["front"] = before + _v("wave.speed") * delta
		var distance := player_pos.distance_to(ring["center"])
		if not ring["hit"] and distance <= ring["front"] and distance > before - 0.4:
			ring["hit"] = true
			if _manager.defender != null and _manager.defender.try_parry(ring["center"]):
				_parry_ring(ring, player_pos)
			elif not _is_safe():
				ring_hits += 1
				_hurt(_v("wave.damage"), _ground(ring["center"]), player_pos - ring["center"], _v("wave.push"), _v("wave.stun"))
		if ring["front"] >= _v("wave.range"):
			_rings.remove_at(k)


func _parry_ring(ring: Dictionary, player_pos: Vector2) -> void:
	ring["hit"] = true
	add_stance(_v("stance.ring"))
	var from := (ring["center"] as Vector2 - player_pos).normalized() + player_pos
	_manager.attack_parried.emit(_ground(from))


# --- Riesensprung ---

## Landeplatz: beim Spieler, aber in der Arena.
func _landing(player_pos: Vector2) -> Vector2:
	return _manager._resolve_giant(player_pos)


func _land(i: int, player_pos: Vector2) -> void:
	leaps += 1
	_circle.visible = false
	_start(Act.LEAP_END, _v("leap.recover") * (_v("rage_pause") if enraged else 1.0))
	var pos := _manager._positions[i]
	_manager.boss_event.emit("stomp", _ground(pos))
	_fling(i, _v("leap.radius"), 360.0, Vector2.RIGHT, _v("stomp.push"))
	var offset := player_pos - pos
	if offset.length() <= _v("leap.radius") and not _is_safe():
		_hurt(_v("leap.damage"), _ground(pos), offset, _v("stomp.push"), _v("leap.stun"))


func _stomp(i: int, player_pos: Vector2) -> void:
	stomps += 1
	_circle.visible = false
	_start(Act.STOMP_END, _v("stomp.recover") * (_v("rage_pause") if enraged else 1.0))
	var pos := _manager._positions[i]
	_manager.boss_event.emit("stomp", _ground(pos))
	_fling(i, _v("stomp.radius"), 360.0, Vector2.RIGHT, _v("stomp.push"))
	var offset := player_pos - pos
	if offset.length() <= _v("stomp.radius") and not _is_safe():
		_hurt(_v("stomp.damage"), _ground(pos), offset, _v("stomp.push"), _v("stomp.stun"))


func _throw(i: int, player_pos: Vector2) -> void:
	throws += 1
	_arc.visible = false
	_start(Act.THROW_END, _v("rock.recover"))
	var figure := _manager._visuals[i] as GiantFigure
	_manager.boss_event.emit("throw", _ground(_manager._positions[i]))
	var targets: Array[Vector2] = [_throw_target]
	if enraged:
		# Zwei weitere Felsen links und rechts: weiterlaufen lohnt sich, zickzack auch.
		var side := (_throw_target - _manager._positions[i]).normalized().orthogonal() * _v("rock.spread")
		targets.append(_throw_target + side)
		targets.append(_throw_target - side)
	for k in targets.size():
		var mesh := MeshInstance3D.new()
		mesh.mesh = Figures.rock()
		mesh.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
		_manager.add_child(mesh)
		mesh.global_position = figure.get_rock_position()
		_rocks.append({"mesh": mesh, "circle": _make_mark(Color(1.0, 0.72, 0.12)), "from": figure.get_rock_position(), "to": targets[k], "time": 0.0, "length": _v("rock.flight") + 0.18 * k})


func _update_rocks(delta: float, player_pos: Vector2) -> void:
	for k in range(_rocks.size() - 1, -1, -1):
		var rock := _rocks[k]
		rock["time"] += delta
		var t: float = rock["time"] / rock["length"]
		if rock.has("back"):
			_fly_back(k, t)
			continue
		var to: Vector2 = rock["to"]
		if t >= 1.0:
			# Pariert man ihn genau hier, fliegt er zurück (Fabi 2026-12-28: ein Gimmick pro Boss).
			if player_pos.distance_to(to) <= _v("rock.radius") + 0.3 and _manager.defender != null and _manager.defender.try_parry(to):
				_return_rock(rock)
				continue
			rock["mesh"].queue_free()
			rock["circle"].queue_free()
			_rocks.remove_at(k)
			_manager.boss_event.emit("rock_hit", _ground(to))
			_fling(-1, _v("rock.radius"), 360.0, Vector2.RIGHT, 2.0, to)
			if player_pos.distance_to(to) <= _v("rock.radius") and not _is_safe():
				_hurt(_v("rock.damage"), _ground(to), player_pos - to, _v("rock.push"), 0.15)
			continue
		var from: Vector3 = rock["from"]
		var mesh: MeshInstance3D = rock["mesh"]
		mesh.global_position = from.lerp(Vector3(to.x, 0.4, to.y), t) + Vector3.UP * 4.0 * _v("rock.arc") * t * (1.0 - t)
		mesh.rotation = Vector3(t * 7.0, t * 3.0, 0.0)
		_place(rock["circle"], to, _v("rock.radius"), 0.4 + 0.6 * t, 0.0, 4.0)


## Pariert: Der Fels fliegt dem Riesen an den Kopf.
func _return_rock(rock: Dictionary) -> void:
	rocks_returned += 1
	rock["back"] = true
	rock["circle"].visible = false
	rock["from"] = (rock["mesh"] as MeshInstance3D).global_position
	rock["time"] = 0.0
	rock["length"] = _v("rock.return_time")
	var to: Vector2 = rock["to"]
	_manager.attack_parried.emit(_ground(to))
	_manager.boss_event.emit("rock_back", _ground(to))


func _fly_back(k: int, t: float) -> void:
	var rock := _rocks[k]
	var mesh: MeshInstance3D = rock["mesh"]
	var i := _manager.get_boss_index()
	if t < 1.0 and i >= 0:
		var pos := _manager._positions[i]
		mesh.global_position = (rock["from"] as Vector3).lerp(Vector3(pos.x, 3.4, pos.y), t) + Vector3.UP * 1.6 * 4.0 * t * (1.0 - t)
		mesh.rotation = Vector3(-t * 14.0, t * 5.0, 0.0)
		return
	mesh.queue_free()
	rock["circle"].queue_free()
	_rocks.remove_at(k)
	if i < 0:
		return
	add_stance(_v("stance.rock"))
	_pending.append([_v("rock.return_damage"), rock["to"]])
	_manager.boss_event.emit("rock_return_hit", _ground(_manager._positions[i]))
	if not broken and act != Act.ENTER and act != Act.LEAP:
		_circle.visible = false
		_arc.visible = false
		_manager._set_flash(i, false)
		_manager._attack_states[i] = EnemyManager.AttackState.STUNNED
		_manager._attack_timers[i] = _v("rock.return_stun")


## Kleine Gegner in der Fläche fliegen weg und sind kurz benommen (kein Schaden, keine Kills).
func _fling(me: int, radius: float, arc_deg: float, forward: Vector2, push: float, center := Vector2.INF) -> void:
	if center == Vector2.INF:
		center = _manager._positions[me]
	for j in _manager._positions.size():
		if _manager._types[j] == EnemyManager.Type.GIANT:
			continue
		var offset := _manager._positions[j] - center
		if offset.length() > radius or (arc_deg < 360.0 and absf(forward.angle_to(offset)) > deg_to_rad(arc_deg) * 0.5):
			continue
		_manager.stun(j, 0.9, center)
		_manager._knockbacks[j] += offset.normalized() * push


func _hurt(damage: float, from: Vector3, offset: Vector2, push: float, stun: float) -> void:
	_manager.player_hit.emit(damage * power(), EnemyManager.Type.GIANT, from)
	var away := offset.normalized() if offset.length_squared() > 0.0001 else Vector2.DOWN
	_manager.player_knocked.emit(Vector3(away.x, 0.0, away.y), push, stun)


## Unverwundbar (Konter, Ulti) oder gerade mitten im Ausweichen (Rechtsklick).
func _is_safe() -> bool:
	var defender: Object = _manager.defender
	return defender != null and defender.has_method("is_invulnerable") and (defender.is_invulnerable() or defender.is_dodging())


# --- Bewegung und Aussehen ---

func _start(next: Act, length: float) -> void:
	act = next
	_length = maxf(0.01, length)
	_time = _length


func _walk(i: int, direction: Vector2, speed: float, delta: float) -> void:
	_manager._velocities[i] = direction * speed
	_manager._positions[i] += direction * speed * delta
	if act == Act.ENTER:
		_facing = atan2(-direction.x, -direction.y)
	var side := int(floor((_manager._visuals[i] as GiantFigure).get_phase() / PI))
	if side != _step_side:
		_step_side = side
		_manager.boss_event.emit("step", _ground(_manager._positions[i]))


func _turn(to: Vector2, degrees_per_second: float, delta: float) -> void:
	if to.length_squared() < 0.0001:
		return
	var turn := wrapf(atan2(-to.x, -to.y) - _facing, -PI, PI)
	var most := deg_to_rad(degrees_per_second) * delta
	_facing = wrapf(_facing + clampf(turn, -most, most), -PI, PI)


func _show(figure: GiantFigure, i: int, lean: float, twist: float, roll: float, height: float, delta: float) -> void:
	_manager._facings[i] = _facing
	figure.rotation = Vector3(move_toward(figure.rotation.x, lean, delta * 2.4), _facing + twist, roll)
	var pos := _manager._positions[i]
	figure.position = Vector3(pos.x, height, pos.y) + figure.step_emerge(delta)


func _place(mark: MeshInstance3D, pos: Vector2, radius: float, progress: float, yaw: float, half_angle: float) -> void:
	mark.visible = true
	mark.position = Vector3(pos.x, 0.045, pos.y)
	mark.rotation.y = yaw
	mark.scale = Vector3(radius, 1.0, radius)
	mark.set_instance_shader_parameter(&"progress", progress)
	mark.set_instance_shader_parameter(&"half_angle", half_angle)


func _make_mark(color: Color) -> MeshInstance3D:
	var mark := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(2.0, 2.0)
	mark.mesh = plane
	mark.material_override = _circle_material
	mark.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mark.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	mark.visible = false
	_manager.add_child(mark)
	mark.set_instance_shader_parameter(&"tint", color)
	return mark


## Der Spieler läuft gegen den Riesen, statt durch ihn hindurch: Er wird aus seinem Kreis geschoben.
## (Vorher ein eigener Physik-Körper. Bei vielen Gegnern meldete die Engine damit interne Fehler,
## und die anderen Gegner haben auch keinen.) Im Hammersprung fliegt man über ihn weg.
func _push_player(center: Vector2) -> void:
	var player := _manager.player as CharacterBody3D
	if player == null or player.global_position.y > 2.5:
		return
	var offset := Vector2(player.global_position.x, player.global_position.z) - center
	# Auf den Knien fällt sein Oberkörper nach vorne: mehr Platz, sonst steckt die Kamera in ihm.
	var room := _v("execute.distance") - 0.7 if broken else _v("radius") * 1.35
	var overlap := room + Balance.get_float("player.body_radius") - offset.length()
	if overlap > 0.0:
		var way := offset.normalized() if offset.length() > 0.01 else Vector2.DOWN
		player.move_and_collide(Vector3(way.x, 0.0, way.y) * overlap)


func _ground(pos: Vector2) -> Vector3:
	return Vector3(pos.x, 0.0, pos.y)


func _v(key: String) -> float:
	return Balance.get_float("giant." + key)
