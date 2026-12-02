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


func _process(_delta: float) -> void:
	_snap_to_target()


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
	return {"origin": _camera.global_position, "direction": -_camera.global_basis.z}


func _snap_to_target() -> void:
	if _target == null:
		return
	global_position = _target.get_global_transform_interpolated().origin + Vector3.UP * _eye_height


func _update_rotation() -> void:
	rotation = Vector3(0.0, _yaw, 0.0)
	_pitch_pivot.rotation = Vector3(_pitch, 0.0, 0.0)


func _apply_settings() -> void:
	_camera.fov = Settings.fov
