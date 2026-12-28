class_name GiantBrain
extends RefCounted
## Verhalten des Riesen (KONZEPT §3 "Endgegner"). Der Riese steht wie jeder Gegner in den Listen des
## EnemyManager (darum wirken alle Waffen auf ihn), aber Laufen und Angriffe entscheidet dieses Skript:
##   Keulenschwung: golden, weiter Bogen vor ihm, parierbar. Eine Parade betäubt ihn lange (Konter!).
##   Stampfer: roter Kreis um ihn, ausweichen. Schleudert alles weg, auch die eigenen Leute.
##   Felswurf: roter Kreis am Boden, wenn man auf Abstand bleibt.
## Unter der Hälfte seines Lebens wird er wütend: schneller, kürzere Pausen, drei Felsen auf einmal.
## Zahlen in balance.json unter "giant".

enum Act { ENTER, ROAR, WALK, SWING, SWING_END, STOMP, STOMP_END, THROW, THROW_END }

var act := Act.ENTER
var enraged := false
## Für Tests: wie oft jeder Angriff angekommen ist oder ins Leere ging.
var swings := 0
var stomps := 0
var throws := 0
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
var _rocks: Array[Dictionary] = [] # {"mesh", "circle", "from", "to", "time", "length"}
var _circle: MeshInstance3D
var _arc: MeshInstance3D
var _body: AnimatableBody3D
var _circle_material: ShaderMaterial


func _init(manager: EnemyManager) -> void:
	_manager = manager
	_circle_material = ShaderMaterial.new()
	_circle_material.shader = preload("res://shaders/telegraph.gdshader")
	_circle_material.render_priority = 5
	_circle = _make_mark(Color(1.0, 0.13, 0.06))
	_arc = _make_mark(Color(1.0, 0.72, 0.12))
	# Fester Körper: Der Spieler läuft gegen den Riesen, statt ihn wegzuschieben.
	_body = AnimatableBody3D.new()
	_body.sync_to_physics = false
	var shape := CylinderShape3D.new()
	shape.radius = _v("radius") * 0.92
	shape.height = 4.0
	var collision := CollisionShape3D.new()
	collision.shape = shape
	collision.position.y = 2.0
	collision.disabled = true
	_body.add_child(collision)
	manager.add_child(_body)


## Der Riese betritt die Arena.
func begin(index: int) -> void:
	enraged = false
	_last = Act.WALK
	_same = 0
	_wait = 0.0
	_facing = _manager._facings[index]
	_set_solid(true)
	_start(Act.ENTER, _v("enter_time"))


## Kampf vorbei (tot oder neuer Run): Warnflächen und Felsen weg.
func end() -> void:
	_circle.visible = false
	_arc.visible = false
	for rock in _rocks:
		rock["mesh"].queue_free()
		rock["circle"].queue_free()
	_rocks.clear()
	_set_solid(false)


## Roter bzw. goldener Pfeil am Bildrand: {} = gerade keine Gefahr.
func get_threat(index: int) -> Dictionary:
	if act != Act.STOMP and act != Act.THROW:
		return {}
	var pos := _manager._positions[index]
	return {"position": Vector3(pos.x, 2.5, pos.y), "parryable": false, "time_left": _time}


func update(i: int, delta: float, player_pos: Vector2) -> void:
	_update_rocks(delta, player_pos)
	var figure := _manager._visuals[i] as GiantFigure
	var pos := _manager._positions[i]
	var to_player := player_pos - pos
	var distance := to_player.length()
	_manager._velocities[i] = Vector2.ZERO
	if _manager._attack_states[i] == EnemyManager.AttackState.STUNNED:
		_circle.visible = false
		_arc.visible = false
		figure.hold_rock(0.0, false)
		figure.set_pose("rest", "stunned", 1.0)
		_show(figure, i, 0.18, 0.0, sin(_manager._clock * 5.0) * 0.07, 0.0, delta)
		act = Act.WALK
		_wait = 0.35
		return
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
			_show(figure, i, -0.06, lerpf(-1.35 * smoothstep(0.0, 0.55, progress), -0.1, sweep), 0.0, 0.0, delta)
			_manager._set_flash(i, _time <= _v("swing.warn_time"))
			_place(_arc, pos, _v("swing.reach"), progress, _facing, deg_to_rad(_v("swing.arc_deg")) * 0.5)
			if _time <= 0.0:
				_swing(i, player_pos)
		Act.SWING_END:
			figure.set_pose("side", "strike", minf(1.0, progress * 4.0))
			_show(figure, i, -0.12, lerpf(-0.1, 1.3, 1.0 - pow(1.0 - minf(1.0, progress * 3.0), 3.0)) * (1.0 - smoothstep(0.55, 1.0, progress)), 0.0, 0.0, delta)
			if _time <= 0.0:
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
			_place(_circle, _throw_target, _v("rock.radius"), progress * 0.4, 0.0, 4.0)
			if _time <= 0.0:
				_throw(i, player_pos)
		Act.THROW_END:
			figure.hold_rock(1.0 - smoothstep(0.0, 0.3, progress), false)
			_show(figure, i, -0.2 * (1.0 - progress), -0.2 * (1.0 - progress), 0.0, 0.0, delta)
			if _time <= 0.0:
				_after_attack()
	_body.position = Vector3(_manager._positions[i].x, 0.0, _manager._positions[i].y)


# --- Entscheiden ---

func _choose(i: int, distance: float, player_pos: Vector2) -> void:
	var next := Act.SWING
	if forced >= 0:
		next = forced as Act
	elif distance > _v("rock.min_distance"):
		if not _is_free_shot():
			return
		next = Act.THROW
	elif distance > _v("swing.reach") - 0.4:
		return # noch ein Stück heranlaufen
	elif randf() < _v("stomp.chance") or _crowded(i):
		next = Act.STOMP
	if forced < 0 and next == _last and _same >= 2 and next != Act.THROW:
		next = Act.STOMP if next == Act.SWING else Act.SWING
	_same = _same + 1 if next == _last else 1
	_last = next
	match next:
		Act.SWING:
			_start(next, _v("swing.windup"))
			_manager._attack_states[i] = EnemyManager.AttackState.WINDUP
			_manager._attack_timers[i] = _time
			_manager._attack_lengths[i] = _time
			_manager.boss_event.emit("grunt", _ground(_manager._positions[i]))
			var chest := Vector3(_manager._positions[i].x, 2.5, _manager._positions[i].y)
			if _manager.view != null and not _manager.view.is_in_view(chest):
				_manager.attack_warned.emit(chest, true)
		Act.STOMP:
			_start(next, _v("stomp.windup") * (_v("rage_windup") if enraged else 1.0))
			_manager.boss_event.emit("grunt", _ground(_manager._positions[i]))
		Act.THROW:
			_throw_target = player_pos
			_start(next, _v("rock.windup") * (_v("rage_windup") if enraged else 1.0))
			_manager.boss_event.emit("grunt", _ground(_manager._positions[i]))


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
	_start(Act.SWING_END, _v("swing.recover"))
	var pos := _manager._positions[i]
	var from := _ground(pos)
	_manager.boss_event.emit("swing", from)
	var forward := Vector2(-sin(_facing), -cos(_facing))
	_fling(i, _v("swing.reach"), _v("swing.arc_deg"), forward, _v("swing.push"))
	var offset := player_pos - pos
	if offset.length() > _v("swing.reach") or absf(forward.angle_to(offset)) > deg_to_rad(_v("swing.arc_deg")) * 0.5:
		return
	if _manager.defender != null and _manager.defender.try_parry(pos):
		_manager._parried(i, 0.0, player_pos)
		return
	if _is_safe():
		return
	_manager.land_blow(i, _v("swing.damage"), 0.0, offset.normalized() if offset.length_squared() > 0.0001 else Vector2.DOWN, _v("swing.push"), 0.25)


## Sein Keulenschwung wurde pariert: Er taumelt lange (ruft der EnemyManager).
func stagger(i: int) -> void:
	_manager._attack_states[i] = EnemyManager.AttackState.STUNNED
	_manager._attack_timers[i] = _v("parry_stun")
	_manager.boss_event.emit("stagger", _ground(_manager._positions[i]))


func _stomp(i: int, player_pos: Vector2) -> void:
	stomps += 1
	_circle.visible = false
	_start(Act.STOMP_END, _v("stomp.recover") * (_v("rage_pause") if enraged else 1.0))
	var pos := _manager._positions[i]
	_manager.boss_event.emit("stomp", _ground(pos))
	_fling(i, _v("stomp.radius"), 360.0, Vector2.RIGHT, _v("stomp.push"))
	var offset := player_pos - pos
	if offset.length() <= _v("stomp.radius") and not _is_safe():
		_hurt(_v("stomp.damage"), _ground(pos), offset, _v("stomp.push"), 0.35)


func _throw(i: int, player_pos: Vector2) -> void:
	throws += 1
	_circle.visible = false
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
		_rocks.append({"mesh": mesh, "circle": _make_mark(Color(1.0, 0.13, 0.06)), "from": figure.get_rock_position(), "to": targets[k], "time": 0.0, "length": _v("rock.flight") + 0.18 * k})


func _update_rocks(delta: float, player_pos: Vector2) -> void:
	for k in range(_rocks.size() - 1, -1, -1):
		var rock := _rocks[k]
		rock["time"] += delta
		var t: float = rock["time"] / rock["length"]
		var to: Vector2 = rock["to"]
		if t >= 1.0:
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
	_manager.player_hit.emit(damage, EnemyManager.Type.GIANT, from)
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


func _set_solid(on: bool) -> void:
	(_body.get_child(0) as CollisionShape3D).set_deferred(&"disabled", not on)


func _ground(pos: Vector2) -> Vector3:
	return Vector3(pos.x, 0.0, pos.y)


func _v(key: String) -> float:
	return Balance.get_float("giant." + key)
