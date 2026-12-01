class_name Health
extends Node
## Lebenspunkte des Spielers (KONZEPT §3: 100 HP).
## Heilen kann man nur im Berserker (kommt in M5), deshalb gibt es hier noch keine Heilung.

signal changed(current: float, maximum: float)
signal died

## Für Tests: Der Spieler nimmt keinen Schaden.
var invulnerable := false
var maximum: float
var current: float


func _ready() -> void:
	maximum = Balance.get_float("player.max_hp")
	current = maximum


func take_damage(amount: float, _source_type: int = -1) -> void:
	if invulnerable or current <= 0.0:
		return
	current = maxf(0.0, current - amount)
	changed.emit(current, maximum)
	if current <= 0.0:
		died.emit()


func is_alive() -> bool:
	return current > 0.0


func reset() -> void:
	current = maximum
	changed.emit(current, maximum)
