class_name KnifeMoves
extends RefCounted
## Kettenmesser (Fabi 2026-12-08, VISION §4, Review §6): was nur das Kettenmesser kann. Gehört zum
## Waffen-Knoten (scripts/player/sword.gd), der Parade, Konter, Abklingzeiten und Eingaben erledigt.
## Seit Fabi 2026-12-09, vierte Runde kein Schnellwurf und kein Aufladen mehr, dafür eine Ulti:
##   LMB = Messerwurf (attack): Das Messer fliegt sofort geradeaus bis range und durchbohrt jeden Gegner
##         auf der Linie (Gegner in eine Reihe kiten). Dann holt die Kette es zurück. Attack Speed macht
##         Wurf und Flug schneller. LMB halten = gleich wieder werfen, sobald es zurück ist.
##   RMB = Kettenzug (start_rmb): Ziel = der Gegner am nächsten am Fadenkreuz (bis range Meter, Karte
##         "Chain Range"). Das Messer hakt sich fast sofort ein, die Kette zieht den Gladiator fast wie
##         ein Teleport zu ihm (Fabi 2026-12-09, vierte Runde). Gegner auf dem Weg bekommen line_damage, das Ziel
##         damage. Stirbt das Ziel, ist der Kettenzug sofort wieder bereit (Abklingzeit weg), damit
##         geht es von Kill zu Kill. Kein Ziel: Das Messer fliegt ins Leere, kurze Abklingzeit.
##         Keine Unverwundbarkeit.
##   Q   = Todesreigen (start_ult), zwei Phasen: Phase 1 markiert die Gegner am nächsten am Fadenkreuz
##         (sie bleiben betäubt stehen), Phase 2 zieht die Kette den Gladiator von Ziel zu Ziel (wie der
##         Kettenzug, gleiche Tempi), jedes bekommt viel Schaden. Die ganze Zeit unverwundbar.
## Werte in balance.json unter knife.throw, knife.pull und knife.ult.
## Verwandlungs-Karten (Werte unter transforms):
##   Fan of Knives  = Der Messerwurf wirft zusätzlich Messer ohne Kette schräg zur Seite (_extras).
##   Chain Reaction = Tötet der Kettenzug sein Ziel, hakt die Kette sofort beim nächsten Gegner ein
##                    (am nächsten am Fadenkreuz), höchstens jumps Mal.
##   Strangling Chain = Überlebt das Ziel den Kettenzug, ist es duration Sekunden gefesselt (betäubt),
##                    zwei Kettenringe um den Körper zeigen es (_bind, Fabi 2026-12-24).
##   Endless Dance  = Jeder Kill im Todesreigen markiert sofort den nächsten Gegner (knife_endless).

enum Flight { NONE, THROW_OUT, RETURN, HOOK, MISS_OUT }

var flight := Flight.NONE
## Für Tests: Treffer des Wurfs, Kills des Kettenzugs, sofort wieder bereite Kettenzüge, Treffer und
## Kills des Todesreigens (Summen seit dem Start).
var throw_hits := 0
var pull_kills := 0
var refunds := 0
var dance_hits := 0
var dance_kills := 0
var last_pull_target := -1 # id des letzten Ziels (-1 = Fehlwurf)
var fan_hits := 0 # Treffer der Seiten-Messer (Fan of Knives)
var chain_jumps := 0 # Sprünge der Kette (Chain Reaction)
var binds := 0 # gefesselte Gegner (Strangling Chain)

var _sword: Sword
var _knife: MeshInstance3D
var _chain: MeshInstance3D
var _pos := Vector3.ZERO
var _dir := Vector3.ZERO
var _travelled := 0.0
var _range := 0.0
var _damage := 0.0
var _pierce_left := 0
var _speed := 0.0
var _return_speed := 0.0
var _hit := {}
# Kettenzug
var _pulling := false
var _target_id := -1
var _pull_damage := 0.0
var _pull_from := Vector2.ZERO
var _line_hit := {}
var _recover := 0.0
var _jumps_left := 0 # Chain Reaction: so oft darf die Kette noch springen
# Todesreigen
var _dancing := false
var _dance_queue: Array[int] = [] # ids der markierten Gegner, nächster zuerst
var _dance_total := 0 # so viele Ziele hatte dieser Reigen insgesamt (Endless Dance zählt mit)
var _mark_left := 0.0
# Fan of Knives: Seiten-Messer {"pos", "dir", "travelled", "mesh"} und unbenutzte Modelle
var _extras: Array[Dictionary] = []
var _spare: Array[MeshInstance3D] = []
# Strangling Chain: gefesselte Gegner {"id", "left", "rings"} und unbenutzte Kettenringe
var _bound: Array[Dictionary] = []
var _spare_rings: Array[Node3D] = []


func _init(sword: Sword) -> void:
	_sword = sword


## Fliegt das Messer (Wurf oder Zug)? Beim Wurf ist die Hand leer.
func is_away() -> bool:
	return flight == Flight.THROW_OUT or flight == Flight.RETURN


func get_position() -> Vector3:
	return _pos


func is_pulling() -> bool:
	return _pulling


func reset() -> void:
	flight = Flight.NONE
	_pulling = false
	_recover = 0.0
	_jumps_left = 0
	_dancing = false
	_dance_queue.clear()
	_hide_visuals()
	_clear_extras()
	_clear_bound()


func dispose() -> void:
	_clear_extras()
	_clear_bound()
	for rings in _spare_rings:
		rings.queue_free()
	_spare_rings.clear()
	for mesh in _spare:
		mesh.queue_free()
	_spare.clear()
	for mesh in [_knife, _chain]:
		if mesh != null:
			(mesh as Node).queue_free()
	_knife = null
	_chain = null


## Schaden eines Kettenzugs auf sein Ziel (auch für die Farbe "tot mit einem Zug" der HP-Leisten).
func pull_damage() -> float:
	return _sword._damage(_v("pull.damage")) * (1.0 + _sword._card("chain_damage"))


## Ziel des Kettenzugs, wenn man jetzt loslässt (Index im EnemyManager, -1 = keins).
func find_pull_target() -> int:
	var enemies := _sword._enemies
	return enemies.find_best_in_front(_sword._player_flat(), _sword._forward_flat(), pull_range(), _v("pull.aim_arc_deg"))


func pull_range() -> float:
	return _v("pull.range") + _sword._card("chain_range")


## Haken und Zug fast so schnell wie ein Teleport (Fabi 2026-12-09, vierte Runde, vorher die Karte Blink Chain).
func _hook_speed() -> float:
	return _v("pull.hook_speed")


func _pull_speed() -> float:
	return _v("pull.speed")


# --- Messerwurf (LMB) ---

func attack() -> void:
	var speed := _sword.attack_speed()
	_damage = _sword.lmb_damage()
	_pierce_left = int(_v("throw.pierce"))
	_speed = _v("throw.speed") * speed
	_return_speed = _v("throw.return_speed") * speed
	_range = _v("throw.range")
	_sword._start_swing(_sword._anim("throw"), _v("throw.duration") / speed, _v("throw.release_time") / speed, _launch)


func _launch() -> void:
	var forward := _sword._rig.get_view_forward()
	_dir = Vector3(forward.x, 0.0, forward.z).normalized()
	_pos = _hand_position() + _dir * 0.4
	_pos.y = _v("throw.height")
	_travelled = 0.0
	_hit.clear()
	flight = Flight.THROW_OUT
	_show_visuals()
	_sword._on_weapon_thrown()
	# Gegner direkt vor der Brust (zwischen Spieler und Abwurfpunkt) zählen auch.
	var here := _sword._player.global_position
	_throw_hits(Vector3(here.x, _pos.y, here.z), _pos)
	if _sword._has("knife_fan"):
		_launch_fan()


# --- Kettenzug (RMB) ---

func start_rmb() -> void:
	_pull_damage = pull_damage()
	_line_hit.clear()
	_return_speed = _v("throw.return_speed")
	_jumps_left = int(_t("knife_chain.jumps")) if _sword._has("knife_chain") else 0
	_pulling = true
	_recover = _v("pull.recover_time") / _sword._rage().attack_speed()
	var target := find_pull_target()
	var forward := _sword._rig.get_view_forward()
	_dir = Vector3(forward.x, 0.0, forward.z).normalized()
	_pos = _hand_position()
	_travelled = 0.0
	_show_visuals()
	if target < 0:
		last_pull_target = -1
		_target_id = -1
		_range = pull_range()
		flight = Flight.MISS_OUT
		# Fehlwurf: nur eine kurze Abklingzeit statt der vollen.
		_sword.cooldowns.start("rmb", minf(_sword.cooldowns.time_left("rmb"), _v("pull.miss_cooldown")))
	else:
		_target_id = _sword._enemies.get_ids()[target]
		last_pull_target = _target_id
		flight = Flight.HOOK
	_sword._play_stretched(_sword._anim("thrust"), _v("pull.animation_time"))


## true = der Kettenzug läuft noch (Haken fliegt, Zug, kurze Erholung).
func update_rmb(delta: float) -> bool:
	if not _pulling:
		return false
	if flight == Flight.HOOK or flight == Flight.MISS_OUT or flight == Flight.RETURN:
		return true # das Messer fliegt noch (physics() bewegt es)
	if _sword._player.is_dashing():
		_pull_line_hits()
		_target_flat_or_pos()
		_place_visuals()
		return true
	if _target_id >= 0:
		_finish_pull()
		if flight == Flight.HOOK:
			return true # Chain Reaction: die Kette ist zum nächsten Ziel gesprungen
	_recover -= delta
	if _recover > 0.0:
		return true
	_pulling = false
	_hide_visuals()
	return false


func physics(delta: float) -> void:
	_update_extras(delta)
	_update_bound(delta)
	match flight:
		Flight.THROW_OUT:
			var from := _pos
			var step := minf(_speed * delta, _range - _travelled)
			_pos += _dir * step
			_travelled += step
			_throw_hits(from, _pos)
			if _travelled >= _range - 0.001 or _pierce_left <= 0:
				flight = Flight.RETURN
		Flight.MISS_OUT:
			var step := minf(_hook_speed() * delta, _range - _travelled)
			_pos += _dir * step
			_travelled += step
			if _travelled >= _range - 0.001:
				flight = Flight.RETURN
		Flight.RETURN:
			var hand := _hand_position()
			var offset := hand - _pos
			var step := _return_speed * delta
			if offset.length() <= step:
				flight = Flight.NONE
				if not _pulling:
					_hide_visuals()
				_sword._on_weapon_back()
				return
			_pos += offset.normalized() * step
		Flight.HOOK:
			var index := _sword._enemies.index_of_id(_target_id)
			if index < 0:
				# Ziel ist schon tot (z. B. von jemand anderem): Messer kommt zurück, kein Zug.
				# Im Todesreigen geht es gleich zum nächsten markierten Gegner.
				_target_id = -1
				if _dancing and _next_dance_target():
					return
				flight = Flight.RETURN
				return
			var goal := _enemy_chest(index)
			var offset := goal - _pos
			var step := _hook_speed() * delta
			if offset.length() <= step:
				_pos = goal
				flight = Flight.NONE
				_start_pull(index)
			else:
				_pos += offset.normalized() * step
		_:
			return
	_place_visuals()


func _start_pull(index: int) -> void:
	var enemies := _sword._enemies
	var offset := enemies.get_positions()[index] - _sword._player_flat()
	var contact := Balance.get_float("player.body_radius") + enemies.get_radius() + Balance.get_float("steering.contact_gap")
	_pull_from = _sword._player_flat()
	var distance := maxf(0.0, offset.length() - contact)
	if distance > 0.05:
		_sword._player.start_dash(Vector3(offset.x, 0.0, offset.y), distance, _pull_speed())


func _pull_line_hits() -> void:
	var enemies := _sword._enemies
	var here := _sword._player_flat()
	var found := enemies.find_near_segment(_pull_from, here, _v("pull.line_width"))
	_pull_from = here
	var ids := enemies.get_ids()
	var targets := PackedInt32Array()
	for i in found:
		if ids[i] == _target_id or _line_hit.has(ids[i]):
			continue
		_line_hit[ids[i]] = true
		targets.append(i)
	if targets.is_empty():
		return
	enemies.hit(targets, _sword._damage(_v("pull.line_damage")), _v("pull.knockback"), PackedVector2Array([here]))
	_sword._rage().on_damage_dealt(enemies.last_damage_dealt, "chain_pull")


## Angekommen: Ziel treffen. Tot = Kettenzug sofort wieder bereit (im Todesreigen: nächstes Ziel).
func _finish_pull() -> void:
	var enemies := _sword._enemies
	var index := enemies.index_of_id(_target_id)
	_target_id = -1
	if index < 0:
		if _dancing:
			_next_dance_target()
		return
	var id := enemies.get_ids()[index]
	var kills := enemies.hit(PackedInt32Array([index]), _pull_damage, _v("pull.knockback"), PackedVector2Array([_sword._player_flat()]))
	if _dancing:
		_sword._rage().on_damage_dealt(enemies.last_damage_dealt, "knife_ult")
		dance_hits += 1
		if kills > 0:
			dance_kills += 1
			if _sword._has("knife_endless"):
				_add_endless_target()
		_next_dance_target()
		return
	_sword._rage().on_damage_dealt(enemies.last_damage_dealt, "chain_pull")
	if kills > 0:
		pull_kills += 1
		refunds += 1
		_sword.cooldowns.finish("rmb")
		if _jumps_left > 0:
			_jump_chain()
	elif _sword._has("knife_strangle"):
		_bind(id)


## Chain Reaction: Die Kette hakt sofort beim nächsten Gegner ein (am nächsten am Fadenkreuz).
func _jump_chain() -> void:
	var enemies := _sword._enemies
	var target := enemies.find_best_in_front(_sword._player_flat(), _sword._forward_flat(), pull_range(), _t("knife_chain.aim_arc_deg"))
	if target < 0:
		return
	_jumps_left -= 1
	chain_jumps += 1
	_target_id = enemies.get_ids()[target]
	last_pull_target = _target_id
	_line_hit.clear()
	_pos = _hand_position()
	_dir = (_enemy_chest(target) - _pos).normalized()
	_recover = _v("pull.recover_time") / _sword._rage().attack_speed()
	flight = Flight.HOOK
	_show_visuals()
	_sword._play_stretched(_sword._anim("thrust"), _v("pull.animation_time"))


func _throw_hits(from: Vector3, to: Vector3) -> void:
	var enemies := _sword._enemies
	var found := enemies.find_near_segment(Vector2(from.x, from.z), Vector2(to.x, to.z), _v("throw.width"))
	if found.is_empty():
		return
	# Der Reihe nach (nächster zuerst), bis das Durchbohren aufgebraucht ist.
	var ids := enemies.get_ids()
	var order: Array = []
	for i in found:
		if not _hit.has(ids[i]):
			order.append([enemies.get_positions()[i].distance_squared_to(Vector2(from.x, from.z)), i])
	order.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
	var targets := PackedInt32Array()
	for entry in order:
		if _pierce_left <= 0:
			break
		_hit[ids[entry[1]]] = true
		targets.append(entry[1])
		_pierce_left -= 1
	if targets.is_empty():
		return
	enemies.hit(targets, _damage, _v("throw.knockback"), PackedVector2Array([Vector2(from.x, from.z)]), true) # Frontschild halbiert
	_sword._rage().on_damage_dealt(enemies.last_damage_dealt, "knife_throw")
	throw_hits += targets.size()


# --- Fan of Knives (Verwandlungs-Karte) ---

## Seiten-Messer: abwechselnd rechts und links vom Messerwurf, je angle_deg weiter außen.
func _launch_fan() -> void:
	_ensure_meshes()
	var angle := deg_to_rad(_t("knife_fan.angle_deg"))
	for k in int(_t("knife_fan.knives")) - 1:
		var side := float(floori(k / 2.0) + 1) * (1.0 if k % 2 == 0 else -1.0)
		var mesh: MeshInstance3D = _spare.pop_back() if not _spare.is_empty() else _new_knife_mesh()
		mesh.visible = true
		_extras.append({"pos": _pos, "dir": _dir.rotated(Vector3.UP, angle * side), "travelled": 0.0, "mesh": mesh})


func _update_extras(delta: float) -> void:
	for k in range(_extras.size() - 1, -1, -1):
		var extra: Dictionary = _extras[k]
		var from: Vector3 = extra["pos"]
		var direction: Vector3 = extra["dir"]
		var step := minf(_speed * delta, _range - float(extra["travelled"]))
		var to := from + direction * step
		extra["pos"] = to
		extra["travelled"] = float(extra["travelled"]) + step
		var mesh: MeshInstance3D = extra["mesh"]
		if _side_knife_hit(from, to) or float(extra["travelled"]) >= _range - 0.001:
			mesh.visible = false
			_spare.append(mesh)
			_extras.remove_at(k)
		else:
			mesh.global_transform = Transform3D(Basis.looking_at(direction, Vector3.UP), to)


## Ein Seiten-Messer trifft den ersten Gegner auf seiner Strecke und verschwindet. true = getroffen.
func _side_knife_hit(from: Vector3, to: Vector3) -> bool:
	var enemies := _sword._enemies
	var found := enemies.find_near_segment(Vector2(from.x, from.z), Vector2(to.x, to.z), _v("throw.width"))
	if found.is_empty():
		return false
	var start := Vector2(from.x, from.z)
	var best := found[0]
	for i in found:
		if enemies.get_positions()[i].distance_squared_to(start) < enemies.get_positions()[best].distance_squared_to(start):
			best = i
	enemies.hit(PackedInt32Array([best]), _damage * _t("knife_fan.side_damage_factor"), _v("throw.knockback"), PackedVector2Array([_sword._player_flat()]), true)
	_sword._rage().on_damage_dealt(enemies.last_damage_dealt, "knife_throw")
	fan_hits += 1
	return true


func _clear_extras() -> void:
	for extra in _extras:
		var mesh: MeshInstance3D = extra["mesh"]
		mesh.visible = false
		_spare.append(mesh)
	_extras.clear()


func _new_knife_mesh() -> MeshInstance3D:
	var mesh := MeshInstance3D.new()
	mesh.mesh = _knife.mesh
	mesh.material_override = _knife.material_override
	mesh.top_level = true
	_sword.add_child(mesh)
	return mesh


# --- Strangling Chain (Verwandlungs-Karte) ---

## Fesselt das Ziel des Kettenzugs: Es kann duration Sekunden weder laufen noch angreifen.
func _bind(id: int) -> void:
	var enemies := _sword._enemies
	var duration := _t("knife_strangle.duration")
	enemies.stun(enemies.index_of_id(id), duration, _sword._player_flat())
	binds += 1
	for entry in _bound:
		if entry["id"] == id:
			entry["left"] = duration # schon gefesselt: die Zeit beginnt neu
			return
	var rings: Node3D = _spare_rings.pop_back() if not _spare_rings.is_empty() else _new_rings()
	rings.visible = true
	_bound.append({"id": id, "left": duration, "rings": rings})
	_update_bound(0.0)


## Die Kettenringe folgen dem Gefesselten, bis die Zeit um ist oder er stirbt.
func _update_bound(delta: float) -> void:
	for k in range(_bound.size() - 1, -1, -1):
		var entry: Dictionary = _bound[k]
		entry["left"] = float(entry["left"]) - delta
		var rings: Node3D = entry["rings"]
		var index := _sword._enemies.index_of_id(entry["id"])
		if index < 0 or float(entry["left"]) <= 0.0:
			rings.visible = false
			_spare_rings.append(rings)
			_bound.remove_at(k)
		else:
			var p := _sword._enemies.get_positions()[index]
			rings.global_position = Vector3(p.x, _t("knife_strangle.ring_height"), p.y)


## Für Tests: Sind gerade Kettenringe um Gegner "id" zu sehen?
func is_bound(id: int) -> bool:
	for entry in _bound:
		if entry["id"] == id:
			return (entry["rings"] as Node3D).visible
	return false


func _clear_bound() -> void:
	for entry in _bound:
		var rings: Node3D = entry["rings"]
		rings.visible = false
		_spare_rings.append(rings)
	_bound.clear()


## Zwei schräge Kettenringe um den Oberkörper.
func _new_rings() -> Node3D:
	_ensure_meshes()
	var rings := Node3D.new()
	rings.top_level = true
	var radius := _sword._enemies.get_radius()
	var torus := TorusMesh.new()
	torus.inner_radius = radius
	torus.outer_radius = radius + 0.06
	for side: float in [1.0, -1.0]:
		var ring := MeshInstance3D.new()
		ring.mesh = torus
		ring.material_override = _chain.material_override
		ring.position.y = 0.13 * side
		ring.rotation_degrees.x = 14.0 * side
		rings.add_child(ring)
	_sword.add_child(rings)
	return rings


# --- Todesreigen (Ulti, Taste Q) ---

## Geht nur, wenn mindestens ein Gegner in Reichweite vor dem Gladiator steht.
func can_ult() -> bool:
	return not _find_dance_targets().is_empty()


func start_ult() -> void:
	_dance_queue = _find_dance_targets()
	_dance_total = _dance_queue.size()
	for id in _dance_queue:
		_mark(id)
	_dancing = true
	_mark_left = _u("mark_time")
	_jumps_left = 0
	_pull_damage = ult_damage()
	_return_speed = _v("throw.return_speed")
	_pulling = true
	_sword.set_ult_invulnerable(true)
	_sword._set_glow(1.0) # Phase 1: die Klinge leuchtet, die Ziele sind markiert
	_sword._play_stretched(_sword._anim("charge"), _u("mark_time"))


## true = der Todesreigen läuft noch.
func update_ult(delta: float) -> bool:
	if not _dancing:
		return false
	if _mark_left > 0.0:
		_mark_left -= delta
		if _mark_left <= 0.0 and not _next_dance_target():
			return _end_dance()
		return true
	if update_rmb(delta):
		return true
	return _end_dance()


## Schaden pro Ziel mit Geschenk, Rage und der Karte "Death Dance Damage".
func ult_damage() -> float:
	return _sword._damage(_u("damage")) * (1.0 + _sword._card("knife_ult_damage"))


## Die Gegner am nächsten am Fadenkreuz (bis range, im Bogen aim_arc_deg), höchstens targets viele
## (Karte "Death Dance Targets"). Reihenfolge des Reigens: der nächste zum Gladiator zuerst.
func _find_dance_targets() -> Array[int]:
	var enemies := _sword._enemies
	var center := _sword._player_flat()
	var forward := _sword._forward_flat().normalized()
	var found := enemies.find_in_arc(center, forward, _u("range"), _u("aim_arc_deg"))
	var order: Array = []
	for i in found:
		var offset := enemies.get_positions()[i] - center
		order.append([absf(forward.angle_to(offset)), offset.length(), enemies.get_ids()[i]])
	order.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
	order = order.slice(0, int(_u("targets") + _sword._card("knife_ult_targets")))
	order.sort_custom(func(a: Array, b: Array) -> bool: return a[1] < b[1])
	var ids: Array[int] = []
	for entry in order:
		ids.append(entry[2])
	return ids


## Markiert einen Gegner: Er bleibt mark_stun Sekunden betäubt stehen, bis der Reigen ihn erreicht.
func _mark(id: int) -> void:
	var index := _sword._enemies.index_of_id(id)
	if index >= 0:
		_sword._enemies.stun(index, _u("mark_stun"), _sword._player_flat())


## Hakt die Kette beim nächsten noch lebenden markierten Gegner ein. false = keiner mehr.
func _next_dance_target() -> bool:
	var enemies := _sword._enemies
	while not _dance_queue.is_empty():
		var id: int = _dance_queue.pop_front()
		var index := enemies.index_of_id(id)
		if index < 0:
			continue
		_target_id = id
		last_pull_target = id
		_line_hit.clear()
		_pos = _hand_position()
		_dir = (_enemy_chest(index) - _pos).normalized()
		_recover = _v("pull.recover_time")
		flight = Flight.HOOK
		_show_visuals()
		_sword._play_stretched(_sword._anim("thrust"), _v("pull.animation_time"))
		return true
	return false


## Endless Dance: Der Gegner am nächsten zum Gladiator (höchstens radius Meter, noch nicht markiert)
## kommt als nächstes Ziel dazu, bis max_total Ziele erreicht sind.
func _add_endless_target() -> void:
	if _dance_total >= int(_t("knife_endless.max_total")):
		return
	var enemies := _sword._enemies
	var center := _sword._player_flat()
	var ids := enemies.get_ids()
	var best := -1
	var best_distance := INF
	for i in enemies.find_in_circle(center, _t("knife_endless.radius")):
		if _dance_queue.has(ids[i]):
			continue
		var distance := enemies.get_positions()[i].distance_squared_to(center)
		if distance < best_distance:
			best_distance = distance
			best = ids[i]
	if best < 0:
		return
	_dance_queue.push_front(best)
	_dance_total += 1
	_mark(best)


func _end_dance() -> bool:
	_dancing = false
	_dance_queue.clear()
	_pulling = false
	_hide_visuals()
	_sword.set_ult_invulnerable(false)
	_sword._set_glow(0.0)
	return false


# --- Hilfen ---

func _v(key: String) -> float:
	return Balance.get_float("knife." + key)


func _t(key: String) -> float:
	return Balance.get_float("transforms." + key)


func _u(key: String) -> float:
	return Balance.get_float("knife.ult." + key)


## Wo die Kette am Gladiator hängt: rechte Hand, vor der Brust.
func _hand_position() -> Vector3:
	var player := _sword._player
	var forward := _sword._rig.get_view_forward()
	var flat := Vector3(forward.x, 0.0, forward.z).normalized()
	var right := flat.cross(Vector3.UP)
	return player.global_position + Vector3(0.0, 1.55, 0.0) + flat * 0.35 + right * 0.25


func _enemy_chest(index: int) -> Vector3:
	var p := _sword._enemies.get_positions()[index]
	return Vector3(p.x, _v("throw.height"), p.y)


func _target_flat_or_pos() -> Vector3:
	var index := _sword._enemies.index_of_id(_target_id)
	if index >= 0:
		_pos = _enemy_chest(index)
	return _pos


func _show_visuals() -> void:
	_ensure_meshes()
	_knife.visible = true
	_chain.visible = true
	_place_visuals()


func _hide_visuals() -> void:
	if _knife != null:
		_knife.visible = false
	if _chain != null:
		_chain.visible = false


func _place_visuals() -> void:
	if _knife == null:
		return
	var direction := _dir if flight != Flight.RETURN else (_pos - _hand_position())
	if direction.length_squared() < 0.0001:
		direction = _dir
	_knife.global_transform = Transform3D(Basis.looking_at(direction.normalized(), Vector3.UP), _pos)
	_update_chain(_pos)


func _update_chain(knife_pos: Vector3) -> void:
	if _chain == null:
		return
	var hand := _hand_position()
	var along := knife_pos - hand
	var length := along.length()
	if length < 0.05:
		_chain.visible = false
		return
	_chain.visible = true
	_chain.global_transform = Transform3D(Basis.looking_at(along / length, Vector3.UP), (hand + knife_pos) * 0.5)
	_chain.scale = Vector3(1.0, 1.0, length)


func _ensure_meshes() -> void:
	if _knife != null:
		return
	_knife = MeshInstance3D.new()
	var blade := BoxMesh.new()
	blade.size = Vector3(0.06, 0.02, 0.4)
	_knife.mesh = blade
	var knife_material := StandardMaterial3D.new()
	knife_material.albedo_color = Balance.get_color("look.knife_color")
	knife_material.metallic = 0.8
	knife_material.roughness = 0.35
	_knife.material_override = knife_material
	_knife.top_level = true
	_chain = MeshInstance3D.new()
	var link := BoxMesh.new()
	link.size = Vector3(0.025, 0.025, 1.0)
	_chain.mesh = link
	var chain_material := StandardMaterial3D.new()
	chain_material.albedo_color = Balance.get_color("look.chain_color")
	chain_material.metallic = 0.6
	_chain.material_override = chain_material
	_chain.top_level = true
	_sword.add_child(_knife)
	_sword.add_child(_chain)
