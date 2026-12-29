class_name Signature
extends RefCounted
## Der besondere Angriff auf Taste R (Fabi 2026-12-29: "ich glaube, daran hängt es dann später, an den
## Unique Builds"). Welcher es ist, wählt man beim ersten Level-up: eine von drei Signatur-Karten der
## Waffe. Zahlen in balance.json unter transforms.<id>, jede Stufe macht sie stärker (rank).
##   Kriegshammer (Donnergott):
##     hammer_throw  Der Hammer fliegt durch die Menge, ruft am Ziel einen Blitz und kommt zurück.
##     thunder_step  Er wird selbst zum Blitz und schlägt dort ein, wo er hinschaut.
##     storm_rod     Ein Blitzableiter im Sand: Eine Weile schlagen um ihn herum Blitze ein.
##   Schwert (Geisterklingen):
##     sword_throw   Das Schwert fliegt durch die Menge und steckt. Noch einmal R: hinspringen und alle
##                   rundherum zerschneiden. Ohne zweites R kommt es zurück.
##     blade_rain    Klingen regnen auf die Stelle unter dem Fadenkreuz.
##     blade_halo    Klingen kreisen um ihn und fliegen am Ende (oder bei R) in alle Richtungen.
##   Rundschild (Geisterlegion):
##     phalanx       Eine Wand aus Geisterschilden marschiert los und schiebt alles vor sich her.
##     shield_surf   Er springt auf den Schild und rast durch die Menge, lenken mit der Maus.
##     aegis         Eine Kuppel hält alle ab. Je mehr dagegenrennen, desto größer der Knall am Ende.
## Zwei Teile: update() ist, was er mit dem Körper tut (Zustand SPECIAL des Waffen-Knotens), physics()
## alles, was danach von selbst weiterläuft (fliegende Waffe, Regen, Kuppel). Das Bild malt SpecialFx.

enum Thrown { NONE, OUT, STAY, BACK }

## Zur Wahl beim ersten Level-up, pro Waffe drei.
const BY_WEAPON := {
	"schwert": ["sword_throw", "blade_rain", "blade_halo"],
	"schild": ["phalanx", "shield_surf", "aegis"],
	"hammer": ["hammer_throw", "thunder_step", "storm_rod"],
}

## Fliegende Waffe (Hammer- und Schwertwurf).
var thrown := Thrown.NONE
var pos := Vector3.ZERO
var before := Vector3.ZERO # Ort im letzten Takt, damit das Bild gleitet
var flight_time := 0.0
## Läuft gerade: Blitzableiter, Klingenregen, Kranz, Schildwand, Kuppel ({} = nein).
var rods: Array[Dictionary] = []
var rains: Array[Dictionary] = []
var halo := {}
var wall := {}
var dome := {}
var surfing := false
var surf_dir := Vector2.UP
## Für Tests.
var uses := 0
var hits := 0
var blinks := 0
var bolts := 0

var _sword: Sword
var _id := "" # was der Körper gerade tut
var _time := 0.0 # seit dem Tastendruck
var _length := 0.0 # so lange ist der Körper beschäftigt
var _release := 0.0 # dann passiert es
var _released := false
var _goal := Vector2.ZERO
var _aim_height := 0.0
var _hit := {}
var _stay_left := 0.0
var _blink_left := 0.0
var _blink_from := Vector2.ZERO
var _surf_left := 0.0
var _surf_speed := 0.0


func _init(sword: Sword) -> void:
	_sword = sword


func reset() -> void:
	thrown = Thrown.NONE
	rods.clear()
	rains.clear()
	halo = {}
	wall = {}
	dome = {}
	surfing = false
	_id = ""
	_blink_left = 0.0
	_hit.clear()


## Welcher Angriff liegt auf R ("" = noch keiner gewählt)?
func current() -> String:
	return _sword._player.upgrades.get_signature() if _sword._player != null else ""


func cooldown() -> float:
	return _sword.cooldowns.scaled(_t(current() + ".cooldown"))


## Ist die Waffe nicht in der Hand?
func is_away() -> bool:
	return thrown != Thrown.NONE


## Hier trifft ihn nichts: Blitzschritt, Schild-Surfen, Kuppel.
func is_safe() -> bool:
	return _blink_left > 0.0 or surfing or not dome.is_empty()


## Läuft gerade etwas davon (für die Leiste)?
func is_active() -> bool:
	return is_away() or surfing or not (halo.is_empty() and wall.is_empty() and dome.is_empty() and rods.is_empty() and rains.is_empty())


func start() -> void:
	_id = current()
	_time = 0.0
	_released = false
	uses += 1
	_hit.clear()
	_aim()
	match _id:
		"hammer_throw":
			_body("throw", 0.42, 0.17)
		"thunder_step":
			_body("lift", 0.34, 0.07)
		"storm_rod":
			_body("lift", 0.42, 0.22)
		"sword_throw":
			_body("special_throw", 0.36, 0.13)
		"blade_rain":
			_body("special_rain", 0.5, 0.2)
		"blade_halo":
			_body("special_halo", 0.42, 0.14)
		"phalanx":
			_body("phalanx", 0.5, 0.16)
		"shield_surf":
			_body("surf", _t("shield_surf.time") + 0.2, 0.08)
		"aegis":
			_body("aegis", 0.4, 0.12)
	_sword.acted.emit("special_" + _id)


func _body(animation: String, length: float, release: float) -> void:
	_length = length
	_release = release
	_sword._play_stretched(_sword._anim(animation), length)


## Ziel am Boden unter dem Fadenkreuz, höchstens "range" weit.
func _aim() -> void:
	var key := _id + ".range"
	var reach := _t(key) if Balance.has_value("transforms." + key) else 10.0
	var goal := _sword.get_leap_target(reach)
	_goal = _sword._enemies._resolve_walls(Vector2(goal.x, goal.z))


## true = der Körper ist noch beschäftigt.
func update(delta: float) -> bool:
	_time += delta
	if not _released and _time >= _release:
		_released = true
		_fire()
	if _blink_left > 0.0:
		_update_blink(delta)
		return true
	if surfing:
		_update_surf(delta)
		return true
	return _time < _length


func _fire() -> void:
	match _id:
		"hammer_throw", "sword_throw":
			_throw()
		"thunder_step":
			_blink_to(_goal, 0.1)
			_strike(_sword._player_flat(), _t("thunder_step.radius") * 0.7, _t("thunder_step.damage") * 0.6, 1.2, _t("thunder_step.stun"))
			_bolt(_sword._player_flat())
		"storm_rod":
			rods.append({"pos": _goal, "left": _t("storm_rod.time"), "timer": 0.15, "struck": {}, "age": 0.0})
			_bolt(_goal)
			_strike(_goal, 2.5, _t("storm_rod.damage"), 1.4, _t("storm_rod.stun"))
		"blade_rain":
			rains.append({"pos": _goal, "left": _t("blade_rain.time"), "timer": 0.12, "radius": _t("blade_rain.radius")})
		"blade_halo":
			halo = {"left": _t("blade_halo.time"), "timer": 0.0, "angle": 0.0, "turned": 0.0}
		"phalanx":
			var dir := _sword._forward_flat().normalized()
			wall = {"from": _sword._player_flat() + dir * 1.2, "dir": dir, "front": 0.0, "before": 0.0, "carried": {}}
			_hit.clear()
		"shield_surf":
			surfing = true
			surf_dir = _sword._forward_flat().normalized()
			_surf_left = _t("shield_surf.time")
			_surf_speed = _t("shield_surf.speed") * 0.6
			_sword._show_model()
		"aegis":
			dome = {"left": _t("aegis.time"), "timer": 0.0, "charge": 0}


## R noch einmal gedrückt, während etwas läuft. true = der Druck ist verbraucht.
func again() -> bool:
	if current() == "sword_throw" and thrown != Thrown.NONE and _blink_left <= 0.0:
		_blink_to(Vector2(pos.x, pos.z), 0.09)
		_id = "sword_blink"
		return true
	if not halo.is_empty():
		_burst_halo()
		return true
	if surfing and _surf_left < _t("shield_surf.time") - 0.35:
		_surf_left = 0.0
		return true
	return false


## Läuft im Hintergrund weiter, egal was der Gladiator gerade tut.
func physics(delta: float) -> void:
	if thrown != Thrown.NONE:
		_update_thrown(delta)
	for k in range(rods.size() - 1, -1, -1):
		_update_rod(rods[k], delta)
		if rods[k]["left"] <= 0.0:
			rods.remove_at(k)
	for k in range(rains.size() - 1, -1, -1):
		_update_rain(rains[k], delta)
		if rains[k]["left"] <= 0.0:
			rains.remove_at(k)
	if not halo.is_empty():
		_update_halo(delta)
	if not wall.is_empty():
		_update_wall(delta)
	if not dome.is_empty():
		_update_dome(delta)


# --- Werfen (Hammer und Schwert) ---

func _throw() -> void:
	var forward := _sword._forward_flat().normalized()
	pos = _sword._player.global_position + Vector3(forward.x, 0.0, forward.y) * 0.7 + Vector3.UP * 1.35
	before = pos
	flight_time = 0.0
	thrown = Thrown.OUT
	_aim_height = 0.9 if _id == "sword_throw" else 1.1
	_sword._on_weapon_thrown()


func _update_thrown(delta: float) -> void:
	var hammer := current() == "hammer_throw"
	var key := "hammer_throw." if hammer else "sword_throw."
	before = pos
	flight_time += delta
	match thrown:
		Thrown.OUT:
			var goal := Vector3(_goal.x, _aim_height, _goal.y)
			pos = pos.move_toward(goal, _t(key + "speed") * delta)
			_hit_flying(key)
			if pos.distance_to(goal) < 0.01:
				thrown = Thrown.STAY
				_stay_left = _t(key + ("hover" if hammer else "wait"))
				_hit.clear() # auf dem Rückweg trifft sie noch einmal
				if hammer:
					_bolt(_goal)
					_sword.acted.emit("hammer_burst")
					_strike(_goal, _t("hammer_throw.burst_radius"), _t("hammer_throw.burst_damage"), 1.8, _t("hammer_throw.stun") + 0.4)
				else:
					_sword.acted.emit("sword_stuck")
		Thrown.STAY:
			_stay_left -= delta
			# Schwert: Wer schon wieder zuschlagen will, bekommt es gleich zurück.
			if not hammer and Input.is_action_pressed("attack"):
				_stay_left = 0.0
			if _stay_left <= 0.0:
				thrown = Thrown.BACK
				flight_time = 0.0
		Thrown.BACK:
			var hand := _sword._player.global_position + Vector3.UP * 1.3
			pos = pos.move_toward(hand, _t(key + "return_speed") * delta * minf(1.0, 0.35 + flight_time * 3.0))
			_hit_flying(key)
			if pos.distance_to(hand) < 1.0 or flight_time > 2.0:
				_catch()


func _hit_flying(key: String) -> void:
	var enemies := _sword._enemies
	var ids := enemies.get_ids()
	var targets := PackedInt32Array()
	for i in enemies.find_near_segment(Vector2(before.x, before.z), Vector2(pos.x, pos.z), _t(key + "width")):
		if not _hit.has(ids[i]):
			_hit[ids[i]] = true
			targets.append(i)
	hits += _sword.strike(targets, _sword._damage(_t(key + "damage")), _t("hammer_throw.knockback"), _t(key + "stun"), "special", Vector2(before.x, before.z))


func _catch() -> void:
	thrown = Thrown.NONE
	_sword.acted.emit("weapon_caught")
	_sword._on_weapon_back()


## Parade, während die Waffe fliegt: Sie ist sofort wieder in der Hand.
func recall() -> void:
	if thrown == Thrown.NONE:
		return
	thrown = Thrown.NONE
	_sword.acted.emit("catch")
	_sword._show_model()


# --- Blitzschritt und Sprung zum Schwert ---

## In "seconds" Sekunden schnurgerade dorthin, über alle Köpfe und Säulen hinweg.
func _blink_to(goal: Vector2, seconds: float) -> void:
	_goal = goal
	_blink_from = _sword._player_flat()
	_blink_left = seconds
	_hit.clear()
	_sword._player.start_flight()
	_sword.begin_special()
	_sword.acted.emit("blink")


func _update_blink(delta: float) -> void:
	_blink_left -= delta
	var here := _sword._player_flat()
	var arrived := _blink_left <= 0.0
	_sword._player.fly((_goal - here) / maxf(delta, _blink_left + delta), 0.0 if arrived else 0.35)
	if arrived:
		_blink_left = 0.0
		_arrive()


func _arrive() -> void:
	blinks += 1
	_sword._player.end_flight()
	_sword._player.global_position = Vector3(_goal.x, 0.0, _goal.y)
	_time = 0.0
	if _id == "sword_blink":
		thrown = Thrown.NONE
		_sword._show_model()
		_sword.protect(_t("sword_throw.safe"))
		_length = 0.3
		_sword._play_stretched("special_slash", 0.42)
		_sword.acted.emit("phantom_strike")
		_strike(_goal, _t("sword_throw.radius"), _t("sword_throw.slash_damage"), 1.0, _t("sword_throw.stun"))
		return
	_sword.protect(_t("thunder_step.safe"))
	_length = 0.16
	_sword._play_stretched(_sword._anim("skyfall"), 0.42)
	_bolt(_goal)
	_sword.acted.emit("thunder_land")
	# Alle auf dem Weg und alle am Ziel.
	var enemies := _sword._enemies
	hits += _sword.strike(enemies.find_near_segment(_blink_from, _goal, _t("thunder_step.width")), _sword._damage(_t("thunder_step.damage")) * 0.6, 0.6, _t("thunder_step.stun"), "special", _blink_from)
	_strike(_goal, _t("thunder_step.radius"), _t("thunder_step.damage"), 1.8, _t("thunder_step.stun"))


# --- Blitzableiter ---

func _update_rod(rod: Dictionary, delta: float) -> void:
	rod["left"] -= delta
	rod["age"] += delta
	rod["timer"] -= delta
	if rod["timer"] > 0.0:
		return
	rod["timer"] += _t("storm_rod.interval")
	var enemies := _sword._enemies
	var victim := _sword.pick_victim(rod["pos"], _t("storm_rod.reach"), rod["struck"])
	if victim < 0:
		return
	var spot := enemies.get_positions()[victim]
	_sword.arced.emit(Vector3(rod["pos"].x, 2.7, rod["pos"].y), Vector3(spot.x, 1.0, spot.y))
	_bolt(spot)
	_strike(spot, _t("storm_rod.radius"), _t("storm_rod.damage"), 0.5, _t("storm_rod.stun"))


# --- Klingenregen ---

func _update_rain(rain: Dictionary, delta: float) -> void:
	rain["left"] -= delta
	rain["timer"] -= delta
	if rain["timer"] > 0.0:
		return
	rain["timer"] += _t("blade_rain.tick")
	_sword.acted.emit("rain_hit")
	_strike(rain["pos"], rain["radius"], _t("blade_rain.damage"), 0.15, _t("blade_rain.stun"))


# --- Klingenkranz ---

func _update_halo(delta: float) -> void:
	halo["left"] -= delta
	halo["before"] = halo["angle"]
	halo["angle"] += delta * TAU * 0.85
	halo["timer"] -= delta
	if halo["timer"] <= 0.0:
		halo["timer"] += _t("blade_halo.tick")
		_strike(_sword._player_flat(), _t("blade_halo.radius"), _t("blade_halo.damage"), 0.25, 0.1)
	if halo["left"] <= 0.0:
		_burst_halo()


func _burst_halo() -> void:
	halo = {}
	_sword.acted.emit("halo_burst")
	_sword.waves.launch({"kind": "blades", "arc": 360.0, "range": _t("blade_halo.shot_range"), "speed": 26.0, "count": int(_t("blade_halo.shots")),
		"damage": _sword._damage(_t("blade_halo.shot_damage")), "knockback": 1.0, "stun": 0.4, "steal": "special"})


# --- Phalanx ---

func _update_wall(delta: float) -> void:
	var enemies := _sword._enemies
	wall["before"] = wall["front"]
	wall["front"] += _t("phalanx.speed") * delta
	var dir: Vector2 = wall["dir"]
	var center: Vector2 = wall["from"] + dir * float(wall["front"])
	var side := dir.orthogonal()
	var half := _t("phalanx.half_width")
	var ids := enemies.get_ids()
	var fresh := PackedInt32Array()
	var carried: Dictionary = wall["carried"]
	for i in enemies.find_near_segment(center - side * half, center + side * half, 0.7):
		if not carried.has(ids[i]):
			carried[ids[i]] = clampf((enemies.get_positions()[i] - center).dot(side), -half, half)
			fresh.append(i)
	hits += _sword.strike(fresh, _sword._damage(_t("phalanx.damage")), 0.0, _t("phalanx.range") / _t("phalanx.speed"), "special", center - dir)
	for id: int in carried:
		var index := enemies.index_of_id(id)
		if index >= 0:
			enemies.carry(index, enemies._resolve_walls(center + dir * 1.0 + side * float(carried[id])))
	# Am Ziel oder an der Mauer: Die Schilde zerspringen und schleudern alle weg.
	if wall["front"] >= _t("phalanx.range") or center.distance_to(enemies._resolve_walls(center)) > 1.6:
		var pressed := PackedInt32Array()
		for id: int in carried:
			var index := enemies.index_of_id(id)
			if index >= 0:
				pressed.append(index)
		_sword.burst.emit(Vector3(center.x, 0.0, center.y), half, Balance.get_color("weapons.colors.schild"))
		_sword.acted.emit("wall_break")
		wall = {}
		hits += _sword.strike(pressed, _sword._damage(_t("phalanx.end_damage")), _t("phalanx.fling"), _t("phalanx.stun"), "special", center - dir * 1.5)


# --- Schild-Surfen ---

func _update_surf(delta: float) -> void:
	var player := _sword._player
	var enemies := _sword._enemies
	_surf_left -= delta
	_surf_speed = move_toward(_surf_speed, _t("shield_surf.speed"), delta * 30.0)
	# Der Schild folgt dem Blick, aber mit Schwung, wie ein Brett.
	var turn := surf_dir.angle_to(_sword._forward_flat())
	surf_dir = surf_dir.rotated(clampf(turn * 6.5 * delta, -5.0 * delta, 5.0 * delta)).normalized()
	if _surf_left <= 0.0:
		surfing = false
		_sword._show_model()
		player.stop_dash()
		_time = _length - 0.12
		_sword.acted.emit("surf_end")
		_sword.show_ring(_t("shield_surf.end_radius"))
		_strike(_sword._player_flat(), _t("shield_surf.end_radius"), _t("shield_surf.end_damage"), 2.6, _t("shield_surf.stun") + 0.3)
		_sword.protect(0.4)
		return
	player.start_dash(Vector3(surf_dir.x, 0.0, surf_dir.y), 2.0, _surf_speed)
	var now := _time
	var ids := enemies.get_ids()
	var center := _sword._player_flat()
	var targets := PackedInt32Array()
	var origins := PackedVector2Array()
	for i in enemies.find_in_circle(center + surf_dir * 0.7, _t("shield_surf.radius")):
		if now - float(_hit.get(ids[i], -10.0)) < _t("shield_surf.again"):
			continue
		_hit[ids[i]] = now
		targets.append(i)
		origins.append(_sword._side_origin(enemies.get_positions()[i], center, surf_dir, ids[i]))
	if targets.is_empty():
		return
	var struck: Array[int] = []
	for i in targets:
		struck.append(ids[i])
	hits += targets.size()
	enemies.hit(targets, _sword._damage(_t("shield_surf.damage")), 2.4, origins)
	_sword._rage().on_damage_dealt(enemies.last_damage_dealt, "special")
	for id in struck:
		enemies.stun(enemies.index_of_id(id), _t("shield_surf.stun"), center)
	_sword.acted.emit("surf_hit")


# --- Aegis ---

func _update_dome(delta: float) -> void:
	dome["left"] -= delta
	dome["timer"] -= delta
	if dome["timer"] <= 0.0:
		dome["timer"] += 0.4
		var pushed := _sword._enemies.roar(_sword._player_flat(), _t("aegis.radius"), _t("aegis.push"), _t("aegis.stun"))
		if pushed > 0:
			dome["charge"] = mini(int(_t("aegis.most")), int(dome["charge"]) + pushed)
			_sword.acted.emit("dome_hit")
	if dome["left"] > 0.0:
		return
	var charge: int = dome["charge"]
	dome = {}
	_sword.protect(0.3)
	_sword.acted.emit("nova")
	_sword.waves.launch({"kind": "nova", "arc": 360.0, "range": _t("aegis.nova_range"), "speed": _t("aegis.nova_speed"),
		"damage": _sword._damage(_t("aegis.nova_damage") + _t("aegis.per_hit") * charge), "knockback": 2.6, "stun": _t("aegis.nova_stun"),
		"steal": "special", "color": Color(1.0, 0.86, 0.5), "charge": charge})


# --- Hilfen ---

func _strike(center: Vector2, radius: float, damage: float, knockback: float, stun: float) -> void:
	hits += _sword.strike_circle(center, radius, _sword._damage(damage), knockback, stun, "special", center)


func _bolt(at: Vector2) -> void:
	bolts += 1
	_sword.lightning.emit(Vector3(at.x, 0.0, at.y))


func _t(key: String) -> float:
	return _sword._transform(key)
