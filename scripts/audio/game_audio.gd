class_name GameAudio
extends Node
## Verbindet das Spiel mit den Geräuschen (Sfx): Kampf, Publikum und Musik.
## Das Publikum ist immer zu hören und tobt lauter, je besser die Stimmung (Colosseum.mood).
## Die Musik hat drei Ebenen, die gleichzeitig laufen: Grundstimmung, Kampf-Trommeln und Riesen-Hörner.
## Je nach Lage werden sie weich ein- und ausgeblendet.

var _player: Player
var _enemies: EnemyManager
var _colosseum: Colosseum
var _spawner: Node

var _music: AudioStreamPlayer
var _layers: AudioStreamSynchronized
var _layer_levels := PackedFloat32Array([0.0, 0.0, 0.0])
var _crowd_calm: AudioStreamPlayer
var _crowd_wild: AudioStreamPlayer
var _wild := 0.0
var _last_thunder := 0 # Millisekunden
var _heat := 0.0 # 0 = Ruhe, 1 = mitten im Kampf
var _walked := 0.0
var _last_position := Vector3.ZERO
var _orb_step := 0
var _orb_time := -10.0
var _heart := 0.0
var _kills: Array[float] = []
var _clock := 0.0
var _favor_low := false


func setup(player: Player, enemies: EnemyManager, colosseum: Colosseum, spawner: Node, orbs: Node, gifts: Node) -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_player = player
	_enemies = enemies
	_colosseum = colosseum
	_spawner = spawner
	_layers = AudioStreamSynchronized.new()
	_layers.stream_count = 3
	for k in 3:
		_layers.set_sync_stream(k, Sfx.looped(["music_calm", "music_battle", "music_boss"][k]))
		_layers.set_sync_stream_volume(k, -60.0)
	_music = _loop_player(_layers, &"Music")
	_crowd_calm = _loop_player(Sfx.looped("crowd_calm"), &"Crowd")
	_crowd_wild = _loop_player(Sfx.looped("crowd_wild"), &"Crowd")

	enemies.enemy_struck.connect(_on_struck)
	enemies.enemy_swung.connect(func(pos: Vector3, type: int) -> void: Sfx.play_at("enemy_swing", pos + Vector3.UP * 1.4))
	enemies.attack_parried.connect(func(_pos: Vector3) -> void: Sfx.play("parry"))
	enemies.player_hit.connect(func(damage: float, _type: int, from: Vector3) -> void:
		Sfx.play("hurt", clampf(damage * 0.3 - 4.0, -4.0, 4.0))
		Sfx.play_at("hit", from + Vector3.UP * 1.4))
	enemies.attack_warned.connect(func(pos: Vector3, _parryable: bool) -> void:
		if randf() < 0.3:
			Sfx.play_at("enemy_shout", pos + Vector3.UP * 1.6))
	enemies.spell_cast.connect(func(blessing: bool, from: Vector3) -> void: Sfx.play_at("spell" if blessing else "curse", from + Vector3.UP * 1.8))
	enemies.player_cursed.connect(func(_kind: int, _from: Vector3) -> void: Sfx.play("curse", -3.0))
	enemies.player_knocked.connect(func(_d: Vector3, _m: float, _s: float) -> void: Sfx.play("slam", -5.0, 1.3))
	enemies.enemy_dropped.connect(func(pos: Vector3, force: float) -> void: Sfx.play_at("body_fall", pos, force * 5.0 - 4.0))
	enemies.arrow_shot.connect(func(pos: Vector3) -> void: Sfx.play_at("bow", pos + Vector3.UP * 1.4))
	# Alarm (Fabi 2026-12-28: "wie so ein Missile-Alarm"): dicht am Ohr und aus der richtigen Richtung,
	# damit man mit geschlossenen Augen parieren könnte.
	enemies.archer_ready.connect(func(pos: Vector3) -> void: Sfx.play_at("arrow_alarm", _near_ear(pos)))
	enemies.spear_charging.connect(func(pos: Vector3) -> void: Sfx.play_at("spear_alarm", _near_ear(pos)))
	enemies.charge_bounced.connect(func(pos: Vector3) -> void: Sfx.play_at("block", pos + Vector3.UP * 1.2, 3.0))
	enemies.arrow_reflected.connect(func(pos: Vector3) -> void: Sfx.play_at("arrow_hit", pos + Vector3.UP * 1.2, 2.0, 1.3))
	player.sword.countered.connect(func(kills: int) -> void:
		if kills >= 3:
			_cheer(minf(1.0, 0.25 + kills * 0.06)))
	player.sword.acted.connect(_on_acted)
	player.sword.lightning.connect(func(pos: Vector3) -> void:
		var now := Time.get_ticks_msec()
		if now - _last_thunder > 230: # im Blitzsturm kommen 14 pro Sekunde, dazwischen knistert es nur
			_last_thunder = now
			Sfx.play_at("thunder", pos + Vector3.UP, 0.0, randf_range(0.95, 1.15))
		else:
			Sfx.play_at("zap", pos + Vector3.UP, 2.0))
	player.sword.arced.connect(func(_from: Vector3, to: Vector3) -> void: Sfx.play_at("zap", to))
	player.sword.ghosts.struck.connect(func(kind: int, pos: Vector3) -> void:
		if kind == Ghosts.Kind.SHIELD:
			Sfx.play_at("block", pos, 1.0, 0.9)
		else:
			Sfx.play_at("cut" if kind == Ghosts.Kind.BLADE else "soul", pos, 2.0))
	player.kill_powers.defied.connect(func() -> void:
		Sfx.play("dome", 6.0, 0.7)
		Sfx.play("roar", 0.0, 1.1)
		_cheer(0.8))
	player.sword.burst.connect(func(pos: Vector3, _radius: float, _color: Color) -> void: Sfx.play_at("smash", pos + Vector3.UP, 0.0, 1.25))
	player.kill_powers.exploded.connect(func(pos: Vector3, _radius: float) -> void: Sfx.play_at("smash", pos + Vector3.UP, -3.0, randf_range(1.35, 1.6)))
	player.sword.tremor.connect(func(pos: Vector3, _radius: float) -> void: Sfx.play_at("smash", pos, 0.0, 0.7))
	player.rage.started.connect(func() -> void:
		Sfx.play("roar")
		_cheer(0.4))
	player.stunned_long.connect(func(_seconds: float) -> void: Sfx.play("stunned"))
	player.favor.rewarded.connect(func(_gift: int) -> void: _cheer(0.6))
	player.favor.emptied.connect(func() -> void:
		Sfx.play("boo", 4.0)
		Sfx.play("gong"))
	player.experience.leveled_up.connect(func(_level: int) -> void: Sfx.play("level_up"))
	player.health.died.connect(func() -> void:
		Sfx.play("death_player")
		Sfx.play("gong")
		Sfx.play("gasp"))
	spawner.wave_started.connect(func(_number: int) -> void:
		Sfx.play("horn")
		_cheer(0.5))
	orbs.orb_collected.connect(_on_orb)
	gifts.landed.connect(func(pos: Vector3) -> void: Sfx.play_at("gift", pos, 0.0, 1.0, 0))
	gifts.picked_up.connect(func() -> void: Sfx.play("gift", 0.0, 1.0, 1))
	colosseum.gate_opened.connect(func(pos: Vector3) -> void: Sfx.play_at("gate", pos))
	enemies.boss_event.connect(_on_boss_event)
	enemies.boss_died.connect(func(pos: Vector3) -> void:
		Sfx.play_at("giant_roar", pos + Vector3.UP * 3.0, 0.0, 0.8, 1)
		Sfx.play("cheer_big"))
	_last_position = player.global_position


## Töne des Riesen. "started" heißt: Das Riesentor geht auf.
func _on_boss_event(kind: String, pos: Vector3) -> void:
	var head := pos + Vector3.UP * 3.5
	match kind:
		"step":
			Sfx.play_at("giant_step", pos)
		"roar", "enrage":
			Sfx.play_at("giant_roar", head, 0.0, 1.0 if kind == "roar" else 1.08, 0)
			Sfx.play("gasp")
		"grunt":
			Sfx.play_at("giant_grunt", head)
		"inhale":
			Sfx.play_at("giant_inhale", head, 4.0)
		"bellow":
			Sfx.play_at("giant_bellow", head, 5.0)
			Sfx.play("gasp")
		"swing", "throw":
			Sfx.play_at("giant_swing", head)
		"stomp":
			Sfx.play_at("slam", pos, 6.0, 0.75)
		"rock_hit":
			Sfx.play_at("rock_hit", pos)
		"stagger":
			Sfx.play_at("giant_roar", head, -4.0, 1.1, 1)
			_cheer(0.5)
		"break":
			Sfx.play("stance_break")
			Sfx.play_at("giant_roar", head, 0.0, 0.85, 1)
			_cheer(0.9)
		"execute":
			Sfx.play("counter", 2.0, 0.85)
			Sfx.play("slam", 3.0, 0.8)
			Sfx.play_at("giant_roar", head, 2.0, 1.2, 1)
			Sfx.play("cheer_big")
		"wave":
			Sfx.play_at("slam", pos, 5.0, 0.85)
			Sfx.play("lift", -4.0, 1.4)
		"leap":
			Sfx.play_at("giant_roar", head, -2.0, 1.25, 0)
		"rock_back":
			Sfx.play("throw", 4.0, 0.7)
		"rock_return_hit":
			Sfx.play_at("rock_hit", head, 3.0, 1.2)
			Sfx.play_at("giant_grunt", head, 3.0)
		"fall":
			Sfx.play_at("giant_fall", pos)


## Neuer Run: Stimmung zurück auf Anfang.
func reset() -> void:
	_kills.clear()
	_favor_low = false
	_heat = 0.0
	_last_position = _player.global_position


func _process(delta: float) -> void:
	if _player == null or Sfx.is_silent():
		return
	_clock += delta
	if not _music.playing:
		_music.play()
		_crowd_calm.play()
		_crowd_wild.play(3.7)
	var paused := get_tree().paused
	_update_music(delta, paused)
	_update_crowd(delta, paused)
	if paused:
		return
	_update_steps()
	_update_heartbeat(delta)
	var low := _player.favor.is_warning()
	if low and not _favor_low:
		Sfx.play("low_favor")
		Sfx.play("boo")
	_favor_low = low


func _update_music(delta: float, paused: bool) -> void:
	var near := 0
	var here := Vector2(_player.global_position.x, _player.global_position.z)
	for pos in _enemies.get_positions():
		if pos.distance_squared_to(here) < 64.0:
			near += 1
	_heat = move_toward(_heat, clampf(near / 6.0, 0.0, 1.0), delta * (0.5 if near > 0 else 0.12))
	var boss := _enemies.get_boss_index() >= 0
	var goals := [0.9, 0.0 if paused else lerpf(0.0, 0.85, _heat), 0.0 if not boss else (0.35 if paused else 0.95)]
	if boss:
		goals[0] = 0.4
		goals[1] = 0.25 if paused else 0.85
	for k in 3:
		_layer_levels[k] = move_toward(_layer_levels[k], goals[k], delta * 0.8)
		_layers.set_sync_stream_volume(k, linear_to_db(maxf(_layer_levels[k], 0.001)))
	_music.volume_db = move_toward(_music.volume_db, -17.0 if paused else -13.0, delta * 20.0)


func _update_crowd(delta: float, paused: bool) -> void:
	_wild = lerpf(_wild, clampf(_colosseum.mood, 0.0, 1.0), minf(1.0, delta * 2.5))
	_crowd_calm.volume_db = linear_to_db(0.16 * (0.55 if paused else 1.0))
	_crowd_wild.volume_db = linear_to_db(maxf(0.0005, 0.02 + 0.3 * pow(_wild, 1.3)) * (0.5 if paused else 1.0))


func _update_steps() -> void:
	var here := _player.global_position
	var moved := Vector2(here.x - _last_position.x, here.z - _last_position.z).length()
	_last_position = here
	if not _player.is_on_floor() or _player.is_dashing() or moved > 2.0:
		return
	_walked += moved
	if _walked >= 2.3:
		_walked = 0.0
		Sfx.play("step")


func _update_heartbeat(delta: float) -> void:
	var share := _player.health.current / maxf(1.0, _player.health.maximum)
	if share <= 0.0 or (share > 0.25 and not _player.rage.is_active()):
		_heart = 0.0
		return
	_heart -= delta
	if _heart <= 0.0:
		_heart = 0.62 if _player.rage.is_active() else 0.85
		Sfx.play("heartbeat")


func _on_struck(pos: Vector3, _direction: Vector3, type: int, killed: bool, blocked: bool) -> void:
	var chest := pos + Vector3.UP * 1.2
	if blocked:
		Sfx.play_at("block", chest)
	elif killed:
		Sfx.play_at("kill", chest)
		if randf() < 0.5:
			Sfx.play_at("enemy_die", chest)
		_count_kill()
	else:
		Sfx.play_at("hit", chest)


## Viele Kills in kurzer Zeit: Das Publikum jubelt hörbar auf (KONZEPT Juice: ab 5 in 1 s).
func _count_kill() -> void:
	_kills.append(_clock)
	while not _kills.is_empty() and _clock - _kills[0] > 1.0:
		_kills.pop_front()
	if _kills.size() >= 5:
		_kills.clear()
		_cheer(0.35)


func _cheer(amount: float) -> void:
	_colosseum.cheer(amount)
	Sfx.play("cheer", lerpf(-3.0, 4.0, clampf(amount, 0.0, 1.0)))


func _on_acted(kind: String) -> void:
	match kind:
		"swing":
			var finisher := _player.sword.combo_step == 2
			Sfx.play("swing_heavy" if finisher else "swing", -1.0 if finisher else 0.0, 1.0 + 0.12 * (_player.sword.attack_speed() - 1.0) + (0.12 if finisher else 0.0))
		"counter", "smash_start":
			Sfx.play("swing_heavy", 0.0, 1.0 if kind == "counter" else 0.8)
		"counter_hit":
			Sfx.play("counter")
		"smash", "smash_heavy":
			Sfx.play("smash", 2.0 if kind == "smash_heavy" else -1.0, 0.85 if kind == "smash_heavy" else 1.0)
		"leap":
			Sfx.play("dash", 0.0, 0.8)
		"crash":
			Sfx.play("slam", 1.0, 0.95)
			Sfx.play("smash", 1.0, 0.7)
		"storm_call":
			Sfx.play("lift")
			Sfx.play("thunder", 2.0, 0.9)
		"storm_start":
			Sfx.play("storm")
		"storm_end":
			Sfx.play("slam", 4.0, 0.75)
			Sfx.play("thunder", 5.0, 0.8)
		"thunder_land", "hammer_burst":
			Sfx.play("slam", 0.0, 1.0)
			Sfx.play("thunder", 2.0)
		"special_hammer_throw", "special_sword_throw":
			Sfx.play("throw", 4.0, 0.8)
			Sfx.play("swing_heavy", 0.0, 0.85)
		"special_storm_rod":
			Sfx.play("throw", 2.0, 0.7)
			Sfx.play("storm", -5.0, 1.15)
		"special_blade_rain", "special_blade_halo":
			Sfx.play("hush", 0.0, 1.2)
			Sfx.play("cut", 4.0, 0.7)
		"special_phalanx", "legion":
			Sfx.play("legion", 0.0, 1.0 if kind == "legion" else 0.85)
		"special_shield_surf":
			Sfx.play("dash", 0.0, 0.8)
			Sfx.play("surf")
		"special_aegis":
			Sfx.play("dome")
		"blink":
			Sfx.play("blink")
		"sword_stuck":
			Sfx.play("block", 0.0, 0.7)
		"weapon_caught":
			Sfx.play("catch", 2.0, 0.85)
		"phantom_strike":
			Sfx.play("cuts_open", -4.0, 1.25)
		"halo_burst":
			Sfx.play("cuts_open", -6.0, 1.4)
		"rain_hit":
			Sfx.play("cut", 0.0, randf_range(0.7, 0.9))
			Sfx.play("arrow_hit", -3.0, 0.8)
		"flurry":
			Sfx.play("swing", 0.0, randf_range(1.25, 1.5))
			Sfx.play("cut", 2.0)
		"late_cut":
			Sfx.play("cut", 4.0, 0.9)
			Sfx.play("cut", 1.0, 1.2)
		"hush":
			Sfx.play("hush")
		"cuts_open":
			Sfx.play("cuts_open", 2.0)
			_cheer(0.4)
		"wall_break", "surf_end":
			Sfx.play("smash", 1.0, 1.1)
			Sfx.play("block", 2.0, 0.7)
		"surf_hit", "dome_hit":
			Sfx.play("block", -2.0, 0.8)
		"nova":
			Sfx.play("counter", 1.0, 0.8)
			Sfx.play("dome", 2.0, 1.3)
		"knives":
			Sfx.play("throw", 0.0, 1.4)
			Sfx.play("cut", 0.0, 1.3)
		"phantoms":
			Sfx.play("cut", -2.0, 0.75)
		"throw":
			Sfx.play("throw")
		"crescent":
			Sfx.play("swing_heavy", 1.0, 1.25)
		"echo":
			Sfx.play("swing", -3.0, 1.3)
		"tornado":
			Sfx.play("tornado")
			Sfx.play("dash", -2.0, 0.7)
		"tornado_end":
			Sfx.play("dash", -7.0, 0.6)
		"hang":
			Sfx.play("swing", -10.0, 0.6)
		"dive":
			Sfx.play("swing_heavy", 0.0, 0.75)
		"execute":
			pass # Ton kommt vom Riesen (boss_event)
		"dash":
			Sfx.play("dash")
		"land", "slam":
			Sfx.play("slam", 0.0 if kind == "slam" else -4.0)
		"ult":
			Sfx.play("swing_heavy", 2.0, 0.85)
			_cheer(0.3)
		"catch", "parry_fail":
			Sfx.play(kind)


## Punkt drei Meter neben dem Ohr, in Richtung von "pos".
func _near_ear(pos: Vector3) -> Vector3:
	var ear := _player.global_position + Vector3.UP * 1.6
	var way := pos + Vector3.UP * 1.6 - ear
	return ear + way.limit_length(3.0)


func _on_orb(_value: int) -> void:
	# Schnell hintereinander gesammelte Kugeln klingen immer höher (Tonleiter).
	_orb_step = _orb_step + 1 if _clock - _orb_time < 0.5 else 0
	_orb_time = _clock
	var scale := [0, 2, 4, 7, 9, 12, 14, 16, 19, 21, 24]
	Sfx.play("orb", 0.0, pow(2.0, scale[mini(_orb_step, scale.size() - 1)] / 12.0))


func _loop_player(stream: AudioStream, bus: StringName) -> AudioStreamPlayer:
	var node := AudioStreamPlayer.new()
	node.stream = stream
	node.bus = bus
	node.volume_db = -40.0
	add_child(node)
	return node
