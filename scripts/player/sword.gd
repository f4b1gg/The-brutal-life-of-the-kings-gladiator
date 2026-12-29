class_name Sword
extends Node3D
## Waffe in der Hand mit sichtbaren Händen (KONZEPT §3, Meilenstein M2). Seit Fabi 2026-12-09, vierte Runde gibt es
## keinen Tap, kein Aufladen und keine Ausdauer mehr ("man soll sich stark fühlen"). Zwei Angriffe und
## eine Ulti:
##   LMB = Hauptangriff, geht sofort mit voller Kraft los. Halten = Dauerangriff: Der nächste Schlag
##         kommt, sobald der letzte fertig ist. Schwert: Cleave im Bogen vorne, immer von rechts nach
##         links, jeder dritte Schwung ist der Abschluss (Fabi 2026-12-28). Schild: Schildwurf.
##         Hammer: Bodenschlag vor den Füßen, jeder dritte reißt einen Spalt auf (HammerMoves).
##   RMB = Bewegungs-Fähigkeit mit Abklingzeit (Cooldowns, Slot "rmb"). Schwert: Stoß-Dash, trifft jeden
##         Gegner auf der Bahn. Schild: Schildansturm (betäubt). Hammer: Sprung zum Fadenkreuz mit Einschlag.
##   Q   = Ulti mit langer Abklingzeit (Slot "ult"). Schwert: Tausend Schnitte (SwordUlt), Schild:
##         Geisterlegion (ShieldMoves), Hammer: Blitzsturm (HammerMoves). Solange die Ulti
##         set_ult_invulnerable(true) setzt, trifft den Gladiator nichts.
##   R   = besonderer Angriff (Slot "special"), beim ersten Level-up aus dreien gewählt (Signature).
##   F   = Tornado (alle Waffen, Tornado): zieht die Menge auf einen Haufen. Unterbricht nichts, geht
##         mitten im Schlagen.
##   Leertaste = Parade (großzügig seit Fabi 2026-12-28): Was gerade golden leuchtet und nah genug ist,
##               ist sofort pariert (EnemyManager.parry_glowing), ohne auf den Schlag zu warten. Danach
##               bleibt die Parade offen: parry.window Sekunden lang wird jeder goldene
##               Schlag aus jeder Richtung pariert, dazu Kulanz für zu spätes Drücken
##               (EnemyManager.land_blow). Sie geht fast immer: bricht den eigenen Schlag ab, holt den
##               fliegenden Schild sofort zurück, wartet das Ende eines Dashs ab. Geklappt: kurz
##               unverwundbar (parry.iframes), eine Druckwelle betäubt alle ganz nah, und der Konter ist
##               parry.counter_window Sekunden bereit. Nichts pariert = ganz kurze Erholung.
##               Die Gegner fragen per try_parry() und is_invulnerable() nach.
##   Konter = LMB nach einer Parade: ein gewaltiger Hieb auf den Betäubten vorne plus eine goldene
##               Welle, die alle dahinter umwirft (ShockWaves). Unverwundbar bis zum Ende.
## Zu frühe Eingaben gehen nicht verloren: Ein Klick während eines Schlags wird danach ausgeführt, ein
## Klick kurz bevor die Abklingzeit um ist (oder die Waffe zurück ist) cooldowns.input_buffer Sekunden
## später (_wants()). Reihenfolge, wenn mehreres wartet: Ulti, dann R, dann RMB, dann LMB.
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
## equip("schwert" / "schild" / "hammer") tauscht Modell, Hände, Animationen (Präfix shield_/hammer_) und
## die Abschnitte in balance.json (WEAPONS). Parade, Konter, Abklingzeiten, Eingabe-Puffer und Zustände
## sind für alle gleich. Was nur Schild oder Hammer können, steht in scripts/player/weapons/
## shield_moves.gd und hammer_moves.gd, die Ulti des Schwerts in sword_ult.gd. Fliegt die Waffe gerade
## (is_weapon_away()), geht kein Angriff.
##
## Verwandlungs-Karten (Werte unter transforms in balance.json):
##   Leap Strike     = jeder Cleave wird zum Sprung zum Fadenkreuz mit Schockwelle (_start_leap)
##   Whirling Thrust = am Ende des Stoßes eine Drehung, trifft alle rundherum (_whirl, Fabi 2026-12-09, vierte Runde)
##   Crescent Moon   = jeder Schwung schickt eine Sichel nach vorne (sonst nur der dritte, _launch_crescent)
##   Echo Blade      = jeder Schwung trifft kurz danach ein zweites Mal (_update_echoes)
##   Bloodrush       = tötet der Stoß genug Gegner, ist er sofort wieder bereit
##   Blood Trail     = der Stoß hinterlässt eine Blutspur, die Schaden macht (SwordTrail, Fabi 2026-12-24)
##   Vortex          = die Tausend Schnitte ziehen Gegner heran (SwordUlt)
##   Phantom Blades  = jeder dritte Schwung ruft Geisterklingen, die von selbst jagen (Ghosts)
## Seit 2026-12-29 öffnet sich nach jedem Stoß ein Augenblick später ein Schnitt auf der ganzen Bahn
## (_late_cuts, sword.thrust.cut_*, in den alten Checks aus wie alle Settings.extras).
## Für jede Waffe: Art of the Counter = die goldene Welle des Konters läuft in alle Richtungen.
## Betäubt (Player.is_stunned(), Speer-Treffer): keine neuen Angriffe, keine Parade.

enum State { READY, SWINGING, THRUSTING, PARRYING, PARRY_RECOVER, ULTING, SPECIAL }

## Eine Parade hat geklappt (für später: Frustration +5 %, Gunst +5, KONZEPT §3).
signal parried
## Der Gladiator tut etwas (für Effekte und Töne): "swing", "throw", "counter", "dash", "land", "slam",
## "parry", "parry_fail", "ult", "catch", "smash", "leap", "crash", "lift", "skyfall".
signal acted(kind: String)
## Die goldene Welle eines Konters ist ausgelaufen: so viele hat der ganze Konter getötet.
signal countered(kills: int)
## Kriegshammer, für Bild und Ton: Hier schlägt ein Blitz ein, hier bebt der Boden nach.
signal lightning(world_pos: Vector3)
signal tremor(world_pos: Vector3, radius: float)
## Druckring in der Farbe "color" (Schild-Schockring, Karte Echo Blade): nur für Bild und Ton.
signal burst(world_pos: Vector3, radius: float, color: Color)
## Ein Schnitt in der Luft von "from" nach "to" (Schwert), power = wie groß er aussieht.
signal cut(from: Vector3, to: Vector3, power: float)
## Ein Blitz springt von hier nach da (Kettenblitz, Blitzableiter).
signal arced(from: Vector3, to: Vector3)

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
	"hammer": {
		"lmb": "hammer.smash", "rmb": "hammer.leap", "ult": "hammer.ult",
		"model": "Hammer", "glow": "Hammer/Runes", "prefix": "hammer_",
		"lmb_damage_card": "hammer_damage", "rmb_cooldown_card": "leap_cooldown",
		"right_hand": Vector3(0.0, 0.2, 0.0), "left_hand": Vector3(0.0, -0.12, 0.0),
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
## Waffe in der Hand ("schwert", "schild", "hammer"), siehe equip().
var weapon := "schwert"
var _w: Dictionary = WEAPONS["schwert"]
var _moves: RefCounted # ShieldMoves oder HammerMoves, beim Schwert null
## Laufende Druckwellen (Konter, Erdspalt).
var waves: ShockWaves
## Tornado (Taste F).
var tornado: Tornado
## Besonderer Angriff auf Taste R.
var special: Signature
## Geisterklingen, Geisterschilde und Seelen, die von selbst jagen.
var ghosts: Ghosts
## Für Tests und die Zählung: So viele hat der letzte strike() getötet.
var last_kills := 0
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
var _press_ms := {"attack": NEVER, "thrust": NEVER, "ultimate": NEVER, "special": NEVER}
var _queued := {"attack": false, "thrust": false, "ultimate": false, "special": false}
var _buffered_parry := false
var _thrust_damage := 0.0
var _thrust_direction := Vector2.ZERO
var _thrust_recover := 0.0
var _thrust_ended := false
var _parry_left := 0.0 # Restzeit des Parierfensters
var _stance_left := 0.0 # so lange hält er die Waffe noch vor sich (danach kann er schon wieder angreifen)
var _counter_left := 0.0 # Restzeit des Konterfensters
var _parry_recover_left := 0.0 # Restzeit der Fehlparade
var _last_hitstop_ms := -100000
var _stop_number := 0
var _countering := false # läuft gerade ein Konter (unverwundbar)?
var _safe_left := 0.0 # i-frames: so lange trifft nach einer Parade oder einem Konter nichts
var _pulse_pending := false # die Druckwelle der Parade kommt im nächsten Takt
var _clock := 0.0
## Schwung der Dreier-Serie (0, 1, 2 = Abschluss), auch für die Effekte.
var combo_step := 0
var _combo_until := -1.0
## Schwung (nur Schwert): Jeder Treffer ohne lange Pause macht den nächsten Schlag schneller.
var momentum := 0
var _echoes: Array[Dictionary] = [] # Karte Echo Blade: {"left", "damage", "radius"}
var _thrust_kills := 0
var _thrust_from := Vector2.ZERO
var _late_cuts: Array[Dictionary] = [] # {"left", "from", "to"}
var _tornado_ms := NEVER
var _counter_kills := 0
var _base_position := Vector3.ZERO
var _sway := Vector2.ZERO
var _last_look := Vector2.ZERO
var _bob := 0.0
var _land_dip := 0.0
## Feder im Arm: Jeder Schlag und jeder Treffer stößt die Waffe an, sie schwingt weich zurück (nudge).
var _spring := Vector3.ZERO
var _spring_speed := Vector3.ZERO
var _twist := Vector3.ZERO
var _twist_speed := Vector3.ZERO
var _ult_invulnerable := false # setzt die Ulti
## Für Tests: erfolgreiche Paraden, ausgeführte Konter, begonnene Schläge, Ultis und Treffer.
var parries := 0
var counters := 0
var swings := 0
var ults := 0
var leaps := 0
var executions := 0 # Gnadenstöße am Riesen
var crescents := 0
var echo_hits := 0
var rushes := 0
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
var _glow_color: Color


func _init() -> void:
	_sword_ult = SwordUlt.new(self)
	_trail = SwordTrail.new(self)
	waves = ShockWaves.new(self)
	waves.finished.connect(_on_wave_finished)
	tornado = Tornado.new(self)
	special = Signature.new(self)
	ghosts = Ghosts.new(self)


func _ready() -> void:
	# Erst nach dem AnimationPlayer rechnen, damit die Unterarme in jedem Bild genau an den Händen hängen.
	process_priority = 10
	_glow_max = Balance.get_float("look.blade_glow_max_energy")
	_base_position = position
	WeaponAnimations.install(_animation)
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
		"hammer":
			_moves = HammerMoves.new(self)
	_show_model()
	reset()


## Fliegt die Waffe gerade (Schildwurf, Hammerwurf, Schwertwurf)? Dann geht kein Angriff (die Parade
## holt sie sofort zurück).
func is_weapon_away() -> bool:
	return special.is_away() or (_moves != null and bool(_moves.call("is_away")))


## Für Tests und Anzeigen: Zustand der Spezial-Bewegungen von Schild und Hammer.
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
	_safe_left = 0.0
	_pulse_pending = false
	_combo_until = -1.0
	combo_step = 0
	momentum = 0
	_echoes.clear()
	_stance_left = 0.0
	_tornado_ms = NEVER
	_late_cuts.clear()
	waves.reset()
	tornado.reset()
	special.reset()
	ghosts.reset()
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
	_animation.play(_anim("rest"))


func get_state() -> State:
	return _state


## Restzeit des Konterfensters (0 = kein Konter möglich).
func get_counter_time() -> float:
	return _counter_left


## Während des Konters, der Ulti und kurz nach einer Parade (i-frames) trifft den Gladiator nichts, und
## mit dem Hammer in der Luft oder unter der Kuppel auch nicht (die Gegner fragen das beim Zuschlagen).
func is_invulnerable() -> bool:
	return _countering or _ult_invulnerable or _safe_left > 0.0 or is_airborne() or special.is_safe()


## "seconds" lang trifft ihn nichts.
func protect(seconds: float) -> void:
	_safe_left = maxf(_safe_left, seconds)


## Läuft die Ulti noch? Der Blitzsturm tobt weiter, während der Gladiator schon wieder zuschlägt.
func is_ult_active() -> bool:
	return _state == State.ULTING or (_moves is HammerMoves and (_moves as HammerMoves).is_storming())


## Fliegt der Gladiator gerade beim Hammersprung? Er ist dann über den Köpfen der Gegner.
func is_airborne() -> bool:
	return _moves != null and _moves.has_method("is_airborne") and bool(_moves.call("is_airborne"))


## Weicht der Spieler gerade mit einem Rechtsklick aus (Stoß-Dash, Schildansturm, Hammersprung, solange
## er sich bewegt)? Dann verliert ein Speer-Ansturm sein Ziel (EnemyManager._move_charge). Andere
## Bewegungen (Sprungschlag, Konter-Ausfallschritt, Rückstoß) zählen nicht.
func is_dodging() -> bool:
	return _state == State.THRUSTING and _player != null and (_player.is_dashing() or is_airborne())


## Die Ulti schaltet die Unverwundbarkeit an und aus.
func set_ult_invulnerable(on: bool) -> void:
	_ult_invulnerable = on


## Laufgeschwindigkeit als Anteil. Der Spieler fragt das jeden Takt ab. Fehlparade: etwas langsamer.
func get_move_factor() -> float:
	if _state == State.PARRY_RECOVER:
		return Balance.get_float("parry.fail_move_factor")
	return 1.0


## Fragen die Gegner beim Zuschlagen: Wird dieser Schlag pariert? "from" = Position des Angreifers.
## Ja, solange das Parierfenster offen ist (parry.arc_deg, 360 = aus jeder Richtung). Im Fenster klappt
## das für jeden Schlag, auch mehrere gleichzeitig. Belohnung: i-frames, Druckwelle, Konter bereit.
func try_parry(from: Vector2) -> bool:
	if not is_parry_open(from):
		return false
	parries += 1
	_counter_left = Balance.get_float("parry.counter_window")
	_safe_left = Balance.get_float("parry.iframes")
	_pulse_pending = true
	if _state == State.PARRYING:
		# Sofort bereit für den Konter. Das Parierfenster läuft weiter (Horden-Regel).
		_state = State.READY
		_play(_anim("parry_hit"), 0.02)
	_hitstop()
	nudge(Vector3(0.0, 0.03, 0.09), Vector3(0.14, 0.0, 0.1))
	if _has("shield_retaliation"):
		ghosts.summon_fan(Ghosts.Kind.SHIELD, int(_transform("shield_retaliation.count")), _ghost_values("shield_retaliation"))
	parried.emit()
	return true


## Ist das Parierfenster gerade offen für einen Angriff von "from"? Fragt nur, pariert nicht
## (der Speer-Ansturm will wissen, ob ein knapper Vorbeilauf noch pariert wird).
func is_parry_open(from: Vector2) -> bool:
	if _parry_left <= 0.0:
		return false
	var offset := from - _player_flat()
	var half_arc := deg_to_rad(Balance.get_float("parry.arc_deg")) * 0.5 + 0.001 # bei 360 Grad zählt auch genau hinten
	return offset.length_squared() <= 0.0001 or absf(_forward_flat().angle_to(offset)) <= half_arc


## Tempo des Linksklicks als Faktor: Rage und die Karte "Attack Speed". Zeiten werden dadurch geteilt,
## beim Schild fliegt die Waffe auch so viel schneller.
func attack_speed() -> float:
	return _rage().attack_speed() * (1.0 + _card("attack_speed"))


## Schaden des Linksklicks mit der Schadens-Karte der Waffe (Cleave, Schildwurf, Bodenschlag).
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
	return key_name_of("ultimate")


## Taste einer Aktion als Text, z. B. "R" für "special".
static func key_name_of(action: String) -> String:
	for event in InputMap.action_get_events(action):
		if event is InputEventKey:
			return OS.get_keycode_string((event as InputEventKey).physical_keycode)
	return "?"


func _physics_process(delta: float) -> void:
	if _player == null:
		return
	_clock += delta
	_parry_left = maxf(0.0, _parry_left - delta)
	_stance_left = maxf(0.0, _stance_left - delta)
	_counter_left = maxf(0.0, _counter_left - delta)
	_safe_left = maxf(0.0, _safe_left - delta)
	if _pulse_pending:
		_parry_pulse()
	if _moves != null:
		_moves.call("physics", delta) # fliegender Schild, Nachbeben, Blitze
	_trail.update(delta)
	waves.update(delta)
	tornado.update(delta)
	special.physics(delta)
	ghosts.update(delta)
	_update_echoes(delta)
	_update_late_cuts(delta)
	_note_presses()
	# Betäubt (Speer-Ansturm getroffen): kein neuer Angriff, keine Parade. Was schon läuft, läuft zu Ende.
	var stunned := _player.is_stunned()
	if not stunned and Input.is_action_just_pressed("special") and special.again():
		_consume("special") # zum Schwert springen, Kranz loslassen, vom Schild abspringen
	if Input.is_action_just_pressed("tornado"):
		_tornado_ms = Time.get_ticks_msec()
	if not stunned and Time.get_ticks_msec() - _tornado_ms <= int(Balance.get_float("cooldowns.input_buffer") * 1000.0) and tornado.cast():
		_tornado_ms = NEVER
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
		State.SPECIAL:
			_update_special(delta)
		State.PARRYING:
			if _counter_left > 0.0 and not stunned and (_wants("attack") or Input.is_action_pressed("attack")):
				_state = State.READY # noch einmal Leertaste gedrückt, der Konter wartet aber noch: LMB geht vor
				_run_wanted_input()
			elif _parry_left <= 0.0:
				_fail_parry()
			elif _stance_left <= 0.0:
				# Ein Speer oder Pfeil ist noch unterwegs: Die Parade bleibt offen, der Rest geht schon wieder.
				_state = State.READY
				_play(_anim("rest"), 0.12)
			else:
				# Eine Spur zu früh gedrückt: Sobald der Erste aufleuchtet, zählt die Parade, nicht erst beim Schlag.
				_enemies.parry_glowing(_player_flat())
		State.PARRY_RECOVER:
			_parry_recover_left -= delta
			if _parry_recover_left <= 0.0:
				var again := _buffered_parry
				_clear_wants() # Strafe der Fehlparade: Klicks in der Erholung werden nicht nachgeholt
				_state = State.READY
				if again and not stunned:
					_start_parry() # aber eine Parade geht nie verloren


func _process(delta: float) -> void:
	_update_ring(delta)
	_update_glow()
	_update_sway(delta)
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


## Wurde gerade geklickt (links oder rechts)? Verbraucht den Klick. Fragt der Hammersprung in der Luft.
func take_click() -> bool:
	for action: String in ["attack", "thrust"]:
		if Input.is_action_just_pressed(action):
			_consume(action)
			return true
	return false


func _consume(action: String) -> void:
	_queued[action] = false
	_press_ms[action] = NEVER


func _clear_wants() -> void:
	for action: String in _press_ms:
		_consume(action)
	_buffered_parry = false


## Bereit: wartende Eingaben ausführen. Ulti vor RMB vor LMB. LMB halten = Dauerangriff.
## Fliegt die Waffe noch, bleiben die Eingaben gemerkt (ShieldMoves ruft _on_weapon_back()).
func _run_wanted_input() -> void:
	if is_weapon_away():
		return
	for action: String in _queued:
		if _queued[action]:
			_queued[action] = false
			_press_ms[action] = Time.get_ticks_msec() # ab jetzt läuft der normale Puffer
	if _wants("ultimate") and cooldowns.is_ready("ult") and _try_ult():
		return
	if _wants("special") and _try_special():
		return
	if _wants("thrust") and cooldowns.is_ready("rmb") and _try_rmb():
		return
	if _wants("attack") or Input.is_action_pressed("attack"):
		_consume("attack")
		if _try_execute():
			return
		if not (_counter_left > 0.0 and _try_counter()):
			_attack()


# --- Linksklick ---

func _attack() -> void:
	if _moves != null:
		_moves.call("attack") # Schildwurf bzw. Bodenschlag
		return
	if _has("sword_leap"):
		_start_leap() # Verwandlungs-Karte: jeder Cleave wird zum Sprungschlag
		return
	var radius := _lmb("radius") + _card("cleave_radius") # Level-up-Karte
	next_combo_step()
	var speed := attack_speed() * momentum_factor()
	var damage := lmb_damage()
	if combo_step == 2: # Abschluss: weiter, härter
		damage *= _lmb("finisher_damage")
		radius += _lmb("finisher_radius")
	_start_swing(_anim(["cleave", "cleave2", "cleave3"][combo_step]), _lmb("interval") / speed, _lmb("hit_time") / speed, _hit_cleave.bind(damage, radius))


## Dreier-Serie: Wer ohne lange Pause weiter zuschlägt, kommt zum Abschluss-Schlag. In den alten Checks
## aus (Settings.extras), damit dort jeder Schlag gleich viel Schaden macht.
func next_combo_step() -> void:
	if _clock > _combo_until:
		momentum = 0
	combo_step = (combo_step + 1) % 3 if Settings.extras and _clock <= _combo_until else 0
	_combo_until = _clock + Balance.get_float("sword.combo_reset")


## Schwung des Schwerts: Wer trifft und dranbleibt, schlägt immer schneller zu (höchstens momentum_max Stufen).
func momentum_factor() -> float:
	return 1.0 + Balance.get_float("sword.momentum.per_hit") * momentum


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
	acted.emit("counter" if animation_name.ends_with("counter") else ("throw" if animation_name.ends_with("throw") else ("smash_start" if animation_name.contains("smash") else "swing")))


func _update_swinging(delta: float) -> void:
	_swing_time += delta
	if _pending_hit.is_valid() and _swing_time >= _hit_time:
		var on_hit := _pending_hit
		_pending_hit = Callable()
		on_hit.call()
		if _buffered_parry and not _countering:
			_start_parry() # Leertaste kam während eines Sprungs: gleich nach der Landung parieren
			return
	if _swing_time < _swing_duration:
		return
	_state = State.READY
	if _countering:
		_countering = false
		_safe_left = maxf(_safe_left, Balance.get_float("parry.counter_iframes"))
	if _buffered_parry and not _player.is_stunned():
		_start_parry()
		return
	if not _player.is_stunned():
		_run_wanted_input()


func _hit_cleave(damage: float, radius: float) -> void:
	var targets := _enemies.find_in_arc(_player_flat(), _forward_flat(), radius, _lmb("arc_deg"))
	if not targets.is_empty():
		nudge(Vector3(0.012, 0.0, 0.03), Vector3(0.0, -0.06, 0.03)) # die Klinge beißt sich kurz fest
		var push := _lmb("knockback") * (1.6 if combo_step == 2 else 1.0)
		_enemies.hit(targets, damage, push, PackedVector2Array([_player_flat()]), true) # Frontschild halbiert
		_rage().on_damage_dealt(_enemies.last_damage_dealt, "cleave")
		if Settings.extras:
			momentum = mini(momentum + 1, Balance.get_int("sword.momentum.max"))
			if combo_step == 2: # Blutdurst: Der Abschluss der Serie gibt Leben zurück
				_player.health.heal(minf(_lmb("finisher_heal_max"), _lmb("finisher_heal") * targets.size()) * Settings.healing)
	if (combo_step == 2 and Settings.extras) or _has("sword_crescent"):
		_launch_crescent()
	if combo_step == 2:
		_summon_phantoms()
	if _has("sword_echo"):
		_echoes.append({"left": _transform("sword_echo.delay"), "damage": damage * _transform("sword_echo.damage_factor"), "radius": radius})


## Sichelwelle (Fabi 2026-12-28: Das Schwert soll so viel können wie der Hammer): Der dritte Schwung
## schickt eine breite Klinge aus Licht durch die Menge.
func _launch_crescent() -> void:
	crescents += 1
	acted.emit("crescent")
	waves.launch({
		"kind": "crescent", "arc": 360.0 if _has("fusion_moonstorm") else Balance.get_float("sword.crescent.arc_deg"),
		"range": Balance.get_float("sword.crescent.range") + _card("cleave_radius"), "speed": Balance.get_float("sword.crescent.speed"),
		"damage": lmb_damage() * Balance.get_float("sword.crescent.damage_factor") * (1.0 + _transform("sword_crescent.boost")),
		"knockback": Balance.get_float("sword.crescent.knockback"), "stun": Balance.get_float("sword.crescent.stun"),
		"steal": "cleave", "color": Balance.get_color("sword.crescent.color"),
	})


## Phantom Blades: Geisterklingen schweben neben ihm und suchen sich dann selbst ihre Opfer.
func _summon_phantoms() -> void:
	if not _has("sword_phantoms"):
		return
	acted.emit("phantoms")
	ghosts.summon_fan(Ghosts.Kind.BLADE, int(_transform("sword_phantoms.count")), _ghost_values("sword_phantoms"))


## Werte für einen Geist aus transforms.<id>, Schaden schon mit Geschenk und Rage.
func _ghost_values(id: String) -> Dictionary:
	var delay := "transforms.%s.delay" % id
	return {"damage": _damage(_transform(id + ".damage")), "speed": _transform(id + ".speed"), "reach": _transform(id + ".reach"),
		"stun": _transform(id + ".stun"), "delay": Balance.get_float(delay) if Balance.has_value(delay) else 0.4}


## Vengeful Souls: Aus einem Toten steigt eine Seele auf und jagt den Nächsten (ruft KillPowers).
func release_soul(at: Vector2) -> void:
	ghosts.summon(Ghosts.Kind.SOUL, Vector3(at.x, 1.0, at.y), _ghost_values("souls"), Vector3(0.0, 1.6, 0.0))


## Echo Blade: Der Geist der Klinge trifft kurz danach noch einmal, rundherum im selben Bogen.
func _update_echoes(delta: float) -> void:
	for k in range(_echoes.size() - 1, -1, -1):
		var echo := _echoes[k]
		echo["left"] -= delta
		if echo["left"] > 0.0:
			continue
		_echoes.remove_at(k)
		acted.emit("echo")
		var targets := _enemies.find_in_arc(_player_flat(), _forward_flat(), echo["radius"], _lmb("arc_deg"))
		if not targets.is_empty():
			echo_hits += targets.size()
			_enemies.hit(targets, echo["damage"], 0.4, PackedVector2Array([_player_flat()]), true)
			_rage().on_damage_dealt(_enemies.last_damage_dealt, "cleave")


# --- Parade und Konter (Leertaste) ---

## Leertaste gedrückt. Parieren geht fast immer sofort (Fabi 2026-12-28): Ein eigener Schlag bricht ab
## (der Schwerthieb trifft dabei noch), der fliegende Schild ist sofort wieder in der Hand. Während
## Dash, Sprung und Konter wartet die Parade bis zum Ende, sie geht nie verloren. Nur in der Ulti nicht.
func _request_parry() -> void:
	if special.is_away():
		special.recall()
	elif is_weapon_away():
		_moves.call("recall")
	match _state:
		State.READY:
			_start_parry()
		State.SWINGING:
			if _countering or _player.is_dashing():
				_buffered_parry = true
				return
			if _pending_hit.is_valid() and weapon == "schwert":
				_pending_hit.call()
			_start_parry()
		State.THRUSTING:
			if _player.is_dashing() or is_airborne():
				_buffered_parry = true
			else:
				_start_parry()
		State.SPECIAL:
			_buffered_parry = true
		State.PARRY_RECOVER:
			_buffered_parry = true


func _start_parry() -> void:
	_pending_hit = Callable()
	_clear_wants()
	_countering = false
	_state = State.PARRYING
	_parry_left = Balance.get_float("parry.window") * _player.favor.parry_window_factor() # Geschenk "Trauben"
	if weapon == "schild":
		_parry_left *= Balance.get_float("shield.parry_window_factor") # Parade mit Schild ist stärker
	_stance_left = _parry_left
	var incoming := _enemies.get_incoming_time(_player_flat())
	if incoming > 0.0:
		_parry_left = maxf(_parry_left, minf(incoming, Balance.get_float("parry.hold_max")) + 0.1)
	_play(_anim("parry"), 0.03)
	acted.emit("parry")
	_enemies.parry_glowing(_player_flat()) # wer jetzt golden leuchtet, ist sofort pariert


## Druckwelle einer gelungenen Parade: Wer ganz nah steht, ist betäubt und bricht seinen Angriff ab.
## So kommt nach der Parade nicht gleich der nächste Schlag, und der Konter findet Opfer.
func _parry_pulse() -> void:
	_pulse_pending = false
	_enemies.roar(_player_flat(), Balance.get_float("parry.pulse_radius"), Balance.get_float("parry.pulse_push"), Balance.get_float("parry.pulse_stun"))


## Nichts pariert: ganz kurze Erholung ohne Angriff, etwas langsamer. Wartet noch ein Konter, entfällt sie.
func _fail_parry() -> void:
	if _counter_left > 0.0:
		_state = State.READY
		_play(_anim("rest"), 0.12)
		return
	_state = State.PARRY_RECOVER
	acted.emit("parry_fail")
	_parry_recover_left = Balance.get_float("parry.fail_recover")
	_play(_anim("rest"), _parry_recover_left) # Waffe sinkt langsam zurück


## Konter (LMB nach einer Parade): ein gewaltiger Hieb auf den nächsten Betäubten vorne, dazu die
## goldene Welle, die durch alle dahinter läuft. Steht keiner da, kommt trotzdem die Welle.
## Kurzer Ausfallschritt zu ihm hin (höchstens lunge_max, nie in ihn hinein), unverwundbar bis zum Ende.
func _try_counter() -> bool:
	var target := _enemies.find_stunned_in_front(_player_flat(), _forward_flat(), Balance.get_float("sword.counter.reach"), Balance.get_float("sword.counter.arc_deg"))
	_counter_left = 0.0
	_parry_left = 0.0
	counters += 1
	_counter_kills = 0
	var id := _enemies.get_ids()[target] if target >= 0 else -1
	var speed := _rage().attack_speed()
	_start_swing(_anim("counter"), Balance.get_float("sword.counter.duration") / speed, Balance.get_float("sword.counter.hit_time") / speed, _hit_counter.bind(id))
	_countering = true
	if target < 0:
		return true
	var offset := _enemies.get_positions()[target] - _player_flat()
	var contact := Balance.get_float("player.body_radius") + _enemies.get_radius(target) + Balance.get_float("steering.contact_gap")
	var lunge_max := Balance.get_float("sword.counter.lunge_max")
	if target == _enemies.get_boss_index():
		lunge_max += EnemyManager.COUNTER_BONUS
	var lunge := clampf(offset.length() - contact, 0.0, lunge_max)
	if lunge > 0.05:
		_player.start_dash(Vector3(offset.x, 0.0, offset.y), lunge, Balance.get_float("sword.counter.lunge_speed"))
	return true


## Der Riese kniet (seine Haltung ist gebrochen): Der nächste Linksklick aus der Nähe ist der Gnadenstoß.
func _try_execute() -> bool:
	if not _enemies.can_execute_boss():
		return false
	var offset := _enemies.get_positions()[_enemies.get_boss_index()] - _player_flat()
	if offset.length() > Balance.get_float("giant.execute.reach") or absf(_forward_flat().angle_to(offset)) > 1.3:
		return false
	executions += 1
	_start_swing(_anim("counter"), Balance.get_float("giant.execute.duration"), Balance.get_float("giant.execute.hit_time"), _hit_execution)
	_countering = true
	var contact := Balance.get_float("player.body_radius") + _enemies.get_radius(_enemies.get_boss_index()) + 0.5
	var lunge := minf(offset.length() - Balance.get_float("giant.execute.distance"), 3.0) # nah dran, aber nicht in ihm drin
	if lunge > 0.05:
		_player.start_dash(Vector3(offset.x, 0.0, offset.y), lunge, lunge / (Balance.get_float("giant.execute.hit_time") * 0.8))
	return true


func _hit_execution() -> void:
	acted.emit("execute")
	_enemies.execute_boss(counter_damage(Balance.get_float("sword.counter.damage")))
	_rage().on_damage_dealt(_enemies.last_damage_dealt * 0.2, "counter")


func _hit_counter(id: int) -> void:
	acted.emit("counter_hit")
	var index := _enemies.index_of_id(id)
	if index >= 0 and index == _enemies.get_boss_index():
		_enemies.shake_boss(Balance.get_float("giant.stance.counter"))
	if index >= 0:
		_counter_kills += _enemies.hit(PackedInt32Array([index]), counter_damage(Balance.get_float("sword.counter.damage")), Balance.get_float("sword.counter.knockback"), PackedVector2Array([_player_flat()]))
		_rage().on_damage_dealt(_enemies.last_damage_dealt, "counter")
	# Die goldene Welle. Karte "Art of the Counter": rundherum statt nur nach vorne.
	waves.launch({
		"kind": "counter",
		"arc": 360.0 if _has("counter_art") else Balance.get_float("sword.counter.wave.arc_deg"),
		"range": Balance.get_float("sword.counter.wave.range"),
		"speed": Balance.get_float("sword.counter.wave.speed"),
		"damage": counter_damage(Balance.get_float("sword.counter.wave.damage")) * (1.0 + _transform("counter_art.boost")),
		"knockback": Balance.get_float("sword.counter.wave.knockback"),
		"stun": Balance.get_float("sword.counter.wave.stun"),
		"steal": "counter_wave",
		"hit": {id: true},
	})


## Schaden des Konters mit der Karte Riposte (counter_damage): Am Anfang braucht ein Rekrut zwei Konter.
func counter_damage(base: float) -> float:
	return _damage(base) * (1.0 + _card("counter_damage"))


func _on_wave_finished(wave: Dictionary) -> void:
	if wave["kind"] != "counter":
		return
	counter_wave_hits += int(wave["hits"])
	countered.emit(_counter_kills + int(wave["kills"]))


## Hitstop: Das Spiel friert ganz kurz fast ein (Treffer fühlt sich wuchtig an). Höchstens einmal pro
## hitstop_min_gap, damit eine Horden-Parade nicht fünfmal hintereinander einfriert.
## Ablauf bei zwei Bremsen gleichzeitig: Nur die letzte gibt das Tempo wieder frei (_stop_number).
func _hitstop() -> void:
	hitstop(Balance.get_float("parry.hitstop"), Balance.get_float("parry.hitstop_time_scale"))


## Das Spiel läuft "seconds" lang (echte Zeit) nur mit "time_scale".
func hitstop(seconds: float, time_scale: float) -> void:
	var now := Time.get_ticks_msec()
	if now - _last_hitstop_ms < int(Balance.get_float("parry.hitstop_min_gap") * 1000.0):
		return
	_last_hitstop_ms = now
	Engine.time_scale = time_scale
	_stop_number += 1
	var mine := _stop_number
	# Der Timer läuft in echter Zeit (ignore_time_scale) und auch im Pausenmenü.
	var timer := get_tree().create_timer(seconds, true, false, true)
	timer.timeout.connect(func() -> void:
		if mine == _stop_number:
			Engine.time_scale = 1.0)


# --- Rechtsklick ---

## Startet den RMB der Waffe, wenn die Abklingzeit um ist. Schwert: Stoß-Dash durch die Menge.
func _try_rmb() -> bool:
	if is_weapon_away() or not cooldowns.is_ready("rmb"):
		return false
	_consume("thrust")
	cooldowns.start("rmb", rmb_cooldown())
	_state = State.THRUSTING
	acted.emit("leap" if weapon == "hammer" else "dash")
	if _has("knives"):
		_throw_knives()
	if _moves != null:
		_moves.call("start_rmb") # Schildansturm bzw. Hammersprung
		return true
	# Karten "Thrust Distance" und "Thrust Damage". Das Tempo bleibt, der Dash dauert also etwas länger.
	var distance := _rmb("distance") * (1.0 + _card("thrust_distance"))
	var speed := _rmb("speed")
	_thrust_damage = _damage(_rmb("damage")) * (1.0 + _card("thrust_damage"))
	_thrust_direction = _forward_flat().normalized()
	_thrust_hit.clear()
	_thrust_from = _player_flat()
	_thrust_kills = 0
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
			if Settings.extras:
				_late_cuts.append({"left": _rmb("cut_delay"), "from": _thrust_from, "to": _player_flat()})
			if _has("sword_whirl"):
				_whirl()
		if _buffered_parry and not _player.is_stunned():
			_start_parry() # Leertaste kam während des Dashs
			return
		_thrust_recover -= delta
		if _thrust_recover > 0.0:
			return
	_state = State.READY
	_play(_anim("rest"), ANIMATION_BLEND)
	if _player.is_stunned():
		return
	if _buffered_parry:
		_start_parry()
		return
	_run_wanted_input()


## Fan of Knives (Fabi 2026-12-29, aus dem alten Kettenmesser gerettet): Jeder Rechtsklick schleudert
## Messer in alle Richtungen. Sie laufen als Ring nach außen (ShockWaves).
func _throw_knives() -> void:
	acted.emit("knives")
	waves.launch({"kind": "knives", "arc": 360.0, "range": _transform("knives.range"), "speed": _transform("knives.speed"), "count": int(_transform("knives.count")),
		"damage": _damage(_transform("knives.damage")), "knockback": 0.4, "stun": 0.15, "steal": "special"})


## Einen Augenblick nach dem Stoß öffnen sich die Schnitte auf der ganzen Bahn.
func _update_late_cuts(delta: float) -> void:
	for k in range(_late_cuts.size() - 1, -1, -1):
		var late := _late_cuts[k]
		late["left"] -= delta
		if late["left"] > 0.0:
			continue
		_late_cuts.remove_at(k)
		var from: Vector2 = late["from"]
		var to: Vector2 = late["to"]
		var way := to - from
		if way.length() < 0.5:
			continue
		acted.emit("late_cut")
		var steps := maxi(3, int(way.length() / 1.3))
		for s in steps:
			var middle := from + way * (s + 0.5) / steps
			var across := way.normalized().rotated(randf_range(0.5, 1.2) * (1.0 if s % 2 == 0 else -1.0)) * randf_range(1.5, 2.2)
			var height := randf_range(0.8, 1.6)
			var tilt := randf_range(-0.6, 0.6)
			cut.emit(Vector3(middle.x - across.x, height - tilt, middle.y - across.y), Vector3(middle.x + across.x, height + tilt, middle.y + across.y), 0.8)
		strike(_enemies.find_near_segment(from, to, _rmb("cut_width")), _damage(_rmb("cut_damage")) * (1.0 + _card("thrust_damage")), 0.1, 0.25, "thrust", from)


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
	_thrust_kills += _enemies.hit(targets, _thrust_damage, _rmb("side_push"), origins)
	if _has("sword_rush") and _thrust_kills >= int(_transform("sword_rush.kills")) and not cooldowns.is_ready("rmb"):
		cooldowns.finish("rmb") # Karte Bloodrush: gleich noch einmal
		rushes += 1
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

## Ulti-Teil der Waffe in der Hand: Schild und Hammer in ihren Moves, das Schwert in SwordUlt.
func _ult_handler() -> RefCounted:
	return _moves if _moves != null else _sword_ult


## Startet die Ulti, wenn die Abklingzeit um ist und sie gerade geht.
func _try_ult() -> bool:
	if is_weapon_away() or not cooldowns.is_ready("ult"):
		return false
	var handler := _ult_handler()
	if not bool(handler.call("can_ult")):
		return false
	_consume("ultimate")
	cooldowns.start("ult", ult_cooldown())
	ults += 1
	_parry_left = 0.0
	_state = State.ULTING
	acted.emit("ult")
	handler.call("start_ult")
	return true


func _update_ult(delta: float) -> void:
	if bool(_ult_handler().call("update_ult", delta)):
		return
	_ult_invulnerable = false
	_state = State.READY
	_play(_anim("rest"), ANIMATION_BLEND)
	if not _player.is_stunned():
		_run_wanted_input()


# --- Besonderer Angriff (R) ---

## Startet den Angriff auf R, wenn man einen hat, er bereit ist und die Waffe in der Hand liegt.
func _try_special() -> bool:
	if special.current().is_empty() or is_weapon_away() or not cooldowns.is_ready("special"):
		return false
	_consume("special")
	cooldowns.start("special", special.cooldown())
	begin_special()
	special.start()
	return true


## Ab jetzt bestimmt der besondere Angriff, was der Körper tut.
func begin_special() -> void:
	_pending_hit = Callable()
	_countering = false
	_parry_left = 0.0
	_state = State.SPECIAL


func _update_special(delta: float) -> void:
	if special.update(delta):
		return
	_state = State.READY
	_play(_anim("rest"), 0.12)
	if _player.is_stunned():
		return
	if _buffered_parry:
		_start_parry()
		return
	_run_wanted_input()


# --- Sprungschlag (Verwandlungs-Karte sword_leap) ---

## Sprung zum Punkt unter dem Fadenkreuz (höchstens max_distance), Schockwelle bei der Landung.
func _start_leap() -> void:
	var here := _player.global_position
	var goal := get_leap_target(_transform("sword_leap.max_distance"))
	var offset := Vector2(goal.x - here.x, goal.z - here.z)
	var distance := offset.length()
	var time := maxf(_transform("sword_leap.min_time"), distance / _transform("sword_leap.speed"))
	if distance > 0.05:
		_player.start_dash(Vector3(offset.x, 0.0, offset.y), distance, distance / time)
	_player.hop(time)
	var damage := _damage(_transform("sword_leap.damage")) * (1.0 + _card("cleave_damage"))
	var recover := _transform("sword_leap.recover_time") / attack_speed()
	leaps += 1
	next_combo_step()
	_start_swing("leap", time + recover, time, _land_leap.bind(damage))


## Zielpunkt eines Sprungs auf dem Boden (Sprungschlag, Hammersprung): unter dem Fadenkreuz, höchstens
## max_distance weit. Schaut man nach oben oder zu weit, springt man max_distance geradeaus.
func get_leap_target(max_distance: float) -> Vector3:
	var here := _player.global_position
	var flat := _forward_flat().normalized()
	var goal := here + Vector3(flat.x, 0.0, flat.y) * max_distance
	var ray := _rig.get_aim_ray()
	var origin: Vector3 = ray["origin"]
	var direction: Vector3 = ray["direction"]
	if direction.y < -0.001:
		var on_floor := origin + direction * (-origin.y / direction.y) # der Boden liegt bei 0, auch wenn er gerade fliegt
		var offset := Vector2(on_floor.x - here.x, on_floor.z - here.z)
		if offset.length() <= max_distance:
			goal = Vector3(on_floor.x, 0.0, on_floor.z)
	return goal


func _land_leap(damage: float) -> void:
	acted.emit("land")
	if combo_step == 2:
		_summon_phantoms()
	var center := _player_flat()
	var radius := _transform("sword_leap.radius")
	var targets := _enemies.find_in_circle(center, radius)
	show_ring(radius)
	if targets.is_empty():
		return
	_enemies.hit(targets, damage, _transform("sword_leap.knockback"), PackedVector2Array([center]))
	_rage().on_damage_dealt(_enemies.last_damage_dealt, "cleave")
	leap_hits += targets.size()
	if _has("sword_crescent"):
		_launch_crescent()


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

## Trifft diese Gegner: Schaden, Rückstoß weg von "origin", Betäubung, Lebensraub im Rage (steal =
## Name aus rage.lifesteal). Gibt zurück, wie viele es waren.
func strike(targets: PackedInt32Array, damage: float, knockback: float, stun: float, steal: String, origin: Vector2) -> int:
	last_kills = 0
	if targets.is_empty():
		return 0
	var ids := _enemies.get_ids()
	var struck: Array[int] = []
	for i in targets:
		struck.append(ids[i])
	last_kills = _enemies.hit(targets, damage, knockback, PackedVector2Array([origin]))
	_rage().on_damage_dealt(_enemies.last_damage_dealt, steal)
	if stun > 0.0:
		for id in struck:
			_enemies.stun(_enemies.index_of_id(id), stun, origin)
	return struck.size()


## Dasselbe für alle im Umkreis von "center".
func strike_circle(center: Vector2, radius: float, damage: float, knockback: float, stun: float, steal: String, origin: Vector2) -> int:
	return strike(_enemies.find_in_circle(center, radius), damage, knockback, stun, steal, origin)


## Wen trifft der nächste Blitz oder Schnitt? Den, der bisher am seltensten dran war ("struck": id ->
## wie oft), damit am Ende jeder im Umkreis etwas abbekommt. −1 = keiner da.
func pick_victim(center: Vector2, radius: float, struck: Dictionary) -> int:
	var found := _enemies.find_in_circle(center, radius)
	if found.is_empty():
		return -1
	var ids := _enemies.get_ids()
	var best := -1
	var least := 1000000
	var offset := randi() % found.size()
	for k in found.size():
		var i := found[(k + offset) % found.size()]
		var count: int = struck.get(ids[i], 0)
		if count < least:
			least = count
			best = i
			if count == 0:
				break
	struck[ids[best]] = least + 1
	return best


## Hat der Spieler die Verwandlungs-Karte "id"?
func _has(id: String) -> bool:
	return _player.upgrades != null and _player.upgrades.has(id)


## Wert einer Fähigkeit aus balance.json (transforms.<pfad>), mit dem Zuwachs ihrer Stufe.
func _transform(path: String) -> float:
	return _player.upgrades.transform(path)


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
	for model in ["Sword", "Shield", "Hammer"]:
		($Pivot.get_node(model) as Node3D).visible = model == _w["model"] and not is_weapon_away() and not special.surfing
	_right_hand.position = _w["right_hand"]
	_left_hand.position = _w["left_hand"] if not special.is_away() else Vector3(-0.34, -0.42, 0.12) # geworfen: nur die rechte Hand ruft sie zurück
	if special.surfing: # er steht auf dem Schild, die Arme halten das Gleichgewicht
		_right_hand.position = Vector3(0.44, 0.0, 0.05)
		_left_hand.position = Vector3(-0.44, 0.0, 0.05)
	_blade_material = ($Pivot.get_node(_w["glow"]) as MeshInstance3D).get_surface_override_material(0)


## Die Waffe ist zurück in der Hand (ruft ShieldMoves und Signature). Wartende Eingaben
## (Klick, solange die Waffe flog) gehen sofort los, LMB halten wirft gleich wieder.
func _on_weapon_back() -> void:
	_show_model()
	nudge(Vector3(0.02, -0.02, 0.12), Vector3(0.12, 0.05, -0.08)) # der Fang zieht den Arm zurück
	if _state != State.READY:
		return
	if not _player.is_stunned():
		_run_wanted_input()
		if _state != State.READY:
			return
	_play(_anim("rest"), 0.12)


## Die Waffe verlässt die Hand (Wurf).
func _on_weapon_thrown() -> void:
	_show_model()


## Spielt eine Animation so schnell ab, dass sie genau "duration" Sekunden dauert.
func _play_stretched(animation_name: String, duration: float, blend := ANIMATION_BLEND) -> void:
	_play(animation_name, blend)
	_animation.speed_scale = _animation.get_animation(animation_name).length / duration


## Spielt eine Animation immer von vorne. Läuft genau diese gerade noch, macht play() allein nichts: Sie
## liefe einfach aus. Genau das war der "Luftschwung" (Fabi 2026-12-28): Der zweite Schwung begann einen
## Takt, bevor der erste ganz fertig war, und wurde nicht gezeigt.
func _play(animation_name: String, blend: float) -> void:
	if _animation.current_animation == animation_name:
		_animation.stop(true)
	_animation.play(animation_name, blend)
	_animation.seek(0.0)
	_animation.speed_scale = 1.0


## Die Waffe glüht: golden und pulsierend, solange der Konter bereit ist, rot im Rage.
func _update_glow() -> void:
	var level := 0.0
	var color := Balance.get_color("look.counter_glow_color")
	if _counter_left > 0.0 or _countering:
		level = 0.75 + 0.25 * sin(Time.get_ticks_msec() * 0.03)
	elif _player != null and _rage().is_active():
		level = 0.55 + 0.15 * sin(Time.get_ticks_msec() * 0.012)
		color = Balance.get_color("look.rage_glow_color")
	if color != _glow_color:
		_glow_color = color
	_blade_material.emission = color
	_blade_material.emission_energy_multiplier = level * _glow_max


## Die Waffe hängt lebendig in der Hand: Sie zieht beim Umschauen leicht nach, wippt beim Laufen und
## sackt bei einer Landung kurz durch. Nur Optik, in den alten Checks aus.
func _update_sway(delta: float) -> void:
	if _player == null or not Settings.extras:
		return
	var look := Vector2(_rig.get_yaw(), _rig.get_pitch())
	var turned := Vector2(wrapf(look.x - _last_look.x, -PI, PI), look.y - _last_look.y)
	_last_look = look
	_sway += turned * Balance.get_float("look.sway_amount")
	_sway = _sway.limit_length(Balance.get_float("look.sway_max")) * exp(-delta * 9.0)
	var speed := Vector2(_player.velocity.x, _player.velocity.z).length()
	var walking := clampf(speed / 6.0, 0.0, 1.0) if _player.is_on_floor() and not _player.is_dashing() else 0.0
	_bob += delta * 8.6 * maxf(walking, 0.12)
	var size := Balance.get_float("look.bob_amount") * maxf(walking, 0.18)
	_land_dip = move_toward(_land_dip, 0.0, delta * 0.55)
	# Feder im Arm, in kleinen Schritten gerechnet, damit sie bei wenig Bildern ruhig bleibt.
	var left := minf(delta, 0.1)
	while left > 0.0:
		var step := minf(left, 0.008)
		_spring_speed += (-_spring * 260.0 - _spring_speed * 20.0) * step
		_spring += _spring_speed * step
		_twist_speed += (-_twist * 230.0 - _twist_speed * 18.0) * step
		_twist += _twist_speed * step
		left -= step
	position = _base_position + _spring + Vector3(_sway.x + sin(_bob) * size, -_sway.y - absf(cos(_bob)) * size * 0.8 - _land_dip, 0.0)
	rotation = _twist + Vector3(-_sway.y * 0.6, _sway.x * 0.5, _sway.x * 0.8 + sin(_bob) * size * 0.6)


## Stößt die Waffe in der Hand an: "push" in Metern, "turn" im Bogenmaß (so weit schwingt sie etwa aus).
func nudge(push: Vector3, turn := Vector3.ZERO) -> void:
	if Settings.extras:
		_spring_speed += push * 26.0
		_twist_speed += turn * 24.0


## Wucht einer Landung oder eines schweren Schlags: Arme sacken kurz durch.
func dip(amount: float) -> void:
	_land_dip = maxf(_land_dip, amount)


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
