class_name Sword
extends Node3D
## Zweihandschwert mit sichtbaren Händen (KONZEPT §3, Meilenstein M2).
##   LMB kurz   = Tap-Schlag: Einzelziel, kostet nie Ausdauer (Kettenmesser: Schnellwurf, KnifeMoves.hit_tap)
##   LMB halten = Cleave: ab 0,6 s aufgeladen, voll nach 1,2 s, trifft alle im Bogen vorne, kostet Ausdauer
##   RMB        = Stoß-Dash: halten lädt auf (Schwert zurückziehen), Loslassen = Stich nach vorne,
##                die Wucht reißt den Gladiator mit. Je länger geladen, desto weiter und stärker.
##                Tippen geht immer (kurz und schwach, gleiche Ausdauer). Hält am ersten Gegner an
##                und trifft nur ihn. Keine Unverwundbarkeit (Parade statt Ausweichen, ENTSCHEIDUNGEN).
## Keine Abklingzeiten (Fabi 2026-12-02): Alles hängt nur an der Ausdauer. Solange sie reicht,
## darf man spammen, z. B. 2–3 Stöße hintereinander, um an einen Magier zu kommen.
##   Leertaste  = Parade (M3): 0,25 s Parierfenster für den 180°-Bogen vorne. Jeder Schlag von vorne
##                in diesem Fenster wird pariert (Horden-Regel), der Angreifer ist betäubt. Danach
##                0,8 s Konterfenster: LMB = Konter auf den nächsten Betäubten vorne: ein Stich mit
##                kurzem Ausfallschritt, währenddessen ist der Gladiator unverwundbar (Fabi 2026-12-03).
##                Nichts pariert = Fehlparade: 0,4 s kein Angriff, halbes Lauftempo. Kostet nichts.
##                Die Gegner fragen per try_parry() und is_invulnerable() nach.
## Schaden: Werte aus balance.json mal Geschenk "Fleischkeule" mal Rage-Stärke (_damage()).
## Rage (scripts/player/rage.gd): schneller schlagen, schneller laden, jeder Treffer meldet den
## verursachten Schaden an die Rage (Lebensraub).
## Level-up-Karten (M5, Player.upgrades): "Tap Speed" (tap_speed()), "Cleave Radius", "Cleave Damage".
## Die Bewegungen sind Keyframe-Animationen im AnimationPlayer (KONZEPT §9). Die Spielwerte
## (Schaden, Zeiten) kommen aus balance.json, die Animationen werden auf diese Zeiten gestreckt.
## Ruhehaltung: beidhändig auf der rechten Schulter, die Spitze ragt oben rechts aus dem Bild.
##
## Waffenwahl (Fabi 2026-12-08, KONZEPT §12 #24): Dieser Knoten ist die Waffe in der Hand, egal welche.
## equip("schwert" / "schild" / "kette") tauscht Modell, Hände, Animationen (Präfix shield_/knife_) und
## die Abschnitte in balance.json (WEAPONS). Parade, Konter, Ausdauer, Buffer und Zustände sind für alle
## gleich. Was nur Schild oder Kettenmesser können (Wurf, Ansturm, Kettenzug, fliegende Waffe), steht in
## scripts/player/weapons/shield_moves.gd und knife_moves.gd. Fliegt die Waffe gerade (is_weapon_away()),
## gehen weder Angriff noch Parade.
##
## Verwandlungs-Karten (Fabi 2026-12-09, Werte unter transforms in balance.json):
##   Leap Strike     = voller Cleave wird zum Sprung zum Fadenkreuz mit Schockwelle (_start_leap)
##   Piercing Thrust = der Stoß hält nicht am ersten Gegner an, trifft jeden auf der Bahn (_pierce_hits)
## Betäubt (Player.is_stunned(), Speer-Treffer): keine neuen Angriffe, keine Parade, Aufladen bricht ab.
## Jeden Takt setzt der Knoten EnemyManager.kill_threshold (nur Kettenmesser: voller Kettenzug).

enum State { READY, CHARGING, SWINGING, THRUST_CHARGING, THRUSTING, PARRYING, PARRY_RECOVER }

## Eine Parade hat geklappt (für später: Frustration +5 %, Gunst +5, KONZEPT §3).
signal parried

const ANIMATION_BLEND := 0.05

## Pro Waffe: Abschnitte in balance.json (tap = LMB kurz, charge = LMB halten, rmb = RMB), Modell-Knoten
## unter Pivot, glühendes Teil, Präfix der Animationen, Namen für den Lebensraub (rage.lifesteal) und
## die Level-up-Karten, die Tap, Laden und RMB verändern ("" = keine), Hand-Positionen am Griff.
const WEAPONS := {
	"schwert": {
		"tap": "sword.tap", "charge": "sword.cleave", "rmb": "sword.thrust",
		"model": "Sword", "glow": "Sword/Blade", "prefix": "", "tap_attack": "tap",
		"tap_speed_card": "tap_speed", "tap_damage_card": "tap_damage", "charge_speed_card": "cleave_charge",
		"charge_cost_card": "cleave_stamina", "rmb_cost_card": "thrust_stamina", "rmb_charge_card": "thrust_charge",
		"right_hand": Vector3(0.0, 0.07, 0.0), "left_hand": Vector3(0.0, -0.08, 0.0),
	},
	"schild": {
		"tap": "shield.bash", "charge": "shield.throw", "rmb": "shield.charge",
		"model": "Shield", "glow": "Shield/Boss", "prefix": "shield_", "tap_attack": "shield_bash",
		"tap_speed_card": "", "tap_damage_card": "shield_bash_damage", "charge_speed_card": "shield_throw_charge",
		"charge_cost_card": "shield_throw_stamina", "rmb_cost_card": "shield_charge_stamina", "rmb_charge_card": "shield_charge_charge",
		"right_hand": Vector3(0.13, -0.02, 0.05), "left_hand": Vector3(-0.13, -0.02, 0.05),
	},
	"kette": {
		"tap": "knife.tap", "charge": "knife.throw", "rmb": "knife.pull",
		"model": "Knife", "glow": "Knife/Blade", "prefix": "knife_", "tap_attack": "knife_tap",
		"tap_speed_card": "knife_tap_speed", "tap_damage_card": "knife_tap_damage", "charge_speed_card": "knife_throw_charge",
		"charge_cost_card": "", "rmb_cost_card": "chain_stamina", "rmb_charge_card": "chain_charge",
		"right_hand": Vector3(0.0, -0.02, 0.0), "left_hand": Vector3(-0.3, -0.1, 0.12),
		# Die linke Hand hält die Kette unten links im Bild und schwingt nicht mit dem Messer mit
		# (Position im Viewmodel, nicht unter Pivot).
		"left_hand_view": Vector3(-0.3, -0.4, -0.48),
	},
}

@onready var _animation: AnimationPlayer = $AnimationPlayer
@onready var _right_hand: Node3D = $Pivot/RightHand
@onready var _left_hand: Node3D = $Pivot/LeftHand
@onready var _right_arm: Node3D = $RightArm
@onready var _left_arm: Node3D = $LeftArm
@onready var _right_shoulder: Node3D = $RightShoulder
@onready var _left_shoulder: Node3D = $LeftShoulder

var _state := State.READY
## Waffe in der Hand ("schwert", "schild", "kette"), siehe equip().
var weapon := "schwert"
var _w: Dictionary = WEAPONS["schwert"]
var _moves: RefCounted # ShieldMoves oder KnifeMoves, beim Schwert null
var _player: Player
var _rig: CameraRig
var _enemies: EnemyManager
var _stamina: Stamina

var _hold_time := 0.0
var _hold_real := 0.0 # echte Haltezeit, ohne Rage und Lade-Karte (für den Tap-Schutz)
var _charge_shown := false
var _swing_time := 0.0
var _swing_duration := 0.0
var _hit_time := 0.0
var _pending_hit := Callable()
var _buffered_tap := false
var _buffered_thrust := false
var _thrust_damage := 0.0
var _thrust_direction := Vector2.ZERO
var _thrust_landed := false
var _thrust_recover := 0.0
var _buffered_parry := false
var _away_click := "" # "attack" oder "thrust": Klick, während Schild oder Messer noch fliegt
var _away_click_ms := 0
var _parry_left := 0.0 # Restzeit des Parierfensters
var _counter_left := 0.0 # Restzeit des Konterfensters
var _parry_recover_left := 0.0 # Restzeit der Fehlparade
var _last_hitstop_ms := -100000
var _countering := false # läuft gerade ein Konter (unverwundbar)?
## Für Tests: erfolgreiche Paraden und ausgeführte Konter seit dem Start.
var parries := 0
var counters := 0
## Für Tests: Sprungschläge und Treffer des durchbohrenden Stoßes (Verwandlungs-Karten).
var leaps := 0
var leap_hits := 0
var pierce_hits := 0
var _thrust_hit := {} # ids, die der durchbohrende Stoß schon getroffen hat
var _ring: MeshInstance3D # Schockwelle des Sprungschlags (Ring am Boden)
var _ring_left := 0.0
var _ring_radius := 0.0
var _blade_material: StandardMaterial3D
var _glow_max: float


func _ready() -> void:
	# Erst nach dem AnimationPlayer rechnen, damit die Unterarme in jedem Bild genau an den Händen hängen.
	process_priority = 10
	_glow_max = Balance.get_float("look.blade_glow_max_energy")
	_show_model()
	_animation.play("rest")
	_apply_viewmodel_fov()
	Settings.changed.connect(_apply_viewmodel_fov)


func setup(player: Player, rig: CameraRig, enemies: EnemyManager, stamina: Stamina) -> void:
	_player = player
	_rig = rig
	_enemies = enemies
	_stamina = stamina


## Waffe wechseln (vor dem Run, Waffenwahl). Setzt alles zurück wie ein neuer Run.
func equip(id: String) -> void:
	if not WEAPONS.has(id):
		push_error("Unbekannte Waffe: " + id)
		return
	if id == weapon and (_moves != null or id == "schwert"):
		reset() # gleiche Waffe nochmal (neuer Run): nur zurücksetzen
		return
	if _moves != null:
		_moves.call("dispose")
	weapon = id
	_w = WEAPONS[id]
	_moves = null
	match id:
		"schild":
			_moves = ShieldMoves.new(self)
		"kette":
			_moves = KnifeMoves.new(self)
	_show_model()
	reset()


## Fliegt die Waffe gerade (Schildwurf, Messerwurf)? Dann geht weder Angriff noch Parade.
func is_weapon_away() -> bool:
	return _moves != null and bool(_moves.call("is_away"))


## Ladezeiten für LMB halten (die Anzeige am Fadenkreuz fragt das).
func charge_min_hold() -> float:
	return _chg("min_hold")


func charge_full_hold() -> float:
	return _chg("full_hold")


## Für Tests und Anzeigen: Zustand der Spezial-Bewegungen von Schild und Kettenmesser.
func get_moves() -> RefCounted:
	return _moves


## Neuer Run: alles zurücksetzen.
func reset() -> void:
	_state = State.READY
	_hold_time = 0.0
	_charge_shown = false
	_pending_hit = Callable()
	_buffered_tap = false
	_buffered_thrust = false
	_buffered_parry = false
	_away_click = ""
	_parry_left = 0.0
	_counter_left = 0.0
	_parry_recover_left = 0.0
	_countering = false
	Engine.time_scale = 1.0
	_thrust_hit.clear()
	if _ring != null:
		_ring.visible = false
	if _moves != null:
		_moves.call("reset")
	_show_model()
	_set_glow(0.0)
	_animation.play(_anim("rest"))


func get_state() -> State:
	return _state


## Wie lange LMB schon gehalten wird, oder -1, solange keine Lade-Anzeige gezeigt wird
## (kein Aufladen, oder erst so kurz gehalten, dass es noch ein Tap werden soll).
func get_charge_time() -> float:
	return _hold_time if _state == State.CHARGING and _charge_shown else -1.0


## Ladestand des Stoßes 0..1 (1 = voll), oder -1, solange keine Lade-Anzeige gezeigt wird.
func get_thrust_charge() -> float:
	return _thrust_level() if _state == State.THRUST_CHARGING and _charge_shown else -1.0


## Restzeit des Konterfensters (0 = kein Konter möglich).
func get_counter_time() -> float:
	return _counter_left


## Während des Konters trifft den Gladiator nichts (die Gegner fragen das beim Zuschlagen).
func is_invulnerable() -> bool:
	return _countering


## Laufgeschwindigkeit als Anteil. Der Spieler fragt das jeden Takt ab.
## Fehlparade: halbes Tempo. Aufladen: sword.charge_move_factor (seit Fabi 2026-12-08 wieder 1,0 =
## volles Tempo; das Stillstehen vom 2026-12-03 hat das Spielgefühl gestört).
func get_move_factor() -> float:
	if _state == State.PARRY_RECOVER:
		return Balance.get_float("parry.fail_move_factor")
	if is_charge_rooted():
		return Balance.get_float("sword.charge_move_factor")
	return 1.0


## Bremst das Aufladen gerade? Nur wenn charge_move_factor unter 1 liegt, die Lade-Anzeige läuft
## und (beim Cleave) die Ausdauer reicht. Sonst wäre langes Halten ohne Ausdauer eine Falle.
func is_charge_rooted() -> bool:
	if not _charge_shown or Balance.get_float("sword.charge_move_factor") >= 1.0:
		return false
	return _state == State.THRUST_CHARGING or (_state == State.CHARGING and can_afford_cleave())


## Fragen die Gegner beim Zuschlagen: Wird dieser Schlag pariert? "from" = Position des Angreifers.
## Ja, solange das Parierfenster offen ist und er im Bogen vor dem Spieler steht (180°, breiter als
## das Sichtfeld). Im Fenster klappt das für jeden Schlag von vorne, auch mehrere gleichzeitig.
func try_parry(from: Vector2) -> bool:
	if not is_parry_open(from):
		return false
	parries += 1
	_counter_left = Balance.get_float("parry.counter_window")
	if _state == State.PARRYING:
		# Sofort bereit für den Konter. Das Parierfenster läuft weiter (Horden-Regel).
		_state = State.READY
		_animation.play(_anim("rest"), 0.15)
		_animation.speed_scale = 1.0
	_hitstop()
	parried.emit()
	return true


## Ist das Parierfenster gerade offen für einen Angriff von "from"? Fragt nur, pariert nicht
## (der Speer-Ansturm will wissen, ob ein knapper Vorbeilauf noch pariert wird).
func is_parry_open(from: Vector2) -> bool:
	if _parry_left <= 0.0:
		return false
	var offset := from - _player_flat()
	var half_arc := deg_to_rad(Balance.get_float("parry.arc_deg")) * 0.5
	return offset.length_squared() <= 0.0001 or absf(_forward_flat().angle_to(offset)) <= half_arc


## Reicht die Ausdauer für LMB halten (Cleave, Schildwurf, Messerwurf) bzw. für RMB?
func can_afford_cleave() -> bool:
	return _stamina.has(cleave_cost())


func can_afford_thrust() -> bool:
	return _stamina.has(thrust_cost())


## Ausdauer-Kosten mit den Level-up-Karten "... Stamina Cost" (zieht feste Punkte ab).
## Gilt für die Waffe in der Hand (Name aus der Schwert-Zeit: cleave = LMB halten, thrust = RMB).
func cleave_cost() -> float:
	return maxf(0.0, _chg("stamina_cost") - _card(_w["charge_cost_card"]))


func thrust_cost() -> float:
	return maxf(0.0, _rmb("stamina_cost") - _card(_w["rmb_cost_card"]))


func _physics_process(delta: float) -> void:
	if _player == null:
		return
	_parry_left = maxf(0.0, _parry_left - delta)
	_counter_left = maxf(0.0, _counter_left - delta)
	if _moves != null:
		_moves.call("physics", delta) # fliegender Schild bzw. fliegendes Messer
	# HP-Leisten: Wer stirbt mit einem voll aufgeladenen RMB? (nur Kettenmesser, Fabi 2026-12-09)
	_enemies.kill_threshold = rmb_kill_damage()
	# Betäubt (Speer-Ansturm getroffen): kein neuer Angriff, keine Parade, Aufladen bricht ab.
	# Was schon läuft (Schlag, Dash), läuft zu Ende.
	var stunned := _player.is_stunned()
	if stunned and (_state == State.CHARGING or _state == State.THRUST_CHARGING):
		_cancel_charge()
	if Input.is_action_just_pressed("parry") and not stunned:
		_request_parry()
	match _state:
		State.READY:
			if stunned:
				pass
			elif is_weapon_away():
				# Schild oder Messer fliegt noch: erst fangen. Den Klick merken (away_click_buffer).
				if Input.is_action_just_pressed("thrust"):
					_remember_away_click("thrust")
				elif Input.is_action_just_pressed("attack"):
					_remember_away_click("attack")
			elif Input.is_action_just_pressed("thrust"):
				_try_start_thrust()
			elif Input.is_action_just_pressed("attack"):
				if not (_counter_left > 0.0 and _try_counter()):
					_start_charging()
		State.CHARGING:
			_update_charging(delta)
		State.SWINGING:
			_update_swinging(delta)
		State.THRUST_CHARGING:
			_update_thrust_charging(delta)
		State.THRUSTING:
			_update_thrusting(delta)
		State.PARRYING:
			if _parry_left <= 0.0:
				_fail_parry()
		State.PARRY_RECOVER:
			_parry_recover_left -= delta
			if _parry_recover_left <= 0.0:
				_state = State.READY


func _process(delta: float) -> void:
	_update_ring(delta)
	if _w.has("left_hand_view"):
		_left_hand.global_position = to_global(_w["left_hand_view"])
		_place_chain()
	_place_arm(_right_arm, _right_shoulder.position, to_local(_right_hand.global_position))
	_place_arm(_left_arm, _left_shoulder.position, to_local(_left_hand.global_position))


# --- Tap und Cleave ---

func _start_charging() -> void:
	_state = State.CHARGING
	_hold_time = 0.0
	_hold_real = 0.0
	_charge_shown = false


func _update_charging(delta: float) -> void:
	# RMB während des Aufladens: Cleave abbrechen, Stoß aufladen.
	if Input.is_action_just_pressed("thrust") and _try_start_thrust():
		return
	if not Input.is_action_pressed("attack"):
		_release_charge()
		return
	# Im Rage und mit der Lade-Karte der Waffe (z. B. "Cleave Charge Speed") lädt der Angriff schneller.
	_hold_time += delta / _rage().charge_factor() * (1.0 + _card(_w["charge_speed_card"]))
	_hold_real += delta
	# Ohne Ausdauer für den Cleave lädt nichts auf (Fabi 2026-12-05). Sonst könnte man ohne Ausdauer
	# im Laufen vorladen und stünde voll geladen da, sobald sie reicht. Der Ring erscheint (rot), die
	# Ladung bleibt am Anfang stehen. Reicht die Ausdauer, beginnt das Laden erst dann, im Stand.
	if not can_afford_cleave():
		_hold_time = minf(_hold_time, _chg("show_charge_after"))
	if not _charge_shown and _hold_time >= _chg("show_charge_after"):
		_charge_shown = true
		_animation.play(_anim("charge"), ANIMATION_BLEND)
		_animation.speed_scale = 1.0
	# Die Klinge glüht auf, sobald der Cleave möglich ist. Ohne genug Ausdauer bleibt sie dunkel.
	_set_glow(_charge_level() if can_afford_cleave() and _is_charged_enough() else 0.0)


func _release_charge() -> void:
	_set_glow(0.0)
	_charge_shown = false
	var cost := cleave_cost()
	if _is_charged_enough() and _stamina.try_spend(cost):
		var level := _charge_level()
		if _moves != null:
			_moves.call("release_charge", level) # Schildwurf bzw. Messerwurf
			return
		if _has("sword_leap") and level >= 0.999:
			_start_leap() # Verwandlungs-Karte: voller Cleave wird zum Sprungschlag
			return
		var damage := _damage(lerpf(Balance.get_float("sword.cleave.damage_min"), Balance.get_float("sword.cleave.damage_max"), level))
		damage *= 1.0 + _card("cleave_damage") # Level-up-Karte (bewusst schwächer als Einzelziel)
		var radius := lerpf(Balance.get_float("sword.cleave.radius_min"), Balance.get_float("sword.cleave.radius_max"), level)
		radius += _card("cleave_radius") # Level-up-Karte
		var speed := _rage().attack_speed()
		_start_swing("cleave", Balance.get_float("sword.cleave.duration") / speed, Balance.get_float("sword.cleave.hit_time") / speed, _hit_cleave.bind(damage, radius))
	else:
		# Zu kurz gehalten oder zu wenig Ausdauer: Es wird ein normaler Tap-Schlag (der geht immer).
		_do_tap()


## Lange genug gehalten für den geladenen Angriff? Mit vielen Lade-Karten wird das Laden sehr kurz
## ("eher ein längeres Klicken", Fabi 2026-12-09). Ein Klick kürzer als charge_cards.tap_guard Sekunden
## bleibt trotzdem immer ein Tap, damit Spieler mit Tap-Karten nicht aus Versehen laden.
func _is_charged_enough() -> bool:
	return _hold_time >= _chg("min_hold") and _hold_real >= Balance.get_float("charge_cards.tap_guard")


## 0 = gerade erst aufgeladen (0,6 s), 1 = voll (1,2 s).
func _charge_level() -> float:
	var min_hold := _chg("min_hold")
	var full_hold := _chg("full_hold")
	return clampf((_hold_time - min_hold) / (full_hold - min_hold), 0.0, 1.0)


func _do_tap() -> void:
	var speed := tap_speed()
	_start_swing(_anim("tap"), _tap("interval") / speed, _tap("hit_time") / speed, _hit_tap)


## Tempo des Tap-Schlags als Faktor: Rage und die Level-up-Karte "Tap Speed" bzw. "Knife Speed".
func tap_speed() -> float:
	return _rage().attack_speed() * (1.0 + _card(_w["tap_speed_card"]))


func _start_swing(animation_name: String, duration: float, hit_time: float, on_hit: Callable) -> void:
	_state = State.SWINGING
	_swing_time = 0.0
	_swing_duration = duration
	_hit_time = hit_time
	_pending_hit = on_hit
	_buffered_tap = false
	_buffered_thrust = false
	_buffered_parry = false
	_countering = false
	_play_stretched(animation_name, duration)


func _update_swinging(delta: float) -> void:
	_swing_time += delta
	if _pending_hit.is_valid() and _swing_time >= _hit_time:
		var on_hit := _pending_hit
		_pending_hit = Callable()
		on_hit.call()
		if _buffered_parry:
			_start_parry() # Leertaste kam während des Schlags: gleich nach dem Treffer parieren
			return
	# Klicks während des Schlags merken, damit schnelles Klicken nicht verloren geht.
	# Auch RMB: Cleave → Stoß soll als Kombo gehen (vorher wurde RMB hier verschluckt).
	if Input.is_action_just_pressed("attack"):
		_buffered_tap = true
	if Input.is_action_just_pressed("thrust"):
		_buffered_thrust = true
	if _swing_time < _swing_duration:
		return
	_state = State.READY
	_countering = false
	_run_buffered_input()


## Nach einem Schlag oder Stoß: gemerkte Eingabe ausführen. RMB hat Vorrang.
func _run_buffered_input() -> void:
	var thrust := _buffered_thrust
	var tap := _buffered_tap
	_buffered_thrust = false
	_buffered_tap = false
	if is_weapon_away():
		# Nach dem Wurf ist die Hand leer: Klick merken, bis die Waffe zurück ist.
		if thrust:
			_remember_away_click("thrust")
		elif tap:
			_remember_away_click("attack")
		return
	if thrust and _try_start_thrust():
		if not Input.is_action_pressed("thrust"):
			_release_thrust() # schon losgelassen: getippter Stoß
		return
	if tap and Input.is_action_pressed("attack"):
		_start_charging()
	elif tap:
		_do_tap()


func _hit_tap() -> void:
	if _moves != null and _moves.has_method("hit_tap"):
		_moves.call("hit_tap") # Kettenmesser: Schnellwurf statt Nahkampf-Treffer
		return
	var target := _enemies.find_best_in_front(_player_flat(), _forward_flat(), _tap("reach"), _tap("arc_deg"))
	if target >= 0:
		# Nur beim Tap hält der Frontschild des Schildträgers dagegen (halber Schaden von vorne).
		_enemies.hit(PackedInt32Array([target]), tap_damage(), _tap("knockback"), PackedVector2Array([_player_flat()]), true)
		_rage().on_damage_dealt(_enemies.last_damage_dealt, _w["tap_attack"])


## Schaden eines Tap-Schlags mit Karte "Tap Damage" (Einzelziel-Spielweise: irgendwann ein Schlag pro Kill).
func tap_damage() -> float:
	return _damage(_tap("damage")) * (1.0 + _card(_w["tap_damage_card"]))


func _hit_cleave(damage: float, radius: float) -> void:
	var targets := _enemies.find_in_arc(_player_flat(), _forward_flat(), radius, Balance.get_float("sword.cleave.arc_deg"))
	if not targets.is_empty():
		_enemies.hit(targets, damage, Balance.get_float("sword.cleave.knockback"), PackedVector2Array([_player_flat()]))
		_rage().on_damage_dealt(_enemies.last_damage_dealt, "cleave")


# --- Parade und Konter (Leertaste) ---

## Leertaste gedrückt. Parieren geht fast immer sofort: Aufladen wird abgebrochen, ein laufender
## Schlag nach seinem Treffer. Nicht während des Dashs, nicht während Parade und Fehlparade.
func _request_parry() -> void:
	if is_weapon_away():
		return # ohne Schild bzw. Messer in der Hand keine Parade
	match _state:
		State.READY, State.CHARGING, State.THRUST_CHARGING:
			_start_parry()
		State.SWINGING:
			if _pending_hit.is_valid():
				_buffered_parry = true
			else:
				_start_parry()
		State.THRUSTING:
			if not _player.is_dashing():
				_start_parry()


func _start_parry() -> void:
	_set_glow(0.0)
	_charge_shown = false
	_hold_time = 0.0
	_pending_hit = Callable()
	_buffered_tap = false
	_buffered_thrust = false
	_buffered_parry = false
	_counter_left = 0.0
	_countering = false
	_state = State.PARRYING
	_parry_left = Balance.get_float("parry.window") * _player.favor.parry_window_factor() # Geschenk "Trauben"
	if weapon == "schild":
		_parry_left *= Balance.get_float("shield.parry_window_factor") # Parade mit Schild ist stärker
	_animation.play(_anim("parry"), ANIMATION_BLEND)
	_animation.speed_scale = 1.0


## Nichts pariert: kurze Erholung, kein Angriff, halbes Lauftempo (KONZEPT §3).
func _fail_parry() -> void:
	_state = State.PARRY_RECOVER
	_parry_recover_left = Balance.get_float("parry.fail_recover")
	_animation.play(_anim("rest"), _parry_recover_left) # Waffe sinkt langsam zurück
	_animation.speed_scale = 1.0


## Konter: Stich in den nächsten betäubten Gegner vorne. false = keiner da (dann normaler Schlag).
## Kurzer Ausfallschritt zu ihm hin (höchstens lunge_max, nie in ihn hinein), unverwundbar bis zum Ende.
func _try_counter() -> bool:
	var target := _enemies.find_stunned_in_front(_player_flat(), _forward_flat(), Balance.get_float("sword.counter.reach"), Balance.get_float("sword.counter.arc_deg"))
	if target < 0:
		return false
	_counter_left = 0.0
	counters += 1
	var id := _enemies.get_ids()[target]
	var speed := _rage().attack_speed()
	_start_swing(_anim("counter"), Balance.get_float("sword.counter.duration") / speed, Balance.get_float("sword.counter.hit_time") / speed, _hit_counter.bind(id))
	_countering = true
	var offset := _enemies.get_positions()[target] - _player_flat()
	var contact := Balance.get_float("player.body_radius") + _enemies.get_radius() + Balance.get_float("steering.contact_gap")
	var lunge := clampf(offset.length() - contact, 0.0, Balance.get_float("sword.counter.lunge_max"))
	if lunge > 0.05:
		_player.start_dash(Vector3(offset.x, 0.0, offset.y), lunge, Balance.get_float("sword.counter.lunge_speed"))
	return true


func _hit_counter(id: int) -> void:
	var index := _enemies.index_of_id(id)
	if index >= 0:
		_enemies.hit(PackedInt32Array([index]), _damage(Balance.get_float("sword.counter.damage")), Balance.get_float("sword.counter.knockback"), PackedVector2Array([_player_flat()]))
		_rage().on_damage_dealt(_enemies.last_damage_dealt, "counter")


## Hitstop: Das Spiel friert ganz kurz fast ein (Treffer fühlt sich wuchtig an). Höchstens einmal pro
## hitstop_min_gap, damit eine Horden-Parade nicht fünfmal hintereinander einfriert.
func _hitstop() -> void:
	var now := Time.get_ticks_msec()
	if now - _last_hitstop_ms < int(Balance.get_float("parry.hitstop_min_gap") * 1000.0):
		return
	_last_hitstop_ms = now
	Engine.time_scale = Balance.get_float("parry.hitstop_time_scale")
	# Der Timer läuft in echter Zeit (ignore_time_scale) und auch im Pausenmenü.
	var timer := get_tree().create_timer(Balance.get_float("parry.hitstop"), true, false, true)
	timer.timeout.connect(func() -> void: Engine.time_scale = 1.0)


# --- Stoß-Dash (RMB) ---

## Startet das Aufladen, wenn die Ausdauer reicht.
func _try_start_thrust() -> bool:
	if is_weapon_away() or not can_afford_thrust():
		return false
	_set_glow(0.0)
	_state = State.THRUST_CHARGING
	_hold_time = 0.0
	_charge_shown = false
	return true


func _update_thrust_charging(delta: float) -> void:
	# Lade-Karte auf Höchststufe (oder Blink Chain): Der RMB geht sofort beim Drücken los, wie ein
	# Ausweichen ohne Abklingzeit (Fabi 2026-12-09).
	if not Input.is_action_pressed("thrust") or rmb_full_hold() <= 0.001:
		_release_thrust()
		return
	_hold_time += delta / _rage().charge_factor() # im Rage lädt der Stoß schneller
	if not _charge_shown and _hold_time >= _rmb("show_charge_after"):
		_charge_shown = true
		# Das Zurückziehen ist genau dann fertig, wenn der Stoß voll aufgeladen ist.
		_play_stretched(_anim("thrust_charge"), maxf(0.05, (rmb_full_hold() - _rmb("show_charge_after")) * _rage().charge_factor()))
	_set_glow(_thrust_level())


## 0 = getippt, 1 = voll aufgeladen.
func _thrust_level() -> float:
	var full := rmb_full_hold()
	if full <= 0.001:
		return 1.0 # Lade-Karte auf Höchststufe: sofort voll
	return clampf(_hold_time / full, 0.0, 1.0)


## Ladezeit für einen vollen RMB, mit der Lade-Karte der Waffe (−25 % pro Stufe, Höchststufe = sofort
## voll, Fabi 2026-12-09, für alle drei Waffen). Der Rage kürzt sie zusätzlich (charge_factor).
## Blink Chain (Kettenmesser): immer sofort voll.
func rmb_full_hold() -> float:
	if _has("knife_blink"):
		return 0.0
	return _rmb("full_hold") * maxf(0.0, 1.0 - _card(_w["rmb_charge_card"]))


## Schaden eines voll aufgeladenen RMB für die Farbe "tot mit einem Zug" der HP-Leisten.
## Nur das Kettenmesser zeigt das (Fabi 2026-12-09), sonst 0 = keine Anzeige.
func rmb_kill_damage() -> float:
	if _moves == null or not _moves.has_method("full_pull_damage"):
		return 0.0
	return float(_moves.call("full_pull_damage"))


func _release_thrust() -> void:
	_set_glow(0.0)
	_charge_shown = false
	if not _stamina.try_spend(thrust_cost()):
		_state = State.READY
		_animation.play(_anim("rest"), ANIMATION_BLEND)
		return
	var level := _thrust_level()
	if _moves != null:
		_buffered_tap = false
		_buffered_thrust = false
		_state = State.THRUSTING
		_moves.call("release_rmb", level) # Schildansturm bzw. Kettenzug
		return
	# Karten "Thrust Distance" und "Thrust Damage". Das Tempo bleibt, der Dash dauert also etwas länger.
	var distance := lerpf(Balance.get_float("sword.thrust.distance_min"), Balance.get_float("sword.thrust.distance_max"), level) * (1.0 + _card("thrust_distance"))
	var speed := Balance.get_float("sword.thrust.speed")
	_thrust_damage = _damage(lerpf(Balance.get_float("sword.thrust.damage_min"), Balance.get_float("sword.thrust.damage_max"), level)) * (1.0 + _card("thrust_damage"))
	_thrust_direction = _forward_flat().normalized()
	_thrust_landed = false
	_thrust_hit.clear()
	_thrust_recover = Balance.get_float("sword.thrust.recover_time") / _rage().attack_speed()
	_buffered_tap = false
	_buffered_thrust = false
	_state = State.THRUSTING
	_player.start_dash(Vector3(_thrust_direction.x, 0.0, _thrust_direction.y), distance, speed)
	_play_stretched(_anim("thrust"), distance / speed + _thrust_recover)
	_check_thrust_hit() # steht schon jemand direkt vor uns?


func _update_thrusting(delta: float) -> void:
	if Input.is_action_just_pressed("attack"):
		_buffered_tap = true
	if Input.is_action_just_pressed("thrust"):
		_buffered_thrust = true
	if _moves != null:
		if bool(_moves.call("update_rmb", delta)):
			return
	else:
		if _player.is_dashing():
			_check_thrust_hit()
			return
		_thrust_recover -= delta
		if _thrust_recover > 0.0:
			return
	_state = State.READY
	_animation.play(_anim("rest"), ANIMATION_BLEND)
	_animation.speed_scale = 1.0
	_run_buffered_input()


## Der Stich trifft den ersten Gegner vor dem Spieler und beendet den Dash dort.
func _check_thrust_hit() -> void:
	if _thrust_landed:
		return
	var reach := Balance.get_float("player.body_radius") + _enemies.get_radius() + Balance.get_float("sword.thrust.hit_reach")
	if _has("sword_pierce"):
		_pierce_hits(reach) # Verwandlungs-Karte: durch die ganze Reihe
		return
	var target := _enemies.find_best_in_front(_player_flat(), _thrust_direction, reach, Balance.get_float("sword.thrust.hit_arc_deg"))
	if target < 0:
		return
	_thrust_landed = true
	_player.stop_dash()
	_enemies.hit(PackedInt32Array([target]), _thrust_damage, Balance.get_float("sword.thrust.knockback"), PackedVector2Array([_player_flat()]))
	_rage().on_damage_dealt(_enemies.last_damage_dealt, "thrust")


## Durchbohrender Stoß: Der Dash läuft weiter, jeder Gegner auf der Bahn wird einmal getroffen und zur
## Seite geschoben (sonst schiebt man ihn vor sich her und trifft ihn nicht noch einmal).
func _pierce_hits(reach: float) -> void:
	var center := _player_flat()
	var found := _enemies.find_in_arc(center, _thrust_direction, reach, Balance.get_float("sword.thrust.hit_arc_deg"))
	var ids := _enemies.get_ids()
	var targets := PackedInt32Array()
	var origins := PackedVector2Array()
	for i in found:
		if _thrust_hit.has(ids[i]):
			continue
		_thrust_hit[ids[i]] = true
		targets.append(i)
		origins.append(_side_origin(_enemies.get_positions()[i], center, _thrust_direction, ids[i]))
	if targets.is_empty():
		return
	_enemies.hit(targets, _thrust_damage, _transform("sword_pierce.side_push"), origins)
	_rage().on_damage_dealt(_enemies.last_damage_dealt, "thrust")
	pierce_hits += targets.size()


## Punkt, von dem aus ein Gegner seitlich von der Bahn (center, direction) weggeschoben wird.
func _side_origin(pos: Vector2, center: Vector2, direction: Vector2, id: int) -> Vector2:
	var on_line := center + direction * maxf(0.0, (pos - center).dot(direction))
	var side := pos - on_line
	if side.length_squared() < 0.0001:
		side = direction.orthogonal() * (1.0 if id % 2 == 0 else -1.0)
	return on_line - side.normalized() * 0.3


# --- Sprungschlag (Verwandlungs-Karte sword_leap) ---

## Sprung zum Punkt unter dem Fadenkreuz (höchstens max_distance), Schockwelle bei der Landung.
func _start_leap() -> void:
	var here := _player.global_position
	var goal := get_leap_target()
	var offset := Vector2(goal.x - here.x, goal.z - here.z)
	var distance := offset.length()
	var time := maxf(_transform("sword_leap.min_time"), distance / _transform("sword_leap.speed"))
	if distance > 0.05:
		_player.start_dash(Vector3(offset.x, 0.0, offset.y), distance, distance / time)
	_player.hop(time)
	var damage := _damage(_transform("sword_leap.damage")) * (1.0 + _card("cleave_damage"))
	var recover := _transform("sword_leap.recover_time") / _rage().attack_speed()
	leaps += 1
	_start_swing("cleave", time + recover, time, _land_leap.bind(damage))


## Zielpunkt des Sprungschlags auf dem Boden: unter dem Fadenkreuz, höchstens max_distance weit.
## Schaut man nach oben oder zu weit, springt man max_distance geradeaus.
func get_leap_target() -> Vector3:
	var here := _player.global_position
	var max_distance := _transform("sword_leap.max_distance")
	var flat := _forward_flat().normalized()
	var goal := here + Vector3(flat.x, 0.0, flat.y) * max_distance
	var ray := _rig.get_aim_ray()
	var origin: Vector3 = ray["origin"]
	var direction: Vector3 = ray["direction"]
	if direction.y < -0.001:
		var on_floor := origin + direction * ((here.y - origin.y) / direction.y)
		var offset := Vector2(on_floor.x - here.x, on_floor.z - here.z)
		if offset.length() <= max_distance:
			goal = Vector3(on_floor.x, here.y, on_floor.z)
	return goal


func _land_leap(damage: float) -> void:
	var center := _player_flat()
	var radius := _transform("sword_leap.radius")
	var targets := _enemies.find_in_circle(center, radius)
	_show_ring(radius)
	if targets.is_empty():
		return
	_enemies.hit(targets, damage, _transform("sword_leap.knockback"), PackedVector2Array([center]))
	_rage().on_damage_dealt(_enemies.last_damage_dealt, "cleave")
	leap_hits += targets.size()


## Schockwelle: ein Ring am Boden, der sich in ring_time Sekunden auf den Radius ausbreitet.
func _show_ring(radius: float) -> void:
	if _ring == null:
		_ring = MeshInstance3D.new()
		var torus := TorusMesh.new()
		torus.inner_radius = 0.92
		torus.outer_radius = 1.0
		_ring.mesh = torus
		var material := StandardMaterial3D.new()
		material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		material.albedo_color = Balance.get_color("weapons.colors.schwert")
		_ring.material_override = material
		_ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_ring.top_level = true
		add_child(_ring)
	_ring_radius = radius
	_ring_left = _transform("sword_leap.ring_time")
	_ring.global_position = Vector3(_player.global_position.x, _player.global_position.y + 0.05, _player.global_position.z)
	_ring.visible = true
	_update_ring(0.0)


func _update_ring(delta: float) -> void:
	if _ring == null or not _ring.visible:
		return
	_ring_left -= delta
	if _ring_left <= 0.0:
		_ring.visible = false
		return
	var progress := 1.0 - _ring_left / _transform("sword_leap.ring_time")
	var size := lerpf(0.2, 1.0, progress) * _ring_radius
	_ring.scale = Vector3(size, 1.0, size)
	var material := _ring.material_override as StandardMaterial3D
	material.albedo_color.a = 1.0 - progress


## Aufladen abbrechen (betäubt): nichts wird ausgelöst, die Waffe geht in die Ruhehaltung.
func _cancel_charge() -> void:
	_set_glow(0.0)
	_charge_shown = false
	_state = State.READY
	_animation.play(_anim("rest"), ANIMATION_BLEND)
	_animation.speed_scale = 1.0


# --- Hilfen ---

## Hat der Spieler die Verwandlungs-Karte "id"?
func _has(id: String) -> bool:
	return _player.upgrades != null and _player.upgrades.has(id)


## Wert einer Verwandlungs-Karte aus balance.json (transforms.<pfad>).
func _transform(path: String) -> float:
	return Balance.get_float("transforms." + path)


## Schaden aus balance.json mal Geschenk "Fleischkeule" mal Rage-Stärke (Karte "RAGE Power", nur im
## Rage). Seit Fabi 2026-12-08 kein allgemeiner Phasen-Faktor mehr: Stärker wird man über die Karten
## der einzelnen Fähigkeiten (Tap, Cleave, Stoß).
func _damage(base: float) -> float:
	return base * _player.favor.damage_factor() * _rage().damage_factor()


## Bonus einer Level-up-Karte (0, solange sie nicht gewählt ist).
func _card(id: String) -> float:
	if id == "" or _player.upgrades == null:
		return 0.0
	return _player.upgrades.bonus(id)


func _rage() -> Rage:
	return _player.rage


## Werte der Waffe in der Hand aus balance.json: Tap, LMB halten, RMB.
func _tap(key: String) -> float:
	return Balance.get_float(_w["tap"] + "." + key)


func _chg(key: String) -> float:
	return Balance.get_float(_w["charge"] + "." + key)


func _rmb(key: String) -> float:
	return Balance.get_float(_w["rmb"] + "." + key)


## Name der Animation für die Waffe in der Hand ("rest" → "shield_rest" beim Schild). Fliegt die
## Waffe gerade, zeigt die Ruhehaltung leere Hände ("shield_empty").
func _anim(base: String) -> String:
	if base == "rest" and is_weapon_away():
		return _w["prefix"] + "empty"
	return _w["prefix"] + base


## Nur das Modell der Waffe in der Hand zeigen, Hände an ihren Griff.
func _show_model() -> void:
	for model in ["Sword", "Shield", "Knife"]:
		($Pivot.get_node(model) as Node3D).visible = model == _w["model"] and not is_weapon_away()
	_right_hand.position = _w["right_hand"]
	_left_hand.position = _w["left_hand"]
	_place_chain()
	_blade_material = ($Pivot.get_node(_w["glow"]) as MeshInstance3D).get_surface_override_material(0)


## Kette vom Ring am Messergriff zur linken Hand (fliegt das Messer, zeichnet KnifeMoves die Kette).
func _place_chain() -> void:
	var chain := $Pivot/Chain as Node3D
	chain.visible = weapon == "kette" and not is_weapon_away()
	if not chain.visible:
		return
	var from := ($Pivot/Knife/Ring as Node3D).position
	var to := ($Pivot as Node3D).to_local(_left_hand.global_position)
	if from.distance_to(to) < 0.01:
		return
	chain.position = (from + to) * 0.5
	chain.basis = Basis.looking_at(to - from, Vector3.UP) * Basis.from_scale(Vector3(1.0, 1.0, from.distance_to(to)))


## Schild oder Messer ist zurück in der Hand (ruft ShieldMoves/KnifeMoves).
func _on_weapon_back() -> void:
	_show_model()
	if _state != State.READY:
		return
	var click := _away_click
	_away_click = ""
	if click != "" and Time.get_ticks_msec() - _away_click_ms <= int(Balance.get_float("weapons.away_click_buffer") * 1000.0):
		# Kurz vor dem Fangen geklickt: gleich ausführen (flüssiges Dauerklicken).
		_buffered_tap = click == "attack"
		_buffered_thrust = click == "thrust"
		_run_buffered_input()
		if _state != State.READY:
			return
	_animation.play(_anim("rest"), 0.12)
	_animation.speed_scale = 1.0


func _remember_away_click(action: String) -> void:
	_away_click = action
	_away_click_ms = Time.get_ticks_msec()


## Schild oder Messer verlässt die Hand (Wurf).
func _on_weapon_thrown() -> void:
	_show_model()

## Spielt eine Animation so schnell ab, dass sie genau "duration" Sekunden dauert.
func _play_stretched(animation_name: String, duration: float) -> void:
	_animation.play(animation_name, ANIMATION_BLEND)
	_animation.speed_scale = _animation.get_animation(animation_name).length / duration


func _set_glow(level: float) -> void:
	_blade_material.emission_energy_multiplier = level * _glow_max


## Hände und Schwert sollen bei jedem Sichtfeld gleich im Bild sitzen (Regler im Pausenmenü).
## Ein breiteres Sichtfeld zeigt alles kleiner und näher an der Bildmitte. Das gleichen wir aus,
## indem wir Hände und Schwert quer zur Blickrichtung genau um diesen Faktor strecken.
## Ergebnis: Sie sehen so aus wie mit dem festen "viewmodel_fov" gezeichnet.
func _apply_viewmodel_fov() -> void:
	var factor := tan(deg_to_rad(Settings.fov) * 0.5) / tan(deg_to_rad(Balance.get_float("camera.viewmodel_fov")) * 0.5)
	scale = Vector3(factor, factor, 1.0)


## Unterarm als Quader von der Schulter (unterhalb des Bildes) bis zur Hand.
func _place_arm(arm: Node3D, shoulder: Vector3, hand: Vector3) -> void:
	var along := hand - shoulder
	var length := along.length()
	if length < 0.01:
		return
	arm.transform = Transform3D(Basis.looking_at(along, Vector3.UP), (shoulder + hand) * 0.5)
	arm.scale = Vector3(1.0, 1.0, length)


func _player_flat() -> Vector2:
	return Vector2(_player.global_position.x, _player.global_position.z)


func _forward_flat() -> Vector2:
	var forward := _rig.get_view_forward()
	return Vector2(forward.x, forward.z)
