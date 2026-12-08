class_name Sword
extends Node3D
## Zweihandschwert mit sichtbaren Händen (KONZEPT §3, Meilenstein M2).
##   LMB kurz   = Tap-Schlag: Einzelziel, kostet nie Ausdauer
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
## Schaden: Werte aus balance.json mal player_damage der Test-Spielphase (Settings.phase).
## Rage (scripts/player/rage.gd): schneller schlagen, schneller laden, jeder Treffer meldet den
## verursachten Schaden an die Rage (Lebensraub).
## Level-up-Karten (M5, Player.upgrades): "Tap Speed" (tap_speed()), "Cleave Radius", "Cleave Damage".
## Die Bewegungen sind Keyframe-Animationen im AnimationPlayer (KONZEPT §9). Die Spielwerte
## (Schaden, Zeiten) kommen aus balance.json, die Animationen werden auf diese Zeiten gestreckt.
## Ruhehaltung: beidhändig auf der rechten Schulter, die Spitze ragt oben rechts aus dem Bild.

enum State { READY, CHARGING, SWINGING, THRUST_CHARGING, THRUSTING, PARRYING, PARRY_RECOVER }

## Eine Parade hat geklappt (für später: Frustration +5 %, Gunst +5, KONZEPT §3).
signal parried

const ANIMATION_BLEND := 0.05

@onready var _animation: AnimationPlayer = $AnimationPlayer
@onready var _right_hand: Node3D = $Pivot/RightHand
@onready var _left_hand: Node3D = $Pivot/LeftHand
@onready var _right_arm: Node3D = $RightArm
@onready var _left_arm: Node3D = $LeftArm
@onready var _right_shoulder: Node3D = $RightShoulder
@onready var _left_shoulder: Node3D = $LeftShoulder

var _state := State.READY
var _player: Player
var _rig: CameraRig
var _enemies: EnemyManager
var _stamina: Stamina

var _hold_time := 0.0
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
var _parry_left := 0.0 # Restzeit des Parierfensters
var _counter_left := 0.0 # Restzeit des Konterfensters
var _parry_recover_left := 0.0 # Restzeit der Fehlparade
var _last_hitstop_ms := -100000
var _countering := false # läuft gerade ein Konter (unverwundbar)?
## Für Tests: erfolgreiche Paraden und ausgeführte Konter seit dem Start.
var parries := 0
var counters := 0
var _blade_material: StandardMaterial3D
var _glow_max: float


func _ready() -> void:
	# Erst nach dem AnimationPlayer rechnen, damit die Unterarme in jedem Bild genau an den Händen hängen.
	process_priority = 10
	_blade_material = ($Pivot/Sword/Blade as MeshInstance3D).get_surface_override_material(0)
	_glow_max = Balance.get_float("look.blade_glow_max_energy")
	_animation.play("rest")
	_apply_viewmodel_fov()
	Settings.changed.connect(_apply_viewmodel_fov)


func setup(player: Player, rig: CameraRig, enemies: EnemyManager, stamina: Stamina) -> void:
	_player = player
	_rig = rig
	_enemies = enemies
	_stamina = stamina


## Neuer Run: alles zurücksetzen.
func reset() -> void:
	_state = State.READY
	_hold_time = 0.0
	_charge_shown = false
	_pending_hit = Callable()
	_buffered_tap = false
	_buffered_thrust = false
	_buffered_parry = false
	_parry_left = 0.0
	_counter_left = 0.0
	_parry_recover_left = 0.0
	_countering = false
	Engine.time_scale = 1.0
	_set_glow(0.0)
	_animation.play("rest")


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
		_animation.play("rest", 0.15)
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


func can_afford_cleave() -> bool:
	return _stamina.has(cleave_cost())


func can_afford_thrust() -> bool:
	return _stamina.has(thrust_cost())


## Ausdauer-Kosten mit den Level-up-Karten "Cleave/Thrust Stamina Cost" (zieht feste Punkte ab).
func cleave_cost() -> float:
	return maxf(0.0, Balance.get_float("sword.cleave.stamina_cost") - _card("cleave_stamina"))


func thrust_cost() -> float:
	return maxf(0.0, Balance.get_float("sword.thrust.stamina_cost") - _card("thrust_stamina"))


func _physics_process(delta: float) -> void:
	if _player == null:
		return
	_parry_left = maxf(0.0, _parry_left - delta)
	_counter_left = maxf(0.0, _counter_left - delta)
	if Input.is_action_just_pressed("parry"):
		_request_parry()
	match _state:
		State.READY:
			if Input.is_action_just_pressed("thrust"):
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


func _process(_delta: float) -> void:
	_place_arm(_right_arm, _right_shoulder.position, to_local(_right_hand.global_position))
	_place_arm(_left_arm, _left_shoulder.position, to_local(_left_hand.global_position))


# --- Tap und Cleave ---

func _start_charging() -> void:
	_state = State.CHARGING
	_hold_time = 0.0
	_charge_shown = false


func _update_charging(delta: float) -> void:
	# RMB während des Aufladens: Cleave abbrechen, Stoß aufladen.
	if Input.is_action_just_pressed("thrust") and _try_start_thrust():
		return
	if not Input.is_action_pressed("attack"):
		_release_charge()
		return
	# Im Rage und mit der Karte "Cleave Charge Speed" lädt der Cleave schneller.
	_hold_time += delta / _rage().charge_factor() * (1.0 + _card("cleave_charge"))
	# Ohne Ausdauer für den Cleave lädt nichts auf (Fabi 2026-12-05). Sonst könnte man ohne Ausdauer
	# im Laufen vorladen und stünde voll geladen da, sobald sie reicht. Der Ring erscheint (rot), die
	# Ladung bleibt am Anfang stehen. Reicht die Ausdauer, beginnt das Laden erst dann, im Stand.
	if not can_afford_cleave():
		_hold_time = minf(_hold_time, Balance.get_float("sword.cleave.show_charge_after"))
	if not _charge_shown and _hold_time >= Balance.get_float("sword.cleave.show_charge_after"):
		_charge_shown = true
		_animation.play("charge", ANIMATION_BLEND)
		_animation.speed_scale = 1.0
	# Die Klinge glüht auf, sobald der Cleave möglich ist. Ohne genug Ausdauer bleibt sie dunkel.
	_set_glow(_charge_level() if can_afford_cleave() and _hold_time >= Balance.get_float("sword.cleave.min_hold") else 0.0)


func _release_charge() -> void:
	_set_glow(0.0)
	_charge_shown = false
	var cost := cleave_cost()
	if _hold_time >= Balance.get_float("sword.cleave.min_hold") and _stamina.try_spend(cost):
		var level := _charge_level()
		var damage := _damage(lerpf(Balance.get_float("sword.cleave.damage_min"), Balance.get_float("sword.cleave.damage_max"), level))
		damage *= 1.0 + _card("cleave_damage") # Level-up-Karte (bewusst schwächer als Einzelziel)
		var radius := lerpf(Balance.get_float("sword.cleave.radius_min"), Balance.get_float("sword.cleave.radius_max"), level)
		radius += _card("cleave_radius") # Level-up-Karte
		var speed := _rage().attack_speed()
		_start_swing("cleave", Balance.get_float("sword.cleave.duration") / speed, Balance.get_float("sword.cleave.hit_time") / speed, _hit_cleave.bind(damage, radius))
	else:
		# Zu kurz gehalten oder zu wenig Ausdauer: Es wird ein normaler Tap-Schlag (der geht immer).
		_do_tap()


## 0 = gerade erst aufgeladen (0,6 s), 1 = voll (1,2 s).
func _charge_level() -> float:
	var min_hold := Balance.get_float("sword.cleave.min_hold")
	var full_hold := Balance.get_float("sword.cleave.full_hold")
	return clampf((_hold_time - min_hold) / (full_hold - min_hold), 0.0, 1.0)


func _do_tap() -> void:
	var speed := tap_speed()
	_start_swing("tap", Balance.get_float("sword.tap.interval") / speed, Balance.get_float("sword.tap.hit_time") / speed, _hit_tap)


## Tempo des Tap-Schlags als Faktor: Rage und die Level-up-Karte "Tap Speed".
func tap_speed() -> float:
	return _rage().attack_speed() * (1.0 + _card("tap_speed"))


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
	if thrust and _try_start_thrust():
		if not Input.is_action_pressed("thrust"):
			_release_thrust() # schon losgelassen: getippter Stoß
		return
	if tap and Input.is_action_pressed("attack"):
		_start_charging()
	elif tap:
		_do_tap()


func _hit_tap() -> void:
	var target := _enemies.find_best_in_front(_player_flat(), _forward_flat(), Balance.get_float("sword.tap.reach"), Balance.get_float("sword.tap.arc_deg"))
	if target >= 0:
		# Nur beim Tap hält der Frontschild des Schildträgers dagegen (halber Schaden von vorne).
		_enemies.hit(PackedInt32Array([target]), tap_damage(), Balance.get_float("sword.tap.knockback"), PackedVector2Array([_player_flat()]), true)
		_rage().on_damage_dealt(_enemies.last_damage_dealt, "tap")


## Schaden eines Tap-Schlags mit Karte "Tap Damage" (Einzelziel-Spielweise: irgendwann ein Schlag pro Kill).
func tap_damage() -> float:
	return _damage(Balance.get_float("sword.tap.damage")) * (1.0 + _card("tap_damage"))


func _hit_cleave(damage: float, radius: float) -> void:
	var targets := _enemies.find_in_arc(_player_flat(), _forward_flat(), radius, Balance.get_float("sword.cleave.arc_deg"))
	if not targets.is_empty():
		_enemies.hit(targets, damage, Balance.get_float("sword.cleave.knockback"), PackedVector2Array([_player_flat()]))
		_rage().on_damage_dealt(_enemies.last_damage_dealt, "cleave")


# --- Parade und Konter (Leertaste) ---

## Leertaste gedrückt. Parieren geht fast immer sofort: Aufladen wird abgebrochen, ein laufender
## Schlag nach seinem Treffer. Nicht während des Dashs, nicht während Parade und Fehlparade.
func _request_parry() -> void:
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
	_animation.play("parry", ANIMATION_BLEND)
	_animation.speed_scale = 1.0


## Nichts pariert: kurze Erholung, kein Angriff, halbes Lauftempo (KONZEPT §3).
func _fail_parry() -> void:
	_state = State.PARRY_RECOVER
	_parry_recover_left = Balance.get_float("parry.fail_recover")
	_animation.play("rest", _parry_recover_left) # Schwert sinkt langsam zurück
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
	_start_swing("counter", Balance.get_float("sword.counter.duration") / speed, Balance.get_float("sword.counter.hit_time") / speed, _hit_counter.bind(id))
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
	if not can_afford_thrust():
		return false
	_set_glow(0.0)
	_state = State.THRUST_CHARGING
	_hold_time = 0.0
	_charge_shown = false
	return true


func _update_thrust_charging(delta: float) -> void:
	if not Input.is_action_pressed("thrust"):
		_release_thrust()
		return
	_hold_time += delta / _rage().charge_factor() # im Rage lädt der Stoß schneller
	if not _charge_shown and _hold_time >= Balance.get_float("sword.thrust.show_charge_after"):
		_charge_shown = true
		# Das Zurückziehen ist genau dann fertig, wenn der Stoß voll aufgeladen ist.
		_play_stretched("thrust_charge", (Balance.get_float("sword.thrust.full_hold") - Balance.get_float("sword.thrust.show_charge_after")) * _rage().charge_factor())
	_set_glow(_thrust_level())


## 0 = getippt, 1 = voll aufgeladen.
func _thrust_level() -> float:
	return clampf(_hold_time / Balance.get_float("sword.thrust.full_hold"), 0.0, 1.0)


func _release_thrust() -> void:
	_set_glow(0.0)
	_charge_shown = false
	if not _stamina.try_spend(thrust_cost()):
		_state = State.READY
		_animation.play("rest", ANIMATION_BLEND)
		return
	var level := _thrust_level()
	# Karten "Thrust Distance" und "Thrust Damage". Das Tempo bleibt, der Dash dauert also etwas länger.
	var distance := lerpf(Balance.get_float("sword.thrust.distance_min"), Balance.get_float("sword.thrust.distance_max"), level) * (1.0 + _card("thrust_distance"))
	var speed := Balance.get_float("sword.thrust.speed")
	_thrust_damage = _damage(lerpf(Balance.get_float("sword.thrust.damage_min"), Balance.get_float("sword.thrust.damage_max"), level)) * (1.0 + _card("thrust_damage"))
	_thrust_direction = _forward_flat().normalized()
	_thrust_landed = false
	_thrust_recover = Balance.get_float("sword.thrust.recover_time") / _rage().attack_speed()
	_buffered_tap = false
	_buffered_thrust = false
	_state = State.THRUSTING
	_player.start_dash(Vector3(_thrust_direction.x, 0.0, _thrust_direction.y), distance, speed)
	_play_stretched("thrust", distance / speed + _thrust_recover)
	_check_thrust_hit() # steht schon jemand direkt vor uns?


func _update_thrusting(delta: float) -> void:
	if Input.is_action_just_pressed("attack"):
		_buffered_tap = true
	if Input.is_action_just_pressed("thrust"):
		_buffered_thrust = true
	if _player.is_dashing():
		_check_thrust_hit()
		return
	_thrust_recover -= delta
	if _thrust_recover > 0.0:
		return
	_state = State.READY
	_animation.play("rest", ANIMATION_BLEND)
	_animation.speed_scale = 1.0
	_run_buffered_input()


## Der Stich trifft den ersten Gegner vor dem Spieler und beendet den Dash dort.
func _check_thrust_hit() -> void:
	if _thrust_landed:
		return
	var reach := Balance.get_float("player.body_radius") + _enemies.get_radius() + Balance.get_float("sword.thrust.hit_reach")
	var target := _enemies.find_best_in_front(_player_flat(), _thrust_direction, reach, Balance.get_float("sword.thrust.hit_arc_deg"))
	if target < 0:
		return
	_thrust_landed = true
	_player.stop_dash()
	_enemies.hit(PackedInt32Array([target]), _thrust_damage, Balance.get_float("sword.thrust.knockback"), PackedVector2Array([_player_flat()]))
	_rage().on_damage_dealt(_enemies.last_damage_dealt, "thrust")


# --- Hilfen ---

## Schaden aus balance.json mal Geschenk "Fleischkeule" mal Rage-Stärke (Karte "RAGE Power", nur im
## Rage). Seit Fabi 2026-12-08 kein allgemeiner Phasen-Faktor mehr: Stärker wird man über die Karten
## der einzelnen Fähigkeiten (Tap, Cleave, Stoß).
func _damage(base: float) -> float:
	return base * _player.favor.damage_factor() * _rage().damage_factor()


## Bonus einer Level-up-Karte (0, solange sie nicht gewählt ist).
func _card(id: String) -> float:
	return _player.upgrades.bonus(id) if _player.upgrades != null else 0.0


func _rage() -> Rage:
	return _player.rage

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
