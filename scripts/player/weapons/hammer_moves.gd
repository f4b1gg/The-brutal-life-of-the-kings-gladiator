class_name HammerMoves
extends RefCounted
## Kriegshammer (Fabi 2026-12-28, ersetzt das Kettenmesser): langsam, aber jeder Schlag bebt. Gehört zum
## Waffen-Knoten (scripts/player/sword.gd), der Parade, Konter, Abklingzeiten und Eingaben erledigt.
##   LMB = Bodenschlag (attack): Einschlag vor den Füßen, trifft alle im Umkreis smash.radius (Karte
##         "Smash Radius"), schleudert sie weg und betäubt sie kurz. Jeder dritte Schlag ohne lange Pause
##         reißt einen Erdspalt auf, der als Linie nach vorne läuft (ShockWaves).
##   RMB = Hammersprung (start_rmb): hoch über die Menge, oben kurz schweben und zielen, dann auf den Kreis
##         stürzen (höchstens range Meter weit). In der Luft trifft ihn nichts, unten kracht der Hammer ein.
##   Q   = Himmelsfall (start_ult), zwei Phasen: Phase 1 reißt alle im Umkreis in die Luft
##         (EnemyManager.lift), Phase 2 schmettert sie zu Boden, dazu Blitze. Die ganze Zeit unverwundbar.
## Werte in balance.json unter hammer.smash, hammer.leap und hammer.ult.
## Verwandlungs-Karten (Werte unter transforms):
##   Earthsplitter = Jeder Bodenschlag reißt einen Erdspalt auf, nicht nur jeder dritte.
##   Gravity Well  = Während des Sprungs zieht der Landeplatz alle Gegner im Umkreis an.
##   Tremor        = Nach der Landung bebt die Stelle noch pulses Mal nach.
##   Thunderstorm  = Nach dem Himmelsfall schlagen noch bolts Blitze in zufällige Gegner ein.

enum Phase { NONE, LEAP, LAND, LIFT, SLAM }
enum Leap { RISE, HANG, DIVE }

var phase := Phase.NONE
## Für Tests: Summen seit dem Start.
var smashes := 0
var smash_hits := 0
var fissures := 0
var leap_landings := 0
var leap_hits := 0
var lifted := 0
var ult_hits := 0
var tremors := 0
var bolts := 0

var _sword: Sword
var _left := 0.0
var _goal := Vector2.ZERO
var _leap := Leap.RISE # Teil des Sprungs
var _start := Vector2.ZERO # Absprung
var _height := 0.0
var _dive_from := 0.0
var _dive_time := 0.2
var _glide := Vector2.ZERO
var _early := false # schon beim Steigen geklickt: oben sofort stürzen
var _marker: MeshInstance3D
var _lift_ids: Array[int] = []
# Nachbeben: Einträge {"center": Vector2, "left": Sekunden bis zum nächsten, "pulses": wie viele noch}
var _tremors: Array[Dictionary] = []
var _bolts_left := 0
var _bolt_timer := 0.0


func _init(sword: Sword) -> void:
	_sword = sword


## Der Hammer verlässt die Hand nie.
func is_away() -> bool:
	return false


func is_airborne() -> bool:
	return phase == Phase.LEAP


func reset() -> void:
	phase = Phase.NONE
	_left = 0.0
	_lift_ids.clear()
	_tremors.clear()
	_bolts_left = 0
	if _marker != null:
		_marker.visible = false
	_sword._player.camera_rig.tilt_to(0.0, 9.0)


func dispose() -> void:
	if _marker != null:
		_marker.queue_free()
		_marker = null


# --- Bodenschlag (LMB) ---

func attack() -> void:
	var speed := _sword.attack_speed()
	_sword.next_combo_step()
	var heavy := _sword.combo_step == 2
	var animation: String = ["smash", "smash2", "smash3"][_sword.combo_step]
	_sword._start_swing(_sword._anim(animation), _v("smash.interval") / speed, _v("smash.hit_time") / speed, _smash.bind(_sword.lmb_damage(), heavy))


func smash_radius() -> float:
	return _v("smash.radius") + _sword._card("hammer_radius")


func _smash(damage: float, heavy: bool) -> void:
	smashes += 1
	var forward := _sword._forward_flat().normalized()
	var center := _sword._player_flat() + forward * _v("smash.offset")
	_sword.acted.emit("smash_heavy" if heavy else "smash")
	smash_hits += _strike_circle(center, smash_radius(), damage * (_v("smash.heavy_damage") if heavy else 1.0), _v("smash.knockback"), _v("smash.stun"), "hammer_smash", _sword._player_flat())
	if heavy or _sword._has("hammer_fissure"):
		_split_ground(center, forward, damage)


## Der Erdspalt: eine Linie nach vorne, trifft jeden darauf einmal.
func _split_ground(center: Vector2, forward: Vector2, damage: float) -> void:
	fissures += 1
	_sword.waves.launch({
		"kind": "fissure", "center": center, "dir": forward,
		"width": _v("fissure.width"), "range": _v("fissure.range"), "speed": _v("fissure.speed"),
		"damage": damage * _v("fissure.damage_factor") * (1.0 + _t("hammer_fissure.boost")), "knockback": _v("fissure.knockback"), "stun": _v("fissure.stun"),
		"steal": "hammer_smash",
	})


## Einschlag: alle im Umkreis bekommen Schaden, fliegen von "origin" weg und sind betäubt.
func _strike_circle(center: Vector2, radius: float, damage: float, knockback: float, stun: float, steal: String, origin: Vector2) -> int:
	var enemies := _sword._enemies
	var targets := enemies.find_in_circle(center, radius)
	if targets.is_empty():
		return 0
	var ids := enemies.get_ids()
	var hit_ids: Array[int] = []
	for i in targets:
		hit_ids.append(ids[i])
	enemies.hit(targets, damage, knockback, PackedVector2Array([origin]))
	_sword._rage().on_damage_dealt(enemies.last_damage_dealt, steal)
	for id in hit_ids:
		enemies.stun(enemies.index_of_id(id), stun, origin)
	return hit_ids.size()


# --- Hammersprung (RMB) ---

func leap_range() -> float:
	return _v("leap.range") + _sword._card("leap_range")


func leap_damage() -> float:
	return _sword._damage(_v("leap.damage")) * (1.0 + _sword._card("leap_damage"))


## Der Sprung hat drei Teile (Fabi 2026-12-28, dritter Playtest: "nach oben springen und dann noch eine
## kurze Sekunde haben, um zu entscheiden, wo man genau landen will"):
##   RISE  rise_time Sekunden steil nach oben bis height, schon ein Stück in Richtung Ziel. Der Blick neigt
##         sich dabei von selbst nach unten, damit das Ziel unter dem Fadenkreuz bleibt.
##   HANG  höchstens hang_time Sekunden fast schwerelos auf der Stelle. Der Zielkreis am Boden folgt dem
##         Fadenkreuz. Ein Klick (links oder rechts) stürzt sofort, auch einer schon während RISE.
##   DIVE  in dive_time Sekunden hinunter auf den Kreis, der Blick richtet sich wieder auf.
func start_rmb() -> void:
	var player := _sword._player
	_start = _sword._player_flat()
	_height = 0.0
	_early = false
	_leap = Leap.RISE
	_left = _v("leap.rise_time")
	phase = Phase.LEAP
	_aim()
	var distance := _goal.distance_to(_start)
	_glide = (_goal - _start).normalized() * minf(_v("leap.glide_speed") * _left, maxf(0.0, distance - _v("leap.keep_back"))) / _left
	# Von oben gesehen liegt dasselbe Ziel viel steiler: Um diesen Winkel neigt sich der Blick.
	var rig := player.camera_rig
	var eye := _v("leap.height") + Balance.get_float("camera.eye_height")
	var steep := -atan2(eye, maxf(1.0, distance - _glide.length() * _left))
	rig.tilt_to(clampf(steep - rig.get_pitch(), -_v("leap.tilt_max"), 0.0), 7.0)
	player.start_flight()
	_sword._play_stretched(_sword._anim("leap_up"), _left)


## Zielkreis unter das Fadenkreuz, höchstens leap_range() vom Absprung entfernt und immer in der Arena.
func _aim() -> void:
	var goal := _sword.get_leap_target(leap_range() * 2.0)
	var offset := Vector2(goal.x, goal.z) - _start
	if offset.length() > leap_range():
		offset = offset.normalized() * leap_range()
	_goal = _sword._enemies._resolve_walls(_start + offset)
	_show_marker(Vector3(_goal.x, 0.0, _goal.y))


## Für Tests: Schwebt er gerade und kann zielen?
func is_aiming() -> bool:
	return phase == Phase.LEAP and _leap == Leap.HANG


func get_goal() -> Vector2:
	return _goal


func _fly(delta: float) -> void:
	var player := _sword._player
	var top := _v("leap.height")
	var speed := Vector2.ZERO
	_left -= delta
	match _leap:
		Leap.RISE:
			var t := clampf(1.0 - _left / _v("leap.rise_time"), 0.0, 1.0)
			_height = top * (1.0 - (1.0 - t) * (1.0 - t))
			speed = _glide
			_early = _early or _sword.take_click()
			if _left <= 0.0:
				_leap = Leap.HANG
				_left = _v("leap.hang_time")
				_sword._play(_sword._anim("leap_hang"), 0.08)
				_sword.acted.emit("hang")
		Leap.HANG:
			_aim()
			# Fast schwerelos: sinkt nur ein bisschen.
			_height = top - 0.5 * pow(1.0 - _left / _v("leap.hang_time"), 2.0)
			if _left <= 0.0 or _early or _sword.take_click():
				_dive()
		Leap.DIVE:
			var t := clampf(1.0 - _left / _dive_time, 0.0, 1.0)
			_height = _dive_from * (1.0 - t * t)
			speed = (_goal - _sword._player_flat()) / maxf(delta, _left + delta * 0.5)
	if phase == Phase.LEAP:
		player.fly(speed, _height)
	if _leap == Leap.DIVE and _left <= 0.0:
		_land()


func _dive() -> void:
	_leap = Leap.DIVE
	# Weite Sprünge stürzen eine Spur länger.
	_dive_time = _v("leap.dive_time") + 0.006 * _goal.distance_to(_sword._player_flat())
	_left = _dive_time
	_dive_from = _height
	_sword._player.camera_rig.tilt_to(0.0, 9.0)
	_sword._play_stretched(_sword._anim("leap_down"), _dive_time / 0.42)
	_sword.acted.emit("dive")


## true = Sprung oder Landung läuft noch.
func update_rmb(delta: float) -> bool:
	match phase:
		Phase.LEAP:
			if _sword._has("hammer_gravity"):
				_sword._enemies.pull(_goal, _t("hammer_gravity.radius"), _t("hammer_gravity.pull_speed") * delta, 0.6)
			_fly(delta)
			return true
		Phase.LAND:
			_left -= delta
			if _left > 0.0:
				return true
			phase = Phase.NONE
	return false


func _land() -> void:
	phase = Phase.LAND
	_left = _v("leap.recover_time") / _sword.attack_speed()
	_sword._player.end_flight()
	_marker.visible = false
	leap_landings += 1
	var center := _sword._player_flat()
	_sword.acted.emit("crash")
	_sword.show_ring(_v("leap.radius"))
	leap_hits += _strike_circle(center, _v("leap.radius"), leap_damage(), _v("leap.knockback"), _v("leap.stun"), "hammer_leap", center)
	if _sword._has("hammer_tremor"):
		_tremors.append({"center": center, "left": _t("hammer_tremor.interval"), "pulses": int(_t("hammer_tremor.pulses"))})


## Zielkreis am Boden, solange er fliegt: füllt sich, bis er von selbst stürzt.
func _show_marker(goal: Vector3) -> void:
	if _marker == null:
		_marker = MeshInstance3D.new()
		var plane := PlaneMesh.new()
		plane.size = Vector2(2.0, 2.0)
		_marker.mesh = plane
		var material := ShaderMaterial.new()
		material.shader = preload("res://shaders/telegraph.gdshader")
		material.render_priority = 6
		_marker.material_override = material
		_marker.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_marker.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
		_marker.top_level = true
		_sword.add_child(_marker)
		_marker.set_instance_shader_parameter(&"tint", Balance.get_color("weapons.colors.hammer").lightened(0.25))
		_marker.set_instance_shader_parameter(&"half_angle", 4.0)
	var size := _v("leap.radius")
	_marker.visible = true
	_marker.global_position = Vector3(goal.x, 0.06, goal.z)
	_marker.scale = Vector3(size, 1.0, size)
	_marker.set_instance_shader_parameter(&"progress", 0.15 if _leap == Leap.RISE else 1.0 - _left / _v("leap.hang_time"))


# --- Himmelsfall (Ulti, Taste Q) ---

## Geht immer (auch ohne Gegner in der Nähe).
func can_ult() -> bool:
	return true


func ult_radius() -> float:
	return _v("ult.radius") + _sword._card("hammer_ult_radius")


func ult_damage() -> float:
	return _sword._damage(_v("ult.damage")) * (1.0 + _sword._card("hammer_ult_damage"))


func start_ult() -> void:
	phase = Phase.LIFT
	_left = _v("ult.lift_time")
	_sword.set_ult_invulnerable(true)
	_sword._play_stretched(_sword._anim("lift"), _v("ult.lift_time"))
	_sword.acted.emit("lift")
	var enemies := _sword._enemies
	var center := _sword._player_flat()
	_sword.show_ring(ult_radius())
	_lift_ids.clear()
	for i in enemies.find_in_circle(center, ult_radius()):
		_lift_ids.append(enemies.get_ids()[i])
	for id in _lift_ids:
		enemies.lift(enemies.index_of_id(id), _v("ult.height"), _v("ult.lift_time") + 0.3)
	lifted += _lift_ids.size()


## true = die Ulti läuft noch.
func update_ult(delta: float) -> bool:
	match phase:
		Phase.LIFT:
			_left -= delta
			if _left <= 0.0:
				_skyfall()
			return true
		Phase.SLAM:
			_left -= delta
			if _left > 0.0:
				return true
			phase = Phase.NONE
			_sword.set_ult_invulnerable(false)
	return false


func _skyfall() -> void:
	phase = Phase.SLAM
	_left = _v("ult.recover_time")
	_sword._play_stretched(_sword._anim("skyfall"), 0.6)
	_sword.acted.emit("skyfall")
	_sword.show_ring(ult_radius())
	var enemies := _sword._enemies
	var center := _sword._player_flat()
	var targets := PackedInt32Array()
	var alive: Array[int] = []
	var spots: Array[Vector2] = []
	for id in _lift_ids:
		var index := enemies.index_of_id(id)
		if index >= 0:
			targets.append(index)
			alive.append(id)
			spots.append(enemies.get_positions()[index])
	_lift_ids.clear()
	enemies.drop_lifted()
	spots.shuffle()
	for k in mini(spots.size(), int(_v("ult.bolts"))):
		_sword.lightning.emit(Vector3(spots[k].x, 0.0, spots[k].y))
	if not targets.is_empty():
		enemies.death_lift = -3.0
		enemies.hit(targets, ult_damage(), _v("ult.knockback"), PackedVector2Array([center]))
		_sword._rage().on_damage_dealt(enemies.last_damage_dealt, "hammer_ult")
		ult_hits += targets.size()
		for id in alive:
			enemies.stun(enemies.index_of_id(id), _v("ult.stun"), center)
	if _sword._has("hammer_storm"):
		_bolts_left = int(_t("hammer_storm.bolts"))
		_bolt_timer = _t("hammer_storm.interval")


# --- Läuft im Hintergrund weiter: Nachbeben und Gewitter ---

func physics(delta: float) -> void:
	for k in range(_tremors.size() - 1, -1, -1):
		var entry := _tremors[k]
		entry["left"] -= delta
		if entry["left"] > 0.0:
			continue
		entry["left"] = _t("hammer_tremor.interval")
		entry["pulses"] -= 1
		tremors += 1
		var center: Vector2 = entry["center"]
		_sword.tremor.emit(Vector3(center.x, 0.0, center.y), _t("hammer_tremor.radius"))
		_strike_circle(center, _t("hammer_tremor.radius"), leap_damage() * _t("hammer_tremor.damage_factor"), 0.4, _t("hammer_tremor.stun"), "hammer_leap", center)
		if entry["pulses"] <= 0:
			_tremors.remove_at(k)
	if _bolts_left > 0:
		_bolt_timer -= delta
		if _bolt_timer <= 0.0:
			_bolt_timer += _t("hammer_storm.interval")
			_bolts_left -= 1
			_strike_bolt()


## Ein Blitz trifft einen zufälligen Gegner im Umkreis und alle, die dicht bei ihm stehen.
func _strike_bolt() -> void:
	var enemies := _sword._enemies
	var found := enemies.find_in_circle(_sword._player_flat(), _t("hammer_storm.range"))
	if found.is_empty():
		return
	var spot := enemies.get_positions()[found[randi() % found.size()]]
	bolts += 1
	_sword.lightning.emit(Vector3(spot.x, 0.0, spot.y))
	_strike_circle(spot, _t("hammer_storm.radius"), _sword._damage(_t("hammer_storm.damage")), 0.6, _t("hammer_storm.stun"), "hammer_ult", spot)


# --- Hilfen ---

func _v(key: String) -> float:
	return Balance.get_float("hammer." + key)


func _t(key: String) -> float:
	return _sword._transform(key)
