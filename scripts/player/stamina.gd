class_name Stamina
extends Node
## Ausdauer (KONZEPT §3): max. 100, lädt sich nur von selbst auf (8 pro Sekunde).
## Tap-Schlag und Parade kosten nie etwas. Alle Fähigkeiten (Cleave, Wurf) kosten Ausdauer.
## Der Fluch "Erschöpfung" der Magier bremst das Aufladen (curses.stamina_regen_factor()),
## das Geschenk "Wein" des Publikums beschleunigt es (favor.stamina_regen_factor()).
## Level-up-Karten (M5): "Max Stamina" hebt das Maximum (raise_maximum), "Stamina Regeneration"
## erhöht die Grund-Regeneration (base_regen()). Ein neuer Run setzt beides zurück.

## Flüche des Spielers (setzt player.gd), null = keine.
var curses: Curses
## Gunst des Publikums (setzt player.gd), null = keine.
var favor: Favor
## Level-up-Karten (setzt player.gd), null = keine.
var upgrades: Upgrades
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
	current = minf(maximum, current + base_regen() * factor * delta)


## Regeneration pro Sekunde ohne Flüche und Geschenke, aber mit der Karte "Stamina Regeneration".
func base_regen() -> float:
	return _regen_per_second + (upgrades.bonus("stamina_regen") if upgrades != null else 0.0)


## Karte "Max Stamina": Maximum und aktuelle Ausdauer steigen um "amount".
func raise_maximum(amount: float) -> void:
	maximum += amount
	current += amount


func has(cost: float) -> bool:
	return current >= cost


## Zieht "cost" ab, wenn genug da ist. false = zu wenig Ausdauer, es wird nichts abgezogen.
func try_spend(cost: float) -> bool:
	if current < cost:
		return false
	current -= cost
	return true


## Gibt Ausdauer zurück (Kettenzug mit Kill), höchstens bis zum Maximum.
func refund(amount: float) -> void:
	current = minf(maximum, current + maxf(0.0, amount))


func reset() -> void:
	maximum = Balance.get_float("stamina.max")
	current = maximum
