class_name Player
extends CharacterBody3D
## Spieler (KONZEPT §3 "Spieler"): Laufen mit WASD relativ zur Blickrichtung.
## Den Blick (Maus) steuert das Kamera-Modul CameraRig. Kein Springen (KONZEPT §2).
## Kampf: Waffe (Viewmodel an der Kamera), Lebenspunkte (Health), Abklingzeiten (Cooldowns), Rage und
## die Flüche der Hofmagier (Curses: Verlangsamung bremst das Laufen, nicht den Dash) und die
## Gunst des Publikums (Favor: Pflicht-Leiste, bei 0 ist der Run vorbei, bei 120 ein Geschenk).
## Dash: Der Stoß des Schwerts (RMB) reißt den Spieler nach vorne (start_dash). Währenddessen
## zählt WASD nicht. Der Dash endet nach der Strecke, an einer Wand/Säule oder wenn das Schwert
## einen Gegner trifft (stop_dash).
## Rückstoß (knock_back): Ein Speer-Ansturm wirft den Spieler ein Stück weg. Währenddessen zählt
## WASD nicht, ein laufender Stoß-Dash bricht ab. Danach ist er betäubt (Fabi 2026-12-09, harter Stun:
## nicht laufen, das Schwert nimmt keine neuen Angriffe und keine Parade an, is_stunned()).
## Sprung (hop): Sprungschlag (Verwandlungs-Karte) und Hammersprung, sonst gibt es kein Springen.
## Level-ups (M5): Experience zählt die XP, Upgrades hält die gewählten Karten. Die Karte
## "Running Speed" macht das Laufen schneller (nicht den Dash).

## Lange betäubt, z. B. vom Schrei des Riesen (für Anzeige, Ton und Kamera).
signal stunned_long(seconds: float)

@onready var camera_rig: CameraRig = $CameraRig
@onready var health: Health = $Health
@onready var cooldowns: Cooldowns = $Cooldowns
@onready var rage: Rage = $Rage
@onready var curses: Curses = $Curses
@onready var favor: Favor = $Favor
@onready var experience: Experience = $Experience
@onready var upgrades: Upgrades = $Upgrades
## Kill-Serie (Tempo-Bonus), per Code angehängt.
var streak := Streak.new()
## Karten, die bei Kills etwas auslösen (explodierende Leichen, Blitze, Heilung).
var kill_powers := KillPowers.new()
@onready var sword: Sword = $CameraRig/Pitch/Camera3D/Viewmodel

var _walk_speed: float
var _backward_factor: float
var _acceleration: float
var _deceleration: float
var _gravity: float
var _hop_gravity := 0.0 # Schwerkraft während eines Sprungs (hop), 0 = normale
var _dash_direction := Vector3.ZERO
var _dash_left := 0.0 # Meter, die der Dash noch fliegt
var _dash_speed := 0.0
var _knock_direction := Vector3.ZERO
var _knock_left := 0.0 # Meter, die der Rückstoß noch wirft
var _stun_left := 0.0 # Sekunden betäubt
var _stun_guard := 0.0 # so lange kann ihn nichts mehr lange betäuben
var _flying := false # Hammersprung: Tempo und Höhe kommen von der Waffe
var _fly_speed := Vector2.ZERO
var _fly_height := 0.0


func _ready() -> void:
	_walk_speed = Balance.get_float("player.walk_speed")
	_backward_factor = Balance.get_float("player.backward_speed_factor")
	_acceleration = Balance.get_float("player.acceleration")
	_deceleration = Balance.get_float("player.deceleration")
	_gravity = float(ProjectSettings.get_setting("physics/3d/default_gravity"))
	_create_collision_shape()
	camera_rig.follow(self)
	add_child(streak)
	add_child(kill_powers)
	_move_to_spawn()


## Verbindet Schwert und Rage mit den Gegnern (ruft main.gd auf).
func setup_combat(enemies: EnemyManager) -> void:
	sword.setup(self, camera_rig, enemies, cooldowns)
	rage.setup(self, health, cooldowns, enemies)
	rage.started.connect(break_stun)
	curses.setup(health)
	favor.setup(enemies, sword)
	cooldowns.curses = curses
	cooldowns.favor = favor
	cooldowns.rage = rage
	cooldowns.upgrades = upgrades
	rage.upgrades = upgrades
	favor.upgrades = upgrades
	upgrades.setup(health)
	experience.leveled_up.connect(func(_level: int) -> void: upgrades.grow())
	streak.setup(enemies)
	kill_powers.setup(self, enemies)
	rage.streak = streak
	sword.parried.connect(rage.on_parried)
	sword.parried.connect(cooldowns.on_parried)


## Neuer Run: zurück zum Start, volle HP, alle Abklingzeiten bereit, Waffe in der Hand.
func reset_for_run() -> void:
	stop_dash()
	end_flight()
	_knock_left = 0.0
	_stun_left = 0.0
	_stun_guard = 0.0
	_hop_gravity = 0.0
	_move_to_spawn()
	# Erst die Karten zurücksetzen, dann die HP (ihr Maximum hängt an den Karten).
	upgrades.reset()
	experience.reset()
	health.reset()
	cooldowns.reset()
	rage.reset()
	streak.reset()
	kill_powers.reset()
	camera_rig.stand_up()
	curses.reset()
	favor.reset()
	sword.reset()


## Waffe für den Run nehmen (Waffenwahl): Modell und Angriffe im Schwert-Knoten, und die Level-up-Karten
## bieten nur noch passende Waffen-Karten an.
func equip(id: String) -> void:
	sword.equip(id)
	upgrades.weapon = id


## Fliegt "distance" Meter waagerecht in "direction" mit "speed" m/s.
func start_dash(direction: Vector3, distance: float, speed: float) -> void:
	_dash_direction = Vector3(direction.x, 0.0, direction.z).normalized()
	_dash_left = distance
	_dash_speed = speed


## Bricht den Dash ab (Gegner getroffen). Der Spieler läuft mit normalem Tempo aus.
func stop_dash() -> void:
	if _dash_left <= 0.0:
		return
	_dash_left = 0.0
	var carry := _dash_direction * minf(_dash_speed, _walk_speed)
	velocity.x = carry.x
	velocity.z = carry.z


## Wirft den Spieler "distance" Meter waagerecht in "direction" (Speer-Ansturm getroffen) und
## betäubt ihn danach "stun" Sekunden (die Zeit läuft schon während des Rückstoßes).
## Lange Betäubungen (Schrei des Riesen) folgen nie direkt aufeinander: Danach ist man stun_guard Sekunden
## lang höchstens ganz kurz zu betäuben. Rage reißt einen sofort heraus (break_stun).
func knock_back(direction: Vector3, distance: float, stun := 0.0) -> void:
	if _flying:
		return # hoch oben im Hammersprung trifft ihn nichts
	stop_dash()
	if _stun_guard > 0.0:
		stun = minf(stun, 0.2)
	elif stun >= 0.6:
		_stun_guard = stun + Balance.get_float("player.stun_guard")
		stunned_long.emit(stun)
	_knock_direction = Vector3(direction.x, 0.0, direction.z).normalized()
	_knock_left = distance
	_stun_left = maxf(_stun_left, stun)


## Tödlich getroffen: Der Blick kippt zur Seite, nichts reagiert mehr (bis zum nächsten Run).
func collapse() -> void:
	stop_dash()
	end_flight()
	_stun_left = 999.0
	camera_rig.collapse()


## Rage: Er schüttelt die Betäubung ab.
func break_stun() -> void:
	if _stun_left < 100.0: # 999 = er liegt tot am Boden
		_stun_left = 0.0
		_knock_left = 0.0


func is_stunned() -> bool:
	return _stun_left > 0.0


func get_stun_left() -> float:
	return _stun_left


## Sprung, der nach "time" Sekunden wieder auf dem Boden landet (Sprungschlag, Hammersprung). height =
## höchster Punkt in Metern (0 = normale Schwerkraft). Dafür zieht die Schwerkraft in diesem Sprung so
## stark, dass Höhe und Zeit zusammenpassen.
func hop(time: float, height := 0.0) -> void:
	_hop_gravity = 8.0 * height / (time * time) if height > 0.0 else _gravity
	velocity.y = _hop_gravity * time * 0.5


## Hammersprung: Ab jetzt bestimmt die Waffe jeden Takt Tempo und Höhe (fly), bis end_flight().
func start_flight() -> void:
	stop_dash()
	_flying = true
	_fly_speed = Vector2.ZERO
	_fly_height = global_position.y


func fly(speed: Vector2, height: float) -> void:
	_fly_speed = speed
	_fly_height = height


## Aufgesetzt: Er steht wieder am Boden.
func end_flight() -> void:
	if not _flying:
		return
	_flying = false
	velocity = Vector3.ZERO
	global_position.y = 0.0


func is_flying() -> bool:
	return _flying


func is_knocked_back() -> bool:
	return _knock_left > 0.0


func is_dashing() -> bool:
	return _dash_left > 0.0


func _physics_process(delta: float) -> void:
	_stun_left = maxf(0.0, _stun_left - delta)
	_stun_guard = maxf(0.0, _stun_guard - delta)
	if _flying:
		velocity = Vector3(_fly_speed.x, (_fly_height - global_position.y) / delta, _fly_speed.y)
		move_and_slide()
		return
	if not is_on_floor():
		velocity.y -= (_hop_gravity if _hop_gravity > 0.0 else _gravity) * delta
	elif velocity.y <= 0.0:
		_hop_gravity = 0.0

	if is_knocked_back():
		_knock(delta)
		return
	if is_dashing():
		_dash(delta)
		return

	# x = links/rechts, y = vor (negativ) / zurück (positiv)
	var input := Input.get_vector("move_left", "move_right", "move_forward", "move_back")
	if is_stunned():
		input = Vector2.ZERO # betäubt: stehen bleiben (läuft aus)
	var speed := _walk_speed
	if input.y > 0.0:
		# Rückwärts ist langsamer (KONZEPT: 80 %). Schräg rückwärts liegt dazwischen.
		speed *= lerpf(1.0, _backward_factor, input.y / input.length())
	speed *= sword.get_move_factor() # Fehlparade: halbes Tempo
	speed *= rage.move_factor() # Rage: schneller
	speed *= curses.move_factor() # Fluch der Magier: langsamer
	speed *= 1.0 + upgrades.bonus("move_speed") # Level-up-Karte "Running Speed"

	var direction := Basis(Vector3.UP, camera_rig.get_yaw()) * Vector3(input.x, 0.0, input.y)
	var rate := _acceleration if input != Vector2.ZERO else _deceleration
	var flat := Vector3(velocity.x, 0.0, velocity.z).move_toward(direction * speed, rate * delta)
	velocity.x = flat.x
	velocity.z = flat.z
	move_and_slide()


func _dash(delta: float) -> void:
	# Im letzten Takt nur noch das Reststück fliegen, damit die Strecke genau stimmt.
	var speed := minf(_dash_speed, _dash_left / delta)
	velocity.x = _dash_direction.x * speed
	velocity.z = _dash_direction.z * speed
	var before := global_position
	move_and_slide()
	var moved := Vector2(global_position.x - before.x, global_position.z - before.z).length()
	_dash_left -= moved
	# An Wand oder Säule hängen geblieben (kaum vorangekommen): Dash ist zu Ende.
	if moved < speed * delta * 0.3:
		_dash_left = 0.0
	if _dash_left <= 0.001:
		_dash_left = 0.001 # damit stop_dash() noch greift
		stop_dash()


func _knock(delta: float) -> void:
	var speed := minf(Balance.get_float("enemies.spear.charge.push_speed"), _knock_left / delta)
	velocity.x = _knock_direction.x * speed
	velocity.z = _knock_direction.z * speed
	var before := global_position
	move_and_slide()
	var moved := Vector2(global_position.x - before.x, global_position.z - before.z).length()
	_knock_left -= moved
	# An Wand oder Säule geprallt: Rückstoß vorbei.
	if moved < speed * delta * 0.3 or _knock_left <= 0.001:
		_knock_left = 0.0
		velocity.x = 0.0
		velocity.z = 0.0


func _move_to_spawn() -> void:
	global_position = Balance.get_vec3("player.spawn_position")
	velocity = Vector3.ZERO
	reset_physics_interpolation()
	camera_rig.set_yaw(deg_to_rad(Balance.get_float("player.spawn_yaw_deg")))
	camera_rig.set_pitch(0.0)


## Kapsel-Körper aus balance.json (1,3-mal so groß wie ein Gegner).
func _create_collision_shape() -> void:
	var shape := CapsuleShape3D.new()
	shape.radius = Balance.get_float("player.body_radius")
	shape.height = Balance.get_float("player.body_height")
	var collision := CollisionShape3D.new()
	collision.name = "CollisionShape3D"
	collision.shape = shape
	collision.position.y = shape.height * 0.5
	add_child(collision)
