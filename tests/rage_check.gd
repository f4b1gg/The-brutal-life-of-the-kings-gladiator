extends "res://tests/check_base.gd"
## Check für das Experiment "Rage und Balance" (Zweig experiment/rage-balance, Fabi 2026-12-03):
##  - Test-Spielphasen Early/Mid/Late im Pausenmenü (Run startet neu, Gegnerzahl ändert sich, Schaden nicht mehr)
##  - frühe Balance: Rekrut braucht 5 Taps, ein Konter tötet
##  - Salve oder Lücke: Gegner-Schläge kommen gleichzeitig oder mit mindestens 0,4 s Abstand
##  - Konter-Stich: kurzer Ausfallschritt, unverwundbar, tötet in Early
##  - Rage: per Taste E ab 20 % HP (Fabi 2026-12-08, kein Ausbruch von selbst), Hinweis in der
##    Bildmitte, Schrei, Lebensraub, Tempo, Abklingen, Parade verkürzt es
##  - Druck: Gegner holen schon beim Heranlaufen aus und schlagen im schnelleren Takt. Aufladen
##    bremst seit Fabi 2026-12-08 nicht mehr (das Stillstehen vom 2026-12-03 ist wieder raus)
##
## Start mit der Konsolen-Version von Godot (im Projektordner):
##   nur Logik, ohne Fenster:  <Godot>_console.exe --headless --path . res://tests/rage_check.tscn
##   mit Fenster und Bildern:  <Godot>_console.exe --path . res://tests/rage_check.tscn

var TICK := 1.0 / Engine.physics_ticks_per_second
var RECRUIT_HP := Balance.get_float("enemies.recruit.hp")
var TAP := Balance.get_float("sword.tap.damage")
var CLEAVE_MAX := Balance.get_float("sword.cleave.damage_max")
var GAP := Balance.get_float("enemy_attacks.strike_gap")
const CONTACT := 0.95 # Meter: so nah stehen die Test-Gegner, sie holen sofort aus

var _main: Node
var _manager: EnemyManager
var _player: Player
var _sword: Sword
var _health: Health
var _stamina: Stamina
var _rage: Rage
var _rig: CameraRig
var _bars: Control
var _vignette: Control
var _prompt: Control
var _indicator: Control
var _pause: CanvasLayer
var _spawner: Node
var _death_screen: Node


func _ready() -> void:
	_main = load_main(false) # kein Gegnerstrom: Der Test stellt Gegner selbst hin
	_manager = _main.get_node("EnemyManager")
	_player = _main.get_node("Player")
	_sword = _player.sword
	_health = _player.health
	_stamina = _player.stamina
	_rage = _player.rage
	_rig = _player.camera_rig
	_bars = _main.get_node("HUD/StatusBars")
	_vignette = _main.get_node("HUD/RageVignette")
	_prompt = _main.get_node("HUD/RagePrompt")
	_indicator = _main.get_node("HUD/CombatIndicator")
	_pause = _main.get_node("PauseMenu")
	_spawner = _main.get_node("EndlessSpawner")
	_death_screen = _main.get_node("DeathScreen")
	await wait(0.3)
	await _check_phases()
	await _check_volley_or_gap()
	await _check_counter_stab()
	await _check_pressure()
	await _check_rage()
	if is_windowed():
		await _screenshots()
	else:
		print("(ohne Fenster: Screenshots übersprungen)")
	finish("RAGE-CHECK")


# --- Spielphasen und frühe Balance ---

func _check_phases() -> void:
	print("--- Frühe Balance (Phase Early) ---")
	check("Spiel startet in Phase Early", Settings.phase == "early")
	check("Early: Gegnerstrom höchstens 8 Gegner", _spawner.max_alive == 8, "%d" % _spawner.max_alive)
	check("Voller Cleave macht so viel wie ein Tap (%.0f)" % TAP, is_equal_approx(CLEAVE_MAX, TAP))
	await _reset_scene()
	_manager.frozen = false # der Tap stößt ihn 0,5 m weg, er soll wieder herankommen
	var id := _spawn_polar(1.4, 0.0)
	for k in 4:
		await _click()
		await wait(0.45)
	check("4 Taps: Rekrut lebt noch (%.0f HP)" % (RECRUIT_HP - 4.0 * TAP), is_equal_approx(_hp_of(id), RECRUIT_HP - 4.0 * TAP), "%.0f HP" % _hp_of(id))
	await _click()
	await wait(0.3)
	check("5. Tap tötet ihn", _hp_of(id) < 0.0)

	print("--- Pausenmenü: Phase Late ---")
	await _reset_scene()
	_spawn_polar(5.0, 0.0)
	_health.take_damage(30.0)
	_pause.open()
	await frames(2)
	check("Pausenmenü zeigt 3 Phasen-Knöpfe, Early gedrückt", _phase_buttons() == ["early:1", "mid:0", "late:0"], str(_phase_buttons()))
	_pause.press_phase("late")
	await frames(3)
	check("Klick auf Late: Menü zu, Spiel läuft weiter", not _pause.visible and not get_tree().paused)
	check("Neuer Run: Gegner weg, volle HP", _manager.get_count() == 0 and is_equal_approx(_health.current, _health.maximum), "%d Gegner, %.0f HP" % [_manager.get_count(), _health.current])
	check("Late: Gegnerstrom bis 60", _spawner.max_alive == 60, "%d" % _spawner.max_alive)
	await _reset_scene()
	# Seit Fabi 2026-12-08 macht die Phase den Spieler nicht stärker (das tun nur die Karten) und die
	# Gegner nicht härter (das regelt die Welle, ohne Wellen gilt Welle 1).
	var late_one := _spawn_polar(1.4, 0.0)
	await _click()
	await wait(0.5) # Schlag fertig, sonst wird der nächste Klick nur gemerkt
	check("Late ohne Karten: ein Tap macht weiter %.0f Schaden" % TAP, is_equal_approx(_hp_of(late_one), RECRUIT_HP - TAP), "%.0f HP" % _hp_of(late_one))
	_manager.clear()
	var striker := _spawn_polar(CONTACT, 0.0)
	await _wait_windup_left(striker, 0.05)
	await wait(0.15)
	var base_damage := Balance.get_float("enemies.recruit.damage")
	check("Ohne Wellen: Gegner treffen mit Grundschaden (%.0f)" % base_damage, is_equal_approx(_health.maximum - _health.current, base_damage), "%.0f HP" % _health.current)
	_pause.open()
	await frames(2)
	_pause.press_phase("early")
	await frames(3)
	check("Zurück auf Early", Settings.phase == "early" and _spawner.max_alive == 8)


# --- Salve oder Lücke ---

func _check_volley_or_gap() -> void:
	print("--- Salve oder Lücke ---")
	await _reset_scene()
	_health.invulnerable = true # die Treffer zählen trotzdem (Signal), der Spieler stirbt nur nicht
	var hit_ticks: Array[int] = []
	var record := func(_damage: float, _type: int, _from: Vector3) -> void: hit_ticks.append(Engine.get_physics_frames())
	_manager.player_hit.connect(record)
	# 6 Rekruten rundherum, im Abstand von 0,13 s dazugestellt: Ohne Regel kämen ihre Schläge durcheinander.
	for k in 6:
		_spawn_polar(CONTACT, k * 60.0)
		await wait(0.13)
	await wait(6.0)
	_manager.player_hit.disconnect(record)
	_health.invulnerable = false
	var times := PackedInt32Array()
	var volleys := 0
	var biggest := 0
	var size := 0
	for tick in hit_ticks:
		if times.is_empty() or tick != times[times.size() - 1]:
			times.append(tick)
			volleys += 1
			size = 1
		else:
			size += 1
		biggest = maxi(biggest, size)
	var smallest := 999
	for k in range(1, times.size()):
		smallest = mini(smallest, times[k] - times[k - 1])
	var gap_ticks := roundi(GAP / TICK)
	check("Treffer kamen an (%d Treffer in %d Zeitpunkten, größte Salve %d)" % [hit_ticks.size(), volleys, biggest], hit_ticks.size() >= 10)
	check("Zwei Schläge: gleichzeitig oder mindestens %.1f s auseinander" % GAP, smallest >= gap_ticks - 1, "kleinster Abstand %.2f s" % (smallest * TICK))

	print("--- Zwei Paraden hintereinander ---")
	await _reset_scene()
	var first := _spawn_polar(CONTACT, 0.0)
	await _wait_windup_left(first, 0.45)
	var second := _spawn_polar(CONTACT, 35.0)
	await _wait_windup_left(second, 9.0)
	var spacing: float = _info(second)["time_left"] - _info(first)["time_left"]
	check("Der zweite schlägt mit Lücke zu (%.1f s nach dem ersten)" % GAP, spacing >= GAP - 0.02, "%.2f s" % spacing)
	var parries_before := _sword.parries
	await _wait_windup_left(first, 0.12)
	await _parry()
	await wait(0.2)
	check("Erste Parade: erster betäubt", _manager.is_stunned(_manager.index_of_id(first)))
	await _wait_windup_left(second, 0.12)
	await _parry()
	await wait(0.2)
	check("Zweite Parade: zweiter betäubt", _manager.is_stunned(_manager.index_of_id(second)))
	check("Beide pariert, kein Schaden", _sword.parries == parries_before + 2 and is_equal_approx(_health.current, _health.maximum), "%d Paraden, %.0f HP" % [_sword.parries - parries_before, _health.current])


# --- Konter-Stich ---

func _check_counter_stab() -> void:
	print("--- Konter-Stich ---")
	await _reset_scene()
	var target := _spawn_polar(CONTACT, 0.0)
	await wait(0.25)
	var behind := _spawn_polar(CONTACT, 180.0) # holt später aus, kann nicht pariert werden
	await _wait_windup_left(target, 0.12)
	await _parry()
	for frame in 60:
		if _manager.is_stunned(_manager.index_of_id(target)):
			break
		await get_tree().physics_frame
	await wait(0.1)
	var reach := Balance.get_float("sword.counter.reach")
	check("Parierter taumelt nur ein Stück zurück (bleibt in Konter-Reichweite %.1f m)" % reach, _distance_to(target) < reach, "%.2f m" % _distance_to(target))
	var start := _flat(_player.global_position)
	var toward := (_manager.get_positions()[_manager.index_of_id(target)] - start).normalized()
	Input.action_press("attack")
	await get_tree().physics_frame
	await get_tree().physics_frame # das Schwert liest die Taste im nächsten Takt
	var animation: AnimationPlayer = _sword.get_node("AnimationPlayer")
	check("LMB im Konterfenster: Stich (Animation counter)", animation.current_animation == "counter", animation.current_animation)
	check("Während des Konters unverwundbar", _sword.is_invulnerable())
	# Der Rekrut hinten schlägt genau während des Konters zu (seine Restzeit wird dafür verkürzt).
	var behind_index := _manager.index_of_id(behind)
	check("(Vorbereitung) Rekrut hinten holt gerade aus", _info(behind)["state"] == EnemyManager.AttackState.WINDUP)
	_manager._attack_timers[behind_index] = TICK * 2.0
	await get_tree().physics_frame
	await get_tree().physics_frame
	await get_tree().physics_frame
	Input.action_release("attack")
	var hit_range := Balance.get_float("player.body_radius") + _manager.get_radius() + Balance.get_float("steering.contact_gap") + Balance.get_float("enemy_attacks.hit_gap")
	check("Schlag von hinten während des Konters geht ins Leere (obwohl in Reichweite)", is_equal_approx(_health.current, _health.maximum) and _info(behind)["state"] == EnemyManager.AttackState.RECOVER and _distance_to(behind) <= hit_range, "%.0f HP, Abstand %.2f m" % [_health.current, _distance_to(behind)])
	await wait(0.4)
	var lunge := (_flat(_player.global_position) - start).dot(toward)
	check("Ausfallschritt zum Gegner hin (höchstens %.1f m)" % Balance.get_float("sword.counter.lunge_max"), lunge > 0.2 and lunge <= Balance.get_float("sword.counter.lunge_max") + 0.05, "%.2f m" % lunge)
	check("Konter-Stich tötet den Rekruten (Early: %.0f Schaden)" % Balance.get_float("sword.counter.damage"), _hp_of(target) < 0.0)
	check("Danach wieder verwundbar", not _sword.is_invulnerable())


# --- Rage ---

func _check_rage() -> void:
	print("--- Rage: Ausbruch ---")
	await _reset_scene()
	var ready_text := Texts.t("rage_ready").format({"percent": roundi(Balance.get_float("rage.hp_threshold") * 100.0)})
	check("Neuer Run: Rage bereit, Leiste zeigt \"%s\"" % ready_text, _rage.state == Rage.State.READY and _bars.get_rage_state()["look"] == "ready" and _bars.get_rage_state()["text"] == ready_text, _bars.get_rage_state()["text"])
	check("Taste E heißt in Hinweisen \"E\"", Rage.key_name() == "E", Rage.key_name())
	_health.take_damage(79.0)
	press_action("rage")
	await frames(3)
	check("21 HP (über 20 %): E löst keine Rage aus, kein Hinweis", _rage.state == Rage.State.READY and not _prompt.get_state()["visible"])
	_stamina.current = 10.0
	var near := _spawn_polar(2.0, 0.0)
	var far := _spawn_polar(6.0, 30.0)
	var far_before := _distance_to(far)
	_health.take_damage(2.0)
	await frames(3)
	check("Treffer auf 19 HP: Rage bricht NICHT von selbst aus", _rage.state == Rage.State.READY and _rage.activations == 0)
	var prompt_text := Texts.t("rage_prompt").format({"key": "E"})
	check("Hinweis in der Bildmitte: \"%s\"" % prompt_text, _prompt.get_state()["visible"] and _prompt.get_state()["text"] == prompt_text, str(_prompt.get_state()))
	check("Leiste zeigt \"%s\"" % Texts.t("rage_available").format({"key": "E"}), _bars.get_rage_state()["text"] == Texts.t("rage_available").format({"key": "E"}), _bars.get_rage_state()["text"])
	press_action("rage")
	await frames(3)
	check("E drücken: Rage bricht aus, Hinweis weg", _rage.is_active() and _rage.activations == 1 and not _prompt.get_state()["visible"])
	check("Ausdauer sofort voll", is_equal_approx(_stamina.current, _stamina.maximum), "%.0f" % _stamina.current)
	await wait(0.3)
	check("Schrei: Gegner in 2 m fliegt ca. 3 m weg und ist betäubt", _distance_to(near) > 4.5 and _manager.is_stunned(_manager.index_of_id(near)), "%.2f m" % _distance_to(near))
	check("Gegner in 6 m bleibt stehen", absf(_distance_to(far) - far_before) < 0.05)
	check("Roter Bildrand an", _vignette.get_strength() > 0.3, "%.2f" % _vignette.get_strength())
	check("Leiste zeigt RAGE aktiv", _bars.get_rage_state()["look"] == "active" and _bars.get_rage_state()["text"] == Texts.t("rage_active"))

	print("--- Rage: Lebensraub und Tempo ---")
	_manager.clear()
	var victim := _spawn_polar(1.4, 0.0)
	var before := _health.current
	await _click()
	await wait(0.3)
	var tap_heal := TAP * Balance.get_float("rage.lifesteal.tap")
	check("Tap heilt %.0f %% des Schadens (+%.0f HP)" % [Balance.get_float("rage.lifesteal.tap") * 100.0, tap_heal], is_equal_approx(_health.current - before, tap_heal), "+%.1f HP" % (_health.current - before))
	var tap_time := await _measure_tap()
	var expected_tap := Balance.get_float("sword.tap.interval") / Balance.get_float("rage.attack_speed")
	check("Schläge %.0f %% schneller (Tap %.2f s)" % [(Balance.get_float("rage.attack_speed") - 1.0) * 100.0, expected_tap], absf(tap_time - expected_tap) < 0.05, "%.2f s" % tap_time)
	# Überschüssiger Schaden heilt nicht: Rekrut mit 5 HP, Tap macht 20, heilt nur 40 % von 5.
	_manager.clear()
	var weak := _spawn_polar(1.2, 0.0)
	_manager.hit(PackedInt32Array([_manager.index_of_id(weak)]), RECRUIT_HP - 5.0, 0.0, PackedVector2Array([Vector2.ZERO]))
	before = _health.current
	await _click()
	await wait(0.3)
	check("Überschuss zählt nicht: Rekrut mit 5 HP heilt nur +%.0f" % (5.0 * Balance.get_float("rage.lifesteal.tap")), is_equal_approx(_health.current - before, 5.0 * Balance.get_float("rage.lifesteal.tap")), "+%.1f HP" % (_health.current - before))
	_manager.clear()
	await wait(0.2) # letzter Schlag fertig, sonst wird LMB nur gemerkt und das Laden beginnt später
	var trio: Array[int] = []
	for angle in [-40.0, 0.0, 40.0]:
		trio.append(_spawn_polar(2.5, angle))
	before = _health.current
	var full_hold := Balance.get_float("sword.cleave.full_hold") * Balance.get_float("rage.charge_factor")
	Input.action_press("attack")
	await wait(full_hold + 0.04)
	check("Cleave lädt schneller: nach %.2f s voll (sonst %.1f s)" % [full_hold, Balance.get_float("sword.cleave.full_hold")], _indicator.get_state()["charge_full"])
	Input.action_release("attack")
	await wait(0.3)
	var cleave_heal := 3.0 * CLEAVE_MAX * Balance.get_float("rage.lifesteal.cleave")
	check("Cleave heilt %.0f %% pro getroffenem Gegner (3 Gegner: +%.0f HP)" % [Balance.get_float("rage.lifesteal.cleave") * 100.0, cleave_heal], is_equal_approx(_health.current - before, cleave_heal), "+%.1f HP" % (_health.current - before))
	_manager.clear()
	Input.action_press("move_forward")
	await wait(0.4)
	var rage_speed := _flat_speed()
	Input.action_release("move_forward")
	var expected_speed := Balance.get_float("player.walk_speed") * Balance.get_float("rage.move_factor")
	check("Schneller laufen (%.1f m/s)" % expected_speed, absf(rage_speed - expected_speed) < 0.2, "%.2f m/s" % rage_speed)

	print("--- Rage: Abklingen ---")
	_rage.time_left = 0.05
	await wait(0.15)
	check("Nach der Rage: Abklingen (%.0f s)" % Balance.get_float("rage.cooldown"), _rage.state == Rage.State.COOLDOWN and _rage.time_left > Balance.get_float("rage.cooldown") - 0.5, "%.1f s" % _rage.time_left)
	check("Leiste zeigt Abklingen mit Sekunden", _bars.get_rage_state()["look"] == "cooldown" and _bars.get_rage_state()["text"] == Texts.t("rage_cooldown").format({"seconds": ceili(_rage.time_left)}), _bars.get_rage_state()["text"])
	var calm := _spawn_polar(1.4, 0.0)
	before = _health.current
	await _click()
	await wait(0.3)
	check("Kein Lebensraub mehr", is_equal_approx(_health.current, before) and _hp_of(calm) < RECRUIT_HP)
	await wait(0.2) # Schlag fertig
	var normal_tap := await _measure_tap()
	check("Schläge wieder normal schnell (%.2f s)" % Balance.get_float("sword.tap.interval"), absf(normal_tap - Balance.get_float("sword.tap.interval")) < 0.05, "%.2f s" % normal_tap)
	_manager.clear()
	_rage.time_left = 20.0
	var attacker := _spawn_polar(CONTACT, 0.0)
	await _wait_windup_left(attacker, 0.12)
	var parries_before := _sword.parries
	await _parry()
	await wait(0.2)
	var cut := Balance.get_float("rage.parry_cooldown_cut")
	check("Parade verkürzt das Abklingen um %.0f s" % cut, _sword.parries == parries_before + 1 and _rage.time_left < 20.0 - cut and _rage.time_left > 20.0 - cut - 1.2, "%.2f s übrig" % _rage.time_left)
	_manager.clear()
	_health.take_damage(_health.current - 10.0)
	press_action("rage")
	await frames(3)
	check("Unter 20 % im Abklingen: E löst keine Rage aus, kein Hinweis", _rage.state == Rage.State.COOLDOWN and _rage.activations == 1 and not _prompt.get_state()["visible"])
	check("HP-Leiste warnt (pulsiert)", _bars.get_rage_state()["danger"])
	await wait(Balance.get_float("hud.rage.vignette_fade_time") + 0.2)
	check("Roter Bildrand wieder weg", _vignette.get_strength() < 0.001, "%.2f" % _vignette.get_strength())
	_rage.time_left = 0.05
	await wait(0.15)
	check("Abklingen vorbei: wieder bereit, Hinweis erscheint (kein Ausbruch von selbst)", _rage.state == Rage.State.READY and _prompt.get_state()["visible"])
	press_action("rage")
	await frames(3)
	check("E: Rage bricht wieder aus", _rage.is_active() and _rage.activations == 2)

	print("--- Rage rettet nicht vor dem Tod ---")
	await _reset_scene()
	var activations := _rage.activations
	_health.take_damage(_health.maximum)
	await frames(2)
	check("Tödlicher Treffer: Tod, keine Rage", _death_screen.is_open() and _rage.activations == activations)
	_main.start_run()
	await frames(2)
	check("Neuer Run: Rage bereit", _rage.state == Rage.State.READY and not _death_screen.is_open())


func _screenshots() -> void:
	print("--- Screenshots ---")
	var date := Time.get_date_string_from_system()
	await _reset_scene()
	_pause.open()
	await frames(3)
	await save_screenshot(date + "_exp_pause-phasen.png")
	_pause.close()
	await _reset_scene()
	for k in 8:
		_spawn_polar(2.2 + (k % 3) * 0.8, -60.0 + k * 17.0)
	_manager.frozen = false
	_health.take_damage(81.0)
	await wait(0.2)
	await save_screenshot(date + "_exp_rage-taste-e.png") # Hinweis "Press E to unleash RAGE"
	_rage.activate()
	await wait(0.35)
	await save_screenshot(date + "_exp_rage.png")
	_rage.time_left = 0.01
	await wait(0.9)
	_health.invulnerable = true
	_health.current = 12.0
	await wait(0.2)
	await save_screenshot(date + "_exp_abklingen-gefahr.png")
	await _reset_scene()
	var target := _spawn_polar(CONTACT, 0.0)
	await _wait_windup_left(target, 0.12)
	await _parry()
	await wait(0.15)
	Input.action_press("attack")
	await wait(0.12)
	await save_screenshot(date + "_exp_konter-stich.png")
	Input.action_release("attack")


# --- Hilfen ---

# --- Druck: Aufladen im Stand, Gegner greifen früher und schneller an ---

func _check_pressure() -> void:
	print("--- Aufladen im Laufen (Fabi 2026-12-08: kein Stillstehen mehr) ---")
	await _reset_scene()
	var walk := Balance.get_float("player.walk_speed")
	var show_after := Balance.get_float("sword.cleave.show_charge_after")
	Input.action_press("move_forward")
	await wait(0.3)
	check("Normal laufen (%.1f m/s)" % walk, absf(_flat_speed() - walk) < 0.2, "%.2f m/s" % _flat_speed())
	Input.action_press("attack")
	await wait(show_after * 0.5)
	check("Tap im Laufen: man bleibt in Bewegung", _flat_speed() > walk * 0.9, "%.2f m/s" % _flat_speed())
	await wait(show_after + 0.2)
	check("Cleave aufladen: er läuft mit vollem Tempo weiter", not _sword.is_charge_rooted() and _flat_speed() > walk * 0.9, "%.2f m/s" % _flat_speed())
	Input.action_release("attack")
	await wait(0.7)
	check("Nach dem Cleave läuft er weiter", _flat_speed() > walk * 0.9, "%.2f m/s" % _flat_speed())
	_stamina.current = 0.0
	Input.action_press("attack")
	await wait(show_after + 0.3)
	check("Ohne Ausdauer für den Cleave: LMB halten bremst nicht", not _sword.is_charge_rooted() and _flat_speed() > walk * 0.9, "%.2f m/s" % _flat_speed())
	# Bug (Fabi 2026-12-05): Ohne Ausdauer im Laufen vorladen, dann stand man voll geladen da.
	# (Dabei nicht weiterlaufen, sonst steht der Spieler danach an der Mauer und der Dash prallt ab.)
	Input.action_release("move_forward")
	await wait(1.0)
	_stamina.current = _stamina.maximum
	await get_tree().physics_frame
	await get_tree().physics_frame
	check("Ohne Ausdauer lädt nichts vor: Reicht sie, beginnt das Laden erst jetzt", _sword.get_charge_time() < show_after + 0.1, "%.2f s geladen" % _sword.get_charge_time())
	Input.action_press("move_forward")
	Input.action_release("attack")
	await wait(0.6)
	_stamina.current = _stamina.maximum
	Input.action_press("thrust")
	await wait(Balance.get_float("sword.thrust.show_charge_after") + 0.2)
	check("Stoß aufladen: er läuft mit vollem Tempo weiter", not _sword.is_charge_rooted() and _flat_speed() > walk * 0.9, "%.2f m/s" % _flat_speed())
	Input.action_release("thrust")
	await wait(0.1)
	check("Loslassen: der Stoß-Dash reißt ihn trotzdem nach vorne", _flat_speed() > walk, "%.2f m/s" % _flat_speed())
	Input.action_release("move_forward")
	await wait(0.6)

	print("--- Gegner greifen früher und schneller an ---")
	await _reset_scene()
	var stop := Balance.get_float("player.body_radius") + _manager.get_radius() + Balance.get_float("steering.contact_gap")
	var start_gap := Balance.get_float("enemy_attacks.start_gap")
	var gap_out := minf(start_gap, Balance.get_float("enemy_attacks.hit_gap")) - 0.1
	var early := _spawn_polar(stop + gap_out, 0.0)
	await wait(0.1)
	check("Holt schon %.1f m vor dem Körperkontakt aus (vorher 0,2 m)" % gap_out, _info(early)["state"] == EnemyManager.AttackState.WINDUP)
	var hp_before := _health.current
	var hit_frames: Array[int] = []
	for frame in int(3.0 / TICK):
		await get_tree().physics_frame
		if _health.current < hp_before:
			hit_frames.append(frame)
			hp_before = _health.current
			if hit_frames.size() >= 3:
				break
	check("Trifft aus %.1f m Abstand" % gap_out, hit_frames.size() >= 1)
	var cycle := Balance.get_float("enemy_attacks.windup") + Balance.get_float("enemy_attacks.recover")
	var measured := (hit_frames[2] - hit_frames[1]) * TICK if hit_frames.size() >= 3 else -1.0
	check("Schlag-Takt %.2f s (vorher 1,0 s)" % cycle, absf(measured - cycle) < 0.05, "%.2f s" % measured)
	_manager.clear()
	await _reset_scene()


func _reset_scene() -> void:
	_manager.clear()
	_player.reset_for_run()
	_health.invulnerable = false
	_manager.frozen = true
	await wait(0.4)


## Gegner (Standard: Rekrut) "distance" Meter vom Spieler entfernt, "angle_deg" Grad links der Blickrichtung.
func _spawn_polar(distance: float, angle_deg: float, type: int = EnemyManager.Type.RECRUIT) -> int:
	var direction := _rig.get_view_forward().rotated(Vector3.UP, deg_to_rad(angle_deg))
	var pos := _player.global_position + direction * distance
	return _manager.spawn(type, Vector3(pos.x, 0.0, pos.z), true)


## HP des Gegners mit dieser id, oder -1, wenn er tot ist.
func _hp_of(id: int) -> float:
	var index := _manager.index_of_id(id)
	return -1.0 if index < 0 else _manager.get_healths()[index]


func _info(id: int) -> Dictionary:
	return _manager.get_attack_info(_manager.index_of_id(id))


func _distance_to(id: int) -> float:
	var index := _manager.index_of_id(id)
	return _manager.get_positions()[index].distance_to(_flat(_player.global_position))


func _flat(pos: Vector3) -> Vector2:
	return Vector2(pos.x, pos.z)


func _flat_speed() -> float:
	return Vector2(_player.velocity.x, _player.velocity.z).length()


## Wartet, bis der Gegner ausholt und höchstens noch "seconds" bis zum Schlag hat.
func _wait_windup_left(id: int, seconds: float) -> void:
	for frame in int(4.0 / TICK):
		var info := _info(id)
		if info["state"] == EnemyManager.AttackState.WINDUP and info["time_left"] <= seconds:
			return
		await get_tree().physics_frame
	check("(Hilfe) Gegner hat ausgeholt", false)


func _parry() -> void:
	Input.action_press("parry")
	await get_tree().physics_frame
	Input.action_release("parry")
	await get_tree().physics_frame


func _click() -> void:
	Input.action_press("attack")
	await wait(0.05)
	Input.action_release("attack")
	await get_tree().physics_frame
	await get_tree().physics_frame


## Dauer eines Tap-Schlags: vom Loslassen bis das Schwert wieder bereit ist.
func _measure_tap() -> float:
	Input.action_press("attack")
	await get_tree().physics_frame
	Input.action_release("attack")
	await get_tree().physics_frame
	var time := 0.0
	while _sword.get_state() != Sword.State.READY and time < 2.0:
		await get_tree().physics_frame
		time += TICK
	return time


## Zustand der Phasen-Knöpfe als ["early:1", ...] (1 = gedrückt).
func _phase_buttons() -> Array:
	var result := []
	for button: Button in _pause.find_child("PhaseButtons", true, false).get_children():
		result.append("%s:%d" % [button.name, 1 if button.button_pressed else 0])
	return result
