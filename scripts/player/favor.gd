class_name Favor
extends Node
## Gunst des Publikums als Pflicht-Leiste (Fabi 2026-12-03, KONZEPT §12 #17, Experiment).
## Grund: Wegrennen und Ausdauer aufladen soll sich nicht lohnen. Ein Gladiator muss unterhalten.
##
## So läuft sie:
##  - Startet jeden Run bei 60 und sinkt ständig (2 pro Sekunde), solange Gegner leben.
##    Die ersten 5 s eines Runs und jeder neuen Welle sinkt sie nicht (Schonzeit, start_grace).
##  - Treffer füllen sie (pro getroffenem Gegner), Kills mehr, Paraden auch.
##  - Über 100 (Überladung bis 120) steigt sie nur halb so schnell. Wer 120 erreicht, fällt zurück
##    auf 60 (after_gift), und das Publikum wirft ein Geschenk (Wein, Fleisch oder Trauben) in die Arena
##    (scripts/pickups/crowd_gifts.gd). Es wirkt 12 s ab dem Aufheben (receive).
##  - Mit jeder Welle verlangt das Publikum mehr (demand_by_wave): Alles füllt die Leiste etwas weniger.
##  - Bei 0 drückt der König den Knopf: Das Implantat schockt den Gladiator, der Run ist vorbei
##    (Story: docs/STORY.md, "Der Loop").
## Das Schwert fragt damage_factor() und parry_window_factor(), die Abklingzeiten cooldown_rate().
## Karte "Crowd Favorite" (Liebling der Massen, upgrades): Treffer, Kills und Paraden füllen mehr.
## F3 (Debug, Aktion debug_gift) wirft sofort ein Geschenk.
## Zahlen in balance.json unter "favor" und "gifts".

enum Gift { NONE = -1, WINE, MEAT, GRAPES }
const GIFT_KEYS: Array[String] = ["wine", "meat", "grapes"]

## Die Gunst ist auf 0 gefallen: Der König schockt den Gladiator.
signal emptied
## Volle Überladung erreicht: Jubel, das Publikum wirft dieses Geschenk (wirkt erst nach dem Aufheben).
signal rewarded(gift: int)

## Für Tests: false = die Leiste tut nichts (sinkt nicht, füllt sich nicht, kein Schock).
var enabled := true
## Für Tests: nächstes Geschenk fest statt zufällig (-1 = zufällig).
var forced_gift := -1
var value := 0.0
## Aktives (aufgehobenes) Geschenk und seine Restzeit.
var gift := Gift.NONE
var gift_left := 0.0
## Für Tests und Anzeigen: so viele Geschenke flogen in diesem Run, Zeit seit dem letzten Wurf.
var rewards := 0
var since_reward := 1000.0

## Level-up-Karten (setzt player.gd), null = keine.
var upgrades: Upgrades

var _enemies: EnemyManager
var _grace_left := 0.0 # Schonzeit: so lange sinkt die Leiste noch nicht
var _emptied := false


func _ready() -> void:
	value = Balance.get_float("favor.start")
	_grace_left = Balance.get_float("favor.grace_time")


func setup(enemies: EnemyManager, sword: Sword) -> void:
	_enemies = enemies
	enemies.enemies_hit.connect(func(count: int) -> void: add(count * Balance.get_float("favor.gain_hit")))
	enemies.enemy_killed.connect(func(_type: int, _pos: Vector3) -> void: add(Balance.get_float("favor.gain_kill")))
	sword.parried.connect(func() -> void: add(Balance.get_float("favor.gain_parry")))


## Neuer Run: Startwert, kein Geschenk, Schonzeit beginnt.
func reset() -> void:
	value = Balance.get_float("favor.start")
	gift = Gift.NONE
	gift_left = 0.0
	rewards = 0
	since_reward = 1000.0
	_grace_left = Balance.get_float("favor.grace_time")
	_emptied = false


## Neue Welle: wieder ein paar Sekunden Schonzeit (KONZEPT §12 #17).
func start_grace() -> void:
	_grace_left = Balance.get_float("favor.grace_time")


## Füllt die Leiste (mit der Karte "Crowd Favorite" mehr). Über 100 (Überladung) wirkt nur ein Teil davon.
func add(amount: float) -> void:
	if not enabled or _emptied or amount <= 0.0:
		return
	if upgrades != null:
		amount *= 1.0 + upgrades.bonus("crowd_favorite")
	amount /= demand()
	var full := Balance.get_float("favor.full")
	var factor := Balance.get_float("favor.overcharge_gain_factor")
	if value >= full:
		value += amount * factor
	else:
		value += amount
		if value > full:
			value = full + (value - full) * factor
	if value >= Balance.get_float("favor.max"):
		_reward()


## So anspruchsvoll ist das Publikum gerade: Mit jeder Welle braucht es mehr Blut für denselben Jubel.
func demand() -> float:
	if Settings.mode == "endless":
		# Jedes Geschenk verwöhnt sie ein bisschen mehr (sonst kam im dritten Playtest alle 9 Sekunden eins).
		return Settings.endless_demand * pow(Balance.get_float("endless.gift_growth"), rewards)
	var steps := Balance.get_array("favor.demand_by_wave")
	return maxf(0.1, float(steps[clampi(Settings.run_wave - 1, 0, steps.size() - 1)]))


## Sinkt die Leiste gerade? (Schonzeit vorbei und es leben Gegner.)
func is_draining() -> bool:
	return enabled and not _emptied and _grace_left <= 0.0 and _enemies != null and _enemies.get_count() > 0


func is_warning() -> bool:
	return value < Balance.get_float("favor.warning_below")


func damage_factor() -> float:
	return Balance.get_float("gifts.meat.damage_factor") if gift == Gift.MEAT else 1.0


func cooldown_rate() -> float:
	return Balance.get_float("gifts.wine.cooldown_rate") if gift == Gift.WINE else 1.0


func parry_window_factor() -> float:
	return Balance.get_float("gifts.grapes.parry_window_factor") if gift == Gift.GRAPES else 1.0


## Geschenk aufgehoben (ruft CrowdGifts): Ab jetzt wirkt es. Ein neues ersetzt das alte.
func receive(kind: int) -> void:
	gift = kind as Gift
	gift_left = Balance.get_float("gifts.duration")


func _reward() -> void:
	value = Balance.get_float("favor.after_gift")
	_throw_gift()


func _throw_gift() -> void:
	rewards += 1
	since_reward = 0.0
	rewarded.emit(forced_gift if forced_gift >= 0 else randi_range(0, GIFT_KEYS.size() - 1))


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("debug_gift") and enabled:
		_throw_gift()
		get_viewport().set_input_as_handled()


func _physics_process(delta: float) -> void:
	_grace_left = maxf(0.0, _grace_left - delta)
	since_reward += delta
	if gift != Gift.NONE:
		gift_left -= delta
		if gift_left <= 0.0:
			gift = Gift.NONE
			gift_left = 0.0
	if not is_draining():
		return
	value -= Balance.get_float("favor.drain_per_second") * delta
	if value <= 0.0:
		value = 0.0
		_emptied = true
		emptied.emit()
