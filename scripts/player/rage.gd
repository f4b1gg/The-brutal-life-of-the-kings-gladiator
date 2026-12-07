class_name Rage
extends Node
## Rage-Modus (Fabi 2026-12-03, Experiment auf dem Zweig experiment/rage-balance, ersetzt bei
## Übernahme Frustration und Berserker aus KONZEPT §3).
##
## So läuft er:
##  1. BEREIT: Fällt das Leben durch einen Treffer auf 20 % oder weniger, bricht Rage aus.
##  2. AKTIV (8 s): Beim Ausbruch ein Schrei, der nahe Gegner zurückwirft und kurz betäubt.
##     Ausdauer sofort voll und lädt schneller. Schneller schlagen, Cleave und Stoß laden schneller,
##     schneller laufen. Lebensraub: Jeder Treffer heilt einen Teil des verursachten Schadens
##     (Einzelziel-Angriffe mehr, der Cleave weniger pro Gegner). Das ist die einzige Heilung.
##  3. ABKLINGEN (25 s): Kein Rage, keine Heilung. Wer jetzt wieder unter 20 % fällt, muss sich
##     zurückziehen. Jede gelungene Parade verkürzt das Abklingen um 3 s.
##  Danach wieder BEREIT: Der nächste Treffer unter 20 % löst Rage aus.
## Das Schwert fragt attack_speed(), charge_factor() und meldet Schaden über on_damage_dealt().
## Der Spieler fragt move_factor(). Alle Zahlen in balance.json unter "rage".

enum State { READY, ACTIVE, COOLDOWN }

signal started
signal ended

var state := State.READY
## AKTIV: restliche Rage-Zeit. ABKLINGEN: restliche Abklingzeit. BEREIT: 0.
var time_left := 0.0
## Für Tests und Anzeigen: so oft wurde Rage ausgelöst, so viel hat der letzte Rage geheilt.
var activations := 0
var healed := 0.0

var _player: Node3D
var _health: Health
var _stamina: Stamina
var _enemies: EnemyManager
var _last_hp := INF # Leben beim letzten Signal: Rage zündet nur, wenn es gesunken ist


func setup(player: Node3D, health: Health, stamina: Stamina, enemies: EnemyManager) -> void:
	_player = player
	_health = health
	_stamina = stamina
	_enemies = enemies
	_health.changed.connect(_on_health_changed)


## Neuer Run: Rage ist sofort bereit.
func reset() -> void:
	state = State.READY
	time_left = 0.0
	healed = 0.0


func is_active() -> bool:
	return state == State.ACTIVE


## Ab diesem Anteil der HP (0..1) bricht Rage aus.
func get_threshold() -> float:
	return Balance.get_float("rage.hp_threshold")


## Schlag-Tempo als Faktor (1,3 = 30 % schneller). Zeiten werden durch diesen Wert geteilt.
func attack_speed() -> float:
	return Balance.get_float("rage.attack_speed") if is_active() else 1.0


## Ladezeit-Faktor für Cleave und Stoß (0,6 = in 60 % der Zeit voll).
func charge_factor() -> float:
	return Balance.get_float("rage.charge_factor") if is_active() else 1.0


func move_factor() -> float:
	return Balance.get_float("rage.move_factor") if is_active() else 1.0


## Das Schwert meldet jeden Treffer: "dealt" = tatsächlich abgezogene HP, "attack" = tap, cleave,
## thrust oder counter. Im Rage heilt das einen Teil davon (Lebensraub).
func on_damage_dealt(dealt: float, attack: String) -> void:
	if not is_active() or dealt <= 0.0:
		return
	var amount := dealt * Balance.get_float("rage.lifesteal." + attack)
	var before := _health.current
	_health.heal(amount)
	healed += _health.current - before


## Gelungene Parade: Abklingen wird kürzer (Grund zum Parieren, auch wenn Rage noch nicht bereit ist).
func on_parried() -> void:
	if state == State.COOLDOWN:
		time_left = maxf(0.0, time_left - Balance.get_float("rage.parry_cooldown_cut"))


func _on_health_changed(current: float, maximum: float) -> void:
	# Nur ein Treffer (Leben sinkt) zündet Rage, nicht die Level-up-Karte "Max HP" (Leben steigt).
	var dropped := current < _last_hp
	_last_hp = current
	if dropped and state == State.READY and current > 0.0 and current <= maximum * get_threshold():
		_start()


func _start() -> void:
	state = State.ACTIVE
	time_left = Balance.get_float("rage.duration")
	activations += 1
	healed = 0.0
	_stamina.current = _stamina.maximum
	if _enemies != null and _player != null:
		var center := Vector2(_player.global_position.x, _player.global_position.z)
		_enemies.roar(center, Balance.get_float("rage.roar_radius"), Balance.get_float("rage.roar_push"), Balance.get_float("rage.roar_stun"))
	started.emit()


func _physics_process(delta: float) -> void:
	match state:
		State.ACTIVE:
			# Ausdauer lädt im Rage schneller (zusätzlich zur normalen Regeneration).
			var extra := _stamina.base_regen() * (Balance.get_float("rage.stamina_regen_factor") - 1.0)
			_stamina.current = minf(_stamina.maximum, _stamina.current + extra * delta)
			time_left -= delta
			if time_left <= 0.0:
				state = State.COOLDOWN
				time_left = Balance.get_float("rage.cooldown")
				ended.emit()
		State.COOLDOWN:
			time_left -= delta
			if time_left <= 0.0:
				state = State.READY
				time_left = 0.0
