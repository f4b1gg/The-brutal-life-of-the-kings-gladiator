class_name ShieldMoves
extends RefCounted
## Rundschild (Fabi 2026-12-08, KONZEPT §12 #9): was nur der Schild kann. Gehört zum Waffen-Knoten
## (scripts/player/sword.gd), der Tap (Schildschlag), Parade und Konter selbst erledigt.
##   LMB halten = Schildwurf: Der Schild fliegt geradeaus (range_min..range_max, Karte "Shield Throw
##                Range"), kehrt dann zum Spieler zurück, auch wenn der inzwischen woanders steht. Jeder
##                Gegner auf dem Hinweg und jeder auf dem Rückweg wird je einmal getroffen. Taktik: so
##                laufen, dass der Rückweg durch die Menge geht. Solange er fliegt, ist die Hand leer.
##   RMB        = Schildansturm: Dash (distance_min..distance_max, weiter als der Stoß des Schwerts),
##                hält nicht an. Jeder Gegner auf dem Weg wird zur Seite geschoben, getroffen und
##                betäubt (stun_min..stun_max, Karte "Shield Charge Stun"). Keine Unverwundbarkeit.
## Werte in balance.json unter shield.throw und shield.charge.
## Verwandlungs-Karten (Fabi 2026-12-09, Werte unter transforms):
##   Ricochet Shield = Der Wurf springt beim ersten Treffer von Gegner zu Gegner (Flug BOUNCE), bis
##                     targets Ziele getroffen sind oder keiner mehr nah genug ist, dann zurück.
##   Bulldozer       = Der Ansturm schiebt die Gegner vor sich her (EnemyManager.carry) und schleudert
##                     sie am Ende weg (fling, end_damage, normale Betäubung).

enum Flight { NONE, OUT, BACK, BOUNCE }

var flight := Flight.NONE
## Für Tests: Wie oft wurde auf dem Hin- bzw. Rückweg getroffen (Summe seit dem Start)?
var hits_out := 0
var hits_back := 0
var stunned := 0
var bounces := 0 # Treffer durch Abprallen (Ricochet Shield)
var flung := 0 # weggeschleuderte Gegner (Bulldozer)

var _sword: Sword
var _mesh: MeshInstance3D
var _pos := Vector3.ZERO
var _dir := Vector3.ZERO
var _range := 0.0
var _travelled := 0.0
var _flight_time := 0.0
var _damage := 0.0
var _hit_out := {}
var _hit_back := {}
var _charging := false
var _charge_dir := Vector2.ZERO
var _charge_damage := 0.0
var _charge_stun := 0.0
var _charge_hit := {}
var _recover := 0.0
var _ricochet_count := 0 # getroffene Ziele dieses Wurfs (Ricochet)
var _bounce_target := -1 # id des nächsten Ziels beim Abprallen
var _carried: Array[Array] = [] # Bulldozer: [id, seitlicher Abstand zur Bahn]
var _flung_done := false


func _init(sword: Sword) -> void:
	_sword = sword


func is_away() -> bool:
	return flight != Flight.NONE


## Für Tests: Position des fliegenden Schilds.
func get_position() -> Vector3:
	return _pos


func reset() -> void:
	flight = Flight.NONE
	_charging = false
	_recover = 0.0
	_carried.clear()
	if _mesh != null:
		_mesh.visible = false


func dispose() -> void:
	if _mesh != null:
		_mesh.queue_free()
		_mesh = null


# --- Schildwurf (LMB halten) ---

func release_charge(level: float) -> void:
	_damage = _sword._damage(lerpf(_v("throw.damage_min"), _v("throw.damage_max"), level)) * (1.0 + _sword._card("shield_throw_damage"))
	_range = lerpf(_v("throw.range_min"), _v("throw.range_max"), level) * (1.0 + _sword._card("shield_throw_range"))
	var speed := _sword._rage().attack_speed()
	_sword._start_swing(_sword._anim("throw"), _v("throw.duration") / speed, _v("throw.release_time") / speed, _launch)


func _launch() -> void:
	var forward := _sword._rig.get_view_forward()
	_dir = Vector3(forward.x, 0.0, forward.z).normalized()
	_pos = _sword._player.global_position + Vector3(0.0, _v("throw.height"), 0.0) + _dir * 0.6
	_travelled = 0.0
	_flight_time = 0.0
	_hit_out.clear()
	_hit_back.clear()
	_ricochet_count = 0
	_bounce_target = -1
	flight = Flight.OUT
	_ensure_mesh()
	_mesh.visible = true
	_mesh.global_position = _pos
	_sword._on_weapon_thrown()


func physics(delta: float) -> void:
	if flight == Flight.NONE:
		return
	_flight_time += delta
	var from := _pos
	if flight == Flight.OUT:
		var step := minf(_v("throw.speed") * delta, _range - _travelled)
		_pos += _dir * step
		_travelled += step
		var count := _hit_along(from, _pos, _hit_out, true)
		if count > 0 and _has("shield_ricochet"):
			_ricochet_count += count
			_start_bounce()
		elif _travelled >= _range - 0.001:
			flight = Flight.BACK
	elif flight == Flight.BOUNCE:
		_update_bounce(delta)
	else:
		var target := _sword._player.global_position + Vector3(0.0, _v("throw.height"), 0.0)
		var offset := target - _pos
		var step := _v("throw.return_speed") * delta
		if offset.length() <= maxf(step, _v("throw.catch_distance")) or _flight_time >= _v("throw.max_flight"):
			_catch()
			return
		_pos += offset.normalized() * step
		_hit_along(from, _pos, _hit_back, false)
	_mesh.global_position = _pos
	_mesh.rotate_y(delta * 18.0) # der Schild dreht sich im Flug


## Trifft jeden neuen Gegner auf der Strecke from → to. Gibt zurück, wie viele es waren.
func _hit_along(from: Vector3, to: Vector3, already: Dictionary, outward: bool) -> int:
	var enemies := _sword._enemies
	var found := enemies.find_near_segment(Vector2(from.x, from.z), Vector2(to.x, to.z), _v("throw.width"))
	var targets := PackedInt32Array()
	var ids := enemies.get_ids()
	for i in found:
		if not already.has(ids[i]):
			already[ids[i]] = true
			targets.append(i)
	if targets.is_empty():
		return 0
	enemies.hit(targets, _damage, _v("throw.knockback"), PackedVector2Array([Vector2(from.x, from.z)]))
	_sword._rage().on_damage_dealt(enemies.last_damage_dealt, "shield_throw")
	if outward:
		hits_out += targets.size()
	else:
		hits_back += targets.size()
	return targets.size()


# --- Ricochet Shield (Verwandlungs-Karte) ---

## Nächstes Ziel suchen. Keins mehr (oder genug getroffen): Der Schild fliegt zurück.
func _start_bounce() -> void:
	_bounce_target = -1
	if _ricochet_count < int(_t("shield_ricochet.targets")):
		_bounce_target = _nearest_unhit(Vector2(_pos.x, _pos.z), _t("shield_ricochet.radius"))
	if _bounce_target < 0:
		flight = Flight.BACK
		_flight_time = 0.0 # die Zeit bis zum Fangen zählt ab jetzt
	else:
		flight = Flight.BOUNCE


func _update_bounce(delta: float) -> void:
	var enemies := _sword._enemies
	var index := enemies.index_of_id(_bounce_target)
	if index < 0:
		_start_bounce() # Ziel ist inzwischen tot: nächstes suchen
		return
	var p := enemies.get_positions()[index]
	var goal := Vector3(p.x, _v("throw.height"), p.y)
	var offset := goal - _pos
	var step := _t("shield_ricochet.speed") * delta
	if offset.length() > step:
		_pos += offset.normalized() * step
		return
	var from := _pos
	_pos = goal
	_hit_out[_bounce_target] = true
	enemies.hit(PackedInt32Array([index]), _damage, _v("throw.knockback"), PackedVector2Array([Vector2(from.x, from.z)]))
	_sword._rage().on_damage_dealt(enemies.last_damage_dealt, "shield_throw")
	bounces += 1
	_ricochet_count += 1
	_start_bounce()


## id des nächsten Gegners um "center" (höchstens "radius" weit), den dieser Wurf noch nicht traf.
func _nearest_unhit(center: Vector2, radius: float) -> int:
	var enemies := _sword._enemies
	var ids := enemies.get_ids()
	var positions := enemies.get_positions()
	var best := -1
	var best_distance := INF
	for i in enemies.find_in_circle(center, radius):
		if _hit_out.has(ids[i]):
			continue
		var distance := positions[i].distance_squared_to(center)
		if distance < best_distance:
			best_distance = distance
			best = ids[i]
	return best


func _catch() -> void:
	flight = Flight.NONE
	if _mesh != null:
		_mesh.visible = false
	_sword._on_weapon_back()


# --- Schildansturm (RMB) ---

func release_rmb(level: float) -> void:
	var distance := lerpf(_v("charge.distance_min"), _v("charge.distance_max"), level) * (1.0 + _sword._card("shield_charge_distance"))
	var speed := _v("charge.speed")
	_charge_damage = _sword._damage(lerpf(_v("charge.damage_min"), _v("charge.damage_max"), level))
	_charge_stun = lerpf(_v("charge.stun_min"), _v("charge.stun_max"), level) + _sword._card("shield_charge_stun")
	_charge_dir = _sword._forward_flat().normalized()
	_charge_hit.clear()
	_carried.clear()
	_flung_done = false
	_charging = true
	_recover = _v("charge.recover_time") / _sword._rage().attack_speed()
	_sword._player.start_dash(Vector3(_charge_dir.x, 0.0, _charge_dir.y), distance, speed)
	_sword._play_stretched(_sword._anim("thrust"), distance / speed + _recover)
	_check_charge_hits()


## true = der Ansturm läuft noch (Dash oder kurze Erholung danach).
func update_rmb(delta: float) -> bool:
	if not _charging:
		return false
	if _sword._player.is_dashing():
		_check_charge_hits()
		_carry()
		return true
	if not _flung_done:
		_flung_done = true
		_fling()
	_recover -= delta
	if _recover > 0.0:
		return true
	_charging = false
	return false


func _check_charge_hits() -> void:
	var enemies := _sword._enemies
	var center := _sword._player_flat()
	var reach := Balance.get_float("player.body_radius") + enemies.get_radius() + _v("charge.hit_reach")
	var found := enemies.find_in_arc(center, _charge_dir, reach, _v("charge.arc_deg"))
	var ids := enemies.get_ids()
	var targets := PackedInt32Array()
	var origins := PackedVector2Array()
	var new_ids: Array[int] = []
	var new_origins: Array[Vector2] = []
	var bulldozer := _has("shield_bulldozer")
	for i in found:
		if _charge_hit.has(ids[i]):
			continue
		_charge_hit[ids[i]] = true
		targets.append(i)
		new_ids.append(ids[i])
		if bulldozer:
			# Vor sich herschieben: seitlichen Abstand zur Bahn merken, kein Wegschieben beim Treffer.
			var rel := enemies.get_positions()[i] - center
			var lateral := clampf(rel.dot(_charge_dir.orthogonal()), -_t("shield_bulldozer.carry_width"), _t("shield_bulldozer.carry_width"))
			_carried.append([ids[i], lateral])
			origins.append(enemies.get_positions()[i])
			new_origins.append(center)
			continue
		# Zur Seite schieben: weg von der Bahn statt nach vorne (sonst läuft man immer wieder auf ihn).
		var pos := enemies.get_positions()[i]
		var on_line := center + _charge_dir * maxf(0.0, (pos - center).dot(_charge_dir))
		var side := pos - on_line
		if side.length_squared() < 0.0001:
			side = _charge_dir.orthogonal() * (1.0 if ids[i] % 2 == 0 else -1.0)
		var origin := on_line - side.normalized() * 0.3 - _charge_dir * 0.3
		origins.append(origin)
		new_origins.append(origin)
	if targets.is_empty():
		return
	enemies.hit(targets, _charge_damage, 0.0 if bulldozer else _v("charge.knockback"), origins)
	_sword._rage().on_damage_dealt(enemies.last_damage_dealt, "shield_charge")
	if bulldozer:
		return # betäubt und weggeschleudert wird am Ende des Ansturms (_fling)
	# Betäuben: Er taumelt dabei noch ein Stück weiter zur Seite (gleicher Punkt wie beim Schieben).
	for k in new_ids.size():
		var index := enemies.index_of_id(new_ids[k])
		if index >= 0:
			enemies.stun(index, _charge_stun, new_origins[k])
			stunned += 1


# --- Bulldozer (Verwandlungs-Karte) ---

## Die mitgenommenen Gegner kleben vor dem Spieler (jeder an seinem seitlichen Platz).
func _carry() -> void:
	var enemies := _sword._enemies
	var center := _sword._player_flat()
	var reach := Balance.get_float("player.body_radius") + enemies.get_radius() + _t("shield_bulldozer.carry_gap")
	for entry in _carried:
		var index := enemies.index_of_id(entry[0])
		if index >= 0:
			enemies.carry(index, center + _charge_dir * reach + _charge_dir.orthogonal() * float(entry[1]))


## Ende des Ansturms: alle mitgenommenen Gegner fliegen weg, Schaden und Betäubung.
func _fling() -> void:
	var enemies := _sword._enemies
	var center := _sword._player_flat()
	var stun_ids: Array[int] = []
	var targets := PackedInt32Array()
	for entry in _carried:
		var index := enemies.index_of_id(entry[0])
		if index >= 0:
			targets.append(index)
			stun_ids.append(entry[0])
	_carried.clear()
	if targets.is_empty():
		return
	var behind := center - _charge_dir * 0.5 # von hinten geschoben: sie fliegen nach vorne weg
	enemies.hit(targets, _sword._damage(_t("shield_bulldozer.end_damage")), _t("shield_bulldozer.fling"), PackedVector2Array([behind]))
	_sword._rage().on_damage_dealt(enemies.last_damage_dealt, "shield_charge")
	for id in stun_ids:
		var index := enemies.index_of_id(id)
		if index >= 0:
			enemies.stun(index, _charge_stun, behind)
			stunned += 1
			flung += 1


# --- Hilfen ---

func _v(key: String) -> float:
	return Balance.get_float("shield." + key)


func _t(key: String) -> float:
	return Balance.get_float("transforms." + key)


func _has(id: String) -> bool:
	return _sword._has(id)


## Der fliegende Schild: flache Scheibe in der Welt (nicht im Viewmodel).
func _ensure_mesh() -> void:
	if _mesh != null:
		return
	_mesh = MeshInstance3D.new()
	var disc := CylinderMesh.new()
	disc.top_radius = 0.34
	disc.bottom_radius = 0.34
	disc.height = 0.06
	_mesh.mesh = disc
	var material := StandardMaterial3D.new()
	material.albedo_color = Balance.get_color("look.player_shield_color")
	material.roughness = 0.7
	_mesh.material_override = material
	_mesh.top_level = true
	_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	_sword.add_child(_mesh)
