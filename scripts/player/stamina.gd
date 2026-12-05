class_name Stamina
extends Node
## Ausdauer (KONZEPT §3): max. 100, lädt sich nur von selbst auf (8 pro Sekunde).
## Tap-Schlag und Parade kosten nie etwas. Alle Fähigkeiten (Cleave, Wurf) kosten Ausdauer.
## Der Fluch "Erschöpfung" der Magier bremst das Aufladen (curses.stamina_regen_factor()),
## das Geschenk "Wein" des Publikums beschleunigt es (favor.stamina_regen_factor()).

## Flüche des Spielers (setzt player.gd), null = keine.
var curses: Curses
## Gunst des Publikums (setzt player.gd), null = keine.
var favor: Favor
var maximum: float
var current: float
var _regen_per_second: float


func _ready() -> void:
	maximum = Balance.get_float("stamina.max")
	_regen_per_second = Balance.get_float("stamina.regen_per_second")
	current = maximum


func _physics_process(delta: float) -> void:
	var factor := curses.stamina_regen_factor() if curses != null else 1.0
	if favor != null:
		factor *= favor.stamina_regen_factor()
	current = minf(maximum, current + _regen_per_second * factor * delta)


func has(cost: float) -> bool:
	return current >= cost


## Zieht "cost" ab, wenn genug da ist. false = zu wenig Ausdauer, es wird nichts abgezogen.
func try_spend(cost: float) -> bool:
	if current < cost:
		return false
	current -= cost
	return true


func reset() -> void:
	current = maximum
