class_name Archers
extends Node3D
## Bogenschützen (Fabi 2026-12-28: Magier und Fernkämpfer sind noch keine Gefahr, darum benutzt man die
## Dashes nicht, um sie auszuschalten). Sie stehen wie die Magier hinter der Menge im Abstand
## keep_distance_min bis keep_distance_max und schießen:
##   1. Zielen (aim_time): Der Bogen geht hoch, kurz vor dem Schuss blitzt der Schütze golden. Ein Treffer
##      oder ein Schrei bricht das Zielen ab. Er schießt nur, wenn er im Bild steht (nie von hinten) und
##      keine Säule dazwischen ist. Höchstens max_aiming gleichzeitig, shot_gap Sekunden zwischen zwei
##      Schüssen, damit man jeden einzeln parieren kann.
##   2. Der Pfeil fliegt sichtbar (goldene Spur) dorthin, wo der Spieler gleich sein wird (lead).
##   3. Parade: Der Pfeil fliegt zurück und tötet den Schützen ("RETURN TO SENDER"). Rechtsklick-Ausweichen
##      und alles andere, was unverwundbar macht, lässt ihn vorbeifliegen.
## Die Schützen selbst stehen in den Listen des EnemyManager (Type.ARCHER), hier leben Zielen und Pfeile.
## Zahlen in balance.json unter enemies.archer.

const POOL := 20
const HEIGHT := 1.3 # Flughöhe der Pfeile
const STUCK_TIME := 2.5 # so lange steckt ein Pfeil noch in der Mauer

## Für Tests.
var shots := 0
var arrow_hits := 0
var reflected := 0
var dodged := 0

var _m: EnemyManager
var _arrows: Array[Dictionary] = [] # {"node", "pos": Vector2, "dir": Vector2, "left": Meter, "owner": id, "damage", "back": bool, "late": s, "stuck": s}
var _spare: Array[Node3D] = []
var _gap_left := 0.0
## Treffer zurückgeschlagener Pfeile: [ids, Herkunft]. Sie zählen erst am Ende des Takts (flush), weil
## sich bei einem Kill die Indizes ändern und der EnemyManager noch mitten im Rechnen ist.
var _pending: Array[Array] = []


func setup(manager: EnemyManager) -> void:
	_m = manager
	name = "Archers"
	var mesh := _arrow_mesh()
	for k in POOL:
		var arrow := Node3D.new()
		var shaft := MeshInstance3D.new()
		shaft.mesh = mesh
		shaft.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		arrow.add_child(shaft)
		var trail := MeshInstance3D.new()
		trail.name = "Trail"
		trail.mesh = _trail_mesh()
		trail.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		arrow.add_child(trail)
		arrow.visible = false
		add_child(arrow)
		_spare.append(arrow)


func clear() -> void:
	for arrow in _arrows:
		_give_back(arrow)
	_arrows.clear()
	_pending.clear()
	_gap_left = 0.0


## Alle fliegenden Pfeile, die den Spieler treffen wollen (für Pfeile am Bildrand und Tests).
func get_arrows() -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for arrow in _arrows:
		if not arrow["back"] and arrow["stuck"] < 0.0:
			result.append(arrow)
	return result


func threats(player_pos: Vector2) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for arrow in get_arrows():
		var pos: Vector2 = arrow["pos"]
		if (player_pos - pos).dot(arrow["dir"]) > 0.0:
			result.append({"position": Vector3(pos.x, HEIGHT, pos.y), "parryable": true, "time_left": pos.distance_to(player_pos) / _v("arrow_speed")})
	return result


## Leertaste gedrückt: Jeder Pfeil, der auf den Spieler zufliegt und nah genug ist, fliegt sofort zurück.
func parry_near(player_pos: Vector2) -> int:
	var count := 0
	for k in _arrows.size():
		var arrow := _arrows[k]
		if arrow["back"] or arrow["stuck"] >= 0.0 or arrow.has("missed"):
			continue
		var offset: Vector2 = player_pos - arrow["pos"]
		if arrow["late"] < 0.0 and (offset.length() > Balance.get_float("parry.arrow_reach") or offset.dot(arrow["dir"]) <= 0.0 or absf(offset.cross(arrow["dir"])) > 1.6):
			continue
		if _m.defender.try_parry(arrow["pos"]):
			_reflect(k, player_pos)
			count += 1
	return count


## Zeit bis zum letzten Pfeil, der den Spieler noch treffen will (auch einer, der gerade golden gespannt ist).
func incoming_time(player_pos: Vector2) -> float:
	var longest := 0.0
	for threat in threats(player_pos):
		longest = maxf(longest, threat["time_left"])
	for i in _m._positions.size():
		if _m._attack_states[i] == EnemyManager.AttackState.AIMING and _m._flashing[i] == 1:
			longest = maxf(longest, _m._attack_timers[i] + _m._positions[i].distance_to(player_pos) / _v("arrow_speed"))
	return longest


func update(delta: float, player_pos: Vector2, player_velocity: Vector2) -> void:
	_gap_left = maxf(0.0, _gap_left - delta)
	_update_arrows(delta, player_pos)
	var aiming := 0
	for i in _m._positions.size():
		if _m._attack_states[i] == EnemyManager.AttackState.AIMING:
			aiming += 1
	for i in _m._positions.size():
		if _m._types[i] != EnemyManager.Type.ARCHER:
			continue
		_m._charge_wait[i] = maxf(0.0, _m._charge_wait[i] - delta)
		match _m._attack_states[i]:
			EnemyManager.AttackState.IDLE:
				if not _m.frozen and aiming < int(_v("max_aiming")) and _gap_left <= 0.0 and _m._charge_wait[i] <= 0.0 and _can_shoot(i, player_pos):
					aiming += 1
					_gap_left = _v("shot_gap")
					_m._attack_states[i] = EnemyManager.AttackState.AIMING
					_m._attack_timers[i] = _v("aim_time")
					_m._attack_lengths[i] = _v("aim_time")
					_m._velocities[i] = Vector2.ZERO
			EnemyManager.AttackState.AIMING:
				_m._attack_timers[i] -= delta
				if _m._attack_timers[i] <= _v("flash_time") and _m._flashing[i] == 0:
					_m._set_flash(i, true)
					_m.archer_ready.emit(Vector3(_m._positions[i].x, 0.0, _m._positions[i].y)) # Ausrufezeichen und Ton
				if _m._attack_timers[i] <= 0.0:
					_shoot(i, player_pos, player_velocity)


## Ein Treffer bringt ihn aus dem Konzept.
func interrupt(i: int) -> void:
	_m._set_flash(i, false)
	_m._attack_states[i] = EnemyManager.AttackState.IDLE
	_m._attack_timers[i] = 0.0
	_m._charge_wait[i] = _v("interrupt_wait")


func _can_shoot(i: int, player_pos: Vector2) -> bool:
	var pos := _m._positions[i]
	var distance := pos.distance_to(player_pos)
	if distance > _v("keep_distance_max") + 4.0 or not _m._is_visible_to_player(i):
		return false
	return _blocked_at(pos, player_pos) < 0.0


## Steht eine Säule zwischen den beiden Punkten? Abstand bis zu ihr, -1 = freie Bahn.
func _blocked_at(from: Vector2, to: Vector2) -> float:
	for k in _m._pillar_centers.size():
		var closest := Geometry2D.get_closest_point_to_segment(_m._pillar_centers[k], from, to)
		if closest.distance_to(_m._pillar_centers[k]) < _m._pillar_radii[k] - _m._radius + 0.08:
			return from.distance_to(closest)
	return -1.0


func _shoot(i: int, player_pos: Vector2, player_velocity: Vector2) -> void:
	_m._set_flash(i, false)
	_m._attack_states[i] = EnemyManager.AttackState.IDLE
	_m._attack_timers[i] = 0.0
	_m._charge_wait[i] = randf_range(_v("cooldown_min"), _v("cooldown_max"))
	if _spare.is_empty() or not _m._is_visible_to_player(i):
		return # weggeschaut: Er hält den Schuss zurück (nie von hinten)
	var from := _m._positions[i]
	var time := from.distance_to(player_pos) / _v("arrow_speed")
	var target := player_pos + player_velocity * time * _v("lead")
	var dir := (target - from).normalized() if target.distance_squared_to(from) > 0.01 else _m.get_facing(i)
	var node: Node3D = _spare.pop_back()
	node.visible = true
	_arrows.append({"node": node, "pos": from + dir * 0.7, "dir": dir, "left": 60.0, "owner": _m._ids[i], "damage": _v("damage") * Settings.enemy_damage_factor(), "back": false, "late": -1.0, "stuck": -1.0})
	_place(_arrows[_arrows.size() - 1])
	node.reset_physics_interpolation()
	shots += 1
	_m.arrow_shot.emit(Vector3(from.x, 0.0, from.y))


func _update_arrows(delta: float, player_pos: Vector2) -> void:
	for k in range(_arrows.size() - 1, -1, -1):
		if k >= _arrows.size():
			continue # der Tod des Spielers hat gerade alles geleert
		var arrow := _arrows[k]
		if arrow["stuck"] >= 0.0:
			arrow["stuck"] -= delta
			if arrow["stuck"] < 0.0:
				_remove(k)
		elif arrow["late"] >= 0.0:
			_wait_for_late_parry(k, delta, player_pos)
		elif arrow["back"]:
			_fly_back(k, delta)
		else:
			_fly(k, delta, player_pos)


func _fly(k: int, delta: float, player_pos: Vector2) -> void:
	var arrow := _arrows[k]
	var start: Vector2 = arrow["pos"]
	var step := _v("arrow_speed") * delta
	var end: Vector2 = start + arrow["dir"] * step
	var closest := Geometry2D.get_closest_point_to_segment(player_pos, start, end)
	var distance := closest.distance_to(player_pos)
	var defender := _m.defender
	# Wie beim Speer: Knapp vorbei zählt für die Parade noch, sonst ärgert man sich.
	if distance <= _v("hit_radius") + _v("parry_margin") and defender != null and defender.is_parry_open(start):
		if defender.try_parry(start):
			_reflect(k, player_pos)
			return
	if distance <= _v("hit_radius"):
		if _m.is_player_safe() or (defender != null and defender.is_dodging()):
			if not arrow.has("missed"):
				arrow["missed"] = true
				dodged += 1
		elif not arrow.has("missed"):
			# Getroffen, aber die Kulanz der Parade läuft noch.
			arrow["late"] = Balance.get_float("parry.late_grace")
			arrow["pos"] = closest
			arrow["node"].visible = false
			return
	arrow["pos"] = end
	arrow["left"] -= step
	var blocked := _blocked_at(start, end) >= 0.0 or _m._resolve_walls(end).distance_squared_to(end) > 0.0001
	if blocked or arrow["left"] <= 0.0:
		arrow["stuck"] = STUCK_TIME
		(arrow["node"].get_node("Trail") as Node3D).visible = false
	_place(arrow)


func _wait_for_late_parry(k: int, delta: float, player_pos: Vector2) -> void:
	var arrow := _arrows[k]
	var from: Vector2 = arrow["pos"] - arrow["dir"] * 2.0
	if _m.defender != null and _m.defender.try_parry(from):
		_reflect(k, player_pos)
		return
	arrow["late"] -= delta
	if _m.is_player_safe():
		_remove(k)
	elif arrow["late"] < 0.0:
		var damage: float = arrow["damage"]
		_remove(k)
		arrow_hits += 1
		_m.player_hit.emit(damage, EnemyManager.Type.ARCHER, Vector3(from.x, 0.0, from.y))


func _reflect(k: int, player_pos: Vector2) -> void:
	var arrow := _arrows[k]
	reflected += 1
	arrow["back"] = true
	arrow["late"] = -1.0
	arrow["left"] = 70.0
	arrow["dir"] = -arrow["dir"]
	arrow["pos"] = player_pos + arrow["dir"] * 0.6
	arrow["node"].visible = true
	_place(arrow)
	(arrow["node"] as Node3D).reset_physics_interpolation()
	_m.arrow_reflected.emit(Vector3(player_pos.x, 0.0, player_pos.y))
	_m.attack_parried.emit(Vector3(arrow["pos"].x, 0.0, arrow["pos"].y))


## Zurück zum Schützen (findet ihn immer). Wer dazwischen steht, wird mit durchbohrt.
func _fly_back(k: int, delta: float) -> void:
	var arrow := _arrows[k]
	var start: Vector2 = arrow["pos"]
	var owner_index := _m.index_of_id(arrow["owner"])
	if owner_index >= 0:
		var to := _m._positions[owner_index] - start
		if to.length_squared() > 0.01:
			arrow["dir"] = to.normalized()
	var step := _v("reflect_speed") * delta
	var end: Vector2 = start + arrow["dir"] * step
	arrow["pos"] = end
	arrow["left"] -= step
	_place(arrow)
	var hit_ids: Array = arrow.get_or_add("hit", [])
	var struck := PackedInt32Array() # ids
	for i in _m.find_near_segment(start, end, 0.12):
		if not hit_ids.has(_m._ids[i]):
			hit_ids.append(_m._ids[i])
			struck.append(_m._ids[i])
	var arrived := owner_index >= 0 and hit_ids.has(arrow["owner"])
	if arrived or arrow["left"] <= 0.0 or _m._resolve_walls(end).distance_squared_to(end) > 0.0001:
		_remove(k)
	if not struck.is_empty():
		_pending.append([struck, start - arrow["dir"]])


## Am Ende des Takts (EnemyManager._update): zurückgeschlagene Pfeile treffen jetzt.
func flush() -> void:
	while not _pending.is_empty():
		var entry: Array = _pending.pop_front()
		var indices := PackedInt32Array()
		for id: int in entry[0]:
			var index := _m.index_of_id(id)
			if index >= 0:
				indices.append(index)
		if not indices.is_empty():
			_m.hit(indices, _v("reflect_damage"), 3.0, PackedVector2Array([entry[1]]))


func _place(arrow: Dictionary) -> void:
	var node: Node3D = arrow["node"]
	var pos: Vector2 = arrow["pos"]
	var dir: Vector2 = arrow["dir"]
	node.position = Vector3(pos.x, HEIGHT, pos.y)
	node.rotation = Vector3(0.0, atan2(-dir.x, -dir.y), 0.0)


func _remove(k: int) -> void:
	_give_back(_arrows[k])
	_arrows.remove_at(k)


func _give_back(arrow: Dictionary) -> void:
	var node: Node3D = arrow["node"]
	node.visible = false
	(node.get_node("Trail") as Node3D).visible = true
	_spare.append(node)


func _v(key: String) -> float:
	return Balance.get_float("enemies.archer." + key)


# --- Aussehen ---

## Pfeil entlang -z, etwas dicker als echt, damit man ihn kommen sieht.
func _arrow_mesh() -> ArrayMesh:
	var kit := MeshKit.new()
	kit.limb(Vector3(0.0, 0.0, 0.45), Vector3(0.0, 0.0, -0.4), 0.016, 0.016, Color("#6b4a2c"), 0, 5)
	kit.blade(Vector3(0.0, 0.0, -0.38), Vector3(0.0, 0.0, -0.58), Vector3(0.06, 0.0, 0.0), 0.03, Color("#c9ced6"), 0, 0.6)
	for turn: float in [0.0, PI * 0.5]:
		kit.box(Vector3(0.0, 0.0, 0.38), Vector3(0.13, 0.008, 0.16), Color("#e9dcc0"), 0, Basis(Vector3.BACK, turn + PI * 0.25))
	return kit.build(WeaponModels.world_material(0.1, 0.7))


## Goldene Leuchtspur hinter dem Pfeil: golden = parierbar.
func _trail_mesh() -> ArrayMesh:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for turn: float in [0.0, PI * 0.5]:
		var side := Vector3(cos(turn), sin(turn), 0.0) * 0.045
		for corner: Array in [[side, 0.3, 1.0], [-side, 0.3, 1.0], [Vector3.ZERO, 2.6, 0.0]]:
			tool.set_color(Color(1.0, 0.75, 0.25, corner[2]))
			tool.add_vertex(corner[0] + Vector3(0.0, 0.0, corner[1]))
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	material.vertex_color_use_as_albedo = true
	material.albedo_color = Color(1.6, 1.6, 1.6)
	material.disable_fog = true
	var mesh := tool.commit()
	mesh.surface_set_material(0, material)
	return mesh
