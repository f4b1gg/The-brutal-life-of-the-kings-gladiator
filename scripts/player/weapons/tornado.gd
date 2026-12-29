class_name Tornado
extends RefCounted
## Tornado: reine Kontrolle, KEIN Schaden (Fabi 2026-12-28, dritter Playtest: "Der soll nur Gegner pullen,
## den Damage haben wir ja"). Fähigkeit für alle Waffen, Taste F oder die Daumentaste der Maus,
## Abklingzeit im Slot "tornado". Er unterbricht nichts: Man wirft ihn mitten im Schlagen.
##   1. Er rast genau zum Punkt am Boden unter dem Fadenkreuz (höchstens range Meter), auch über Säulen
##      hinweg (Fabi 2026-12-29: "dort, wo man auf den Boden aimt, dort soll der Tornado auch hinfliegen";
##      vorher blieb er an einer Säule auf dem Weg hängen). Unterwegs reißt er mit, wer im Weg steht.
##   2. time Sekunden lang zerrt er alle im Umkreis radius über den Sand zur Mitte und hält sie dort auf
##      einem Haufen fest (EnemyManager.gather). Sie bleiben am Boden stehen, damit jeder Schlag sie trifft.
##   3. Danach sind sie noch hold Sekunden benommen: Zeit für Sprung, Q oder Linksklick mitten hinein.
## Karten: tornado_radius (weiter), tornado_cooldown (öfter), tornado_prey (Festgehaltene nehmen mehr
## Schaden), tornado_slip (macht den Rechtsklick sofort bereit). Der Riese ist zu schwer, seine Haltung
## leidet aber etwas. Fusion Tempest (Wrath of Jupiter + Easy Prey): Blitze schlagen in den Wirbel ein.
## Karte Supercell: Der Blitzsturm des Hammers bringt von selbst einen mit (summon).
## Gehört zum Waffen-Knoten (sword.gd), der update() jeden Takt aufruft. Das Bild malt TornadoFx.

var active := false
## Mitte des Wirbels am Boden.
var pos := Vector2.ZERO
## 0 = gerade geworfen, 1 = löst sich auf.
var progress := 0.0
## Für Tests: Würfe und gezogene Gegner (Höchstzahl eines Wurfs).
var casts := 0
var caught := 0
var bolts := 0

var _bolt_timer := 0.0
var _sword: Sword
var _goal := Vector2.ZERO
var _left := 0.0
var _total := 1.0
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
	_begin(Vector2(goal.x, goal.z), _v("time"))
	_sword.cooldowns.start("tornado", cooldown())
	if _sword._has("tornado_slip"):
		_sword.cooldowns.finish("rmb") # Karte Slipstream: gleich hinterherspringen
	return true


## Ein Tornado, der nichts kostet (Karte Supercell).
func summon(goal: Vector2, seconds: float) -> void:
	_begin(goal, seconds)


func _begin(goal: Vector2, seconds: float) -> void:
	_goal = _sword._enemies._resolve_walls(goal) # in der Arena, nicht in einer Säule
	pos = _sword._player_flat() + _sword._forward_flat().normalized() * 1.2
	_left = seconds
	_total = seconds
	_bolt_timer = 0.0
	_boss_shaken = false
	active = true
	progress = 0.0
	casts += 1
	caught = 0
	_sword.acted.emit("tornado")


## Dorthin fliegt er (Mitte des Zielkreises am Boden).
func get_goal() -> Vector2:
	return _goal


func update(delta: float) -> void:
	if not active:
		return
	var enemies := _sword._enemies
	var travelling := pos.distance_to(_goal) > 0.05
	pos = pos.move_toward(_goal, _v("travel_speed") * delta)
	if not travelling:
		_left -= delta # die Zeit läuft erst, wenn er da ist
	progress = clampf(1.0 - _left / _total, 0.0, 1.0)
	if _sword._has("fusion_tempest") and not travelling:
		_storm(delta)
	var prey := 1.0 + (_sword._transform("tornado_prey.boost") if _sword._has("tornado_prey") else 0.0)
	caught = maxi(caught, enemies.gather(pos, radius() * (_v("travel_radius") if travelling else 1.0), _v("pull_speed") * delta, _v("turn_speed") * delta, pile_radius(), _v("hold"), prey))
	var boss := enemies.get_boss_index()
	if boss >= 0 and not _boss_shaken and enemies.get_positions()[boss].distance_to(pos) < radius():
		_boss_shaken = true
		enemies.shake_boss(_v("boss_stance"))
	if _left <= 0.0:
		active = false
		_sword.acted.emit("tornado_end")


## Fusion Tempest: Blitze schlagen in den Haufen ein.
func _storm(delta: float) -> void:
	_bolt_timer -= delta
	if _bolt_timer > 0.0:
		return
	_bolt_timer += _sword._transform("fusion_tempest.interval")
	bolts += 1
	var at := pos + Vector2.from_angle(randf() * TAU) * pile_radius() * randf()
	_sword.lightning.emit(Vector3(at.x, 0.0, at.y))
	_sword.strike_circle(at, _sword._transform("fusion_tempest.radius"), _sword._damage(_sword._transform("fusion_tempest.damage")), 0.0, _sword._transform("fusion_tempest.stun"), "special", at)


## Taste als Text (für die Anzeige).
static func key_name() -> String:
	for event in InputMap.action_get_events("tornado"):
		if event is InputEventKey:
			return OS.get_keycode_string((event as InputEventKey).physical_keycode)
	return "?"


func _v(key: String) -> float:
	return Balance.get_float("tornado." + key)
