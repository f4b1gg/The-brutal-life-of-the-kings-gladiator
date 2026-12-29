class_name CombatFx
extends Node3D
## Treffergefühl (KONZEPT §4 Juice): Blutspritzer und Flecken im Sand, Funken an Schild und Parade,
## Staub, Schwertspur, kurze Kamerastöße, winzige Zeitlupe bei großen Treffern, und das Publikum
## reagiert. Hört nur auf Signale, ändert keine Spielwerte. Teilchen laufen auf der Grafikkarte,
## jede Wolke kostet hier nur ein paar Aufrufe.

const STAINS := 260
## So viele Teilchen darf ein Bild höchstens neu ausspucken. Sterben 30 auf einmal, blutet jeder etwas
## weniger, statt dass das Spiel hängt.
const BUDGET := 520.0
const NORMAL_SLASH := Color(0.85, 0.92, 1.0)
## Neigung der Klingenspur pro Schwung der Dreier-Serie (passt zu WeaponAnimations.SWINGS).
const HAMMER_GLOW := Color(0.72, 0.5, 1.0) # Runen des Kriegshammers
const SLASH_TILT: Array[float] = [-6.0, 34.0, -30.0]
const FLAGS := GPUParticles3D.EMIT_FLAG_POSITION | GPUParticles3D.EMIT_FLAG_ROTATION_SCALE | GPUParticles3D.EMIT_FLAG_VELOCITY | GPUParticles3D.EMIT_FLAG_COLOR

var _blood: GPUParticles3D
var _sparks: GPUParticles3D
var _dust: GPUParticles3D
var _stains: MultiMesh
var _stain_material: ShaderMaterial
var _next_stain := 0
var _slash: MeshInstance3D
var _slash_material: ShaderMaterial
var _slash_time := 0.0
var _slash_length := 0.2
var _flash: OmniLight3D
var _clock := 0.0
var _last_stop := -10.0
var _kills_in_frame := 0
var _hits_in_frame := 0
var _last_crunch := -10.0
var _budget := BUDGET
var _whirls := 0
var _breath_left := 0.0 # der Riese holt gerade Luft (Betäubungsschrei)
var _breath_from := Vector3.ZERO
## Druckwellen, Erdspalt, Risse und Blitze am Boden.
var ground := GroundFx.new()
var tornado := TornadoFx.new()
## Geisterklingen, Schilde, Kuppel, geworfene Waffen und alles andere von Taste R und den Ultis.
var special := SpecialFx.new()

## Der Himmel soll sich verdunkeln (0 bis 1), solange der Blitzsturm tobt.
signal darkened(amount: float)

var _dark := false
var _player: Player
var _enemies: EnemyManager
var _colosseum: Colosseum


func setup(player: Player, enemies: EnemyManager, colosseum: Colosseum) -> void:
	_player = player
	_enemies = enemies
	_colosseum = colosseum
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	_blood = _particles(2200, 0.75, _box_mesh(Vector3(0.022, 0.075, 0.022), _drop_material(false)), -15.0, true)
	_sparks = _particles(700, 0.42, _box_mesh(Vector3(0.014, 0.13, 0.014), _drop_material(true)), -11.0, true)
	_dust = _particles(500, 1.1, _dust_mesh(), 0.5, false)
	_create_stains()
	_create_slash()
	_flash = OmniLight3D.new()
	_flash.omni_range = 7.0
	_flash.light_energy = 0.0
	_flash.shadow_enabled = false
	add_child(_flash)
	add_child(ground)
	ground.setup(self)
	add_child(tornado)
	tornado.setup(player.sword.tornado, self)
	add_child(special)
	special.setup(player, self)
	player.kill_powers.defied.connect(func() -> void:
		var here := player.global_position
		ground.ring(here, 6.0, 0.3, Color(1.0, 0.88, 0.55))
		ground.ring(here, 9.0, 0.5, Color(1.0, 0.7, 0.3))
		ring_of_dust(here, 7.0, 40)
		player.camera_rig.shiver(0.5, 1.2)
		player.sword.hitstop(0.4, 0.15))
	player.kill_powers.exploded.connect(_on_corpse_blast)
	player.sword.burst.connect(func(pos: Vector3, radius: float, color: Color) -> void:
		ground.ring(pos, radius, 0.18, color)
		ring_of_dust(pos, radius * 1.2, 16)
		sparks(pos + Vector3.UP * 1.2, Vector3.UP, 22, color.lightened(0.4))
		ground.crack(pos, radius * 1.3))
	enemies.charge_bounced.connect(func(pos: Vector3) -> void: sparks(pos + Vector3.UP * 1.3, (pos - player.global_position).normalized(), 24, Color(1.0, 0.8, 0.4)))
	player.sword.waves.launched.connect(_on_wave)
	enemies.enemy_dropped.connect(func(pos: Vector3, force: float) -> void: puff(pos, 2 + int(force * 3.0), 1.0 + force * 0.5))
	enemies.enemy_struck.connect(_on_struck)
	enemies.attack_parried.connect(_on_parried)
	enemies.boss_event.connect(_on_boss_event)
	enemies.boss_died.connect(_on_boss_died)
	enemies.player_hit.connect(_on_player_hit)
	player.stunned_long.connect(_on_stunned)
	enemies.player_knocked.connect(func(_d: Vector3, _m: float, _s: float) -> void: player.camera_rig.kick(-4.0, 5.0))
	player.sword.acted.connect(_on_acted)
	player.sword.lightning.connect(func(pos: Vector3) -> void:
		ground.bolt(pos)
		puff(pos, 4, 1.2)
		sparks(pos + Vector3.UP * 0.3, Vector3.UP, 10, Color(0.8, 0.75, 1.0))
		var near := clampf(1.0 - pos.distance_to(player.global_position) / 9.0, 0.0, 1.0)
		player.camera_rig.kick(-0.9 * near, randf_range(-0.5, 0.5) * near))
	player.sword.tremor.connect(_on_tremor)
	player.rage.started.connect(func() -> void:
		player.camera_rig.kick(2.5, 0.0)
		player.camera_rig.push_fov(9.0)
		player.camera_rig.shiver(0.45, 0.9)
		ground.ring(player.global_position, Balance.get_float("rage.roar_radius") + 1.5, 0.28, Color(1.0, 0.16, 0.08))
		ring_of_dust(player.global_position, 3.5, 26))


## Neuer Run: Sand wieder sauber.
func clear() -> void:
	for k in STAINS:
		_stains.set_instance_custom_data(k, Color(0.0, -1000.0, 0.0, 0.0))
	ground.clear()
	tornado.clear()
	special.clear()
	if _dark:
		_dark = false
		darkened.emit(0.0)


func _process(delta: float) -> void:
	if _player == null:
		return
	_clock += delta
	if _breath_left > 0.0:
		_breath_left -= delta
		_suck_in()
	_stain_material.set_shader_parameter(&"now", _clock)
	if _dark and not _player.sword.is_ult_active():
		_dark = false
		darkened.emit(0.0)
	if _slash.visible:
		_slash_time += delta
		var progress := _slash_time / _slash_length
		_slash_material.set_shader_parameter(&"progress", progress)
		_slash.visible = progress < 1.0
	_flash.light_energy = move_toward(_flash.light_energy, 0.0, delta * 26.0)
	# Viele Kills im selben Moment: winzige Zeitlupe und Kamerastoß, aber nicht dauernd.
	if _hits_in_frame > 0:
		_player.camera_rig.kick(-0.25 - 0.08 * minf(_hits_in_frame, 8.0), 0.0)
		# Jeder Treffer der Klinge bleibt einen Wimpernschlag lang "stecken" (nicht in den Bot-Runs).
		if _player.sword.weapon == "schwert" and not Settings.autotest and _clock - _last_crunch > 0.3:
			_last_crunch = _clock
			_player.sword.hitstop(0.035, 0.12)
		if _kills_in_frame >= 3 and _clock - _last_stop > 0.7:
			_last_stop = _clock
			_player.sword.hitstop(0.05, 0.12)
	_hits_in_frame = 0
	_kills_in_frame = 0
	_budget = BUDGET


## Von "count" gewünschten Teilchen gibt es so viele, wie das Bild noch verträgt (je voller, desto weniger).
func _ration(count: int) -> int:
	var allowed := ceili(count * clampf(_budget / (BUDGET * 0.6), 0.08, 1.0))
	_budget = maxf(0.0, _budget - allowed)
	return allowed


# --- Signale ---

func _on_struck(pos: Vector3, direction: Vector3, type: int, killed: bool, blocked: bool) -> void:
	_hits_in_frame += 1
	var chest := pos + Vector3(0.0, 1.15, 0.0)
	if blocked:
		sparks(chest - direction * 0.35, -direction, 7, Color(1.0, 0.86, 0.6))
	else:
		blood(chest, direction, 26 if killed else 11, 1.4 if killed else 1.0)
	if killed:
		_kills_in_frame += 1
		stain(pos + direction * 0.7, randf_range(1.0, 1.7))
		_colosseum.cheer(0.05)
		_colosseum.king.react(0.1)
		if type != EnemyManager.Type.RECRUIT:
			_colosseum.cheer(0.08)
	elif randf() < 0.35 and not blocked:
		stain(pos + direction * randf_range(0.3, 0.9), randf_range(0.25, 0.55))


func _on_parried(pos: Vector3) -> void:
	var here := _player.global_position
	var to := (pos - here).normalized()
	var spot := here + to * 0.75 + Vector3.UP * 1.55
	sparks(spot, -to, 34, Color(1.0, 0.8, 0.4))
	ground.ring(here, Balance.get_float("parry.pulse_radius") + 0.6, 0.2, Color(1.0, 0.72, 0.3))
	_player.camera_rig.push_fov(-4.0)
	_flash.global_position = spot
	_flash.light_color = Color(1.0, 0.8, 0.45)
	_flash.light_energy = 5.0
	_player.camera_rig.kick(1.4, randf_range(-1.6, 1.6))
	_colosseum.cheer(0.1)


## Der Riese holt Luft: Staub und Sand fliegen aus dem Kegel auf ihn zu.
func _suck_in() -> void:
	var forward := _enemies.get_boss_forward()
	var mouth := _breath_from + forward * 0.8 + Vector3.UP * 3.4
	for k in 2:
		var way := forward.rotated(Vector3.UP, deg_to_rad(randf_range(-38.0, 38.0)))
		var from := _breath_from + way * randf_range(4.0, 11.0) + Vector3.UP * randf_range(0.2, 1.4)
		_dust.emit_particle(Transform3D(Basis.from_scale(Vector3.ONE * randf_range(0.5, 1.1)), from), (mouth - from) * 1.5, Color(0.86, 0.72, 0.52, 0.5), Color.WHITE, FLAGS)


## Lange betäubt: Die Welt wankt.
func _on_stunned(seconds: float) -> void:
	_player.camera_rig.shiver(seconds * 0.8, 1.5)
	_player.camera_rig.kick(-4.0, 6.0 if randf() < 0.5 else -6.0)


func _on_player_hit(damage: float, _type: int, from: Vector3) -> void:
	var side: float = _player.camera_rig.to_view_flat(from).normalized().x
	_player.camera_rig.kick(-minf(3.0, 0.7 + damage * 0.1), side * minf(4.0, 1.0 + damage * 0.12))
	_colosseum.cheer(-0.04)


func _on_boss_event(kind: String, pos: Vector3) -> void:
	var rig := _player.camera_rig
	# Je näher er ist, desto mehr bebt es.
	var near := clampf(1.0 - pos.distance_to(_player.global_position) / 26.0, 0.1, 1.0)
	match kind:
		"step":
			rig.kick(-0.7 * near, randf_range(-0.4, 0.4) * near)
			puff(pos, 5, 1.6)
		"roar", "enrage":
			rig.shiver(1.5, 1.3 * near)
			ring_of_dust(pos, 5.0, 30)
			_colosseum.cheer(0.6)
			_colosseum.king.react(-0.6 if kind == "enrage" else 0.8)
		"inhale":
			rig.shiver(1.2, 0.5 * near)
			_breath_left = Balance.get_float("giant.bellow.windup") * 0.85
			_breath_from = pos
		"bellow":
			# Der Schrei rollt als Druckwelle über den Sand.
			var forward: Vector3 = _enemies.get_boss_forward()
			var reach := Balance.get_float("giant.bellow.range")
			for k in 3:
				ground.cone(pos + forward * 0.8 * k, forward, Balance.get_float("giant.bellow.arc_deg"), reach - 0.8 * k, 0.32 + 0.09 * k, Color(1.0, 0.35, 0.18))
			for k in 26:
				var way := forward.rotated(Vector3.UP, deg_to_rad(randf_range(-38.0, 38.0)))
				puff(pos + way * randf_range(1.5, reach * 0.9), 2, 2.2)
			rig.kick(-5.0 * near, randf_range(-2.0, 2.0))
			rig.shiver(0.8, 2.2 * near)
			rig.push_fov(9.0 * near)
			_colosseum.king.react(0.8)
		"swing":
			ring_of_dust(pos, 5.5, 18)
		"stomp":
			rig.kick(-6.0 * near, 2.0 * near)
			rig.shiver(0.35, 1.0 * near)
			ring_of_dust(pos, 9.0, 46)
			ring_of_dust(pos, 5.0, 26)
		"rock_hit":
			rig.kick(-3.0 * near, randf_range(-1.5, 1.5) * near)
			ring_of_dust(pos, 5.0, 26)
			for k in 14:
				var out := Vector3(randf_range(-1.0, 1.0), 0.0, randf_range(-1.0, 1.0))
				_blood.emit_particle(Transform3D(Basis.from_scale(Vector3.ONE * randf_range(2.0, 5.0)), pos + Vector3.UP * 0.3), out * 5.0 + Vector3.UP * randf_range(3.0, 7.0), Color(0.2, 0.17, 0.14), Color.WHITE, FLAGS)
		"stagger":
			sparks(pos + Vector3.UP * 2.6, (_player.global_position - pos).normalized(), 40, Color(1.0, 0.8, 0.4))
			_colosseum.cheer(0.4)
		"break":
			# Die Haltung ist gebrochen: der große Moment des Kampfs.
			sparks(pos + Vector3.UP * 2.8, (_player.global_position - pos).normalized(), 90, Color(1.0, 0.8, 0.35))
			ground.ring(pos, 8.0, 0.35, Color(1.0, 0.75, 0.25))
			ring_of_dust(pos, 6.0, 40)
			rig.shiver(0.5, 1.2)
			rig.push_fov(-5.0)
			_player.sword.hitstop(0.35, 0.2)
			_colosseum.cheer(0.9)
			_colosseum.king.react(-0.8)
		"execute":
			for k in 4:
				blood(pos + Vector3.UP * (1.4 + 0.5 * k), Vector3(randf_range(-1.0, 1.0), 0.4, randf_range(-1.0, 1.0)), 45, 1.9)
			sparks(pos + Vector3.UP * 2.2, Vector3.UP, 60, Color(1.0, 0.75, 0.3))
			stain(pos + Vector3(randf_range(-1.0, 1.0), 0.0, randf_range(-1.0, 1.0)), 2.6)
			ground.crack(pos, 8.0, 1.0)
			ground.ring(pos, 7.0, 0.3, Color(1.0, 0.6, 0.2))
			rig.kick(-5.0, 2.5)
			rig.shiver(0.5, 1.5)
			rig.push_fov(12.0)
			_player.sword.hitstop(0.45, 0.1)
			_colosseum.cheer(1.0)
		"wave":
			ground.ring(pos, Balance.get_float("giant.wave.range"), Balance.get_float("giant.wave.range") / Balance.get_float("giant.wave.speed"), Color(1.0, 0.72, 0.2))
			ground.crack(pos, 8.0, 1.0)
			dirt(pos, 40, 1.4)
			ring_of_dust(pos, 7.0, 34)
			rig.kick(-3.5 * near, randf_range(-1.0, 1.0))
			rig.shiver(0.3, 0.9 * near)
		"leap":
			ring_of_dust(pos, 6.0, 30)
			rig.shiver(0.5, 0.5 * near)
		"rock_back":
			sparks(pos + Vector3.UP * 1.6, Vector3.UP, 30, Color(1.0, 0.8, 0.4))
			_player.sword.hitstop(0.08, 0.1)
		"rock_return_hit":
			dirt(pos + Vector3.UP * 2.8, 40, 1.0)
			sparks(pos + Vector3.UP * 3.2, (_player.global_position - pos).normalized(), 40, Color(1.0, 0.8, 0.4))
			_colosseum.cheer(0.5)
		"fall":
			rig.kick(-7.0 * near, 3.0)
			rig.shiver(0.6, 1.4 * near)
			for k in 3:
				ring_of_dust(pos + Vector3(randf_range(-1.5, 1.5), 0.0, randf_range(-1.5, 1.5)), 6.0 + 2.0 * k, 34)


## Der Riese fällt: eine halbe Sekunde Zeitlupe (KONZEPT Juice).
func _on_boss_died(pos: Vector3) -> void:
	_player.sword.hitstop(0.9, 0.18)
	for k in 5:
		blood(pos + Vector3.UP * (1.2 + 0.6 * k), Vector3(randf_range(-1.0, 1.0), 0.3, randf_range(-1.0, 1.0)), 40, 1.8)
		stain(pos + Vector3(randf_range(-1.5, 1.5), 0.0, randf_range(-1.5, 1.5)), 3.0)
	_colosseum.cheer(1.0)
	_colosseum.king.mood = King.Mood.BEATEN


func _on_acted(kind: String) -> void:
	var rig := _player.camera_rig
	var here := _player.global_position
	var ahead := here + rig.get_view_forward() * Balance.get_float("hammer.smash.offset")
	ahead.y = 0.0
	match kind:
		"swing":
			var step := _player.sword.combo_step
			_start_slash([0.24, 0.24, 0.3][step] / _player.sword.attack_speed(), SLASH_TILT[step], [1.0, 1.0, 1.25][step], NORMAL_SLASH)
			rig.kick([0.0, -0.7, 0.5][step], [0.8, 0.9, 1.5][step]) # der Blick geht mit der Klinge mit
		"counter":
			_start_slash(0.34, -4.0, 1.5, Color(1.0, 0.7, 0.25))
			rig.kick(0.6, 1.8)
			rig.push_fov(-6.0)
		"counter_hit":
			rig.kick(-2.0, 1.2)
			rig.push_fov(11.0)
			rig.shiver(0.22, 0.8)
			_player.sword.dip(0.05)
			_player.sword.hitstop(0.08, 0.08)
			puff(here + rig.get_view_forward() * 1.5, 8, 1.6)
			_colosseum.cheer(0.12)
		"dash":
			rig.push_fov(8.0)
			puff(here, 9, 1.5)
		"land":
			rig.kick(-2.6, 0.0)
			_player.sword.dip(0.08)
			ring_of_dust(here, 3.0, 20)
			ground.crack(here, 4.5)
		"flurry": # Tausend Schnitte: zwei Hiebe über Kreuz
			_whirls += 1
			_start_slash(0.16, 38.0 if _whirls % 2 == 0 else -34.0, 1.3, Color(0.75, 0.88, 1.0))
			rig.kick(randf_range(-0.6, 0.4), 1.1 if _whirls % 2 == 0 else -1.1)
			rig.shiver(0.1, 0.25)
		"hush":
			rig.push_fov(-9.0)
			_player.sword.hitstop(0.05, 0.35)
		"cuts_open":
			_start_slash(0.36, -4.0, 1.9, Color(1.0, 0.9, 0.7))
			rig.kick(-3.0, 2.4)
			rig.shiver(0.35, 1.1)
			rig.push_fov(14.0)
			ground.ring(here, Balance.get_float("sword.ult.radius"), 0.22, Color(0.75, 0.88, 1.0))
			ground.ring(here, Balance.get_float("sword.ult.radius") * 0.6, 0.18, Color(1.0, 0.85, 0.6))
			ring_of_dust(here, 7.0, 40)
			_player.sword.hitstop(0.12, 0.06)
			_colosseum.cheer(0.4)
		"slam": # Geisterlegion: der Schild fährt in den Sand
			var reach := Balance.get_float("shield.ult.radius")
			var shine := Color(0.55, 0.78, 1.0)
			rig.kick(-4.6, 1.5)
			rig.shiver(0.4, 1.2)
			rig.push_fov(9.0)
			_player.sword.dip(0.1)
			ring_of_dust(here, 7.0, 44)
			ground.crack(here, reach * 1.4, 0.8)
			ground.ring(here, reach, 0.26, shine)
			dirt(here + rig.get_view_forward() * 2.0, 40, 1.4)
			_player.sword.hitstop(0.09, 0.07)
			_colosseum.cheer(0.3)
		"legion":
			rig.kick(-1.2, randf_range(-0.6, 0.6))
			rig.shiver(0.25, 0.6)
			ring_of_dust(here, 5.0, 24)
		"throw":
			rig.kick(-0.5, -0.4)
		"echo":
			_start_slash(0.2 / _player.sword.attack_speed(), randf_range(-40.0, 40.0), 1.15, Color(0.55, 0.75, 1.0))
		"crescent":
			rig.push_fov(3.0)
		"tornado":
			rig.push_fov(5.0)
			rig.kick(1.2, 1.4)
		"tornado_end":
			var spot := Vector3(_player.sword.tornado.pos.x, 0.0, _player.sword.tornado.pos.y)
			ring_of_dust(spot, 3.5, 20)
		"smash", "smash_heavy":
			var heavy := kind == "smash_heavy"
			rig.kick(-3.0 if heavy else -2.0, randf_range(-0.6, 0.6))
			rig.shiver(0.2 if heavy else 0.13, 0.8 if heavy else 0.5)
			_player.sword.dip(0.07 if heavy else 0.045)
			ring_of_dust(ahead, 3.6 if heavy else 2.8, 22 if heavy else 15)
			ground.crack(ahead, 6.0 if heavy else 4.6, 1.0 if heavy else 0.45)
			ground.ring(ahead, Balance.get_float("hammer.smash.radius") + (0.8 if heavy else 0.0), 0.16, HAMMER_GLOW)
			dirt(ahead + rig.get_view_forward() * 0.6, 34 if heavy else 20, 1.3 if heavy else 1.0)
			_rocks_in_front(ahead, Balance.get_float("hammer.smash.radius") * 0.85, 9 if heavy else 6, 0.55 if heavy else 0.38)
			if not Settings.autotest:
				_player.sword.hitstop(0.06 if heavy else 0.04, 0.08)
		"leap":
			rig.push_fov(9.0)
			rig.kick(2.0, 0.0)
			ring_of_dust(here, 3.4, 24)
			dirt(here, 14, 1.2)
			ground.crack(here, 2.6, 0.4)
		"hang":
			rig.push_fov(4.0)
		"dive":
			rig.push_fov(12.0)
			rig.kick(-1.4, 0.0)
		"crash":
			rig.kick(-4.2, 1.0)
			rig.shiver(0.3, 1.1)
			rig.push_fov(-5.0)
			_player.sword.dip(0.12)
			ring_of_dust(here, 5.5, 40)
			ring_of_dust(here, 3.0, 18)
			ground.crack(here, 9.0, 1.0)
			ground.ring(here, Balance.get_float("hammer.leap.radius") + 1.2, 0.24, HAMMER_GLOW)
			dirt(here + rig.get_view_forward() * 2.2, 46, 1.5)
			_rocks_in_front(here, Balance.get_float("hammer.leap.radius") * 0.8, 13, 0.85)
			_player.sword.hitstop(0.07, 0.08)
		"storm_call": # der Hammer im Himmel, der erste Blitz lädt ihn auf
			_dark = true
			darkened.emit(1.0)
			rig.kick(2.5, 0.0)
			rig.shiver(0.9, 0.45)
			rig.push_fov(7.0)
			ring_of_dust(here, 7.0, 40)
			_charge_bolts()
		"storm_start":
			_dark = true
			darkened.emit(1.0)
			rig.kick(-2.0, 0.0)
			rig.push_fov(6.0)
			ground.ring(here, 10.0, 0.4, Color(0.7, 0.5, 1.0))
			_colosseum.cheer(0.3)
		"storm_end":
			rig.kick(-5.5, 1.0)
			rig.shiver(0.5, 1.3)
			_player.sword.dip(0.12)
			ground.crack(here, 11.0, 1.0)
			ground.ring(here, 11.0, 0.35, Color(0.8, 0.65, 1.0))
			ring_of_dust(here, 9.0, 50)
			for k in 7:
				var out := Vector2.from_angle(TAU * k / 7.0 + randf()) * randf_range(2.5, 7.0)
				ground.bolt(here + Vector3(out.x, 0.0, out.y))
			_player.sword.hitstop(0.14, 0.06)
			_colosseum.cheer(0.4)
		"special_hammer_throw", "special_sword_throw":
			rig.kick(-1.0, 1.4)
			rig.push_fov(5.0)
		"hammer_burst":
			var spot := Vector3(_player.sword.special.pos.x, 0.0, _player.sword.special.pos.z)
			ground.ring(spot, Balance.get_float("transforms.hammer_throw.burst_radius") + 0.6, 0.2, HAMMER_GLOW)
			ground.crack(spot, 6.0, 1.0)
			ring_of_dust(spot, 5.0, 26)
			dirt(spot, 30, 1.2)
			rig.shiver(0.2, 0.7)
		"sword_stuck":
			var spot := Vector3(_player.sword.special.pos.x, 0.0, _player.sword.special.pos.z)
			puff(spot, 4, 1.1)
			ground.ring(spot, 1.6, 0.16, Color(1.0, 0.72, 0.42))
		"weapon_caught":
			rig.kick(1.0, -0.8)
			sparks(here + Vector3.UP * 1.3 + rig.get_view_forward() * 0.7, -rig.get_view_forward(), 10, Color(1.0, 0.86, 0.6))
		"blink":
			rig.push_fov(16.0)
			puff(here, 8, 1.5)
			var chest := here + Vector3.UP * 1.1
			if _player.sword.weapon == "hammer":
				var goal := _player.sword.special._goal
				special.arc(chest, Vector3(goal.x, 1.1, goal.y))
		"thunder_land":
			rig.kick(-3.6, 1.0)
			rig.shiver(0.28, 1.0)
			rig.push_fov(-5.0)
			_player.sword.dip(0.1)
			ground.crack(here, 7.0, 1.0)
			ground.ring(here, Balance.get_float("transforms.thunder_step.radius") + 0.6, 0.2, HAMMER_GLOW)
			ring_of_dust(here, 5.0, 30)
			_rocks_in_front(here, 2.6, 8, 0.6)
			_player.sword.hitstop(0.05, 0.08)
		"phantom_strike":
			_start_slash(0.26, -8.0, 1.7, Color(0.8, 0.9, 1.0))
			rig.kick(-1.5, 2.4)
			rig.push_fov(-6.0)
			rig.shiver(0.2, 0.7)
			var reach := Balance.get_float("transforms.sword_throw.radius")
			ground.ring(here, reach, 0.18, NORMAL_SLASH)
			for k in 9:
				var out := Vector3.FORWARD.rotated(Vector3.UP, TAU * k / 9.0 + randf()) * reach * randf_range(0.5, 0.9)
				var across := out.cross(Vector3.UP).normalized() * randf_range(1.2, 2.0) + Vector3.UP * randf_range(-0.6, 0.6)
				special.line(here + out + Vector3.UP * 1.2 - across, here + out + Vector3.UP * 1.2 + across, 0.4, 0.26, SpecialFx.STEEL_GLOW)
			_player.sword.hitstop(0.06, 0.07)
		"special_storm_rod":
			rig.push_fov(4.0)
		"special_blade_rain", "special_blade_halo":
			rig.kick(1.6, 0.0)
			rig.push_fov(5.0)
		"rain_hit":
			rig.shiver(0.12, 0.25)
		"halo_burst":
			rig.kick(-1.6, 1.6)
			rig.push_fov(9.0)
			ground.ring(here, 6.0, 0.22, SpecialFx.STEEL_GLOW)
		"special_phalanx":
			rig.kick(-1.6, 0.8)
			rig.push_fov(6.0)
			ring_of_dust(here, 4.0, 22)
		"wall_break":
			rig.shiver(0.25, 0.7)
		"special_shield_surf":
			rig.push_fov(12.0)
			ring_of_dust(here, 4.0, 22)
		"surf_hit":
			rig.kick(-0.7, randf_range(-1.0, 1.0))
		"surf_end":
			rig.kick(-3.0, 1.0)
			_player.sword.dip(0.08)
			ground.ring(here, Balance.get_float("transforms.shield_surf.end_radius"), 0.2, Color(0.55, 0.78, 1.0))
			ground.crack(here, 6.0, 0.6)
			ring_of_dust(here, 6.0, 34)
		"special_aegis":
			rig.push_fov(-5.0)
			ground.ring(here, Balance.get_float("transforms.aegis.radius"), 0.25, SpecialFx.GOLD)
		"dome_hit":
			special.pulse_dome()
			rig.shiver(0.08, 0.25)
		"nova":
			rig.kick(-3.0, 1.5)
			rig.push_fov(12.0)
			rig.shiver(0.35, 1.0)
			ground.ring(here, Balance.get_float("transforms.aegis.nova_range") * 0.6, 0.2, SpecialFx.GOLD)
			ground.crack(here, 8.0, 0.8)
			ring_of_dust(here, 9.0, 46)
			_player.sword.hitstop(0.08, 0.08)
			_colosseum.cheer(0.3)
		"late_cut":
			rig.kick(0.0, 0.9)


## Der Blitzsturm beginnt: Drei Blitze fahren kurz nacheinander in den gereckten Hammer.
func _charge_bolts() -> void:
	for k in 3:
		var top := _player.global_position + _player.camera_rig.get_view_forward() * 0.9 + Vector3.UP * 2.9
		get_tree().create_timer(0.14 * k + 0.12).timeout.connect(func() -> void:
			special.arc(top + Vector3(randf_range(-3.0, 3.0), 9.0, randf_range(-3.0, 3.0)), top)
			sparks(top, Vector3.UP, 14, Color(0.8, 0.75, 1.0)))


## Eine Leiche platzt (Karte Volatile Corpses).
func _on_corpse_blast(pos: Vector3, radius: float) -> void:
	ground.ring(pos, radius, 0.16, Color(1.0, 0.25, 0.12))
	blood(pos + Vector3.UP * 0.9, Vector3.UP * 0.6, 40, 1.9)
	stain(pos, randf_range(1.8, 2.6))
	puff(pos, 4, 1.6)
	var near := clampf(1.0 - pos.distance_to(_player.global_position) / 10.0, 0.0, 1.0)
	_player.camera_rig.shiver(0.1, 0.35 * near)


## Nachbeben (Karte Tremor): Je näher man steht, desto mehr wackelt es.
func _on_tremor(pos: Vector3, radius: float) -> void:
	ground.ring(pos, radius, 0.25, HAMMER_GLOW)
	dirt(pos, 18, 1.0)
	ring_of_dust(pos, radius, 24)
	for k in 4:
		var out := Vector2.from_angle(randf() * TAU) * randf_range(0.6, radius * 0.7)
		ground.rock(pos + Vector3(out.x, 0.0, out.y), randf_range(0.3, 0.6))
	var near := clampf(1.0 - pos.distance_to(_player.global_position) / 12.0, 0.0, 1.0)
	_player.camera_rig.shiver(0.16, 0.6 * near)


## Eine Druckwelle läuft los (Konter, Erdspalt): Das Bild folgt der echten Front.
func _on_wave(wave: Dictionary) -> void:
	if special.is_wave(wave["kind"]):
		special.show_wave(wave)
	if wave["kind"] != "knives" and wave["kind"] != "blades":
		ground.show_wave(wave)


## Felszacken im Bogen vor dem Einschlag, damit man sie aus der Ich-Sicht auch sieht.
func _rocks_in_front(center: Vector3, radius: float, count: int, size: float) -> void:
	var forward := _player.camera_rig.get_view_forward()
	var middle := atan2(forward.z, forward.x)
	for k in count:
		var angle := middle + deg_to_rad(lerpf(-85.0, 85.0, (k + randf_range(0.2, 0.8)) / count))
		var out := Vector3(cos(angle), 0.0, sin(angle)) * radius * randf_range(0.85, 1.1)
		ground.rock(center + out, size * randf_range(0.7, 1.3))


# --- Effekte ---

## Erdbrocken fliegen hoch und fallen wieder herunter.
func dirt(pos: Vector3, count: int, power: float) -> void:
	count = _ration(count)
	for k in count:
		var out := Vector3(randf_range(-1.0, 1.0), 0.0, randf_range(-1.0, 1.0))
		var shade := randf_range(0.55, 1.0)
		var velocity := (out * 3.2 + Vector3.UP * randf_range(3.0, 7.5)) * power
		_blood.emit_particle(Transform3D(Basis.from_scale(Vector3(2.6, 1.0, 2.6) * randf_range(0.7, 1.9)), pos + out * 0.8), velocity, Color(0.46 * shade, 0.34 * shade, 0.2 * shade), Color.WHITE, FLAGS)
	puff(pos, count / 4, 2.2 * power)


func blood(pos: Vector3, direction: Vector3, count: int, power: float) -> void:
	count = _ration(count)
	for k in count:
		var spread := Vector3(randf_range(-1.0, 1.0), randf_range(-0.2, 1.3), randf_range(-1.0, 1.0))
		var velocity := (direction * randf_range(1.5, 5.0) + spread * 2.1) * power
		var shade := randf_range(0.55, 1.0)
		var size := randf_range(0.6, 1.7)
		_blood.emit_particle(Transform3D(Basis.from_scale(Vector3.ONE * size), pos + spread * 0.12), velocity, Color(0.2 * shade, 0.008 * shade, 0.008 * shade), Color.WHITE, FLAGS)


func sparks(pos: Vector3, direction: Vector3, count: int, color: Color) -> void:
	count = _ration(count)
	for k in count:
		var spread := Vector3(randf_range(-1.0, 1.0), randf_range(-0.6, 1.1), randf_range(-1.0, 1.0))
		_sparks.emit_particle(Transform3D(Basis.from_scale(Vector3.ONE * randf_range(0.5, 1.3)), pos), direction * randf_range(0.5, 3.0) + spread * 4.2, color, Color.WHITE, FLAGS)


func puff(pos: Vector3, count: int, size: float) -> void:
	count = _ration(count)
	for k in count:
		var spread := Vector3(randf_range(-1.0, 1.0), 0.0, randf_range(-1.0, 1.0))
		_dust.emit_particle(Transform3D(Basis.from_scale(Vector3.ONE * size * randf_range(0.6, 1.2)), pos + spread * 0.5 + Vector3.UP * 0.2), spread * 1.1 + Vector3.UP * randf_range(0.2, 1.0), Color(0.82, 0.72, 0.56, randf_range(0.18, 0.4)), Color.WHITE, FLAGS)


func ring_of_dust(center: Vector3, speed: float, count: int) -> void:
	count = _ration(count)
	for k in count:
		var angle := TAU * k / count + randf() * 0.2
		var out := Vector3(cos(angle), 0.0, sin(angle))
		_dust.emit_particle(Transform3D(Basis.from_scale(Vector3.ONE * randf_range(1.0, 1.9)), center + out * 0.7 + Vector3.UP * 0.2), out * speed * randf_range(0.8, 1.3) + Vector3.UP * randf_range(0.3, 1.2), Color(0.82, 0.72, 0.56, 0.4), Color.WHITE, FLAGS)


func stain(pos: Vector3, size: float) -> void:
	var height := 0.012 + 0.00005 * _next_stain
	_stains.set_instance_transform(_next_stain, Transform3D(Basis(Vector3.UP, randf() * TAU).scaled(Vector3(size, 1.0, size)), Vector3(pos.x, height, pos.z)))
	_stains.set_instance_custom_data(_next_stain, Color(randf(), _clock, randf_range(0.75, 1.0), 0.0))
	_next_stain = (_next_stain + 1) % STAINS


## Spur der Klinge, immer von rechts nach links. tilt_deg = Neigung: + = rechts oben nach links unten,
## 82 = senkrecht von oben, − = rechts unten nach links oben. Der Schildwurf zieht keine Spur.
func _start_slash(length: float, tilt_deg: float, size: float, tint: Color) -> void:
	if _player.sword.weapon == "schild" and tint == NORMAL_SLASH:
		return
	_slash_length = length
	_slash_time = 0.0
	_slash.rotation = Vector3(deg_to_rad(randf_range(-3.0, 3.0)), 0.0, deg_to_rad(tilt_deg + randf_range(-3.0, 3.0)))
	_slash.scale = Vector3.ONE * size
	if tint == NORMAL_SLASH and _player.rage.is_active():
		tint = Color(1.0, 0.4, 0.2)
	_slash_material.set_shader_parameter(&"tint", tint)
	_slash_material.set_shader_parameter(&"progress", 0.0)
	_slash.visible = true


# --- Aufbau ---

func _particles(amount: int, lifetime: float, mesh: Mesh, gravity: float, stretch: bool) -> GPUParticles3D:
	var node := GPUParticles3D.new()
	var process := ShaderMaterial.new()
	process.shader = preload("res://shaders/fx_particles.gdshader")
	process.set_shader_parameter(&"gravity", gravity)
	process.set_shader_parameter(&"drag", 0.4 if stretch else 2.6)
	process.set_shader_parameter(&"size_start", 1.0 if stretch else 0.5)
	process.set_shader_parameter(&"size_end", 0.15 if stretch else 1.5)
	process.set_shader_parameter(&"fade", 0.0 if stretch else 1.0)
	process.set_shader_parameter(&"sticks", stretch)
	node.process_material = process
	node.amount = amount
	node.lifetime = lifetime
	node.local_coords = false
	node.fixed_fps = 0
	node.interpolate = false
	node.emitting = false
	node.visibility_aabb = AABB(Vector3(-60, -2, -60), Vector3(120, 30, 120))
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if stretch:
		node.transform_align = GPUParticles3D.TRANSFORM_ALIGN_Y_TO_VELOCITY
	node.draw_pass_1 = mesh
	add_child(node)
	return node


func _box_mesh(size: Vector3, material: Material) -> BoxMesh:
	var mesh := BoxMesh.new()
	mesh.size = size
	mesh.material = material
	return mesh


func _drop_material(glowing: bool) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.vertex_color_use_as_albedo = true
	material.roughness = 0.35
	if glowing:
		material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		material.albedo_color = Color(2.6, 2.6, 2.6)
	return material


func _dust_mesh() -> QuadMesh:
	var mesh := QuadMesh.new()
	mesh.size = Vector2(0.9, 0.9)
	var material := StandardMaterial3D.new()
	material.vertex_color_use_as_albedo = true
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	material.billboard_keep_scale = true
	material.particles_anim_h_frames = 1
	material.particles_anim_v_frames = 1
	material.particles_anim_loop = false
	material.shading_mode = BaseMaterial3D.SHADING_MODE_PER_VERTEX
	material.proximity_fade_enabled = true
	material.proximity_fade_distance = 0.4
	var gradient := Gradient.new()
	gradient.set_color(0, Color.WHITE)
	gradient.set_color(1, Color(1.0, 1.0, 1.0, 0.0))
	var texture := GradientTexture2D.new()
	texture.gradient = gradient
	texture.fill = GradientTexture2D.FILL_RADIAL
	texture.fill_from = Vector2(0.5, 0.5)
	texture.fill_to = Vector2(1.0, 0.5)
	material.albedo_texture = texture
	mesh.material = material
	return mesh


func _create_stains() -> void:
	_stains = MultiMesh.new()
	_stains.transform_format = MultiMesh.TRANSFORM_3D
	_stains.use_custom_data = true
	var plane := PlaneMesh.new()
	plane.size = Vector2.ONE
	_stain_material = ShaderMaterial.new()
	_stain_material.shader = preload("res://shaders/stain.gdshader")
	plane.material = _stain_material
	_stains.mesh = plane
	_stains.instance_count = STAINS
	for k in STAINS:
		_stains.set_instance_transform(k, Transform3D(Basis.from_scale(Vector3.ONE * 0.001), Vector3(0.0, -5.0, 0.0)))
	clear()
	var instance := MultiMeshInstance3D.new()
	instance.multimesh = _stains
	instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	instance.custom_aabb = AABB(Vector3(-32, -1, -22), Vector3(64, 2, 44))
	add_child(instance)


## Bogen (Kreisring-Ausschnitt) vor der Kamera, UV.x = entlang des Schlags, UV.y = nach außen.
func _create_slash() -> void:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var steps := 28
	for s in steps:
		for corner: Array in [[0, 0], [1, 0], [1, 1], [0, 0], [1, 1], [0, 1]]:
			var u := float(s + corner[0]) / steps
			var v := float(corner[1])
			var angle := lerpf(deg_to_rad(78.0), deg_to_rad(-78.0), u)
			var radius := lerpf(0.75, 1.75, v)
			tool.set_uv(Vector2(u, v))
			# Außen höher als innen (wie ein Trichter), sonst sähe man das Band nur von der Kante.
			tool.add_vertex(Vector3(sin(angle) * radius, lerpf(-0.62, -0.12, v), -cos(angle) * radius))
	_slash_material = ShaderMaterial.new()
	_slash_material.shader = preload("res://shaders/slash.gdshader")
	_slash_material.render_priority = 20
	_slash = MeshInstance3D.new()
	_slash.mesh = tool.commit()
	_slash.material_override = _slash_material
	_slash.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_slash.visible = false
	_player.camera_rig.get_camera().add_child(_slash)
