class_name Health
extends Node
## Lebenspunkte des Spielers (KONZEPT §3: 100 HP).
## Heilen kann man nur im Rage (Lebensraub, scripts/player/rage.gd), dafür gibt es heal().
## Die Level-up-Karte "Max HP" hebt das Maximum (raise_maximum), ein neuer Run setzt es zurück.

signal changed(current: float, maximum: float)
signal died

## Für Tests: Der Spieler nimmt keinen Schaden.
var invulnerable := false
## Letzte Rettung (Karte Defy Death): fragt vor dem tödlichen Treffer, true = er überlebt und current ist
## schon neu gesetzt.
var save_me := Callable()
var maximum: float
var current: float


func _ready() -> void:
	maximum = Balance.get_float("player.max_hp")
	current = maximum


func take_damage(amount: float, _source_type: int = -1) -> void:
	if invulnerable or current <= 0.0:
		return
	if current - amount <= 0.0 and save_me.is_valid() and save_me.call():
		changed.emit(current, maximum)
		return
	current = maxf(0.0, current - amount)
	changed.emit(current, maximum)
	if current <= 0.0:
		died.emit()


## Heilt um "amount", höchstens bis zum Maximum. Tote heilen nicht.
func heal(amount: float) -> void:
	if current <= 0.0 or amount <= 0.0 or current >= maximum:
		return
	current = minf(maximum, current + amount)
	changed.emit(current, maximum)


## Karte "Max HP": Maximum und aktuelles Leben steigen um "amount".
func raise_maximum(amount: float) -> void:
	if amount <= 0.0:
		return
	maximum += amount
	if current > 0.0:
		current += amount
	changed.emit(current, maximum)


func is_alive() -> bool:
	return current > 0.0


func reset() -> void:
	maximum = Balance.get_float("player.max_hp")
	current = maximum
	changed.emit(current, maximum)
