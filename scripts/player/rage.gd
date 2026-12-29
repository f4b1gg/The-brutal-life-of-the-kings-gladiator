class_name Rage
extends Node
## Rage-Modus (Fabi 2026-12-03, Experiment auf dem Zweig experiment/rage-balance, ersetzt bei
## Übernahme Frustration und Berserker aus KONZEPT §3).
##
## So läuft er (Fabi 2026-12-28: eine normale Fähigkeit statt Rettung unter 20 % Leben):
##  1. BEREIT: E löst den Rage aus, egal wie viel Leben man hat.
##  2. AKTIV (8 s): Beim Ausbruch sofort burst_heal Leben zurück, dazu ein Schrei, der nahe Gegner
##     zurückwirft und kurz betäubt.
##     Der Rechtsklick ist sofort bereit, alle Abklingzeiten laufen schneller (cooldown_rate, Fabi
##     2026-12-09 statt Ausdauer). Schneller schlagen, schneller laufen. Lebensraub: Jeder Treffer heilt einen Teil des verursachten Schadens
##     (Einzelziel-Angriffe mehr, der Cleave weniger pro Gegner). Das ist die einzige Heilung.
##  3. ABKLINGEN: Kein Rage, keine Heilung. Wer jetzt wenig Leben hat, hat ein Problem (so gewollt).
##     Jede gelungene Parade verkürzt das Abklingen um 3 s.
##  Danach wieder BEREIT.
## Karte "Blood Frenzy" (Blutrausch): Jeder Kill im Rage verlängert ihn, höchstens max_extra Sekunden
## pro Rage (transforms.blood_frenzy). Ohne Grenze würde er in der Menge nie enden.
## Das Schwert fragt attack_speed(), damage_factor() und meldet Schaden über on_damage_dealt(), die
## Abklingzeiten fragen cooldown_rate(), der Spieler move_factor(). Alle Zahlen in balance.json unter "rage".
## Level-up-Karten (Player.upgrades): RAGE Duration (länger), RAGE Cooldown (kürzer),
## RAGE Power (mehr Schaden im Rage, damit heilt der Lebensraub auch mehr).

enum State { READY, ACTIVE, COOLDOWN }

signal started
signal ended

var state := State.READY
## AKTIV: restliche Rage-Zeit. ABKLINGEN: restliche Abklingzeit. BEREIT: 0.
var time_left := 0.0
## Für Tests und Anzeigen: so oft wurde Rage ausgelöst, so viel hat der letzte Rage geheilt.
var activations := 0
## Kill-Serie: gibt zusätzliches Tempo (setzt der Spieler).
var streak: Streak
var healed := 0.0
## So viele Sekunden haben Kills den laufenden (oder letzten) Rage verlängert (Karte Blood Frenzy).
var extended := 0.0

var _steal_left := 0.0 # so viel darf der Lebensraub gerade noch heilen (Grenze pro Sekunde)
var _player: Node3D
var _health: Health
var _cooldowns: Cooldowns
var _enemies: EnemyManager
## Level-up-Karten (setzt player.gd), null = keine.
var upgrades: Upgrades


func setup(player: Node3D, health: Health, cooldowns: Cooldowns, enemies: EnemyManager) -> void:
	_player = player
	_health = health
	_cooldowns = cooldowns
	_enemies = enemies
	enemies.enemy_killed.connect(func(_type: int, _pos: Vector3) -> void: _on_kill())


## Neuer Run: Rage ist sofort bereit.
func reset() -> void:
	state = State.READY
	time_left = 0.0
	healed = 0.0
	extended = 0.0


func is_active() -> bool:
	return state == State.ACTIVE


## Wenig Leben (rage.low_hp)? Nur für Anzeigen: Hinweis in der Bildmitte, Warnung der HP-Leiste.
func is_low() -> bool:
	return _health != null and _health.current > 0.0 and _health.current <= _health.maximum * Balance.get_float("rage.low_hp")


## Schlag-Tempo als Faktor (1,3 = 30 % schneller). Zeiten werden durch diesen Wert geteilt.
func attack_speed() -> float:
	return (Balance.get_float("rage.attack_speed") if is_active() else 1.0) * (streak.tempo() if streak != null else 1.0)


## So viel schneller laufen die Abklingzeiten im Rage (2 = doppelt so schnell).
func cooldown_rate() -> float:
	return Balance.get_float("rage.cooldown_rate") if is_active() else 1.0


## Schaden im Rage (Karte RAGE Power), sonst 1.
func damage_factor() -> float:
	return 1.0 + _bonus("rage_power") if is_active() else 1.0


## Dauer des Rage mit der Karte RAGE Duration.
func get_duration() -> float:
	return Balance.get_float("rage.duration") + _bonus("rage_duration")


## Abklingzeit mit der Karte RAGE Cooldown (nie unter cooldown_min).
func get_cooldown() -> float:
	return maxf(Balance.get_float("rage.cooldown_min"), Balance.get_float("rage.cooldown") - _bonus("rage_cooldown"))


## Kann der Spieler Rage jetzt mit E auslösen? Immer, wenn er nicht läuft oder abklingt.
func can_activate() -> bool:
	return state == State.READY and _health != null and _health.current > 0.0


## Taste E: löst Rage aus, wenn es geht. false = geht gerade nicht (läuft schon, klingt ab).
func activate() -> bool:
	if not can_activate():
		return false
	_start()
	return true


func move_factor() -> float:
	return (Balance.get_float("rage.move_factor") if is_active() else 1.0) * (streak.tempo() if streak != null else 1.0)


## Das Schwert meldet jeden Treffer: "dealt" = tatsächlich abgezogene HP, "attack" = tap, cleave,
## thrust oder counter. Im Rage heilt das einen Teil davon (Lebensraub).
func on_damage_dealt(dealt: float, attack: String) -> void:
	if not is_active() or dealt <= 0.0:
		return
	var amount := minf(dealt * Balance.get_float("rage.lifesteal." + attack) * Settings.healing, _steal_left)
	_steal_left -= amount
	var before := _health.current
	_health.heal(amount)
	healed += _health.current - before


## Karte "Blood Frenzy": Kills im Rage verlängern ihn.
func _on_kill() -> void:
	if not is_active():
		return
	var extra := minf(_bonus("blood_frenzy"), Balance.get_float("transforms.blood_frenzy.max_extra") - extended)
	if extra > 0.0:
		extended += extra
		time_left += extra


## Gelungene Parade: Abklingen wird kürzer (Grund zum Parieren, auch wenn Rage noch nicht bereit ist).
func on_parried() -> void:
	if state == State.COOLDOWN:
		time_left = maxf(0.0, time_left - Balance.get_float("rage.parry_cooldown_cut"))


## Name der Rage-Taste aus der Tastenbelegung (für Hinweise), z. B. "E".
static func key_name() -> String:
	for event in InputMap.action_get_events("rage"):
		if event is InputEventKey:
			return OS.get_keycode_string((event as InputEventKey).physical_keycode)
	return "?"


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("rage") and activate():
		get_viewport().set_input_as_handled()


func _bonus(id: String) -> float:
	return upgrades.bonus(id) if upgrades != null else 0.0


func _start() -> void:
	state = State.ACTIVE
	time_left = get_duration()
	activations += 1
	healed = 0.0
	extended = 0.0
	var before := _health.current
	_health.heal(Balance.get_float("rage.burst_heal"))
	healed += _health.current - before
	if _cooldowns != null:
		_cooldowns.finish("rmb") # Rechtsklick sofort bereit
	if _enemies != null and _player != null:
		var center := Vector2(_player.global_position.x, _player.global_position.z)
		_enemies.roar(center, Balance.get_float("rage.roar_radius"), Balance.get_float("rage.roar_push"), Balance.get_float("rage.roar_stun"))
	started.emit()


func _physics_process(delta: float) -> void:
	var most := _health.maximum * Balance.get_float("rage.lifesteal_max") * Settings.healing if _health != null else 0.0
	_steal_left = minf(most, _steal_left + most * delta)
	match state:
		State.ACTIVE:
			time_left -= delta
			if time_left <= 0.0:
				state = State.COOLDOWN
				time_left = get_cooldown()
				ended.emit()
		State.COOLDOWN:
			time_left -= delta
			if time_left <= 0.0:
				state = State.READY
				time_left = 0.0
