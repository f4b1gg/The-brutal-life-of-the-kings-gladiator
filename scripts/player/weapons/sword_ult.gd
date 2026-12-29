class_name SwordUlt
extends RefCounted
## Tausend Schnitte (Fabi 2026-12-29: "Guck mal, dass du das Schwert und das Schild auch so unique Sachen
## gibst"): die Ulti des Zweihandschwerts (Taste Q), ersetzt den Klingensturm. Gehört zum Waffen-Knoten
## (scripts/player/sword.gd), der Abklingzeit und Eingabe erledigt.
##   DRAW  draw_time Sekunden: Er holt weit aus.
##   CUTS  cut_time Sekunden (Karte "Thousand Cuts Duration" +): Alle tick Sekunden erscheint ein Schnitt
##         quer durch die Menge, immer durch den, der bisher am seltensten getroffen wurde (Umkreis radius).
##         So steht am Ende die ganze Arena um ihn herum voller Schnitte. Laufen geht normal.
##   HUSH  final_delay Sekunden Stille: Er hält das Schwert still, die Schnitte leuchten nach.
##   END   Alle Schnitte öffnen sich auf einmal: final_damage für alle im Umkreis.
## Die ganze Zeit ist der Gladiator unverwundbar. Karte "Thousand Cuts Damage" gilt für alles.
## Verwandlungs-Karte Vortex (sword_vortex): Während der Schnitte zieht es Gegner im Umkreis heran.
## Werte in balance.json unter sword.ult und transforms.sword_vortex.

enum Phase { NONE, DRAW, CUTS, HUSH, END }

const FLURRY := 0.3 # so lang ist ein sichtbarer Doppelhieb der Klinge in der Hand

var phase := Phase.NONE
## Für Tests: Schnitte, ihre Treffer und die Treffer am Ende (Summen seit dem Start).
var cuts := 0
var cut_hits := 0
var final_hits := 0

var _sword: Sword
var _left := 0.0
var _tick_left := 0.0
var _flurry_left := 0.0
var _struck := {} # id -> wie oft getroffen
var _lines: Array[Array] = [] # [von, bis] der letzten Schnitte, sie öffnen sich am Ende noch einmal


func _init(sword: Sword) -> void:
	_sword = sword


func reset() -> void:
	phase = Phase.NONE
	_lines.clear()


## Geht immer (auch ohne Gegner in der Nähe).
func can_ult() -> bool:
	return true


func start_ult() -> void:
	phase = Phase.DRAW
	_left = _v("draw_time")
	_struck.clear()
	_lines.clear()
	_sword.set_ult_invulnerable(true)
	_sword._play_stretched("ult_draw", _left)


## Dauer der Schnitte mit der Karte "Thousand Cuts Duration".
func cut_time() -> float:
	return _v("cut_time") + _sword._card("sword_ult_duration")


## true = die Ulti läuft noch.
func update_ult(delta: float) -> bool:
	_left -= delta
	match phase:
		Phase.DRAW:
			if _left <= 0.0:
				phase = Phase.CUTS
				_left = cut_time()
				_tick_left = 0.0
				_flurry_left = 0.0
			return true
		Phase.CUTS:
			if _sword._has("sword_vortex"):
				var reach := Balance.get_float("player.body_radius") + _sword._enemies.get_radius() + Balance.get_float("steering.contact_gap")
				_sword._enemies.pull(_sword._player_flat(), _sword._transform("sword_vortex.radius"), _sword._transform("sword_vortex.pull_speed") * delta, reach)
			_flurry_left -= delta
			if _flurry_left <= 0.0:
				_flurry_left += FLURRY
				_sword._play_stretched("ult_flurry", FLURRY, 0.0)
				_sword.acted.emit("flurry")
			_tick_left -= delta
			while _tick_left <= 0.0:
				_tick_left += _v("tick")
				_cut()
			if _left <= 0.0:
				phase = Phase.HUSH
				_left = _v("final_delay")
				_sword._play_stretched("ult_hush", _left, 0.06)
				_sword.acted.emit("hush")
			return true
		Phase.HUSH:
			if _left <= 0.0:
				_open()
				phase = Phase.END
				_left = _v("recover_time")
			return true
		Phase.END:
			if _left > 0.0:
				return true
			phase = Phase.NONE
			_sword.set_ult_invulnerable(false)
			_sword.protect(0.25)
	return false


## Ein Schnitt durch die Luft, quer durch einen Gegner. Ist keiner da, geht er ins Leere.
func _cut() -> void:
	cuts += 1
	var enemies := _sword._enemies
	var center := _sword._player_flat()
	var victim := _sword.pick_victim(center, _v("radius"), _struck)
	var spot := enemies.get_positions()[victim] if victim >= 0 else center + Vector2.from_angle(randf() * TAU) * randf_range(2.0, _v("radius"))
	var half := Vector2.from_angle(randf() * TAU) * _v("cut_length") * 0.5
	var from := spot - half
	var to := spot + half
	var height := randf_range(0.8, 1.7)
	var tilt := randf_range(-0.9, 0.9)
	var a := Vector3(from.x, maxf(0.15, height - tilt), from.y)
	var b := Vector3(to.x, maxf(0.15, height + tilt), to.y)
	_lines.append([a, b])
	if _lines.size() > 26:
		_lines.pop_front()
	_sword.cut.emit(a, b, 1.0)
	cut_hits += _sword.strike(enemies.find_near_segment(from, to, _v("cut_width")), _damage(_v("cut_damage")), _v("cut_push"), 0.25, "sword_ult", spot)


## Alles geht auf einmal auf.
func _open() -> void:
	_sword._play_stretched("ult_open", maxf(0.3, _v("recover_time") + 0.12), 0.0)
	_sword.acted.emit("cuts_open")
	for line in _lines:
		_sword.cut.emit(line[0], line[1], 2.2)
	_lines.clear()
	var center := _sword._player_flat()
	final_hits += _sword.strike_circle(center, _v("radius"), _damage(_v("final_damage")), _v("final_push"), 0.4, "sword_ult", center)


## Schaden mit Geschenk, Rage und der Karte "Thousand Cuts Damage".
func _damage(base: float) -> float:
	return _sword._damage(base) * (1.0 + _sword._card("sword_ult_damage"))


func _v(key: String) -> float:
	return Balance.get_float("sword.ult." + key)
