extends "res://tests/check_base.gd"
## Check für die Gunst des Publikums als Pflicht-Leiste (Experiment, Fabi 2026-12-03, KONZEPT §12 #17):
##  - Start 60, Schonzeit, sinkt 2 pro Sekunde, aber nur solange Gegner leben
##  - Treffer, Kills und Paraden füllen sie
##  - Überladung 100–120 steigt halb so schnell, bei 120 ein Geschenk (Wein, Fleisch, Trauben) und zurück auf 100
##  - unter 25 Warnung, bei 0 Schock durch den König: Run vorbei
##
## Start mit der Konsolen-Version von Godot (im Projektordner):
##   nur Logik, ohne Fenster:  <Godot>_console.exe --headless --path . res://tests/favor_check.tscn
##   mit Fenster und Bildern:  <Godot>_console.exe --path . res://tests/favor_check.tscn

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
	await wait(0.3)
	await _check_drain()
	await _check_gains()
	await _check_overcharge_and_gifts()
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


func _check_overcharge_and_gifts() -> void:
	print("--- Überladung und Geschenke ---")
	await _reset_scene()
	var targets := PackedInt32Array()
	for angle in [-30.0, -10.0, 10.0, 30.0]:
		_spawn_polar(3.0, angle)
	for i in _manager.get_count():
		targets.append(i)
	_favor.value = FULL - 1.0
	_manager.hit(targets, 1.0, 0.0, PackedVector2Array([Vector2.ZERO]))
	var expected := FULL + 3.0 * HIT * OVER
	check("Über %.0f steigt sie nur halb so schnell (99 + 4 Treffer = %.1f)" % [FULL, expected], is_equal_approx(_favor.value, expected), "%.2f" % _favor.value)
	check("Kein Geschenk unter %.0f" % MAX, _favor.rewards == 0 and _favor.gift == Favor.Gift.NONE)

	_favor.forced_gift = Favor.Gift.MEAT
	_favor.value = MAX - HIT * OVER
	_manager.hit(PackedInt32Array([0]), 1.0, 0.0, PackedVector2Array([Vector2.ZERO]))
	check("%.0f erreicht: Geschenk, zurück auf %.0f" % [MAX, FULL], _favor.rewards == 1 and is_equal_approx(_favor.value, FULL) and _favor.gift == Favor.Gift.MEAT)
	check("Jubel neben der Leiste", _bar.get_state()["cheering"])
	check("Anzeige links unten: \"Meat: damage +30% 12s\"", _bars.get_gift_line().begins_with("Meat"), _bars.get_gift_line())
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

	_favor.forced_gift = Favor.Gift.WINE
	_favor.value = MAX - 0.1
	_favor.add(1.0)
	_cooldowns.start("rmb", 5.0)
	await wait(1.0)
	var wine := 5.0 - Balance.get_float("gifts.wine.cooldown_rate")
	check("Wein: Abklingzeiten laufen %.0fx so schnell (5 s → nach 1 s noch %.0f s)" % [Balance.get_float("gifts.wine.cooldown_rate"), wine], absf(_cooldowns.time_left("rmb") - wine) < 0.15, "%.2f s" % _cooldowns.time_left("rmb"))
	_cooldowns.finish("rmb")

	_favor.forced_gift = Favor.Gift.GRAPES
	_favor.value = MAX - 0.1
	_favor.add(1.0)
	await wait(0.2)
	Input.action_press("parry")
	# Die Taste kommt erst im nächsten Physik-Takt beim Schwert an.
	await get_tree().physics_frame
	await get_tree().physics_frame
	var left: float = _sword._parry_left
	Input.action_release("parry")
	var window := Balance.get_float("parry.window") * Balance.get_float("gifts.grapes.parry_window_factor")
	check("Trauben: Parierfenster %.3f s statt %.2f s" % [window, Balance.get_float("parry.window")], left > window - 3.0 * TICK and left <= window, "noch %.3f s" % left)
	_favor.forced_gift = -1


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
	for angle in [-25.0, 0.0, 25.0]:
		_spawn_polar(3.0, angle)
	_favor.forced_gift = Favor.Gift.WINE
	_favor.value = MAX - 0.1
	_favor.add(1.0)
	_favor.add(14.0) # wieder ein Stück in die Überladung
	await wait(0.5)
	await save_screenshot("2026-12-05_exp_gunst-geschenk.png")
	await _reset_scene()
	_spawn_polar(6.0, 0.0)
	_favor.value = 14.0
	await wait(0.4)
	await save_screenshot("2026-12-05_exp_gunst-warnung.png")


# --- Hilfen ---

func _reset_scene() -> void:
	_manager.clear()
	_player.reset_for_run()
	_player.health.invulnerable = false
	_manager.frozen = true
	await wait(0.4)


func _spawn_polar(distance: float, angle_deg: float, type: int = EnemyManager.Type.RECRUIT) -> int:
	var direction := _rig.get_view_forward().rotated(Vector3.UP, deg_to_rad(angle_deg))
	var pos := _player.global_position + direction * distance
	return _manager.spawn(type, Vector3(pos.x, 0.0, pos.z), true)


## Wartet, bis der Gegner ausholt und höchstens noch "seconds" bis zum Schlag hat.
func _wait_windup_left(id: int, seconds: float) -> void:
	for frame in int(4.0 / TICK):
		var info := _manager.get_attack_info(_manager.index_of_id(id))
		if info["state"] == EnemyManager.AttackState.WINDUP and info["time_left"] <= seconds:
			return
		await get_tree().physics_frame
	check("(Hilfe) Gegner hat ausgeholt", false)
