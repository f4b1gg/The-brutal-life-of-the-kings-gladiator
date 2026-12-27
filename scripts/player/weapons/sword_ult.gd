class_name SwordUlt
extends RefCounted
## Klingensturm (Fabi 2026-12-09, vierte Runde): die Ulti des Zweihandschwerts (Taste Q). Gehört zum Waffen-Knoten
## (scripts/player/sword.gd), der Abklingzeit und Eingabe erledigt. Zwei Phasen:
##   1. Wirbeln: spin_time Sekunden (Karte "Bladestorm Duration" +). Alle tick Sekunden trifft der Wirbel
##      jeden Gegner im Umkreis radius (tick_damage, kleiner Rückstoß), die Klinge schwingt jedes Mal und
##      ein Ring zeigt die Fläche. Laufen geht normal: mitten in die Menge laufen.
##   2. Abschluss-Schlag: Schockwelle mit slam_radius, slam_damage und starkem Rückstoß, danach
##      slam_recover Sekunden.
## Die ganze Zeit ist der Gladiator unverwundbar. Karte "Bladestorm Damage" gilt für beide Phasen.
## Verwandlungs-Karte Vortex (sword_vortex): Während des Wirbelns zieht der Sturm Gegner im Umkreis
## radius heran (EnemyManager.pull), damit der Abschluss-Schlag alle erwischt.
## Werte in balance.json unter sword.ult und transforms.sword_vortex.

enum Phase { NONE, SPIN, SLAM }

var phase := Phase.NONE
## Für Tests: Wirbel-Treffer und Treffer des Abschluss-Schlags (Summen seit dem Start).
var ticks := 0
var tick_hits := 0
var slam_hits := 0

var _sword: Sword
var _left := 0.0
var _tick_left := 0.0


func _init(sword: Sword) -> void:
	_sword = sword


func reset() -> void:
	phase = Phase.NONE


## Der Klingensturm geht immer (auch ohne Gegner in der Nähe).
func can_ult() -> bool:
	return true


func start_ult() -> void:
	phase = Phase.SPIN
	_left = spin_time()
	_tick_left = 0.0 # der erste Wirbel trifft sofort
	_sword.set_ult_invulnerable(true)


## Dauer des Wirbelns mit der Karte "Bladestorm Duration".
func spin_time() -> float:
	return _v("spin_time") + _sword._card("sword_ult_duration")


## true = der Klingensturm läuft noch.
func update_ult(delta: float) -> bool:
	match phase:
		Phase.SPIN:
			if _sword._has("sword_vortex"):
				var reach := Balance.get_float("player.body_radius") + _sword._enemies.get_radius() + Balance.get_float("steering.contact_gap")
				_sword._enemies.pull(_sword._player_flat(), _sword._transform("sword_vortex.radius"), _sword._transform("sword_vortex.pull_speed") * delta, reach)
			_tick_left -= delta
			if _tick_left <= 0.0:
				_tick_left += _v("tick")
				_spin_hit()
			_left -= delta
			if _left <= 0.0:
				_slam()
				phase = Phase.SLAM
				_left = _v("slam_recover")
			return true
		Phase.SLAM:
			_left -= delta
			if _left > 0.0:
				return true
			phase = Phase.NONE
			_sword.set_ult_invulnerable(false)
	return false


func _spin_hit() -> void:
	ticks += 1
	_sword.acted.emit("swing")
	_sword._play_stretched(_sword._anim("cleave"), _v("tick"))
	var radius := _v("radius")
	_sword.show_ring(radius)
	var enemies := _sword._enemies
	var center := _sword._player_flat()
	var targets := enemies.find_in_circle(center, radius)
	if targets.is_empty():
		return
	enemies.hit(targets, _damage(_v("tick_damage")), _v("knockback"), PackedVector2Array([center]))
	_sword._rage().on_damage_dealt(enemies.last_damage_dealt, "sword_ult")
	tick_hits += targets.size()


func _slam() -> void:
	_sword.acted.emit("slam")
	_sword._play_stretched(_sword._anim("cleave"), maxf(0.12, _v("slam_recover")))
	var radius := _v("slam_radius")
	_sword.show_ring(radius)
	var enemies := _sword._enemies
	var center := _sword._player_flat()
	var targets := enemies.find_in_circle(center, radius)
	if targets.is_empty():
		return
	enemies.hit(targets, _damage(_v("slam_damage")), _v("slam_knockback"), PackedVector2Array([center]))
	_sword._rage().on_damage_dealt(enemies.last_damage_dealt, "sword_ult")
	slam_hits += targets.size()


## Schaden mit Geschenk, Rage und der Karte "Bladestorm Damage".
func _damage(base: float) -> float:
	return _sword._damage(base) * (1.0 + _sword._card("sword_ult_damage"))


func _v(key: String) -> float:
	return Balance.get_float("sword.ult." + key)
