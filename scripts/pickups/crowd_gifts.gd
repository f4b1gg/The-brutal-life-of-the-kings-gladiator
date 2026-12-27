class_name CrowdGifts
extends Node3D
## Geschenke des Publikums (M6, KONZEPT §3 "Gunst"): Bei voller Überladung wirft das Publikum Wein,
## Fleisch oder Trauben in die Arena.
##  - Der Wurf startet auf der Mauer in Blickrichtung und fliegt im Bogen. Er landet 3–5 m vor dem
##    Spieler im Bild. Ist dort Mauer oder Säule, landet er so wenig wie möglich daneben.
##  - Das Geschenk liegt 8 s (Lichtsäule und Ring am Boden zeigen die Stelle), die letzten 2 s blinkt es.
##  - Aufheben durch Drüberlaufen: Erst dann wirkt es (Favor.receive). Der Bodenring ist genau die
##    Aufheb-Reichweite. Geprüft wird der ganze Weg seit dem letzten Bild, damit auch der Kettenzug
##    (140 m/s) nicht darüber hinwegspringt.
##  - Die Modelle entstehen einmal beim Start (pool_size Stück) und werden wiederverwendet.
## Liegt ein Geschenk außerhalb des Bilds, zeigt ein grüner Pfeil am Bildrand hin (ThreatIndicator).
## Zahlen in balance.json unter gifts.throw, Farben unter gifts.look.

## Geschenk liegt im Sand / wurde aufgehoben.
signal landed(world_pos: Vector3)
signal picked_up

enum State { FREE, FLYING, LYING, COLLECTED }

const SEARCH_STEP_DEG := 10.0

class Drop:
	var state := State.FREE
	var kind := 0
	var order := 0 # wievielter Wurf (der älteste wird ersetzt, wenn alle Plätze belegt sind)
	var time := 0.0 # Zeit im jetzigen Zustand
	var start := Vector3.ZERO
	var landing := Vector3.ZERO # Punkt am Boden
	var model: Node3D
	var kinds: Array[Node3D] = [] # ein Modell pro Geschenk-Art, nur eins ist sichtbar
	var beacon: Node3D # Lichtsäule und Bodenring

## Für Tests: so viele Geschenke flogen in diesem Run, so viele wurden aufgehoben.
var thrown := 0
var collected := 0

var _player: Player
var _arena: Node3D
var _drops: Array[Drop] = []
var _last_player := Vector2.ZERO


func _ready() -> void:
	for i in Balance.get_int("gifts.throw.pool_size"):
		_drops.append(_create_drop())


func setup(player: Player, arena: Node3D) -> void:
	_player = player
	_arena = arena
	_last_player = _player_flat()
	player.favor.rewarded.connect(throw_gift)


## Neuer Run: alle Geschenke weg.
func clear() -> void:
	thrown = 0
	collected = 0
	for drop in _drops:
		_free_drop(drop)
	if _player != null:
		_last_player = _player_flat()


## So viele Geschenke fliegen oder liegen gerade.
func get_count() -> int:
	return get_spots().size()


## Landepunkte aller Geschenke, die fliegen oder liegen (für den Pfeil am Bildrand und Tests).
func get_spots() -> Array[Vector3]:
	var spots: Array[Vector3] = []
	for drop in _drops:
		if drop.state == State.FLYING or drop.state == State.LYING:
			spots.append(drop.landing)
	return spots


## Fliegt oder liegt gerade ein Geschenk?
func has_landed() -> bool:
	return not get_spots().is_empty()


## Für Tests: das zuletzt geworfene Geschenk.
func get_latest() -> Drop:
	var latest := _drops[0]
	for drop in _drops:
		if drop.order > latest.order:
			latest = drop
	return latest


## Das Publikum wirft ein Geschenk (Favor.Gift) vor den Spieler.
func throw_gift(kind: int) -> void:
	thrown += 1
	var drop := _next_drop()
	drop.state = State.FLYING
	drop.kind = kind
	drop.order = thrown
	drop.time = 0.0
	drop.landing = find_landing()
	drop.start = _find_start(drop.landing)
	for i in drop.kinds.size():
		drop.kinds[i].visible = i == kind
	drop.model.scale = Vector3.ONE
	drop.model.position = drop.start
	drop.model.visible = true
	drop.beacon.visible = false


## Landepunkt am Boden: zufällig 3–5 m vor dem Spieler im Bild. Ist dort überall Mauer oder Säule,
## sucht er immer weiter seitlich, zuletzt hinter dem Spieler.
func find_landing() -> Vector3:
	var near := Balance.get_float("gifts.throw.land_min")
	var far := Balance.get_float("gifts.throw.land_max")
	var spread := Balance.get_float("gifts.throw.land_spread_deg")
	for attempt in 12:
		var spot := _spot(randf_range(-spread, spread), randf_range(near, far))
		if _is_free_spot(spot):
			return spot
	for step in int(180.0 / SEARCH_STEP_DEG) + 1:
		for side: float in [1.0, -1.0]:
			for distance: float in [far, near]:
				var spot := _spot(step * SEARCH_STEP_DEG * side, distance)
				if _is_free_spot(spot):
					return spot
	return _spot(0.0, 0.0)


func _process(delta: float) -> void:
	if _player == null:
		return
	var from := _last_player
	var to := _player_flat()
	_last_player = to
	for drop in _drops:
		if drop.state == State.FREE:
			continue
		drop.time += delta
		match drop.state:
			State.FLYING:
				_update_flying(drop)
			State.LYING:
				_update_lying(drop, from, to)
			State.COLLECTED:
				_update_collected(drop)


func _update_flying(drop: Drop) -> void:
	var t := drop.time / Balance.get_float("gifts.throw.fly_time")
	if t >= 1.0:
		drop.state = State.LYING
		drop.time = 0.0
		drop.beacon.position = drop.landing
		drop.beacon.visible = true
		landed.emit(drop.landing)
		_place_lying(drop)
		return
	var pos := drop.start.lerp(_lying_position(drop), t)
	pos.y += Balance.get_float("gifts.throw.arc_height") * 4.0 * t * (1.0 - t)
	drop.model.position = pos
	var turns := Balance.get_float("gifts.look.tumble_turns") * TAU * t
	drop.model.rotation = Vector3(turns, turns * 0.4, 0.0)


func _update_lying(drop: Drop, from: Vector2, to: Vector2) -> void:
	var spot := Vector2(drop.landing.x, drop.landing.z)
	var closest := Geometry2D.get_closest_point_to_segment(spot, from, to)
	if closest.distance_to(spot) <= Balance.get_float("gifts.throw.pickup_radius"):
		drop.state = State.COLLECTED
		drop.time = 0.0
		drop.start = drop.model.position
		drop.model.visible = true
		drop.beacon.visible = false
		collected += 1
		picked_up.emit()
		_player.favor.receive(drop.kind)
		return
	var left := Balance.get_float("gifts.throw.lie_time") - drop.time
	if left <= 0.0:
		_free_drop(drop)
		return
	_place_lying(drop)
	var blinking := left < Balance.get_float("gifts.throw.blink_time")
	var shown := not blinking or fposmod(left * Balance.get_float("gifts.throw.blink_hz"), 1.0) < 0.6
	drop.model.visible = shown
	drop.beacon.visible = shown


## Aufgehoben: fliegt kurz zum Spieler und wird dabei kleiner.
func _update_collected(drop: Drop) -> void:
	var t := drop.time / Balance.get_float("gifts.throw.collect_time")
	if t >= 1.0:
		_free_drop(drop)
		return
	var chest := _player.global_position + Vector3.UP * Balance.get_float("xp.chest_height")
	drop.model.position = drop.start.lerp(chest, t)
	drop.model.scale = Vector3.ONE * (1.0 - t)


func _place_lying(drop: Drop) -> void:
	var bob := Balance.get_float("gifts.look.bob_height") * sin(drop.time * TAU * Balance.get_float("gifts.look.bob_hz"))
	drop.model.position = _lying_position(drop) + Vector3.UP * bob
	drop.model.rotation = Vector3(0.0, drop.time * TAU * Balance.get_float("gifts.look.spin_hz"), 0.0)


func _lying_position(drop: Drop) -> Vector3:
	return drop.landing + Vector3.UP * Balance.get_float("gifts.look.float_height")


func _free_drop(drop: Drop) -> void:
	drop.state = State.FREE
	drop.model.visible = false
	drop.beacon.visible = false


## Freier Platz, sonst der mit dem ältesten Geschenk.
func _next_drop() -> Drop:
	var oldest := _drops[0]
	for drop in _drops:
		if drop.state == State.FREE:
			return drop
		if drop.order < oldest.order:
			oldest = drop
	return oldest


# --- Wohin und woher ---

func _player_flat() -> Vector2:
	return Vector2(_player.global_position.x, _player.global_position.z)


## Punkt am Boden, "distance" Meter vom Spieler, "angle_deg" Grad links der Blickrichtung.
func _spot(angle_deg: float, distance: float) -> Vector3:
	var direction := _player.camera_rig.get_view_forward().rotated(Vector3.UP, deg_to_rad(angle_deg))
	var pos := _player.global_position + direction * distance
	return Vector3(pos.x, 0.0, pos.z)


## Weit genug weg von der Mauer, und keine Säule steht auf der Stelle oder zwischen ihr und dem Spieler?
func _is_free_spot(spot: Vector3) -> bool:
	var half: Vector2 = _arena.get_half_size() - Vector2.ONE * Balance.get_float("gifts.throw.wall_gap")
	if pow(spot.x / half.x, 2.0) + pow(spot.z / half.y, 2.0) >= 1.0:
		return false
	var flat := Vector2(spot.x, spot.z)
	for pillar: Vector3 in _arena.get_pillar_circles():
		var center := Vector2(pillar.x, pillar.y)
		var closest := Geometry2D.get_closest_point_to_segment(center, _player_flat(), flat)
		if closest.distance_to(center) < pillar.z + Balance.get_float("gifts.throw.pillar_gap"):
			return false
	return true


## Startpunkt des Wurfs: oben auf der Mauer, vom Landepunkt aus in Blickrichtung. So fliegt das
## Geschenk von vorne auf den Spieler zu und man sieht es kommen.
func _find_start(landing: Vector3) -> Vector3:
	var half: Vector2 = _arena.get_half_size()
	var forward := _player.camera_rig.get_view_forward()
	# Schnitt der Geraden landing + forward × t mit der Mauer-Ellipse.
	var p := Vector2(landing.x / half.x, landing.z / half.y)
	var d := Vector2(forward.x / half.x, forward.z / half.y)
	var a := d.length_squared()
	var b := p.dot(d)
	var c := p.length_squared() - 1.0
	var t := (-b + sqrt(maxf(0.0, b * b - a * c))) / a
	var start := landing + forward * maxf(0.0, t)
	start.y = Balance.get_float("arena.wall_height") + Balance.get_float("gifts.throw.start_above_wall")
	return start


# --- Modelle (per Code aus Grundformen) ---

func _create_drop() -> Drop:
	var drop := Drop.new()
	drop.model = Node3D.new()
	add_child(drop.model)
	for kind_model: Node3D in [_wine_model(), _meat_model(), _grapes_model()]: # Reihenfolge wie Favor.Gift
		kind_model.scale = Vector3.ONE * Balance.get_float("gifts.look.model_scale")
		drop.model.add_child(kind_model)
		drop.kinds.append(kind_model)
	drop.beacon = _beacon()
	add_child(drop.beacon)
	_free_drop(drop)
	return drop


## Weinschlauch: bauchiger Lederbeutel mit Hals und Korken.
func _wine_model() -> Node3D:
	var root := Node3D.new()
	_part(root, _sphere(0.2), Vector3.ZERO, "wine_skin").scale = Vector3(1.0, 1.25, 0.8)
	_part(root, _cylinder(0.05, 0.09, 0.2), Vector3(0.0, 0.29, 0.0), "wine_skin")
	_part(root, _cylinder(0.055, 0.055, 0.04), Vector3(0.0, 0.36, 0.0), "wine_band")
	_part(root, _cylinder(0.04, 0.04, 0.08), Vector3(0.0, 0.42, 0.0), "cork")
	return root


## Fleischkeule: dickes Fleisch oben, unten schaut der Knochen heraus. Leicht schräg.
func _meat_model() -> Node3D:
	var root := Node3D.new()
	var tilt := Node3D.new()
	tilt.rotation_degrees = Vector3(0.0, 0.0, 35.0)
	root.add_child(tilt)
	_part(tilt, _sphere(0.2), Vector3(0.0, 0.12, 0.0), "meat").scale = Vector3(1.0, 1.3, 1.0)
	_part(tilt, _cylinder(0.04, 0.04, 0.32), Vector3(0.0, -0.24, 0.0), "bone")
	_part(tilt, _sphere(0.06), Vector3(0.045, -0.41, 0.0), "bone")
	_part(tilt, _sphere(0.06), Vector3(-0.045, -0.41, 0.0), "bone")
	return root


## Trauben: vier Lagen Beeren, nach unten weniger, oben ein grüner Stiel.
func _grapes_model() -> Node3D:
	var root := Node3D.new()
	var berry := _sphere(0.085)
	for layer: Vector3 in [Vector3(0.16, 6, 0.14), Vector3(0.03, 5, 0.11), Vector3(-0.1, 3, 0.07), Vector3(-0.22, 1, 0.0)]: # Höhe, Anzahl, Radius
		for i in int(layer.y):
			var angle := TAU * i / layer.y + layer.x * 4.0
			_part(root, berry, Vector3(cos(angle) * layer.z, layer.x, sin(angle) * layer.z), "grape")
	_part(root, _cylinder(0.02, 0.025, 0.16), Vector3(0.0, 0.29, 0.0), "stem")
	return root


## Dünne Lichtsäule über dem Geschenk (nach oben ausblendend) und Ring am Boden (Radius = Aufheb-Reichweite).
func _beacon() -> Node3D:
	var root := Node3D.new()
	var color := Balance.get_color("hud.favor.gift_color")
	var height := Balance.get_float("gifts.look.beam_height")
	var radius := Balance.get_float("gifts.look.beam_radius")
	var beam_mesh := _cylinder(radius, radius, height)
	beam_mesh.cap_top = false
	beam_mesh.cap_bottom = false
	var beam := MeshInstance3D.new()
	beam.mesh = beam_mesh
	beam.position.y = Balance.get_float("gifts.look.beam_start") + height * 0.5
	var gradient := Gradient.new()
	gradient.set_color(0, Color(color, 0.0))
	gradient.set_color(1, Color(color, Balance.get_float("gifts.look.beam_alpha")))
	var texture := GradientTexture2D.new()
	texture.gradient = gradient
	texture.width = 4
	texture.fill_from = Vector2(0.0, 0.0)
	texture.fill_to = Vector2(0.0, 0.5) # der Mantel eines CylinderMesh nutzt nur die obere Hälfte der Textur
	beam.material_override = _glow_material(Color.WHITE)
	(beam.material_override as StandardMaterial3D).albedo_texture = texture
	beam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(beam)
	var torus := TorusMesh.new()
	torus.outer_radius = Balance.get_float("gifts.throw.pickup_radius")
	torus.inner_radius = torus.outer_radius - Balance.get_float("gifts.look.ring_width")
	var ring := MeshInstance3D.new()
	ring.mesh = torus
	ring.scale.y = 0.3
	ring.position.y = 0.03
	ring.material_override = _glow_material(Color(color, Balance.get_float("gifts.look.ring_alpha")))
	ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(ring)
	return root


func _part(parent: Node3D, mesh: Mesh, pos: Vector3, color_key: String) -> MeshInstance3D:
	var part := MeshInstance3D.new()
	part.mesh = mesh
	part.position = pos
	var material := StandardMaterial3D.new()
	material.albedo_color = Balance.get_color("gifts.look.colors." + color_key)
	material.roughness = Balance.get_float("look.roughness")
	part.material_override = material
	parent.add_child(part)
	return part


func _glow_material(color: Color) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	material.albedo_color = color
	return material


func _sphere(radius: float) -> SphereMesh:
	var sphere := SphereMesh.new()
	sphere.radius = radius
	sphere.height = radius * 2.0
	sphere.radial_segments = 16
	sphere.rings = 8
	return sphere


func _cylinder(top: float, bottom: float, height: float) -> CylinderMesh:
	var cylinder := CylinderMesh.new()
	cylinder.top_radius = top
	cylinder.bottom_radius = bottom
	cylinder.height = height
	cylinder.radial_segments = 16
	cylinder.rings = 1
	return cylinder
