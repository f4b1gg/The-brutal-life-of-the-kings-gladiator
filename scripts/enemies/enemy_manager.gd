class_name EnemyManager
extends Node3D
## Steuert alle Gegner gemeinsam (KONZEPT §6 Schritt 2, §9): Objekt-Pool, Verfolgen, Abstand halten.
##
## So läuft ein Physik-Takt (60-mal pro Sekunde):
## 1. Wunsch-Richtung: Rekruten laufen auf den Spieler zu, Magier halten 10–14 m Abstand.
## 2. Abstoßung: Gegner, die sich zu nahe kommen, schieben sich sanft auseinander.
##    Damit nicht jeder Gegner alle anderen prüfen muss, liegen sie in einem Raster.
##    Geprüft werden nur die 9 Nachbarfelder (räumliches Raster).
## 3. Überlappungen werden hart aufgelöst: untereinander, mit dem Spieler, den Säulen
##    und der Mauer. So gibt es keine Klumpen.
## Die Gegner haben keine Physik-Körper. Das spart bei 60–100 Gegnern viel Rechenzeit.
## Der Pool erzeugt alle Gegner einmal beim Start und blendet sie nur ein und aus.

enum Type { RECRUIT, MAGE }

var player: Node3D
## Wie lange die Gegner-Logik im letzten Physik-Takt gebraucht hat (Millisekunden).
var last_update_ms := 0.0

# Zustand aller aktiven Gegner. Index i gehört überall zum selben Gegner.
var _visuals: Array[Node3D] = []
var _positions := PackedVector2Array() # x und z auf dem Boden
var _velocities := PackedVector2Array()
var _types := PackedInt32Array()

var _pool := {} # Type -> Array der ausgeblendeten Gegner
var _grid := {} # Vector2i (Rasterfeld) -> Array der Gegner-Indizes

# Werte aus balance.json
var _radius: float
var _player_radius: float
var _speeds := {} # Type -> m/s
var _mage_min: float
var _mage_max: float
var _acceleration: float
var _stop_distance: float
var _slow_down_distance: float
var _separation_distance: float
var _separation_strength: float
var _blocking_cos: float
var _blocked_slide_factor: float
var _push_iterations: int
var _spawn_jitter: float
var _wall_half_size: Vector2
var _pillar_centers := PackedVector2Array()
var _pillar_radii := PackedFloat32Array()


func _ready() -> void:
	_radius = Balance.get_float("enemy_size.body_radius")
	_player_radius = Balance.get_float("player.body_radius")
	_speeds[Type.RECRUIT] = Balance.get_float("enemies.recruit.speed")
	_speeds[Type.MAGE] = Balance.get_float("enemies.mage.speed")
	_mage_min = Balance.get_float("enemies.mage.keep_distance_min")
	_mage_max = Balance.get_float("enemies.mage.keep_distance_max")
	_acceleration = Balance.get_float("steering.acceleration")
	_stop_distance = _radius + _player_radius + Balance.get_float("steering.contact_gap")
	_slow_down_distance = Balance.get_float("steering.slow_down_distance")
	_separation_distance = _radius * 2.0 + Balance.get_float("steering.separation_gap")
	_separation_strength = Balance.get_float("steering.separation_strength")
	_blocking_cos = cos(deg_to_rad(Balance.get_float("steering.blocking_angle_deg")))
	_blocked_slide_factor = Balance.get_float("steering.blocked_slide_factor")
	_push_iterations = Balance.get_int("steering.push_iterations")
	_spawn_jitter = Balance.get_float("steering.spawn_jitter")
	_create_pool()


## Verbindet den Manager mit Spieler und Arena (ruft main.gd beim Start auf).
func setup(p_player: Node3D, arena: Node) -> void:
	player = p_player
	_wall_half_size = arena.get_half_size() - Vector2(_radius, _radius)
	for circle: Vector3 in arena.get_pillar_circles():
		_pillar_centers.append(Vector2(circle.x, circle.y))
		_pillar_radii.append(circle.z + _radius)


## Holt einen Gegner aus dem Pool und stellt ihn an "world_pos". false = Pool leer.
func spawn(type: Type, world_pos: Vector3) -> bool:
	var free: Array = _pool[type]
	if free.is_empty():
		push_warning("Gegner-Pool leer für Typ %d. Pool-Größe in balance.json erhöhen." % type)
		return false
	var visual: Node3D = free.pop_back()
	# Kleiner Zufallsversatz, damit zwei Gegner nie exakt auf demselben Punkt stehen.
	var jitter := Vector2(randf_range(-1.0, 1.0), randf_range(-1.0, 1.0)) * _spawn_jitter
	var pos := Vector2(world_pos.x, world_pos.z) + jitter
	visual.position = Vector3(pos.x, 0.0, pos.y)
	visual.visible = true
	visual.reset_physics_interpolation()
	_visuals.append(visual)
	_positions.append(pos)
	_velocities.append(Vector2.ZERO)
	_types.append(type)
	return true


## Gibt Gegner Nummer "index" an den Pool zurück (z. B. wenn er stirbt).
func despawn(index: int) -> void:
	var visual := _visuals[index]
	visual.visible = false
	_pool[_types[index]].append(visual)
	# Den letzten Gegner an die freie Stelle setzen, dann das Ende abschneiden (schnell).
	var last := _visuals.size() - 1
	_visuals[index] = _visuals[last]
	_positions[index] = _positions[last]
	_velocities[index] = _velocities[last]
	_types[index] = _types[last]
	_visuals.remove_at(last)
	_positions.remove_at(last)
	_velocities.remove_at(last)
	_types.remove_at(last)


func clear() -> void:
	for i in range(_visuals.size() - 1, -1, -1):
		despawn(i)


## Anzahl aktiver Gegner, optional nur von einem Typ.
func get_count(type: int = -1) -> int:
	if type < 0:
		return _positions.size()
	return _types.count(type)


func get_positions() -> PackedVector2Array:
	return _positions


func get_types() -> PackedInt32Array:
	return _types


func get_radius() -> float:
	return _radius


func _physics_process(delta: float) -> void:
	var start_usec := Time.get_ticks_usec()
	_update(delta)
	last_update_ms = (Time.get_ticks_usec() - start_usec) / 1000.0


func _update(delta: float) -> void:
	if player == null or _positions.is_empty():
		return
	var player_pos := Vector2(player.global_position.x, player.global_position.z)
	_rebuild_grid()

	for i in _positions.size():
		var desired := _steer(i, player_pos)
		_velocities[i] = _velocities[i].move_toward(desired, _acceleration * delta)
		_positions[i] += _velocities[i] * delta

	for _iteration in _push_iterations:
		_resolve_enemy_overlaps()
	for i in _positions.size():
		_positions[i] = _resolve_static(_positions[i], player_pos)
		_visuals[i].position = Vector3(_positions[i].x, 0.0, _positions[i].y)


## Wunsch-Geschwindigkeit: Ziel (Spieler bzw. Abstand halten) plus sanftes Wegschieben von Nachbarn.
## Steht ein Rekrut direkt hinter einem anderen (der näher am Spieler ist), drängelt er nicht,
## sondern weicht seitlich aus und kreist um die Menge. Sonst quetscht die Menge sich zusammen.
func _steer(i: int, player_pos: Vector2) -> Vector2:
	var pos := _positions[i]
	var to_player := player_pos - pos
	var distance := to_player.length()
	var direction := to_player / distance if distance > 0.001 else Vector2.ZERO
	var push := Vector2.ZERO
	var blocked := false
	var blocker_side := 0.0 # > 0: Vordermann eher links, < 0: eher rechts
	var cell := _cell_of(pos)
	var separation_sq := _separation_distance * _separation_distance
	for dx in range(-1, 2):
		for dy in range(-1, 2):
			var members: Variant = _grid.get(Vector2i(cell.x + dx, cell.y + dy))
			if members == null:
				continue
			for j: int in members:
				if j == i:
					continue
				var offset := pos - _positions[j]
				# Erst grob mit dem Quadrat vergleichen (spart die teure Wurzel bei weit entfernten Nachbarn).
				var gap_sq := offset.length_squared()
				if gap_sq >= separation_sq or gap_sq < 0.00000001:
					continue
				var gap := sqrt(gap_sq)
				var toward_neighbor := -offset / gap
				push += -toward_neighbor * (1.0 - gap / _separation_distance)
				if toward_neighbor.dot(direction) > _blocking_cos:
					blocked = true
					blocker_side += direction.cross(toward_neighbor)

	var desired := _target_velocity(i, distance, direction)
	if blocked and _types[i] == Type.RECRUIT and desired != Vector2.ZERO:
		var left := Vector2(-direction.y, direction.x)
		if is_zero_approx(blocker_side):
			blocker_side = 1.0 if i % 2 == 0 else -1.0 # genau dahinter: feste Seite pro Gegner
		var slide := -left if blocker_side > 0.0 else left
		desired = slide * desired.length() * _blocked_slide_factor
	return desired + push * _separation_strength


## Wohin will der Gegner? Rekruten: zum Spieler. Magier: in 10–14 m Abstand bleiben.
func _target_velocity(i: int, distance: float, direction: Vector2) -> Vector2:
	var speed: float = _speeds[_types[i]]
	if _types[i] == Type.MAGE:
		if distance < _mage_min:
			return -direction * speed
		if distance > _mage_max:
			return direction * speed
		return Vector2.ZERO
	# Rekrut: läuft bis auf Kontaktabstand heran und bremst kurz davor ab.
	var factor := clampf((distance - _stop_distance) / _slow_down_distance, 0.0, 1.0)
	return direction * speed * factor


## Harte Korrektur: Zwei Gegner, die sich überlappen, werden je zur Hälfte auseinandergeschoben.
func _resolve_enemy_overlaps() -> void:
	var min_distance := _radius * 2.0
	var min_sq := min_distance * min_distance
	for i in _positions.size():
		var cell := _cell_of(_positions[i])
		for dx in range(-1, 2):
			for dy in range(-1, 2):
				var members: Variant = _grid.get(Vector2i(cell.x + dx, cell.y + dy))
				if members == null:
					continue
				for j: int in members:
					if j <= i:
						continue
					var offset := _positions[i] - _positions[j]
					var distance_sq := offset.length_squared()
					if distance_sq >= min_sq:
						continue
					var distance := sqrt(distance_sq)
					# Genau übereinander: in eine feste, pro Gegner andere Richtung schieben.
					var normal := offset / distance if distance > 0.0001 else Vector2.RIGHT.rotated(float(i))
					var correction := normal * (min_distance - distance) * 0.5
					_positions[i] += correction
					_positions[j] -= correction


## Spieler, Säulen und Mauer: Gegner werden aus ihnen herausgeschoben.
func _resolve_static(pos: Vector2, player_pos: Vector2) -> Vector2:
	pos = _push_out_of_circle(pos, player_pos, _player_radius + _radius)
	for k in _pillar_centers.size():
		pos = _push_out_of_circle(pos, _pillar_centers[k], _pillar_radii[k])
	var ellipse := pow(pos.x / _wall_half_size.x, 2.0) + pow(pos.y / _wall_half_size.y, 2.0)
	if ellipse > 1.0:
		pos /= sqrt(ellipse)
	return pos


func _push_out_of_circle(pos: Vector2, center: Vector2, min_distance: float) -> Vector2:
	var offset := pos - center
	var distance := offset.length()
	if distance >= min_distance:
		return pos
	if distance < 0.0001:
		return center + Vector2.RIGHT * min_distance
	return center + offset / distance * min_distance


func _rebuild_grid() -> void:
	_grid.clear()
	for i in _positions.size():
		var key := _cell_of(_positions[i])
		var members: Variant = _grid.get(key)
		if members == null:
			_grid[key] = [i]
		else:
			members.append(i)


func _cell_of(pos: Vector2) -> Vector2i:
	return Vector2i(floori(pos.x / _separation_distance), floori(pos.y / _separation_distance))


## Erzeugt alle Gegner einmal beim Start (Graukasten: Kapsel-Körper + Kugel-Kopf).
## Alle Gegner eines Typs teilen sich Formen und Material, das spart Speicher.
func _create_pool() -> void:
	var body_height := Balance.get_float("enemy_size.body_height")
	var head_radius := Balance.get_float("enemy_size.head_radius")
	var head_height := Balance.get_float("enemy_size.head_center_height")
	var capsule := CapsuleMesh.new()
	capsule.radius = _radius
	capsule.height = body_height
	var sphere := SphereMesh.new()
	sphere.radius = head_radius
	sphere.height = head_radius * 2.0

	var setup_per_type := {
		Type.RECRUIT: ["Recruit", "look.recruit_color", "enemies.pool_size.recruit"],
		Type.MAGE: ["Mage", "look.mage_color", "enemies.pool_size.mage"],
	}
	for type: int in setup_per_type:
		var info: Array = setup_per_type[type]
		var mat := Greybox.material(Balance.get_color(info[1]))
		_pool[type] = []
		for n in Balance.get_int(info[2]):
			var root := Node3D.new()
			root.name = "%s%d" % [info[0], n]
			root.visible = false
			add_child(root)
			var body := MeshInstance3D.new()
			body.mesh = capsule
			body.material_override = mat
			body.position.y = body_height * 0.5
			root.add_child(body)
			var head := MeshInstance3D.new()
			head.mesh = sphere
			head.material_override = mat
			head.position.y = head_height
			root.add_child(head)
			_pool[type].append(root)
