class_name KnifeMoves
extends RefCounted
## Kettenmesser (Fabi 2026-12-08, VISION §4, Review §6): was nur das Kettenmesser kann. Gehört zum
## Waffen-Knoten (scripts/player/sword.gd), der Parade und Konter selbst erledigt.
##   LMB kurz   = Schnellwurf (Fabi 2026-12-09, statt Stich): Das Messer fliegt sehr schnell geradeaus,
##                trifft den ersten Gegner auf der Linie (wie ein Tap: kostenlos, Frontschild hält dagegen)
##                und wird sofort zurückgerissen. Erst aus der Ferne schwach machen, dann mit RMB hinziehen.
##   LMB halten = schwerer Wurf: Das Messer fliegt geradeaus bis range und durchbohrt die ersten pierce
##                Gegner auf der Linie (Karte "Knife Throw Pierce" +1). Dann holt die Kette es zurück.
##   RMB        = Kettenzug: Ziel = der Gegner am nächsten am Fadenkreuz (bis range Meter, Karte
##                "Chain Range"). Loslassen: Das Messer hakt sich ein, die Kette zieht den Gladiator zu
##                ihm. Gegner auf dem Weg bekommen line_damage, das Ziel damage_min..damage_max. Stirbt
##                das Ziel, kommt die Ausdauer zurück (kill_refund), damit gehen Ketten von Kill zu Kill.
##                Kein Ziel: Das Messer fliegt ins Leere, die Ausdauer ist weg. Keine Unverwundbarkeit.
## Werte in balance.json unter knife.throw und knife.pull.
## Verwandlungs-Karten (Fabi 2026-12-09, Werte unter transforms):
##   Fan of Knives  = Der Schnellwurf wirft zusätzlich Messer ohne Kette schräg zur Seite (_extras).
##   Chain Reaction = Tötet der Kettenzug sein Ziel, hakt die Kette sofort beim nächsten Gegner ein
##                    (am nächsten am Fadenkreuz), höchstens jumps Mal, ohne Ausdauer.

enum Flight { NONE, THROW_OUT, RETURN, HOOK, MISS_OUT }

var flight := Flight.NONE
## Für Tests: Treffer des Wurfs, Kills und Rückgaben des Kettenzugs (Summen seit dem Start).
var throw_hits := 0
var quick_hits := 0
var pull_kills := 0
var refunds := 0
var last_pull_target := -1 # id des letzten Ziels (-1 = Fehlwurf)
var fan_hits := 0 # Treffer der Seiten-Messer (Fan of Knives)
var chain_jumps := 0 # Sprünge der Kette (Chain Reaction)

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
var _quick := false # Schnellwurf (Tap) statt schwerer Wurf
var _hit := {}
# Kettenzug
var _pulling := false
var _target_id := -1
var _pull_damage := 0.0
var _pull_cost := 0.0
var _pull_from := Vector2.ZERO
var _line_hit := {}
var _recover := 0.0
var _jumps_left := 0 # Chain Reaction: so oft darf die Kette noch springen
# Fan of Knives: Seiten-Messer {"pos", "dir", "travelled", "mesh"} und unbenutzte Modelle
var _extras: Array[Dictionary] = []
var _spare: Array[MeshInstance3D] = []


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
	_quick = false
	_pulling = false
	_recover = 0.0
	_jumps_left = 0
	_hide_visuals()
	_clear_extras()


func dispose() -> void:
	_clear_extras()
	for mesh in _spare:
		mesh.queue_free()
	_spare.clear()
	for mesh in [_knife, _chain]:
		if mesh != null:
			(mesh as Node).queue_free()
	_knife = null
	_chain = null


## Schaden eines voll aufgeladenen Kettenzugs auf sein Ziel (für die Farbe der HP-Leisten).
func full_pull_damage() -> float:
	return _sword._damage(_v("pull.damage_max")) * (1.0 + _sword._card("chain_damage"))


## Ziel des Kettenzugs, wenn man jetzt loslässt (Index im EnemyManager, -1 = keins).
func find_pull_target() -> int:
	var enemies := _sword._enemies
	return enemies.find_best_in_front(_sword._player_flat(), _sword._forward_flat(), pull_range(), _v("pull.aim_arc_deg"))


func pull_range() -> float:
	var extra := _t("knife_blink.extra_range") if _sword._has("knife_blink") else 0.0
	return _v("pull.range") + _sword._card("chain_range") + extra


## Blink Chain (Verwandlungs-Karte): Haken und Zug fast so schnell wie ein Teleport.
func _hook_speed() -> float:
	return _t("knife_blink.hook_speed") if _sword._has("knife_blink") else _v("pull.hook_speed")


func _pull_speed() -> float:
	return _t("knife_blink.pull_speed") if _sword._has("knife_blink") else _v("pull.speed")


# --- Schnellwurf (LMB kurz) ---

## Vom Schwert-Knoten im Moment des Abwurfs der Tap-Bewegung gerufen (statt eines Nahkampf-Treffers).
func hit_tap() -> void:
	_quick = true
	_damage = _sword.tap_damage()
	_pierce_left = 1
	_speed = _v("tap.speed")
	_return_speed = _v("tap.return_speed")
	_range = _v("tap.range")
	_launch()
	if _sword._has("knife_fan"):
		_launch_fan()


# --- Schwerer Wurf (LMB halten) ---

func release_charge(level: float) -> void:
	_quick = false
	_damage = _sword._damage(lerpf(_v("throw.damage_min"), _v("throw.damage_max"), level)) * (1.0 + _sword._card("knife_throw_damage"))
	_pierce_left = int(_v("throw.pierce"))
	_speed = _v("throw.speed")
	_return_speed = _v("throw.return_speed")
	_range = _v("throw.range")
	var speed := _sword._rage().attack_speed()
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


# --- Kettenzug (RMB) ---

func release_rmb(level: float) -> void:
	_pull_cost = _sword.thrust_cost()
	_pull_damage = _sword._damage(lerpf(_v("pull.damage_min"), _v("pull.damage_max"), level)) * (1.0 + _sword._card("chain_damage"))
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
				_target_id = -1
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


## Angekommen: Ziel treffen. Tot = Ausdauer zurück.
func _finish_pull() -> void:
	var enemies := _sword._enemies
	var index := enemies.index_of_id(_target_id)
	_target_id = -1
	if index < 0:
		return
	var kills := enemies.hit(PackedInt32Array([index]), _pull_damage, _v("pull.knockback"), PackedVector2Array([_sword._player_flat()]))
	_sword._rage().on_damage_dealt(enemies.last_damage_dealt, "chain_pull")
	if kills > 0:
		pull_kills += 1
		refunds += 1
		_sword._stamina.refund(_pull_cost * _v("pull.kill_refund"))
		if _jumps_left > 0:
			_jump_chain()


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
	if _quick:
		# Wie ein Tap: Der Frontschild des Schildträgers hält dagegen (vom Spieler aus gesehen).
		enemies.hit(targets, _damage, _v("tap.knockback"), PackedVector2Array([_sword._player_flat()]), true)
		_sword._rage().on_damage_dealt(enemies.last_damage_dealt, "knife_tap")
		quick_hits += targets.size()
		return
	enemies.hit(targets, _damage, _v("throw.knockback"), PackedVector2Array([Vector2(from.x, from.z)]))
	_sword._rage().on_damage_dealt(enemies.last_damage_dealt, "knife_throw")
	throw_hits += targets.size()


# --- Fan of Knives (Verwandlungs-Karte) ---

## Seiten-Messer: abwechselnd rechts und links vom Schnellwurf, je angle_deg weiter außen.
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
		var step := minf(_v("tap.speed") * delta, _v("tap.range") - float(extra["travelled"]))
		var to := from + direction * step
		extra["pos"] = to
		extra["travelled"] = float(extra["travelled"]) + step
		var mesh: MeshInstance3D = extra["mesh"]
		if _side_knife_hit(from, to) or float(extra["travelled"]) >= _v("tap.range") - 0.001:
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
	enemies.hit(PackedInt32Array([best]), _damage * _t("knife_fan.side_damage_factor"), _v("tap.knockback"), PackedVector2Array([_sword._player_flat()]), true)
	_sword._rage().on_damage_dealt(enemies.last_damage_dealt, "knife_tap")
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


# --- Hilfen ---

func _v(key: String) -> float:
	return Balance.get_float("knife." + key)


func _t(key: String) -> float:
	return Balance.get_float("transforms." + key)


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
