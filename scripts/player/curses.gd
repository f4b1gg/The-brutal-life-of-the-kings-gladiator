class_name Curses
extends Node
## Flüche der Hofmagier auf den Spieler (Fabi 2026-12-03, KONZEPT §12 #18, Experiment).
## Magier verfluchen den Spieler, wenn er nicht im Nahkampf ist (Kiten, Zeit schinden).
## Ein Fluch ist nicht ausweichbar. Er läuft eine feste Zeit, derselbe Fluch noch mal startet sie neu.
##  - BURN (Brennen): Schaden über Zeit. Kann das Leben unter die Rage-Schwelle drücken (dann geht E).
##  - SLOW (Verlangsamung): langsamer laufen. Der Stoß-Dash bleibt schnell, damit kann man fliehen.
##  - EXHAUST (Erschöpfung): Abklingzeiten laufen langsamer (Fabi 2026-12-09, vierte Runde, vorher: Ausdauer lädt nicht).
## Der Spieler fragt move_factor(), die Abklingzeiten cooldown_rate(). Zahlen in balance.json
## unter mage_spells.

enum Kind { BURN, SLOW, EXHAUST }
const KEYS: Array[String] = ["burn", "slow", "exhaust"]

## Ein Fluch hat gerade getroffen (für den lila Bildrand).
signal cursed(kind: int)

## Für Tests: so oft wurde der Spieler verflucht.
var count := 0

var _left := PackedFloat32Array([0.0, 0.0, 0.0])
var _health: Health


func setup(health: Health) -> void:
	_health = health


## Neuer Run: keine Flüche.
func reset() -> void:
	for kind in _left.size():
		_left[kind] = 0.0


func apply(kind: int) -> void:
	_left[kind] = Balance.get_float("mage_spells.%s.duration" % KEYS[kind])
	count += 1
	cursed.emit(kind)


func is_active(kind: int) -> bool:
	return _left[kind] > 0.0


func time_left(kind: int) -> float:
	return _left[kind]


func move_factor() -> float:
	return Balance.get_float("mage_spells.slow.move_factor") if is_active(Kind.SLOW) else 1.0


func cooldown_rate() -> float:
	return Balance.get_float("mage_spells.exhaust.cooldown_rate") if is_active(Kind.EXHAUST) else 1.0


func _physics_process(delta: float) -> void:
	if is_active(Kind.BURN) and _health != null:
		# Nicht länger brennen als die Restzeit, damit die Summe genau stimmt.
		var burn_time := minf(delta, _left[Kind.BURN])
		_health.take_damage(Balance.get_float("mage_spells.burn.damage_per_second") * burn_time)
	for kind in _left.size():
		_left[kind] = maxf(0.0, _left[kind] - delta)
