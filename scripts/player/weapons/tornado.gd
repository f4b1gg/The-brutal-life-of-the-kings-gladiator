class_name Tornado
extends RefCounted
## Tornado (Fabi 2026-12-28: "so eine Art Tornado, damit man die Gegnermassen an sich ranpullen kann und
## dann seine AOE-Angriffe wirken"). Fähigkeit für alle Waffen, Taste F oder die Daumentaste der Maus,
## Abklingzeit im Slot "tornado". Er unterbricht nichts: Man wirft ihn mitten im Schlagen.
##   1. Er rast zum Punkt unter dem Fadenkreuz (höchstens range Meter).
##   2. time Sekunden lang zieht er alle im Umkreis radius zur Mitte, dreht sie im Kreis und hebt sie
##      dort in die Luft (EnemyManager.swirl). Wer darin steckt, kann nichts tun.
##   3. Danach bleiben sie noch hold Sekunden betäubt auf einem Haufen: Zeit für LMB, RMB oder Q.
## Karten: tornado_radius, tornado_cooldown, tornado_fire (brennt: viel mehr Schaden), tornado_burst
## (platzt am Ende wie ein Donnerschlag). Der Riese ist zu schwer, seine Haltung leidet aber etwas.
## Gehört zum Waffen-Knoten (sword.gd), der update() jeden Takt aufruft. Das Bild malt TornadoFx.

var active := false
## Mitte des Wirbels am Boden.
var pos := Vector2.ZERO
## 0 = gerade geworfen, 1 = löst sich auf.
var progress := 0.0
## Für Tests: Würfe, gezogene Gegner (Höchstzahl eines Wurfs) und Kills durch das Platzen.
var casts := 0
var caught := 0
var bursts := 0
var burst_hits := 0

var _sword: Sword
var _goal := Vector2.ZERO
var _left := 0.0
var _tick_left := 0.0
var _boss_shaken := false


func _init(sword: Sword) -> void:
	_sword = sword


func reset() -> void:
	active = false
	progress = 0.0


func radius() -> float:
	return _v("radius") + _sword._card("tornado_radius")


func cooldown() -> float:
	return _sword.cooldowns.scaled(_v("cooldown")) * maxf(0.2, 1.0 - _sword._card("tornado_cooldown"))


func is_burning() -> bool:
	return _sword._has("tornado_fire")


## Wirft den Tornado, wenn die Abklingzeit um ist.
func cast() -> bool:
	if active or not _sword.cooldowns.is_ready("tornado"):
		return false
	var goal := _sword.get_leap_target(_v("range"))
	_goal = Vector2(goal.x, goal.z)
	pos = _sword._player_flat() + _sword._forward_flat().normalized() * 1.2
	_left = _v("time")
	_tick_left = _v("tick")
	_boss_shaken = false
	active = true
	progress = 0.0
	casts += 1
	caught = 0
	_sword.cooldowns.start("tornado", cooldown())
	_sword.acted.emit("tornado")
	return true


func update(delta: float) -> void:
	if not active:
		return
	var enemies := _sword._enemies
	pos = enemies._resolve_walls(pos.move_toward(_goal, _v("travel_speed") * delta))
	_left -= delta
	progress = clampf(1.0 - _left / _v("time"), 0.0, 1.0)
	caught = maxi(caught, enemies.swirl(pos, radius(), _v("pull_speed") * delta, _v("turn_speed") * delta, _v("core"), _v("lift_height"), _v("hold")))
	var boss := enemies.get_boss_index()
	if boss >= 0 and not _boss_shaken and enemies.get_positions()[boss].distance_to(pos) < radius():
		_boss_shaken = true
		enemies.shake_boss(_v("boss_stance"))
	_tick_left -= delta
	if _tick_left <= 0.0:
		_tick_left += _v("tick")
		var burning := is_burning()
		_strike(_v("core") * (2.6 if burning else 1.9), _sword._transform("tornado_fire.damage") if burning else _v("tick_damage"), 0.0)
	if _left <= 0.0:
		active = false
		if _sword._has("tornado_burst"):
			_burst()


## Der Wirbel platzt: Donnerschlag auf den ganzen Haufen.
func _burst() -> void:
	bursts += 1
	_sword.acted.emit("tornado_burst")
	_sword.lightning.emit(Vector3(pos.x, 0.0, pos.y))
	burst_hits += _strike(_sword._transform("tornado_burst.radius"), _sword._transform("tornado_burst.damage"), _sword._transform("tornado_burst.stun"))


func _strike(reach: float, damage: float, stun: float) -> int:
	var enemies := _sword._enemies
	var targets := enemies.find_in_circle(pos, reach)
	if targets.is_empty():
		return 0
	var ids: Array[int] = []
	for i in targets:
		ids.append(enemies.get_ids()[i])
	enemies.hit(targets, _sword._damage(damage), 0.0, PackedVector2Array([pos]))
	_sword._rage().on_damage_dealt(enemies.last_damage_dealt, "tornado")
	if stun > 0.0:
		for id in ids:
			enemies.stun(enemies.index_of_id(id), stun, pos)
	return ids.size()


## Taste als Text (für die Anzeige).
static func key_name() -> String:
	for event in InputMap.action_get_events("tornado"):
		if event is InputEventKey:
			return OS.get_keycode_string((event as InputEventKey).physical_keycode)
	return "?"


func _v(key: String) -> float:
	return Balance.get_float("tornado." + key)
