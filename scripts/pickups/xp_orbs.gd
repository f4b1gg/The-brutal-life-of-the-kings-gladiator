class_name XpOrbs
extends Node3D
## XP-Kugeln (M5, KONZEPT §3 "Level-up" und §9 "Objekt-Pools"):
##  - Jeder getötete Gegner lässt eine Kugel fallen (Wert pro Typ in balance.json unter xp.per_enemy:
##    Rekrut 1, Schildträger 4, Speerkämpfer 3, Magier 3). Sie springt kurz hoch und schwebt dann
##    wippend über dem Boden. Große Kugeln (ab 3 XP) sind größer und heller.
##  - Kommt der Spieler in den Sammelradius (2 m, Karte "Pickup Radius" +0,8 m pro Stufe), fliegt die
##    Kugel immer schneller zu ihm und gibt ihre XP an Player.experience.
##  - Zu Beginn jeder Welle fliegen alle liegen gebliebenen Kugeln von selbst zum Spieler (gather).
##  - Alle Kugeln sind ein einziges MultiMesh (ein Zeichenaufruf, auch bei 300 Kugeln). Die Daten
##    liegen in parallelen Listen; eine eingesammelte Kugel tauscht mit der letzten (wie im EnemyManager).
##  - Mehr als pool_size Kugeln gibt es nicht: Dann wandert der Wert in die nächste liegende Kugel.

## Eine Kugel wurde eingesammelt (Wert in XP).
signal orb_collected(value: int)

const TYPE_KEYS := {
	EnemyManager.Type.RECRUIT: "recruit",
	EnemyManager.Type.MAGE: "mage",
	EnemyManager.Type.SHIELD: "shield",
	EnemyManager.Type.SPEAR: "spear",
	EnemyManager.Type.GIANT: "giant",
	EnemyManager.Type.ARCHER: "archer",
	EnemyManager.Type.CHAMPION: "champion",
}

## Für Tests: false = tote Gegner lassen keine Kugeln fallen (alte Checks ohne Level-ups).
var enabled := true
## Für Tests: so viele XP wurden in diesem Run eingesammelt.
var collected := 0.0

var _player: Player
var _multimesh: MultiMesh
var _count := 0
var _positions := PackedVector3Array() # aktuelle Position (fliegend: frei im Raum)
var _values := PackedInt32Array()
var _ages := PackedFloat32Array()
var _speeds := PackedFloat32Array() # 0 = liegt, > 0 = fliegt zum Spieler


func _ready() -> void:
	var pool := Balance.get_int("xp.pool_size")
	_positions.resize(pool)
	_values.resize(pool)
	_ages.resize(pool)
	_speeds.resize(pool)
	_create_multimesh(pool)


func setup(enemies: EnemyManager, player: Player) -> void:
	_player = player
	enemies.enemy_killed.connect(_on_enemy_killed)


func get_count() -> int:
	return _count


## Für Tests: Position und Wert einer Kugel.
func get_orb(index: int) -> Dictionary:
	return {"position": _positions[index], "value": _values[index], "flying": _speeds[index] > 0.0}


## Sammelradius mit der Karte "Pickup Radius".
func get_pickup_radius() -> float:
	var bonus := _player.upgrades.bonus("pickup_radius") if _player != null else 0.0
	return Balance.get_float("xp.pickup_radius") + bonus


## Lässt eine Kugel mit "value" XP an "ground_pos" fallen (für tote Gegner und Tests).
## scatter = false: genau an der Stelle (für Tests), sonst zufällig im Umkreis scatter_radius.
func spawn(ground_pos: Vector3, value: int, scatter: bool = true) -> void:
	if value <= 0:
		return
	if _count >= _positions.size():
		_merge_into_nearest(ground_pos, value)
		return
	var angle := randf() * TAU
	var offset := Vector3(cos(angle), 0.0, sin(angle)) * randf() * Balance.get_float("xp.scatter_radius") if scatter else Vector3.ZERO
	_positions[_count] = Vector3(ground_pos.x + offset.x, Balance.get_float("xp.float_height"), ground_pos.z + offset.z)
	_values[_count] = value
	_ages[_count] = 0.0
	_speeds[_count] = 0.0
	_count += 1


## Alle liegenden Kugeln fliegen zum Spieler (neue Welle und Sieg über den Riesen), nichts bleibt liegen.
func gather() -> void:
	for i in _count:
		_speeds[i] = maxf(_speeds[i], Balance.get_float("xp.fly_speed_start"))


## Neuer Run: alle Kugeln weg.
func clear() -> void:
	_count = 0
	collected = 0.0
	_multimesh.visible_instance_count = 0


func _on_enemy_killed(type: int, world_pos: Vector3) -> void:
	if enabled:
		spawn(world_pos, Balance.get_int("xp.per_enemy." + TYPE_KEYS[type]))


func _process(delta: float) -> void:
	if _player == null:
		return
	var target := _player.global_position + Vector3.UP * Balance.get_float("xp.chest_height")
	var radius := get_pickup_radius()
	var float_height := Balance.get_float("xp.float_height")
	var bob_height := Balance.get_float("xp.bob_height")
	var bob_speed := TAU * Balance.get_float("xp.bob_hz")
	var pop_height := Balance.get_float("xp.pop_height")
	var pop_time := Balance.get_float("xp.pop_time")
	var collect_distance := Balance.get_float("xp.collect_distance")
	var acceleration := Balance.get_float("xp.fly_acceleration")
	var max_speed := Balance.get_float("xp.fly_speed_max")
	var i := 0
	while i < _count:
		_ages[i] += delta
		var pos := _positions[i]
		if _speeds[i] <= 0.0:
			# Liegt: wippen (und am Anfang kurz hochspringen), bis der Spieler nah genug ist.
			var age := _ages[i]
			pos.y = float_height + bob_height * sin(age * bob_speed)
			if age < pop_time:
				pos.y += pop_height * sin(PI * age / pop_time)
			_positions[i] = pos
			if Vector2(pos.x - target.x, pos.z - target.z).length() <= radius:
				_speeds[i] = Balance.get_float("xp.fly_speed_start")
		if _speeds[i] > 0.0:
			_speeds[i] = minf(_speeds[i] + acceleration * delta, max_speed)
			var to_player := target - pos
			var distance := to_player.length()
			var step := _speeds[i] * delta
			if distance <= collect_distance + step:
				_collect(i)
				continue # an Stelle i liegt jetzt die bisher letzte Kugel
			_positions[i] = pos + to_player / distance * step
		i += 1
	_update_multimesh()


func _collect(index: int) -> void:
	var value := _values[index]
	_count -= 1
	if index != _count:
		_positions[index] = _positions[_count]
		_values[index] = _values[_count]
		_ages[index] = _ages[_count]
		_speeds[index] = _speeds[_count]
	collected += value
	orb_collected.emit(value)
	_player.experience.add(value)


func _merge_into_nearest(ground_pos: Vector3, value: int) -> void:
	var best := 0
	var best_distance := INF
	for i in _count:
		var distance := Vector2(_positions[i].x - ground_pos.x, _positions[i].z - ground_pos.z).length_squared()
		if distance < best_distance:
			best_distance = distance
			best = i
	_values[best] += value


func _update_multimesh() -> void:
	var big_from := Balance.get_int("xp.big_from")
	var small_radius := Balance.get_float("xp.small_radius")
	var big_radius := Balance.get_float("xp.big_radius")
	# Instanz-Farben rechnet Godot linear; ohne Umrechnung wirkt das Grün blass.
	var small_color := Balance.get_color("xp.small_color").srgb_to_linear()
	var big_color := Balance.get_color("xp.big_color").srgb_to_linear()
	_multimesh.visible_instance_count = _count
	for i in _count:
		var big := _values[i] >= big_from
		var scale := big_radius if big else small_radius
		_multimesh.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3.ONE * scale), _positions[i]))
		_multimesh.set_instance_color(i, big_color if big else small_color)


func _create_multimesh(pool: int) -> void:
	var sphere := SphereMesh.new()
	sphere.radius = 1.0
	sphere.height = 2.0
	sphere.radial_segments = 12
	sphere.rings = 6
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.vertex_color_use_as_albedo = true
	# Leuchten: Farbe über 1 hinaus (HDR), damit die Kugeln auch im Schatten hell bleiben.
	var energy := Balance.get_float("xp.energy")
	material.albedo_color = Color(energy, energy, energy, 1.0)
	sphere.material = material
	_multimesh = MultiMesh.new()
	_multimesh.transform_format = MultiMesh.TRANSFORM_3D
	_multimesh.use_colors = true
	_multimesh.mesh = sphere
	_multimesh.instance_count = pool
	_multimesh.visible_instance_count = 0
	var instance := MultiMeshInstance3D.new()
	instance.name = "Orbs"
	instance.multimesh = _multimesh
	instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# Die Kugeln bewegen sich in jedem Bild selbst. Ohne diese Zeile schrieb Godot alle paar Sekunden eine
	# Warnung, und allein die hielt das Spiel 60 bis 75 ms an (Fabi 2026-12-28: "jetzt fängt es an zu laggen").
	instance.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	# Die ganze Arena als Sichtbarkeits-Kasten, sonst schneidet die Kamera Kugeln am Rand ab.
	instance.custom_aabb = AABB(Vector3(-200.0, -5.0, -200.0), Vector3(400.0, 10.0, 400.0))
	add_child(instance)
