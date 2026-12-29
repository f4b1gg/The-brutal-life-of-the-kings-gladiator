extends "res://tests/check_base.gd"
## Werkzeug (kein Check): Ein Bot spielt ganze Runs ab Welle 1 und schreibt pro Run eine Zeile "BOT {...}".
## Damit stellt man die Schwierigkeit nach Zahlen ein. Schnell, weil ohne Fenster und ohne Echtzeit:
##   Godot --headless --fixed-fps 60 --path . res://tests/bot_runs.tscn -- <waffe> <koennen> <startzahl> [runs] [welle]
## Viele Runs gleichzeitig und die Auswertung als Tabelle: python tools/bot_table.py
##
## Mit Fenster und Bildern: ... <waffe> <koennen> <startzahl> 1 <welle oder 0> <Ordner> [Sekunden zwischen Bildern]
##
## Statt der Welle "endlos": Er spielt den Endlos-Modus, bis er fällt.
##
## Können: "neu" (sieht wenig, pariert selten), "normal", "gut". Der Bot benutzt dieselben Eingaben wie
## ein Mensch (Bewegungstasten, Maus-Tasten, Leertaste, Q, E) und sieht nur, was gerade passiert.
## Er ist kein Mensch: Die Zahlen zeigen, ob eine Änderung leichter oder schwerer macht, mehr nicht.

var SKILLS := {
	# parry = Anteil der Schläge, auf die er reagiert (außerhalb des Bilds halb so oft), late = so viele
	# Sekunden streut sein Timing, dodge = Anteil der roten Angriffe, denen er ausweicht, turn = Grad pro
	# hunt = wie oft er mit dem Rechtsklick auf Schützen und Magier losgeht, rage = zündet Rage unter diesem
	# Anteil Leben, turn und think wie folgt: turn = Grad pro
	# Sekunde, think = Sekunden zwischen zwei Entscheidungen, smart = wählt Schadens-Karten.
	"neu": {"parry": 0.12, "late": 0.13, "dodge": 0.35, "turn": 260.0, "think": 0.7, "smart": false, "keep": 0.35, "hunt": 0.1, "rage": 0.4, "tornado": 0.15},
	"normal": {"parry": 0.32, "late": 0.08, "dodge": 0.65, "turn": 420.0, "think": 0.4, "smart": false, "keep": 0.7, "hunt": 0.3, "rage": 0.5, "tornado": 0.5},
	"gut": {"parry": 0.6, "late": 0.045, "dodge": 0.88, "turn": 640.0, "think": 0.22, "smart": true, "keep": 1.0, "hunt": 0.6, "rage": 0.6, "tornado": 1.0},
}
const RANGE := {"schwert": 2.9, "schild": 5.5, "hammer": 2.6}
const REACH := {"schwert": 4.4, "schild": 12.0, "hammer": 4.0}
const MAX_TIME := 1500.0
const MAX_ENDLESS := 420.0

var _main: Node
var _player: Player
var _manager: EnemyManager
var _spawner: WaveSpawner
var _stats: RunStats
var _skill: Dictionary
var _weapon := "schwert"
var _rng := RandomNumberGenerator.new()
var _think_left := 0.0
var _strafe := 1.0
var _strafe_left := 0.0
var _target_id := -1
var _lunge_left := 0.0 # > 0: Er dreht sich gerade zu einem Fernkämpfer, um hinzuspringen
var _attacking := false
var _held := {}
var _seen := {} # id → Zeitpunkt, zu dem er pariert (-1 = verschläft den Schlag)
var _dodge_roll := {} # Angriff des Riesen → weicht er aus?
var _waves: Array = []
var _last_wave := 0
var _rage_wait := 0.0
var _air_time := 0.0 # Hammersprung: so lange fliegt er schon
var _air_goal := Vector2.ZERO
var _most := 0
var _boss_start := -1.0
var _folder := ""
var _photos := {}
var _photo_gap := 12.0
var _photo_next := 0.0
var _perf := {}
var _perf_last := 0
var _perf_steps := PackedFloat32Array()


func _ready() -> void:
	var args := OS.get_cmdline_user_args()
	_weapon = args[0]
	_skill = SKILLS[args[1]]
	var start := int(args[2])
	var runs := int(args[3]) if args.size() > 3 else 1
	seed(start)
	_rng.seed = start
	_main = load_main(true, false, true, true)
	Settings.extras = true
	_player = _main.get_node("Player")
	_manager = _main.get_node("EnemyManager")
	_spawner = _main.get_node("WaveSpawner")
	_stats = _main.get_node("RunStats")
	_main.get_node("BossFight").enabled = true
	if args.size() > 5:
		_folder = args[5]
		_photo_gap = float(args[6]) if args.size() > 6 else 12.0
		DirAccess.make_dir_recursive_absolute(_folder)
		_connect_photos()
	else:
		_main.get_node("HUD").process_mode = Node.PROCESS_MODE_DISABLED
	_spawner.wave_started.connect(_on_wave)
	_main.get_node("BossFight").started.connect(func() -> void:
		_note("riese")
		_boss_start = _stats.time)
	Settings.weapon = _weapon
	_player.equip(_weapon)
	for run in runs:
		_waves.clear()
		_most = 0
		_boss_start = -1.0
		if run > 0:
			_main.start_run()
			_player.equip(_weapon)
		if args.size() > 4 and args[4] == "endlos":
			_main.start_endless()
			# Zum Eingrenzen von Fehlern: BOT_START = mit dieser Sekunde beginnen, BOT_OFF = Teile abschalten.
			_main.endless.time = float(OS.get_environment("BOT_START"))
			var off := OS.get_environment("BOT_OFF")
			if off.contains("riese"):
				Balance._data["endless"]["giant_every"] = 100000.0
			if off.contains("tornado"):
				_skill["tornado"] = 0.0
			if off.contains("karten"):
				_player.upgrades.reset()
			if OS.get_environment("BOT_CARDS") == "alle":
				_take_all_cards()
			if off.contains("effekte"):
				for part: Node in [_main.get_node("CombatFx"), _main.get_node("GameAudio")]:
					part.process_mode = Node.PROCESS_MODE_DISABLED
		elif args.size() > 4 and int(args[4]) > 0:
			_skip_to(int(args[4]))
		await _play()
		var result: Dictionary = _stats.result("")
		var end := _main.get_node("DeathScreen")
		result["cause"] = "victory" if end.get_node("%Title").text == Texts.t("victory_title") and end.is_open() else ("favor" if end.get_node("%Title").text == Texts.t("death_favor_title") and end.is_open() else (_stats.last_hit if end.is_open() else "zeit"))
		result.merge({"skill": args[1], "seed": start + run, "waves": _waves.duplicate(true), "most": _most, "boss_time": roundi(_stats.time - _boss_start) if _boss_start >= 0.0 else -1,
			"boss_left": snappedf(_manager.get_boss_info().get("health", 0.0), 0.01)}, true)
		result["won"] = result["cause"] == "victory"
		result.erase("date")
		print("BOT " + JSON.stringify(result))
	get_tree().quit()


## Zum Messen: jede Karte dieser Waffe auf die höchste Stufe (so sah Fabis 7-Minuten-Lauf am Ende aus).
func _take_all_cards() -> void:
	for id in _player.upgrades.get_available_ids():
		while not _player.upgrades.is_maxed(id):
			_player.upgrades.pick(id)


## BOT_PERF=1 (mit Fenster, ohne --fixed-fps): alle 5 Sekunden Bildrate, längstes Bild, Rechenzeit und
## alles, was sich ansammeln könnte.
func _process(delta: float) -> void:
	if OS.get_environment("BOT_PERF").is_empty():
		return
	var now := Time.get_ticks_usec()
	if _perf_last > 0:
		var step := (now - _perf_last) / 1000.0
		_perf["frames"] = _perf.get("frames", 0) + 1
		_perf["sum"] = _perf.get("sum", 0.0) + step
		_perf["worst"] = maxf(_perf.get("worst", 0.0), step)
		_perf["slow"] = _perf.get("slow", 0) + (1 if step > 20.0 else 0)
		_perf_steps.append(step)
		_perf["physics"] = _perf.get("physics", 0.0) + Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS) * 1000.0
		_perf["process"] = _perf.get("process", 0.0) + Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0
		_perf["manager"] = _perf.get("manager", 0.0) + _manager.last_update_ms
	_perf_last = now
	if _perf.get("sum", 0.0) < 5000.0:
		return
	var count: float = _perf["frames"]
	var steps := _perf_steps.duplicate()
	steps.sort()
	_perf_steps.clear()
	print("PERF %3d s: %3d Gegner, %.0f fps, 95 %% unter %.1f, 99 %% unter %.1f, laengstes %.0f ms, %d langsame | Physik %.1f (Gegner %.1f), Process %.1f ms | Aufrufe %d, Primitive %dk, Nodes %d, Objekte %d, Waisen %d, Kugeln %d, Speicher %d MB, Tempo x%.2f" % [
		roundi(_stats.time), _manager.get_count(), 1000.0 * count / _perf["sum"], steps[int(steps.size() * 0.95)], steps[int(steps.size() * 0.99)], _perf["worst"], _perf["slow"], _perf["physics"] / count, _perf["manager"] / count, _perf["process"] / count,
		Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME), Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME) / 1000, Performance.get_monitor(Performance.OBJECT_NODE_COUNT), Performance.get_monitor(Performance.OBJECT_COUNT), Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT),
		_main.get_node("XpOrbs")._count, Performance.get_monitor(Performance.MEMORY_STATIC) / 1048576, (_stats.time - _perf.get("start", _stats.time)) / 5.0])
	_perf = {"start": _stats.time}


## Abkürzung: ab Welle "wave" (9 = nur der Riese) mit so vielen Karten, wie der Bot bis dahin hätte.
func _skip_to(wave: int) -> void:
	_player.experience.grant_level_ups([0, 0, 1, 3, 5, 7, 9, 11, 13, 14][clampi(wave, 0, 9)])
	if wave >= 9:
		_spawner.stop()
		_main.get_node("BossFight").start(1.0)
	else:
		_spawner.start_wave(wave)


func _play() -> void:
	var end := _main.get_node("DeathScreen")
	var endless: EndlessMode = _main.endless
	var next_line := 0.0
	while not end.is_open() and _stats.time < (MAX_ENDLESS if endless.active else MAX_TIME):
		await get_tree().physics_frame
		if endless.active and _stats.time >= next_line:
			next_line += 20.0
			print("  %3d s: %3d da, +%.0f/s, %4d Kills, Leben %3.0f/%3.0f, Level %d, %d Treffer, Takt %.1f ms, wirklich %d s" % [roundi(_stats.time), _manager.get_count(), endless.rate(), _stats.kills, _player.health.current, _player.health.maximum, _player.experience.level, _stats.hits_taken, _manager.last_update_ms, Time.get_ticks_msec() / 1000])
		if _folder != "" and _stats.time >= _photo_next:
			_photo_next = _stats.time + _photo_gap
			await RenderingServer.frame_post_draw
			get_viewport().get_texture().get_image().save_png("%s/%s_%04d_w%d.png" % [_folder, _weapon, roundi(_stats.time), _spawner.wave])
		if _main.get_node("LevelUpScreen").is_open():
			_release_all()
			_pick_card()
		elif not get_tree().paused:
			_step(1.0 / 60.0)
	_release_all()


## Mit Ordner: dazu Bilder von besonderen Momenten, je Art höchstens drei, kurz nach dem Ereignis.
func _connect_photos() -> void:
	var delays := {"counter_hit": 0.12, "smash_heavy": 0.12, "crash": 0.08, "lift": 0.6, "skyfall": 0.07, "swing": 0.06, "slam": 0.08}
	_player.sword.acted.connect(func(kind: String) -> void:
		if delays.has(kind):
			_photo_moment(kind, delays[kind]))
	_player.sword.countered.connect(func(kills: int) -> void: _photo_moment("ruf%d" % kills, 0.1))
	_manager.arrow_shot.connect(func(_pos: Vector3) -> void: _photo_moment("pfeil", 0.12))
	_manager.arrow_reflected.connect(func(_pos: Vector3) -> void: _photo_moment("pfeil_zurueck", 0.06))
	_player.sword.lightning.connect(func(_pos: Vector3) -> void: _photo_moment("blitz", 0.05))


func _photo_moment(kind: String, delay: float) -> void:
	var count: int = _photos.get(kind, 0)
	if count >= 3:
		return
	_photos[kind] = count + 1
	await get_tree().create_timer(delay, true, false, true).timeout
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("%s/%s_%s_%d.png" % [_folder, _weapon, kind, count])


func _on_wave(number: int) -> void:
	_note(str(number))


func _note(title: String) -> void:
	_waves.append({"w": title, "t": roundi(_stats.time), "hp": roundi(_player.health.current), "lv": _player.experience.level, "kills": _stats.kills, "alive": _manager.get_count(), "favor": roundi(_player.favor.value), "dmg": roundi(_stats.damage_taken)})


# --- Karten ---

func _pick_card() -> void:
	var screen := _main.get_node("LevelUpScreen")
	if not screen.accepts_input():
		return
	var choices: PackedStringArray = screen.get_choices()
	var best := _rng.randi_range(0, choices.size() - 1)
	if _skill["smart"]:
		var score := -1.0
		for k in choices.size():
			var id := choices[k]
			var value := _rng.randf()
			for word: Array in [["cleave_damage", 5.0], ["throw_damage", 5.0], ["attack_speed", 4.0], ["max_hp", 3.0], ["cooldown", 2.0], ["leap", 3.0], ["ricochet", 4.0], ["fan", 5.0], ["ult", 1.5], ["hammer_damage", 5.0], ["hammer_radius", 4.0], ["fissure", 4.0], ["pickup", -1.0], ["crescent", 4.0], ["echo", 4.0], ["burst", 4.0], ["twin", 4.0], ["tornado_prey", 3.0], ["tornado_slip", 2.0], ["corpse", 3.5], ["jupiter", 3.0], ["harvest", 2.5], ["counter_damage", 2.0]]:
				if id.contains(word[0]):
					value += word[1]
			if value > score:
				score = value
				best = k
	screen.choose(best)


# --- Denken und Handeln ---

func _step(delta: float) -> void:
	if not _player.health.is_alive():
		_release_all()
		return
	var positions := _manager.get_positions()
	var types := _manager.get_types()
	var ids := _manager.get_ids()
	var here := Vector2(_player.global_position.x, _player.global_position.z)
	if _sword_in_air(delta, here):
		return
	_most = maxi(_most, positions.size())
	_think_left -= delta
	_strafe_left -= delta
	if _strafe_left <= 0.0:
		_strafe = 1.0 if _rng.randf() < 0.5 else -1.0
		_strafe_left = _rng.randf_range(1.5, 4.0)
	var nearest := -1
	var nearest_distance := INF
	var close := 0
	var away := Vector2.ZERO
	for i in positions.size():
		var offset := positions[i] - here
		var distance := offset.length() - (1.0 if types[i] == EnemyManager.Type.GIANT else 0.0)
		if distance < nearest_distance:
			nearest_distance = distance
			nearest = i
		if distance < 3.2:
			close += 1
			away -= offset.normalized() / maxf(0.6, distance)
	# Ziel neu wählen: meistens der Nächste, beim Riesen der Riese, wenn sonst niemand drängelt.
	var target := _manager.index_of_id(_target_id)
	if _think_left <= 0.0 or target < 0:
		_think_left = _skill["think"] * _rng.randf_range(0.7, 1.3)
		target = nearest
		var boss := _manager.get_boss_index()
		if boss >= 0 and (_manager.can_execute_boss() or close < 4 and _rng.randf() < 0.75):
			target = boss
		_target_id = ids[target] if target >= 0 else -1
		_decide(nearest_distance, close, target)
		var prey := _find_prey(here) if _lunge_left <= 0.0 else -1
		if prey >= 0:
			target = prey
			_target_id = ids[prey]
			_think_left = 0.9
			_lunge_left = 0.9
	_lunge_left -= delta
	_react(delta, here)
	# Blick zum Ziel, mit begrenztem Tempo.
	var goal := Vector2.ZERO
	if target >= 0:
		var to_target := positions[target] - here
		var yaw := atan2(-to_target.x, -to_target.y)
		var turn := wrapf(yaw - _player.camera_rig.get_yaw(), -PI, PI)
		var most := deg_to_rad(_skill["turn"]) * delta
		_player.camera_rig.set_yaw(_player.camera_rig.get_yaw() + clampf(turn, -most, most))
		var distance := to_target.length()
		var wanted: float = RANGE[_weapon] + (1.0 if types[target] == EnemyManager.Type.GIANT else 0.0)
		var forward := to_target / maxf(0.01, distance)
		if distance > wanted + 0.4:
			goal += forward
		elif distance < wanted - 0.8:
			goal -= forward * _skill["keep"]
		goal += forward.orthogonal() * _strafe * 0.45
		_hold("attack", distance < REACH[_weapon] and absf(turn) < 0.9)
		if _lunge_left > 0.0 and absf(turn) < 0.12 and _player.cooldowns.is_ready("rmb"):
			_lunge_left = 0.0
			press_action("thrust")
	else:
		_hold("attack", false)
	if close >= 3:
		goal += away * 0.5 * _skill["keep"]
	goal += _avoid(here)
	goal = _collect(here, goal, close)
	_walk(goal)


## Hammersprung: oben auf den dichtesten Haufen zielen und klicken. true = er fliegt gerade.
func _sword_in_air(delta: float, here: Vector2) -> bool:
	var moves := _player.sword.get_moves() as HammerMoves
	if moves == null or moves.phase != HammerMoves.Phase.LEAP:
		_air_time = 0.0
		return false
	if _air_time == 0.0:
		var most := 0
		var step := 1 if _skill["smart"] else 4 # Anfänger sehen nicht den besten Haufen
		for i in range(0, _manager.get_count(), step):
			var at := _manager.get_positions()[i]
			if at.distance_to(moves._start) < moves.leap_range():
				var count := _manager.find_in_circle(at, 3.8).size()
				if count > most:
					most = count
					_air_goal = at
	_air_time += delta
	var rig := _player.camera_rig
	var way := _air_goal - here
	rig.set_yaw(atan2(-way.x, -way.y))
	rig.set_pitch(-atan2(_player.global_position.y + 1.65, maxf(0.3, way.length())) - rig._tilt)
	if moves.is_aiming() and _air_time > 0.36 + _skill["think"] * 0.6:
		press_action("attack")
		rig.set_pitch(0.0)
	return true


## Bogenschütze oder Magier in Reichweite eines Rechtsklicks? Index, -1 = keiner (oder keine Lust).
func _find_prey(here: Vector2) -> int:
	if not _player.cooldowns.is_ready("rmb") or _rng.randf() > _skill["hunt"]:
		return -1
	var best := -1
	var best_distance := 11.0
	for i in _manager.get_positions().size():
		var type := _manager.get_types()[i]
		if type != EnemyManager.Type.ARCHER and type != EnemyManager.Type.MAGE:
			continue
		var distance := _manager.get_positions()[i].distance_to(here)
		if distance < best_distance:
			best_distance = distance
			best = i
	return best


## Fähigkeiten: Rechtsklick in Gruppen, Ulti bei Gedränge, Rage kurz vor dem Tod.
func _decide(nearest_distance: float, close: int, target: int) -> void:
	var boss: bool = target >= 0 and target == _manager.get_boss_index()
	if _player.cooldowns.is_ready("ult") and (close >= 6 or (boss and nearest_distance < 4.5)):
		press_action("ultimate")
	elif _player.cooldowns.is_ready("tornado") and _manager.find_in_circle(Vector2(_player.global_position.x, _player.global_position.z), 11.0).size() >= 8 and _rng.randf() < _skill["tornado"]:
		press_action("tornado")
	elif _player.cooldowns.is_ready("rmb") and _manager.get_boss_index() < 0 and _lunge_left <= 0.0 and close >= 3:
		press_action("thrust")


func _react(delta: float, here: Vector2) -> void:
	# Rage: einen Moment nach der Meldung
	var dazed: bool = _player.is_stunned() and _player.get_stun_left() > 0.8 and _skill["smart"]
	if _player.rage.can_activate() and (dazed or _player.health.current < _player.health.maximum * _skill["rage"]):
		_rage_wait += delta
		if _rage_wait > 0.25 + _skill["think"]:
			press_action("rage")
			_rage_wait = 0.0
	else:
		_rage_wait = 0.0
	# Parieren: pro Schlag einmal würfeln, ob er ihn sieht, und wie genau er trifft.
	var states: Array = _manager._attack_states
	var ids := _manager.get_ids()
	var positions := _manager.get_positions()
	var alive := {}
	for i in positions.size():
		var state: int = states[i]
		if state != EnemyManager.AttackState.WINDUP and state != EnemyManager.AttackState.CHARGING:
			continue
		var id := ids[i]
		alive[id] = true
		var distance := positions[i].distance_to(here)
		var time_left := _manager._attack_timers[i] if state == EnemyManager.AttackState.WINDUP else maxf(0.0, distance - 1.6) / _manager._charge_speed
		if not _seen.has(id):
			var chance: float = _skill["parry"]
			var spot := Vector3(positions[i].x, 1.2, positions[i].y)
			if not _player.camera_rig.is_in_view(spot):
				chance *= 0.5
			if state == EnemyManager.AttackState.CHARGING:
				chance = minf(1.0, chance * 1.5) # der Ansturm ist auffällig
			_seen[id] = 0.1 + _rng.randfn(0.0, _skill["late"]) if _rng.randf() < chance else -1.0
		var reach := 5.2 if _manager.get_types()[i] == EnemyManager.Type.GIANT else 2.4
		if _seen[id] >= 0.0 and time_left <= _seen[id] and (distance < reach or state == EnemyManager.AttackState.CHARGING):
			press_action("parry")
			_seen[id] = -1.0
	for arrow in _manager.archers.get_arrows():
		var key: int = -int(arrow["node"].get_instance_id() % 1000000) - 2
		alive[key] = true
		if not _seen.has(key):
			_seen[key] = 0.1 + _rng.randfn(0.0, _skill["late"]) if _rng.randf() < _skill["parry"] * 1.2 else -1.0
		if _seen[key] >= 0.0 and (maxf(0.0, (arrow["pos"] as Vector2).distance_to(here) - 0.6)) / Balance.get_float("enemies.archer.arrow_speed") <= _seen[key]:
			press_action("parry")
			_seen[key] = -1.0
	# Riese: goldene Bodenwelle und goldene Felsen parieren.
	var brain: GiantBrain = _manager._giant
	if _manager.get_boss_index() >= 0:
		var golden: Array = []
		for k in brain._rings.size():
			golden.append([-(brain.throws + brain.stomps + brain.swings) * 10 - 2000001 - k, (here.distance_to(brain._rings[k]["center"]) - float(brain._rings[k]["front"])) / Balance.get_float("giant.wave.speed")])
		for k in brain._rocks.size():
			var rock: Dictionary = brain._rocks[k]
			if not rock.has("back") and here.distance_to(rock["to"]) < Balance.get_float("giant.rock.radius"):
				golden.append([-brain.throws * 10 - 1000001 - k, rock["length"] - rock["time"]])
		for entry: Array in golden:
			alive[entry[0]] = true
			if not _seen.has(entry[0]):
				_seen[entry[0]] = 0.1 + _rng.randfn(0.0, _skill["late"]) if _rng.randf() < _skill["parry"] else -1.0
			if _seen[entry[0]] >= 0.0 and entry[1] <= _seen[entry[0]] and entry[1] > -0.1:
				press_action("parry")
				_seen[entry[0]] = -1.0
	for id: int in _seen.keys():
		if not alive.has(id):
			_seen.erase(id)


## Rote Kreise des Riesen, Wände und Säulen.
func _avoid(here: Vector2) -> Vector2:
	var push := Vector2.ZERO
	var half: Vector2 = _main.get_node("Arena").get_half_size()
	var edge := pow(here.x / half.x, 2.0) + pow(here.y / half.y, 2.0)
	if edge > 0.6:
		push -= here.normalized() * (edge - 0.6) * 5.0
	for pillar: Dictionary in Balance.get_array("arena.pillars"):
		var offset := here - Vector2(pillar["x"], pillar["z"])
		if offset.length() < 2.2:
			push += offset.normalized() * 1.2
	var boss := _manager.get_boss_index()
	if boss < 0:
		return push
	var brain: GiantBrain = _manager._giant
	var center := _manager.get_positions()[boss]
	if brain.act == GiantBrain.Act.STOMP and brain._time < brain._length - _skill["think"] - 0.2:
		if _rolls("stomp%d" % brain.stomps) and here.distance_to(center) < Balance.get_float("giant.stomp.radius") + 0.8:
			push += (here - center).normalized() * 6.0
	# Betäubungsschrei: seitlich aus dem Kegel, wer es nicht schafft, springt im letzten Moment weg.
	if brain.act == GiantBrain.Act.BELLOW and brain._time < brain._length - _skill["think"] - 0.2 and _rolls("bellow%d" % brain.bellows) and brain.in_bellow(center, here):
		var out := here - center
		var facing := Vector2(-sin(brain._facing), -cos(brain._facing))
		push += out.normalized().orthogonal() * (6.0 if facing.angle_to(out) >= 0.0 else -6.0)
		if brain._time < 0.18 and _player.cooldowns.is_ready("rmb"):
			press_action("thrust")
	if brain.act == GiantBrain.Act.LEAP and _rolls("leap%d" % brain.leaps) and here.distance_to(brain._leap_to) < Balance.get_float("giant.leap.radius") + 0.8:
		push += (here - brain._leap_to + Vector2(0.01, 0.0)).normalized() * 6.0
	for k in brain._rocks.size():
		var rock: Dictionary = brain._rocks[k]
		var to: Vector2 = rock["to"]
		if _rolls("rock%d" % brain.throws) and here.distance_to(to) < Balance.get_float("giant.rock.radius") + 0.8 and rock["time"] > _skill["think"] * 0.6:
			push += (here - to + Vector2(0.01, 0.0)).normalized() * 6.0
	return push


func _rolls(key: String) -> bool:
	if not _dodge_roll.has(key):
		_dodge_roll[key] = _rng.randf() < _skill["dodge"]
	return _dodge_roll[key]


## Geschenke und liegen gebliebene XP einsammeln, wenn gerade Platz ist.
func _collect(here: Vector2, goal: Vector2, close: int) -> Vector2:
	var gifts: CrowdGifts = _main.get_node("CrowdGifts")
	if gifts.has_landed():
		var spot := gifts.get_spots()[0]
		return goal * 0.4 + (Vector2(spot.x, spot.z) - here).normalized() * 1.6
	return goal


# --- Eingaben ---

func _walk(goal: Vector2) -> void:
	var yaw := _player.camera_rig.get_yaw()
	var forward := Vector2(-sin(yaw), -cos(yaw))
	var right := Vector2(cos(yaw), -sin(yaw))
	var ahead := goal.dot(forward)
	var side := goal.dot(right)
	_hold("move_forward", ahead > 0.25)
	_hold("move_back", ahead < -0.25)
	_hold("move_right", side > 0.25)
	_hold("move_left", side < -0.25)


func _hold(action: String, on: bool) -> void:
	if _held.get(action, false) == on:
		return
	_held[action] = on
	var event := InputEventAction.new()
	event.action = action
	event.pressed = on
	event.strength = 1.0 if on else 0.0
	Input.parse_input_event(event)


func _release_all() -> void:
	for action: String in _held.keys():
		_hold(action, false)
