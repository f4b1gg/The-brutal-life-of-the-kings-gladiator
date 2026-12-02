class_name Sword
extends Node3D
## Zweihandschwert mit sichtbaren Händen (KONZEPT §3, Meilenstein M2).
##   LMB kurz   = Tap-Schlag: Einzelziel, kostet nie Ausdauer
##   LMB halten = Cleave: ab 0,6 s aufgeladen, voll nach 1,2 s, trifft alle im Bogen vorne, kostet Ausdauer
##   RMB        = Stoß-Dash: halten lädt auf (Schwert zurückziehen), Loslassen = Stich nach vorne,
##                die Wucht reißt den Gladiator mit. Je länger geladen, desto weiter und stärker.
##                Tippen geht immer (kurz und schwach, gleiche Ausdauer). Hält am ersten Gegner an
##                und trifft nur ihn. Keine Unverwundbarkeit (Parade statt Ausweichen, ENTSCHEIDUNGEN).
## Die Bewegungen sind Keyframe-Animationen im AnimationPlayer (KONZEPT §9). Die Spielwerte
## (Schaden, Zeiten) kommen aus balance.json, die Animationen werden auf diese Zeiten gestreckt.
## Ruhehaltung: beidhändig auf der rechten Schulter, die Spitze ragt oben rechts aus dem Bild.

enum State { READY, CHARGING, SWINGING, THRUST_CHARGING, THRUSTING }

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
var _thrust_cooldown := 0.0
var _thrust_damage := 0.0
var _thrust_direction := Vector2.ZERO
var _thrust_landed := false
var _thrust_recover := 0.0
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
	_thrust_cooldown = 0.0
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


func get_thrust_cooldown() -> float:
	return _thrust_cooldown


func can_afford_cleave() -> bool:
	return _stamina.has(Balance.get_float("sword.cleave.stamina_cost"))


func can_afford_thrust() -> bool:
	return _stamina.has(Balance.get_float("sword.thrust.stamina_cost"))


func _physics_process(delta: float) -> void:
	if _player == null:
		return
	_thrust_cooldown = maxf(0.0, _thrust_cooldown - delta)
	match _state:
		State.READY:
			if Input.is_action_just_pressed("thrust"):
				_try_start_thrust()
			elif Input.is_action_just_pressed("attack"):
				_start_charging()
		State.CHARGING:
			_update_charging(delta)
		State.SWINGING:
			_update_swinging(delta)
		State.THRUST_CHARGING:
			_update_thrust_charging(delta)
		State.THRUSTING:
			_update_thrusting(delta)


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
	_hold_time += delta
	if not _charge_shown and _hold_time >= Balance.get_float("sword.cleave.show_charge_after"):
		_charge_shown = true
		_animation.play("charge", ANIMATION_BLEND)
		_animation.speed_scale = 1.0
	# Die Klinge glüht auf, sobald der Cleave möglich ist. Ohne genug Ausdauer bleibt sie dunkel.
	_set_glow(_charge_level() if can_afford_cleave() and _hold_time >= Balance.get_float("sword.cleave.min_hold") else 0.0)


func _release_charge() -> void:
	_set_glow(0.0)
	_charge_shown = false
	var cost := Balance.get_float("sword.cleave.stamina_cost")
	if _hold_time >= Balance.get_float("sword.cleave.min_hold") and _stamina.try_spend(cost):
		var level := _charge_level()
		var damage := lerpf(Balance.get_float("sword.cleave.damage_min"), Balance.get_float("sword.cleave.damage_max"), level)
		var radius := lerpf(Balance.get_float("sword.cleave.radius_min"), Balance.get_float("sword.cleave.radius_max"), level)
		_start_swing("cleave", Balance.get_float("sword.cleave.duration"), Balance.get_float("sword.cleave.hit_time"), _hit_cleave.bind(damage, radius))
	else:
		# Zu kurz gehalten oder zu wenig Ausdauer: Es wird ein normaler Tap-Schlag (der geht immer).
		_do_tap()


## 0 = gerade erst aufgeladen (0,6 s), 1 = voll (1,2 s).
func _charge_level() -> float:
	var min_hold := Balance.get_float("sword.cleave.min_hold")
	var full_hold := Balance.get_float("sword.cleave.full_hold")
	return clampf((_hold_time - min_hold) / (full_hold - min_hold), 0.0, 1.0)


func _do_tap() -> void:
	_start_swing("tap", Balance.get_float("sword.tap.interval"), Balance.get_float("sword.tap.hit_time"), _hit_tap)


func _start_swing(animation_name: String, duration: float, hit_time: float, on_hit: Callable) -> void:
	_state = State.SWINGING
	_swing_time = 0.0
	_swing_duration = duration
	_hit_time = hit_time
	_pending_hit = on_hit
	_buffered_tap = false
	_buffered_thrust = false
	_play_stretched(animation_name, duration)


func _update_swinging(delta: float) -> void:
	_swing_time += delta
	if _pending_hit.is_valid() and _swing_time >= _hit_time:
		var on_hit := _pending_hit
		_pending_hit = Callable()
		on_hit.call()
	# Klicks während des Schlags merken, damit schnelles Klicken nicht verloren geht.
	# Auch RMB: Cleave → Stoß soll als Kombo gehen (vorher wurde RMB hier verschluckt).
	if Input.is_action_just_pressed("attack"):
		_buffered_tap = true
	if Input.is_action_just_pressed("thrust"):
		_buffered_thrust = true
	if _swing_time < _swing_duration:
		return
	_state = State.READY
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
		_enemies.hit(PackedInt32Array([target]), Balance.get_float("sword.tap.damage"), Balance.get_float("sword.tap.knockback"), PackedVector2Array([_player_flat()]))


func _hit_cleave(damage: float, radius: float) -> void:
	var targets := _enemies.find_in_arc(_player_flat(), _forward_flat(), radius, Balance.get_float("sword.cleave.arc_deg"))
	if not targets.is_empty():
		_enemies.hit(targets, damage, Balance.get_float("sword.cleave.knockback"), PackedVector2Array([_player_flat()]))


# --- Stoß-Dash (RMB) ---

## Startet das Aufladen, wenn die Abklingzeit vorbei ist und die Ausdauer reicht.
func _try_start_thrust() -> bool:
	if _thrust_cooldown > 0.0 or not can_afford_thrust():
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
	_hold_time += delta
	if not _charge_shown and _hold_time >= Balance.get_float("sword.thrust.show_charge_after"):
		_charge_shown = true
		# Das Zurückziehen ist genau dann fertig, wenn der Stoß voll aufgeladen ist.
		_play_stretched("thrust_charge", Balance.get_float("sword.thrust.full_hold") - Balance.get_float("sword.thrust.show_charge_after"))
	_set_glow(_thrust_level())


## 0 = getippt, 1 = voll aufgeladen.
func _thrust_level() -> float:
	return clampf(_hold_time / Balance.get_float("sword.thrust.full_hold"), 0.0, 1.0)


func _release_thrust() -> void:
	_set_glow(0.0)
	_charge_shown = false
	if not _stamina.try_spend(Balance.get_float("sword.thrust.stamina_cost")):
		_state = State.READY
		_animation.play("rest", ANIMATION_BLEND)
		return
	var level := _thrust_level()
	var distance := lerpf(Balance.get_float("sword.thrust.distance_min"), Balance.get_float("sword.thrust.distance_max"), level)
	var speed := Balance.get_float("sword.thrust.speed")
	_thrust_damage = lerpf(Balance.get_float("sword.thrust.damage_min"), Balance.get_float("sword.thrust.damage_max"), level)
	_thrust_direction = _forward_flat().normalized()
	_thrust_landed = false
	_thrust_recover = Balance.get_float("sword.thrust.recover_time")
	_thrust_cooldown = Balance.get_float("sword.thrust.cooldown")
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


# --- Hilfen ---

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
