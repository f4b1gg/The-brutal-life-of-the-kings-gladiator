class_name Tornado
extends RefCounted
## Tornado: reine Kontrolle, KEIN Schaden (Fabi 2026-12-28, dritter Playtest: "Der soll nur Gegner pullen,
## den Damage haben wir ja"). Fähigkeit für alle Waffen, Taste F oder die Daumentaste der Maus,
## Abklingzeit im Slot "tornado". Er unterbricht nichts: Man wirft ihn mitten im Schlagen.
##   1. Er rast zum Punkt unter dem Fadenkreuz (höchstens range Meter).
##   2. time Sekunden lang zerrt er alle im Umkreis radius über den Sand zur Mitte und hält sie dort auf
##      einem Haufen fest (EnemyManager.gather). Sie bleiben am Boden stehen, damit jeder Schlag sie trifft.
##   3. Danach sind sie noch hold Sekunden benommen: Zeit für Sprung, Q oder Linksklick mitten hinein.
## Karten: tornado_radius (weiter), tornado_cooldown (öfter), tornado_prey (Festgehaltene nehmen mehr
## Schaden), tornado_slip (macht den Rechtsklick sofort bereit). Der Riese ist zu schwer, seine Haltung
## leidet aber etwas.
## Gehört zum Waffen-Knoten (sword.gd), der update() jeden Takt aufruft. Das Bild malt TornadoFx.

var active := false
## Mitte des Wirbels am Boden.
var pos := Vector2.ZERO
## 0 = gerade geworfen, 1 = löst sich auf.
var progress := 0.0
## Für Tests: Würfe und gezogene Gegner (Höchstzahl eines Wurfs).
var casts := 0
var caught := 0

var _sword: Sword
var _goal := Vector2.ZERO
var _left := 0.0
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


## So groß wird der Haufen in der Mitte: Viele brauchen mehr Platz, sonst schieben sie sich gegenseitig weg.
func pile_radius() -> float:
	return maxf(_v("core"), _v("pile_per_head") * sqrt(float(caught)))


## Wirft den Tornado, wenn die Abklingzeit um ist.
func cast() -> bool:
	if active or not _sword.cooldowns.is_ready("tornado"):
		return false
	var goal := _sword.get_leap_target(_v("range"))
	_goal = Vector2(goal.x, goal.z)
	pos = _sword._player_flat() + _sword._forward_flat().normalized() * 1.2
	_left = _v("time")
	_boss_shaken = false
	active = true
	progress = 0.0
	casts += 1
	caught = 0
	_sword.cooldowns.start("tornado", cooldown())
	if _sword._has("tornado_slip"):
		_sword.cooldowns.finish("rmb") # Karte Slipstream: gleich hinterherspringen
	_sword.acted.emit("tornado")
	return true


func update(delta: float) -> void:
	if not active:
		return
	var enemies := _sword._enemies
	pos = enemies._resolve_walls(pos.move_toward(_goal, _v("travel_speed") * delta))
	_left -= delta
	progress = clampf(1.0 - _left / _v("time"), 0.0, 1.0)
	var prey := 1.0 + (_sword._transform("tornado_prey.boost") if _sword._has("tornado_prey") else 0.0)
	caught = maxi(caught, enemies.gather(pos, radius(), _v("pull_speed") * delta, _v("turn_speed") * delta, pile_radius(), _v("hold"), prey))
	var boss := enemies.get_boss_index()
	if boss >= 0 and not _boss_shaken and enemies.get_positions()[boss].distance_to(pos) < radius():
		_boss_shaken = true
		enemies.shake_boss(_v("boss_stance"))
	if _left <= 0.0:
		active = false
		_sword.acted.emit("tornado_end")


## Taste als Text (für die Anzeige).
static func key_name() -> String:
	for event in InputMap.action_get_events("tornado"):
		if event is InputEventKey:
			return OS.get_keycode_string((event as InputEventKey).physical_keycode)
	return "?"


func _v(key: String) -> float:
	return Balance.get_float("tornado." + key)
