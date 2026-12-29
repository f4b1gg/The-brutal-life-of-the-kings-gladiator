class_name Cooldowns
extends Node
## Abklingzeiten (Fabi 2026-12-09, vierte Runde, ersetzt die Ausdauer): Rechtsklick (Slot "rmb") und Ulti (Slot "ult",
## Taste Q) haben je eine Abklingzeit, seit 2026-12-28 auch der Tornado (Slot "tornado", Taste F) und seit
## 2026-12-29 der besondere Angriff (Slot "special", Taste R). Der Linksklick hat keine, ihn bremst nur seine eigene Dauer
## (Schwung, fliegende Waffe). Die Waffe startet die Zeit mit start() und rechnet ihre Karten selbst ein.
## Wie schnell die Zeit abläuft (rate()), ändern der Fluch "Erschöpfung" der Magier (langsamer), das
## Geschenk "Wein" des Publikums und der Rage (schneller). Die Karte "Cooldown Reduction" kürzt alle
## Abklingzeiten (scaled()). Ein neuer Run macht alles sofort bereit, auch die Ulti.

const SLOTS: Array[String] = ["rmb", "ult", "tornado", "special"]

## Flüche, Gunst, Rage und Karten (setzt player.gd), null = keine.
var curses: Curses
var favor: Favor
var rage: Rage
var upgrades: Upgrades

var _left := {}
var _total := {}


func _ready() -> void:
	reset()


func reset() -> void:
	for slot in SLOTS:
		_left[slot] = 0.0
		_total[slot] = 1.0


func _physics_process(delta: float) -> void:
	var step := delta * rate()
	for slot in SLOTS:
		_left[slot] = maxf(0.0, float(_left[slot]) - step)


## So schnell läuft die Abklingzeit ab (1 = normal, 2 = doppelt so schnell).
func rate() -> float:
	var factor := 1.0
	if curses != null:
		factor *= curses.cooldown_rate()
	if favor != null:
		factor *= favor.cooldown_rate()
	if rage != null:
		factor *= rage.cooldown_rate()
	return factor


## Abklingzeit mit der Karte "Cooldown Reduction" (gilt für Rechtsklick und Ulti).
func scaled(seconds: float) -> float:
	var cut := upgrades.bonus("cooldown") if upgrades != null else 0.0
	return maxf(0.0, seconds * (1.0 - cut))


func is_ready(slot: String) -> bool:
	return float(_left[slot]) <= 0.0


## Startet die Abklingzeit (0 = sofort wieder bereit).
func start(slot: String, seconds: float) -> void:
	_left[slot] = maxf(0.0, seconds)
	_total[slot] = maxf(seconds, 0.001)


func time_left(slot: String) -> float:
	return float(_left[slot])


## Wie viel der Abklingzeit noch fehlt: 1 = gerade gestartet, 0 = bereit.
func fraction(slot: String) -> float:
	return clampf(float(_left[slot]) / float(_total[slot]), 0.0, 1.0)


## Verkürzt eine laufende Abklingzeit um "seconds".
func reduce(slot: String, seconds: float) -> void:
	_left[slot] = maxf(0.0, float(_left[slot]) - seconds)


## Schlag abgewehrt. Karte "Retribution" (Vergeltung): Der Rechtsklick ist schneller wieder bereit.
## Zählt pro abgewehrtem Schlag, eine Salve aus zwei Schlägen also doppelt.
func on_parried() -> void:
	if upgrades != null:
		reduce("rmb", upgrades.bonus("retribution"))


## Sofort wieder bereit (Rage-Ausbruch).
func finish(slot: String) -> void:
	_left[slot] = 0.0
