class_name Sword
extends Node3D
## Waffe in der Hand mit sichtbaren Händen (KONZEPT §3, Meilenstein M2). Seit Fabi 2026-12-09, vierte Runde gibt es
## keinen Tap, kein Aufladen und keine Ausdauer mehr ("man soll sich stark fühlen"). Zwei Angriffe und
## eine Ulti:
##   LMB = Hauptangriff, geht sofort mit voller Kraft los. Halten = Dauerangriff: Der nächste Schlag
##         kommt, sobald der letzte fertig ist. Schwert: Cleave im Bogen vorne. Schild: Schildwurf.
##         Kettenmesser: Messerwurf, durchbohrt die ganze Linie (ShieldMoves/KnifeMoves.attack()).
##   RMB = Bewegungs-Fähigkeit mit Abklingzeit (Cooldowns, Slot "rmb"). Schwert: Stoß-Dash, trifft jeden
##         Gegner auf der Bahn. Schild: Schildansturm (betäubt). Kettenmesser: Kettenzug, fast ein Teleport
##         (ein Kill macht ihn sofort wieder bereit).
##   Q   = Ulti mit langer Abklingzeit (Slot "ult"), je zwei Phasen. Schwert: Klingensturm (SwordUlt),
##         Schild: Schildbeben (ShieldMoves), Kettenmesser: Todesreigen (KnifeMoves). Solange die Ulti
##         set_ult_invulnerable(true) setzt, trifft den Gladiator nichts.
##   Leertaste = Parade (M3): 0,25 s Parierfenster für den 180°-Bogen vorne. Jeder Schlag von vorne
##               in diesem Fenster wird pariert (Horden-Regel), der Angreifer ist betäubt. Danach
##               0,8 s Konterfenster: LMB = Konter auf den nächsten Betäubten vorne: ein Stich mit
##               kurzem Ausfallschritt, währenddessen ist der Gladiator unverwundbar (Fabi 2026-12-03).
##               Nichts pariert = Fehlparade: 0,4 s kein Angriff, halbes Lauftempo. Kostet nichts.
##               Die Gegner fragen per try_parry() und is_invulnerable() nach.
## Zu frühe Eingaben gehen nicht verloren: Ein Klick während eines Schlags wird danach ausgeführt, ein
## Klick kurz bevor die Abklingzeit um ist (oder die Waffe zurück ist) cooldowns.input_buffer Sekunden
## später (_wants()). Reihenfolge, wenn mehreres wartet: Ulti, dann RMB, dann LMB.
## Schaden: Werte aus balance.json mal Geschenk "Fleischkeule" mal Rage-Stärke (_damage()).
## Rage (scripts/player/rage.gd): schneller schlagen (attack_speed()), Abklingzeiten laufen schneller
## (Cooldowns.rate()), jeder Treffer meldet den verursachten Schaden an die Rage (Lebensraub).
## Level-up-Karten (M5, Player.upgrades): Attack Speed (attack_speed()), Schaden und Fläche pro Fähigkeit,
## Abklingzeit des RMB (rmb_cooldown()), Cooldown Reduction (Cooldowns.scaled()).
## Die Bewegungen sind Keyframe-Animationen im AnimationPlayer (KONZEPT §9). Die Spielwerte
## (Schaden, Zeiten) kommen aus balance.json, die Animationen werden auf diese Zeiten gestreckt.
## Ruhehaltung: beidhändig auf der rechten Schulter, die Spitze ragt oben rechts aus dem Bild.
##
## Waffenwahl (Fabi 2026-12-08, KONZEPT §12 #24): Dieser Knoten ist die Waffe in der Hand, egal welche.
## equip("schwert" / "schild" / "kette") tauscht Modell, Hände, Animationen (Präfix shield_/knife_) und
## die Abschnitte in balance.json (WEAPONS). Parade, Konter, Abklingzeiten, Eingabe-Puffer und Zustände
## sind für alle gleich. Was nur Schild oder Kettenmesser können (Wurf, Ansturm, Kettenzug, fliegende
## Waffe, ihre Ulti), steht in scripts/player/weapons/shield_moves.gd und knife_moves.gd, der
## Klingensturm in sword_ult.gd. Fliegt die Waffe gerade (is_weapon_away()), gehen weder Angriff noch
## Parade.
##
## Verwandlungs-Karten (Werte unter transforms in balance.json):
##   Leap Strike     = jeder Cleave wird zum Sprung zum Fadenkreuz mit Schockwelle (_start_leap)
##   Whirling Thrust = am Ende des Stoßes eine Drehung, trifft alle rundherum (_whirl, Fabi 2026-12-09, vierte Runde)
##   Blood Trail     = der Stoß hinterlässt eine Blutspur, die Schaden macht (SwordTrail, Fabi 2026-12-24)
##   Vortex          = der Klingensturm zieht Gegner heran (SwordUlt)
## Für jede Waffe: Art of the Counter = der Konter trifft auch alle im Umkreis (_counter_wave).
## Betäubt (Player.is_stunned(), Speer-Treffer): keine neuen Angriffe, keine Parade.
## Jeden Takt setzt der Knoten EnemyManager.kill_threshold (nur Kettenmesser: ein Kettenzug).

enum State { READY, SWINGING, THRUSTING, PARRYING, PARRY_RECOVER, ULTING }

## Eine Parade hat geklappt (für später: Frustration +5 %, Gunst +5, KONZEPT §3).
signal parried
## Der Gladiator tut etwas (für Effekte und Töne): "swing", "throw", "counter", "dash", "land", "slam",
## "parry", "parry_fail", "ult", "catch".
signal acted(kind: String)

const ANIMATION_BLEND := 0.05
const NEVER := -1000000

## Pro Waffe: Abschnitte in balance.json (lmb, rmb, ult), Modell-Knoten unter Pivot, glühendes Teil,
## Präfix der Animationen, Name für den Lebensraub (rage.lifesteal) und die Level-up-Karten für den
## LMB-Schaden und die RMB-Abklingzeit, Hand-Positionen am Griff.
const WEAPONS := {
	"schwert": {
		"lmb": "sword.cleave", "rmb": "sword.thrust", "ult": "sword.ult",
		"model": "Sword", "glow": "Sword/Blade", "prefix": "",
		"lmb_damage_card": "cleave_damage", "rmb_cooldown_card": "thrust_cooldown",
		"right_hand": Vector3(0.0, 0.07, 0.0), "left_hand": Vector3(0.0, -0.08, 0.0),
	},
	"schild": {
		"lmb": "shield.throw", "rmb": "shield.charge", "ult": "shield.ult",
		"model": "Shield", "glow": "Shield/Boss", "prefix": "shield_",
		"lmb_damage_card": "shield_throw_damage", "rmb_cooldown_card": "shield_charge_cooldown",
		"right_hand": Vector3(0.13, -0.02, 0.05), "left_hand": Vector3(-0.13, -0.02, 0.05),
	},
	"kette": {
		"lmb": "knife.throw", "rmb": "knife.pull", "ult": "knife.ult",
		"model": "Knife", "glow": "Knife/Blade", "prefix": "knife_",
		"lmb_damage_card": "knife_throw_damage", "rmb_cooldown_card": "chain_cooldown",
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

## Abklingzeiten von RMB und Ulti (setzt setup()).
var cooldowns: Cooldowns
var _state := State.READY
## Waffe in der Hand ("schwert", "schild", "kette"), siehe equip().
var weapon := "schwert"
var _w: Dictionary = WEAPONS["schwert"]
var _moves: RefCounted # ShieldMoves oder KnifeMoves, beim Schwert null
var _sword_ult: SwordUlt
var _trail: SwordTrail
var _player: Player
var _rig: CameraRig
var _enemies: EnemyManager

var _swing_time := 0.0
var _swing_duration := 0.0
var _hit_time := 0.0
var _pending_hit := Callable()
## Eingabe-Puffer: wann wurde die Aktion zuletzt gedrückt, und wartet sie auf das Ende eines Schlags?
var _press_ms := {"attack": NEVER, "thrust": NEVER, "ultimate": NEVER}
var _queued := {"attack": false, "thrust": false, "ultimate": false}
var _buffered_parry := false
var _thrust_damage := 0.0
var _thrust_direction := Vector2.ZERO
var _thrust_recover := 0.0
var _thrust_ended := false
var _parry_left := 0.0 # Restzeit des Parierfensters
var _counter_left := 0.0 # Restzeit des Konterfensters
var _parry_recover_left := 0.0 # Restzeit der Fehlparade
var _last_hitstop_ms := -100000
var _countering := false # läuft gerade ein Konter (unverwundbar)?
var _ult_invulnerable := false # setzt die Ulti
## Für Tests: erfolgreiche Paraden, ausgeführte Konter, begonnene Schläge, Ultis und Treffer.
var parries := 0
var counters := 0
var swings := 0
var ults := 0
var leaps := 0
var leap_hits := 0
var thrust_hits := 0
var whirls := 0
var whirl_hits := 0
var counter_wave_hits := 0 # zusätzliche Treffer des Konters (Art of the Counter)
var _thrust_hit := {} # ids, die der Stoß schon getroffen hat
var _ring: MeshInstance3D # Schockwelle (Ring am Boden): Sprungschlag, Wirbelstoß, Ultis
var _ring_left := 0.0
var _ring_radius := 0.0
var _blade_material: StandardMaterial3D
var _glow_max: float


func _init() -> void:
	_sword_ult = SwordUlt.new(self)
	_trail = SwordTrail.new(self)


func _ready() -> void:
	# Erst nach dem AnimationPlayer rechnen, damit die Unterarme in jedem Bild genau an den Händen hängen.
	process_priority = 10
	_glow_max = Balance.get_float("look.blade_glow_max_energy")
	WeaponModels.dress(self)
	WeaponModels.show_scars(self)
	Save.changed.connect(func() -> void: WeaponModels.show_scars(self))
	_show_model()
	_animation.play("rest")
	_apply_viewmodel_fov()
	Settings.changed.connect(_apply_viewmodel_fov)


func setup(player: Player, rig: CameraRig, enemies: EnemyManager, p_cooldowns: Cooldowns) -> void:
	_player = player
	_rig = rig
	_enemies = enemies
	cooldowns = p_cooldowns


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


## Für Tests und Anzeigen: Zustand der Spezial-Bewegungen von Schild und Kettenmesser.
func get_moves() -> RefCounted:
	return _moves


## Für Tests: der Klingensturm (Ulti des Schwerts).
func get_sword_ult() -> SwordUlt:
	return _sword_ult


## Für Tests: die Blutspur (Karte Blood Trail).
func get_trail() -> SwordTrail:
	return _trail


## Neuer Run: alles zurücksetzen.
func reset() -> void:
	_state = State.READY
	_pending_hit = Callable()
	_clear_wants()
	_parry_left = 0.0
	_counter_left = 0.0
	_parry_recover_left = 0.0
	_countering = false
	_ult_invulnerable = false
	Engine.time_scale = 1.0
	_thrust_hit.clear()
	if _ring != null:
		_ring.visible = false
	if _moves != null:
		_moves.call("reset")
	_sword_ult.reset()
	_trail.reset()
	_show_model()
	_set_glow(0.0)
	_animation.play(_anim("rest"))


func get_state() -> State:
	return _state


## Restzeit des Konterfensters (0 = kein Konter möglich).
func get_counter_time() -> float:
	return _counter_left


## Während des Konters und der Ulti trifft den Gladiator nichts (die Gegner fragen das beim Zuschlagen).
func is_invulnerable() -> bool:
	return _countering or _ult_invulnerable


## Weicht der Spieler gerade mit einem Rechtsklick aus (Stoß-Dash, Schildansturm, Kettenzug, solange
## er sich bewegt)? Dann verliert ein Speer-Ansturm sein Ziel (EnemyManager._move_charge). Andere
## Bewegungen (Sprungschlag, Konter-Ausfallschritt, Rückstoß) zählen nicht.
func is_dodging() -> bool:
	return _state == State.THRUSTING and _player != null and _player.is_dashing()


## Die Ulti schaltet die Unverwundbarkeit an und aus.
func set_ult_invulnerable(on: bool) -> void:
	_ult_invulnerable = on


## Laufgeschwindigkeit als Anteil. Der Spieler fragt das jeden Takt ab. Fehlparade: halbes Tempo.
func get_move_factor() -> float:
	if _state == State.PARRY_RECOVER:
		return Balance.get_float("parry.fail_move_factor")
	return 1.0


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


## Tempo des Linksklicks als Faktor: Rage und die Karte "Attack Speed". Zeiten werden dadurch geteilt,
## beim Schild und beim Messer fliegt die Waffe auch so viel schneller.
func attack_speed() -> float:
	return _rage().attack_speed() * (1.0 + _card("attack_speed"))


## Schaden des Linksklicks mit der Schadens-Karte der Waffe (Cleave, Schildwurf, Messerwurf).
func lmb_damage() -> float:
	return _damage(_lmb("damage")) * (1.0 + _card(_w["lmb_damage_card"]))


## Abklingzeit des Rechtsklicks: Karte der Waffe (−20 % pro Stufe, Höchststufe = keine Abklingzeit,
## Fabi 2026-12-09) und Karte "Cooldown Reduction".
func rmb_cooldown() -> float:
	return cooldowns.scaled(_rmb("cooldown")) * maxf(0.0, 1.0 - _card(_w["rmb_cooldown_card"]))


## Abklingzeit der Ulti mit der Karte "Cooldown Reduction".
func ult_cooldown() -> float:
	return cooldowns.scaled(_ult("cooldown"))


## Name der Ulti der Waffe in der Hand (für die Anzeige).
func ult_name() -> String:
	return Texts.t("ult_" + weapon)


## Taste der Ulti als Text (für die Anzeige), z. B. "Q".
static func ult_key_name() -> String:
	for event in InputMap.action_get_events("ultimate"):
		if event is InputEventKey:
			return OS.get_keycode_string((event as InputEventKey).physical_keycode)
	return "?"


## Schaden eines Kettenzugs für die Farbe "tot mit einem Zug" der HP-Leisten.
## Nur das Kettenmesser zeigt das (Fabi 2026-12-09), sonst 0 = keine Anzeige.
func rmb_kill_damage() -> float:
	if _moves == null or not _moves.has_method("pull_damage"):
		return 0.0
	return float(_moves.call("pull_damage"))


func _physics_process(delta: float) -> void:
	if _player == null:
		return
	_parry_left = maxf(0.0, _parry_left - delta)
	_counter_left = maxf(0.0, _counter_left - delta)
	if _moves != null:
		_moves.call("physics", delta) # fliegender Schild bzw. fliegendes Messer
	_trail.update(delta)
	_enemies.kill_threshold = rmb_kill_damage()
	_note_presses()
	# Betäubt (Speer-Ansturm getroffen): kein neuer Angriff, keine Parade. Was schon läuft, läuft zu Ende.
	var stunned := _player.is_stunned()
	if Input.is_action_just_pressed("parry") and not stunned:
		_request_parry()
	match _state:
		State.READY:
			if not stunned:
				_run_wanted_input()
		State.SWINGING:
			_update_swinging(delta)
		State.THRUSTING:
			_update_thrusting(delta)
		State.ULTING:
			_update_ult(delta)
		State.PARRYING:
			if _parry_left <= 0.0:
				_fail_parry()
		State.PARRY_RECOVER:
			_parry_recover_left -= delta
			if _parry_recover_left <= 0.0:
				_clear_wants() # Strafe der Fehlparade: Klicks in der Erholung werden nicht nachgeholt
				_state = State.READY


func _process(delta: float) -> void:
	_update_ring(delta)
	if _w.has("left_hand_view"):
		_left_hand.global_position = to_global(_w["left_hand_view"])
		_place_chain()
	_place_arm(_right_arm, _right_shoulder.position, to_local(_right_hand.global_position))
	_place_arm(_left_arm, _left_shoulder.position, to_local(_left_hand.global_position))


# --- Eingabe-Puffer ---

## Merkt sich, wann LMB, RMB und Q gedrückt wurden. Läuft gerade ein Schlag, Stoß oder die Ulti (oder
## fliegt die Waffe), wartet die Eingabe bis zu deren Ende (schnelles Klicken geht nicht verloren).
## Ab dann gilt der normale Puffer (cooldowns.input_buffer): Ist die Fähigkeit bis dahin noch nicht
## bereit, verfällt der Klick, damit kein Stoß Sekunden später von selbst losgeht.
func _note_presses() -> void:
	for action: String in _press_ms:
		if Input.is_action_just_pressed(action):
			_press_ms[action] = Time.get_ticks_msec()
			if _state != State.READY or is_weapon_away():
				_queued[action] = true


func _wants(action: String) -> bool:
	if _queued[action]:
		return true
	return Time.get_ticks_msec() - int(_press_ms[action]) <= int(Balance.get_float("cooldowns.input_buffer") * 1000.0)


func _consume(action: String) -> void:
	_queued[action] = false
	_press_ms[action] = NEVER


func _clear_wants() -> void:
	for action: String in _press_ms:
		_consume(action)
	_buffered_parry = false


## Bereit: wartende Eingaben ausführen. Ulti vor RMB vor LMB. LMB halten = Dauerangriff.
## Fliegt die Waffe noch, bleiben die Eingaben gemerkt (ShieldMoves/KnifeMoves rufen _on_weapon_back()).
func _run_wanted_input() -> void:
	if is_weapon_away():
		return
	for action: String in _queued:
		if _queued[action]:
			_queued[action] = false
			_press_ms[action] = Time.get_ticks_msec() # ab jetzt läuft der normale Puffer
	if _wants("ultimate") and cooldowns.is_ready("ult") and _try_ult():
		return
	if _wants("thrust") and cooldowns.is_ready("rmb") and _try_rmb():
		return
	if _wants("attack") or Input.is_action_pressed("attack"):
		_consume("attack")
		if not (_counter_left > 0.0 and _try_counter()):
			_attack()


# --- Linksklick ---

func _attack() -> void:
	if _moves != null:
		_moves.call("attack") # Schildwurf bzw. Messerwurf
		return
	if _has("sword_leap"):
		_start_leap() # Verwandlungs-Karte: jeder Cleave wird zum Sprungschlag
		return
	var radius := _lmb("radius") + _card("cleave_radius") # Level-up-Karte
	var speed := attack_speed()
	_start_swing(_anim("cleave"), _lmb("interval") / speed, _lmb("hit_time") / speed, _hit_cleave.bind(lmb_damage(), radius))


func _start_swing(animation_name: String, duration: float, hit_time: float, on_hit: Callable) -> void:
	_state = State.SWINGING
	swings += 1
	_swing_time = 0.0
	_swing_duration = duration
	_hit_time = hit_time
	_pending_hit = on_hit
	_buffered_parry = false
	_countering = false
	_play_stretched(animation_name, duration)
	acted.emit("counter" if animation_name.ends_with("counter") else ("throw" if animation_name.ends_with("throw") else "swing"))


func _update_swinging(delta: float) -> void:
	_swing_time += delta
	if _pending_hit.is_valid() and _swing_time >= _hit_time:
		var on_hit := _pending_hit
		_pending_hit = Callable()
		on_hit.call()
		if _buffered_parry:
			_start_parry() # Leertaste kam während des Schlags: gleich nach dem Treffer parieren
			return
	if _swing_time < _swing_duration:
		return
	_state = State.READY
	_countering = false
	if not _player.is_stunned():
		_run_wanted_input()


func _hit_cleave(damage: float, radius: float) -> void:
	var targets := _enemies.find_in_arc(_player_flat(), _forward_flat(), radius, _lmb("arc_deg"))
	if not targets.is_empty():
		_enemies.hit(targets, damage, _lmb("knockback"), PackedVector2Array([_player_flat()]), true) # Frontschild halbiert
		_rage().on_damage_dealt(_enemies.last_damage_dealt, "cleave")


# --- Parade und Konter (Leertaste) ---

## Leertaste gedrückt. Parieren geht fast immer sofort: ein laufender Schlag nach seinem Treffer.
## Nicht während des Dashs, nicht während Parade, Fehlparade und Ulti.
func _request_parry() -> void:
	if is_weapon_away():
		return # ohne Schild bzw. Messer in der Hand keine Parade
	match _state:
		State.READY:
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
	_pending_hit = Callable()
	_clear_wants()
	_counter_left = 0.0
	_countering = false
	_state = State.PARRYING
	_parry_left = Balance.get_float("parry.window") * _player.favor.parry_window_factor() # Geschenk "Trauben"
	if weapon == "schild":
		_parry_left *= Balance.get_float("shield.parry_window_factor") # Parade mit Schild ist stärker
	_animation.play(_anim("parry"), ANIMATION_BLEND)
	_animation.speed_scale = 1.0
	acted.emit("parry")


## Nichts pariert: kurze Erholung, kein Angriff, halbes Lauftempo (KONZEPT §3).
func _fail_parry() -> void:
	_state = State.PARRY_RECOVER
	acted.emit("parry_fail")
	_parry_recover_left = Balance.get_float("parry.fail_recover")
	_animation.play(_anim("rest"), _parry_recover_left) # Waffe sinkt langsam zurück
	_animation.speed_scale = 1.0


## Konter: Stich in den nächsten betäubten Gegner vorne. false = keiner da (dann normaler Angriff).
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
	var contact := Balance.get_float("player.body_radius") + _enemies.get_radius(target) + Balance.get_float("steering.contact_gap")
	var lunge_max := Balance.get_float("sword.counter.lunge_max")
	if target == _enemies.get_boss_index():
		lunge_max += EnemyManager.COUNTER_BONUS
	var lunge := clampf(offset.length() - contact, 0.0, lunge_max)
	if lunge > 0.05:
		_player.start_dash(Vector3(offset.x, 0.0, offset.y), lunge, Balance.get_float("sword.counter.lunge_speed"))
	return true


func _hit_counter(id: int) -> void:
	var index := _enemies.index_of_id(id)
	if index >= 0:
		_enemies.hit(PackedInt32Array([index]), _damage(Balance.get_float("sword.counter.damage")), Balance.get_float("sword.counter.knockback"), PackedVector2Array([_player_flat()]))
		_rage().on_damage_dealt(_enemies.last_damage_dealt, "counter")
	if _has("counter_art"):
		_counter_wave(id)


## Konterkunst (Karte counter_art): Der Konter trifft auch alle anderen im Umkreis des Gladiators.
## "stabbed" = id des Gegners, den schon der Stich getroffen hat.
func _counter_wave(stabbed: int) -> void:
	var center := _player_flat()
	var radius := _transform("counter_art.radius")
	show_ring(radius)
	var ids := _enemies.get_ids()
	var targets := PackedInt32Array()
	for i in _enemies.find_in_circle(center, radius):
		if ids[i] != stabbed:
			targets.append(i)
	if targets.is_empty():
		return
	var damage := _damage(Balance.get_float("sword.counter.damage")) * _transform("counter_art.damage_factor")
	_enemies.hit(targets, damage, Balance.get_float("sword.counter.knockback"), PackedVector2Array([center]))
	_rage().on_damage_dealt(_enemies.last_damage_dealt, "counter_art")
	counter_wave_hits += targets.size()


## Hitstop: Das Spiel friert ganz kurz fast ein (Treffer fühlt sich wuchtig an). Höchstens einmal pro
## hitstop_min_gap, damit eine Horden-Parade nicht fünfmal hintereinander einfriert.
func _hitstop() -> void:
	hitstop(Balance.get_float("parry.hitstop"), Balance.get_float("parry.hitstop_time_scale"))


## Das Spiel läuft "seconds" lang (echte Zeit) nur mit "time_scale".
func hitstop(seconds: float, time_scale: float) -> void:
	var now := Time.get_ticks_msec()
	if now - _last_hitstop_ms < int(Balance.get_float("parry.hitstop_min_gap") * 1000.0):
		return
	_last_hitstop_ms = now
	Engine.time_scale = time_scale
	# Der Timer läuft in echter Zeit (ignore_time_scale) und auch im Pausenmenü.
	var timer := get_tree().create_timer(seconds, true, false, true)
	timer.timeout.connect(func() -> void: Engine.time_scale = 1.0)


# --- Rechtsklick ---

## Startet den RMB der Waffe, wenn die Abklingzeit um ist. Schwert: Stoß-Dash durch die Menge.
func _try_rmb() -> bool:
	if is_weapon_away() or not cooldowns.is_ready("rmb"):
		return false
	_consume("thrust")
	cooldowns.start("rmb", rmb_cooldown())
	_set_glow(0.0)
	_state = State.THRUSTING
	acted.emit("dash")
	if _moves != null:
		_moves.call("start_rmb") # Schildansturm bzw. Kettenzug
		return true
	# Karten "Thrust Distance" und "Thrust Damage". Das Tempo bleibt, der Dash dauert also etwas länger.
	var distance := _rmb("distance") * (1.0 + _card("thrust_distance"))
	var speed := _rmb("speed")
	_thrust_damage = _damage(_rmb("damage")) * (1.0 + _card("thrust_damage"))
	_thrust_direction = _forward_flat().normalized()
	_thrust_hit.clear()
	_thrust_ended = false
	_thrust_recover = _rmb("recover_time") / _rage().attack_speed()
	_player.start_dash(Vector3(_thrust_direction.x, 0.0, _thrust_direction.y), distance, speed)
	_play_stretched(_anim("thrust"), distance / speed + _thrust_recover)
	if _has("sword_bloodtrail"):
		_trail.begin(_player.global_position)
	_pierce_hits() # steht schon jemand direkt vor uns?
	return true


func _update_thrusting(delta: float) -> void:
	if _moves != null:
		if bool(_moves.call("update_rmb", delta)):
			return
	else:
		if _player.is_dashing():
			_pierce_hits()
			_trail.extend_to(_player.global_position)
			return
		if not _thrust_ended:
			_thrust_ended = true
			_pierce_hits()
			_trail.extend_to(_player.global_position)
			if _has("sword_whirl"):
				_whirl()
		_thrust_recover -= delta
		if _thrust_recover > 0.0:
			return
	_state = State.READY
	_animation.play(_anim("rest"), ANIMATION_BLEND)
	_animation.speed_scale = 1.0
	if not _player.is_stunned():
		_run_wanted_input()


## Der Stoß läuft durch die Menge (Fabi 2026-12-09, vierte Runde, vorher die Karte Piercing Thrust): Jeder Gegner auf
## der Bahn wird einmal getroffen und zur Seite geschoben (sonst schiebt man ihn vor sich her).
func _pierce_hits() -> void:
	var reach := Balance.get_float("player.body_radius") + _enemies.get_radius() + _rmb("hit_reach")
	var center := _player_flat()
	var found := _enemies.find_in_arc(center, _thrust_direction, reach, _rmb("hit_arc_deg"))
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
	_enemies.hit(targets, _thrust_damage, _rmb("side_push"), origins)
	_rage().on_damage_dealt(_enemies.last_damage_dealt, "thrust")
	thrust_hits += targets.size()


## Punkt, von dem aus ein Gegner seitlich von der Bahn (center, direction) weggeschoben wird.
func _side_origin(pos: Vector2, center: Vector2, direction: Vector2, id: int) -> Vector2:
	var on_line := center + direction * maxf(0.0, (pos - center).dot(direction))
	var side := pos - on_line
	if side.length_squared() < 0.0001:
		side = direction.orthogonal() * (1.0 if id % 2 == 0 else -1.0)
	return on_line - side.normalized() * 0.3


## Wirbelstoß (Verwandlungs-Karte sword_whirl): Am Ende des Stoßes eine Drehung, die jeden Gegner
## rundherum trifft.
func _whirl() -> void:
	var center := _player_flat()
	var radius := _transform("sword_whirl.radius")
	whirls += 1
	show_ring(radius)
	_play_stretched(_anim("cleave"), maxf(0.12, _thrust_recover))
	var targets := _enemies.find_in_circle(center, radius)
	if targets.is_empty():
		return
	_enemies.hit(targets, _thrust_damage * _transform("sword_whirl.damage_factor"), _transform("sword_whirl.knockback"), PackedVector2Array([center]))
	_rage().on_damage_dealt(_enemies.last_damage_dealt, "thrust")
	whirl_hits += targets.size()


# --- Ulti (Q) ---

## Ulti-Teil der Waffe in der Hand: Schild und Kettenmesser in ihren Moves, das Schwert in SwordUlt.
func _ult_handler() -> RefCounted:
	return _moves if _moves != null else _sword_ult


## Startet die Ulti, wenn die Abklingzeit um ist und sie gerade geht (Todesreigen braucht ein Ziel).
func _try_ult() -> bool:
	if is_weapon_away() or not cooldowns.is_ready("ult"):
		return false
	var handler := _ult_handler()
	if not bool(handler.call("can_ult")):
		return false
	_consume("ultimate")
	cooldowns.start("ult", ult_cooldown())
	ults += 1
	_state = State.ULTING
	acted.emit("ult")
	handler.call("start_ult")
	return true


func _update_ult(delta: float) -> void:
	if bool(_ult_handler().call("update_ult", delta)):
		return
	_ult_invulnerable = false
	_set_glow(0.0)
	_state = State.READY
	_animation.play(_anim("rest"), ANIMATION_BLEND)
	_animation.speed_scale = 1.0
	if not _player.is_stunned():
		_run_wanted_input()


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
	var recover := _transform("sword_leap.recover_time") / attack_speed()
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
	acted.emit("land")
	var center := _player_flat()
	var radius := _transform("sword_leap.radius")
	var targets := _enemies.find_in_circle(center, radius)
	show_ring(radius)
	if targets.is_empty():
		return
	_enemies.hit(targets, damage, _transform("sword_leap.knockback"), PackedVector2Array([center]))
	_rage().on_damage_dealt(_enemies.last_damage_dealt, "cleave")
	leap_hits += targets.size()


## Schockwelle: ein Ring am Boden um den Gladiator, der sich in look.shockwave_ring_time Sekunden auf
## den Radius ausbreitet (Farbe der Waffe). Nutzen Sprungschlag, Wirbelstoß und die Ultis.
func show_ring(radius: float) -> void:
	if _ring == null:
		_ring = MeshInstance3D.new()
		var torus := TorusMesh.new()
		torus.inner_radius = 0.92
		torus.outer_radius = 1.0
		_ring.mesh = torus
		var material := StandardMaterial3D.new()
		material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_ring.material_override = material
		_ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_ring.top_level = true
		add_child(_ring)
	(_ring.material_override as StandardMaterial3D).albedo_color = Balance.get_color("weapons.colors." + weapon)
	_ring_radius = radius
	_ring_left = Balance.get_float("look.shockwave_ring_time")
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
	var progress := 1.0 - _ring_left / Balance.get_float("look.shockwave_ring_time")
	var size := lerpf(0.2, 1.0, progress) * _ring_radius
	_ring.scale = Vector3(size, 1.0, size)
	var material := _ring.material_override as StandardMaterial3D
	material.albedo_color.a = 1.0 - progress


# --- Hilfen ---

## Hat der Spieler die Verwandlungs-Karte "id"?
func _has(id: String) -> bool:
	return _player.upgrades != null and _player.upgrades.has(id)


## Wert einer Verwandlungs-Karte aus balance.json (transforms.<pfad>).
func _transform(path: String) -> float:
	return Balance.get_float("transforms." + path)


## Schaden aus balance.json mal Geschenk "Fleischkeule" mal Rage-Stärke (Karte "RAGE Power", nur im
## Rage). Stärker wird man über die Karten der einzelnen Fähigkeiten.
func _damage(base: float) -> float:
	return base * _player.favor.damage_factor() * _rage().damage_factor()


## Bonus einer Level-up-Karte (0, solange sie nicht gewählt ist).
func _card(id: String) -> float:
	if id == "" or _player.upgrades == null:
		return 0.0
	return _player.upgrades.bonus(id)


func _rage() -> Rage:
	return _player.rage


## Werte der Waffe in der Hand aus balance.json: LMB, RMB, Ulti.
func _lmb(key: String) -> float:
	return Balance.get_float(_w["lmb"] + "." + key)


func _rmb(key: String) -> float:
	return Balance.get_float(_w["rmb"] + "." + key)


func _ult(key: String) -> float:
	return Balance.get_float(_w["ult"] + "." + key)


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


## Schild oder Messer ist zurück in der Hand (ruft ShieldMoves/KnifeMoves). Wartende Eingaben
## (Klick, solange die Waffe flog) gehen sofort los, LMB halten wirft gleich wieder.
func _on_weapon_back() -> void:
	_show_model()
	if _state != State.READY:
		return
	if not _player.is_stunned():
		_run_wanted_input()
		if _state != State.READY:
			return
	_animation.play(_anim("rest"), 0.12)
	_animation.speed_scale = 1.0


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
