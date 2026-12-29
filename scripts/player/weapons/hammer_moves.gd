class_name HammerMoves
extends RefCounted
## Kriegshammer (Fabi 2026-12-28, ersetzt das Kettenmesser): langsam, aber jeder Schlag bebt. Gehört zum
## Waffen-Knoten (scripts/player/sword.gd), der Parade, Konter, Abklingzeiten und Eingaben erledigt.
##   LMB = Bodenschlag (attack): Einschlag vor den Füßen, trifft alle im Umkreis smash.radius (Karte
##         "Smash Radius"), schleudert sie weg und betäubt sie kurz. Jeder dritte Schlag ohne lange Pause
##         reißt einen Erdspalt auf, der als Linie nach vorne läuft (ShockWaves).
##   RMB = Hammersprung (start_rmb): hoch über die Menge, oben kurz schweben und zielen, dann auf den Kreis
##         stürzen (höchstens range Meter weit). In der Luft trifft ihn nichts, unten kracht der Hammer ein.
##         Wo er landet, schlägt gleich danach ein Blitz ein (Fabi 2026-12-29: "den Hammer lehnen wir an
##         Thor an").
##   Q   = Blitzsturm (start_ult, Fabi 2026-12-29: "Wir schlagen überall Blitze ein in diesem Bereich und
##         treffen alle Gegner", vorher Himmelsfall): Er reckt den Hammer in den Himmel (unverwundbar), dann
##         toben ult.time Sekunden lang Blitze um ihn herum, jeder trifft den, der am seltensten dran war,
##         und betäubt. Er selbst kämpft dabei weiter. Am Ende ein Riesenblitz.
## Werte in balance.json unter hammer.smash, hammer.leap und hammer.ult.
## Verwandlungs-Karten (Werte unter transforms):
##   Earthsplitter = Jeder Bodenschlag reißt einen Erdspalt auf, nicht nur jeder dritte.
##   Gravity Well  = Während des Sprungs zieht der Landeplatz alle Gegner im Umkreis an.
##   Tremor        = Nach der Landung bebt die Stelle noch pulses Mal nach.
##   Supercell     = Der Blitzsturm bringt einen Tornado mit, der alle in die Blitze zieht.
##   Chain Lightning = Von jedem Bodenschlag springt ein Blitz auf weitere Gegner über.
##   Thunderfall   = Um die Landung herum schlägt ein ganzer Kreis Blitze ein.
## Fusion Worldbreaker (Earthsplitter + Chain Lightning): drei Erdspalten, in jede schlagen Blitze ein.

enum Phase { NONE, LEAP, LAND, RAISE }
enum Leap { RISE, HANG, DIVE }

var phase := Phase.NONE
## Für Tests: Summen seit dem Start.
var smashes := 0
var smash_hits := 0
var fissures := 0
var leap_landings := 0
var leap_hits := 0
var ult_hits := 0 # Treffer der Blitze im Blitzsturm
var final_hits := 0 # Treffer des Riesenblitzes am Ende
var chain_hits := 0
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
# Nachbeben: Einträge {"center": Vector2, "left": Sekunden bis zum nächsten, "pulses": wie viele noch}
var _tremors: Array[Dictionary] = []
# Blitze, die gleich einschlagen: {"left", "at", "radius", "damage", "stun", "steal"}
var _sky: Array[Dictionary] = []
# Blitzsturm: {"left", "timer", "struck": id -> Treffer} ({} = keiner)
var _storm := {}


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
	_tremors.clear()
	_sky.clear()
	_storm = {}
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
	_sword.nudge(Vector3(0.0, 0.03, 0.05), Vector3(0.1, 0.0, 0.0))
	smash_hits += _sword.strike_circle(center, smash_radius(), damage * (_v("smash.heavy_damage") if heavy else 1.0), _v("smash.knockback"), _v("smash.stun"), "hammer_smash", _sword._player_flat())
	if _sword._has("hammer_chain"):
		_chain(center)
	if heavy or _sword._has("hammer_fissure"):
		_split_ground(center, forward, damage)


## Der Erdspalt: eine Linie nach vorne, trifft jeden darauf einmal. Mit Worldbreaker drei im Fächer.
func _split_ground(center: Vector2, forward: Vector2, damage: float) -> void:
	fissures += 1
	var angles: Array[float] = [0.0]
	var breaker := _sword._has("fusion_worldbreaker")
	if breaker:
		var turn := deg_to_rad(_t("fusion_worldbreaker.angle_deg"))
		angles = [0.0, turn, -turn]
	for angle in angles:
		var dir := forward.rotated(angle)
		_sword.waves.launch({
			"kind": "fissure", "center": center, "dir": dir,
			"width": _v("fissure.width"), "range": _v("fissure.range"), "speed": _v("fissure.speed"),
			"damage": damage * _v("fissure.damage_factor") * (1.0 + _t("hammer_fissure.boost")), "knockback": _v("fissure.knockback"), "stun": _v("fissure.stun"),
			"steal": "hammer_smash",
		})
		if breaker:
			for k in int(_t("fusion_worldbreaker.bolts")):
				var way := _v("fissure.range") * (k + 0.8) / _t("fusion_worldbreaker.bolts")
				call_bolt(center + dir * way, 0.12 + way / _v("fissure.speed"), _t("fusion_worldbreaker.radius"), _sword._damage(_t("fusion_worldbreaker.damage")), _t("fusion_worldbreaker.stun"), "hammer_smash")


## Chain Lightning: Der Blitz springt immer zum Nächsten, der noch nichts abbekommen hat.
func _chain(center: Vector2) -> void:
	var enemies := _sword._enemies
	var used := {}
	var from := center
	var height := 0.6
	for jump in int(_t("hammer_chain.jumps")):
		var positions := enemies.get_positions()
		var ids := enemies.get_ids()
		var best := -1
		var best_distance := INF
		for i in enemies.find_in_circle(from, _t("hammer_chain.reach")):
			var distance := positions[i].distance_squared_to(from)
			# Wer schon im Bodenschlag stand, kommt zuletzt dran.
			if positions[i].distance_to(center) <= smash_radius():
				distance += 400.0
			if not used.has(ids[i]) and distance < best_distance:
				best_distance = distance
				best = i
		if best < 0:
			return
		used[ids[best]] = true
		var spot := positions[best]
		_sword.arced.emit(Vector3(from.x, height, from.y), Vector3(spot.x, 1.2, spot.y))
		chain_hits += _sword.strike(PackedInt32Array([best]), _sword._damage(_t("hammer_chain.damage")), 0.4, _t("hammer_chain.stun"), "hammer_smash", from)
		from = spot
		height = 1.2


## Ein Blitz schlägt in "delay" Sekunden bei "at" ein und trifft alle im Umkreis.
func call_bolt(at: Vector2, delay: float, radius: float, damage: float, stun: float, steal: String) -> void:
	_sky.append({"left": delay, "at": at, "radius": radius, "damage": damage, "stun": stun, "steal": steal})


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
	leap_hits += _sword.strike_circle(center, _v("leap.radius"), leap_damage(), _v("leap.knockback"), _v("leap.stun"), "hammer_leap", center)
	# Der Blitz schlägt in den Landeplatz ein (in den alten Checks aus, dort zählt nur der Aufprall).
	if Settings.extras:
		call_bolt(center, _v("leap.bolt_delay"), _v("leap.bolt_radius"), leap_damage() * _v("leap.bolt_damage") / _v("leap.damage"), _v("leap.bolt_stun"), "hammer_leap")
	if _sword._has("hammer_thunderfall"):
		var count := int(_t("hammer_thunderfall.bolts"))
		var turn := randf() * TAU
		for k in count:
			call_bolt(center + Vector2.from_angle(turn + TAU * k / count) * _t("hammer_thunderfall.ring"), _v("leap.bolt_delay") + 0.1 + 0.04 * k,
				_t("hammer_thunderfall.radius"), _sword._damage(_t("hammer_thunderfall.damage")), _t("hammer_thunderfall.stun"), "hammer_leap")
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


# --- Blitzsturm (Ulti, Taste Q) ---

## Geht immer (auch ohne Gegner in der Nähe).
func can_ult() -> bool:
	return true


func ult_radius() -> float:
	return _v("ult.radius") + _sword._card("hammer_ult_radius") + (_t("hammer_storm.rank.radius") * maxf(0.0, _sword._player.upgrades.level_of("hammer_storm") - 1.0))


func ult_time() -> float:
	return _v("ult.time") + (_t("hammer_storm.rank.time") * maxf(0.0, _sword._player.upgrades.level_of("hammer_storm") - 1.0))


## Schaden mit Geschenk, Rage und der Karte "Thunderstorm Damage".
func ult_damage(base: float) -> float:
	return _sword._damage(base) * (1.0 + _sword._card("hammer_ult_damage"))


func is_storming() -> bool:
	return not _storm.is_empty()


## Restzeit des Sturms als Anteil (für das Bild), 0 = kein Sturm.
func storm_left() -> float:
	return clampf(float(_storm["left"]) / ult_time(), 0.0, 1.0) if is_storming() else 0.0


## Er reckt den Hammer in den Himmel, der erste Blitz lädt ihn auf.
func start_ult() -> void:
	phase = Phase.RAISE
	_left = _v("ult.raise_time")
	_sword.set_ult_invulnerable(true)
	_sword._play_stretched(_sword._anim("lift"), _v("ult.raise_time"))
	_sword.acted.emit("storm_call")
	_sword.show_ring(ult_radius())


## true = er hält den Hammer noch hoch. Der Sturm selbst läuft danach in physics() weiter.
func update_ult(delta: float) -> bool:
	if phase != Phase.RAISE:
		return false
	_left -= delta
	if _left > 0.0:
		return true
	phase = Phase.NONE
	_sword.set_ult_invulnerable(false)
	_storm = {"left": ult_time(), "timer": 0.0, "struck": {}}
	_sword.acted.emit("storm_start")
	if _sword._has("hammer_storm"):
		_sword.tornado.summon(_sword._player_flat() + _sword._forward_flat().normalized() * 4.0, ult_time())
	return false


## Jeder Blitz sucht sich den, der bisher am seltensten getroffen wurde.
func _update_storm(delta: float) -> void:
	_storm["left"] -= delta
	_storm["timer"] -= delta
	var center := _sword._player_flat()
	while _storm["timer"] <= 0.0 and _storm["left"] > 0.0:
		_storm["timer"] += _v("ult.interval")
		bolts += 1
		var victim := _sword.pick_victim(center, ult_radius(), _storm["struck"])
		if victim < 0:
			# Niemand da: Er schlägt trotzdem in den Sand ein.
			var empty := center + Vector2.from_angle(randf() * TAU) * ult_radius() * sqrt(randf_range(0.05, 1.0))
			_sword.lightning.emit(Vector3(empty.x, 0.0, empty.y))
			continue
		var spot := _sword._enemies.get_positions()[victim]
		_sword.lightning.emit(Vector3(spot.x, 0.0, spot.y))
		ult_hits += _sword.strike_circle(spot, _v("ult.bolt_radius") - 0.6, ult_damage(_v("ult.bolt_damage")), 0.25, _v("ult.bolt_stun"), "hammer_ult", spot)
	if _storm["left"] > 0.0:
		return
	_storm = {}
	_sword.acted.emit("storm_end")
	_sword.lightning.emit(Vector3(center.x, 0.0, center.y))
	_sword.protect(0.3)
	final_hits += _sword.strike_circle(center, ult_radius(), ult_damage(_v("ult.final_damage")), _v("ult.knockback"), _v("ult.stun"), "hammer_ult", center)


# --- Läuft im Hintergrund weiter: Nachbeben, gerufene Blitze und der Sturm ---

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
		_sword.strike_circle(center, _t("hammer_tremor.radius"), leap_damage() * _t("hammer_tremor.damage_factor"), 0.4, _t("hammer_tremor.stun"), "hammer_leap", center)
		if entry["pulses"] <= 0:
			_tremors.remove_at(k)
	for k in range(_sky.size() - 1, -1, -1):
		var bolt := _sky[k]
		bolt["left"] -= delta
		if bolt["left"] > 0.0:
			continue
		_sky.remove_at(k)
		var at: Vector2 = bolt["at"]
		bolts += 1
		_sword.lightning.emit(Vector3(at.x, 0.0, at.y))
		_sword.strike_circle(at, bolt["radius"], bolt["damage"], 0.5, bolt["stun"], bolt["steal"], at)
	if is_storming():
		_update_storm(delta)


# --- Hilfen ---

func _v(key: String) -> float:
	return Balance.get_float("hammer." + key)


func _t(key: String) -> float:
	return _sword._transform(key)
