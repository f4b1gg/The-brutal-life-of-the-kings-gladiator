extends "res://tests/check_base.gd"
## Check für die Gunst des Publikums als Pflicht-Leiste (Experiment, Fabi 2026-12-03, KONZEPT §12 #17):
##  - Start 60, Schonzeit, sinkt 2 pro Sekunde, aber nur solange Gegner leben
##  - Treffer, Kills und Paraden füllen sie
##  - Überladung 100–120 steigt halb so schnell, bei 120 fliegt ein Geschenk in die Arena und zurück auf 100
##  - Geschenk (M6, 2026-12-27): landet 3–5 m vor dem Spieler im Bild (nie in Mauer oder Säule), liegt 8 s,
##    wirkt erst nach dem Drüberlaufen, grüner Pfeil am Bildrand, F3 wirft eins zum Testen
##  - Wein, Fleisch und Trauben wirken messbar, 12 s ab dem Aufheben
##  - unter 25 Warnung, bei 0 Schock durch den König: Run vorbei
##
## Start mit der Konsolen-Version von Godot (im Projektordner):
##   nur Logik, ohne Fenster:  <Godot>_console.exe --headless --path . res://tests/favor_check.tscn
##   mit Fenster und Bildern:  <Godot>_console.exe --path . res://tests/favor_check.tscn
##   nur die Bilder:           <Godot>_console.exe --path . res://tests/favor_check.tscn -- nur_bilder

var TICK := 1.0 / Engine.physics_ticks_per_second
var START := Balance.get_float("favor.start")
var FULL := Balance.get_float("favor.full")
var MAX := Balance.get_float("favor.max")
var DRAIN := Balance.get_float("favor.drain_per_second")
var GRACE := Balance.get_float("favor.grace_time")
var HIT := Balance.get_float("favor.gain_hit")
var KILL := Balance.get_float("favor.gain_kill")
var PARRY := Balance.get_float("favor.gain_parry")
var OVER := Balance.get_float("favor.overcharge_gain_factor")

var _main: Node
var _manager: EnemyManager
var _player: Player
var _sword: Sword
var _cooldowns: Cooldowns
var _favor: Favor
var _rig: CameraRig
var _bar: Control
var _bars: Control
var _death_screen: Node
var _gifts: CrowdGifts
var _arena: Node3D
var _threats: Control


func _ready() -> void:
	_main = load_main(false, false, true) # Gunst aktiv
	_manager = _main.get_node("EnemyManager")
	_player = _main.get_node("Player")
	_sword = _player.sword
	_cooldowns = _player.cooldowns
	_favor = _player.favor
	_rig = _player.camera_rig
	_bar = _main.get_node("HUD/FavorBar")
	_bars = _main.get_node("HUD/StatusBars")
	_death_screen = _main.get_node("DeathScreen")
	_gifts = _main.get_node("CrowdGifts")
	_arena = _main.get_node("Arena")
	_threats = _main.get_node("HUD/ThreatIndicator")
	await wait(0.3)
	if not OS.get_cmdline_user_args().has("nur_bilder"):
		await _check_drain()
		await _check_gains()
		await _check_overcharge()
		await _check_landing_spots()
		await _check_throw_and_pickup()
		await _check_gift_effects()
		await _check_shock()
	if is_windowed():
		await _screenshots()
	else:
		print("(ohne Fenster: Screenshots übersprungen)")
	finish("GUNST-CHECK")


func _check_drain() -> void:
	print("--- Sinken ---")
	await _reset_scene()
	_spawn_polar(20.0, 180.0) # ein Gegner lebt, weit weg
	check("Neuer Run: Gunst %.0f, Leiste oben sichtbar" % START, is_equal_approx(_favor.value, START) and _bar.get_state()["visible"] and is_equal_approx(_bar.get_state()["fill"], START / MAX))
	await wait(1.0)
	check("Schonzeit: In den ersten %.0f s sinkt nichts" % GRACE, is_equal_approx(_favor.value, START), "%.2f" % _favor.value)
	await wait(GRACE)
	var before := _favor.value
	await wait(2.0)
	check("Danach sinkt sie %.0f pro Sekunde" % DRAIN, absf(before - _favor.value - 2.0 * DRAIN) < 0.15, "%.2f in 2 s" % (before - _favor.value))
	_manager.clear()
	before = _favor.value
	await wait(1.0)
	check("Ohne lebende Gegner sinkt nichts", is_equal_approx(_favor.value, before))


func _check_gains() -> void:
	print("--- Füllen ---")
	await _reset_scene()
	var a := _spawn_polar(2.5, -20.0)
	var b := _spawn_polar(2.5, 20.0)
	var before := _favor.value
	_manager.hit(PackedInt32Array([_manager.index_of_id(a), _manager.index_of_id(b)]), 1.0, 0.0, PackedVector2Array([Vector2.ZERO]))
	check("Treffer: +%.0f pro getroffenem Gegner (2 Gegner)" % HIT, is_equal_approx(_favor.value - before, 2.0 * HIT), "+%.1f" % (_favor.value - before))
	before = _favor.value
	_manager.hit(PackedInt32Array([_manager.index_of_id(a)]), 999.0, 0.0, PackedVector2Array([Vector2.ZERO]))
	check("Kill: +%.0f (dazu +%.0f für den Treffer)" % [KILL, HIT], is_equal_approx(_favor.value - before, KILL + HIT), "+%.1f" % (_favor.value - before))
	_manager.clear()
	var stop := Balance.get_float("player.body_radius") + _manager.get_radius() + Balance.get_float("steering.contact_gap")
	var attacker := _spawn_polar(stop + 0.2, 0.0)
	await _wait_windup_left(attacker, 0.12)
	before = _favor.value
	Input.action_press("parry")
	await get_tree().physics_frame
	Input.action_release("parry")
	await wait(0.2)
	check("Parade: +%.0f" % PARRY, absf(_favor.value - before - PARRY) < 0.1, "+%.2f" % (_favor.value - before))
	before = _favor.value
	_manager.clear()
	_spawn_polar(1.4, 0.0)
	await wait(0.6)
	Input.action_press("attack")
	await wait(0.05)
	Input.action_release("attack")
	await wait(0.3)
	check("Echter Tap mit dem Schwert füllt sie auch", _favor.value - before >= HIT - 0.01, "+%.2f" % (_favor.value - before))


func _check_overcharge() -> void:
	print("--- Überladung ---")
	await _reset_scene()
	var targets := PackedInt32Array()
	for angle in [-30.0, -10.0, 10.0, 30.0]:
		_spawn_polar(3.0, angle)
	for i in _manager.get_count():
		targets.append(i)
	_favor.value = FULL - HIT
	_manager.hit(targets, 1.0, 0.0, PackedVector2Array([Vector2.ZERO]))
	var expected := FULL + 3.0 * HIT * OVER
	check("Über %.0f steigt sie nur halb so schnell (%.1f + 4 Treffer = %.2f)" % [FULL, FULL - HIT, expected], is_equal_approx(_favor.value, expected), "%.2f" % _favor.value)
	check("Kein Geschenk unter %.0f" % MAX, _favor.rewards == 0 and _gifts.get_count() == 0)

	_favor.forced_gift = Favor.Gift.MEAT
	_favor.value = MAX - HIT * OVER
	_manager.hit(PackedInt32Array([0]), 1.0, 0.0, PackedVector2Array([Vector2.ZERO]))
	var rest := Balance.get_float("favor.after_gift")
	check("%.0f erreicht: ein Geschenk fliegt, zurück auf %.0f" % [MAX, rest], _favor.rewards == 1 and is_equal_approx(_favor.value, rest) and _gifts.get_count() == 1 and _gifts.get_latest().kind == Favor.Gift.MEAT)
	check("Es wirkt noch nicht", _favor.gift == Favor.Gift.NONE and is_equal_approx(_favor.damage_factor(), 1.0) and _bars.get_gift_line().is_empty())
	check("Neben der Leiste steht \"%s\"" % Texts.t("favor_cheer"), _bar.get_state()["cheering"])
	_favor.forced_gift = -1

	# Anspruch: Ab Welle 2 füllt dasselbe Blut die Leiste weniger, beim Riesen wieder mehr.
	var gains: Array[float] = []
	for wave: int in [1, 8, 9]:
		Settings.set_run_wave(wave)
		_favor.value = 50.0
		_favor.add(KILL)
		gains.append(_favor.value - 50.0)
	Settings.set_run_wave(0)
	var demand := Balance.get_array("favor.demand_by_wave")
	check("Welle 8: ein Kill füllt weniger als in Welle 1, beim Riesen mehr", is_equal_approx(gains[0], KILL) and is_equal_approx(gains[1], KILL / float(demand[7])) and gains[2] > gains[0], str(gains))


## Landepunkte: überall in der Arena und in jede Blickrichtung gültig, in der freien Mitte immer 3–5 m im Bild.
func _check_landing_spots() -> void:
	print("--- Wo das Geschenk landet ---")
	await _reset_scene()
	var near := Balance.get_float("gifts.throw.land_min")
	var far := Balance.get_float("gifts.throw.land_max")
	var gap := Balance.get_float("gifts.throw.wall_gap")
	_player.global_position = Vector3(0.0, _player.global_position.y, 0.0)
	var shortest := INF
	var longest := 0.0
	var always_in_view := true
	for i in 200:
		_rig.set_yaw(randf() * TAU)
		_rig.global_position = _player.global_position
		var spot := _gifts.find_landing()
		var distance := _flat_distance(spot)
		shortest = minf(shortest, distance)
		longest = maxf(longest, distance)
		always_in_view = always_in_view and _rig.is_in_view(spot, 5.0)
	check("Freie Mitte: immer %.0f–%.0f m vor dem Spieler und im Bild (200 Würfe)" % [near, far], shortest >= near - 0.01 and longest <= far + 0.01 and always_in_view, "%.1f bis %.1f m" % [shortest, longest])

	var half: Vector2 = _arena.get_half_size()
	var bad := 0
	var tried := 0
	var too_far := 0
	for x in range(-29, 30, 2):
		for z in range(-19, 20, 2):
			var stand := Vector3(x, _player.global_position.y, z)
			if pow(x / (half.x - 0.5), 2.0) + pow(z / (half.y - 0.5), 2.0) >= 1.0 or _pillar_distance(stand) < Balance.get_float("player.body_radius"):
				continue
			_player.global_position = stand
			for turn in 8:
				_rig.set_yaw(TAU * turn / 8.0)
				var spot := _gifts.find_landing()
				tried += 1
				if pow(spot.x / (half.x - gap), 2.0) + pow(spot.z / (half.y - gap), 2.0) >= 1.0 or _pillar_distance(spot) < 0.0:
					bad += 1
				if _flat_distance(spot) < near - 0.01 or _flat_distance(spot) > far + 0.01:
					too_far += 1
	check("Überall sonst: nie in der Mauer oder in einer Säule (%d Stellen und Blickrichtungen)" % tried, bad == 0, "%d falsch" % bad)
	check("Auch am Rand bleibt es bei %.0f–%.0f m" % [near, far], too_far == 0, "%d daneben" % too_far)


func _check_throw_and_pickup() -> void:
	print("--- Werfen, liegen, aufheben ---")
	await _reset_scene()
	var fly_time := Balance.get_float("gifts.throw.fly_time")
	var lie_time := Balance.get_float("gifts.throw.lie_time")
	var radius := Balance.get_float("gifts.throw.pickup_radius")
	_throw(Favor.Gift.MEAT)
	var drop := _gifts.get_latest()
	check("Der Wurf startet oben auf der Mauer", drop.start.y > Balance.get_float("arena.wall_height") and absf(_ellipse(drop.start) - 1.0) < 0.01, "%.1f m hoch" % drop.start.y)
	check("Er kommt von vorne (im Bild)", _rig.is_in_view(drop.start))
	await wait(fly_time * 0.5)
	var halfway := (drop.start.y + drop.landing.y) * 0.5
	check("Er fliegt im Bogen", drop.state == CrowdGifts.State.FLYING and drop.model.position.y > halfway + 2.0, "%.1f m hoch" % drop.model.position.y)
	await wait(fly_time * 0.5 + 0.1)
	check("Nach %.1f s liegt er am Boden, mit Lichtsäule und Ring" % fly_time, drop.state == CrowdGifts.State.LYING and drop.beacon.visible and drop.model.position.y < 1.0)
	check("Liegen allein wirkt nicht", _favor.gift == Favor.Gift.NONE)

	# Hinlaufen mit der echten Taste.
	_face(drop.landing)
	Input.action_press("move_forward")
	var distance := INF
	for frame in int(3.0 / TICK):
		if _favor.gift != Favor.Gift.NONE:
			break
		distance = _flat_distance(drop.landing)
		await get_tree().physics_frame
	Input.action_release("move_forward")
	check("Drüberlaufen hebt es auf (ab %.1f m, wie der Ring am Boden)" % radius, _favor.gift == Favor.Gift.MEAT and _gifts.collected == 1 and absf(distance - radius) < 0.3, "%.2f m" % distance)
	check("Ab jetzt wirkt es %.0f s" % Balance.get_float("gifts.duration"), _favor.gift_left > Balance.get_float("gifts.duration") - 0.2, "%.1f s" % _favor.gift_left)
	check("Anzeige links unten: \"Meat: damage +30% 12s\"", _bars.get_gift_line().begins_with("Meat"), _bars.get_gift_line())
	await wait(Balance.get_float("gifts.throw.collect_time") + 0.1)
	check("Das Modell ist weg", drop.state == CrowdGifts.State.FREE and not drop.model.visible and not drop.beacon.visible)

	# Liegen lassen: nach 8 s weg.
	await _reset_scene()
	_throw(Favor.Gift.WINE)
	drop = _gifts.get_latest()
	await wait(fly_time + lie_time - 1.0)
	check("Nicht aufgehoben: nach %.0f s liegt es noch und blinkt" % (lie_time - 1.0), drop.state == CrowdGifts.State.LYING and lie_time - drop.time < Balance.get_float("gifts.throw.blink_time"))
	await wait(1.2)
	check("Nach %.0f s verschwindet es ohne Wirkung" % lie_time, _gifts.get_count() == 0 and _favor.gift == Favor.Gift.NONE and _gifts.collected == 0)

	# Pfeil am Bildrand.
	_throw(Favor.Gift.GRAPES)
	drop = _gifts.get_latest()
	check("Im Bild: kein Pfeil", _threats.get_gift_arrows().is_empty())
	_rig.set_yaw(_rig.get_yaw() + PI)
	await frames(2)
	var arrows: Array[Vector2] = _threats.get_gift_arrows()
	check("Weggedreht: ein grüner Pfeil nach unten (hinter dir)", arrows.size() == 1 and arrows[0].y > 0.8, str(arrows))

	# Sehr schnell darüber hinweg, wie beim Kettenzug: 4 m vor und 4 m hinter dem Geschenk, in einem Bild.
	await wait(fly_time + 0.1)
	var through := (drop.landing - _player.global_position) * Vector3(1.0, 0.0, 1.0)
	through = through.normalized()
	var height := _player.global_position.y
	_player.global_position = drop.landing + through * 4.0 + Vector3.UP * height
	await frames(3)
	check("Auch im schnellsten Flug darüber zählt es", _favor.gift == Favor.Gift.GRAPES and _gifts.collected == 1)

	# Mehr Geschenke als Plätze: das älteste wird ersetzt, nichts wird neu erzeugt.
	await _reset_scene()
	var nodes := _gifts.get_child_count()
	var pool := Balance.get_int("gifts.throw.pool_size")
	for i in pool + 2:
		_throw(i % 3)
	check("%d Würfe: höchstens %d gleichzeitig, keine neuen Modelle" % [pool + 2, pool], _gifts.get_count() == pool and _gifts.get_child_count() == nodes and _gifts.thrown == pool + 2)
	_main.start_run()
	await wait(0.2)
	check("Neuer Run: alle Geschenke weg", _gifts.get_count() == 0 and _gifts.thrown == 0 and _favor.gift == Favor.Gift.NONE)

	press_action("debug_gift")
	await frames(3)
	check("F3 wirft zum Testen ein Geschenk", _gifts.get_count() == 1)


func _check_gift_effects() -> void:
	print("--- Wirkung ---")
	await _reset_scene()
	_favor.receive(Favor.Gift.MEAT)
	_manager.clear()
	var victim := _spawn_polar(1.4, 0.0)
	await wait(0.3)
	press_action("attack")
	await wait(0.3)
	var meat := Balance.get_float("sword.cleave.damage") * Balance.get_float("gifts.meat.damage_factor")
	var hp := _manager.get_healths()[_manager.index_of_id(victim)]
	check("Fleischkeule: Cleave macht %.0f statt %.0f" % [meat, Balance.get_float("sword.cleave.damage")], is_equal_approx(Balance.get_float("enemies.recruit.hp") - hp, meat), "%.1f" % (Balance.get_float("enemies.recruit.hp") - hp))
	_favor.gift_left = 0.05
	await wait(0.15)
	check("Geschenk läuft ab", _favor.gift == Favor.Gift.NONE and _bars.get_gift_line().is_empty())

	_favor.receive(Favor.Gift.WINE)
	_cooldowns.start("rmb", 5.0)
	await wait(1.0)
	var wine := 5.0 - Balance.get_float("gifts.wine.cooldown_rate")
	check("Wein: Abklingzeiten laufen %.0fx so schnell (5 s → nach 1 s noch %.0f s)" % [Balance.get_float("gifts.wine.cooldown_rate"), wine], absf(_cooldowns.time_left("rmb") - wine) < 0.15, "%.2f s" % _cooldowns.time_left("rmb"))
	_cooldowns.finish("rmb")

	_favor.receive(Favor.Gift.GRAPES)
	await wait(0.2)
	Input.action_press("parry")
	# Die Taste kommt erst im nächsten Physik-Takt beim Schwert an.
	await get_tree().physics_frame
	await get_tree().physics_frame
	var left: float = _sword._parry_left
	Input.action_release("parry")
	var window := Balance.get_float("parry.window") * Balance.get_float("gifts.grapes.parry_window_factor")
	check("Trauben: Parierfenster %.3f s statt %.2f s" % [window, Balance.get_float("parry.window")], left > window - 3.0 * TICK and left <= window, "noch %.3f s" % left)


func _check_shock() -> void:
	print("--- Gunst auf 0: der König schockt ---")
	await _reset_scene()
	_spawn_polar(20.0, 180.0)
	_favor.value = Balance.get_float("favor.warning_below") - 1.0
	await get_tree().process_frame
	check("Unter %.0f: Leiste warnt (blinkt rot)" % Balance.get_float("favor.warning_below"), _bar.get_state()["warning"])
	_favor._grace_left = 0.0
	_favor.value = 0.5
	await wait(0.5)
	check("Bei 0: Todesbildschirm \"%s\"" % Texts.t("death_favor_title"), _death_screen.is_open() and _death_screen.get_node("%Title").text == Texts.t("death_favor_title") and get_tree().paused)
	_main.start_run()
	await wait(0.3)
	check("Neuer Run: Gunst wieder %.0f, Spiel läuft" % START, is_equal_approx(_favor.value, START) and not _death_screen.is_open() and not get_tree().paused)
	_player.health.take_damage(999.0)
	await get_tree().process_frame
	check("Tod durch HP zeigt weiter \"%s\"" % Texts.t("death_title"), _death_screen.get_node("%Title").text == Texts.t("death_title"))
	_main.start_run()
	await wait(0.3)


func _screenshots() -> void:
	print("--- Screenshots ---")
	await _reset_scene()
	for angle in [-40.0, -25.0, 25.0, 40.0]:
		_spawn_polar(5.0, angle)
	_favor.forced_gift = Favor.Gift.MEAT
	_favor.value = MAX - 0.1
	_favor.add(1.0)
	_favor.add(14.0) # wieder ein Stück in die Überladung
	await wait(Balance.get_float("gifts.throw.fly_time") * 0.7)
	await save_screenshot("2026-12-27_geschenk_wurf.png")
	await _reset_scene()
	for angle in [-40.0, 40.0]:
		_spawn_polar(6.0, angle)
	for kind in 3: # alle drei Arten nebeneinander
		_throw(kind)
		_gifts.get_latest().landing = _gifts._spot(26.0 - 26.0 * kind, 3.8)
	await wait(Balance.get_float("gifts.throw.fly_time") + 0.4)
	await save_screenshot("2026-12-27_geschenke_am_boden.png")
	_rig.set_yaw(_rig.get_yaw() + deg_to_rad(100.0))
	_favor.receive(Favor.Gift.GRAPES)
	await wait(0.3)
	await save_screenshot("2026-12-27_geschenk_pfeil.png")
	_favor.forced_gift = -1
	await _reset_scene()
	_spawn_polar(6.0, 0.0)
	_favor.value = 14.0
	await wait(0.4)
	await save_screenshot("2026-12-05_exp_gunst-warnung.png")


# --- Hilfen ---

func _reset_scene() -> void:
	_manager.clear()
	_player.reset_for_run()
	_gifts.clear()
	_player.health.invulnerable = false
	_manager.frozen = true
	await wait(0.4)


func _spawn_polar(distance: float, angle_deg: float, type: int = EnemyManager.Type.RECRUIT) -> int:
	var direction := _rig.get_view_forward().rotated(Vector3.UP, deg_to_rad(angle_deg))
	var pos := _player.global_position + direction * distance
	return _manager.spawn(type, Vector3(pos.x, 0.0, pos.z), true)


## Lässt das Publikum ein bestimmtes Geschenk werfen (Weg wie bei voller Überladung).
func _throw(kind: int) -> void:
	_favor.forced_gift = kind
	_favor._throw_gift()
	_favor.forced_gift = -1


func _face(point: Vector3) -> void:
	var to := point - _player.global_position
	_rig.set_yaw(atan2(-to.x, -to.z))


func _flat_distance(point: Vector3) -> float:
	return Vector2(point.x - _player.global_position.x, point.z - _player.global_position.z).length()


## 1 = genau auf der Mauer-Innenseite, kleiner = in der Arena.
func _ellipse(point: Vector3) -> float:
	var half: Vector2 = _arena.get_half_size()
	return pow(point.x / half.x, 2.0) + pow(point.z / half.y, 2.0)


## Abstand zum Rand der nächsten Säule (negativ = in der Säule).
func _pillar_distance(point: Vector3) -> float:
	var nearest := INF
	for pillar: Vector3 in _arena.get_pillar_circles():
		nearest = minf(nearest, Vector2(point.x - pillar.x, point.z - pillar.y).length() - pillar.z)
	return nearest


## Wartet, bis der Gegner ausholt und höchstens noch "seconds" bis zum Schlag hat.
func _wait_windup_left(id: int, seconds: float) -> void:
	for frame in int(4.0 / TICK):
		var info := _manager.get_attack_info(_manager.index_of_id(id))
		if info["state"] == EnemyManager.AttackState.WINDUP and info["time_left"] <= seconds:
			return
		await get_tree().physics_frame
	check("(Hilfe) Gegner hat ausgeholt", false)
