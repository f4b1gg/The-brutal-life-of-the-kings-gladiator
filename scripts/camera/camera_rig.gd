class_name CameraRig
extends Node3D
## Kamera-Modul (KONZEPT §9): Ego-Perspektive auf Augenhöhe.
## Alle Ziel-Logik (Wurf, Sprungschlag, Parier-Richtung, Bildrand-Pfeile) fragt NUR über
## get_aim_ray() und get_view_forward() ab, nie direkt die Kamera.
##
## Warum folgt die Kamera dem Spieler selbst, statt einfach an ihm zu hängen?
## Der Spieler bewegt sich im Physik-Takt (60-mal pro Sekunde). Viele Monitore zeigen aber
## mehr Bilder pro Sekunde. Würde die Kamera direkt am Spieler hängen, ruckelt das Bild.
## Deshalb holt sich die Kamera in jedem Bild die geglättete Spielerposition
## und dreht sich sofort mit der Maus, ohne Verzögerung.

@onready var _pitch_pivot: Node3D = $Pitch
@onready var _camera: Camera3D = $Pitch/Camera3D

var _target: Node3D
var _eye_height: float
var _degrees_per_pixel: float
var _pitch_min: float
var _pitch_max: float
var _yaw := 0.0 # Drehung links/rechts (Bogenmaß)
var _pitch := 0.0 # Neigung hoch/runter (Bogenmaß)
var _kick := Vector2.ZERO # Kamerastoß in Grad: x = nicken, y = rollen
var _kick_speed := Vector2.ZERO
var _fov_push := 0.0
var _collapsing := false
var _fallen := 0.0 # 0 = steht, 1 = liegt
var _tilt := 0.0 # zusätzliche Neigung (Hammersprung: Blick nach unten auf die Menge), kommt von selbst zurück
var _tilt_goal := 0.0
var _tilt_speed := 8.0
var _shiver_left := 0.0
var _shiver_length := 1.0
var _shiver_size := 0.0


func _ready() -> void:
	top_level = true
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	_eye_height = Balance.get_float("camera.eye_height")
	_degrees_per_pixel = Balance.get_float("mouse.degrees_per_pixel")
	_pitch_min = deg_to_rad(Balance.get_float("camera.pitch_min_deg"))
	_pitch_max = deg_to_rad(Balance.get_float("camera.pitch_max_deg"))
	# Der Sichtfeld-Wert ist der waagerechte Winkel (wie im KONZEPT: 95° gegen 180° Parierbogen).
	_camera.keep_aspect = Camera3D.KEEP_WIDTH
	_camera.near = Balance.get_float("camera.near_clip")
	_camera.far = Balance.get_float("camera.far_clip")
	_camera.current = true
	_apply_settings()
	Settings.changed.connect(_apply_settings)


## Die Kamera sitzt ab jetzt auf Augenhöhe über diesem Körper.
func follow(target: Node3D) -> void:
	_target = target
	_snap_to_target()


func _process(delta: float) -> void:
	if _collapsing:
		_fallen = minf(1.0, _fallen + delta / 0.75)
	_snap_to_target()
	if _tilt != _tilt_goal:
		_tilt = lerpf(_tilt, _tilt_goal, 1.0 - exp(-delta * _tilt_speed))
		if absf(_tilt - _tilt_goal) < 0.0015:
			_tilt = _tilt_goal
		_update_rotation()
	_update_kick(delta)


## Kurzer Stoß in Grad (Treffer, Parade, Landung). Federt von selbst zurück und ändert das Zielen nicht:
## Fadenkreuz-Strahl und Blickrichtung kommen vom Knoten darüber. Stärke: Settings.shake.
func kick(pitch_deg: float, roll_deg: float) -> void:
	if not Settings.extras:
		return
	_kick_speed += Vector2(pitch_deg, roll_deg) * Settings.shake * 0.55


## Sichtfeld kurz weiter (+) oder enger (-), z. B. beim Dash und beim Rage-Ausbruch.
func push_fov(degrees: float) -> void:
	if Settings.extras:
		_fov_push = clampf(_fov_push + degrees * Settings.shake, -8.0, 12.0)


## Der Gladiator bricht zusammen: Die Kamera sinkt zu Boden und kippt auf die Seite.
func collapse() -> void:
	_collapsing = true


func stand_up() -> void:
	_tilt = 0.0
	_tilt_goal = 0.0
	_update_rotation()
	_collapsing = false
	_fallen = 0.0


## Neigt den Blick weich um "radians" zusätzlich (0 = wieder normal). Die Maus wirkt weiter wie immer.
func tilt_to(radians: float, speed: float) -> void:
	_tilt_goal = radians
	_tilt_speed = speed


## Zittern in Grad (Brüllen, Stampfer), klingt über "seconds" aus.
func shiver(seconds: float, degrees: float) -> void:
	if Settings.extras:
		_shiver_left = maxf(_shiver_left, seconds)
		_shiver_length = maxf(0.01, _shiver_left)
		_shiver_size = degrees * Settings.shake * 0.45


func get_camera() -> Camera3D:
	return _camera


func _update_kick(delta: float) -> void:
	if _kick == Vector2.ZERO and _kick_speed == Vector2.ZERO and _fov_push == 0.0 and _shiver_left <= 0.0 and _fallen <= 0.0 and _camera.rotation == Vector3.ZERO:
		return
	# Feder: schnell raus, weich zurück. In kleinen Schritten, damit sie bei wenig FPS stabil bleibt.
	var left := minf(delta, 0.1)
	while left > 0.0:
		var step := minf(left, 0.008)
		_kick += _kick_speed * step * 30.0
		_kick_speed += (-_kick * 9.0 - _kick_speed * 14.0) * step
		left -= step
	if _kick.length() < 0.001 and _kick_speed.length() < 0.001:
		_kick = Vector2.ZERO
		_kick_speed = Vector2.ZERO
	var tremble := Vector2.ZERO
	if _shiver_left > 0.0:
		_shiver_left -= delta
		var strength := _shiver_size * clampf(_shiver_left / _shiver_length, 0.0, 1.0)
		var now := Time.get_ticks_msec() * 0.001
		tremble = Vector2(sin(now * 71.0) + 0.6 * sin(now * 113.0), sin(now * 59.0 + 1.0)) * strength
	var drop := _fallen * _fallen * (3.0 - 2.0 * _fallen)
	_camera.rotation = Vector3(deg_to_rad(_kick.x + tremble.x) + 0.2 * drop, 0.0, deg_to_rad(_kick.y + tremble.y) + 1.05 * drop)
	_fov_push = move_toward(_fov_push, 0.0, delta * (8.0 + absf(_fov_push) * 6.0))
	_camera.fov = Settings.fov + _fov_push


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		apply_look((event as InputEventMouseMotion).screen_relative)


## Dreht den Blick um eine Mausbewegung in Pixeln. Wirkt sofort, ohne Glättung.
func apply_look(pixels: Vector2) -> void:
	var step := deg_to_rad(_degrees_per_pixel * Settings.mouse_sensitivity)
	_yaw -= pixels.x * step
	_pitch = clampf(_pitch - pixels.y * step, _pitch_min, _pitch_max)
	_update_rotation()


func set_yaw(radians: float) -> void:
	_yaw = radians
	_update_rotation()


func get_yaw() -> float:
	return _yaw


func set_pitch(radians: float) -> void:
	_pitch = clampf(radians, _pitch_min, _pitch_max)
	_update_rotation()


func get_pitch() -> float:
	return _pitch


## Waagerechte Blickrichtung (Länge 1), ohne Neigung nach oben/unten.
## Dafür gedacht: Parier-Bogen, "ist der Gegner im Sichtfeld?", Laufrichtung.
func get_view_forward() -> Vector3:
	return Vector3(-sin(_yaw), 0.0, -cos(_yaw))


## Wo liegt ein Punkt, von oben gesehen, relativ zum Blick? x = Meter nach rechts, y = Meter nach vorne.
## Dafür gedacht: Bildrand-Pfeile und Treffer-Bogen (vorne = oben am Bildschirm, hinten = unten).
func to_view_flat(world_pos: Vector3) -> Vector2:
	var offset := world_pos - global_position
	var forward := get_view_forward()
	var right := Vector3(-forward.z, 0.0, forward.x)
	return Vector2(offset.dot(right), offset.dot(forward))


## Steht der Punkt im Sichtfeld (waagerecht gerechnet, wie der Sichtfeld-Regler)?
## margin_deg > 0: Er muss mindestens so viele Grad innerhalb des Bildrands stehen, damit er zählt.
## Dafür gedacht: Gegner außerhalb des Sichtfelds holen länger aus und werden per Pfeil angezeigt.
func is_in_view(world_pos: Vector3, margin_deg: float = 0.0) -> bool:
	var flat := to_view_flat(world_pos)
	if flat.length_squared() < 0.0001:
		return true
	var angle := rad_to_deg(absf(atan2(flat.x, flat.y)))
	return angle <= Settings.fov * 0.5 - margin_deg


## Strahl durch das Fadenkreuz: {"origin": Startpunkt, "direction": Richtung (Länge 1)}.
## Dafür gedacht: Wurf und Sprungschlag zielen auf den Punkt unter dem Fadenkreuz.
func get_aim_ray() -> Dictionary:
	return {"origin": _pitch_pivot.global_position, "direction": -_pitch_pivot.global_basis.z}


func _snap_to_target() -> void:
	if _target == null:
		return
	global_position = _target.get_global_transform_interpolated().origin + Vector3.UP * lerpf(_eye_height, 0.32, _fallen * _fallen)


func _update_rotation() -> void:
	rotation = Vector3(0.0, _yaw, 0.0)
	_pitch_pivot.rotation = Vector3(clampf(_pitch + _tilt, _pitch_min, _pitch_max), 0.0, 0.0)


func _apply_settings() -> void:
	_camera.fov = Settings.fov
