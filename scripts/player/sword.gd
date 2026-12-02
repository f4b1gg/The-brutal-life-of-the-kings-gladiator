class_name Sword
extends Node3D
## Zweihandschwert mit sichtbaren Händen (KONZEPT §3, Meilenstein M2).
##   LMB kurz     = Tap-Schlag: Einzelziel, kostet nie Ausdauer
##   LMB halten   = Cleave: ab 0,6 s aufgeladen, voll nach 1,2 s, trifft alle im Bogen vorne, kostet Ausdauer
##   RMB          = Wurf geradeaus zum Punkt unter dem Fadenkreuz (ohne Reichweitengrenze), kehrt danach zurück
##   LMB ohne Schwert = Faustschlag
## Die Bewegungen sind Keyframe-Animationen im AnimationPlayer (KONZEPT §9). Die Spielwerte
## (Schaden, Zeiten) kommen aus balance.json, die Animationen werden auf diese Zeiten gestreckt.
## Ruhehaltung: beidhändig auf der rechten Schulter, die Spitze ragt oben rechts aus dem Bild.

enum State { READY, CHARGING, SWINGING, THROWN }

const ANIMATION_BLEND := 0.05

@onready var _animation: AnimationPlayer = $AnimationPlayer
@onready var _pivot: Node3D = $Pivot
@onready var _sword_in_hand: Node3D = $Pivot/Sword
@onready var _right_hand: Node3D = $Pivot/RightHand
@onready var _left_hand: Node3D = $Pivot/LeftHand
@onready var _right_arm: Node3D = $RightArm
@onready var _left_arm: Node3D = $LeftArm
@onready var _right_shoulder: Node3D = $RightShoulder
@onready var _left_shoulder: Node3D = $LeftShoulder

var _state := State.READY
var _player: Node3D
var _rig: CameraRig
var _enemies: EnemyManager
var _stamina: Stamina
var _thrown: ThrownSword
var _arena_half_size: Vector2
var _wall_height: float
var _pillars: Array[Vector3] = [] # x, z, Radius
var _pillar_height: float

var _hold_time := 0.0
var _charge_shown := false
var _swing_time := 0.0
var _swing_duration := 0.0
var _hit_time := 0.0
var _pending_hit := Callable()
var _buffered_tap := false
var _throw_cooldown := 0.0
var _throw_release_timer := 0.0
var _throw_target := {}
var _sword_launched := false
var _fist_cooldown := 0.0
var _fist_hit_timer := -1.0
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


func setup(player: Node3D, rig: CameraRig, enemies: EnemyManager, stamina: Stamina, thrown: ThrownSword, arena: Node) -> void:
	_player = player
	_rig = rig
	_enemies = enemies
	_stamina = stamina
	_thrown = thrown
	_arena_half_size = arena.get_half_size()
	_wall_height = Balance.get_float("arena.wall_height")
	_pillars = arena.get_pillar_circles()
	_pillar_height = Balance.get_float("arena.pillar_height")
	_thrown.setup(enemies, self)
	_thrown.returned.connect(_on_sword_returned)


## Neuer Run: Schwert in die Hand, alles zurücksetzen.
func reset() -> void:
	_state = State.READY
	_hold_time = 0.0
	_charge_shown = false
	_pending_hit = Callable()
	_buffered_tap = false
	_throw_cooldown = 0.0
	_fist_cooldown = 0.0
	_fist_hit_timer = -1.0
	if _thrown != null:
		_thrown.cancel()
	_sword_in_hand.visible = true
	_set_glow(0.0)
	_animation.play("rest")


func get_state() -> State:
	return _state


func get_throw_cooldown() -> float:
	return _throw_cooldown


## Wie lange LMB schon gehalten wird, oder -1, solange keine Lade-Anzeige gezeigt wird
## (kein Aufladen, oder erst so kurz gehalten, dass es noch ein Tap werden soll).
func get_charge_time() -> float:
	return _hold_time if _state == State.CHARGING and _charge_shown else -1.0


func can_afford_cleave() -> bool:
	return _stamina.has(Balance.get_float("sword.cleave.stamina_cost"))


func can_afford_throw() -> bool:
	return _stamina.has(Balance.get_float("sword.throw.stamina_cost"))


## Wo die Hände gerade sind (dorthin fliegt das Schwert zurück).
func get_hand_position() -> Vector3:
	return _pivot.global_position


func _physics_process(delta: float) -> void:
	if _player == null:
		return
	_throw_cooldown = maxf(0.0, _throw_cooldown - delta)
	_fist_cooldown = maxf(0.0, _fist_cooldown - delta)
	match _state:
		State.READY:
			if Input.is_action_just_pressed("throw"):
				_try_throw()
			elif Input.is_action_just_pressed("attack"):
				_start_charging()
		State.CHARGING:
			_update_charging(delta)
		State.SWINGING:
			_update_swinging(delta)
		State.THROWN:
			_update_thrown(delta)


func _process(_delta: float) -> void:
	_place_arm(_right_arm, _right_shoulder.position, to_local(_right_hand.global_position))
	_place_arm(_left_arm, _left_shoulder.position, to_local(_left_hand.global_position))


# --- Tap und Cleave ---

func _start_charging() -> void:
	_state = State.CHARGING
	_hold_time = 0.0
	_charge_shown = false


func _update_charging(delta: float) -> void:
	if Input.is_action_just_pressed("throw") and _try_throw():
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
	_play_stretched(animation_name, duration)


func _update_swinging(delta: float) -> void:
	_swing_time += delta
	if _pending_hit.is_valid() and _swing_time >= _hit_time:
		var on_hit := _pending_hit
		_pending_hit = Callable()
		on_hit.call()
	# Klick während des Schlags merken, damit schnelles Klicken nicht verloren geht.
	if Input.is_action_just_pressed("attack"):
		_buffered_tap = true
	if _swing_time < _swing_duration:
		return
	_state = State.READY
	if _buffered_tap and Input.is_action_pressed("attack"):
		_start_charging()
	elif _buffered_tap:
		_do_tap()


func _hit_tap() -> void:
	var target := _enemies.find_best_in_front(_player_flat(), _forward_flat(), Balance.get_float("sword.tap.reach"), Balance.get_float("sword.tap.arc_deg"))
	if target >= 0:
		_enemies.hit(PackedInt32Array([target]), Balance.get_float("sword.tap.damage"), Balance.get_float("sword.tap.knockback"), PackedVector2Array([_player_flat()]))


func _hit_cleave(damage: float, radius: float) -> void:
	var targets := _enemies.find_in_arc(_player_flat(), _forward_flat(), radius, Balance.get_float("sword.cleave.arc_deg"))
	if not targets.is_empty():
		_enemies.hit(targets, damage, Balance.get_float("sword.cleave.knockback"), PackedVector2Array([_player_flat()]))


# --- Wurf und Faust ---

func _try_throw() -> bool:
	if _throw_cooldown > 0.0 or not _stamina.try_spend(Balance.get_float("sword.throw.stamina_cost")):
		return false
	_throw_cooldown = Balance.get_float("sword.throw.cooldown")
	_set_glow(0.0)
	_charge_shown = false
	# Das Ziel wird beim Klick festgelegt: Es zählt, worauf man in diesem Moment gezielt hat.
	_throw_target = find_throw_target()
	_state = State.THROWN
	_sword_launched = false
	_throw_release_timer = Balance.get_float("sword.throw.release_time")
	_animation.play("throw", ANIMATION_BLEND)
	_animation.speed_scale = 1.0
	return true


func _update_thrown(delta: float) -> void:
	if not _sword_launched:
		_throw_release_timer -= delta
		if _throw_release_timer <= 0.0:
			_sword_launched = true
			var start := _sword_in_hand.global_position
			_sword_in_hand.visible = false
			_thrown.launch(start, _throw_target)
		return
	if _fist_hit_timer >= 0.0:
		_fist_hit_timer -= delta
		if _fist_hit_timer < 0.0:
			_hit_fist()
	if Input.is_action_just_pressed("attack") and _fist_cooldown <= 0.0:
		_fist_cooldown = Balance.get_float("sword.fist.interval")
		_fist_hit_timer = Balance.get_float("sword.fist.hit_time")
		_play_stretched("fist", _fist_cooldown)


func _hit_fist() -> void:
	var target := _enemies.find_best_in_front(_player_flat(), _forward_flat(), Balance.get_float("sword.fist.reach"), Balance.get_float("sword.fist.arc_deg"))
	if target >= 0:
		_enemies.hit(PackedInt32Array([target]), Balance.get_float("sword.fist.damage"), Balance.get_float("sword.fist.knockback"), PackedVector2Array([_player_flat()]))


## Was liegt unter dem Fadenkreuz? Der erste Treffer auf dem Blick-Strahl:
## ein Gegner, der Boden, eine Säule oder die Mauer. Es gibt keine Reichweitengrenze.
## Zielt man über die Mauer, fliegt das Schwert hinaus und kommt sofort zurück.
## Ergebnis: {"point": Zielpunkt, "kind": ThrownSword.Target, "enemy_id": feste id oder 0}
func find_throw_target() -> Dictionary:
	var ray := _rig.get_aim_ray()
	var origin: Vector3 = ray["origin"]
	var direction: Vector3 = ray["direction"]
	# Die Mauer umschließt die ganze Arena, also endet jeder Strahl spätestens dort.
	var best := _ray_to_wall(origin, direction)
	var kind := ThrownSword.Target.SURFACE
	if best == INF or origin.y + direction.y * best > _wall_height:
		kind = ThrownSword.Target.OVER_WALL
		best = minf(best, Balance.get_float("sword.throw.over_wall_distance"))
	if direction.y < -0.0001 and -origin.y / direction.y < best:
		best = -origin.y / direction.y
		kind = ThrownSword.Target.GROUND
	var pillar := _ray_to_pillars(origin, direction, best)
	if pillar < best:
		best = pillar
		kind = ThrownSword.Target.SURFACE
	var enemy_id := 0
	var enemy_hit := _enemies.raycast(origin, direction, best)
	if not enemy_hit.is_empty():
		best = enemy_hit["distance"]
		kind = ThrownSword.Target.ENEMY
		enemy_id = _enemies.get_ids()[enemy_hit["index"]]
	return {"point": origin + direction * best, "kind": kind, "enemy_id": enemy_id}


## Abstand bis zur Innenseite der Mauer (Ellipse), oder INF bei einem Strahl senkrecht nach oben.
func _ray_to_wall(origin: Vector3, direction: Vector3) -> float:
	var a := _arena_half_size.x
	var b := _arena_half_size.y
	var qa := pow(direction.x / a, 2.0) + pow(direction.z / b, 2.0)
	if qa < 0.0000001:
		return INF
	var qb := 2.0 * (origin.x * direction.x / (a * a) + origin.z * direction.z / (b * b))
	var qc := pow(origin.x / a, 2.0) + pow(origin.z / b, 2.0) - 1.0
	var discriminant := qb * qb - 4.0 * qa * qc
	if discriminant < 0.0:
		return INF
	return (-qb + sqrt(discriminant)) / (2.0 * qa)


## Abstand bis zur ersten Säule auf dem Strahl (stehende Zylinder), oder "max_distance".
func _ray_to_pillars(origin: Vector3, direction: Vector3, max_distance: float) -> float:
	var best := max_distance
	var o := Vector2(origin.x, origin.z)
	var d := Vector2(direction.x, direction.z)
	var a := d.length_squared()
	if a < 0.0000001:
		return best
	for circle in _pillars:
		var f := o - Vector2(circle.x, circle.y)
		var b := 2.0 * f.dot(d)
		var c := f.length_squared() - circle.z * circle.z
		var discriminant := b * b - 4.0 * a * c
		if discriminant < 0.0:
			continue
		var t := (-b - sqrt(discriminant)) / (2.0 * a)
		if t >= 0.0 and t < best and origin.y + direction.y * t <= _pillar_height:
			best = t
	return best


func _on_sword_returned() -> void:
	_state = State.READY
	_fist_hit_timer = -1.0
	_sword_in_hand.visible = true
	_animation.play("catch", ANIMATION_BLEND)
	_animation.speed_scale = 1.0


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
